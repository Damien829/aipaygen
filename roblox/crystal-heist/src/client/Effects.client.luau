-- Client-only visuals: spinning and rainbow crystals, prompt text for your own crystals,
-- bonk knockback, and the guide beam home while you carry a crystal.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local player = Players.LocalPlayer

-- Spinning + rainbow crystals ----------------------------------------------------
local spinning, rainbow = {}, {}
local function track(set, tag)
	for _, part in CollectionService:GetTagged(tag) do
		set[part] = true
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(function(part)
		set[part] = true
	end)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(part)
		set[part] = nil
	end)
end
track(spinning, "Spin")
track(rainbow, "Rainbow")
local bobbing = {}
track(bobbing, "Bob")
local bobBase = {} -- [part] = CFrame the server placed it at
CollectionService:GetInstanceRemovedSignal("Bob"):Connect(function(part)
	bobBase[part] = nil -- destroyed shards must not stay in memory
end)

RunService.RenderStepped:Connect(function(dt)
	local t = os.clock()
	for part in bobbing do
		if part.Parent then
			local base = bobBase[part]
			if not base then
				base = part.CFrame
				bobBase[part] = base
			end
			part.CFrame = base * CFrame.new(0, math.sin(t * 2 + base.X) * 0.4, 0) * CFrame.Angles(0, t * 0.8, 0)
		else
			bobbing[part] = nil
			bobBase[part] = nil
		end
	end
	for part in spinning do
		if part.Parent and part.Anchored then
			part.CFrame = part.CFrame * CFrame.Angles(0, dt * 1.4, 0)
		end
	end
	for part in rainbow do
		if part.Parent then
			part.Color = Color3.fromHSV((t * 0.25) % 1, 0.75, 1)
		end
	end
end)

-- Prompts: your own crystals say "Sell", Fast Hands makes stealing quicker -------------
local prompts = {}
local function configure(prompt)
	-- Base controls (pad button, lock, gift) only show for the base's owner.
	local ownerOnly = prompt:GetAttribute("OwnerOnlyId")
	if ownerOnly ~= nil then
		prompt.Enabled = ownerOnly == player.UserId
		return
	end
	local ownerId = prompt:GetAttribute("OwnerId")
	if not ownerId then
		return
	end
	if ownerId == player.UserId then
		prompt.ActionText = "Sell (" .. Format.Number(prompt:GetAttribute("Refund") or 0) .. ")"
		prompt.HoldDuration = 1.2
	else
		prompt.ActionText = "Steal"
		prompt.HoldDuration = player:GetAttribute("FastHands") and Config.FastStealHold or Config.StealHold
	end
end

local function onDescendant(inst)
	if inst:IsA("ProximityPrompt") then
		prompts[inst] = true
		configure(inst)
		inst.AttributeChanged:Connect(function()
			configure(inst)
		end)
		inst.Destroying:Connect(function()
			prompts[inst] = nil
		end)
	end
end
for _, inst in workspace:GetDescendants() do
	onDescendant(inst)
end
workspace.DescendantAdded:Connect(onDescendant)
player:GetAttributeChangedSignal("FastHands"):Connect(function()
	for prompt in prompts do
		configure(prompt)
	end
end)

-- Launch + bounce pads (done on the client because your own character's physics run here) -------
local lastLaunch = 0
local function hookPad(pad)
	pad.Touched:Connect(function(hit)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not root or not humanoid or hit.Parent ~= character or os.clock() - lastLaunch < 0.6 then
			return
		end
		if player:GetAttribute("Carrying") then
			return -- no shortcuts while carrying a crystal: thieves have to run
		end
		lastLaunch = os.clock()
		local forward = pad:GetAttribute("Forward") or Vector3.zero
		local up = pad:GetAttribute("Up") or Config.JumpPadPower
		local velocity = forward + Vector3.new(0, up, 0)
		-- Leave the ground first, or the Humanoid's ground control cancels most of the sideways speed.
		humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
		root.AssemblyLinearVelocity = velocity
		task.defer(function()
			if root.Parent then
				root.AssemblyLinearVelocity = velocity
			end
		end)
		local s = Instance.new("Sound")
		s.SoundId = "rbxasset://sounds/action_jump.mp3"
		s.Volume = 0.6
		s.Parent = root
		s:Play()
		task.delay(2, function()
			s:Destroy()
		end)
	end)
end
for _, pad in CollectionService:GetTagged("JumpPad") do
	hookPad(pad)
end
CollectionService:GetInstanceAddedSignal("JumpPad"):Connect(hookPad)

-- Knockback from a bonk ----------------------------------------------------------------
Remotes.Knockback.OnClientEvent:Connect(function(velocity)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and humanoid then
		humanoid:ChangeState(Enum.HumanoidStateType.FallingDown)
		root.AssemblyLinearVelocity = velocity
		task.delay(Config.BonkStun, function()
			if humanoid.Parent and humanoid.Health > 0 then
				humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
			end
		end)
	end
end)

-- Guide beam home while carrying ------------------------------------------------------
local beamParts = {}
local function clearBeam()
	for _, inst in beamParts do
		inst:Destroy()
	end
	beamParts = {}
end

local function updateBeam()
	clearBeam()
	if not player:GetAttribute("Carrying") then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local index = player:GetAttribute("PlotIndex")
	local world = workspace:FindFirstChild("World")
	local plotsFolder = world and world:FindFirstChild("Plots")
	local plot = plotsFolder and index and plotsFolder:FindFirstChild("Plot" .. index)
	local home = plot and plot:FindFirstChild("Home")
	if not root or not home then
		return
	end
	local a0 = Instance.new("Attachment")
	a0.Parent = root
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, 3, 0)
	a1.Parent = home
	local beam = Instance.new("Beam")
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.Color = ColorSequence.new(Color3.fromRGB(90, 255, 140))
	beam.Width0 = 1.2
	beam.Width1 = 1.2
	beam.FaceCamera = true
	beam.LightEmission = 1
	beam.Transparency = NumberSequence.new(0.2)
	beam.Parent = root
	beamParts = { a0, a1, beam }
end
player:GetAttributeChangedSignal("Carrying"):Connect(updateBeam)
player.CharacterAdded:Connect(function()
	task.wait(0.5)
	updateBeam()
end)

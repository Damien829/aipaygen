-- Lobby playground feel (Playground.luau builds it): trampolines bounce you high, the slide whooshes
-- you down, the stars spin and glow, and found stars vanish (only for you) with a "⭐ 3/10" count.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage.Shared.Remotes)

local player = Players.LocalPlayer

local function sound(id, speed, volume)
	local s = Instance.new("Sound")
	s.SoundId = id
	s.PlaybackSpeed = speed or 1
	s.Volume = volume or 0.5
	s.Parent = SoundService
	s:Play()
	Debris:AddItem(s, 3)
end

-- Bounce and slide: look at what you're standing on, a few times a second is plenty (light on iPads).
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
local lastBounce = 0
local sliding = false
local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < 1 / 30 then
		return
	end
	acc = 0
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Sit then
		return
	end
	params.FilterDescendantsInstances = { character }
	local hit = Workspace:Raycast(root.Position, Vector3.new(0, -4.5, 0), params)
	local under = hit and hit.Instance
	if not under then
		sliding = false
		return
	end
	if CollectionService:HasTag(under, "PlayBounce") and os.clock() - lastBounce > 0.3 then
		lastBounce = os.clock()
		local v = root.AssemblyLinearVelocity
		humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
		root.AssemblyLinearVelocity = Vector3.new(v.X, under:GetAttribute("Power") or 60, v.Z)
		local power = under:GetAttribute("Power") or 60
		sound("rbxasset://sounds/action_jump.mp3", power > 80 and 0.8 or 1.3, 0.6)
	elseif CollectionService:HasTag(under, "PlaySlide") then
		local down = under:GetAttribute("Down")
		if down then
			if not sliding then
				sound("rbxasset://sounds/swoosh.wav", 0.9, 0.6)
			end
			-- Whoosh down the slide (you can still steer a little sideways).
			local move = humanoid.MoveDirection
			root.AssemblyLinearVelocity = down * 46 + Vector3.new(move.X, 0, 0) * 6
		end
		sliding = true
	else
		sliding = false
	end
end)

-- Stars: a slow spin and bob (one loop for all of them).
local foundLocal = {}
-- The star list only changes when stars stream in or out, so keep it instead of asking every frame.
local stars = CollectionService:GetTagged("PlayStar")
local function refresh()
	stars = CollectionService:GetTagged("PlayStar")
end
CollectionService:GetInstanceAddedSignal("PlayStar"):Connect(refresh)
CollectionService:GetInstanceRemovedSignal("PlayStar"):Connect(refresh)
local function starParts()
	return stars
end
local visible = require(ReplicatedStorage.Shared.CosmeticVisible)
local homes = setmetatable({}, { __mode = "k" })
local starAcc = 0
RunService.RenderStepped:Connect(function(dt)
	starAcc += dt
	if starAcc < 1 / 30 then return end
	starAcc %= 1 / 30
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local eye = camera.CFrame.Position
	local t = os.clock()
	local anyVisible = false
	for _, s in starParts() do
		if not foundLocal[s:GetAttribute("Index")] then
			local home = homes[s]
			if not home then
				home = s.Position
				homes[s] = home
			end
			if not visible(camera, eye, home) then continue end
			anyVisible = true
			s.CFrame = CFrame.new(home + Vector3.new(0, math.sin(t * 2 + home.X) * 0.4, 0)) * CFrame.Angles(0, t * 2, 0)
		end
	end
	-- Sleep for three motion ticks when no stars are in view.
	if not anyVisible then starAcc -= 2 / 30 end
end)

-- The star counter: big, top-middle, only while you're hunting.
local gui = Instance.new("ScreenGui")
gui.Name = "PlayStars"
gui.ResetOnSpawn = false
gui.DisplayOrder = 8
gui.Parent = player:WaitForChild("PlayerGui")
local counter = Instance.new("TextLabel")
counter.AnchorPoint = Vector2.new(0.5, 0)
counter.Position = UDim2.new(0.5, 0, 0, 70)
counter.Size = UDim2.fromOffset(220, 64)
counter.BackgroundColor3 = Color3.fromRGB(16, 17, 24)
counter.BackgroundTransparency = 0.25
counter.TextColor3 = Color3.fromRGB(255, 215, 70)
counter.Font = Enum.Font.GothamBlack
counter.TextSize = 38
counter.Visible = false
counter.Parent = gui
Instance.new("UICorner", counter).CornerRadius = UDim.new(0, 16)
local counterScale = Instance.new("UIScale")
counterScale.Parent = counter

local token = 0
Remotes.Notify.OnClientEvent:Connect(function(msg)
	if msg.Type ~= "PlayStar" then
		return
	end
	foundLocal[msg.Index] = true
	for _, s in starParts() do
		if s:GetAttribute("Index") == msg.Index then
			-- Pop: grow and fade away.
			TweenService:Create(s, TweenInfo.new(0.35), { Size = s.Size * 2.2, Transparency = 1 }):Play()
			local light = s:FindFirstChildOfClass("PointLight")
			if light then
				light.Enabled = false
			end
		end
	end
	local all = msg.Found >= msg.Total
	sound("rbxasset://sounds/electronicpingshort.wav", 1 + msg.Found * 0.08, 0.7)
	counter.Text = (all and "🌟 " or "⭐ ") .. msg.Found .. " / " .. msg.Total .. (msg.Coins and ("  +" .. msg.Coins .. " 💰") or "")
	counter.Size = UDim2.fromOffset(msg.Coins and 340 or 220, 64)
	counter.Visible = true
	counterScale.Scale = 0.6
	TweenService:Create(counterScale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = all and 1.3 or 1 }):Play()
	token += 1
	local mine = token
	task.delay(all and 5 or 2.5, function()
		if token == mine then
			counter.Visible = false
		end
	end)
	if all then
		sound("rbxasset://sounds/electronicpingshort.wav", 0.7, 0.8)
	end
end)

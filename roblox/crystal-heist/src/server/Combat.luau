-- The Bonk Bat: everyone gets one. A bonk knocks the target back, stuns them briefly and
-- makes them drop whatever crystal they're carrying.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Cosmetics = require(script.Parent.Cosmetics)
local Economy = require(script.Parent.Economy)
local Heist = require(script.Parent.Heist)
local Quests = require(script.Parent.Quests)
local World = require(script.Parent.World)

local Combat = {}

local lastSwing = {} -- [Player] = os.clock()

local GRIP = CFrame.new(0, 0, -1.4)
local SWING_GRIP = CFrame.new(0, 0, -1.4) * CFrame.Angles(math.rad(-100), 0, 0)

local function serverNow()
	return Workspace:GetServerTimeNow()
end

local function alive(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and root and humanoid.Health > 0 then
		return root, humanoid
	end
	return nil
end

local function playSound(parent, id, volume)
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.Volume = volume or 0.7
	sound.Parent = parent
	sound:Play()
	sound.Ended:Connect(function()
		sound:Destroy()
	end)
end

local function bonk(attacker, target, direction)
	local root, humanoid = alive(target)
	if not root then
		return
	end
	local t = serverNow()
	target:SetAttribute("StunnedUntil", t + Config.BonkStun)
	target:SetAttribute("ImmuneUntil", t + Config.BonkImmunity)
	humanoid.WalkSpeed = 0
	if Heist.IsCarrying(target) then
		Economy.OfferPass(target, "FastHands", "So close! Fast Hands lets you grab in 0.6s and outrun bonkers.", 120)
	end
	Heist.Drop(target, "bonk")
	Heist.UpdateSpeed(target) -- keeps the stun speed (0)
	local flat = Vector3.new(direction.X, 0, direction.Z)
	if flat.Magnitude < 0.1 then
		-- Target straight above/below us: push along our facing instead (a zero vector's .Unit is NaN).
		local look = attacker.Character and attacker.Character:FindFirstChild("HumanoidRootPart")
		flat = look and Vector3.new(look.CFrame.LookVector.X, 0, look.CFrame.LookVector.Z) or Vector3.new(0, 0, -1)
		if flat.Magnitude < 0.1 then
			flat = Vector3.new(0, 0, -1)
		end
	end
	local push = flat.Unit * Config.BonkForce + Vector3.new(0, 35, 0)
	Remotes.Knockback:FireClient(target, push)
	Remotes.Notify:FireAllClients({ Type = "Bonk", Position = root.Position })
	playSound(root, "rbxasset://sounds/swordlunge.wav", 0.9)
	task.delay(Config.BonkStun + 0.05, function()
		if target.Parent then
			if (target:GetAttribute("StunnedUntil") or 0) <= serverNow() then
				target:SetAttribute("StunnedUntil", nil) -- clear it so UpdateSpeed can never read a stale stun
			end
			Heist.UpdateSpeed(target)
		end
	end)
	Remotes.Notify:FireClient(attacker, { Type = "Toast", Text = "BONK! You hit " .. target.DisplayName .. "!" })
end

local function swing(player, tool)
	if lastSwing[player] and os.clock() - lastSwing[player] < Config.BonkCooldown then
		return
	end
	local root = alive(player)
	if not root then
		return
	end
	if (player:GetAttribute("StunnedUntil") or 0) > serverNow() then
		return
	end
	lastSwing[player] = os.clock()

	tool.Grip = SWING_GRIP
	task.delay(0.18, function()
		if tool.Parent then
			tool.Grip = GRIP
		end
	end)
	local handle = tool:FindFirstChild("Handle")
	if handle then
		playSound(handle, "rbxasset://sounds/swordslash.wav", 0.6)
	end

	if World.InSafeZone(root.Position) then
		return
	end
	-- Nearest player in front of us within range.
	local best, bestDistance = nil, Config.BonkRange
	local look = root.CFrame.LookVector
	local t = serverNow()
	for _, other in Players:GetPlayers() do
		if other ~= player then
			local otherRoot = alive(other)
			if otherRoot and not World.InSafeZone(otherRoot.Position) and (other:GetAttribute("ImmuneUntil") or 0) <= t then
				local offset = otherRoot.Position - root.Position
				local distance = offset.Magnitude
				if distance < bestDistance and (distance < 3 or look:Dot(offset.Unit) > 0.25) then
					best, bestDistance = other, distance
				end
			end
		end
	end
	if best then
		local direction = best.Character.HumanoidRootPart.Position - root.Position
		if direction.Magnitude < 0.1 then
			direction = look
		end
		bonk(player, best, direction)
		Quests.Progress(player, "Bonk", 1)
	end
end

local function makeBat()
	local tool = Instance.new("Tool")
	tool.Name = "Bonk Bat"
	tool.ToolTip = "Click to bonk thieves (and steal back!)"
	tool.CanBeDropped = false
	tool.Grip = GRIP
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.7, 0.7, 4.2)
	handle.Color = Color3.fromRGB(150, 95, 50)
	handle.Material = Enum.Material.Wood
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool
	local tip = Instance.new("Part")
	tip.Name = "Tip"
	tip.Shape = Enum.PartType.Ball
	tip.Size = Vector3.new(1.4, 1.4, 1.4)
	tip.Color = Color3.fromRGB(255, 90, 120)
	tip.Material = Enum.Material.Neon
	tip.CanCollide = false
	tip.Massless = true
	tip.CFrame = handle.CFrame * CFrame.new(0, 0, 2.2) -- far end from the grip (GRIP holds z = -1.4)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = tip
	weld.Parent = tip
	tip.Parent = tool
	return tool
end

function Combat.GiveBat(player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack or backpack:FindFirstChild("Bonk Bat") then
		return
	end
	local tool = makeBat()
	Cosmetics.StyleBat(player, tool)
	tool.Activated:Connect(function()
		swing(player, tool)
	end)
	tool.Parent = backpack
end

function Combat.ClearPlayer(player)
	lastSwing[player] = nil
end

return Combat

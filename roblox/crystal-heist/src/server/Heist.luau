-- The heist: stealing crystals from other bases, carrying them home, selling your own,
-- and free meteor crystals that anyone can grab.
-- A stolen crystal stays in the victim's saved data until the thief reaches home,
-- so a crash or disconnect mid-heist can never duplicate it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)
local Cosmetics = require(script.Parent.Cosmetics)
local Economy = require(script.Parent.Economy)
local Plots = require(script.Parent.Plots)
local Quests = require(script.Parent.Quests)
local Visuals = require(script.Parent.Visuals)
local World = require(script.Parent.World)

local Heist = {}

local NORMAL_SPEED = 16
local THIEF_RED = Color3.fromRGB(255, 50, 70)

local carries = {} -- [thief] = { Kind, Owner, Pad, T, M, Part, Highlight, Started }
local rateAsked = {} -- [Player] = true once the rating reminder was shown this session

local function notify(player, info)
	Remotes.Notify:FireClient(player, info)
end

local function rootOf(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and root and humanoid.Health > 0 then
		return root, humanoid, character
	end
	return nil
end

function Heist.IsCarrying(player)
	return carries[player] ~= nil
end

function Heist.UpdateSpeed(player)
	local _, humanoid = rootOf(player)
	if not humanoid then
		return
	end
	local t = Workspace:GetServerTimeNow()
	local stunned = (player:GetAttribute("StunnedUntil") or 0) > t
	-- Speed strips never help a thief carrying a crystal (that would cancel the carry slowdown).
	local boost = not carries[player] and (player:GetAttribute("SpeedBoostUntil") or 0) > t and Config.SpeedPadBoost or 0
	if stunned then
		humanoid.WalkSpeed = 0
	elseif carries[player] then
		humanoid.WalkSpeed = (Economy.HasPass(player, "FastHands") and Config.FastCarrySpeed or Config.CarrySpeed) + boost
	else
		humanoid.WalkSpeed = NORMAL_SPEED + boost
	end
end

-- Puts the crystal on a free pad of `player`, or sells it if the base is full.
local function giveCrystal(player, typeId, mutation)
	local data = DataService.Get(player)
	if not data then
		return
	end
	local pad = Economy.FreePad(player)
	local title = Config.CrystalTitle(typeId, mutation)
	if pad then
		data.Crystals[tostring(pad)] = { T = typeId, M = mutation }
		Plots.RenderPad(player, pad)
		Economy.Push(player)
		return pad
	end
	local refund = math.floor(Config.CrystalPrice(typeId, mutation) * Config.SellRefund)
	Economy.AddCoins(player, refund)
	Economy.Toast(player, "Your base is full, so the " .. title .. " sold for " .. Format.Number(refund) .. " cash.")
	return nil
end

-- Carrying -----------------------------------------------------------------------
local function startCarry(thief, carry)
	local root, _, character = rootOf(thief)
	if not root then
		return false
	end
	local part = Visuals.Crystal(carry.T, carry.M, { MaxDistance = 120 })
	part.Anchored = false
	part.Massless = true
	part.CanQuery = false
	part.CanTouch = false
	local head = character:FindFirstChild("Head") or root
	part.CFrame = head.CFrame * CFrame.new(0, 1.5 + part.Size.Y / 2, 0)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = head
	weld.Part1 = part
	weld.Parent = part
	part.Parent = character

	local highlight = Instance.new("Highlight")
	highlight.FillColor = THIEF_RED
	highlight.OutlineColor = Color3.new(1, 1, 1)
	highlight.FillTransparency = 0.6
	highlight.Parent = character

	carry.Part = part
	carry.Highlight = highlight
	carry.Started = os.clock()
	carries[thief] = carry
	thief:SetAttribute("Carrying", Config.CrystalTitle(carry.T, carry.M))
	Heist.UpdateSpeed(thief)
	return true
end

local function endCarry(thief)
	local carry = carries[thief]
	if not carry then
		return nil
	end
	carries[thief] = nil
	if carry.Part then
		carry.Part:Destroy()
	end
	if carry.Highlight then
		carry.Highlight:Destroy()
	end
	if thief.Parent then
		thief:SetAttribute("Carrying", nil)
		Heist.UpdateSpeed(thief)
	end
	if carry.Owner and carry.Owner.Parent then
		carry.Owner:SetAttribute("BeingRobbed", math.max(0, (carry.Owner:GetAttribute("BeingRobbed") or 1) - 1))
	end
	return carry
end

-- Free crystals (meteors, dropped meteor loot) ------------------------------------
local freeFolder

function Heist.SpawnFree(typeId, mutation, position, lifetime)
	local part = Visuals.Crystal(typeId, mutation, { Spin = true, MaxDistance = 150 })
	part.CFrame = CFrame.new(position + Vector3.new(0, part.Size.Y / 2 + 0.8, 0))
	local beacon = Visuals.Part({
		Name = "Beacon",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(120, 1.2, 1.2),
		CFrame = CFrame.new(position + Vector3.new(0, 60, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = part.Color,
		Material = Enum.Material.Neon,
		Transparency = 0.5,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Parent = part,
	})
	beacon.CastShadow = false
	local prompt = Visuals.Prompt(part, "Grab", Config.CrystalTitle(typeId, mutation), 0.5, 10)
	local taken = false
	prompt.Triggered:Connect(function(player)
		if taken or carries[player] or not Plots.Get(player) then
			return
		end
		if (player:GetAttribute("StunnedUntil") or 0) > Workspace:GetServerTimeNow() then
			return
		end
		if not startCarry(player, { Kind = "Free", T = typeId, M = mutation }) then
			return -- e.g. died this frame: leave the crystal for someone else
		end
		taken = true
		part:Destroy()
		Economy.Toast(player, "You grabbed a " .. Config.CrystalTitle(typeId, mutation) .. "! Run home before someone bonks you!")
	end)
	part.Parent = freeFolder
	task.delay(lifetime or 60, function()
		if not taken then
			part:Destroy()
		end
	end)
	return part
end

-- Drop whatever `thief` carries: stolen crystals snap back home, free ones fall where they are.
function Heist.Drop(thief, reason)
	local carry = carries[thief]
	if not carry then
		return
	end
	local root = thief.Character and thief.Character:FindFirstChild("HumanoidRootPart")
	local position = root and root.Position
	endCarry(thief)
	local title = Config.CrystalTitle(carry.T, carry.M)
	if carry.Kind == "Steal" then
		if carry.Owner.Parent then
			Plots.SetCarried(carry.Owner, carry.Pad, false)
			Economy.Toast(carry.Owner, "Your " .. title .. " is back home!")
		end
	elseif position then
		Heist.SpawnFree(carry.T, carry.M, Vector3.new(position.X, 0, position.Z), 45)
	end
	if thief.Parent then
		local messages = {
			bonk = "BONKED! You dropped the " .. title .. ".",
			lock = "The base locked! You dropped the " .. title .. ".",
		}
		Economy.Toast(thief, messages[reason] or ("You lost the " .. title .. "."))
	end
end

local function secure(thief)
	local carry = endCarry(thief)
	if not carry then
		return
	end
	local data = DataService.Get(thief)
	local title = Config.CrystalTitle(carry.T, carry.M)
	if carry.Kind == "Steal" then
		local victim = carry.Owner
		local victimData = victim and victim.Parent and DataService.Get(victim)
		local key = tostring(carry.Pad)
		local current = victimData and victimData.Crystals[key]
		if not current or current.T ~= carry.T or current.M ~= carry.M then
			return -- the victim's data changed (should not happen); grant nothing
		end
		victimData.Crystals[key] = nil
		victimData.TimesRobbed += 1
		Plots.SetCarried(victim, carry.Pad, false)
		Economy.Push(victim)
		giveCrystal(thief, carry.T, carry.M)
		if data then
			data.Steals += 1
			Economy.SyncLeaderstats(thief)
			Cosmetics.OnSteal(thief)
			Quests.Progress(thief, "Steal", 1)
		end
		Economy.OfferPass(victim, "LongLock", "Robbed! Long Lock keeps your base sealed twice as long.", 120)
		local rarity = Config.Rarities[Config.Crystals[carry.T].Rarity]
		Economy.Feed(thief.DisplayName .. " stole " .. victim.DisplayName .. "'s " .. title .. "!", rarity.Color)
		notify(victim, { Type = "Robbed", Text = thief.DisplayName .. " stole your " .. title .. "! Get it back!" })
		notify(thief, { Type = "Secured", Text = "STOLEN! " .. title .. " is yours!" })
		-- A happy moment: once per session, a friendly reminder to rate the game (no reward: Roblox
		-- doesn't allow rewards for ratings, and honest ratings are the ones that last).
		if not rateAsked[thief] then
			rateAsked[thief] = true
			task.delay(4, function()
				-- Skip it if the player is busy (carrying again or being robbed): it shares the banner slot.
				if thief.Parent and not carries[thief] and (thief:GetAttribute("BeingRobbed") or 0) == 0 then
					notify(thief, { Type = "Rate" })
				else
					rateAsked[thief] = nil -- try again after the next steal
				end
			end)
		end
		-- Save both sides right away so a crash can't undo half of the trade.
		task.spawn(DataService.Save, victim)
		task.spawn(DataService.Save, thief)
	else
		giveCrystal(thief, carry.T, carry.M)
		notify(thief, { Type = "Secured", Text = title .. " secured!" })
		if Config.AnnounceRarity[Config.Crystals[carry.T].Rarity] then
			Economy.Feed(thief.DisplayName .. " brought home a " .. title .. "!", Config.Rarities[Config.Crystals[carry.T].Rarity].Color)
		end
	end
end

-- Prompts on crystals inside bases -------------------------------------------------
local function sell(player, plot, index)
	local data = DataService.Get(player)
	local crystal = data and data.Crystals[tostring(index)]
	if not crystal or (plot.Carried and plot.Carried[index]) then
		return
	end
	local refund = math.floor(Config.CrystalPrice(crystal.T, crystal.M) * Config.SellRefund)
	data.Crystals[tostring(index)] = nil
	Plots.RenderPad(player, index)
	Economy.AddCoins(player, refund)
	Economy.Toast(player, "Sold " .. Config.CrystalTitle(crystal.T, crystal.M) .. " for " .. Format.Number(refund) .. " cash.")
end

local function steal(thief, plot, index)
	local victim = plot.Owner
	if not victim or victim == thief or not Plots.Get(thief) then
		return
	end
	if carries[thief] then
		return Economy.Toast(thief, "You're already carrying a crystal! Take it home first.")
	end
	if (thief:GetAttribute("StunnedUntil") or 0) > Workspace:GetServerTimeNow() then
		return
	end
	if Plots.IsLocked(plot) then
		return Economy.Toast(thief, "This base is locked!")
	end
	local shield = Plots.ShieldLeft(plot)
	if shield > 0 then
		return Economy.Toast(thief, victim.DisplayName .. " is new here. Their base is shielded for " .. Format.Time(shield) .. ".")
	end
	local victimData = DataService.Get(victim)
	local crystal = victimData and victimData.Crystals[tostring(index)]
	if not crystal or (plot.Carried and plot.Carried[index]) then
		return
	end
	if not Economy.FreePad(thief) then
		Economy.OfferMorePads(thief)
		return Economy.Toast(thief, "Your base is full! Sell a crystal or buy a pad first.")
	end
	local root = rootOf(thief)
	local pad = plot.Pads[index]
	if not root or (root.Position - pad.Position).Magnitude > 16 then
		return
	end

	if not startCarry(thief, { Kind = "Steal", Owner = victim, Pad = index, T = crystal.T, M = crystal.M }) then
		return
	end
	Plots.SetCarried(victim, index, true)
	victim:SetAttribute("BeingRobbed", (victim:GetAttribute("BeingRobbed") or 0) + 1)
	local title = Config.CrystalTitle(crystal.T, crystal.M)
	-- Fair play: a shielded new player who starts robbing gives up their own shield.
	local thiefData = DataService.Get(thief)
	if thiefData and thiefData.PlaySeconds < Config.NewPlayerShield then
		thiefData.PlaySeconds = Config.NewPlayerShield
		Economy.Toast(thief, "Your new-player shield is off now that you're stealing. Guard your base!")
	end
	Economy.Toast(thief, "You grabbed the " .. title .. "! RUN HOME!")
	notify(victim, { Type = "Alarm", Thief = thief.DisplayName, Text = thief.DisplayName .. " is stealing your " .. title .. "! BONK them!" })
	Economy.Offer(victim, "InstantLock", "THIEF! Lock your base right now so nobody else gets in.", 30)
end

function Heist.ClearPlayer(player)
	rateAsked[player] = nil
	-- Leaving while carrying: stolen crystals go home, free ones drop.
	if carries[player] then
		Heist.Drop(player, "left")
	end
	-- Thieves carrying from a leaving owner: cancel (the crystal stays in the owner's saved data).
	for thief, carry in carries do
		if carry.Owner == player then
			endCarry(thief)
			Economy.Toast(thief, "The owner left, so the crystal vanished.")
		end
	end
end

function Heist.Init()
	freeFolder = Instance.new("Folder")
	freeFolder.Name = "FreeCrystals"
	freeFolder.Parent = World.Dynamic

	-- A lock pushes intruders out; anyone carrying a crystal drops it first so the lock never helps them escape.
	Plots.OnIntruderPushed = function(player)
		if carries[player] then
			Heist.Drop(player, "lock")
		end
	end

	Plots.OnCrystalPrompt = function(player, plot, index)
		if plot.Owner == player then
			sell(player, plot, index)
		else
			steal(player, plot, index)
		end
	end

	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulator += dt
		if accumulator < 0.1 then
			return
		end
		accumulator = 0
		for thief, carry in carries do
			local root = rootOf(thief)
			local plot = Plots.Get(thief)
			if not root or not plot then
				Heist.Drop(thief, "died")
			elseif os.clock() - carry.Started > Config.CarryTimeout then
				Heist.Drop(thief, "timeout")
			elseif World.InPlot(plot, root.Position) then
				secure(thief)
			end
		end
	end)

end

function Heist.SetupPlayer(player)
	player.CharacterRemoving:Connect(function()
		if carries[player] then
			Heist.Drop(player, "died")
		end
	end)
end

return Heist

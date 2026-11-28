-- Things to do all over the map: launch pads on every path, speed strips, a home portal,
-- the Sky Tower parkour with a free chest, cash shards to hunt, and the free Lucky Wheel.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)
local Economy = require(script.Parent.Economy)
local Heist = require(script.Parent.Heist)
local Plots = require(script.Parent.Plots)
local Quests = require(script.Parent.Quests)
local Visuals = require(script.Parent.Visuals)
local World = require(script.Parent.World)

local MapFeatures = {}

local folder
local rng = Random.new()
local lastHome = {} -- [Player] = os.clock()

local function part(props)
	props.Parent = props.Parent or folder
	return Visuals.Part(props)
end

local function playerFromHit(hit)
	local character = hit and hit.Parent
	local player = character and Players:GetPlayerFromCharacter(character)
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if player and humanoid and humanoid.Health > 0 then
		return player
	end
	return nil
end

local function incomeOf(player)
	return Economy.BaseIncome(player) * Economy.GetMultiplier(player)
end

local function giveRandomCrystal(player, rarity)
	local data = DataService.Get(player)
	local pad = Economy.FreePad(player)
	local options = Config.CrystalsByRarity[rarity]
	local typeId = options[rng:NextInteger(1, #options)]
	if data and pad then
		data.Crystals[tostring(pad)] = { T = typeId, M = "" }
		Plots.RenderPad(player, pad)
		return Config.Crystals[typeId].Name
	end
	-- Base full: pay the crystal's price instead.
	Economy.AddCoins(player, Config.CrystalPrice(typeId, ""))
	return Format.Number(Config.CrystalPrice(typeId, "")) .. " cash (base full)"
end

-- Launch pads + speed strips along every path --------------------------------------------
local function buildPads(plots)
	for _, plot in plots do
		local gate = plot.CFrame * Vector3.new(0, 0, -World.PlotHalf)
		local outward = Vector3.new(gate.X, 0, gate.Z).Unit
		-- Launch pad at the hub end of the path: flings you toward that base.
		local launchAt = outward * 64
		local launch = part({
			Name = "LaunchPad", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.6, 8, 8),
			CFrame = CFrame.new(launchAt + Vector3.new(0, 0.35, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(255, 80, 200), Material = Enum.Material.Neon, CanCollide = false,
		})
		launch:SetAttribute("Up", 70) -- tuned to land just outside the gate (about radius 100)
		launch:SetAttribute("Forward", outward * 45)
		CollectionService:AddTag(launch, "JumpPad")
		Visuals.Billboard(launch, { { "🚀 LAUNCH", Color3.new(1, 1, 1), 22 } }, 3, 140, 60)

		-- Speed strip near the gate end (both directions).
		local stripAt = outward * 96
		local strip = part({
			Name = "SpeedStrip", Size = Vector3.new(10, 0.35, 8),
			CFrame = CFrame.lookAt(stripAt + Vector3.new(0, 0.3, 0), stripAt + outward + Vector3.new(0, 0.3, 0)),
			Color = Color3.fromRGB(80, 255, 255), Material = Enum.Material.Neon, CanCollide = false,
		})
		strip.Touched:Connect(function(hit)
			local player = playerFromHit(hit)
			if player then
				local untilTime = Workspace:GetServerTimeNow() + Config.SpeedPadSeconds
				if (player:GetAttribute("SpeedBoostUntil") or 0) < untilTime - 0.5 then
					player:SetAttribute("SpeedBoostUntil", untilTime)
					Heist.UpdateSpeed(player)
					task.delay(Config.SpeedPadSeconds + 0.05, function()
						if player.Parent then
							Heist.UpdateSpeed(player)
						end
					end)
				end
			end
		end)
	end
	-- Two big bounce pads in the hub, just for fun.
	for _, position in { Vector3.new(-36, 0, -30), Vector3.new(36, 0, -30) } do
		local pad = part({
			Name = "BouncePad", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.8, 7, 7),
			CFrame = CFrame.new(position + Vector3.new(0, 0.7, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(255, 230, 60), Material = Enum.Material.Neon, CanCollide = false,
		})
		pad:SetAttribute("Up", Config.JumpPadPower)
		CollectionService:AddTag(pad, "JumpPad")
	end
end

-- Home portal + "Go home" button -----------------------------------------------------------
local function goHome(player)
	if Heist.IsCarrying(player) then
		return Economy.Toast(player, "You can't teleport while carrying a crystal. Run!")
	end
	if lastHome[player] and os.clock() - lastHome[player] < Config.HomeCooldown then
		return Economy.Toast(player, "Home portal recharging: " .. math.ceil(Config.HomeCooldown - (os.clock() - lastHome[player])) .. "s")
	end
	if not Plots.Get(player) then
		return
	end
	lastHome[player] = os.clock()
	Plots.SendHome(player)
end

local function buildPortal()
	local position = Vector3.new(24, 0, -34)
	local ring = part({
		Name = "HomePortal", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1, 10, 10),
		CFrame = CFrame.new(position + Vector3.new(0, 5.5, 0)) * CFrame.Angles(0, math.rad(90), 0),
		Color = Color3.fromRGB(90, 255, 150), Material = Enum.Material.ForceField, CanCollide = false,
	})
	part({
		Name = "PortalBase", Size = Vector3.new(10, 0.6, 4), Position = position + Vector3.new(0, 0.3, 0),
		Color = Color3.fromRGB(90, 255, 150), Material = Enum.Material.Neon,
	})
	Visuals.Billboard(ring, { { "🏠 HOME PORTAL", Color3.new(1, 1, 1), 28 }, { "Teleport to your base", Color3.fromRGB(190, 255, 210), 20 } }, 7, 240, 120)
	Visuals.Prompt(ring, "Go home", "", 0, 10).Triggered:Connect(goHome)
end

-- Sky Tower --------------------------------------------------------------------------------
local function claimTower(player)
	local data = DataService.Get(player)
	if not data then
		return
	end
	local wait = Config.TowerCooldown - (os.time() - (data.LastTower or 0))
	if wait > 0 then
		return Economy.Toast(player, "The chest refills for you in " .. Format.Time(wait) .. ". Climb again later!")
	end
	data.LastTower = os.time()
	local cash = math.max(Config.TowerMinCash, math.floor(incomeOf(player) * Config.TowerIncomeSeconds))
	Economy.AddCoins(player, cash)
	local extra = ""
	if rng:NextNumber() < 0.25 then
		extra = " + " .. giveRandomCrystal(player, "Epic")
	end
	Economy.Toast(player, "🏆 Sky Tower chest: +" .. Format.Number(cash) .. " cash" .. extra .. "!")
	Economy.Feed(player.DisplayName .. " conquered the Sky Tower!", Color3.fromRGB(150, 220, 255))
	Quests.Progress(player, "Tower", 1)
end

local function buildTower()
	local center = World.TowerCenter
	local height = 88
	part({ Name = "TowerPillar", Size = Vector3.new(6, height, 6), Position = center + Vector3.new(0, height / 2, 0), Color = Color3.fromRGB(70, 60, 120), Material = Enum.Material.Slate })
	local steps = 20
	for i = 1, steps do
		local angle = i * math.rad(40)
		local position = center + Vector3.new(math.cos(angle) * 9, i * (height / steps) - 1, math.sin(angle) * 9)
		local size = i % 3 == 0 and 4 or 5
		local step = part({
			Name = "TowerStep", Size = Vector3.new(size, 1, size), CFrame = CFrame.new(position) * CFrame.Angles(0, -angle, 0),
			Color = Color3.fromHSV((i / steps) % 1, 0.65, 1), Material = Enum.Material.Neon,
		})
		if i % 5 == 0 then
			Visuals.Billboard(step, { { math.floor(i / steps * 100) .. "%", Color3.new(1, 1, 1), 20 } }, 2, 80, 60)
		end
	end
	-- Round deck of radius 5: it must stay inside the steps' inner edge (radius 6.5), or the last
	-- steps end up underneath it with no headroom.
	local deck = part({
		Name = "TowerDeck", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1, 10, 10),
		CFrame = CFrame.new(center + Vector3.new(0, height + 0.5, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(255, 215, 80), Material = Enum.Material.Neon,
	})
	local chest = part({ Name = "TowerChest", Size = Vector3.new(3, 2, 2), Position = deck.Position + Vector3.new(0, 1.5, 0), Color = Color3.fromRGB(150, 90, 40), Material = Enum.Material.Wood })
	part({ Name = "TowerLid", Size = Vector3.new(3.2, 0.6, 2.2), Position = chest.Position + Vector3.new(0, 1.3, 0), Color = Color3.fromRGB(255, 210, 60), Material = Enum.Material.Neon })
	local sparkles = Instance.new("Sparkles")
	sparkles.Parent = chest
	Visuals.Billboard(chest, { { "🏆 FREE CHEST", Color3.new(1, 1, 1), 26 }, { "Refills every 15 minutes", Color3.fromRGB(255, 230, 150), 18 } }, 4, 220, 80)
	Visuals.Prompt(chest, "Claim", "Sky Tower chest", 0.3, 10).Triggered:Connect(claimTower)
	local sign = part({ Name = "TowerSign", Size = Vector3.new(1, 1, 1), Position = center + Vector3.new(0, 14, 0), Transparency = 1, CanCollide = false })
	Visuals.Billboard(sign, { { "🗼 SKY TOWER", Color3.fromRGB(150, 220, 255), 40 }, { "Climb to the top for a free chest!", Color3.new(1, 1, 1), 22 } }, 0, 360, 260)
end

-- Cash shards --------------------------------------------------------------------------------
local shards = 0
local function shardSpot(plots)
	for _ = 1, 40 do
		local p = Vector3.new(rng:NextNumber(-200, 200), 0, rng:NextNumber(-200, 200))
		local r = p.Magnitude
		local ok = r > 58 and r < 205 and (p - World.TowerCenter).Magnitude > 16
		if ok then
			for _, plot in plots do
				if World.InPlot(plot, p, 3) then
					ok = false
					break
				end
			end
		end
		if ok then
			return p
		end
	end
	return nil
end

local function spawnShard(plots)
	local p = shardSpot(plots)
	if not p then
		return
	end
	shards += 1
	local shard = part({
		Name = "CashShard", Size = Vector3.new(1.2, 2, 1.2), CFrame = CFrame.new(p + Vector3.new(0, 2.5, 0)) * CFrame.Angles(math.rad(45), 0, math.rad(45)),
		Color = Color3.fromRGB(90, 255, 140), Material = Enum.Material.Neon, CanCollide = false,
	})
	CollectionService:AddTag(shard, "Bob")
	local sparkles = Instance.new("Sparkles")
	sparkles.SparkleColor = shard.Color
	sparkles.Parent = shard
	local light = Instance.new("PointLight")
	light.Color = shard.Color
	light.Range = 10
	light.Parent = shard
	local taken = false
	shard.Touched:Connect(function(hit)
		local player = not taken and playerFromHit(hit)
		if player and Plots.Get(player) then
			taken = true
			shards -= 1
			local cash = math.max(Config.ShardMinCash, math.floor(incomeOf(player) * Config.ShardIncomeSeconds))
			Economy.AddCoins(player, cash)
			Remotes.Notify:FireClient(player, { Type = "Collect", Amount = cash, Position = shard.Position })
			Quests.Progress(player, "Shard", 1)
			shard:Destroy()
		end
	end)
	task.delay(180, function()
		if not taken then
			taken = true
			shards -= 1
			shard:Destroy()
		end
	end)
end

-- Lucky Wheel (free only; odds shown on the wheel) ---------------------------------------
local wheel = { Spinning = false }

local function wheelOdds()
	local total = 0
	for _, slice in Config.WheelSlices do
		total += slice.Weight
	end
	return total
end

local function placeWheel(angle)
	local n = #Config.WheelSlices
	for i, slicePart in wheel.Slices do
		slicePart.CFrame = wheel.Center * CFrame.Angles(0, 0, angle + (i - 1) / n * math.pi * 2) * CFrame.new(0, 3.6, 0)
	end
end

local function spin(player)
	local data = DataService.Get(player)
	if not data or not Plots.Get(player) then
		return
	end
	local wait = Config.SpinCooldown - (os.time() - (data.LastSpin or 0))
	if wait > 0 then
		return Economy.Toast(player, "Your next free spin is in " .. Format.Time(wait) .. ".")
	end
	if wheel.Spinning then
		return Economy.Toast(player, "Someone is spinning! Try again in a few seconds.")
	end
	data.LastSpin = os.time()
	wheel.Spinning = true

	-- Pick the result first, then animate the wheel so that slice stops under the pointer.
	local list = {}
	for i, slice in Config.WheelSlices do
		table.insert(list, { i, slice.Weight })
	end
	local index = Config.RollWeighted(rng, list)
	local slice = Config.WheelSlices[index]
	local n = #Config.WheelSlices

	-- Grant the prize right away (so leaving mid-spin never loses it); only the toast waits for the wheel.
	local text
	if slice.Kind == "Cash" then
		local cash = math.max(slice.Min, math.floor(incomeOf(player) * slice.IncomeSeconds))
		Economy.AddCoins(player, cash)
		text = "+" .. Format.Number(cash) .. " cash"
	elseif slice.Kind == "Boost" then
		data.BoostUntil = math.max(os.time(), data.BoostUntil) + slice.Seconds
		text = "2x income for " .. math.floor(slice.Seconds / 60) .. " minutes"
	else
		text = giveRandomCrystal(player, slice.Rarity)
	end
	Quests.Progress(player, "Spin", 1)
	Economy.Push(player)

	local finalAngle = -((index - 1) / n) * math.pi * 2 + math.pi * 2 * 5 -- five full turns, then land
	local start = wheel.Angle % (math.pi * 2)
	local duration = 4
	local began = os.clock()
	local connection
	connection = RunService.Heartbeat:Connect(function()
		local alpha = math.min(1, (os.clock() - began) / duration)
		local eased = 1 - (1 - alpha) ^ 3
		wheel.Angle = start + (finalAngle - start) * eased
		placeWheel(wheel.Angle)
		if alpha >= 1 then
			connection:Disconnect()
			wheel.Spinning = false
			if not player.Parent then
				return
			end
			Economy.Toast(player, "🎡 Lucky Wheel: " .. text .. "!")
			if slice.Kind == "Crystal" and slice.Rarity ~= "Rare" then
				Economy.Feed(player.DisplayName .. " won a " .. slice.Name .. " on the Lucky Wheel!", slice.Color)
			end
		end
	end)
end

local function buildWheel()
	-- At 112.5°, halfway between the paths to plots 3 and 4 (paths run along multiples of 45°).
	local angle = math.rad(112.5)
	local position = Vector3.new(math.cos(angle) * 44, 9, math.sin(angle) * 44)
	wheel.Center = CFrame.lookAt(position, Vector3.new(0, 9, -22)) -- local -Z faces the spawn
	wheel.Angle = 0
	part({
		Name = "WheelDisc", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.8, 15, 15),
		CFrame = wheel.Center * CFrame.new(0, 0, 0.6) * CFrame.Angles(0, math.rad(90), 0),
		Color = Color3.fromRGB(30, 30, 45), Material = Enum.Material.SmoothPlastic,
	})
	part({ Name = "WheelStand", Size = Vector3.new(2, 9, 2), CFrame = wheel.Center * CFrame.new(0, -4.5, 1.5), Color = Color3.fromRGB(60, 60, 80), Material = Enum.Material.Metal })
	local total = wheelOdds()
	wheel.Slices = {}
	local oddsLines = { { "🎡 LUCKY WHEEL", Color3.new(1, 1, 1), 34 }, { "FREE spin every 20 minutes", Color3.fromRGB(255, 230, 150), 20 } }
	for i, slice in Config.WheelSlices do
		local slicePart = part({ Name = "WheelSlice", Size = Vector3.new(2.6, 6.4, 0.5), Color = slice.Color, Material = Enum.Material.Neon, CanCollide = false })
		Visuals.Billboard(slicePart, { { slice.Name, Color3.new(1, 1, 1), 18 } }, 0, 110, 70)
		wheel.Slices[i] = slicePart
		table.insert(oddsLines, { string.format("%s: %.0f%%", slice.Name, slice.Weight / total * 100), slice.Color, 18 })
	end
	placeWheel(0)
	local pointer = part({
		Name = "WheelPointer", Size = Vector3.new(1.2, 2, 1.2), CFrame = wheel.Center * CFrame.new(0, 8.4, -0.6) * CFrame.Angles(0, 0, math.rad(45)),
		Color = Color3.new(1, 1, 1), Material = Enum.Material.Neon,
	})
	Visuals.Billboard(pointer, oddsLines, 5, 240, 120)
	local button = part({ Name = "WheelButton", Size = Vector3.new(6, 1, 4), CFrame = wheel.Center * CFrame.new(0, -8.5, -6), Color = Color3.fromRGB(255, 80, 120), Material = Enum.Material.Neon })
	Visuals.Prompt(button, "Spin (free)", "Lucky Wheel", 0.3, 10).Triggered:Connect(spin)
end

function MapFeatures.ClearPlayer(player)
	lastHome[player] = nil
end

function MapFeatures.Init(plots)
	folder = Instance.new("Folder")
	folder.Name = "Fun"
	folder.Parent = Workspace:FindFirstChild("World") or Workspace
	buildPads(plots)
	buildPortal()
	buildTower()
	buildWheel()
	Remotes.GoHome.OnServerEvent:Connect(goHome)
	task.spawn(function()
		while true do
			if shards < Config.ShardMax then
				spawnShard(plots)
			end
			task.wait(Config.ShardInterval)
		end
	end)
end

return MapFeatures

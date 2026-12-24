-- The lobby, built in code: spawn plaza, battle pads, story portal, Part Forge, Paint Shop,
-- training grounds, the Star Road path, daily chest, leaderboard and the Robux shop stall.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)
local Combat = require(script.Parent.Combat)
local Npc = require(script.Parent.Npc)
local Profile = require(script.Parent.Profile)
local Visuals = require(script.Parent.Visuals)
local Weapons = require(script.Parent.Weapons)
local Ads = require(script.Parent.Ads)
local WorldBoard = require(script.Parent.WorldBoard)

local P = Visuals.Part
local Sign = Visuals.Sign

local Lobby = {}

local root -- Model "Lobby"

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local function anchor(position, parent)
	return P({ Name = "Anchor", Size = Vector3.new(1, 1, 1), Transparency = 1, CanCollide = false, CanQuery = false, CFrame = CFrame.new(position), Parent = parent or root })
end

local function prompt(part, action, objectText, onTrigger, distance)
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = action
	pp.ObjectText = objectText or ""
	pp.HoldDuration = 0
	pp.MaxActivationDistance = distance or 10
	pp.RequiresLineOfSight = false
	pp.KeyboardKeyCode = Enum.KeyCode.R -- E is the heavy attack, so prompts use R
	pp.GamepadKeyCode = Enum.KeyCode.ButtonL3
	pp.Parent = part
	pp.Triggered:Connect(function(player)
		if DataService.Get(player) then
			onTrigger(player)
		end
	end)
	return pp
end

local function openPanel(player, panel)
	Remotes.Notify:FireClient(player, { Type = "Open", Panel = panel })
end

local function lighting()
	-- Golden-hour light with real shadows (Future lighting is set in default.project.json).
	Lighting.ClockTime = 15.3
	Lighting.GeographicLatitude = 35
	Lighting.Brightness = 3.2
	Lighting.ExposureCompensation = 0.35
	Lighting.OutdoorAmbient = rgb(150, 148, 160)
	Lighting.Ambient = rgb(96, 94, 106)
	Lighting.GlobalShadows = true
	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Density = 0.24
	atmosphere.Offset = 0.25
	atmosphere.Color = rgb(235, 222, 205)
	atmosphere.Decay = rgb(200, 180, 200)
	atmosphere.Glare = 0.35
	atmosphere.Haze = 0.8
	atmosphere.Parent = Lighting
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Saturation = 0.05
	cc.Contrast = 0.12
	cc.TintColor = rgb(255, 246, 236)
	cc.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.35
	bloom.Size = 24
	bloom.Threshold = 1.9
	bloom.Parent = Lighting
	local rays = Instance.new("SunRaysEffect")
	rays.Intensity = 0.06
	rays.Spread = 0.6
	rays.Parent = Lighting
	local dof = Instance.new("DepthOfFieldEffect")
	dof.FarIntensity = 0.12
	dof.FocusDistance = 40
	dof.InFocusRadius = 90
	dof.NearIntensity = 0
	dof.Parent = Lighting
end

local function pedestal(position, color, parent)
	P({ Name = "Pedestal", Shape = Enum.PartType.Cylinder, Size = Vector3.new(3, 5.5, 5.5), CFrame = CFrame.new(position + Vector3.new(0, 1.5, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = rgb(50, 50, 70), Material = Enum.Material.Marble, Parent = parent })
	return P({ Name = "PedestalTop", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 5.8, 5.8), CFrame = CFrame.new(position + Vector3.new(0, 3.1, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = color, Material = Enum.Material.Neon, Parent = parent })
end

-- Spawn plaza ---------------------------------------------------------------------------------------------
local function plaza()
	P({ Name = "Plaza", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 70, 70), CFrame = CFrame.new(0, 0.2, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = rgb(222, 218, 212), Material = Enum.Material.Pavement, Parent = root })
	P({ Name = "PlazaRing", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 73, 73), CFrame = CFrame.new(0, 0.1, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = rgb(95, 85, 140), Material = Enum.Material.SmoothPlastic, Parent = root }) -- a soft rim, below the plaza top so it never flickers
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "MixSpawn"
	spawn.Size = Vector3.new(12, 1, 12)
	spawn.CFrame = CFrame.new(0, 0.5, 0)
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Color = rgb(58, 56, 66)
	spawn.Material = Enum.Material.DiamondPlate
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Parent = root
	local decal = spawn:FindFirstChildOfClass("Decal")
	if decal then
		decal:Destroy()
	end
	-- Paths to every zone
	local paths = {
		{ Vector3.new(0, 0.25, -45), Vector3.new(10, 0.3, 30), rgb(70, 66, 78) }, -- battle
		{ Vector3.new(45, 0.25, 0), Vector3.new(30, 0.3, 10), rgb(70, 66, 78) }, -- forge
		{ Vector3.new(-45, 0.25, 0), Vector3.new(30, 0.3, 10), rgb(70, 66, 78) }, -- training
		{ Vector3.new(0, 0.25, 42), Vector3.new(10, 0.3, 16), rgb(70, 66, 78) }, -- star road
	}
	for _, p in paths do
		P({ Name = "Path", Size = p[2], CFrame = CFrame.new(p[1]), Color = p[3], Material = Enum.Material.Slate, Transparency = 0, Parent = root })
	end
	-- The SMASH logo over the plaza, taking turns between its three colors.
	local title = anchor(Vector3.new(0, 30, -30))
	local board = Instance.new("BillboardGui")
	board.Name = "Logo"
	board.Size = UDim2.fromScale(30, 20)
	board.LightInfluence = 0
	board.MaxDistance = 500
	board.Adornee = title
	board.Parent = title
	local logo = Instance.new("ImageLabel")
	logo.Size = UDim2.fromScale(1, 1)
	logo.BackgroundTransparency = 1
	logo.ScaleType = Enum.ScaleType.Fit
	logo.Image = Config.Logos[1]
	logo.Parent = board
	task.spawn(function()
		local i = 1
		while board.Parent do
			task.wait(12)
			i = i % #Config.Logos + 1
			logo.Image = Config.Logos[i]
		end
	end)
	local sub = anchor(Vector3.new(0, 19, -30))
	Sign(sub, "Build your fighter from parts. Smash everyone off the stage!", rgb(230, 230, 255), UDim2.fromOffset(700, 40), Vector3.zero, 40)
	-- Signposts
	local posts = {
		{ Vector3.new(0, 8, -24), "⚔️ BATTLE ⬆" },
		{ Vector3.new(24, 8, 0), "🔧 PART FORGE ➡" },
		{ Vector3.new(-24, 8, 0), "⬅ 🎯 TRAINING" },
		{ Vector3.new(0, 8, 24), "⭐ STAR ROAD ⬇" },
	}
	for _, post in posts do
		P({ Name = "Post", Size = Vector3.new(0.6, 7, 0.6), CFrame = CFrame.new(post[1] - Vector3.new(0, 4.5, 0)), Color = rgb(120, 85, 50), Material = Enum.Material.Wood, Parent = root })
		Sign(anchor(post[1]), post[2], Color3.new(1, 1, 1), UDim2.fromOffset(260, 50), Vector3.zero, 40)
	end
	return CFrame.new(0, 4, 0)
end

-- Battle zone: queue pads + story portal -------------------------------------------------------------------
local function battleZone()
	local center = Vector3.new(0, 0, -80)
	P({ Name = "BattleFloor", Size = Vector3.new(264, 0.4, 56), CFrame = CFrame.new(center + Vector3.new(-47, 0.2, 0)), Color = rgb(52, 50, 60), Material = Enum.Material.Slate, Parent = root })
	local pads = {}
	local function makePad(mode, x, color, title)
		local pos = center + Vector3.new(x, 0.5, 4)
		local pad = P({ Name = mode .. "Pad", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.6, 16, 16), CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)), Color = color, Material = Enum.Material.Neon, Parent = root })
		P({ Name = "PadRim", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5, 18, 18), CFrame = CFrame.new(pos - Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = rgb(30, 30, 40), Material = Enum.Material.Metal, Parent = root })
		for i = 0, 3 do
			local a = math.rad(i * 90 + 45)
			P({ Name = "PadPillar", Size = Vector3.new(1.2, 14, 1.2), CFrame = CFrame.new(pos + Vector3.new(math.cos(a) * 10, 7, math.sin(a) * 10)), Color = color, Material = Enum.Material.Neon, Parent = root })
		end
		local label = Sign(anchor(pos + Vector3.new(0, 12, 0)), title, Color3.new(1, 1, 1), UDim2.fromOffset(320, 120), Vector3.zero)
		pads[mode] = { Part = pad, Label = label }
	end
	makePad("Ranked", -26, rgb(255, 60, 90), "1v1 RANKED")
	makePad("FFA", 26, rgb(60, 150, 255), "FREE-FOR-ALL")
	makePad("Raid", 58, rgb(255, 120, 40), "BOSS RAID")
	makePad("Chaos", -58, rgb(170, 90, 255), "CHAOS FFA")
	makePad("KotH", -90, rgb(255, 205, 70), "KING OF THE HILL")
	makePad("Duo", -122, rgb(80, 220, 140), "2v2 TEAMS")
	makePad("Tag", -154, rgb(90, 200, 255), "TAG TEAM")
	Sign(anchor(center + Vector3.new(-26, 17, 4)), "🏆 Win trophies, climb Bronze ➜ Champion", rgb(255, 210, 80), UDim2.fromOffset(360, 36), Vector3.zero, 22)
	Sign(anchor(center + Vector3.new(26, 17, 4)), "💥 Up to 4 players, last one standing wins", rgb(150, 210, 255), UDim2.fromOffset(360, 36), Vector3.zero, 22)

	-- Story portal
	local portalPos = center + Vector3.new(0, 0, -18)
	for i = 0, 15 do
		local a = math.rad(i * (360 / 16))
		P({ Name = "PortalRing", Size = Vector3.new(2, 2, 2), CFrame = CFrame.new(portalPos + Vector3.new(math.cos(a) * 9, 10 + math.sin(a) * 9, 0)), Color = rgb(170, 80, 255), Material = Enum.Material.Neon, Parent = root })
	end
	P({ Name = "PortalCore", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5, 16, 16), CFrame = CFrame.new(portalPos + Vector3.new(0, 10, 0)) * CFrame.Angles(0, math.rad(90), 0), Color = rgb(120, 40, 220), Material = Enum.Material.Neon, Transparency = 0.45, CanCollide = false, Parent = root })
	local portalStand = pedestal(portalPos + Vector3.new(0, 0, 5), rgb(170, 80, 255), root)
	Sign(anchor(portalPos + Vector3.new(0, 22, 0)), "📖 STORY MODE\nThe Scrapyard Saga", rgb(220, 180, 255), UDim2.fromOffset(340, 90), Vector3.zero)
	prompt(portalStand, "Open Story", "Story Portal", function(player)
		openPanel(player, "Story")
	end)
	return pads
end

-- Part Forge + Paint Shop --------------------------------------------------------------------------------------
local function forge()
	local center = Vector3.new(88, 0, 0)
	local folder = Instance.new("Folder")
	folder.Name = "Forge"
	folder.Parent = root
	P({ Name = "ForgeFloor", Size = Vector3.new(80, 0.4, 84), CFrame = CFrame.new(center + Vector3.new(0, 0.2, 8)), Color = rgb(90, 60, 40), Material = Enum.Material.WoodPlanks, Parent = folder })
	P({ Name = "ForgeBackWall", Size = Vector3.new(2, 24, 84), CFrame = CFrame.new(center + Vector3.new(40, 12, 8)), Color = rgb(70, 45, 35), Material = Enum.Material.Brick, Parent = folder })
	P({ Name = "ForgeFurnace", Size = Vector3.new(4, 10, 16), CFrame = CFrame.new(center + Vector3.new(37, 5, -14)), Color = rgb(255, 110, 20), Material = Enum.Material.Neon, Parent = folder })
	Sign(anchor(center + Vector3.new(0, 22, -34), folder), "🔧 PART FORGE", rgb(255, 170, 60), UDim2.fromOffset(500, 90), Vector3.zero)
	Sign(anchor(center + Vector3.new(0, 17, -34), folder), "Mix a head, arms and legs. Every part works with every other part!", rgb(255, 230, 200), UDim2.fromOffset(620, 36), Vector3.zero, 30)

	local buildStand = pedestal(center + Vector3.new(-34, 0, -26), rgb(255, 170, 60), folder)
	prompt(buildStand, "Open Build menu", "Your fighter", function(player)
		openPanel(player, "Build")
	end)

	local rows = { Head = -18, Arms = 0, Legs = 18 }
	for _, slot in Config.Slots do
		local z = rows[slot]
		local info = Config.SlotInfo[slot]
		Sign(anchor(center + Vector3.new(-32, 6, z), folder), info.Icon .. " " .. info.Title .. "\n" .. info.Role, Color3.new(1, 1, 1), UDim2.fromOffset(200, 70), Vector3.zero, 20)
		for i, key in Config.PartOrder[slot] do
			local part = Config.Parts[key]
			local pos = center + Vector3.new(-20 + (i - 1) * 10.5, 0, z)
			local top = pedestal(pos, Config.Rarities[part.Rarity], folder)
			local display = Visuals.Display(key, "Default", CFrame.new(pos + Vector3.new(0, 6.2, 0)), 2)
			display.Parent = folder
			local cost = part.Price and ("💰 " .. Format.Number(part.Price)) or ("🔒 " .. part.Source)
			Sign(top, part.Icon .. " " .. part.Name .. '\n<font color="#E6E6F5">' .. part.Rarity .. " · " .. cost .. "</font>", Config.Rarities[part.Rarity], UDim2.fromOffset(220, 64), Vector3.new(0, 7.5, 0), 11)
			local pp = prompt(top, part.Price and "Buy" or "Locked", part.Name, function(player)
				Profile.BuyPart(player, key)
			end, 8)
			pp:SetAttribute("PartKey", key)
		end
	end

	-- Paint Shop row
	local paintKeys = {}
	for key in Config.Paints do
		table.insert(paintKeys, key)
	end
	table.sort(paintKeys, function(a, b)
		return Config.Paints[a].Order < Config.Paints[b].Order
	end)
	Sign(anchor(center + Vector3.new(0, 12, 36), folder), "🎨 PAINT SHOP (just for looks)", rgb(255, 150, 220), UDim2.fromOffset(420, 50), Vector3.zero, 30)
	for i, key in paintKeys do
		local paint = Config.Paints[key]
		local pos = center + Vector3.new(-31 + (i - 1) * 7, 0, 40)
		local top = P({ Name = "PaintStand", Size = Vector3.new(4, 3, 4), CFrame = CFrame.new(pos + Vector3.new(0, 1.5, 0)), Color = rgb(50, 50, 70), Material = Enum.Material.Marble, Parent = folder })
		local blob = P({ Name = "PaintBlob", Shape = Enum.PartType.Ball, Size = Vector3.new(2.6, 2.6, 2.6), CFrame = CFrame.new(pos + Vector3.new(0, 4.6, 0)), Color = paint.Color or rgb(230, 230, 235), Material = Enum.Material[paint.Material or "SmoothPlastic"], Parent = folder })
		if paint.Rainbow then
			game:GetService("CollectionService"):AddTag(blob, "RainbowPart")
		end
		local cost
		if paint.Price then
			cost = "💰 " .. Format.Number(paint.Price)
		elseif paint.Product then
			cost = "R$ " .. Config.Products[paint.Product].Price
		elseif paint.Pass then
			cost = "👑 VIP"
		elseif key == "Default" then
			cost = "Free"
		else
			cost = "⭐ " .. paint.Source
		end
		Sign(blob, paint.Name .. '\n<font color="#E6E6F5">' .. cost .. "</font>", paint.Color or Color3.new(1, 1, 1), UDim2.fromOffset(130, 50), Vector3.new(0, 3, 0), 8)
		local pp = prompt(top, "Paint", paint.Name, function(player)
			Profile.BuyPaint(player, key)
		end, 7)
		pp:SetAttribute("PaintKey", key)
	end
end

-- Training grounds -------------------------------------------------------------------------------------------------
local function training()
	local center = Vector3.new(-85, 0, 0)
	local folder = Instance.new("Folder")
	folder.Name = "Training"
	folder.Parent = root
	P({ Name = "TrainingFloor", Size = Vector3.new(64, 0.4, 56), CFrame = CFrame.new(center + Vector3.new(0, 0.2, 0)), Color = rgb(78, 88, 100), Material = Enum.Material.Concrete, Parent = folder })
	for _, z in { -22, -11, 0, 11, 22 } do
		P({ Name = "Stripe", Size = Vector3.new(64, 0.45, 0.6), CFrame = CFrame.new(center + Vector3.new(0, 0.2, z)), Color = rgb(225, 225, 230), Material = Enum.Material.SmoothPlastic, Parent = folder })
	end
	Sign(anchor(center + Vector3.new(0, 18, -24), folder), "🎯 TRAINING GROUNDS", rgb(120, 210, 255), UDim2.fromOffset(460, 80), Vector3.zero)
	Sign(anchor(center + Vector3.new(0, 13, -24), folder), "Click = Jab · E = Heavy (arms) · Q = Special (head) · F = Dodge · Space = Jump", Color3.new(1, 1, 1), UDim2.fromOffset(700, 36), Vector3.zero, 30)
	Sign(anchor(center + Vector3.new(0, 10, -24), folder), "Try every part combo here. More damage % = they fly farther!", rgb(255, 230, 150), UDim2.fromOffset(600, 32), Vector3.zero, 30)
	-- Weapon rack: walk over a weapon to grab it, then Jab to swing it (they come back after a few seconds).
	Sign(anchor(center + Vector3.new(14, 7.5, -14), folder), "🗡️ WEAPON RACK · walk over one to grab it", rgb(255, 200, 120), UDim2.fromOffset(420, 40), Vector3.zero, 40)
	Weapons.Rack(center + Vector3.new(14, 0, -14), Vector3.new(1, 0, 0), folder)
	for _, z in { -12, 0, 12 } do
		local pos = center + Vector3.new(-14, 3.2, z)
		P({ Name = "DummyBase", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.6, 6, 6), CFrame = CFrame.new(pos.X, 0.5, pos.Z) * CFrame.Angles(0, 0, math.rad(90)), Color = rgb(255, 200, 80), Material = Enum.Material.Neon, Parent = folder })
		Npc.SpawnDummy(pos, folder)
	end
end

-- Star Road path ---------------------------------------------------------------------------------------------------------
local function rewardText(reward)
	local bits = {}
	if reward.Coins then
		table.insert(bits, "💰 " .. reward.Coins)
	end
	if reward.Part then
		table.insert(bits, Config.Parts[reward.Part].Icon .. " " .. Config.Parts[reward.Part].Name)
	end
	if reward.Paint then
		table.insert(bits, "🎨 " .. Config.Paints[reward.Paint].Name)
	end
	if reward.Title then
		table.insert(bits, "🏷️ " .. reward.Title)
	end
	if reward.Revive then
		table.insert(bits, "💨 Second Wind")
	end
	if reward.Emote then
		for _, e in Config.Emotes do
			if e.Key == reward.Emote then
				table.insert(bits, e.Icon .. " " .. e.Name .. " emote")
			end
		end
	end
	if reward.Trail and Config.Trails[reward.Trail] then
		table.insert(bits, "✨ " .. Config.Trails[reward.Trail].Name .. " trail")
	end
	return table.concat(bits, "\n")
end
Lobby.RewardText = rewardText

local function starRoad()
	local folder = Instance.new("Folder")
	folder.Name = "StarRoad"
	folder.Parent = root
	Sign(anchor(Vector3.new(0, 16, 52), folder), "⭐ STAR ROAD ⭐", rgb(255, 220, 60), UDim2.fromOffset(460, 80), Vector3.zero)
	Sign(anchor(Vector3.new(0, 11.5, 52), folder), "FREE rewards. Earn Star XP from every match, story fight and quest. Tiles light up as you go!", Color3.new(1, 1, 1), UDim2.fromOffset(760, 36), Vector3.zero, 30)
	local gate = pedestal(Vector3.new(-12, 0, 50), rgb(255, 220, 60), folder)
	prompt(gate, "View Star Road", "Star Road", function(player)
		openPanel(player, "StarRoad")
	end)
	for tier = 1, #Config.StarRoad do
		local row = (tier - 1) // 10
		local col = (tier - 1) % 10
		if row % 2 == 1 then
			col = 9 - col
		end
		local pos = Vector3.new(-58 + col * 12.9, 0.4, 62 + row * 20)
		local tile = P({ Name = "StarTile", Size = Vector3.new(10, 0.6, 10), CFrame = CFrame.new(pos), Color = rgb(90, 90, 110), Material = Enum.Material.SmoothPlastic, Parent = folder })
		tile:SetAttribute("Tier", tier)
		local reward = Config.StarRoad[tier]
		local big = reward.Part ~= nil or reward.Paint ~= nil or tier == #Config.StarRoad
		if big then
			P({ Name = "TileBeacon", Shape = Enum.PartType.Ball, Size = Vector3.new(3, 3, 3), CFrame = CFrame.new(pos + Vector3.new(0, 5, 0)), Color = rgb(255, 220, 60), Material = Enum.Material.Neon, CanCollide = false, Parent = folder })
		end
		Sign(tile, "<b>" .. tier .. "</b>\n" .. rewardText(reward), big and rgb(255, 230, 120) or Color3.new(1, 1, 1), UDim2.fromOffset(150, big and 70 or 56), Vector3.new(0, big and 8 or 3.5, 0), 12)
		if col == 9 and row < 2 or (col == 0 and row == 1) then
			-- Connector to the next row
			P({ Name = "TileLink", Size = Vector3.new(4, 0.5, 10), CFrame = CFrame.new(pos + Vector3.new(0, 0, 10)), Color = rgb(255, 220, 60), Material = Enum.Material.Neon, Parent = folder })
		end
	end
end

-- Daily chest, leaderboard, Robux shop stall ---------------------------------------------------------------------------------
local leaderLabel
local function spawnExtras()
	-- Daily chest
	local chestPos = Vector3.new(16, 0, 14)
	local chest = P({ Name = "DailyChest", Size = Vector3.new(5, 3.4, 3.4), CFrame = CFrame.new(chestPos + Vector3.new(0, 1.7, 0)), Color = rgb(150, 90, 40), Material = Enum.Material.Wood, Parent = root })
	P({ Name = "ChestLid", Size = Vector3.new(5.2, 1, 3.6), CFrame = CFrame.new(chestPos + Vector3.new(0, 3.8, 0)), Color = rgb(255, 200, 50), Material = Enum.Material.Foil, Parent = root })
	P({ Name = "ChestGlow", Shape = Enum.PartType.Ball, Size = Vector3.new(1.4, 1.4, 1.4), CFrame = CFrame.new(chestPos + Vector3.new(0, 2.2, -1.8)), Color = rgb(255, 240, 120), Material = Enum.Material.Neon, Parent = root })
	Sign(chest, "📅 DAILY REWARD\nCome back every day!", rgb(255, 220, 90), UDim2.fromOffset(220, 60), Vector3.new(0, 5, 0), 18)
	prompt(chest, "Claim daily reward", "Daily Chest", function(player)
		if not Profile.ClaimDaily(player) then
			Profile.Toast(player, "Already claimed today. Come back tomorrow to keep your streak!")
		end
	end)

	-- Leaderboard (players in this server)
	local board = P({ Name = "Leaderboard", Size = Vector3.new(22, 14, 1), CFrame = CFrame.new(-22, 8, 28) * CFrame.Angles(0, math.rad(35), 0), Color = rgb(30, 25, 50), Material = Enum.Material.SmoothPlastic, Parent = root })
	P({ Name = "BoardLeg", Size = Vector3.new(1, 8, 1), CFrame = CFrame.new(-22, 0.5, 28), Color = rgb(30, 25, 50), Material = Enum.Material.Metal, Parent = root })
	local surface = Instance.new("SurfaceGui")
	surface.Face = Enum.NormalId.Front
	surface.CanvasSize = Vector2.new(440, 280)
	surface.LightInfluence = 0
	surface.Parent = board
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextSize = 20
	label.RichText = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Top
	label.Text = "🏆 TOP FIGHTERS HERE"
	label.Parent = surface
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 14)
	pad.PaddingTop = UDim.new(0, 10)
	pad.Parent = label
	leaderLabel = label

	-- Robux shop stall: every stand shows exactly what you get.
	local stallCenter = Vector3.new(26, 0, 28)
	P({ Name = "ShopFloor", Size = Vector3.new(30, 0.4, 16), CFrame = CFrame.new(stallCenter + Vector3.new(0, 0.25, 0)) * CFrame.Angles(0, math.rad(-35), 0), Color = rgb(255, 230, 150), Material = Enum.Material.SmoothPlastic, Parent = root })
	Sign(anchor(stallCenter + Vector3.new(0, 13, 0)), "🛒 SHOP", rgb(255, 210, 80), UDim2.fromOffset(240, 60), Vector3.zero)
	Sign(anchor(stallCenter + Vector3.new(0, 9.5, 0)), "Every item shows exactly what you get. No random boxes.", Color3.new(1, 1, 1), UDim2.fromOffset(460, 30), Vector3.zero, 20)
	local stands = {
		{ "Pass", "VIP", rgb(255, 200, 50) },
		{ "Pass", "StarBoost", rgb(255, 240, 120) },
		{ "Product", "Starter", rgb(120, 255, 160) },
		{ "Product", "CoinsM", rgb(255, 210, 60) },
	}
	local rot = CFrame.Angles(0, math.rad(-35), 0)
	-- Only items set up in the Creator Dashboard get a stand (no dead "coming soon" buttons).
	local live = {}
	for _, stand in stands do
		local info = stand[1] == "Pass" and Config.GamePasses[stand[2]] or Config.Products[stand[2]]
		if info.Id ~= 0 then
			table.insert(live, stand)
		end
	end
	if #live == 0 then
		Sign(anchor(stallCenter + Vector3.new(0, 5, 0)), "More coming soon!", rgb(255, 230, 150), UDim2.fromOffset(300, 40), Vector3.zero, 30)
	end
	for i, stand in live do
		local kind, key, color = stand[1], stand[2], stand[3]
		local info = kind == "Pass" and Config.GamePasses[key] or Config.Products[key]
		local pos = (CFrame.new(stallCenter) * rot * CFrame.new(-10.5 + (i - 1) * 7, 0, 0)).Position
		local top = pedestal(pos, color, root)
		local icon = anchor(pos + Vector3.new(0, 6, 0))
		Sign(icon, info.Icon, Color3.new(1, 1, 1), UDim2.fromOffset(70, 70), Vector3.zero, 14)
		Sign(top, info.Name .. " · R$ " .. info.Price .. '\n<font color="#E6E6F5">' .. info.Desc .. "</font>", color, UDim2.fromOffset(230, 80), Vector3.new(0, 9, 0), 10)
		prompt(top, "Buy (R$ " .. info.Price .. ")", info.Name, function(player)
			if kind == "Pass" then
				Profile.PromptPass(player, key)
			else
				local data = DataService.Get(player)
				if info.OneTime and data and data.StarterBought then
					Profile.Toast(player, "You already have the " .. info.Name .. "!")
					return
				end
				Profile.PromptProduct(player, key)
			end
		end, 8)
	end
end

local showWorld = false
local function updateLeaderboard()
	-- Every other tick shows the world board (top fighters across all servers), when there is one.
	showWorld = not showWorld
	local world = WorldBoard.Top()
	if showWorld and #world > 0 then
		leaderLabel.Text = table.concat(WorldBoard.Lines(world, Config.RankFor), "\n")
		return
	end
	local list = {}
	for _, player in Players:GetPlayers() do
		local data = DataService.Get(player)
		if data then
			table.insert(list, { Name = player.DisplayName, Trophies = data.Trophies, Wins = data.Wins })
		end
	end
	table.sort(list, function(a, b)
		return a.Trophies > b.Trophies
	end)
	local lines = { '<font size="26" color="#FFD23C">🏆 TOP FIGHTERS HERE</font>' }
	for i = 1, math.min(8, #list) do
		local e = list[i]
		local rank = Config.RankFor(e.Trophies)
		table.insert(lines, i .. ". " .. rank.Icon .. " " .. e.Name .. "  ·  " .. e.Trophies .. " 🏆  ·  " .. e.Wins .. " wins")
	end
	leaderLabel.Text = table.concat(lines, "\n")
end

-- Street lamps, sweeping spotlights and a live sparring ring --------------------------------------------------
-- Natural landscape: real terrain grass (with blades), rolling hills around the edge, a pond with
-- rocks, and trees, so the lobby reads as a place instead of a flat green box.
local function tree(position, height, leaf, rng)
	P({ Name = "Trunk", Shape = Enum.PartType.Cylinder, Size = Vector3.new(height * 0.6, height * 0.08, height * 0.08), CFrame = CFrame.new(position + Vector3.new(0, height * 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = rgb(96, 70, 48), Material = Enum.Material.Wood, Parent = root })
	for i = 1, 3 do
		local s = height * (0.55 - i * 0.08)
		local leaves = P({
			Name = "Leaves",
			Size = Vector3.new(s * 1.25, s * 0.95, s * 1.25),
			CFrame = CFrame.new(position + Vector3.new(rng:NextNumber(-0.12, 0.12) * height, height * (0.5 + i * 0.13), rng:NextNumber(-0.12, 0.12) * height)),
			Color = leaf:Lerp(rgb(40, 70, 30), i * 0.1),
			Material = Enum.Material.LeafyGrass,
			CanCollide = false,
			Parent = root,
		})
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = leaves
	end
end

local function landscape()
	local terrain = Workspace.Terrain
	terrain:SetMaterialColor(Enum.Material.Grass, rgb(96, 132, 70))
	terrain:SetMaterialColor(Enum.Material.Rock, rgb(120, 118, 112))
	terrain:FillBlock(CFrame.new(0, -4, 0), Vector3.new(560, 8, 560), Enum.Material.Grass)
	-- Under every play area the ground is bare (no grass blades poking through floors or hiding
	-- the sparring ring): paving under the plaza and paths, packed dirt under the zones.
	terrain:FillCylinder(CFrame.new(0, -4, 0), 8, 44, Enum.Material.Pavement)
	for _, zone in {
		{ Vector3.new(0, -4, -80), Vector3.new(112, 8, 68) }, -- battle
		{ Vector3.new(88, -4, 8), Vector3.new(92, 8, 96) }, -- part forge
		{ Vector3.new(-85, -4, 4), Vector3.new(76, 8, 68) }, -- training + sparring ring
		{ Vector3.new(0, -4, 82), Vector3.new(132, 8, 64) }, -- star road
		{ Vector3.new(20, -4, 22), Vector3.new(36, 8, 28) }, -- chest + shop stall
		{ Vector3.new(-22, -4, 28), Vector3.new(16, 8, 12) }, -- leaderboard
		{ Vector3.new(0, -4, -45), Vector3.new(14, 8, 34) }, -- paths
		{ Vector3.new(45, -4, 0), Vector3.new(34, 8, 14) },
		{ Vector3.new(-45, -4, 0), Vector3.new(34, 8, 14) },
		{ Vector3.new(0, -4, 42), Vector3.new(14, 8, 20) },
		{ Vector3.new(103, -4, -98), Vector3.new(80, 8, 74) }, -- social club
		{ Vector3.new(-100, -4, 85), Vector3.new(44, 8, 60) }, -- lava parkour room
		{ Vector3.new(58, -4, -80), Vector3.new(20, 8, 12) }, -- club path
		{ Vector3.new(100, -4, 95), Vector3.new(76, 8, 64) }, -- playground
	} do
		terrain:FillBlock(CFrame.new(zone[1]), zone[2], Enum.Material.Ground)
	end
	terrain:SetMaterialColor(Enum.Material.Ground, rgb(150, 156, 150)) -- calm gray-green under the play areas (clean style)
	local rng = Random.new(7)
	-- Hills in a ring beyond the play areas.
	for i = 1, 26 do
		local a = (i / 26) * math.pi * 2 + rng:NextNumber(-0.1, 0.1)
		local r = rng:NextNumber(175, 240)
		local size = rng:NextNumber(26, 48)
		terrain:FillBall(Vector3.new(math.cos(a) * r, -size * 0.45, math.sin(a) * r), size, Enum.Material.Grass)
		if rng:NextNumber() < 0.4 then
			terrain:FillBall(Vector3.new(math.cos(a) * r, size * 0.35, math.sin(a) * r), size * 0.3, Enum.Material.Rock)
		end
	end
	-- A pond with a rocky shore, tucked between the battle and training zones.
	local pond = Vector3.new(-96, 0, -86)
	terrain:FillCylinder(CFrame.new(pond + Vector3.new(0, -3, 0)), 6, 18, Enum.Material.Air)
	terrain:FillCylinder(CFrame.new(pond + Vector3.new(0, -3.5, 0)), 5, 18, Enum.Material.Water)
	terrain:FillCylinder(CFrame.new(pond + Vector3.new(0, -7, 0)), 2, 20, Enum.Material.Mud)
	for i = 1, 9 do
		local a = i / 9 * math.pi * 2
		terrain:FillBall(pond + Vector3.new(math.cos(a) * 19, -0.6, math.sin(a) * 19), rng:NextNumber(2.2, 3.6), Enum.Material.Rock)
	end
	-- Trees around the edges and by the pond (clear of every zone and path).
	local spots = {}
	for _ = 1, 34 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(135, 200)
		table.insert(spots, Vector3.new(math.cos(a) * r, 0, math.sin(a) * r))
	end
	for _, p in { Vector3.new(-120, 0, -70), Vector3.new(-78, 0, -110), Vector3.new(-118, 0, -104), Vector3.new(66, 0, 76), Vector3.new(-70, 0, 70) } do
		table.insert(spots, p)
	end
	-- Keep the Social Club (x 60..146, z -138..-58) clear of hills and trees.
	terrain:FillBlock(CFrame.new(103, 30, -98), Vector3.new(86, 60, 80), Enum.Material.Air)
	terrain:FillBlock(CFrame.new(-100, 30, 85), Vector3.new(48, 60, 64), Enum.Material.Air)
	terrain:FillBlock(CFrame.new(100, 30, 95), Vector3.new(76, 60, 64), Enum.Material.Air) -- the playground
	terrain:FillBlock(CFrame.new(100, -4, 95), Vector3.new(76, 8, 64), Enum.Material.Ground)
	terrain:FillBlock(CFrame.new(-100, -4, 85), Vector3.new(48, 8, 64), Enum.Material.Ground)
	terrain:FillBlock(CFrame.new(103, -4, -98), Vector3.new(86, 8, 80), Enum.Material.Ground)
	for i = #spots, 1, -1 do
		local p = spots[i]
		if (p.X > 56 and p.X < 150 and p.Z > -142 and p.Z < -54) or (p.X > -128 and p.X < -72 and p.Z > 50 and p.Z < 120) or (p.X > 58 and p.X < 142 and p.Z > 58 and p.Z < 132) then
			table.remove(spots, i)
		end
	end
	for _, p in spots do
		local leaf = rng:NextNumber() < 0.25 and rgb(150, 160, 70) or rgb(70, 118, 52)
		tree(p, rng:NextNumber(16, 26), leaf, rng)
	end
end

local function lamp(position, height)
	local pole = P({ Name = "LampPole", Shape = Enum.PartType.Cylinder, Size = Vector3.new(height, 0.5, 0.5), CFrame = CFrame.new(position + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = rgb(38, 38, 44), Material = Enum.Material.Metal, Parent = root })
	P({ Name = "LampBase", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.6, 1.6, 1.6), CFrame = CFrame.new(position + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = rgb(38, 38, 44), Material = Enum.Material.Metal, Parent = root })
	local head = P({ Name = "LampHead", Size = Vector3.new(1.4, 0.7, 1.4), CFrame = CFrame.new(position + Vector3.new(0, height + 0.2, 0)), Color = rgb(255, 228, 180), Material = Enum.Material.Glass, Transparency = 0.15, Parent = root })
	local light = Instance.new("PointLight")
	light.Color = rgb(255, 214, 160)
	light.Range = 22
	light.Brightness = 1.6
	light.Shadows = false -- shadows from many lamps are costly on tablets
	light.Parent = head
	return pole
end

local function livingLobby()
	-- (No lamp posts: the lobby is daytime and uncluttered. Four simple ones mark the plaza corners.)
	for i = 0, 3 do
		local a = math.rad(i * 90 + 45)
		lamp(Vector3.new(math.cos(a) * 38, 0, math.sin(a) * 38), 11)
	end

	-- Stage spotlights over the battle zone: they sweep (spun on each client for smooth motion).
	for i, x in { -40, 40 } do
		local rig = P({ Name = "SpotRig", Size = Vector3.new(1.6, 1.6, 2.4), CFrame = CFrame.new(x, 22, -60) * CFrame.Angles(math.rad(-60), 0, 0), Color = rgb(30, 30, 36), Material = Enum.Material.Metal, Parent = root })
		local beam = Instance.new("SpotLight")
		beam.Face = Enum.NormalId.Front
		beam.Angle = 32
		beam.Range = 60
		beam.Brightness = 3
		beam.Color = i == 1 and rgb(255, 90, 140) or rgb(90, 170, 255)
		beam.Shadows = false
		beam.Parent = rig
		rig:SetAttribute("SweepPhase", i * 1.7)
		game:GetService("CollectionService"):AddTag(rig, "Sweep")
		P({ Name = "SpotTower", Size = Vector3.new(1, 22, 1), CFrame = CFrame.new(x, 11, -62), Color = rgb(38, 38, 44), Material = Enum.Material.Metal, Parent = root })
	end
end

-- Two bots spar non-stop on a small ring in the training grounds, so the lobby always has action.
local function sparringRing()
	local center = Vector3.new(-66, 2.6, 16)
	P({ Name = "SparRing", Size = Vector3.new(26, 2.6, 9), CFrame = CFrame.new(center - Vector3.new(0, 1.3, 0)), Color = rgb(44, 42, 52), Material = Enum.Material.Slate, Parent = root })
	P({ Name = "SparMat", Size = Vector3.new(24, 0.1, 8), CFrame = CFrame.new(center + Vector3.new(0, 0.05, 0)), Color = rgb(150, 40, 50), Material = Enum.Material.Fabric, Parent = root })
	for _, x in { -12.5, 12.5 } do
		for _, z in { -4, 4 } do
			P({ Name = "RingPost", Size = Vector3.new(0.5, 4, 0.5), CFrame = CFrame.new(center + Vector3.new(x, 2, z)), Color = rgb(200, 200, 210), Material = Enum.Material.Metal, Parent = root })
		end
	end
	Sign(anchor(center + Vector3.new(0, 9, -4)), "🥊 LIVE SPARRING", rgb(255, 120, 120), UDim2.fromOffset(300, 50), Vector3.zero)
	local ctx = { Name = "Sparring", Spectate = true, PlaneZ = center.Z, Origin = center, StageHalf = 12 }
	local spots = { center + Vector3.new(-6, 3.2, 0), center + Vector3.new(6, 3.2, 0) }
	local styles = { "Kickboxer", "KungFu", "Boxer", "Ninja", "Brawler" }
	local rng = Random.new()
	local fighters = {}
	local function spawnOne(i)
		local def = Npc.RandomBot(rng)
		def.Skill = 0.3
		def.Style = styles[rng:NextInteger(1, #styles)]
		def.Name = i == 1 and "Red Corner" or "Blue Corner"
		def.Color = i == 1 and rgb(200, 60, 70) or rgb(60, 110, 210)
		local rec = Npc.Spawn(ctx, def, spots[i], i == 1 and "SparRed" or "SparBlue", root)
		fighters[i] = rec
	end
	spawnOne(1)
	spawnOne(2)
	task.spawn(function()
		while true do
			task.wait(1)
			for i = 1, 2 do
				local rec = fighters[i]
				local rootPart = rec and rec.Root
				if not rec or not rec.Model.Parent or not rootPart or not rootPart.Parent then
					spawnOne(i)
				else
					local p = rootPart.Position
					if p.Y < center.Y - 6 or math.abs(p.X - center.X) > 15 or rec.Damage > 110 then
						Combat.Respawn(rec, CFrame.lookAt(spots[i], spots[3 - i]), 0.5)
						Combat.SetDamage(rec, 0)
					end
				end
			end
		end
	end)
end

function Lobby.Build()
	for _, inst in Workspace:GetDescendants() do
		if inst:IsA("SpawnLocation") then
			inst:Destroy()
		end
	end
	root = Instance.new("Model")
	root.Name = "Lobby"
	root.Parent = Workspace
	lighting()
	landscape()
	local spawnCFrame = plaza()
	local pads = battleZone()
	forge()
	training()
	starRoad()
	spawnExtras()
	livingLobby()
	sparringRing()
	Ads.Lobby(root)
	Visuals.Clean(root) -- clean art style: smooth matte surfaces, no busy textures
	WorldBoard.Start(function(player)
		local data = DataService.Get(player)
		return data and data.Trophies
	end)
	task.spawn(function()
		while true do
			pcall(updateLeaderboard)
			task.wait(10)
		end
	end)
	return { Spawn = spawnCFrame, Pads = pads }
end

return Lobby

-- Builds the whole map in code so the project works from an empty Baseplate:
-- a central hub with the market belt, and a ring of player bases around it.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Visuals = require(script.Parent.Visuals)

local World = {}

World.HubCenter = Vector3.new(0, 0, 0)
World.SpawnPosition = Vector3.new(0, 0.5, -22)
World.BeltStart = Vector3.new(-46, 3.2, 10)
World.BeltEnd = Vector3.new(46, 3.2, 10)
World.MeteorArea = { Center = Vector3.new(0, 0, -10), Radius = 34 } -- keeps meteors off the crystal cluster at z 26+
World.TowerCenter = Vector3.new(166, 0, 69) -- Sky Tower, in the open grass between two bases

local RING_RADIUS = 140
World.PlotHalf = 30 -- plots are 60 x 60 studs

-- Pad layout inside a plot (local space: -Z faces the hub / entrance).
local PAD_X = { -20, -10, 0, 10, 20 }
local PAD_Z = { -4, 8, 20 }
World.PadOffsets = {}
for _, z in PAD_Z do
	for _, x in PAD_X do
		table.insert(World.PadOffsets, Vector3.new(x, 0, z))
	end
end

local PLOT_COLORS = {
	Color3.fromRGB(255, 95, 95), Color3.fromRGB(255, 170, 60), Color3.fromRGB(255, 230, 80),
	Color3.fromRGB(110, 220, 110), Color3.fromRGB(70, 200, 230), Color3.fromRGB(90, 120, 255),
	Color3.fromRGB(180, 100, 255), Color3.fromRGB(255, 110, 200),
}

local function buildPlot(index, folder)
	local angle = (index - 1) / Config.MaxPlots * math.pi * 2
	local center = Vector3.new(math.cos(angle) * RING_RADIUS, 0, math.sin(angle) * RING_RADIUS)
	local cf = CFrame.lookAt(center, World.HubCenter)
	local color = PLOT_COLORS[(index - 1) % #PLOT_COLORS + 1]
	local half = World.PlotHalf

	local model = Instance.new("Model")
	model.Name = "Plot" .. index
	local function at(offset)
		return cf * CFrame.new(offset)
	end
	local function part(props)
		props.Parent = model
		return Visuals.Part(props)
	end

	local floor = part({
		Name = "Floor",
		Size = Vector3.new(half * 2, 0.4, half * 2),
		CFrame = at(Vector3.new(0, 0.2, 0)),
		Color = color:Lerp(Color3.new(0.15, 0.15, 0.2), 0.7),
		Material = Enum.Material.SmoothPlastic,
	})
	-- Walls on three sides and the front, with a 16-stud gate facing the hub.
	local wallColor = color:Lerp(Color3.new(1, 1, 1), 0.25)
	local wallHeight = 14
	local walls = {}
	for _, w in {
		{ Vector3.new(-half, wallHeight / 2, 0), Vector3.new(1, wallHeight, half * 2) },
		{ Vector3.new(half, wallHeight / 2, 0), Vector3.new(1, wallHeight, half * 2) },
		{ Vector3.new(0, wallHeight / 2, half), Vector3.new(half * 2, wallHeight, 1) },
		{ Vector3.new(-19, wallHeight / 2, -half), Vector3.new(22, wallHeight, 1) },
		{ Vector3.new(19, wallHeight / 2, -half), Vector3.new(22, wallHeight, 1) },
	} do
		table.insert(walls, part({ Name = "Wall", Size = w[2], CFrame = at(w[1]), Color = wallColor, Material = Enum.Material.Brick }))
	end
	-- Gate beam over the entrance with the owner's name.
	local beam = part({
		Name = "GateBeam",
		Size = Vector3.new(18, 2, 2),
		CFrame = at(Vector3.new(0, wallHeight + 1, -half)),
		Color = color,
		Material = Enum.Material.Neon,
	})
	local signLabels = Visuals.Billboard(beam, {
		{ "Empty base", Color3.new(1, 1, 1), 34 },
		{ "", Color3.fromRGB(120, 255, 140), 22 },
	}, 4, 320, 250)
	-- Lock laser (visual; Plots pushes intruders out while it is on).
	local laser = part({
		Name = "Laser",
		Size = Vector3.new(16, wallHeight, 0.6),
		CFrame = at(Vector3.new(0, wallHeight / 2, -half)),
		Color = Color3.fromRGB(255, 40, 60),
		Material = Enum.Material.Neon,
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
	})
	local lockLabels = Visuals.Billboard(laser, { { "", Color3.fromRGB(255, 90, 90), 28 } }, -2, 260, 120)

	-- Collect plate: step on it to bank the cash your crystals made.
	local collect = part({
		Name = "Collect",
		Size = Vector3.new(8, 0.5, 8),
		CFrame = at(Vector3.new(-20, 0.45, -20)),
		Color = Color3.fromRGB(60, 220, 110),
		Material = Enum.Material.Neon,
	})
	local vaultLabels = Visuals.Billboard(collect, {
		{ "COLLECT", Color3.new(1, 1, 1), 24 },
		{ "0", Color3.fromRGB(255, 215, 70), 30 },
	}, 4, 220, 90)

	local home = part({
		Name = "Home",
		Size = Vector3.new(6, 0.3, 6),
		CFrame = at(Vector3.new(0, 0.45, -20)),
		Color = color,
		Material = Enum.Material.Neon,
		Transparency = 0.4,
		CanCollide = false,
	})

	local pads = {}
	for i, offset in World.PadOffsets do
		local pad = part({
			Name = "Pad" .. i,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.5, 7, 7),
			CFrame = at(offset + Vector3.new(0, 0.6, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(60, 60, 75),
			Material = Enum.Material.SmoothPlastic,
		})
		pads[i] = pad
	end

	-- Physical base controls (only the owner sees their prompts).
	local padButton = part({
		Name = "PadButton",
		Size = Vector3.new(6, 0.6, 6),
		CFrame = at(Vector3.new(20, 0.5, -20)),
		Color = Color3.fromRGB(255, 200, 60),
		Material = Enum.Material.Neon,
	})
	local padLabels = Visuals.Billboard(padButton, {
		{ "+1 PAD", Color3.new(1, 1, 1), 24 },
		{ "", Color3.fromRGB(255, 225, 90), 22 },
	}, 4, 200, 80)
	local padPrompt = Visuals.Prompt(padButton, "Buy pad", "", 0.3, 8)
	padPrompt:SetAttribute("OwnerOnlyId", 0) -- hidden until someone owns this base

	local lockPost = part({
		Name = "LockPost",
		Size = Vector3.new(2.4, 3.6, 2.4),
		CFrame = at(Vector3.new(11, 1.8, -25)),
		Color = Color3.fromRGB(40, 40, 50),
		Material = Enum.Material.Metal,
	})
	local lockButton = part({
		Name = "LockButton",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.8, 2.4, 2.4),
		CFrame = at(Vector3.new(11, 4, -25)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(255, 50, 60),
		Material = Enum.Material.Neon,
	})
	Visuals.Billboard(lockButton, { { "🔒 LOCK", Color3.new(1, 1, 1), 24 } }, 2.5, 140, 60)
	local lockPrompt = Visuals.Prompt(lockPost, "Lock base", "", 0, 8)
	lockPrompt:SetAttribute("OwnerOnlyId", 0)

	-- New-player shield bubble (hidden unless active).
	local shield = part({
		Name = "Shield",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * 92,
		CFrame = at(Vector3.new(0, 0, 0)),
		Color = Color3.fromRGB(120, 200, 255),
		Material = Enum.Material.ForceField,
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
	shield.CastShadow = false

	model.Parent = folder
	return {
		Index = index,
		CFrame = cf,
		Color = color,
		Accent = color, -- changed by base themes
		Model = model,
		Floor = floor,
		Walls = walls,
		Beam = beam,
		DefaultFloor = { floor.Color, floor.Material },
		DefaultWall = { wallColor, Enum.Material.Brick },
		Pads = pads,
		Laser = laser,
		Collect = collect,
		Home = home,
		SignLabels = signLabels,
		LockLabels = lockLabels,
		VaultLabels = vaultLabels,
		PadButton = padButton,
		PadLabels = padLabels,
		PadPrompt = padPrompt,
		LockPrompt = lockPrompt,
		Shield = shield,
		GiftCFrame = at(Vector3.new(10, 1.2, -14)),
		SpawnCFrame = at(Vector3.new(0, 3.5, -20)), -- local -Z faces the gate
		GateCFrame = at(Vector3.new(0, 3.5, -half - 8)),
	}
end

-- Bright, saturated decoration: glowing paths to every base, lamps, candy-colored trees,
-- and a giant crystal cluster in the hub. All cosmetic.
local function decorate(world, plots)
	local rng = Random.new(7)
	local function part(props)
		props.Parent = world
		return Visuals.Part(props)
	end

	-- Paths from the hub to each base gate, with neon edges in the base's color.
	for _, plot in plots do
		local gate = plot.CFrame * Vector3.new(0, 0, -World.PlotHalf)
		local from = World.HubCenter + (gate - World.HubCenter).Unit * 50
		local length = (gate - from).Magnitude
		local mid = (gate + from) / 2
		local cf = CFrame.lookAt(Vector3.new(mid.X, 0.15, mid.Z), Vector3.new(gate.X, 0.15, gate.Z))
		part({ Name = "Path", Size = Vector3.new(12, 0.3, length), CFrame = cf, Color = Color3.fromRGB(235, 225, 200), Material = Enum.Material.Pavement })
		for _, side in { -6.3, 6.3 } do
			part({ Name = "PathEdge", Size = Vector3.new(0.6, 0.4, length), CFrame = cf * CFrame.new(side, 0.05, 0), Color = plot.Color, Material = Enum.Material.Neon })
		end
	end

	-- Lamps around the hub.
	for i = 1, 16 do
		local angle = (i + 0.5) / 16 * math.pi * 2 -- offset so no lamp stands on a path
		local base = Vector3.new(math.cos(angle) * 56, 0, math.sin(angle) * 56)
		part({ Name = "LampPost", Size = Vector3.new(0.6, 9, 0.6), Position = base + Vector3.new(0, 4.5, 0), Color = Color3.fromRGB(40, 40, 55), Material = Enum.Material.Metal })
		local bulb = part({
			Name = "Lamp", Shape = Enum.PartType.Ball, Size = Vector3.one * 2, Position = base + Vector3.new(0, 9.5, 0),
			Color = Color3.fromHSV(i / 16, 0.6, 1), Material = Enum.Material.Neon, CanCollide = false,
		})
		local light = Instance.new("PointLight")
		light.Color = bulb.Color
		light.Range = 18
		light.Brightness = 1.5
		light.Parent = bulb
	end

	-- Candy-colored trees in the open grass (kept away from bases, stalls and paths).
	local leafColors = {
		Color3.fromRGB(255, 120, 180), Color3.fromRGB(120, 230, 120), Color3.fromRGB(255, 200, 80),
		Color3.fromRGB(140, 200, 255), Color3.fromRGB(190, 130, 255),
	}
	local placed = 0
	for _ = 1, 400 do
		if placed >= 46 then
			break
		end
		local p = Vector3.new(rng:NextNumber(-200, 200), 0, rng:NextNumber(-200, 200))
		local r = p.Magnitude
		local ok = r > 62 and r < 205 and (p - World.TowerCenter).Magnitude > 20
		if ok then
			for _, plot in plots do
				if World.InPlot(plot, p, 10) then
					ok = false
					break
				end
			end
		end
		if ok then
			-- Stay off the paths (they run along each plot's angle) and the stall ring.
			local angle = math.atan2(p.Z, p.X)
			for i = 1, Config.MaxPlots do
				local a = (i - 1) / Config.MaxPlots * math.pi * 2
				local diff = math.abs((angle - a + math.pi) % (math.pi * 2) - math.pi)
				if diff * r < 12 then
					ok = false
				end
			end
			if r > 70 and r < 104 then
				ok = false
			end
		end
		if ok then
			placed += 1
			local height = rng:NextNumber(6, 10)
			part({ Name = "Trunk", Size = Vector3.new(1.4, height, 1.4), Position = p + Vector3.new(0, height / 2, 0), Color = Color3.fromRGB(120, 80, 50), Material = Enum.Material.Wood })
			part({
				Name = "Leaves", Shape = Enum.PartType.Ball, Size = Vector3.one * rng:NextNumber(6, 9), Position = p + Vector3.new(0, height + 2, 0),
				Color = leafColors[rng:NextInteger(1, #leafColors)], Material = Enum.Material.SmoothPlastic, CanCollide = false,
			})
		end
	end

	-- Giant crystal cluster behind the market belt.
	local center = Vector3.new(0, 0, 34)
	part({ Name = "ClusterBase", Shape = Enum.PartType.Cylinder, Size = Vector3.new(2, 16, 16),
		CFrame = CFrame.new(center + Vector3.new(0, 1, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(60, 50, 90), Material = Enum.Material.Slate })
	local colors = { Color3.fromRGB(120, 220, 255), Color3.fromRGB(255, 120, 220), Color3.fromRGB(255, 220, 90), Color3.fromRGB(150, 255, 160) }
	for i = 1, 7 do
		local angle = i / 7 * math.pi * 2
		local offset = i == 7 and Vector3.zero or Vector3.new(math.cos(angle) * 3.5, 0, math.sin(angle) * 3.5)
		local h = i == 7 and 16 or rng:NextNumber(6, 11)
		local shard = part({
			Name = "Shard", Size = Vector3.new(2.6, h, 2.6),
			CFrame = CFrame.new(center + offset + Vector3.new(0, 2 + h / 2, 0)) * CFrame.Angles(math.rad(rng:NextNumber(-15, 15)), math.rad(rng:NextNumber(0, 90)), math.rad(rng:NextNumber(-15, 15))),
			Color = colors[(i - 1) % #colors + 1], Material = Enum.Material.Neon, CanCollide = false,
		})
		if i == 7 then
			local light = Instance.new("PointLight")
			light.Range = 40
			light.Brightness = 3
			light.Color = Color3.fromRGB(200, 180, 255)
			light.Parent = shard
			local sparkles = Instance.new("Sparkles")
			sparkles.Parent = shard
		end
	end
end

function World.Build()
	for _, name in { "Baseplate", "SpawnLocation" } do
		local old = Workspace:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end

	Lighting.ClockTime = 15.5
	Lighting.Brightness = 2.5
	Lighting.OutdoorAmbient = Color3.fromRGB(140, 140, 165)
	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		local atmosphere = Instance.new("Atmosphere")
		atmosphere.Density = 0.25
		atmosphere.Color = Color3.fromRGB(200, 210, 255)
		atmosphere.Parent = Lighting
	end
	if not Lighting:FindFirstChildOfClass("BloomEffect") then
		local bloom = Instance.new("BloomEffect")
		bloom.Intensity = 0.6
		bloom.Size = 30
		bloom.Threshold = 1.4
		bloom.Parent = Lighting
	end
	if not Lighting:FindFirstChildOfClass("ColorCorrectionEffect") then
		local grade = Instance.new("ColorCorrectionEffect")
		grade.Saturation = 0.25 -- punchy, toy-like colors
		grade.Contrast = 0.08
		grade.Brightness = 0.03
		grade.Parent = Lighting
	end

	local world = Instance.new("Folder")
	world.Name = "World"
	world.Parent = Workspace

	Visuals.Part({
		Name = "Ground",
		Size = Vector3.new(420, 2, 420),
		Position = Vector3.new(0, -1, 0),
		Color = Color3.fromRGB(80, 160, 85),
		Material = Enum.Material.Grass,
		Parent = world,
	})
	-- Invisible walls keep everyone on the map.
	for _, w in {
		{ Vector3.new(210, 40, 0), Vector3.new(2, 80, 420) },
		{ Vector3.new(-210, 40, 0), Vector3.new(2, 80, 420) },
		{ Vector3.new(0, 40, 210), Vector3.new(420, 80, 2) },
		{ Vector3.new(0, 40, -210), Vector3.new(420, 80, 2) },
	} do
		Visuals.Part({ Name = "Border", Position = w[1], Size = w[2], Transparency = 1, Parent = world })
	end

	-- Hub.
	Visuals.Part({
		Name = "Hub",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.6, 104, 104),
		CFrame = CFrame.new(0, 0.3, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(70, 75, 100),
		Material = Enum.Material.Slate,
		Parent = world,
	})
	local spawn = Instance.new("SpawnLocation")
	spawn.Anchored = true
	spawn.Size = Vector3.new(12, 1, 12)
	spawn.Position = World.SpawnPosition
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Color = Color3.fromRGB(255, 220, 90)
	spawn.Material = Enum.Material.Neon
	spawn.Parent = world

	-- Market belt.
	local beltLength = (World.BeltEnd - World.BeltStart).Magnitude + 8
	local beltCenter = (World.BeltStart + World.BeltEnd) / 2
	local belt = Visuals.Part({
		Name = "Belt",
		Size = Vector3.new(beltLength, 1.2, 9),
		Position = Vector3.new(beltCenter.X, 0.9, beltCenter.Z),
		Color = Color3.fromRGB(35, 35, 45),
		Material = Enum.Material.DiamondPlate,
		Parent = world,
	})
	for _, side in { -1, 1 } do
		Visuals.Part({
			Name = "BeltRail",
			Size = Vector3.new(beltLength, 0.4, 0.6),
			Position = Vector3.new(beltCenter.X, 1.6, beltCenter.Z + side * 4.5),
			Color = Color3.fromRGB(255, 200, 60),
			Material = Enum.Material.Neon,
			Parent = world,
		})
	end
	local sign = Visuals.Part({
		Name = "MarketSign",
		Size = Vector3.new(30, 1, 1),
		Position = Vector3.new(beltCenter.X, 16, beltCenter.Z + 6),
		Transparency = 1,
		CanCollide = false,
		Parent = world,
	})
	Visuals.Billboard(sign, {
		{ "CRYSTAL MARKET", Color3.fromRGB(255, 215, 70), 46 },
		{ "Hold E to buy - then defend it!", Color3.new(1, 1, 1), 24 },
	}, 0, 460, 200)
	World.Belt = belt

	local plotsFolder = Instance.new("Folder")
	plotsFolder.Name = "Plots"
	plotsFolder.Parent = world
	local plots = {}
	for i = 1, Config.MaxPlots do
		plots[i] = buildPlot(i, plotsFolder)
	end
	decorate(world, plots)

	local dynamic = Instance.new("Folder")
	dynamic.Name = "Dynamic"
	dynamic.Parent = Workspace
	World.Dynamic = dynamic

	return plots
end

-- Is `position` inside this plot's walls?
function World.InPlot(plot, position, margin)
	local p = plot.CFrame:PointToObjectSpace(position)
	local half = World.PlotHalf + (margin or 0)
	return math.abs(p.X) < half and math.abs(p.Z) < half and p.Y < 40
end

function World.InSafeZone(position)
	return (Vector3.new(position.X, 0, position.Z) - Vector3.new(World.SpawnPosition.X, 0, World.SpawnPosition.Z)).Magnitude
		< Config.SafeRadius
end

return World

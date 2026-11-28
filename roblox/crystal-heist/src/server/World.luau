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
World.MeteorArea = { Center = Vector3.new(0, 0, -10), Radius = 40 }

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

	-- Collect plate: step on it to bank the coins your crystals made.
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
		SpawnCFrame = at(Vector3.new(0, 3.5, -20)), -- local -Z faces the gate
		GateCFrame = at(Vector3.new(0, 3.5, -half - 8)),
	}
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

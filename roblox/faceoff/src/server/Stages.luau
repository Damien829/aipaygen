-- Real-world fight locations: the set dressing behind and around each stage (buildings, temples,
-- docks, warehouses, streets, canyons). Gameplay (stage width, platforms) stays in Config.Arenas.
-- Everything here is scenery: no collisions, no queries, so it never gets in the way of a fight.
local Visuals = require(script.Parent.Visuals)

local M = Enum.Material
local R90 = math.rad(90)

local Stages = {}

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

-- Scenery part (anchored, no collision).
local function box(parent, size, cf, color, material, extra)
	local props = {
		Size = size,
		CFrame = cf,
		Color = color,
		Material = material or M.SmoothPlastic,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Parent = parent,
	}
	if extra then
		for k, v in extra do
			props[k] = v
		end
	end
	return Visuals.Part(props)
end

-- Cylinder standing upright (Roblox cylinders run along X, so turn them).
local function post(parent, height, diameter, base, color, material)
	return box(parent, Vector3.new(height, diameter, diameter), CFrame.new(base + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, R90), color, material, { Shape = Enum.PartType.Cylinder })
end

-- Rounded blob of any proportions (tree canopies, bushes, rocks).
local function blob(parent, size, cf, color, material)
	local part = box(parent, size, cf, color, material)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return part
end

local function lamp(part, color, range, brightness, spot)
	local light = Instance.new(spot and "SpotLight" or "PointLight")
	light.Color = color
	light.Range = range
	light.Brightness = brightness
	light.Shadows = false
	if spot then
		light.Face = Enum.NormalId.Bottom
		light.Angle = 70
	end
	light.Parent = part
	return light
end

local function tree(parent, base, height, leaf, rng)
	post(parent, height * 0.55, height * 0.07, base, rgb(92, 66, 44), M.Wood)
	for i = 1, 3 do
		local s = height * (0.5 - i * 0.07)
		local offset = Vector3.new(rng:NextNumber(-0.15, 0.15) * height, height * (0.45 + i * 0.12), rng:NextNumber(-0.15, 0.15) * height)
		blob(parent, Vector3.new(s * 1.2, s * 0.9, s * 1.2), CFrame.new(base + offset), leaf:Lerp(rgb(30, 60, 25), i * 0.08), M.LeafyGrass)
	end
end

-- A city building with a grid of windows, some lit.
local function building(parent, base, w, h, d, color, rng, litChance, density)
	box(parent, Vector3.new(w, h, d), CFrame.new(base + Vector3.new(0, h / 2, 0)), color, M.Concrete)
	box(parent, Vector3.new(w + 0.6, 0.8, d + 0.6), CFrame.new(base + Vector3.new(0, h + 0.4, 0)), color:Lerp(rgb(0, 0, 0), 0.3), M.Concrete)
	local cols = math.max(2, math.floor(w / 4))
	local rows = math.floor(h / 5)
	for row = 1, rows do
		for col = 1, cols do
			if rng:NextNumber() < (density or 0.35) then
				local x = -w / 2 + (col - 0.5) * (w / cols)
				local lit = rng:NextNumber() < litChance
				box(parent, Vector3.new(w / cols * 0.55, 2.2, 0.3), CFrame.new(base + Vector3.new(x, row * 5 - 1.5, d / 2 + 0.1)),
					lit and rgb(255, 214, 150) or rgb(40, 52, 70), lit and M.Neon or M.Glass, lit and { Transparency = 0.15 } or { Reflectance = 0.2 })
			end
		end
	end
end

-- Under-stage structure that reads as solid ground (not a floating box).
local function foundation(model, origin, width, color, material, depth)
	box(model, Vector3.new(width - 2, depth, 14), CFrame.new(origin - Vector3.new(0, 8 + depth / 2, 0)), color, material)
end

-- Rooftop --------------------------------------------------------------------------------------------
local function rooftop(model, origin, theme, rng)
	local half = theme.Width / 2
	-- The building we're standing on, down into the haze.
	building(model, origin - Vector3.new(0, 70, 2), theme.Width - 4, 62, 12, rgb(84, 80, 86), rng, 0.25, 0.3)
	-- Roof props: AC units, vents, a water tower and an antenna with a beacon.
	for _, x in { -half + 6, half - 8 } do
		box(model, Vector3.new(5, 3.4, 4), CFrame.new(origin + Vector3.new(x, 1.7, -6.5)), rgb(170, 172, 176), M.Metal)
		box(model, Vector3.new(4.4, 0.3, 3.4), CFrame.new(origin + Vector3.new(x, 3.55, -6.5)), rgb(80, 82, 88), M.DiamondPlate)
	end
	local towerBase = origin + Vector3.new(-half * 0.45, 0, -14)
	for _, dx in { -2.2, 2.2 } do
		for _, dz in { -2.2, 2.2 } do
			post(model, 9, 0.5, towerBase + Vector3.new(dx, 0, dz), rgb(70, 60, 55), M.Metal)
		end
	end
	box(model, Vector3.new(8, 7, 7), CFrame.new(towerBase + Vector3.new(0, 12.5, 0)) * CFrame.Angles(0, 0, R90), rgb(120, 86, 60), M.WoodPlanks, { Shape = Enum.PartType.Cylinder })
	blob(model, Vector3.new(7.6, 2.4, 7.6), CFrame.new(towerBase + Vector3.new(0, 16.4, 0)), rgb(60, 50, 45), M.Slate)
	local antenna = origin + Vector3.new(half * 0.5, 0, -12)
	post(model, 22, 0.35, antenna, rgb(150, 150, 155), M.Metal)
	local beacon = box(model, Vector3.one * 0.7, CFrame.new(antenna + Vector3.new(0, 22.4, 0)), rgb(255, 40, 40), M.Neon, { Shape = Enum.PartType.Ball })
	lamp(beacon, rgb(255, 60, 60), 10, 2)
	-- Skyline behind, in layers that fade into the haze.
	for layer = 1, 3 do
		local z = origin.Z - 40 - layer * 45
		local x = origin.X - 260
		while x < origin.X + 260 do
			local w = rng:NextNumber(14, 26)
			local h = rng:NextNumber(40, 120) + layer * 20
			local shade = 70 - layer * 12
			building(model, Vector3.new(x + w / 2, origin.Y - 90, z + rng:NextNumber(-6, 6)), w, h, 14, rgb(shade, shade + 4, shade + 14), rng, 0.4, ({ 0.22, 0.08, 0.03 })[layer])
			x += w + rng:NextNumber(2, 8)
		end
	end
end

-- Mountain dojo --------------------------------------------------------------------------------------
local function dojo(model, origin, theme, rng)
	local half = theme.Width / 2
	foundation(model, origin, theme.Width, rgb(120, 118, 112), M.Cobblestone, 30)
	-- Temple hall behind the stage: red pillars, wooden walls, a sweeping dark roof.
	local hall = origin + Vector3.new(0, 0, -24)
	box(model, Vector3.new(60, 2, 16), CFrame.new(hall + Vector3.new(0, -1, 0)), rgb(130, 126, 118), M.Slate)
	box(model, Vector3.new(54, 14, 10), CFrame.new(hall + Vector3.new(0, 7, -2)), rgb(210, 190, 150), M.WoodPlanks)
	for i = -3, 3 do
		post(model, 16, 1.4, hall + Vector3.new(i * 9, 0, 4), rgb(160, 40, 30), M.Wood)
	end
	box(model, Vector3.new(66, 1.4, 22), CFrame.new(hall + Vector3.new(0, 16.6, 0)), rgb(70, 40, 30), M.Wood)
	box(model, Vector3.new(66, 7, 11), CFrame.new(hall + Vector3.new(0, 20.5, 5.5)) * CFrame.Angles(0, math.rad(180), 0), rgb(50, 52, 58), M.Slate, { Shape = Enum.PartType.Wedge })
	box(model, Vector3.new(66, 7, 11), CFrame.new(hall + Vector3.new(0, 20.5, -5.5)), rgb(50, 52, 58), M.Slate, { Shape = Enum.PartType.Wedge })
	-- Stone lanterns at the stage ends, glowing warm.
	for _, x in { -half - 4, half + 4 } do
		local base = origin + Vector3.new(x, -0.5, -3)
		post(model, 4, 1.2, base, rgb(150, 148, 140), M.Slate)
		local light = box(model, Vector3.new(1.8, 1.6, 1.8), CFrame.new(base + Vector3.new(0, 4.8, 0)), rgb(255, 210, 140), M.Neon, { Transparency = 0.2 })
		lamp(light, rgb(255, 190, 120), 16, 1.6)
		box(model, Vector3.new(2.8, 0.6, 2.8), CFrame.new(base + Vector3.new(0, 5.9, 0)), rgb(130, 128, 120), M.Slate)
	end
	-- Trees, with pink blossoms mixed in.
	for _ = 1, 10 do
		local x = rng:NextNumber(-90, 90)
		if math.abs(x) > 34 then
			local leaf = rng:NextNumber() < 0.4 and rgb(240, 170, 190) or rgb(70, 120, 55)
			tree(model, origin + Vector3.new(x, -6, rng:NextNumber(-40, -14)), rng:NextNumber(16, 26), leaf, rng)
		end
	end
	-- The plateau the dojo stands on, then snowy mountains far away.
	box(model, Vector3.new(900, 2, 800), CFrame.new(origin + Vector3.new(0, -31, -300)), rgb(84, 120, 64), M.Grass)
	for i = 1, 7 do
		local base = origin + Vector3.new(-420 + i * 105 + rng:NextNumber(-25, 25), -31, -520 - rng:NextNumber(0, 120))
		local h = rng:NextNumber(150, 230)
		blob(model, Vector3.new(h * 1.6, h * 1.2, h * 1.1), CFrame.new(base + Vector3.new(0, h * 0.2, 0)), rgb(96, 104, 112), M.Rock)
		blob(model, Vector3.new(h * 0.62, h * 0.26, h * 0.46), CFrame.new(base + Vector3.new(0, h * 0.72, 0)), rgb(240, 244, 250), M.Snow)
	end
end

-- Harbor docks ---------------------------------------------------------------------------------------
local function harbor(model, origin, theme, rng)
	local half = theme.Width / 2
	-- Pilings down to the sea.
	for x = -half + 3, half - 3, 8 do
		for _, z in { -6, 6 } do
			post(model, 26, 1.6, origin + Vector3.new(x, -32, z), rgb(80, 62, 46), M.Wood)
		end
	end
	box(model, Vector3.new(theme.Width + 360, 1, 400), CFrame.new(origin + Vector3.new(0, -30, -150)), rgb(28, 70, 92), M.Glass, { Reflectance = 0.25, Transparency = 0.05 })
	-- Shipping containers stacked behind.
	local colors = { rgb(170, 60, 40), rgb(40, 90, 150), rgb(60, 120, 70), rgb(200, 150, 50), rgb(120, 120, 125) }
	for i = 1, 9 do
		local x = -70 + i * 15 + rng:NextNumber(-2, 2)
		local stack = rng:NextInteger(1, 3)
		for level = 1, stack do
			box(model, Vector3.new(12, 6, 5.5), CFrame.new(origin + Vector3.new(x, -6 + level * 6.1, -26 - (i % 2) * 7)), colors[rng:NextInteger(1, #colors)], M.CorrodedMetal)
		end
	end
	-- A dock crane.
	local crane = origin + Vector3.new(half * 0.7, -6, -46)
	for _, dx in { -5, 5 } do
		box(model, Vector3.new(1.4, 46, 1.4), CFrame.new(crane + Vector3.new(dx, 23, 0)), rgb(220, 160, 40), M.Metal)
	end
	box(model, Vector3.new(60, 2.4, 2.4), CFrame.new(crane + Vector3.new(-14, 46, 0)), rgb(220, 160, 40), M.Metal)
	box(model, Vector3.new(0.3, 18, 0.3), CFrame.new(crane + Vector3.new(-34, 37, 0)), rgb(40, 40, 40), M.Metal)
	-- Lighthouse on a far point, and a moored boat.
	local light = origin + Vector3.new(-160, -30, -190)
	post(model, 50, 8, light, rgb(240, 240, 235), M.Concrete)
	local top = box(model, Vector3.new(6, 6, 6), CFrame.new(light + Vector3.new(0, 53, 0)), rgb(255, 230, 160), M.Neon, { Shape = Enum.PartType.Ball })
	lamp(top, rgb(255, 230, 160), 40, 3)
	local boat = origin + Vector3.new(-half - 26, -29, -18)
	box(model, Vector3.new(26, 5, 9), CFrame.new(boat + Vector3.new(0, 2.5, 0)), rgb(235, 235, 230), M.SmoothPlastic)
	box(model, Vector3.new(9, 5, 7), CFrame.new(boat + Vector3.new(3, 7.5, 0)), rgb(60, 90, 130), M.SmoothPlastic)
	-- Dock lamps along the back edge.
	for _, x in { -half + 4, 0, half - 4 } do
		local base = origin + Vector3.new(x, 0, -8.5)
		post(model, 9, 0.4, base, rgb(40, 40, 45), M.Metal)
		local bulb = box(model, Vector3.new(1.2, 0.8, 1.2), CFrame.new(base + Vector3.new(0, 9.3, 0)), rgb(255, 220, 160), M.Neon)
		lamp(bulb, rgb(255, 210, 150), 22, 1.4)
	end
end

-- Warehouse ------------------------------------------------------------------------------------------
local function warehouse(model, origin, theme, rng)
	local half = theme.Width / 2
	foundation(model, origin, theme.Width, rgb(90, 92, 96), M.Concrete, 20)
	-- Brick back wall with tall windows letting in moonlight.
	local wall = origin + Vector3.new(0, 0, -30)
	box(model, Vector3.new(240, 90, 3), CFrame.new(wall + Vector3.new(0, 20, 0)), rgb(120, 62, 48), M.Brick)
	for i = -5, 5 do
		box(model, Vector3.new(10, 22, 0.4), CFrame.new(wall + Vector3.new(i * 20, 32, 1.7)), rgb(120, 160, 210), M.Neon, { Transparency = 0.55 })
		box(model, Vector3.new(0.6, 22, 0.6), CFrame.new(wall + Vector3.new(i * 20, 32, 1.9)), rgb(40, 40, 45), M.Metal)
	end
	-- Steel roof trusses and hanging lamps over the stage.
	for x = -half, half, 18 do
		box(model, Vector3.new(1.2, 1.2, 60), CFrame.new(origin + Vector3.new(x, 52, -8)), rgb(60, 62, 66), M.Metal)
		local wire = origin + Vector3.new(x, 36, -2)
		box(model, Vector3.new(0.12, 16, 0.12), CFrame.new(wire + Vector3.new(0, 8, 0)), rgb(20, 20, 20), M.Metal)
		local shade = box(model, Vector3.new(3, 1, 3), CFrame.new(wire), rgb(50, 70, 60), M.Metal)
		lamp(shade, rgb(255, 230, 190), 40, 2.4, true)
		box(model, Vector3.new(1.2, 0.4, 1.2), CFrame.new(wire - Vector3.new(0, 0.6, 0)), rgb(255, 240, 210), M.Neon)
	end
	-- Crates, pallets and barrels.
	for _ = 1, 14 do
		local x = rng:NextNumber(-110, 110)
		if math.abs(x) > half + 4 or rng:NextNumber() < 0.3 then
			local s = rng:NextNumber(3.5, 6)
			local z = rng:NextNumber(-26, -12)
			local y = math.abs(x) > half and -8 or 0
			box(model, Vector3.one * s, CFrame.new(origin + Vector3.new(x, y + s / 2, z)) * CFrame.Angles(0, math.rad(rng:NextNumber(-12, 12)), 0), rgb(150, 112, 70), M.WoodPlanks)
		end
	end
	for i = 1, 5 do
		post(model, 3.6, 2.4, origin + Vector3.new(-half - 8 - i * 3, -8, -10 - (i % 2) * 3), rgb(40, 80 + i * 10, 140), M.Metal)
	end
end

-- Downtown street ------------------------------------------------------------------------------------
local function street(model, origin, theme, rng)
	local half = theme.Width / 2
	foundation(model, origin, theme.Width, rgb(60, 60, 64), M.Asphalt, 24)
	-- Lane markings on the street-stage.
	for x = -half + 4, half - 4, 9 do
		box(model, Vector3.new(4, 0.06, 0.5), CFrame.new(origin + Vector3.new(x, 0.03, 1)), rgb(230, 200, 80), M.SmoothPlastic)
	end
	-- The road below, the sidewalk and shop fronts behind.
	box(model, Vector3.new(800, 2, 600), CFrame.new(origin + Vector3.new(0, -9, -200)), rgb(54, 54, 58), M.Asphalt)
	box(model, Vector3.new(300, 9, 10), CFrame.new(origin + Vector3.new(0, -3.5, -14)), rgb(150, 148, 144), M.Pavement)
	local x = origin.X - 150
	local i = 0
	while x < origin.X + 150 do
		i += 1
		local w = rng:NextNumber(16, 24)
		local h = rng:NextNumber(30, 60)
		local base = Vector3.new(x + w / 2, origin.Y, origin.Z - 24)
		local color = ({ rgb(140, 80, 60), rgb(90, 100, 120), rgb(170, 150, 120), rgb(80, 80, 85) })[i % 4 + 1]
		building(model, base, w, h, 10, color, rng, 0.3, 0.25)
		-- Lit shop window and an awning at street level.
		box(model, Vector3.new(w * 0.7, 6, 0.4), CFrame.new(base + Vector3.new(0, 4, 5.3)), rgb(210, 160, 100), M.Neon, { Transparency = 0.6 })
		box(model, Vector3.new(w * 0.8, 0.4, 3), CFrame.new(base + Vector3.new(0, 7.6, 6.6)) * CFrame.Angles(math.rad(-14), 0, 0), ({ rgb(170, 40, 40), rgb(40, 110, 70), rgb(40, 60, 140) })[i % 3 + 1], M.Fabric)
		x += w + 1
	end
	-- Street lamps with real light, and parked cars.
	for _, lx in { -half - 6, -half * 0.35, half * 0.35, half + 6 } do
		local base = origin + Vector3.new(lx, 0, -9)
		post(model, 13, 0.45, base, rgb(30, 32, 36), M.Metal)
		local bulb = box(model, Vector3.new(1.6, 0.7, 1.6), CFrame.new(base + Vector3.new(0, 13.2, 1)), rgb(255, 220, 170), M.Neon)
		lamp(bulb, rgb(255, 205, 150), 28, 1.8, true)
	end
	for _, cx in { -half - 22, half + 20 } do
		local car = origin + Vector3.new(cx, -8, 0)
		local paint = Color3.fromHSV(rng:NextNumber(), 0.6, 0.6)
		box(model, Vector3.new(12, 2.6, 5.2), CFrame.new(car + Vector3.new(0, 2.4, 0)), paint, M.SmoothPlastic, { Reflectance = 0.1 })
		box(model, Vector3.new(6.5, 2.2, 4.8), CFrame.new(car + Vector3.new(-0.5, 4.8, 0)), rgb(30, 40, 50), M.Glass, { Reflectance = 0.3 })
		for _, wx in { -4, 4 } do
			for _, wz in { -2.6, 2.6 } do
				box(model, Vector3.new(0.9, 2.4, 2.4), CFrame.new(car + Vector3.new(wx, 1.2, wz)) * CFrame.Angles(0, R90, 0), rgb(20, 20, 22), M.Rubber, { Shape = Enum.PartType.Cylinder })
			end
		end
	end
end

-- Desert canyon --------------------------------------------------------------------------------------
local function canyon(model, origin, theme, rng)
	local half = theme.Width / 2
	-- The stage is a rock shelf: a rough rock body under it.
	blob(model, Vector3.new(theme.Width + 6, 40, 22), CFrame.new(origin - Vector3.new(0, 22, 0)), rgb(170, 100, 60), M.Sandstone)
	-- Mesas and buttes behind, fading into the haze.
	for i = 1, 12 do
		local w = rng:NextNumber(30, 70)
		local h = rng:NextNumber(40, 110)
		local base = origin + Vector3.new(-260 + i * 44 + rng:NextNumber(-10, 10), -50, -70 - rng:NextNumber(0, 160))
		box(model, Vector3.new(w, h, w * 0.8), CFrame.new(base + Vector3.new(0, h / 2, 0)), rgb(190, 110 + rng:NextInteger(-10, 10), 70), M.Sandstone)
		box(model, Vector3.new(w + 4, 3, w * 0.8 + 4), CFrame.new(base + Vector3.new(0, h + 1.5, 0)), rgb(150, 90, 60), M.Rock)
	end
	box(model, Vector3.new(700, 2, 500), CFrame.new(origin + Vector3.new(0, -50, -200)), rgb(200, 150, 100), M.Sand)
	-- Cacti and dry bushes on the shelf ends.
	for _, x in { -half - 6, half + 8, -half - 18, half + 22 } do
		local base = origin + Vector3.new(x, -4, rng:NextNumber(-10, -4))
		post(model, 10, 1.6, base, rgb(70, 110, 60), M.Grass)
		post(model, 3, 1.1, base + Vector3.new(1.4, 5, 0), rgb(70, 110, 60), M.Grass)
		post(model, 3, 1.1, base + Vector3.new(-1.4, 3.5, 0), rgb(70, 110, 60), M.Grass)
	end
	for _ = 1, 8 do
		blob(model, Vector3.new(3, 1.6, 3), CFrame.new(origin + Vector3.new(rng:NextNumber(-half, half), 0.4, rng:NextNumber(-9, -7))), rgb(140, 120, 70), M.Grass)
	end
end

local SETS = {
	Rooftop = rooftop,
	Dojo = dojo,
	Harbor = harbor,
	Warehouse = warehouse,
	Street = street,
	Canyon = canyon,
}

-- Builds the set for a theme that has one. Returns true if it did.
function Stages.Build(model, theme, origin, rng)
	local set = theme.Set and SETS[theme.Set]
	if not set then
		return false
	end
	local folder = Instance.new("Model")
	folder.Name = "Set"
	set(folder, origin, theme, rng)
	folder.Parent = model
	return true
end

return Stages

-- Futuristic fight locations: the set dressing behind and around each PvP stage, plus the stage's own
-- futuristic body (light beveled metal, thin accent trim, a small glowing keel). Layouts (width, platforms) stay in
-- Config.Arenas, so fights read exactly as before.
--
-- Animated bits (flying traffic, drones, spinning rings, sweeping lights, the hover train) are built here
-- standing still and tagged "FutureMover"; Effects.client moves them on each player's screen, so they are
-- smooth and cost no network traffic. Everything here is scenery: no collisions, no queries.
local CollectionService = game:GetService("CollectionService")

local Visuals = require(script.Parent.Visuals)

local M = Enum.Material
local R90 = math.rad(90)

local Future = {}

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local function box(parent, size, cf, color, material, extra)
	local props = {
		Size = size,
		CFrame = cf,
		Color = color,
		Material = material or M.SmoothPlastic,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Parent = parent,
	}
	if extra then
		for k, v in extra do
			props[k] = v
		end
	end
	return Visuals.Part(props)
end

local function ball(parent, size, cf, color, material, extra)
	local part = box(parent, size, cf, color, material, extra)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return part
end

local function cyl(parent, length, diameter, cf, color, material, extra)
	extra = extra or {}
	extra.Shape = Enum.PartType.Cylinder
	return box(parent, Vector3.new(length, diameter, diameter), cf, color, material, extra)
end

local function neon(parent, size, cf, color, extra)
	return box(parent, size, cf, color, M.Neon, extra)
end

-- Tag something for client-side animation. mode: "Lane" | "Spin" | "Bob" | "Sweep".
local function animate(inst, mode, attrs)
	inst:SetAttribute("Mode", mode)
	for k, v in attrs do
		inst:SetAttribute(k, v)
	end
	CollectionService:AddTag(inst, "FutureMover")
	return inst
end

local function light(part, color, range, brightness)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = part
	return l
end

local function dust(part, color, rate)
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(color)
	e.LightEmission = 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.35), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new(0.3)
	e.Lifetime = NumberRange.new(4, 7)
	e.Rate = rate
	e.Speed = NumberRange.new(0.5, 2)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Parent = part
	CollectionService:AddTag(e, "FutureFX") -- mobile halves these
	return e
end

-- Clean daylight palette: white panels, sky-reflecting glass, brushed silver. Glow is only a small accent.
local WHITE = rgb(238, 240, 244)
local SILVER = rgb(168, 176, 192)
local GLASS = rgb(92, 148, 210)
local LEAF = rgb(96, 172, 84)

-- A modern tower: sky-blue reflective glass, white floor slabs and corner fins, a white crown.
-- detail=false (far layers) keeps it to two parts. Some towers are round.
-- soft = the clean art style: pale matte towers that sit back, so the fighters and stage stand out.
local function tower(parent, base, w, h, d, accent, rng, detail, soft)
	local glass = soft and rgb(196, 212, 232):Lerp(rgb(176, 196, 224), rng:NextNumber()) or GLASS:Lerp(rgb(52, 98, 172), rng:NextNumber(0, 0.7))
	local material = soft and M.SmoothPlastic or M.Glass
	local reflect = soft and 0 or 0.3
	local round = rng:NextNumber() < 0.3
	if round then
		cyl(parent, h, w, CFrame.new(base + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, 0, R90), glass, material, { Reflectance = reflect })
	else
		box(parent, Vector3.new(w, h, d), CFrame.new(base + Vector3.new(0, h / 2, 0)), glass, material, { Reflectance = reflect })
	end
	if soft then
		detail = false -- no busy window bands
	end
	if detail then
		for k = 1, 4 do
			local y = h * k / 5
			if round then
				cyl(parent, 0.9, w + 0.8, CFrame.new(base + Vector3.new(0, y, 0)) * CFrame.Angles(0, 0, R90), WHITE, M.SmoothPlastic)
			else
				box(parent, Vector3.new(w + 0.6, 0.9, d + 0.6), CFrame.new(base + Vector3.new(0, y, 0)), WHITE, M.SmoothPlastic)
			end
		end
		if not round then
			for _, sx in { -1, 1 } do
				box(parent, Vector3.new(1.4, h, 1.4), CFrame.new(base + Vector3.new(sx * w / 2, h / 2, d / 2)), WHITE, M.SmoothPlastic)
			end
		end
	end
	local crownD = round and w or d
	box(parent, Vector3.new(w + 1, 2.5, crownD + 1), CFrame.new(base + Vector3.new(0, h + 1.25, 0)), WHITE, M.SmoothPlastic)
	if detail then
		if rng:NextNumber() < 0.55 then
			-- rooftop garden
			ball(parent, Vector3.new(w * 0.7, w * 0.35, crownD * 0.7), CFrame.new(base + Vector3.new(0, h + 3.2, 0)), LEAF, M.Grass)
		else
			neon(parent, Vector3.new(w * 0.6, 0.35, 0.35), CFrame.new(base + Vector3.new(0, h + 1.25, crownD / 2 + 0.55)), accent)
		end
	end
end

-- A holographic billboard: a white frame with a bright panel and big text facing the camera.
local function holo(parent, cf, w, h, color, text)
	box(parent, Vector3.new(w + 1, h + 1, 0.4), cf * CFrame.new(0, 0, -0.3), WHITE, M.SmoothPlastic)
	local panel = box(parent, Vector3.new(w, h, 0.2), cf, color, M.SmoothPlastic)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back -- +Z: the side the fight camera sees
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.Parent = panel
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = color
	label.BackgroundTransparency = 0
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.5
	label.Text = text
	label.Parent = gui
	return panel
end

-- A sleek white hover car / drone with a small colored underglow, flying along a lane (client moves it).
local function flyer(parent, pos, color, speed, from, to, phase, size)
	size = size or 1
	local body = box(parent, Vector3.new(4, 1.1, 1.8) * size, CFrame.new(pos), WHITE, M.SmoothPlastic, { Reflectance = 0.1 })
	local glow = neon(parent, Vector3.new(3, 0.2, 1.2) * size, CFrame.new(pos - Vector3.new(0, 0.6 * size, 0)), color)
	for _, p in { body, glow } do
		animate(p, "Lane", { From = from, To = to, Speed = speed, Phase = phase })
	end
end

local function cloud(parent, p, s)
	ball(parent, Vector3.new(s * 1.8, s * 0.55, s), CFrame.new(p), rgb(252, 253, 255), M.SmoothPlastic)
	ball(parent, Vector3.new(s, s * 0.6, s * 0.7), CFrame.new(p + Vector3.new(s * 0.35, s * 0.2, 0)), rgb(250, 251, 255), M.SmoothPlastic)
end

local function tree(parent, base, s, leaf)
	cyl(parent, s, s * 0.12, CFrame.new(base + Vector3.new(0, s / 2, 0)) * CFrame.Angles(0, 0, R90), rgb(110, 80, 60), M.Wood)
	ball(parent, Vector3.new(s * 0.9, s * 0.7, s * 0.9), CFrame.new(base + Vector3.new(0, s * 1.05, 0)), leaf or LEAF, M.Grass)
end

-- Stage body ------------------------------------------------------------------------------------------
-- The stage's underside: a clean beveled hull in light metal, with one accent seam and a small glowing keel.
local function techHull(model, origin, width, hullColor, accent)
	local half = width / 2
	box(model, Vector3.new(width * 0.78, 6, 14), CFrame.new(origin - Vector3.new(0, 11, 0)), hullColor, M.Metal)
	for _, side in { -1, 1 } do
		-- tapering ends (wedge pointing down/outward)
		box(model, Vector3.new(14, 6, width * 0.11 + 0.01), CFrame.new(origin + Vector3.new(side * (half * 0.78 + width * 0.055), -11, 0)) * CFrame.Angles(0, side * R90, math.rad(180)), hullColor, M.Metal, { Shape = Enum.PartType.Wedge })
	end
	box(model, Vector3.new(width * 0.45, 5, 10), CFrame.new(origin - Vector3.new(0, 16.5, 0)), hullColor:Lerp(rgb(90, 96, 110), 0.3), M.Metal)
	neon(model, Vector3.new(width * 0.78, 0.25, 14.1), CFrame.new(origin - Vector3.new(0, 8.2, 0)), accent, { Transparency = 0.3 })
	local keel = neon(model, Vector3.new(2, 2, 2), CFrame.new(origin - Vector3.new(0, 19.5, 0)), accent, { Shape = Enum.PartType.Ball })
	light(keel, accent, 18, 1)
end

-- Trims on the stage top: one thin bright front edge and small corner posts.
local function stageTrim(model, origin, width, accent)
	local half = width / 2
	-- A dark outline along the stage's top edges: the edge reads clearly against any background.
	box(model, Vector3.new(width + 0.6, 0.5, 0.5), CFrame.new(origin + Vector3.new(0, -0.45, 8.15)), rgb(28, 32, 48), M.SmoothPlastic)
	for _, side in { -1, 1 } do
		box(model, Vector3.new(0.5, 0.5, 16.6), CFrame.new(origin + Vector3.new(side * (half + 0.15), -0.45, 0)), rgb(28, 32, 48), M.SmoothPlastic)
	end
	neon(model, Vector3.new(width + 0.2, 0.25, 0.25), CFrame.new(origin + Vector3.new(0, -0.15, 8.05)), accent)
	for _, side in { -1, 1 } do
		neon(model, Vector3.new(0.3, 6, 0.3), CFrame.new(origin + Vector3.new(side * (half + 0.05), -3.2, 8.05)), accent, { Transparency = 0.2 })
	end
end

-- Sets --------------------------------------------------------------------------------------------------
-- Sky City: a bright daytime skyline of glass towers with rooftop gardens, hover traffic and clouds.
local function skyCity(model, origin, theme, rng)
	techHull(model, origin, theme.Width, SILVER, theme.Accent)
	-- Helipad ring painted on the roof.
	cyl(model, 0.06, 18, CFrame.new(origin + Vector3.new(0, 0.03, 0)) * CFrame.Angles(0, 0, R90), WHITE, M.SmoothPlastic, { Transparency = 0.2 })
	local accents = { theme.Accent, rgb(255, 170, 60), rgb(120, 220, 140) }
	local soft = theme.Clean == true
	for layer = 1, 3 do
		local z = origin.Z - (soft and 80 or 40) - layer * (soft and 50 or 40)
		local x = origin.X - 240
		while x < origin.X + 240 do
			local w = rng:NextNumber(14, 24)
			local h = rng:NextNumber(60, 140) + layer * 25
			tower(model, Vector3.new(x + w / 2, origin.Y - 110, z + rng:NextNumber(-6, 6)), w, h, 14, accents[rng:NextInteger(1, 3)], rng, layer == 1, soft)
			x += w + rng:NextNumber(soft and 10 or 4, soft and 22 or 10)
		end
	end
	-- Parks and a river far below.
	box(model, Vector3.new(600, 2, 360), CFrame.new(origin + Vector3.new(0, -112, -100)), rgb(110, 170, 90), M.Grass)
	box(model, Vector3.new(600, 2.2, 22), CFrame.new(origin + Vector3.new(0, -112, -30)), rgb(90, 170, 220), M.Glass, { Reflectance = 0.4 })
	-- A glass sky bridge between the near towers, and billboards.
	box(model, Vector3.new(120, 3, 6), CFrame.new(origin + Vector3.new(0, 34, -70)), GLASS, M.Glass, { Reflectance = 0.3, Transparency = 0.2 })
	box(model, Vector3.new(120, 0.8, 6.4), CFrame.new(origin + Vector3.new(0, 32.4, -70)), WHITE, M.SmoothPlastic)
	holo(model, CFrame.new(origin + Vector3.new(-62, 22, -44)), 18, 9, theme.Accent, "SMASH")
	holo(model, CFrame.new(origin + Vector3.new(70, 30, -52)), 16, 8, rgb(255, 150, 40), "SKY CITY")
	-- Hover traffic: three lanes at different depths and heights.
	local lanes = { { -30, 14, 20 }, { -46, 30, -26 }, { -62, 4, 34 } }
	for li, lane in lanes do
		for k = 1, 2 do -- a calm sky: a couple of cars per lane, not a swarm
			flyer(model, origin + Vector3.new(0, lane[2], lane[1]), accents[(li + k) % 3 + 1], lane[3], origin.X - 200, origin.X + 200, k * 200, 1.2)
		end
	end
	for _ = 1, 8 do
		cloud(model, origin + Vector3.new(rng:NextNumber(-260, 260), rng:NextNumber(50, 110), rng:NextNumber(-260, -140)), rng:NextNumber(30, 60))
	end
end

local function orbital(model, origin, theme, _rng)
	local half = theme.Width / 2
	techHull(model, origin, theme.Width, rgb(200, 205, 215), theme.Accent)
	-- A big planet below/behind with an atmosphere glow.
	ball(model, Vector3.new(520, 520, 520), CFrame.new(origin + Vector3.new(60, -360, -420)), rgb(40, 90, 170), M.SmoothPlastic)
	ball(model, Vector3.new(540, 540, 540), CFrame.new(origin + Vector3.new(60, -360, -420)), rgb(120, 200, 255), M.Neon, { Transparency = 0.9 })
	ball(model, Vector3.new(60, 60, 60), CFrame.new(origin + Vector3.new(-160, 70, -360)), rgb(220, 210, 190), M.Slate)
	-- The station's ring behind the stage (segments, spinning slowly as one model).
	local ring = Instance.new("Model")
	ring.Name = "Ring"
	local center = origin + Vector3.new(0, 10, -70)
	local hub = box(ring, Vector3.new(6, 6, 6), CFrame.new(center), rgb(60, 64, 76), M.Metal)
	local n = 20
	for i = 1, n do
		local a = i / n * math.pi * 2
		local r = 58
		local p = center + Vector3.new(math.cos(a) * r, math.sin(a) * r, 0)
		box(ring, Vector3.new(19, 6, 8), CFrame.new(p) * CFrame.Angles(0, 0, a + R90), rgb(215, 220, 230), M.Metal)
		neon(ring, Vector3.new(18, 0.6, 8.2), CFrame.new(p) * CFrame.Angles(0, 0, a + R90) * CFrame.new(0, -3.1, 0), theme.Accent, { Transparency = 0.2 })
	end
	for i = 1, 4 do
		local a = i / 4 * math.pi * 2
		box(ring, Vector3.new(2, 56, 2), CFrame.new(center + Vector3.new(math.cos(a) * 28, math.sin(a) * 28, 0)) * CFrame.Angles(0, 0, a + R90), rgb(150, 155, 170), M.Metal)
	end
	ring.PrimaryPart = hub
	ring.Parent = model
	animate(ring, "Spin", { Speed = 0.06, Axis = "Z" })
	-- Solar panel arrays and a docking arm.
	for _, side in { -1, 1 } do
		for k = 0, 2 do
			local p = origin + Vector3.new(side * (half + 26 + k * 13), 6, -22)
			box(model, Vector3.new(11, 7, 0.3), CFrame.new(p) * CFrame.Angles(math.rad(-20), 0, 0), rgb(30, 50, 110), M.Glass, { Reflectance = 0.4 })
			neon(model, Vector3.new(11.2, 0.15, 0.32), CFrame.new(p) * CFrame.Angles(math.rad(-20), 0, 0), rgb(120, 200, 255))
		end
		box(model, Vector3.new(42, 1, 1), CFrame.new(origin + Vector3.new(side * (half + 32), 6, -22)), rgb(160, 165, 175), M.Metal)
	end
	-- Shuttles drifting past and maintenance drones.
	for k = 1, 3 do
		flyer(model, origin + Vector3.new(0, 26 + k * 6, -40 - k * 12), theme.Accent, 9 + k * 3, origin.X - 220, origin.X + 220, k * 140, 2)
	end
	for _, x in { -half - 8, half + 8 } do
		local drone = ball(model, Vector3.new(2.4, 1.4, 2.4), CFrame.new(origin + Vector3.new(x, 16, -6)), rgb(230, 235, 240), M.Metal)
		animate(drone, "Bob", { Amp = 1.5, Period = 3.2, Phase = x })
		local eye = neon(model, Vector3.new(0.8, 0.4, 0.8), CFrame.new(origin + Vector3.new(x, 15.3, -6)), theme.Accent)
		animate(eye, "Bob", { Amp = 1.5, Period = 3.2, Phase = x })
	end
end

-- Sunset Dojo: a white-and-wood temple hall with a curved slate roof, cherry trees and snowy mountains at golden hour.
local function sunsetDojo(model, origin, theme, rng)
	local half = theme.Width / 2
	local WOOD = rgb(128, 84, 58)
	local ROOF = rgb(66, 76, 98)
	techHull(model, origin, theme.Width, rgb(226, 220, 210), theme.Accent)
	-- A red gate behind the stage.
	local gate = origin + Vector3.new(0, 0, -22)
	for _, x in { -18, 18 } do
		cyl(model, 26, 1.8, CFrame.new(gate + Vector3.new(x, 13, 0)) * CFrame.Angles(0, 0, R90), rgb(205, 60, 48), M.SmoothPlastic)
	end
	box(model, Vector3.new(50, 2.2, 3.4), CFrame.new(gate + Vector3.new(0, 26, 0)), rgb(40, 36, 40), M.SmoothPlastic)
	box(model, Vector3.new(44, 1.6, 2.6), CFrame.new(gate + Vector3.new(0, 22, 0)), rgb(205, 60, 48), M.SmoothPlastic)
	-- The hall: white walls, wood posts, warm lit windows and a two-tier slate roof.
	local hall = origin + Vector3.new(0, 0, -44)
	box(model, Vector3.new(70, 18, 12), CFrame.new(hall + Vector3.new(0, 9, 0)), rgb(242, 238, 230), M.SmoothPlastic)
	for i = -3, 3 do
		box(model, Vector3.new(1.4, 18, 1), CFrame.new(hall + Vector3.new(i * 10, 9, 6.2)), WOOD, M.Wood)
		if i < 3 then
			neon(model, Vector3.new(6, 6, 0.3), CFrame.new(hall + Vector3.new(i * 10 + 5, 10, 6.1)), rgb(255, 205, 140), { Transparency = 0.25 })
		end
	end
	box(model, Vector3.new(71, 1.2, 1.2), CFrame.new(hall + Vector3.new(0, 17.6, 6.2)), WOOD, M.Wood)
	for tier = 0, 1 do
		local y = 20 + tier * 9
		local w = 84 - tier * 26
		box(model, Vector3.new(w, 6, 9), CFrame.new(hall + Vector3.new(0, y, 4.5)) * CFrame.Angles(0, math.rad(180), 0), ROOF, M.Slate, { Shape = Enum.PartType.Wedge })
		box(model, Vector3.new(w, 6, 9), CFrame.new(hall + Vector3.new(0, y, -4.5)), ROOF, M.Slate, { Shape = Enum.PartType.Wedge })
		box(model, Vector3.new(w + 0.2, 0.5, 0.5), CFrame.new(hall + Vector3.new(0, y - 3, 9)), rgb(230, 190, 90), M.Metal)
	end
	-- Cherry trees, a lawn and lanterns.
	box(model, Vector3.new(300, 2, 90), CFrame.new(origin + Vector3.new(0, -8, -40)), rgb(108, 168, 86), M.Grass)
	for _ = 1, 10 do
		local x = rng:NextNumber(-130, 130)
		if math.abs(x) > half + 6 then
			tree(model, origin + Vector3.new(x, -7, rng:NextNumber(-60, -14)), rng:NextNumber(10, 15), rgb(255, 176, 205))
		end
	end
	for k = 1, 6 do
		local p = origin + Vector3.new(-half - 10 + k * (theme.Width + 20) / 6, 24 + (k % 2) * 6, -12)
		local lantern = neon(model, Vector3.new(1.4, 2, 1.4), CFrame.new(p), rgb(255, 180, 100), { Transparency = 0.1 })
		animate(lantern, "Bob", { Amp = 1.2, Period = 4 + k * 0.3, Phase = k })
	end
	-- Mountains with snow caps far away.
	for i = 1, 6 do
		local base = origin + Vector3.new(-360 + i * 110, -60, -420 - rng:NextNumber(0, 120))
		local h = rng:NextNumber(160, 240)
		ball(model, Vector3.new(h * 1.5, h * 1.2, h), CFrame.new(base + Vector3.new(0, h * 0.2, 0)), rgb(112, 124, 120), M.Rock)
		ball(model, Vector3.new(h * 0.55, h * 0.25, h * 0.45), CFrame.new(base + Vector3.new(0, h * 0.72, 0)), rgb(248, 248, 252), M.Snow)
	end
	for _ = 1, 6 do
		cloud(model, origin + Vector3.new(rng:NextNumber(-260, 260), rng:NextNumber(60, 120), rng:NextNumber(-300, -200)), rng:NextNumber(30, 60))
	end
	local d = box(model, Vector3.new(2, 2, 2), CFrame.new(origin + Vector3.new(0, 10, 0)), rgb(0, 0, 0), M.SmoothPlastic, { Transparency = 1 })
	dust(d, rgb(255, 190, 215), 3) -- drifting petals
end

-- Maglev Line: a white bullet train zooming along an elevated line through a sunny glass city.
local function maglev(model, origin, theme, rng)
	local half = theme.Width / 2
	techHull(model, origin, theme.Width, SILVER, theme.Accent)
	local railY = origin.Y - 4
	for _, z in { -20, -34 } do
		box(model, Vector3.new(600, 1.6, 3), CFrame.new(Vector3.new(origin.X, railY, origin.Z + z)), WHITE, M.SmoothPlastic)
		neon(model, Vector3.new(600, 0.25, 0.3), CFrame.new(Vector3.new(origin.X, railY + 0.9, origin.Z + z + 1.4)), theme.Accent, { Transparency = 0.2 })
	end
	for x = -150, 150, 30 do
		box(model, Vector3.new(3, 60, 3), CFrame.new(origin + Vector3.new(x, -34, -27)), WHITE, M.SmoothPlastic)
	end
	-- The train (one model, moved on screen).
	local train = Instance.new("Model")
	train.Name = "Train"
	local tz = origin.Z - 20
	local nose = box(train, Vector3.new(16, 6, 5), CFrame.new(Vector3.new(origin.X, railY + 4, tz)), WHITE, M.SmoothPlastic, { Reflectance = 0.15 })
	for c = 1, 4 do
		local cx = origin.X - c * 17
		box(train, Vector3.new(16, 6, 5), CFrame.new(Vector3.new(cx, railY + 4, tz)), WHITE, M.SmoothPlastic, { Reflectance = 0.15 })
		box(train, Vector3.new(14, 1.6, 5.1), CFrame.new(Vector3.new(cx, railY + 4.8, tz)), rgb(40, 70, 110), M.Glass, { Reflectance = 0.4 })
		neon(train, Vector3.new(16.1, 0.3, 5.1), CFrame.new(Vector3.new(cx, railY + 1.6, tz)), theme.Accent)
	end
	train.PrimaryPart = nose
	train.Parent = model
	animate(train, "Lane", { From = origin.X - 420, To = origin.X + 420, Speed = 130, Phase = 0, Gap = 6 })
	-- Glass city behind, a park below, tunnel portals at the ends.
	for i = 1, 14 do
		local x = origin.X - 220 + i * 30 + rng:NextNumber(-6, 6)
		tower(model, Vector3.new(x, origin.Y - 80, origin.Z - 110 - rng:NextNumber(0, 60)), rng:NextNumber(16, 26), rng:NextNumber(70, 150), 16, theme.Accent, rng, i % 2 == 0, theme.Clean == true)
	end
	box(model, Vector3.new(600, 2, 300), CFrame.new(origin + Vector3.new(0, -82, -90)), rgb(110, 170, 90), M.Grass)
	for _ = 1, 12 do
		tree(model, origin + Vector3.new(rng:NextNumber(-200, 200), -81, rng:NextNumber(-90, -40)), rng:NextNumber(8, 14))
	end
	for _, side in { -1, 1 } do
		local arch = origin + Vector3.new(side * (half + 40), -4, -27)
		box(model, Vector3.new(4, 22, 20), CFrame.new(arch + Vector3.new(0, 11, 0)), WHITE, M.SmoothPlastic)
		neon(model, Vector3.new(4.2, 0.4, 20.2), CFrame.new(arch + Vector3.new(0, 21, 0)), theme.Accent, { Transparency = 0.2 })
	end
	holo(model, CFrame.new(origin + Vector3.new(0, 24, -40)), 22, 6, theme.Accent, "MAGLEV LINE 7")
	for k = 1, 3 do
		flyer(model, origin + Vector3.new(0, 18 + k * 7, -50 - k * 10), theme.Accent, 16 + k * 4, origin.X - 200, origin.X + 200, k * 90, 1.1)
	end
	for _ = 1, 6 do
		cloud(model, origin + Vector3.new(rng:NextNumber(-260, 260), rng:NextNumber(60, 110), rng:NextNumber(-280, -180)), rng:NextNumber(30, 60))
	end
end

-- Solar Core: a clean-energy plant in daylight. A glowing core column with spinning rings, white cooling
-- towers, a field of solar mirrors and catwalks.
local function solarCore(model, origin, theme, rng)
	local half = theme.Width / 2
	techHull(model, origin, theme.Width, SILVER, theme.Accent)
	local core = origin + Vector3.new(0, 0, -46)
	cyl(model, 160, 12, CFrame.new(core + Vector3.new(0, 10, 0)) * CFrame.Angles(0, 0, R90), rgb(90, 255, 230), M.Neon, { Transparency = 0.2 })
	cyl(model, 160, 17, CFrame.new(core + Vector3.new(0, 10, 0)) * CFrame.Angles(0, 0, R90), rgb(170, 235, 240), M.Glass, { Transparency = 0.6, Reflectance = 0.2 })
	for k = 1, 3 do
		local ringModel = Instance.new("Model")
		ringModel.Name = "CoreRing"
		local y = core.Y - 10 + k * 14
		local hub = box(ringModel, Vector3.new(1, 1, 1), CFrame.new(Vector3.new(core.X, y, core.Z)), rgb(0, 0, 0), M.SmoothPlastic, { Transparency = 1 })
		for i = 1, 12 do
			local a = i / 12 * math.pi * 2
			local p = Vector3.new(core.X + math.cos(a) * 15, y, core.Z + math.sin(a) * 15)
			box(ringModel, Vector3.new(8.2, 1.6, 2), CFrame.lookAt(p, Vector3.new(core.X, y, core.Z)) * CFrame.Angles(0, R90, 0), WHITE, M.SmoothPlastic)
		end
		ringModel.PrimaryPart = hub
		ringModel.Parent = model
		animate(ringModel, "Spin", { Speed = (k % 2 == 0 and -1 or 1) * (0.4 + k * 0.15), Axis = "Y" })
	end
	-- Catwalks, pipes and hazard stripes by the stage.
	for _, side in { -1, 1 } do
		box(model, Vector3.new(60, 1, 4), CFrame.new(origin + Vector3.new(side * (half + 26), -2, -14)), SILVER, M.DiamondPlate)
		cyl(model, 200, 4, CFrame.new(origin + Vector3.new(side * 60, 0, -30)), rgb(220, 222, 226), M.Metal)
		for k = 0, 4 do
			box(model, Vector3.new(4, 0.6, 0.62), CFrame.new(origin + Vector3.new(side * (half + 6 + k * 3), -0.4, 8.2)) * CFrame.Angles(0, 0, math.rad(45)), k % 2 == 0 and rgb(255, 200, 40) or rgb(40, 40, 44), M.SmoothPlastic)
		end
	end
	-- Ground, cooling towers and solar mirrors.
	box(model, Vector3.new(600, 2, 400), CFrame.new(origin + Vector3.new(0, -60, -140)), rgb(110, 165, 90), M.Grass)
	for i = -2, 2 do
		local p = origin + Vector3.new(i * 70 + rng:NextNumber(-10, 10), -60, -200 - math.abs(i) * 20)
		local h = rng:NextNumber(90, 130)
		cyl(model, h, 44, CFrame.new(p + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, 0, R90), rgb(232, 232, 236), M.Concrete)
		cyl(model, 3, 46, CFrame.new(p + Vector3.new(0, h * 0.8, 0)) * CFrame.Angles(0, 0, R90), theme.Accent, M.SmoothPlastic)
	end
	for row = 0, 2 do
		for col = -5, 5 do
			local p = origin + Vector3.new(col * 24, -56, -90 - row * 22)
			box(model, Vector3.new(16, 0.4, 9), CFrame.new(p) * CFrame.Angles(math.rad(25), 0, 0), rgb(40, 70, 130), M.Glass, { Reflectance = 0.5 })
		end
	end
	for _ = 1, 6 do
		cloud(model, origin + Vector3.new(rng:NextNumber(-260, 260), rng:NextNumber(70, 120), rng:NextNumber(-300, -220)), rng:NextNumber(30, 60))
	end
	local glow = box(model, Vector3.new(2, 2, 2), CFrame.new(core + Vector3.new(0, 10, 10)), rgb(0, 0, 0), M.SmoothPlastic, { Transparency = 1 })
	light(glow, rgb(80, 255, 230), 40, 1.5)
	dust(glow, rgb(160, 255, 235), 4)
end


local function skyIsland(model, origin, theme, rng)
	local half = theme.Width / 2
	-- The stage is a floating stone island with blue neon runes: rocky underbody tapering to a point.
	ball(model, Vector3.new(theme.Width + 4, 26, 20), CFrame.new(origin - Vector3.new(0, 12, 0)), rgb(120, 118, 128), M.Slate)
	ball(model, Vector3.new(theme.Width * 0.55, 30, 14), CFrame.new(origin - Vector3.new(0, 28, 0)), rgb(100, 96, 106), M.Rock)
	ball(model, Vector3.new(14, 22, 10), CFrame.new(origin - Vector3.new(0, 44, 0)), rgb(90, 86, 96), M.Rock)
	local crystal = neon(model, Vector3.new(4, 7, 4), CFrame.new(origin - Vector3.new(0, 52, 0)) * CFrame.Angles(0, math.rad(45), 0), theme.Accent)
	light(crystal, theme.Accent, 30, 2)
	-- Waterfalls spilling off both ends, with mist.
	for _, side in { -1, 1 } do
		local x = side * (half - 4)
		local fall = box(model, Vector3.new(5, 80, 0.6), CFrame.new(origin + Vector3.new(x, -42, 6.5)), rgb(150, 220, 255), M.Glass, { Transparency = 0.35 })
		local e = Instance.new("ParticleEmitter")
		e.Color = ColorSequence.new(rgb(230, 245, 255))
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 4) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(1.5, 2.5)
		e.Rate = 8
		e.Speed = NumberRange.new(10, 16)
		e.EmissionDirection = Enum.NormalId.Bottom
		e.Parent = fall
		CollectionService:AddTag(e, "FutureFX")
		-- vines hanging off the edge
		for k = 1, 3 do
			box(model, Vector3.new(0.4, rng:NextNumber(6, 14), 0.4), CFrame.new(origin + Vector3.new(x + side * (k - 2) * 2.5 - side * 6, -6, 8.2)), rgb(60, 140, 60), M.Grass)
		end
	end
	-- Rune pillars with glowing tops at the ends.
	for _, x in { -half - 5, half + 5 } do
		local base = origin + Vector3.new(x, -3, -5)
		box(model, Vector3.new(3, 18, 3), CFrame.new(base + Vector3.new(0, 9, 0)), rgb(150, 148, 158), M.Slate)
		neon(model, Vector3.new(0.3, 14, 3.05), CFrame.new(base + Vector3.new(0, 9, 0)), theme.Accent)
		local orb = neon(model, Vector3.new(2.6, 2.6, 2.6), CFrame.new(base + Vector3.new(0, 20, 0)), theme.Accent, { Shape = Enum.PartType.Ball })
		animate(orb, "Bob", { Amp = 0.8, Period = 3, Phase = x })
	end
	-- Other floating islands far away (some with their own waterfalls), and a sea of clouds below.
	for i = 1, 9 do
		local p = origin + Vector3.new(-260 + i * 58 + rng:NextNumber(-15, 15), rng:NextNumber(-20, 50), -90 - rng:NextNumber(0, 160))
		local s = rng:NextNumber(18, 40)
		ball(model, Vector3.new(s * 1.6, s * 0.5, s), CFrame.new(p), rgb(110, 160, 90), M.Grass)
		ball(model, Vector3.new(s * 1.2, s * 0.9, s * 0.8), CFrame.new(p - Vector3.new(0, s * 0.4, 0)), rgb(120, 116, 126), M.Rock)
		if i % 3 == 0 then
			box(model, Vector3.new(3, s * 2, 0.4), CFrame.new(p + Vector3.new(s * 0.5, -s, s * 0.4)), rgb(170, 225, 255), M.Glass, { Transparency = 0.4 })
		end
		if i % 2 == 0 then
			neon(model, Vector3.new(s * 1.6, 0.4, 0.4), CFrame.new(p + Vector3.new(0, s * 0.2, s * 0.5)), theme.Accent, { Transparency = 0.3 })
		end
	end
	for _ = 1, 18 do
		local p = origin + Vector3.new(rng:NextNumber(-300, 300), -70 + rng:NextNumber(-10, 6), rng:NextNumber(-260, 40))
		local s = rng:NextNumber(30, 70)
		ball(model, Vector3.new(s * 1.8, s * 0.5, s), CFrame.new(p), rgb(250, 252, 255), M.SmoothPlastic)
	end
	-- Light shafts from the sun.
	for k = 1, 3 do
		box(model, Vector3.new(10, 160, 2), CFrame.new(origin + Vector3.new(-80 + k * 50, 40, -120)) * CFrame.Angles(0, 0, math.rad(-18)), rgb(255, 245, 210), M.Neon, { Transparency = 0.92 })
	end
end

local SETS = {
	SkyCity = skyCity,
	Orbital = orbital,
	SunsetDojo = sunsetDojo,
	Maglev = maglev,
	SolarCore = solarCore,
	SkyIsland = skyIsland,
}

-- Builds a futuristic set (and the stage's trims). Returns true if the theme has one.
function Future.Build(model, theme, origin, rng)
	local set = theme.Future and SETS[theme.Future]
	if not set then
		return false
	end
	local folder = Instance.new("Model")
	folder.Name = "Set"
	stageTrim(folder, origin, theme.Width, theme.Accent)
	set(folder, origin, theme, rng)
	folder.Parent = model
	return true
end

-- Futuristic platform look: glowing underside strip + thin neon edges (they ride the platform).
function Future.PlatformTrim(model, theme, origin, x, h, w)
	local parts = {}
	table.insert(parts, neon(model, Vector3.new(w - 1, 0.25, 9), CFrame.new(origin + Vector3.new(x, h - 1.35, 0)), theme.Accent, { Transparency = 0.4 }))
	table.insert(parts, neon(model, Vector3.new(w + 0.1, 0.2, 0.2), CFrame.new(origin + Vector3.new(x, h - 0.05, 5.05)), theme.Accent))
	table.insert(parts, box(model, Vector3.new(w * 0.6, 0.8, 7), CFrame.new(origin + Vector3.new(x, h - 1.6, 0)), rgb(214, 218, 228), M.Metal))
	return parts
end

return Future

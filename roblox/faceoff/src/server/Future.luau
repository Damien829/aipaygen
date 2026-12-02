-- Futuristic fight locations: the set dressing behind and around each PvP stage, plus the stage's own
-- futuristic body (beveled metal, neon trim, glowing undersides). Layouts (width, platforms) stay in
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

-- A sleek glass tower: dark glass body, a lit crown, vertical neon edge lines and a few lit floor bands.
local function tower(parent, base, w, h, d, glass, accent, rng, bands)
	box(parent, Vector3.new(w, h, d), CFrame.new(base + Vector3.new(0, h / 2, 0)), glass, M.Glass, { Reflectance = 0.25 })
	for _, sx in { -1, 1 } do
		neon(parent, Vector3.new(0.35, h, 0.35), CFrame.new(base + Vector3.new(sx * w / 2, h / 2, d / 2)), accent)
	end
	box(parent, Vector3.new(w * 0.8, 2, d * 0.8), CFrame.new(base + Vector3.new(0, h + 1, 0)), rgb(30, 32, 44), M.Metal)
	neon(parent, Vector3.new(w * 0.82, 0.3, d * 0.82), CFrame.new(base + Vector3.new(0, h + 2.1, 0)), accent)
	for _ = 1, bands or 3 do
		local y = rng:NextNumber(0.15, 0.9) * h
		neon(parent, Vector3.new(w + 0.1, 0.25, d + 0.1), CFrame.new(base + Vector3.new(0, y, 0)), accent:Lerp(rgb(255, 255, 255), 0.3), { Transparency = 0.25 })
	end
end

-- A holographic billboard: a frame with a glowing panel and big text.
local function holo(parent, cf, w, h, color, text)
	box(parent, Vector3.new(w + 1, h + 1, 0.4), cf * CFrame.new(0, 0, -0.3), rgb(20, 22, 30), M.Metal)
	local panel = neon(parent, Vector3.new(w, h, 0.2), cf, color, { Transparency = 0.35 })
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.PixelsPerStud = 20
	gui.Parent = panel
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.4
	label.Text = text
	label.Parent = gui
	return panel
end

-- A sleek hover car / drone that flies along a lane (client moves it).
local function flyer(parent, pos, color, speed, from, to, phase, size)
	size = size or 1
	local body = box(parent, Vector3.new(4, 1.1, 1.8) * size, CFrame.new(pos), rgb(30, 32, 40), M.Metal)
	-- (a single part keeps the moving count low: the glow is a neon strip welded visually via a second part)
	local glow = neon(parent, Vector3.new(4.2, 0.25, 1.9) * size, CFrame.new(pos - Vector3.new(0, 0.55 * size, 0)), color)
	for _, p in { body, glow } do
		animate(p, "Lane", { From = from, To = to, Speed = speed, Phase = phase })
	end
end

-- Stage body ------------------------------------------------------------------------------------------
-- The stage's underside: a beveled hull that tapers down (wedges), with neon seams and a glowing keel.
local function techHull(model, origin, width, hullColor, accent)
	local half = width / 2
	box(model, Vector3.new(width * 0.78, 6, 14), CFrame.new(origin - Vector3.new(0, 11, 0)), hullColor, M.Metal)
	for _, side in { -1, 1 } do
		-- tapering ends (wedge pointing down/outward)
		box(model, Vector3.new(14, 6, width * 0.11 + 0.01), CFrame.new(origin + Vector3.new(side * (half * 0.78 + width * 0.055), -11, 0)) * CFrame.Angles(0, side * R90, math.rad(180)), hullColor, M.Metal, { Shape = Enum.PartType.Wedge })
	end
	box(model, Vector3.new(width * 0.45, 5, 10), CFrame.new(origin - Vector3.new(0, 16.5, 0)), hullColor:Lerp(rgb(0, 0, 0), 0.25), M.Metal)
	neon(model, Vector3.new(width * 0.46, 0.5, 10.2), CFrame.new(origin - Vector3.new(0, 19, 0)), accent)
	neon(model, Vector3.new(width * 0.78, 0.3, 14.2), CFrame.new(origin - Vector3.new(0, 8.2, 0)), accent, { Transparency = 0.2 })
	local keel = neon(model, Vector3.new(3, 3, 3), CFrame.new(origin - Vector3.new(0, 21, 0)), accent, { Shape = Enum.PartType.Ball })
	light(keel, accent, 26, 2)
end

-- Trims on the stage top: a bright front edge line, end caps and a subtle line along the back.
local function stageTrim(model, origin, width, accent)
	local half = width / 2
	neon(model, Vector3.new(width + 0.2, 0.35, 0.35), CFrame.new(origin + Vector3.new(0, -0.18, 8.05)), accent)
	neon(model, Vector3.new(width + 0.2, 0.25, 0.25), CFrame.new(origin + Vector3.new(0, -0.13, -8.05)), accent, { Transparency = 0.3 })
	for _, side in { -1, 1 } do
		neon(model, Vector3.new(0.4, 7.6, 16.3), CFrame.new(origin + Vector3.new(side * (half + 0.05), -4, 0)), accent, { Transparency = 0.15 })
	end
end

-- Sets --------------------------------------------------------------------------------------------------
local function neonCity(model, origin, theme, rng)
	local half = theme.Width / 2
	techHull(model, origin, theme.Width, rgb(84, 88, 112), theme.Accent)
	-- Helipad ring painted on the roof.
	cyl(model, 0.06, 18, CFrame.new(origin + Vector3.new(0, 0.03, 0)) * CFrame.Angles(0, 0, R90), rgb(255, 60, 200), M.Neon, { Transparency = 0.55 })
	-- Skyline: three depth layers of glass towers.
	local accents = { rgb(255, 60, 200), rgb(60, 220, 255), rgb(150, 90, 255) }
	for layer = 1, 3 do
		local z = origin.Z - 40 - layer * 40
		local x = origin.X - 240
		while x < origin.X + 240 do
			local w = rng:NextNumber(14, 24)
			local h = rng:NextNumber(60, 140) + layer * 25
			local shade = 62 - layer * 10
			tower(model, Vector3.new(x + w / 2, origin.Y - 110, z + rng:NextNumber(-6, 6)), w, h, 14, rgb(shade, shade + 6, shade + 22), accents[rng:NextInteger(1, 3)], rng, layer == 1 and 3 or 1)
			x += w + rng:NextNumber(3, 9)
		end
	end
	-- Holo billboards on the near towers.
	holo(model, CFrame.new(origin + Vector3.new(-62, 22, -44)), 18, 9, rgb(255, 60, 200), "SMASH")
	holo(model, CFrame.new(origin + Vector3.new(70, 30, -52)), 16, 8, rgb(60, 220, 255), "NEON CITY")
	-- Flying traffic: three lanes at different depths and heights.
	local lanes = { { -30, 14, 20 }, { -46, 30, -26 }, { -62, 4, 34 } }
	for li, lane in lanes do
		for k = 1, 4 do
			flyer(model, origin + Vector3.new(0, lane[2], lane[1]), accents[(li + k) % 3 + 1], lane[3], origin.X - 200, origin.X + 200, k * 100, 1.2)
		end
	end
	-- Searchlights sweeping the sky.
	for _, x in { -half - 14, half + 14 } do
		local beam = box(model, Vector3.new(3, 70, 3), CFrame.new(origin + Vector3.new(x, 30, -20)), rgb(180, 220, 255), M.Neon, { Transparency = 0.86 })
		animate(beam, "Sweep", { Amp = 25, Period = 7, Phase = x > 0 and 2 or 0, PivotY = -35 })
	end
	local d = box(model, Vector3.new(2, 2, 2), CFrame.new(origin), rgb(0, 0, 0), M.SmoothPlastic, { Transparency = 1 })
	dust(d, rgb(255, 120, 230), 3)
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

local function cyberDojo(model, origin, theme, rng)
	local half = theme.Width / 2
	techHull(model, origin, theme.Width, rgb(118, 88, 124), theme.Accent)
	-- A neon gate (torii shape) behind the stage, and the dojo hall in dark metal with glowing edges.
	local gate = origin + Vector3.new(0, 0, -22)
	for _, x in { -18, 18 } do
		cyl(model, 26, 1.6, CFrame.new(gate + Vector3.new(x, 13, 0)) * CFrame.Angles(0, 0, R90), rgb(30, 24, 36), M.Metal)
		neon(model, Vector3.new(0.3, 26, 1.7), CFrame.new(gate + Vector3.new(x, 13, 0.85)), theme.Accent)
	end
	box(model, Vector3.new(48, 2, 3), CFrame.new(gate + Vector3.new(0, 26, 0)), rgb(30, 24, 36), M.Metal)
	neon(model, Vector3.new(48.2, 0.4, 3.1), CFrame.new(gate + Vector3.new(0, 25, 0)), theme.Accent)
	box(model, Vector3.new(40, 1.4, 2.4), CFrame.new(gate + Vector3.new(0, 21, 0)), rgb(30, 24, 36), M.Metal)
	local hall = origin + Vector3.new(0, 0, -44)
	box(model, Vector3.new(70, 18, 12), CFrame.new(hall + Vector3.new(0, 9, 0)), rgb(26, 22, 34), M.Metal)
	for i = -3, 3 do
		neon(model, Vector3.new(0.4, 18, 0.4), CFrame.new(hall + Vector3.new(i * 10, 9, 6.1)), rgb(80, 220, 255), { Transparency = 0.2 })
	end
	for tier = 0, 1 do
		local y = 20 + tier * 9
		local w = 84 - tier * 26
		box(model, Vector3.new(w, 6, 9), CFrame.new(hall + Vector3.new(0, y, 4.5)) * CFrame.Angles(0, math.rad(180), 0), rgb(34, 30, 46), M.Metal, { Shape = Enum.PartType.Wedge })
		box(model, Vector3.new(w, 6, 9), CFrame.new(hall + Vector3.new(0, y, -4.5)), rgb(34, 30, 46), M.Metal, { Shape = Enum.PartType.Wedge })
		neon(model, Vector3.new(w + 0.2, 0.35, 0.35), CFrame.new(hall + Vector3.new(0, y - 3, 9)), theme.Accent)
	end
	-- Holographic blossom trees (glowing translucent canopies) and floating lantern drones.
	for _ = 1, 8 do
		local x = rng:NextNumber(-110, 110)
		if math.abs(x) > half + 6 then
			local base = origin + Vector3.new(x, -6, rng:NextNumber(-40, -14))
			cyl(model, 12, 1, CFrame.new(base + Vector3.new(0, 6, 0)) * CFrame.Angles(0, 0, R90), rgb(40, 30, 40), M.Metal)
			ball(model, Vector3.new(14, 9, 12), CFrame.new(base + Vector3.new(0, 14, 0)), rgb(255, 120, 200), M.Neon, { Transparency = 0.45 })
		end
	end
	for k = 1, 6 do
		local p = origin + Vector3.new(-half - 10 + k * (theme.Width + 20) / 6, 24 + (k % 2) * 6, -12)
		local lantern = neon(model, Vector3.new(1.4, 2, 1.4), CFrame.new(p), rgb(255, 170, 90), { Transparency = 0.1 })
		animate(lantern, "Bob", { Amp = 1.2, Period = 4 + k * 0.3, Phase = k })
	end
	-- Mountains with neon ridge lines far away, under a dusk sky.
	for i = 1, 6 do
		local base = origin + Vector3.new(-360 + i * 110, -60, -420 - rng:NextNumber(0, 120))
		local h = rng:NextNumber(160, 240)
		ball(model, Vector3.new(h * 1.5, h * 1.2, h), CFrame.new(base + Vector3.new(0, h * 0.2, 0)), rgb(40, 34, 60), M.Rock)
		ball(model, Vector3.new(h * 0.5, h * 0.2, h * 0.4), CFrame.new(base + Vector3.new(0, h * 0.7, 0)), theme.Accent, M.Neon, { Transparency = 0.6 })
	end
	local d = box(model, Vector3.new(2, 2, 2), CFrame.new(origin + Vector3.new(0, 10, 0)), rgb(0, 0, 0), M.SmoothPlastic, { Transparency = 1 })
	dust(d, rgb(255, 150, 210), 4)
end

local function hoverTrain(model, origin, theme, rng)
	local half = theme.Width / 2
	techHull(model, origin, theme.Width, rgb(104, 110, 128), theme.Accent)
	-- The maglev line behind: rails with neon guide strips on pylons.
	local railY = origin.Y - 4
	for _, z in { -20, -34 } do
		box(model, Vector3.new(600, 1.6, 3), CFrame.new(Vector3.new(origin.X, railY, origin.Z + z)), rgb(70, 74, 86), M.Metal)
		neon(model, Vector3.new(600, 0.3, 0.4), CFrame.new(Vector3.new(origin.X, railY + 0.95, origin.Z + z + 1.3)), theme.Accent)
	end
	for x = -150, 150, 30 do
		box(model, Vector3.new(3, 60, 3), CFrame.new(origin + Vector3.new(x, -34, -27)), rgb(60, 64, 76), M.Metal)
	end
	-- The train: a long sleek body that zooms past now and then (one model, moved on screen).
	local train = Instance.new("Model")
	train.Name = "Train"
	local tz = origin.Z - 20
	local nose = box(train, Vector3.new(16, 6, 5), CFrame.new(Vector3.new(origin.X, railY + 4, tz)), rgb(235, 238, 245), M.SmoothPlastic, { Reflectance = 0.1 })
	for c = 1, 4 do
		local cx = origin.X - c * 17
		box(train, Vector3.new(16, 6, 5), CFrame.new(Vector3.new(cx, railY + 4, tz)), rgb(235, 238, 245), M.SmoothPlastic, { Reflectance = 0.1 })
		neon(train, Vector3.new(14, 1.2, 5.1), CFrame.new(Vector3.new(cx, railY + 4.6, tz)), rgb(120, 220, 255), { Transparency = 0.2 })
		neon(train, Vector3.new(16.1, 0.3, 5.1), CFrame.new(Vector3.new(cx, railY + 1.3, tz)), theme.Accent)
	end
	neon(train, Vector3.new(0.4, 2, 5.1), CFrame.new(Vector3.new(origin.X + 8, railY + 4, tz)), rgb(255, 255, 255))
	train.PrimaryPart = nose
	train.Parent = model
	animate(train, "Lane", { From = origin.X - 420, To = origin.X + 420, Speed = 130, Phase = 0, Gap = 6 })
	-- City towers far behind and tunnel arches at the ends.
	for i = 1, 14 do
		local x = origin.X - 220 + i * 30 + rng:NextNumber(-6, 6)
		tower(model, Vector3.new(x, origin.Y - 80, origin.Z - 110 - rng:NextNumber(0, 60)), rng:NextNumber(16, 26), rng:NextNumber(70, 150), 16, rgb(62, 74, 104), i % 2 == 0 and theme.Accent or rgb(255, 120, 60), rng, 2)
	end
	for _, side in { -1, 1 } do
		local arch = origin + Vector3.new(side * (half + 40), -4, -27)
		box(model, Vector3.new(4, 22, 20), CFrame.new(arch + Vector3.new(0, 11, 0)), rgb(50, 54, 66), M.Metal)
		neon(model, Vector3.new(4.2, 0.5, 20.2), CFrame.new(arch + Vector3.new(0, 21, 0)), theme.Accent)
	end
	holo(model, CFrame.new(origin + Vector3.new(0, 24, -40)), 22, 6, theme.Accent, "MAGLEV LINE 7")
	for k = 1, 3 do
		flyer(model, origin + Vector3.new(0, 18 + k * 7, -50 - k * 10), rgb(255, 150, 60), 16 + k * 4, origin.X - 200, origin.X + 200, k * 90, 1.1)
	end
end

local function reactor(model, origin, theme, _rng)
	local half = theme.Width / 2
	techHull(model, origin, theme.Width, rgb(112, 112, 108), theme.Accent)
	-- The reactor core: a tall glowing column behind the stage, with rings spinning around it.
	local core = origin + Vector3.new(0, 0, -46)
	cyl(model, 160, 14, CFrame.new(core + Vector3.new(0, 10, 0)) * CFrame.Angles(0, 0, R90), rgb(80, 255, 230), M.Neon, { Transparency = 0.15 })
	cyl(model, 160, 18, CFrame.new(core + Vector3.new(0, 10, 0)) * CFrame.Angles(0, 0, R90), rgb(120, 255, 240), M.Glass, { Transparency = 0.75 })
	for k = 1, 3 do
		local ringModel = Instance.new("Model")
		ringModel.Name = "CoreRing"
		local y = core.Y - 10 + k * 14
		local hub = box(ringModel, Vector3.new(1, 1, 1), CFrame.new(Vector3.new(core.X, y, core.Z)), rgb(0, 0, 0), M.SmoothPlastic, { Transparency = 1 })
		for i = 1, 12 do
			local a = i / 12 * math.pi * 2
			local p = Vector3.new(core.X + math.cos(a) * 15, y, core.Z + math.sin(a) * 15)
			box(ringModel, Vector3.new(8.2, 1.6, 2), CFrame.lookAt(p, Vector3.new(core.X, y, core.Z)) * CFrame.Angles(0, R90, 0), rgb(70, 68, 66), M.Metal)
			neon(ringModel, Vector3.new(8.3, 0.4, 2.1), CFrame.lookAt(p, Vector3.new(core.X, y, core.Z)) * CFrame.Angles(0, R90, 0) * CFrame.new(0, 0.9, 0), theme.Accent)
		end
		ringModel.PrimaryPart = hub
		ringModel.Parent = model
		animate(ringModel, "Spin", { Speed = (k % 2 == 0 and -1 or 1) * (0.4 + k * 0.15), Axis = "Y" })
	end
	-- Catwalks, big pipes and hazard stripes.
	for _, side in { -1, 1 } do
		box(model, Vector3.new(60, 1, 4), CFrame.new(origin + Vector3.new(side * (half + 26), -2, -14)), rgb(60, 60, 62), M.DiamondPlate)
		neon(model, Vector3.new(60, 0.2, 0.2), CFrame.new(origin + Vector3.new(side * (half + 26), -1.4, -12)), theme.Accent)
		cyl(model, 200, 4, CFrame.new(origin + Vector3.new(side * 60, 0, -30)), rgb(110, 105, 95), M.Metal)
		for k = 0, 4 do
			box(model, Vector3.new(4, 0.6, 0.62), CFrame.new(origin + Vector3.new(side * (half + 6 + k * 3), -0.4, 8.2)) * CFrame.Angles(0, 0, math.rad(45)), k % 2 == 0 and rgb(255, 200, 40) or rgb(30, 30, 30), M.SmoothPlastic)
		end
	end
	-- A huge chamber wall with glowing vents, and scanning lasers sweeping across.
	box(model, Vector3.new(400, 220, 4), CFrame.new(origin + Vector3.new(0, 20, -80)), rgb(38, 36, 36), M.Metal)
	for i = -6, 6 do
		neon(model, Vector3.new(6, 30, 0.5), CFrame.new(origin + Vector3.new(i * 26, 10, -77.8)), rgb(255, 120, 40), { Transparency = 0.4 })
	end
	for _, x in { -half - 6, half + 6 } do
		local laser = neon(model, Vector3.new(0.3, 90, 0.3), CFrame.new(origin + Vector3.new(x, 40, -10)), rgb(255, 40, 60), { Transparency = 0.2 })
		animate(laser, "Sweep", { Amp = 30, Period = 5, Phase = x > 0 and 1.5 or 0, PivotY = 45 })
	end
	local glow = box(model, Vector3.new(2, 2, 2), CFrame.new(core + Vector3.new(0, 10, 10)), rgb(0, 0, 0), M.SmoothPlastic, { Transparency = 1 })
	light(glow, rgb(80, 255, 230), 60, 2.5)
	dust(glow, rgb(120, 255, 230), 5)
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
	NeonCity = neonCity,
	Orbital = orbital,
	CyberDojo = cyberDojo,
	HoverTrain = hoverTrain,
	Reactor = reactor,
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
	table.insert(parts, neon(model, Vector3.new(w - 1, 0.25, 9), CFrame.new(origin + Vector3.new(x, h - 1.35, 0)), theme.Accent, { Transparency = 0.1 }))
	table.insert(parts, neon(model, Vector3.new(w + 0.1, 0.2, 0.2), CFrame.new(origin + Vector3.new(x, h - 0.05, 5.05)), theme.Accent))
	table.insert(parts, box(model, Vector3.new(w * 0.6, 0.8, 7), CFrame.new(origin + Vector3.new(x, h - 1.6, 0)), rgb(30, 32, 40), M.Metal))
	return parts
end

return Future

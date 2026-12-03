-- Lobby playground: a place to roam and hang out between matches. Trampolines, a big slide, a sky
-- climb (a spiral of floating steps), giant beach balls to push around, and a star hunt: find all the
-- glowing stars (no reading needed) for a small coin gift once a day. No damage, no fighting here.
-- The bouncing and sliding feel lives on each client (Playground.client); this builds the place.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)
local Profile = require(script.Parent.Profile)
local Visuals = require(script.Parent.Visuals)

local P = Visuals.Part
local Sign = Visuals.Sign
local M = Enum.Material

local Playground = {}

Playground.Center = Vector3.new(100, 2, 95) -- ground surface is at y = 2 here (east of the Star Road)
local C = Playground.Center
local HALF_X, HALF_Z = 30, 26
local STAR_COINS = 50 -- all stars found: a small gift, once a day

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end
local function at(x, y, z)
	return C + Vector3.new(x, y, z)
end

local folder
local function part(props)
	props.Parent = props.Parent or folder
	return P(props)
end

local ORANGE, BLUE, YELLOW, TEAL = rgb(255, 140, 50), rgb(60, 150, 255), rgb(255, 205, 60), rgb(90, 200, 180)

local function trampoline(x, z, radius, power, color)
	part({ Name = "TrampolineFrame", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.2, radius * 2 + 1, radius * 2 + 1), CFrame = CFrame.new(at(x, 0.9, z)) * CFrame.Angles(0, 0, math.rad(90)), Color = rgb(50, 50, 64), Material = M.SmoothPlastic })
	local mat = part({ Name = "Trampoline", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, radius * 2, radius * 2), CFrame = CFrame.new(at(x, 1.6, z)) * CFrame.Angles(0, 0, math.rad(90)), Color = color, Material = M.Neon })
	mat:SetAttribute("Power", power)
	CollectionService:AddTag(mat, "PlayBounce")
	return mat
end

local stars = {} -- [i] = Part
local function star(i, position)
	local s = part({ Name = "PlayStar", Shape = Enum.PartType.Ball, Size = Vector3.new(2.4, 2.4, 2.4), CFrame = CFrame.new(position), Color = YELLOW, Material = M.Neon, CanCollide = false, CanQuery = false })
	s:SetAttribute("Index", i)
	CollectionService:AddTag(s, "PlayStar")
	local light = Instance.new("PointLight")
	light.Color = YELLOW
	light.Range = 8
	light.Brightness = 1.2
	light.Parent = s
	stars[i] = s
end

local function build()
	-- Soft play floor with a low fence (open on the west side, facing the Star Road).
	part({ Name = "PlayFloor", Size = Vector3.new(HALF_X * 2, 0.4, HALF_Z * 2), CFrame = CFrame.new(at(0, 0.2, 0)), Color = rgb(110, 200, 150), Material = M.SmoothPlastic })
	for _, side in { -1, 1 } do
		part({ Name = "Fence", Size = Vector3.new(HALF_X * 2 + 1, 2.4, 0.8), CFrame = CFrame.new(at(0, 1.2, side * (HALF_Z + 0.4))), Color = rgb(255, 255, 255), Material = M.SmoothPlastic })
	end
	part({ Name = "Fence", Size = Vector3.new(0.8, 2.4, HALF_Z * 2), CFrame = CFrame.new(at(HALF_X + 0.4, 1.2, 0)), Color = rgb(255, 255, 255), Material = M.SmoothPlastic })
	for _, side in { -1, 1 } do -- the west fence has a wide gap in the middle: the way in
		part({ Name = "Fence", Size = Vector3.new(0.8, 2.4, HALF_Z - 8), CFrame = CFrame.new(at(-HALF_X - 0.4, 1.2, side * (HALF_Z + 8) / 2)), Color = rgb(255, 255, 255), Material = M.SmoothPlastic })
	end
	-- Entrance arch.
	for _, side in { -1, 1 } do
		part({ Name = "ArchPost", Size = Vector3.new(1.4, 13, 1.4), CFrame = CFrame.new(at(-HALF_X - 0.4, 6.5, side * 8)), Color = ORANGE, Material = M.SmoothPlastic })
	end
	local arch = part({ Name = "Arch", Size = Vector3.new(1.4, 1.6, 17.4), CFrame = CFrame.new(at(-HALF_X - 0.4, 13.3, 0)), Color = ORANGE, Material = M.SmoothPlastic })
	Sign(arch, "🎈 PLAYGROUND", rgb(255, 220, 90), UDim2.fromOffset(360, 70), Vector3.new(0, 4, 0))

	-- Trampolines (north-west): four small ones and one mega trampoline.
	trampoline(-20, -16, 4, 62, BLUE)
	trampoline(-9, -16, 4, 62, ORANGE)
	trampoline(-20, -5, 4, 62, ORANGE)
	trampoline(-9, -5, 4, 62, BLUE)
	trampoline(2, -18, 5, 92, YELLOW)

	-- The big slide (east): a tower with a ladder, the slide comes down towards the south.
	local tower = at(18, 0, -14)
	local top = 16
	for _, dx in { -3.5, 3.5 } do
		for _, dz in { -3.5, 3.5 } do
			part({ Name = "TowerLeg", Size = Vector3.new(1, top, 1), CFrame = CFrame.new(tower + Vector3.new(dx, top / 2, dz)), Color = BLUE, Material = M.SmoothPlastic })
		end
	end
	part({ Name = "TowerDeck", Size = Vector3.new(8, 1, 8), CFrame = CFrame.new(tower + Vector3.new(0, top, 0)), Color = YELLOW, Material = M.SmoothPlastic })
	part({ Name = "TowerRoof", Size = Vector3.new(9, 0.6, 9), CFrame = CFrame.new(tower + Vector3.new(0, top + 8, 0)), Color = ORANGE, Material = M.SmoothPlastic })
	for _, dx in { -3.5, 3.5 } do
		part({ Name = "RoofPole", Size = Vector3.new(0.5, 8, 0.5), CFrame = CFrame.new(tower + Vector3.new(dx, top + 4, -3.5)), Color = BLUE, Material = M.SmoothPlastic })
	end
	part({ Name = "TowerRail", Size = Vector3.new(8, 2, 0.4), CFrame = CFrame.new(tower + Vector3.new(0, top + 1.5, -4)), Color = BLUE, Material = M.SmoothPlastic })
	local ladder = Instance.new("TrussPart")
	ladder.Name = "Ladder"
	ladder.Anchored = true
	ladder.Size = Vector3.new(2, top + 2, 2)
	ladder.CFrame = CFrame.new(tower + Vector3.new(5, (top + 2) / 2, 0))
	ladder.Color = rgb(240, 240, 250)
	ladder.Parent = folder
	-- The slide itself: from the south edge of the deck down to the floor.
	local slideTop = tower + Vector3.new(0, top + 0.4, 4)
	local slideBottom = tower + Vector3.new(0, 1.1, 30)
	local length = (slideBottom - slideTop).Magnitude
	local slideCF = CFrame.lookAt((slideTop + slideBottom) / 2, slideBottom)
	local slide = part({ Name = "Slide", Size = Vector3.new(5, 0.6, length), CFrame = slideCF, Color = ORANGE, Material = M.SmoothPlastic })
	slide:SetAttribute("Down", (slideBottom - slideTop).Unit)
	CollectionService:AddTag(slide, "PlaySlide")
	for _, side in { -1, 1 } do
		part({ Name = "SlideRail", Size = Vector3.new(0.5, 1.6, length), CFrame = slideCF * CFrame.new(side * 2.7, 0.8, 0), Color = YELLOW, Material = M.SmoothPlastic })
	end
	part({ Name = "SlideEnd", Size = Vector3.new(5, 0.4, 3), CFrame = CFrame.new(slideBottom + Vector3.new(0, -0.6, 2.4)), Color = YELLOW, Material = M.SmoothPlastic })

	-- Sky climb (south-west): a spiral of floating steps round a pole, a big star waits at the top.
	local climb = at(-15, 0, 12)
	part({ Name = "ClimbPole", Shape = Enum.PartType.Cylinder, Size = Vector3.new(28, 2, 2), CFrame = CFrame.new(climb + Vector3.new(0, 14, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = rgb(240, 240, 250), Material = M.SmoothPlastic })
	local steps = 8
	for i = 1, steps do
		local a = math.rad(200 + i * 52)
		local pos = climb + Vector3.new(math.cos(a) * 6.5, 1.6 + i * 2.6, math.sin(a) * 6.5)
		part({ Name = "SkyStep", Size = Vector3.new(5, 0.8, 5), CFrame = CFrame.new(pos) * CFrame.Angles(0, -a, 0), Color = i % 2 == 0 and BLUE or TEAL, Material = M.SmoothPlastic })
	end
	part({ Name = "SkyTop", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.8, 9, 9), CFrame = CFrame.new(climb + Vector3.new(0, 1.6 + (steps + 1) * 2.6, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = YELLOW, Material = M.SmoothPlastic })

	-- Benches to hang out on (north-east corner).
	for _, z in { -22, -16 } do
		local seat = Instance.new("Seat")
		seat.Name = "Bench"
		seat.Anchored = true
		seat.Size = Vector3.new(6, 0.8, 2.4)
		seat.CFrame = CFrame.new(at(26, 1.6, z)) * CFrame.Angles(0, math.rad(90), 0)
		seat.Color = rgb(170, 110, 60)
		seat.Material = M.SmoothPlastic
		seat.Parent = folder
	end

	-- The stars: everywhere you can bounce, slide or climb to.
	local spots = {
		climb + Vector3.new(0, 1.6 + (steps + 1) * 2.6 + 3, 0), -- top of the sky climb
		tower + Vector3.new(0, top + 3, 0), -- slide tower deck
		at(18, 11, 4), -- over the slide
		at(-20, 15, -16), -- over a trampoline
		at(-9, 15, -5), -- over a trampoline
		at(2, 25, -18), -- high over the mega trampoline
		at(18, 3, -14), -- under the slide tower
		at(26, 3, 22), -- far corner
		at(-24, 3, -22), -- by the trampolines
		climb + Vector3.new(math.cos(math.rad(200 + 4 * 52)) * 6.5, 1.6 + 4 * 2.6 + 3, math.sin(math.rad(200 + 4 * 52)) * 6.5), -- half way up
	}
	for i, p in spots do
		star(i, p)
	end

	-- Giant beach balls to push around.
	local colors = { ORANGE, BLUE, YELLOW }
	local homes = { at(2, 4, 4), at(-4, 4, -2), at(8, 4, -4) }
	local balls = {}
	for i, home in homes do
		local ball = part({ Name = "BeachBall", Shape = Enum.PartType.Ball, Size = Vector3.new(6, 6, 6), CFrame = CFrame.new(home), Color = colors[i], Material = M.SmoothPlastic, Anchored = false })
		ball.CustomPhysicalProperties = PhysicalProperties.new(0.05, 0.4, 0.6, 1, 1) -- light and bouncy
		balls[i] = { Part = ball, Home = home }
	end
	return balls
end

-- Every round: a ball that rolled out of the playground (or fell) pops back home.
local function keepBalls(balls)
	task.spawn(function()
		while true do
			task.wait(3)
			for _, b in balls do
				local p = b.Part.Position
				if p.Y < C.Y - 10 or math.abs(p.X - C.X) > HALF_X + 12 or math.abs(p.Z - C.Z) > HALF_Z + 12 then
					b.Part.AssemblyLinearVelocity = Vector3.zero
					b.Part.AssemblyAngularVelocity = Vector3.zero
					b.Part.CFrame = CFrame.new(b.Home)
				end
			end
		end
	end)
end

-- Star hunt: each player finds the stars on their own (found ones vanish only on their screen).
local found = {} -- [Player] = { [i] = true }
local function today()
	return os.time() // 86400
end
local function onStar(player, i)
	local mine = found[player]
	if not mine then
		mine = {}
		found[player] = mine
	end
	if mine[i] then
		return
	end
	mine[i] = true
	local count = 0
	for _ in mine do
		count += 1
	end
	local total = #stars
	local reward = nil
	if count == total then
		local data = DataService.Get(player)
		if data and data.PlayStarsDay ~= today() then
			data.PlayStarsDay = today()
			Profile.AddCoins(player, STAR_COINS)
			reward = STAR_COINS
		end
	end
	Remotes.Notify:FireClient(player, { Type = "PlayStar", Index = i, Found = count, Total = total, Coins = reward })
end

function Playground.Build(parent)
	folder = Instance.new("Model")
	folder.Name = "Playground"
	local balls = build()
	-- A signpost at the east end of the Star Road.
	local post = part({ Name = "PlayPost", Size = Vector3.new(0.6, 7, 0.6), CFrame = CFrame.new(at(-HALF_X - 4, 3.5, -14)), Color = rgb(120, 85, 50), Material = M.SmoothPlastic })
	Sign(post, "🎈 PLAYGROUND ➡", rgb(255, 200, 90), UDim2.fromOffset(280, 50), Vector3.new(0, 5, 0))
	folder.Parent = parent
	for i, s in stars do
		s.Touched:Connect(function(hit)
			local player = Players:GetPlayerFromCharacter(hit:FindFirstAncestorOfClass("Model"))
			if player then
				onStar(player, i)
			end
		end)
	end
	keepBalls(balls)
	Players.PlayerRemoving:Connect(function(player)
		found[player] = nil
	end)
end

return Playground

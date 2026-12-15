-- The Social Club: a futuristic hangout plaza next to the battle zone where players meet and do
-- things together between fights. DJ booth with a light show, a dance floor with emote pads,
-- lounge seats, a rooftop deck reached by an obstacle course (timed) or a lift, trampolines,
-- a photo booth, a Target Punch arcade game, live-fight screens, leaderboards, a trophy hall,
-- a daily-reward kiosk and a challenge ring.
--
-- Kid safety: there is no custom text anywhere (chat stays Roblox TextChatService, which filters
-- and respects each player's settings). Players interact only through preset actions: emotes,
-- challenges (rate limited, blockable, Match.luau) and invites through Roblox's own invite prompt.
-- Nothing can be traded. Leaderboards show Roblox display names only.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)
local Guard = require(script.Parent.Guard)
local Profile = require(script.Parent.Profile)
local Visuals = require(script.Parent.Visuals)

local P = Visuals.Part
local Sign = Visuals.Sign
local M = Enum.Material

local Club = {}

Club.Center = Vector3.new(103, 2.1, -98) -- the lobby ground surface here is at y = 2
local CENTER = Club.Center
local HALF_X, HALF_Z = 37, 34
local DECK_Y = 20 -- rooftop deck floor height

local WHITE = Color3.fromRGB(238, 240, 245)
local SILVER = Color3.fromRGB(190, 196, 210)
local GLASS = Color3.fromRGB(170, 215, 245)
local ACCENT = Color3.fromRGB(60, 190, 255)
local PINK = Color3.fromRGB(255, 90, 170)

local folder -- Model "SocialClub"

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local function at(x, y, z)
	return CENTER + Vector3.new(x, y, z)
end

local function part(props)
	props.Parent = props.Parent or folder
	return P(props)
end

local function deco(props)
	props.CanCollide = false
	props.CanQuery = false
	props.CanTouch = false
	return part(props)
end

local function anchor(position)
	return deco({ Name = "Anchor", Size = Vector3.one, Transparency = 1, CFrame = CFrame.new(position) })
end

local function prompt(target, action, objectText, onTrigger, distance)
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = action
	pp.ObjectText = objectText or ""
	pp.HoldDuration = 0
	pp.MaxActivationDistance = distance or 10
	pp.RequiresLineOfSight = false
	pp.KeyboardKeyCode = Enum.KeyCode.R -- E is the heavy attack, so prompts use R
	pp.GamepadKeyCode = Enum.KeyCode.ButtonL3
	pp.Parent = target
	pp.Triggered:Connect(function(player)
		if DataService.Get(player) and not Profile.GetActivity(player) then
			onTrigger(player)
		end
	end)
	return pp
end

-- Client-animated scenery (Effects.client moves anything tagged "FutureMover").
local function animate(inst, mode, attrs)
	inst:SetAttribute("Mode", mode)
	for k, v in attrs do
		inst:SetAttribute(k, v)
	end
	CollectionService:AddTag(inst, "FutureMover")
	return inst
end

local function rootOf(player)
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart"), character
end

local function playerFromHit(hit)
	local model = hit:FindFirstAncestorOfClass("Model")
	return model and Players:GetPlayerFromCharacter(model)
end

-- A board with a title and rows, on a wall-mounted panel facing +Z (toward the plaza).
local function board(cf, w, h, color, title)
	part({ Name = "BoardFrame", Size = Vector3.new(w + 1, h + 1, 0.6), CFrame = cf * CFrame.new(0, 0, -0.35), Color = WHITE, Material = M.SmoothPlastic })
	local panel = part({ Name = "Board", Size = Vector3.new(w, h, 0.2), CFrame = cf, Color = rgb(18, 22, 34), Material = M.SmoothPlastic })
	deco({ Name = "BoardTrim", Size = Vector3.new(w + 1.1, 0.3, 0.7), CFrame = cf * CFrame.new(0, h / 2 + 0.6, -0.3), Color = color, Material = M.Neon })
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 17 -- big, readable text
	gui.Parent = panel
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextSize = 17
	label.RichText = true
	label.TextWrapped = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Top
	label.Parent = gui
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = label
	local hex = string.format("#%02X%02X%02X", math.floor(color.R * 255 + 0.5), math.floor(color.G * 255 + 0.5), math.floor(color.B * 255 + 0.5))
	return function(lines)
		label.Text = '<font size="24" color="' .. hex .. '">' .. title .. "</font>\n" .. table.concat(lines, "\n")
	end
end

local function topLines(scores, format)
	local list = {}
	for _, entry in scores do
		table.insert(list, entry)
	end
	table.sort(list, function(a, b)
		return a.Better(a.Value, b.Value)
	end)
	local lines = {}
	for i = 1, math.min(6, #list) do
		table.insert(lines, i .. ". " .. list[i].Name .. "  ·  " .. format(list[i].Value))
	end
	if #lines == 0 then
		table.insert(lines, '<font color="#B4BED2">Nobody yet. Be the first!</font>')
	end
	return lines
end

-- Shell ------------------------------------------------------------------------------------------------
local function shell()
	part({ Name = "ClubFloor", Size = Vector3.new(HALF_X * 2, 0.4, HALF_Z * 2), CFrame = CFrame.new(at(0, 0.2, 0)), Color = rgb(214, 218, 228), Material = M.Concrete })
	deco({ Name = "FloorEdge", Size = Vector3.new(HALF_X * 2 + 0.4, 0.42, 0.5), CFrame = CFrame.new(at(0, 0.2, HALF_Z)), Color = ACCENT, Material = M.Neon })
	-- Path from the battle zone to the entrance (west side).
	part({ Name = "ClubPath", Size = Vector3.new(18, 0.3, 10), CFrame = CFrame.new(Vector3.new(CENTER.X - HALF_X - 8, CENTER.Y + 0.25, -80)), Color = rgb(70, 66, 78), Material = M.Slate })
	-- North wall (screens and boards hang on it).
	part({ Name = "NorthWall", Size = Vector3.new(HALF_X * 2, 20, 2), CFrame = CFrame.new(at(0, 10, -HALF_Z - 1)), Color = WHITE, Material = M.SmoothPlastic })
	deco({ Name = "WallStrip", Size = Vector3.new(HALF_X * 2, 0.4, 0.3), CFrame = CFrame.new(at(0, 19.4, -HALF_Z + 0.05)), Color = ACCENT, Material = M.Neon })
	-- Glass railings on the other sides, with the entrance gap facing the battle zone.
	local function rail(from, to)
		local mid = (from + to) / 2
		local len = (to - from).Magnitude
		local cf = CFrame.lookAt(mid, mid + (to - from).Unit)
		part({ Name = "Rail", Size = Vector3.new(0.4, 3.2, len), CFrame = cf + Vector3.new(0, 1.6, 0), Color = GLASS, Material = M.Glass, Transparency = 0.45 })
		deco({ Name = "RailTop", Size = Vector3.new(0.5, 0.25, len), CFrame = cf + Vector3.new(0, 3.3, 0), Color = SILVER, Material = M.Metal })
	end
	rail(at(-HALF_X, 0.4, -HALF_Z), at(-HALF_X, 0.4, 12))
	rail(at(-HALF_X, 0.4, 24), at(-HALF_X, 0.4, HALF_Z))
	rail(at(-HALF_X, 0.4, HALF_Z), at(HALF_X, 0.4, HALF_Z))
	rail(at(HALF_X, 0.4, HALF_Z), at(HALF_X, 0.4, -HALF_Z))
	-- Entrance arch with the club's name.
	for _, z in { 11, 25 } do
		part({ Name = "ArchPost", Size = Vector3.new(2, 14, 2), CFrame = CFrame.new(at(-HALF_X, 7, z)), Color = WHITE, Material = M.SmoothPlastic })
		deco({ Name = "ArchGlow", Size = Vector3.new(0.3, 12, 2.1), CFrame = CFrame.new(at(-HALF_X + 1.05, 7, z)), Color = PINK, Material = M.Neon })
	end
	part({ Name = "ArchTop", Size = Vector3.new(2.4, 2, 16), CFrame = CFrame.new(at(-HALF_X, 15, 18)), Color = WHITE, Material = M.SmoothPlastic })
	Sign(anchor(at(-HALF_X - 1, 19.5, 18)), '🎉 <font color="#FF5AAA">SOCIAL</font> <font color="#3CBEFF">CLUB</font>', Color3.new(1, 1, 1), UDim2.fromOffset(520, 90), Vector3.zero)
	Sign(anchor(at(-HALF_X - 1, 16.8, 18)), "Hang out · dance · play games · meet fighters", rgb(230, 236, 255), UDim2.fromOffset(520, 34), Vector3.zero, 40)
	-- A signpost from the battle zone.
	Sign(anchor(Vector3.new(CENTER.X - HALF_X - 14, CENTER.Y + 8, -74)), "🎉 SOCIAL CLUB ➡", Color3.new(1, 1, 1), UDim2.fromOffset(280, 50), Vector3.zero, 40)
	deco({ Name = "Post", Size = Vector3.new(0.6, 7, 0.6), CFrame = CFrame.new(Vector3.new(CENTER.X - HALF_X - 14, CENTER.Y + 3.5, -74)), Color = rgb(120, 85, 50), Material = M.Wood })
	-- Light pylons at the corners.
	for _, c in { { -HALF_X + 1, HALF_Z - 1 }, { HALF_X - 1, HALF_Z - 1 }, { HALF_X - 1, -HALF_Z + 2 } } do
		part({ Name = "Pylon", Size = Vector3.new(1.4, 16, 1.4), CFrame = CFrame.new(at(c[1], 8, c[2])), Color = WHITE, Material = M.SmoothPlastic })
		local cap = deco({ Name = "PylonCap", Shape = Enum.PartType.Ball, Size = Vector3.new(2, 2, 2), CFrame = CFrame.new(at(c[1], 16.6, c[2])), Color = ACCENT, Material = M.Neon })
		local light = Instance.new("PointLight")
		light.Color = ACCENT
		light.Range = 22
		light.Brightness = 1.2
		light.Parent = cap
	end
end

-- DJ booth + dance floor + emote pads -----------------------------------------------------------------
local function danceArea()
	local floorCenter = at(-10, 0.45, -8)
	for i = 0, 3 do
		for j = 0, 3 do
			local tile = part({ Name = "DanceTile", Size = Vector3.new(5.4, 0.2, 5.4), CFrame = CFrame.new(floorCenter + Vector3.new(-8.25 + i * 5.5, 0, -8.25 + j * 5.5)), Color = rgb(60, 60, 80), Material = M.Neon, Transparency = 0.15 })
			tile:SetAttribute("Phase", (i + j * 4) * 0.37)
			CollectionService:AddTag(tile, "DanceTile")
		end
	end
	deco({ Name = "DanceRim", Size = Vector3.new(23, 0.3, 23), CFrame = CFrame.new(floorCenter - Vector3.new(0, 0.06, 0)), Color = rgb(30, 32, 44), Material = M.Metal })
	-- DJ booth behind the floor.
	local booth = at(-10, 0, -24)
	part({ Name = "DJStage", Size = Vector3.new(18, 2, 8), CFrame = CFrame.new(booth + Vector3.new(0, 1, 0)), Color = WHITE, Material = M.SmoothPlastic })
	part({ Name = "DJDesk", Size = Vector3.new(10, 3.4, 2.4), CFrame = CFrame.new(booth + Vector3.new(0, 3.7, 2)), Color = rgb(30, 32, 44), Material = M.Metal })
	deco({ Name = "DJGlow", Size = Vector3.new(10.1, 0.4, 2.5), CFrame = CFrame.new(booth + Vector3.new(0, 4.4, 2)), Color = PINK, Material = M.Neon })
	for _, x in { -1, 1 } do
		local deck = deco({ Name = "Turntable", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 2.4, 2.4), CFrame = CFrame.new(booth + Vector3.new(x * 2.6, 5.55, 2)) * CFrame.Angles(0, 0, math.rad(90)), Color = rgb(20, 20, 26), Material = M.SmoothPlastic })
		animate(deck, "Spin", { Speed = 2, Axis = "Y" })
		for k = 0, 2 do
			part({ Name = "Speaker", Size = Vector3.new(3.4, 3.4, 3), CFrame = CFrame.new(booth + Vector3.new(x * 7.5, 3.7 + k * 3.4, 0)), Color = rgb(36, 38, 50), Material = M.Metal })
			local cone = deco({ Name = "SpeakerCone", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 2.4, 2.4), CFrame = CFrame.new(booth + Vector3.new(x * 7.5, 3.7 + k * 3.4, 1.55)) * CFrame.Angles(0, math.rad(90), 0), Color = ACCENT, Material = M.Neon, Transparency = 0.3 })
			animate(cone, "Bob", { Amp = 0.08, Period = 0.47, Phase = k })
		end
	end
	Sign(anchor(booth + Vector3.new(0, 15, 0)), "🎧 DJ BOOTH", PINK, UDim2.fromOffset(300, 60), Vector3.zero)
	-- Light truss with sweeping beams and bobbing light orbs over the floor.
	part({ Name = "Truss", Size = Vector3.new(26, 1, 1), CFrame = CFrame.new(at(-10, 17, -8)), Color = SILVER, Material = M.Metal })
	for _, x in { -13, 13 } do
		part({ Name = "TrussLeg", Size = Vector3.new(1, 17, 1), CFrame = CFrame.new(at(-10 + x, 8.5, -8)), Color = SILVER, Material = M.Metal })
	end
	local beamColors = { PINK, ACCENT, rgb(170, 90, 255), rgb(255, 200, 60) }
	for i, x in { -9, -3, 3, 9 } do
		local beam = deco({ Name = "LightBeam", Size = Vector3.new(1.4, 30, 1.4), CFrame = CFrame.new(at(-10 + x, 2, -8)), Color = beamColors[i], Material = M.Neon, Transparency = 0.82 })
		animate(beam, "Sweep", { Amp = 28, Period = 3 + i * 0.4, Phase = i * 1.3, PivotY = 15 })
	end
	for i = 1, 5 do
		local orb = deco({ Name = "LightOrb", Shape = Enum.PartType.Ball, Size = Vector3.new(1.2, 1.2, 1.2), CFrame = CFrame.new(at(-20 + i * 3.4, 13, -8 + (i % 2) * 4)), Color = beamColors[i % 4 + 1], Material = M.Neon })
		animate(orb, "Bob", { Amp = 1.2, Period = 1.6 + i * 0.2, Phase = i })
	end
	-- Emote pads along the front of the dance floor: step up and press R.
	for i, emote in Config.Emotes do
		local pos = at(-23 + i * 4.3, 0.5, 6.5)
		local pad = part({ Name = "EmotePad", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 3.4, 3.4), CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)), Color = beamColors[i % 4 + 1], Material = M.Neon, Transparency = 0.2 })
		Sign(pad, emote.Icon .. " " .. emote.Name, Color3.new(1, 1, 1), UDim2.fromOffset(110, 34), Vector3.new(0, 2.4, 0), 22)
		prompt(pad, emote.Name .. " " .. emote.Icon, "Emote", function(player)
			Club.PlayEmote(player, emote.Key)
		end, 7)
	end
end

-- Lounge seats (ground, under the deck) -------------------------------------------------------------------
local function sofa(cf, color)
	local seat = Instance.new("Seat")
	seat.Name = "LoungeSeat"
	seat.Anchored = true
	seat.Size = Vector3.new(3, 1, 3)
	seat.CFrame = cf * CFrame.new(0, 1.3, 0)
	seat.Color = color
	seat.Material = M.Fabric
	seat.TopSurface = Enum.SurfaceType.Smooth
	seat.Parent = folder
	part({ Name = "SofaBase", Size = Vector3.new(3.4, 0.9, 3.4), CFrame = cf * CFrame.new(0, 0.45, 0), Color = WHITE, Material = M.SmoothPlastic })
	part({ Name = "SofaBack", Size = Vector3.new(3.4, 2.4, 0.7), CFrame = cf * CFrame.new(0, 1.8, 1.4), Color = WHITE, Material = M.SmoothPlastic })
end

local function lounge(y, z0)
	local spots = { { 12, 0 }, { 18, 0 }, { 24, 0 }, { 12, 9 }, { 18, 9 }, { 24, 9 } }
	for i, s in spots do
		local facing = s[2] == 0 and 0 or 180
		local cf = CFrame.new(at(s[1], y, z0 + s[2])) * CFrame.Angles(0, math.rad(facing), 0)
		sofa(cf, i % 2 == 0 and PINK or ACCENT)
	end
	for _, x in { 12, 18, 24 } do
		part({ Name = "LoungeTable", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5, 3, 3), CFrame = CFrame.new(at(x, y + 1.4, z0 + 4.5)) * CFrame.Angles(0, 0, math.rad(90)), Color = GLASS, Material = M.Glass, Transparency = 0.2 })
		deco({ Name = "TableGlow", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.2, 0.6, 0.6), CFrame = CFrame.new(at(x, y + 0.6, z0 + 4.5)) * CFrame.Angles(0, 0, math.rad(90)), Color = ACCENT, Material = M.Neon })
	end
	for _, x in { 8, 28 } do
		deco({ Name = "Planter", Size = Vector3.new(2.4, 1.6, 2.4), CFrame = CFrame.new(at(x, y + 0.8, z0 + 4.5)), Color = WHITE, Material = M.SmoothPlastic })
		deco({ Name = "Plant", Shape = Enum.PartType.Ball, Size = Vector3.new(3, 3.4, 3), CFrame = CFrame.new(at(x, y + 3, z0 + 4.5)), Color = rgb(90, 165, 80), Material = M.Grass })
	end
end

-- Rooftop deck + lift + timed obstacle course --------------------------------------------------------
local courseStart = {} -- [Player] = os.clock() when they started the course
local courseBest = {} -- [userId] = { Name, Value, Better }
local updateCourseBoard

local function finishCourse(player)
	local started = courseStart[player]
	if not started then
		return
	end
	courseStart[player] = nil
	local seconds = os.clock() - started
	Remotes.Notify:FireClient(player, { Type = "ClubTimer", Running = false, Seconds = seconds })
	if seconds < 4 then
		return -- faster than possible: ignore
	end
	local best = courseBest[player.UserId]
	if not best or seconds < best.Value then
		courseBest[player.UserId] = {
			Name = player.DisplayName,
			Value = seconds,
			Better = function(a, b)
				return a < b
			end,
		}
		Profile.Toast(player, string.format("🏁 New best: %.1f s!", seconds))
		updateCourseBoard()
	else
		Profile.Toast(player, string.format("🏁 %.1f s (best %.1f s)", seconds, best.Value))
	end
end

local function deck()
	local c = at(21, DECK_Y, 21) -- deck floor top
	part({ Name = "Deck", Size = Vector3.new(30, 1, 26), CFrame = CFrame.new(c - Vector3.new(0, 0.5, 0)), Color = rgb(226, 230, 238), Material = M.Concrete })
	deco({ Name = "DeckGlow", Size = Vector3.new(30.2, 0.3, 26.2), CFrame = CFrame.new(c - Vector3.new(0, 1.1, 0)), Color = ACCENT, Material = M.Neon, Transparency = 0.3 })
	for _, x in { -14, 14 } do
		for _, z in { -12, 12 } do
			part({ Name = "DeckPillar", Size = Vector3.new(1.6, DECK_Y - 1, 1.6), CFrame = CFrame.new(Vector3.new(c.X + x, CENTER.Y + (DECK_Y - 1) / 2, c.Z + z)), Color = WHITE, Material = M.SmoothPlastic })
		end
	end
	local function rail(from, to)
		local mid = (from + to) / 2
		local len = (to - from).Magnitude
		local cf = CFrame.lookAt(mid, mid + (to - from).Unit)
		part({ Name = "DeckRail", Size = Vector3.new(0.4, 3.2, len), CFrame = cf + Vector3.new(0, 1.6, 0), Color = GLASS, Material = M.Glass, Transparency = 0.45 })
		deco({ Name = "DeckRailTop", Size = Vector3.new(0.5, 0.25, len), CFrame = cf + Vector3.new(0, 3.3, 0), Color = ACCENT, Material = M.Neon, Transparency = 0.2 })
	end
	rail(c + Vector3.new(-15, 0, -13), c + Vector3.new(15, 0, -13))
	rail(c + Vector3.new(15, 0, -13), c + Vector3.new(15, 0, 13))
	rail(c + Vector3.new(15, 0, 13), c + Vector3.new(-15, 0, 13))
	rail(c + Vector3.new(-15, 0, -13), c + Vector3.new(-15, 0, 3)) -- the course arrives in the gap
	Sign(anchor(c + Vector3.new(0, 9, -12)), "🌇 ROOFTOP DECK", ACCENT, UDim2.fromOffset(340, 60), Vector3.zero)
	lounge(DECK_Y, 8 + 4)

	-- The lift (no timer) at ground level, and the ride back down.
	local liftBase = at(3, 0, 14)
	part({ Name = "LiftPad", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 5, 5), CFrame = CFrame.new(liftBase + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = ACCENT, Material = M.Neon, Transparency = 0.2 })
	deco({ Name = "LiftTube", Shape = Enum.PartType.Cylinder, Size = Vector3.new(DECK_Y + 4, 5.4, 5.4), CFrame = CFrame.new(liftBase + Vector3.new(0, (DECK_Y + 4) / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = GLASS, Material = M.Glass, Transparency = 0.75 })
	local kiosk = part({ Name = "LiftKiosk", Size = Vector3.new(1.2, 3, 1.2), CFrame = CFrame.new(liftBase + Vector3.new(3.6, 1.5, 0)), Color = WHITE, Material = M.SmoothPlastic })
	Sign(kiosk, "⬆ LIFT to the roof", Color3.new(1, 1, 1), UDim2.fromOffset(160, 34), Vector3.new(0, 3, 0), 20)
	prompt(kiosk, "Ride up ⬆", "Lift", function(player)
		local root = rootOf(player)
		if root then
			courseStart[player] = nil
			Remotes.Notify:FireClient(player, { Type = "ClubTimer", Running = false })
			root.Parent:PivotTo(CFrame.new(c + Vector3.new(-6, 3.5, 0)))
		end
	end)
	local down = part({ Name = "LiftKioskTop", Size = Vector3.new(1.2, 3, 1.2), CFrame = CFrame.new(c + Vector3.new(-12, 1.5, -10)), Color = WHITE, Material = M.SmoothPlastic })
	Sign(down, "⬇ LIFT down", Color3.new(1, 1, 1), UDim2.fromOffset(140, 34), Vector3.new(0, 3, 0), 20)
	prompt(down, "Ride down ⬇", "Lift", function(player)
		local root = rootOf(player)
		if root then
			root.Parent:PivotTo(CFrame.new(liftBase + Vector3.new(0, 3.5, 4)))
		end
	end)

	-- Obstacle course: floating steps that climb from the ground up to the deck. Timed.
	local start = part({ Name = "CourseStart", Size = Vector3.new(5, 0.4, 5), CFrame = CFrame.new(at(-31, 0.55, 28)), Color = rgb(80, 230, 120), Material = M.Neon, Transparency = 0.15 })
	Sign(start, "🏁 OBSTACLE COURSE\nStep here to start the timer!", rgb(140, 255, 170), UDim2.fromOffset(260, 60), Vector3.new(0, 4, 0), 30)
	local steps = 9
	for i = 1, steps do
		local x = -27 + (i - 1) * 4
		local y = i * (DECK_Y / steps) - 0.4
		local z = 28 + ((i % 2 == 0) and -3 or 3) - (i > steps - 2 and 3 or 0)
		local size = (i % 3 == 0) and Vector3.new(2.6, 0.8, 2.6) or Vector3.new(3.6, 0.8, 3.6)
		part({ Name = "CourseStep", Size = size, CFrame = CFrame.new(at(x, y, z)), Color = WHITE, Material = M.SmoothPlastic })
		deco({ Name = "CourseStepGlow", Size = Vector3.new(size.X + 0.1, 0.2, size.Z + 0.1), CFrame = CFrame.new(at(x, y - 0.45, z)), Color = i % 2 == 0 and PINK or ACCENT, Material = M.Neon })
	end
	local finish = part({ Name = "CourseFinish", Size = Vector3.new(4, 0.3, 6), CFrame = CFrame.new(c + Vector3.new(-12.5, 0.15, 8)), Color = rgb(255, 210, 60), Material = M.Neon, Transparency = 0.15 })
	Sign(finish, "🏆 FINISH", rgb(255, 220, 90), UDim2.fromOffset(150, 40), Vector3.new(0, 3, 0), 30)
	start.Touched:Connect(function(hit)
		local player = playerFromHit(hit)
		if player and not Profile.GetActivity(player) and (not courseStart[player] or os.clock() - courseStart[player] > 2) then
			courseStart[player] = os.clock()
			Remotes.Notify:FireClient(player, { Type = "ClubTimer", Running = true })
		end
	end)
	finish.Touched:Connect(function(hit)
		local player = playerFromHit(hit)
		if player then
			finishCourse(player)
		end
	end)
	-- Falling off cancels the run (back on the ground, far from the steps' path).
	task.spawn(function()
		while true do
			task.wait(0.5)
			for player, started in courseStart do
				local root = rootOf(player)
				if not root or not player.Parent or os.clock() - started > 120 then
					courseStart[player] = nil
				elseif root.Position.Y < CENTER.Y + 3 and (root.Position - at(-31, 0, 28)).Magnitude > 9 then
					courseStart[player] = nil
					Remotes.Notify:FireClient(player, { Type = "ClubTimer", Running = false, Fell = true })
				end
			end
		end
	end)
end

-- Trampolines (bounce is applied on each player's own screen, Club.client) -------------------------------
local function trampolines()
	for i, spot in { { -31, -14 }, { -30, -24 }, { -26, -29 } } do
		local pos = at(spot[1], 0.4, spot[2])
		part({ Name = "TrampFrame", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1, 7.4, 7.4), CFrame = CFrame.new(pos + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = WHITE, Material = M.SmoothPlastic })
		local pad = part({ Name = "Trampoline", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 6.2, 6.2), CFrame = CFrame.new(pos + Vector3.new(0, 1.05, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = i == 2 and PINK or ACCENT, Material = M.Neon, Transparency = 0.1 })
		pad:SetAttribute("Boost", 62 + i * 6)
		CollectionService:AddTag(pad, "Trampoline")
	end
	Sign(anchor(at(-29, 8, -22)), "🦘 BOUNCE ZONE", rgb(140, 220, 255), UDim2.fromOffset(280, 50), Vector3.zero, 40)
end

-- Photo booth -------------------------------------------------------------------------------------------------
local function photoBooth()
	local spot = at(-30, 0, 2)
	part({ Name = "PhotoWall", Size = Vector3.new(0.8, 12, 14), CFrame = CFrame.new(at(-HALF_X + 2, 6, 2)), Color = rgb(40, 34, 70), Material = M.SmoothPlastic })
	for k = 0, 4 do
		deco({ Name = "PhotoStripe", Size = Vector3.new(0.2, 0.5, 14), CFrame = CFrame.new(at(-HALF_X + 2.5, 2 + k * 2.2, 2)), Color = k % 2 == 0 and PINK or ACCENT, Material = M.Neon, Transparency = 0.2 })
	end
	local logo = Sign(anchor(at(-HALF_X + 3, 11, 2)), "SMASH", Color3.new(1, 1, 1), UDim2.fromOffset(260, 70), Vector3.zero)
	local gold = Instance.new("UIGradient") -- the gold-to-orange SMASH logo color
	gold.Color = ColorSequence.new(Color3.fromRGB(255, 236, 90), Color3.fromRGB(255, 120, 30))
	gold.Rotation = 90
	gold.Parent = logo
	deco({ Name = "PhotoMark", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.1, 3, 3), CFrame = CFrame.new(spot + Vector3.new(0, 0.42, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = rgb(255, 210, 60), Material = M.Neon })
	local camera = part({ Name = "PhotoCamera", Size = Vector3.new(1.2, 1, 1.6), CFrame = CFrame.new(spot + Vector3.new(8, 4, 0)), Color = rgb(30, 30, 36), Material = M.Metal })
	part({ Name = "Tripod", Size = Vector3.new(0.3, 3.5, 0.3), CFrame = CFrame.new(spot + Vector3.new(8, 1.75, 0)), Color = SILVER, Material = M.Metal })
	Sign(camera, "📸 PHOTO BOOTH", rgb(255, 220, 90), UDim2.fromOffset(200, 40), Vector3.new(0, 2, 0), 30)
	prompt(camera, "Take a photo 📸", "Photo Booth", function(player)
		local root, character = rootOf(player)
		if root and character then
			character:PivotTo(CFrame.lookAt(spot + Vector3.new(0, 3.2, 0), spot + Vector3.new(8, 3.2, 0)))
			Remotes.Notify:FireClient(player, { Type = "PhotoBooth", Spot = spot + Vector3.new(0, 3, 0), Camera = spot + Vector3.new(11, 4.5, 0) })
		end
	end, 12)
end

-- Target Punch arcade -----------------------------------------------------------------------------------------
local arcadeBest = {} -- [userId] = { Name, Value, Better }
local updateArcadeBoard
local function arcade()
	local wallX = HALF_X - 1.5
	part({ Name = "ArcadeWall", Size = Vector3.new(1, 13, 14), CFrame = CFrame.new(at(wallX + 0.6, 6.5, -4)), Color = rgb(30, 28, 50), Material = M.SmoothPlastic })
	deco({ Name = "ArcadeTrim", Size = Vector3.new(0.3, 0.4, 14.2), CFrame = CFrame.new(at(wallX, 13.2, -4)), Color = rgb(255, 200, 60), Material = M.Neon })
	Sign(anchor(at(wallX - 1, 15, -4)), "🎯 TARGET PUNCH", rgb(255, 210, 60), UDim2.fromOffset(320, 60), Vector3.zero)
	local targets = {}
	local unlit = rgb(70, 72, 90)
	for row = 0, 2 do
		for col = 0, 2 do
			local t = part({ Name = "Target", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5, 3, 3), CFrame = CFrame.new(at(wallX, 2.8 + row * 3.8, -8 + col * 4)), Color = unlit, Material = M.SmoothPlastic })
			local click = Instance.new("ClickDetector")
			click.MaxActivationDistance = 32
			click.Parent = t
			table.insert(targets, { Part = t, Click = click })
		end
	end
	local session = nil -- { Player, Score, Ends, Lit }
	local function light(index)
		for i, t in targets do
			t.Part.Color = i == index and rgb(255, 70, 90) or unlit
			t.Part.Material = i == index and M.Neon or M.SmoothPlastic
		end
		if session then
			session.Lit = index
			session.LitAt = os.clock()
		end
	end
	local function relight()
		local index
		repeat
			index = math.random(1, #targets)
		until not session or index ~= session.Lit
		light(index)
	end
	local function finish()
		local s = session
		session = nil
		light(0)
		if not s or not s.Player.Parent then
			return
		end
		Remotes.Notify:FireClient(s.Player, { Type = "ClubTimer", Running = false, Label = "🎯" })
		local best = arcadeBest[s.Player.UserId]
		if not best or s.Score > best.Value then
			arcadeBest[s.Player.UserId] = {
				Name = s.Player.DisplayName,
				Value = s.Score,
				Better = function(a, b)
					return a > b
				end,
			}
			updateArcadeBoard()
			Profile.Toast(s.Player, "🎯 " .. s.Score .. " hits! New best!")
		else
			Profile.Toast(s.Player, "🎯 " .. s.Score .. " hits! (best " .. best.Value .. ")")
		end
	end
	for i, t in targets do
		t.Click.MouseClick:Connect(function(player)
			if session and session.Player == player and session.Lit == i and Guard.Allow(player, "Club") then
				session.Score += 1
				relight()
			end
		end)
	end
	local stand = part({ Name = "ArcadeStand", Size = Vector3.new(2.4, 3.6, 2.4), CFrame = CFrame.new(at(wallX - 12, 1.8, -4)), Color = WHITE, Material = M.SmoothPlastic })
	deco({ Name = "ArcadeButton", Shape = Enum.PartType.Ball, Size = Vector3.new(1.4, 1.4, 1.4), CFrame = CFrame.new(at(wallX - 12, 3.8, -4)), Color = rgb(255, 70, 90), Material = M.Neon })
	Sign(stand, "Tap the red targets!\n20 seconds", Color3.new(1, 1, 1), UDim2.fromOffset(200, 50), Vector3.new(0, 4.2, 0), 24)
	prompt(stand, "Play Target Punch 🎯", "Arcade", function(player)
		if session and session.Player.Parent then
			Profile.Toast(player, session.Player.DisplayName .. " is playing. Your turn is next!")
			return
		end
		session = { Player = player, Score = 0, Ends = os.clock() + 20, Lit = 0 }
		Remotes.Notify:FireClient(player, { Type = "ClubTimer", Running = true, Countdown = 20, Label = "🎯" })
		relight()
		task.spawn(function()
			local mine = session
			while session == mine and os.clock() < mine.Ends do
				task.wait(0.1)
				local root = rootOf(player)
				if not root or (root.Position - at(wallX - 10, 0, -4)).Magnitude > 34 then
					break -- walked away
				end
				if session == mine and os.clock() - (mine.LitAt or 0) > 1.1 then
					relight()
				end
			end
			if session == mine then
				finish()
			end
		end)
	end, 10)
end

-- Live fights, leaderboards, trophy hall --------------------------------------------------------------------
local liveBoard
local function wallBoards()
	local wallZ = -HALF_Z + 0.4
	liveBoard = board(CFrame.new(at(4, 12, wallZ)), 12, 9, rgb(255, 90, 120), "📺 LIVE FIGHTS")
	local arcadeSet = board(CFrame.new(at(18, 12, wallZ)), 12, 9, rgb(255, 210, 60), "🎯 TARGET PUNCH")
	local courseSet = board(CFrame.new(at(32 - 1, 12, wallZ)), 10, 9, rgb(80, 230, 120), "🏁 FASTEST CLIMB")
	updateArcadeBoard = function()
		arcadeSet(topLines(arcadeBest, function(v)
			return v .. " hits"
		end))
	end
	updateCourseBoard = function()
		courseSet(topLines(courseBest, function(v)
			return string.format("%.1f s", v)
		end))
	end
	updateArcadeBoard()
	updateCourseBoard()
	-- Trophy hall: one statue per rank, so everyone can see what they're climbing toward.
	local count = #Config.Ranks
	Sign(anchor(at(18, 7.2, -27)), "🏆 TROPHY HALL", rgb(255, 210, 80), UDim2.fromOffset(260, 46), Vector3.zero, 40)
	for i, rank in Config.Ranks do
		local x = 6 + (i - 1) * (26 / math.max(1, count - 1))
		local base = at(x, 0, -28)
		part({ Name = "TrophyPlinth", Size = Vector3.new(3, 2.4, 3), CFrame = CFrame.new(base + Vector3.new(0, 1.2, 0)), Color = WHITE, Material = M.Marble })
		local metal = rank.Color
		deco({ Name = "TrophyStem", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.2, 0.5, 0.5), CFrame = CFrame.new(base + Vector3.new(0, 3, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = metal, Material = M.Foil })
		deco({ Name = "TrophyCup", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.6, 1.8, 1.8), CFrame = CFrame.new(base + Vector3.new(0, 4.4, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = metal, Material = M.Foil })
		Sign(anchor(base + Vector3.new(0, 6.4, 0)), rank.Icon .. " " .. rank.Name .. "\n" .. rank.Min .. "+ 🏆", metal, UDim2.fromOffset(120, 46), Vector3.zero, 24)
	end
end

-- Kiosk: daily reward + invite friends + challenge ring ---------------------------------------------------------
local function kiosks()
	local daily = part({ Name = "DailyKiosk", Size = Vector3.new(2.4, 4, 1.4), CFrame = CFrame.new(at(-24, 2, 26)), Color = WHITE, Material = M.SmoothPlastic })
	deco({ Name = "DailyScreen", Size = Vector3.new(2, 1.6, 0.1), CFrame = CFrame.new(at(-24, 3, 26.75)), Color = rgb(255, 210, 60), Material = M.Neon })
	Sign(daily, "📅 DAILY REWARD", rgb(255, 220, 90), UDim2.fromOffset(180, 36), Vector3.new(0, 3.4, 0), 24)
	prompt(daily, "Claim daily reward", "Daily Kiosk", function(player)
		if not Profile.ClaimDaily(player) then
			Profile.Toast(player, "Already claimed today. Come back tomorrow to keep your streak!")
		end
	end)
	local friends = part({ Name = "FriendsKiosk", Size = Vector3.new(2.4, 4, 1.4), CFrame = CFrame.new(at(-18, 2, 26)), Color = WHITE, Material = M.SmoothPlastic })
	deco({ Name = "FriendsScreen", Size = Vector3.new(2, 1.6, 0.1), CFrame = CFrame.new(at(-18, 3, 26.75)), Color = rgb(120, 255, 160), Material = M.Neon })
	Sign(friends, "👥 FRIENDS & PARTY", rgb(140, 255, 170), UDim2.fromOffset(200, 36), Vector3.new(0, 3.4, 0), 24)
	prompt(friends, "Invite or challenge", "Friends", function(player)
		Remotes.Notify:FireClient(player, { Type = "Open", Panel = "Friends" })
	end)
	-- Challenge ring: friendly 1v1s are started from here (private, no trophies).
	local ring = at(13, 0, -13)
	part({ Name = "ChallengeRing", Size = Vector3.new(14, 1.2, 11), CFrame = CFrame.new(ring + Vector3.new(0, 0.6, 0)), Color = rgb(40, 42, 56), Material = M.Slate })
	deco({ Name = "RingMat", Size = Vector3.new(13, 0.1, 10), CFrame = CFrame.new(ring + Vector3.new(0, 1.25, 0)), Color = rgb(60, 110, 210), Material = M.Fabric })
	for _, x in { -6.6, 6.6 } do
		for _, z in { -5, 5 } do
			part({ Name = "RingPost", Size = Vector3.new(0.5, 4, 0.5), CFrame = CFrame.new(ring + Vector3.new(x, 3, z)), Color = WHITE, Material = M.Metal })
		end
	end
	for _, z in { -5, 5 } do
		deco({ Name = "RingRope", Size = Vector3.new(13.2, 0.2, 0.2), CFrame = CFrame.new(ring + Vector3.new(0, 3.8, z)), Color = PINK, Material = M.Neon })
	end
	local bell = part({ Name = "RingBell", Shape = Enum.PartType.Ball, Size = Vector3.new(1.4, 1.4, 1.4), CFrame = CFrame.new(ring + Vector3.new(6.6, 5.6, 5)), Color = rgb(255, 200, 60), Material = M.Foil })
	Sign(anchor(ring + Vector3.new(0, 8, 0)), "⚔ CHALLENGE RING\nPick anyone here for a friendly 1v1", rgb(255, 160, 120), UDim2.fromOffset(300, 60), Vector3.zero, 40)
	prompt(bell, "Challenge someone ⚔", "Challenge Ring", function(player)
		Remotes.Notify:FireClient(player, { Type = "Open", Panel = "Friends" })
	end, 12)
end

-- Emotes (pads, the emote wheel) ------------------------------------------------------------------------------
local emoteKeys = {}
for _, emote in Config.Emotes do
	emoteKeys[emote.Key] = true
end

function Club.PlayEmote(player, key)
	if not emoteKeys[key] or Profile.GetActivity(player) then
		return
	end
	local data = DataService.Get(player)
	if not data or not Config.EmoteUnlocked(key, data.StarTier) then
		return -- not unlocked yet (emotes unlock by Star Road level)
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or character:GetAttribute("Fighting") then
		return
	end
	Remotes.Notify:FireAllClients({ Type = "Anim", Model = character, Anim = key })
end

local function updateLive(fights)
	if not liveBoard then
		return
	end
	local lines = {}
	for _, fight in fights do
		table.insert(lines, "⚔ " .. table.concat(fight.Names, " vs ") .. '\n<font size="14" color="#B4BED2">   ' .. fight.Mode .. " · " .. fight.Arena .. "</font>")
		if #lines >= 4 then
			break
		end
	end
	if #lines == 0 then
		table.insert(lines, '<font color="#B4BED2">No fights right now.\nStep on a battle pad!</font>')
	end
	liveBoard(lines)
end

-- liveFights: function returning { { Names = {...}, Mode = "...", Arena = "..." } } (from Match).
function Club.Build(parent, liveFights)
	folder = Instance.new("Model")
	folder.Name = "SocialClub"
	shell()
	danceArea()
	deck()
	lounge(0, 12) -- ground lounge under the deck
	trampolines()
	photoBooth()
	arcade()
	wallBoards()
	kiosks()
	folder.Parent = parent
	Remotes.Emote.OnServerEvent:Connect(function(player, key)
		if Guard.Allow(player, "Emote") and type(key) == "string" and #key <= 64 then
			Club.PlayEmote(player, key)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		courseStart[player] = nil
	end)
	task.spawn(function()
		while true do
			pcall(updateLive, liveFights and liveFights() or {})
			task.wait(3)
		end
	end)
end

return Club

-- Lobby mini-game: "Floor is Lava" parkour. Hop across floating platforms over a glowing lava pit, from
-- the green start to the gold finish, against the clock. Touching the lava just pops you back to the
-- start with an "OUCH!" (no damage, no KO). Best times go on the board (this server).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Profile = require(script.Parent.Profile)
local Visuals = require(script.Parent.Visuals)

local P = Visuals.Part
local Sign = Visuals.Sign
local M = Enum.Material

local LavaRoom = {}

LavaRoom.Center = Vector3.new(-100, 2.1, 85) -- ground surface is at y = 2 here
local C = LavaRoom.Center
local HALF_X, HALF_Z = 18, 25
local FLOOR = C.Y + 0.6 -- lava surface
local ORANGE = Color3.fromRGB(235, 60, 10) -- deep lava red-orange

local function at(x, y, z)
	return C + Vector3.new(x, y, z)
end

local folder
local function part(props)
	props.Parent = props.Parent or folder
	return P(props)
end

local best = {} -- [userId] = { Name, Value }
local running = {} -- [Player] = os.clock()
local setBoard

local function rootOf(player)
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

local function inRoom(pos)
	return math.abs(pos.X - C.X) < HALF_X and math.abs(pos.Z - C.Z) < HALF_Z
end

local function build()
	-- Rim and the lava pit.
	for _, side in { -1, 1 } do
		part({ Name = "Rim", Size = Vector3.new(1.2, 3, HALF_Z * 2 + 1.2), CFrame = CFrame.new(at(side * (HALF_X + 0.6), 1.5, 0)), Color = Color3.fromRGB(46, 40, 52), Material = M.SmoothPlastic })
		part({ Name = "Rim", Size = Vector3.new(HALF_X * 2 + 2.4, 3, 1.2), CFrame = CFrame.new(at(0, 1.5, side * (HALF_Z + 0.6))), Color = Color3.fromRGB(46, 40, 52), Material = M.SmoothPlastic })
	end
	local lava = part({ Name = "LavaPit", Size = Vector3.new(HALF_X * 2, 0.6, HALF_Z * 2), CFrame = CFrame.new(at(0, 0.3, 0)), Color = ORANGE, Material = M.Neon, CanCollide = true })
	local glow = Instance.new("PointLight")
	glow.Color = ORANGE
	glow.Range = 30
	glow.Brightness = 1.5
	glow.Parent = lava
	local bubbles = Instance.new("ParticleEmitter")
	bubbles.Color = ColorSequence.new(Color3.fromRGB(255, 210, 70), ORANGE)
	bubbles.LightEmission = 1
	bubbles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0) })
	bubbles.Lifetime = NumberRange.new(0.7, 1.2)
	bubbles.Rate = 18
	bubbles.Speed = NumberRange.new(3, 7)
	bubbles.EmissionDirection = Enum.NormalId.Top
	bubbles.Parent = lava
	CollectionService:AddTag(bubbles, "FutureFX") -- halved on tablets

	-- Start (green, south) and finish (gold, north), with a step up to the start.
	local start = part({ Name = "LavaStart", Size = Vector3.new(10, 1, 6), CFrame = CFrame.new(at(0, 3, -HALF_Z + 3)), Color = Color3.fromRGB(90, 220, 120), Material = M.SmoothPlastic })
	part({ Name = "LavaStep", Size = Vector3.new(10, 1.6, 3), CFrame = CFrame.new(at(0, 0.8, -HALF_Z - 2)), Color = Color3.fromRGB(200, 205, 215), Material = M.SmoothPlastic })
	local finish = part({ Name = "LavaFinish", Size = Vector3.new(10, 1, 6), CFrame = CFrame.new(at(0, 6, HALF_Z - 3)), Color = Color3.fromRGB(255, 205, 60), Material = M.SmoothPlastic })
	Sign(start, "🔥 FLOOR IS LAVA!\nStep here to start", Color3.fromRGB(255, 200, 80), UDim2.fromOffset(260, 60), Vector3.new(0, 5, 0), 40)
	Sign(finish, "🏆 FINISH", Color3.fromRGB(255, 220, 90), UDim2.fromOffset(170, 40), Vector3.new(0, 4, 0), 50)

	-- Hop platforms: a winding path, two of them bob up and down.
	local rng = Random.new(5)
	local steps = 9
	for i = 1, steps do
		local z = -HALF_Z + 6 + i * ((HALF_Z * 2 - 12) / (steps + 1))
		local x = (i % 2 == 0 and 1 or -1) * rng:NextNumber(3, 9)
		local y = 3 + i * 0.35
		local size = i % 4 == 0 and Vector3.new(3, 0.8, 3) or Vector3.new(4.4, 0.8, 4.4)
		local hop = part({ Name = "LavaHop", Size = size, CFrame = CFrame.new(at(x, y, z)), Color = Color3.fromRGB(235, 238, 245), Material = M.SmoothPlastic })
		if i == 4 or i == 7 then
			hop:SetAttribute("Mode", "Bob")
			hop:SetAttribute("Amp", 1.4)
			hop:SetAttribute("Period", 2.6)
			hop:SetAttribute("Phase", i)
			CollectionService:AddTag(hop, "FutureMover")
		end
	end

	-- Best-times board and a signpost from the Star Road.
	local board = part({ Name = "LavaBoard", Size = Vector3.new(12, 8, 0.4), CFrame = CFrame.new(at(HALF_X + 5, 5.5, 0)) * CFrame.Angles(0, math.rad(-90), 0), Color = Color3.fromRGB(28, 22, 34), Material = M.SmoothPlastic })
	part({ Name = "LavaBoardLeg", Size = Vector3.new(0.6, 2, 0.6), CFrame = CFrame.new(at(HALF_X + 5, 1, 0)), Color = Color3.fromRGB(28, 22, 34), Material = M.SmoothPlastic })
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 18
	gui.LightInfluence = 0
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextSize = 18
	label.RichText = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Top
	label.Parent = gui
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingTop = UDim.new(0, 8)
	pad.Parent = label
	setBoard = function()
		local list = {}
		for _, e in best do
			table.insert(list, e)
		end
		table.sort(list, function(a, b)
			return a.Value < b.Value
		end)
		local lines = { '<font size="26" color="#FF9A3C">🔥 LAVA RUN · BEST</font>' }
		for i = 1, math.min(6, #list) do
			table.insert(lines, i .. ". " .. list[i].Name .. "  ·  " .. string.format("%.1f s", list[i].Value))
		end
		if #list == 0 then
			table.insert(lines, '<font color="#B4BED2">Nobody yet. Be the first!</font>')
		end
		label.Text = table.concat(lines, "\n")
	end
	setBoard()
	-- A signpost from the Star Road side.
	local post = part({ Name = "LavaPost", Size = Vector3.new(0.6, 7, 0.6), CFrame = CFrame.new(Vector3.new(-72, C.Y + 3.5, 62)), Color = Color3.fromRGB(120, 85, 50), Material = M.SmoothPlastic })
	Sign(post, "🔥 FLOOR IS LAVA ⬅", Color3.fromRGB(255, 170, 60), UDim2.fromOffset(280, 50), Vector3.new(0, 5, 0))
	return start, finish
end

local function finishRun(player)
	local started = running[player]
	if not started then
		return
	end
	running[player] = nil
	local seconds = os.clock() - started
	Remotes.Notify:FireClient(player, { Type = "ClubTimer", Running = false, Seconds = seconds, Label = "🔥" })
	if seconds < 3 then
		return
	end
	local b = best[player.UserId]
	if not b or seconds < b.Value then
		best[player.UserId] = { Name = player.DisplayName, Value = seconds }
		setBoard()
		Profile.Toast(player, string.format("🔥 New lava record: %.1f s!", seconds))
	end
end

function LavaRoom.Build(parent)
	folder = Instance.new("Model")
	folder.Name = "LavaRoom"
	local start, finish = build()
	folder.Parent = parent
	local startCF = start.CFrame + Vector3.new(0, 3.5, 0)
	start.Touched:Connect(function(hit)
		local player = Players:GetPlayerFromCharacter(hit:FindFirstAncestorOfClass("Model"))
		if player and not Profile.GetActivity(player) and (not running[player] or os.clock() - running[player] > 2) then
			running[player] = os.clock()
			Remotes.Notify:FireClient(player, { Type = "ClubTimer", Running = true, Label = "🔥" })
		end
	end)
	finish.Touched:Connect(function(hit)
		local player = Players:GetPlayerFromCharacter(hit:FindFirstAncestorOfClass("Model"))
		if player then
			finishRun(player)
		end
	end)
	-- Fell in the lava: pop back to the start (timer keeps running, so speed matters).
	task.spawn(function()
		while true do
			task.wait(0.1)
			for _, player in Players:GetPlayers() do
				local root = rootOf(player)
				if root and inRoom(root.Position) and root.Position.Y < FLOOR + 3.8 and not Profile.GetActivity(player) then -- standing on the pit puts the root ~3.1 above it
					Remotes.Notify:FireAllClients({ Type = "Burn", Model = player.Character, Position = Vector3.new(root.Position.X, FLOOR, root.Position.Z), Amount = 0 })
					player.Character:PivotTo(startCF)
					root.AssemblyLinearVelocity = Vector3.zero
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		running[player] = nil
	end)
end

return LavaRoom

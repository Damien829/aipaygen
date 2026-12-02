-- The lobby: a bright round plaza. Tower portals in a half circle (step on a glowing pad to go),
-- the pairing pad near the spawn ("stand together to team up"), a leaderboard wall and a shop stand.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Build = require(script.Parent.Build)
local DataService = require(script.Parent.DataService)

local Lobby = {}

local c = Config.c
local root

-- Portals: { Key, Pad, Position }
local portals = {}
local pairPad
local boardLabel

local function tree(pos, leaf)
	Build.Part({ Name = "Trunk", Size = Vector3.new(1.4, 7, 1.4), CFrame = CFrame.new(pos + Vector3.new(0, 3.5, 0)), Color = c(150, 100, 70), Parent = root })
	Build.Part({ Name = "Leaves", Shape = Enum.PartType.Ball, Size = Vector3.new(8, 8, 8), CFrame = CFrame.new(pos + Vector3.new(0, 9, 0)), Color = leaf, Parent = root })
end

local function portal(key, angle, radius)
	local def = Config.Towers[key]
	local pos = Vector3.new(math.sin(angle) * radius, 0, -math.cos(angle) * radius)
	local facing = CFrame.lookAt(pos, Vector3.new(0, 0, 0))
	-- An arch in the tower's color with its icon and name, and a glowing pad in front.
	for _, x in { -6, 6 } do
		Build.Part({ Name = "ArchLeg", Size = Vector3.new(2, 14, 2), CFrame = facing * CFrame.new(x, 7, 0), Color = def.Accent, Parent = root })
	end
	local top = Build.Part({ Name = "ArchTop", Size = Vector3.new(14, 2, 2), CFrame = facing * CFrame.new(0, 14, 0), Color = def.Accent, Parent = root })
	local glow = Build.Part({ Name = "PortalGlow", Size = Vector3.new(10, 12, 0.4), CFrame = facing * CFrame.new(0, 7, 0), Color = def.Accent, Material = Enum.Material.Neon, Transparency = 0.5, CanCollide = false, Parent = root })
	local label = def.Icon .. " " .. string.upper(def.Name)
	if def.Wins > 0 then
		label ..= "\n🔒 " .. def.Wins .. " wins"
	end
	if def.Training then
		label = "🎓 TRAINING HILL\n(30 seconds)"
	end
	Build.Sign(top, label, Color3.new(1, 1, 1), UDim2.fromScale(14, 4.5), 4, 220) -- sized in studs: signs never pile up
	local padPos = (facing * CFrame.new(0, 0.3, -6)).Position
	local pad = Build.Disc(root, padPos, 10, def.Accent, "PortalPad")
	Build.Sign(pad, "STEP HERE", def.Accent, UDim2.fromScale(7, 1.6), 2, 60)
	table.insert(portals, { Key = key, Pad = pad, Glow = glow })
end

local function build()
	root = Instance.new("Model")
	root.Name = "Lobby"
	-- Ground: a big round plaza on a grass disc.
	Build.Part({ Name = "Grass", Shape = Enum.PartType.Cylinder, Size = Vector3.new(2, 260, 260), CFrame = CFrame.new(0, -1.5, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = c(80, 180, 80), Material = Enum.Material.Grass, Parent = root })
	Build.Part({ Name = "Plaza", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1, 150, 150), CFrame = CFrame.new(0, -0.4, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = c(160, 140, 225), Parent = root }) -- rich lavender (the old near-white looked washed out)
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2
		local colors = { c(255, 80, 150), c(255, 180, 30), c(60, 170, 255), c(80, 210, 90) }
		Build.Part({ Name = "Tile", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, 10, 10), CFrame = CFrame.new(math.cos(a) * 62, 0.15, math.sin(a) * 62) * CFrame.Angles(0, 0, math.rad(90)), Color = colors[i % 4 + 1], Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = root })
	end
	for i = 0, 15 do
		local a = i / 16 * math.pi * 2 + 0.2
		tree(Vector3.new(math.cos(a) * 95, 0, math.sin(a) * 95), ({ c(120, 220, 120), c(255, 170, 200), c(255, 220, 120) })[i % 3 + 1])
	end
	-- The title over the plaza.
	local title = Build.Part({ Name = "TitleAnchor", Size = Vector3.new(1, 1, 1), Transparency = 1, CanCollide = false, CFrame = CFrame.new(0, 52, -80), Parent = root })
	local titleGui = Instance.new("BillboardGui")
	titleGui.Name = "Logo"
	titleGui.Size = UDim2.fromScale(56, 24) -- same shape as the store logo
	titleGui.LightInfluence = 0
	titleGui.MaxDistance = 400
	titleGui.Parent = title
	-- Portals in a half circle facing the spawn.
	portal("Training", math.rad(-70), 52)
	portal("Candy", math.rad(-25), 55)
	portal("Space", math.rad(25), 55)
	portal("Jungle", math.rad(70), 52)
	-- Pairing pad near the spawn.
	pairPad = Build.Disc(root, Config.Lobby.PairPad + Vector3.new(0, 0.3, 0), 14, c(120, 220, 255), "PairPad")
	Build.Sign(pairPad, "👥 STAND HERE TOGETHER\nto team up!", c(160, 230, 255), UDim2.fromScale(12, 3.6), 3, 100)
	-- Spawn.
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(12, 1, 12)
	spawn.CFrame = CFrame.new(Config.Lobby.Spawn - Vector3.new(0, 3.5, 0))
	spawn.Color = c(255, 200, 60)
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.Duration = 0
	spawn.Neutral = true
	spawn.Parent = root
	-- Leaderboard wall (behind the spawn).
	local wall = Build.Part({ Name = "Leaderboard", Size = Vector3.new(36, 20, 1), CFrame = CFrame.new(0, 11, 70) * CFrame.Angles(0, math.rad(180), 0), Color = c(40, 36, 70), Parent = root })
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 24
	gui.LightInfluence = 0
	gui.Parent = wall
	boardLabel = Instance.new("TextLabel")
	boardLabel.Size = UDim2.fromScale(1, 1)
	boardLabel.BackgroundTransparency = 1
	boardLabel.Font = Enum.Font.FredokaOne
	boardLabel.TextSize = 30
	boardLabel.TextColor3 = Color3.new(1, 1, 1)
	boardLabel.RichText = true
	boardLabel.TextYAlignment = Enum.TextYAlignment.Top
	boardLabel.Text = "🏆 LEADERBOARDS\nloading..."
	boardLabel.Parent = gui
	-- Shop stand.
	local shop = Build.Part({ Name = "ShopStand", Size = Vector3.new(12, 7, 4), CFrame = CFrame.new(-34, 3.5, 34), Color = c(255, 170, 70), Parent = root })
	Build.Sign(shop, "🛍️ SHOP", c(255, 210, 120), UDim2.fromScale(9, 3), 5, 160)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Open Shop"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 14
	prompt.Parent = shop
	prompt.Triggered:Connect(function(player)
		Remotes.Notify:FireClient(player, { Type = "Open", Panel = "Shop" })
	end)
	root.Parent = workspace
end

function Lobby.SetBoard(rows)
	if not boardLabel then
		return
	end
	local lines = { '<font size="44" color="#FFD23C">🏆 TOP STARS</font>' }
	for i, r in rows.Stars do
		table.insert(lines, i .. ". " .. r.Name .. "  ·  ⭐ " .. Format.Number(r.Value))
	end
	if #rows.Stars == 0 then
		table.insert(lines, "Be the first!")
	end
	table.insert(lines, "")
	table.insert(lines, '<font size="36" color="#8CF0FF">👥 FASTEST BUDDIES</font>')
	for _, key in Config.TowerOrder do
		local best = rows.Duo[key] and rows.Duo[key][1]
		table.insert(lines, Config.Towers[key].Icon .. " " .. (best and (best.Names .. "  ·  " .. Format.Time(best.Seconds)) or "nobody yet"))
	end
	boardLabel.Text = table.concat(lines, "\n")
end

-- Pads: portals send you (and your team, if you lead it) to a tower; the pairing pad teams you up.
function Lobby.Init(handlers)
	build()
	local cooldown = {}
	local onPairSince = {}
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.2 then
			return
		end
		acc = 0
		local now = os.clock()
		local onPair = {}
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local r = character and character:FindFirstChild("HumanoidRootPart")
			if r and DataService.Get(player) and not handlers.InRun(player) then
				for _, p in portals do
					local d = r.Position - p.Pad.Position
					if Vector3.new(d.X, 0, d.Z).Magnitude < 5 and d.Y < 6 and (cooldown[player] or 0) < now then
						cooldown[player] = now + 3
						handlers.Travel(player, p.Key)
					end
				end
				local d = r.Position - pairPad.Position
				if Vector3.new(d.X, 0, d.Z).Magnitude < 7 and d.Y < 6 then
					table.insert(onPair, player)
					onPairSince[player] = onPairSince[player] or now
				else
					onPairSince[player] = nil
				end
			end
		end
		-- Two (or more) players on the pad for a second: team them up.
		if #onPair >= 2 then
			table.sort(onPair, function(a, b)
				return onPairSince[a] < onPairSince[b]
			end)
			if now - onPairSince[onPair[2]] > 1 then
				handlers.Pair(onPair[1], onPair[2])
				onPairSince[onPair[2]] = now + 5
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		cooldown[player] = nil
		onPairSince[player] = nil
	end)
end

return Lobby

-- Show, don't tell (most players are too young to read):
--   * A big bouncing arrow always floats over the next thing to do: the button to stand on, the far
--     platform once the bridge is up, the elevator, or (in the lobby) the tower portal to try next.
--   * In Training Hill, two see-through "ghost buddies" act the idea out: one stands on the button,
--     a ghost bridge appears, the other runs across. Over and over, until you do it yourself.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local TowerSpec = require(ReplicatedStorage.Shared.TowerSpec)

local player = Players.LocalPlayer
local run = nil
local state = nil

-- The arrow: a BillboardGui on an invisible anchor (always readable, always on top).
local anchor = Instance.new("Part")
anchor.Name = "GuideArrow"
anchor.Anchored = true
anchor.CanCollide = false
anchor.CanQuery = false
anchor.CanTouch = false
anchor.Transparency = 1
anchor.Size = Vector3.one
anchor.Parent = Workspace
local board = Instance.new("BillboardGui")
board.Size = UDim2.fromScale(5, 5)
board.AlwaysOnTop = true
board.LightInfluence = 0
board.MaxDistance = 400
board.Adornee = anchor
board.Enabled = false
board.Parent = anchor
local arrow = Instance.new("TextLabel")
arrow.Size = UDim2.fromScale(1, 1)
arrow.BackgroundTransparency = 1
arrow.TextScaled = true
arrow.Text = "👇"
arrow.Parent = board

local target = nil
RunService.RenderStepped:Connect(function()
	if target then
		anchor.Position = target + Vector3.new(0, 9 + math.abs(math.sin(os.clock() * 4)) * 2, 0)
	end
	board.Enabled = target ~= nil
end)

local function nearestButton(tower, top)
	local best, bd
	for _, b in tower:GetChildren() do
		if b.Name == "Button" and math.abs(b.Position.Y - top.Y) < 2 then
			local d = (Vector3.new(b.Position.X, 0, b.Position.Z) - Vector3.new(top.X, 0, top.Z + 6)).Magnitude
			if d < 14 and (not bd or d < bd) then
				best, bd = b, d
			end
		end
	end
	return best
end

local function bridgeUp(tower, from, to)
	for _, t in tower:GetChildren() do
		if t.Name == "BridgeTile" and t.Position.Z > from.Z and t.Position.Z < to.Z then
			return t.CanCollide
		end
	end
	return false
end

-- Where should the arrow point right now?
local function pickTarget()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return nil
	end
	if run and run.Tower then
		local def = Config.Towers[run.Tower]
		local i = run.Checkpoint + 1
		if i > #def.Stages then
			return nil
		end
		local tower = Workspace:FindFirstChild("Tower_" .. run.Tower)
		if not tower then
			return nil
		end
		local from = TowerSpec.PlatformTop(run.Tower, i - 1)
		local to = TowerSpec.PlatformTop(run.Tower, i)
		local stage = def.Stages[i]
		if stage.Type == "Elevator" then
			for _, b in tower:GetChildren() do
				if b.Name == "Elevator" and math.abs(b.Position.Z - (from.Z + to.Z) / 2) < 5 then
					-- On the plank (or it's up): point at the top. Otherwise: get on the plank.
					local d = root.Position - b.Position
					if (math.abs(d.X) < b.Size.X / 2 and math.abs(d.Z) < b.Size.Z / 2 and d.Y > 0) or b.Position.Y > from.Y + 3 then
						return to
					end
					return b.Position
				end
			end
		end
		if bridgeUp(tower, from, to) then
			return to -- the bridge is up: run!
		end
		local button = nearestButton(tower, from)
		return button and button.Position or to
	end
	-- In the lobby: the portal of the tower to try next.
	if state then
		-- Training first, then the newest tower you have unlocked.
		local key = "Training"
		if state.TrainingDone then
			for _, k in Config.TowerOrder do
				if (state.Wins or 0) >= Config.Towers[k].Wins then
					key = k
				end
			end
		end
		local lobby = Workspace:FindFirstChild("Lobby")
		if lobby then
			for _, pad in lobby:GetChildren() do
				if pad.Name == "PortalPad" then
					if pad.Color == Config.Towers[key].Accent then
						return pad.Position
					end
				end
			end
		end
	end
	return nil
end

task.spawn(function()
	while true do
		task.wait(0.2)
		local ok, t = pcall(pickTarget)
		target = ok and t or nil
	end
end)

-- Ghost buddies (Training Hill only) -----------------------------------------------------------------------
local function ghost(color)
	local model = Instance.new("Model")
	model.Name = "GhostBuddy"
	local function piece(size, offset, shape)
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.Neon
		p.Color = color
		p.Transparency = 0.55
		p.Size = size
		p.Shape = shape or Enum.PartType.Block
		p:SetAttribute("Offset", offset)
		p.Parent = model
		return p
	end
	piece(Vector3.new(2, 2.4, 1), Vector3.new(0, 2.6, 0))
	piece(Vector3.new(1.6, 1.6, 1.6), Vector3.new(0, 4.6, 0), Enum.PartType.Ball)
	piece(Vector3.new(0.8, 2.2, 0.8), Vector3.new(-0.55, 0.6, 0))
	piece(Vector3.new(0.8, 2.2, 0.8), Vector3.new(0.55, 0.6, 0))
	model.Parent = Workspace
	return model
end
local function place(model, position)
	for _, p in model:GetChildren() do
		p.Position = position + p:GetAttribute("Offset")
	end
end

local ghostA, ghostB, ghostBridge = nil, nil, nil
local function clearGhosts()
	for _, m in { ghostA, ghostB, ghostBridge } do
		if m then
			m:Destroy()
		end
	end
	ghostA, ghostB, ghostBridge = nil, nil, nil
end

-- Loops while you're in Training Hill on stage 1 or 2.
task.spawn(function()
	while true do
		task.wait(0.5)
		if run and run.Tower == "Training" and run.Checkpoint < 2 then
			local i = run.Checkpoint + 1
			local from = TowerSpec.PlatformTop("Training", i - 1)
			local to = TowerSpec.PlatformTop("Training", i)
			local tower = Workspace:FindFirstChild("Tower_Training")
			local button = tower and nearestButton(tower, from)
			if button then
				ghostA = ghostA or ghost(Color3.fromRGB(255, 200, 80))
				ghostB = ghostB or ghost(Color3.fromRGB(120, 220, 255))
				local startA = from + Vector3.new(-6, 0, -2)
				local startB = from + Vector3.new(4, 0, -4)
				-- 1) ghost A walks to the button
				for k = 0, 1, 0.05 do
					place(ghostA, startA:Lerp(button.Position, k))
					place(ghostB, startB)
					task.wait(0.04)
				end
				-- 2) a ghost bridge appears
				if not ghostBridge then
					ghostBridge = Instance.new("Part")
					ghostBridge.Anchored = true
					ghostBridge.CanCollide = false
					ghostBridge.CanQuery = false
					ghostBridge.Material = Enum.Material.Neon
					ghostBridge.Color = Color3.fromRGB(120, 255, 160)
					ghostBridge.Transparency = 0.75
					ghostBridge.Parent = Workspace
				end
				local len = (to - from).Magnitude
				ghostBridge.Size = Vector3.new(Config.Layout.TileWidth, 0.4, len - Config.Layout.Platform.Z)
				ghostBridge.CFrame = CFrame.lookAt((from + to) / 2 - Vector3.new(0, 0.6, 0), to - Vector3.new(0, 0.6, 0))
				ghostBridge.Transparency = 0.75
				task.wait(0.6)
				-- 3) ghost B runs across
				for k = 0, 1, 0.025 do
					place(ghostB, startB:Lerp(to, k))
					task.wait(0.04)
				end
				task.wait(0.8)
				ghostBridge.Transparency = 1
				task.wait(0.6)
			end
		else
			clearGhosts()
		end
	end
end)

Remotes.Notify.OnClientEvent:Connect(function(msg)
	if msg.Type == "Run" then
		run = msg.Tower and msg or nil
		if not run then
			clearGhosts()
		end
	end
end)
Remotes.State.OnClientEvent:Connect(function(s)
	state = s
end)

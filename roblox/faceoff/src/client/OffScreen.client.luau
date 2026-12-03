-- Off-screen viewfinder: when a fighter is knocked past the edge of the screen, a round bubble at
-- that edge shows a live mini-view of them, an arrow pointing where they are, and their damage %.
-- Your own bubble has a gold ring, so you always know where you are and which way to fly back.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage.Shared.Remotes)

local player = Players.LocalPlayer
local match = nil
Remotes.Match.OnClientEvent:Connect(function(state)
	match = state.Phase ~= "None" and state or nil
end)

local gui = Instance.new("ScreenGui")
gui.Name = "OffScreen"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 7
gui.Parent = player:WaitForChild("PlayerGui")

local RADIUS = 52 -- bubble radius in pixels
local GOLD = Color3.fromRGB(255, 200, 50)

local bubbles = {} -- [Model] = bubble

local function makeClone(model, viewport)
	local parts = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 and part.Name ~= "HumanoidRootPart" then
			local ok, copy = pcall(function()
				local wasArchivable = part.Archivable
				part.Archivable = true
				local c = part:Clone()
				part.Archivable = wasArchivable
				return c
			end)
			if ok and copy then
				for _, child in copy:GetChildren() do
					if child:IsA("JointInstance") or child:IsA("Constraint") or child:IsA("BaseScript") then
						child:Destroy()
					end
				end
				copy.Anchored = true
				copy.CanCollide = false
				copy.Parent = viewport
				parts[part] = copy
			end
		end
	end
	return parts
end

local function makeBubble(model, mine)
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Size = UDim2.fromOffset(RADIUS * 2, RADIUS * 2)
	frame.BackgroundColor3 = Color3.fromRGB(150, 205, 255)
	frame.BackgroundTransparency = 0.15
	frame.Visible = false
	frame.Parent = gui
	Instance.new("UICorner", frame).CornerRadius = UDim.new(1, 0)
	local ring = Instance.new("UIStroke")
	ring.Thickness = mine and 5 or 3
	ring.Color = mine and GOLD or Color3.new(1, 1, 1)
	ring.Parent = frame

	local viewport = Instance.new("ViewportFrame")
	viewport.Size = UDim2.fromScale(1, 1)
	viewport.BackgroundTransparency = 1
	viewport.Ambient = Color3.fromRGB(200, 200, 210)
	viewport.LightColor = Color3.new(1, 1, 1)
	viewport.Parent = frame
	Instance.new("UICorner", viewport).CornerRadius = UDim.new(1, 0)
	local vcam = Instance.new("Camera")
	vcam.FieldOfView = 40
	vcam.Parent = viewport
	viewport.CurrentCamera = vcam

	local arrow = Instance.new("TextLabel")
	arrow.AnchorPoint = Vector2.new(0.5, 0.5)
	arrow.Size = UDim2.fromOffset(34, 34)
	arrow.BackgroundTransparency = 1
	arrow.Text = "▶"
	arrow.TextColor3 = mine and GOLD or Color3.new(1, 1, 1)
	arrow.TextStrokeTransparency = 0
	arrow.TextSize = 30
	arrow.Font = Enum.Font.GothamBlack
	arrow.Parent = frame

	local damage = Instance.new("TextLabel")
	damage.AnchorPoint = Vector2.new(0.5, 0)
	damage.Position = UDim2.new(0.5, 0, 1, 2)
	damage.Size = UDim2.fromOffset(110, 30)
	damage.BackgroundTransparency = 1
	damage.Font = Enum.Font.GothamBlack
	damage.TextSize = 24
	damage.TextColor3 = Color3.new(1, 1, 1)
	damage.TextStrokeTransparency = 0
	damage.Parent = frame

	local label = mine and Instance.new("TextLabel") or nil
	if label then
		label.AnchorPoint = Vector2.new(0.5, 1)
		label.Position = UDim2.new(0.5, 0, 0, -2)
		label.Size = UDim2.fromOffset(90, 24)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBlack
		label.TextSize = 18
		label.TextColor3 = GOLD
		label.TextStrokeTransparency = 0
		label.Text = "YOU"
		label.Parent = frame
	end

	return { Frame = frame, Viewport = viewport, Camera = vcam, Arrow = arrow, Damage = damage, Parts = nil, Model = model }
end

local function hide(b)
	if b.Frame.Visible then
		b.Frame.Visible = false
	end
end

RunService:BindToRenderStep("OffScreenBubbles", Enum.RenderPriority.Camera.Value + 10, function()
	local camera = Workspace.CurrentCamera
	if not match or not match.Fighters or not camera then
		for _, b in bubbles do
			hide(b)
		end
		return
	end
	local view = camera.ViewportSize
	local center = view / 2
	local seen = {}
	for _, fighter in match.Fighters do
		local model = fighter.Model
		local root = model and not fighter.Out and model.Parent and model:FindFirstChild("HumanoidRootPart")
		if root then
			seen[model] = true
			local b = bubbles[model]
			local screen, onScreen = camera:WorldToViewportPoint(root.Position)
			local margin = 24
			local inside = onScreen and screen.X > margin and screen.X < view.X - margin and screen.Y > margin and screen.Y < view.Y - margin
			if inside then
				if b then
					hide(b)
				end
			else
				if not b then
					b = makeBubble(model, model == player.Character)
					bubbles[model] = b
				end
				if not b.Parts then
					b.Parts = makeClone(model, b.Viewport)
				end
				local dir = Vector2.new(screen.X, screen.Y) - center
				if screen.Z < 0 then
					dir = -dir
				end
				if dir.Magnitude < 1 then
					dir = Vector2.new(0, 1)
				end
				local limitX = center.X - RADIUS - 16
				local limitY = center.Y - RADIUS - 16
				local scale = math.min(limitX / math.max(math.abs(dir.X), 1e-3), limitY / math.max(math.abs(dir.Y), 1e-3))
				local pos = center + dir * scale
				pos = Vector2.new(pos.X, math.max(pos.Y, 150 + RADIUS)) -- stay below the health bars at the top
				b.Frame.Position = UDim2.fromOffset(pos.X, pos.Y)
				local unit = dir.Unit
				b.Arrow.Position = UDim2.fromOffset(RADIUS + unit.X * (RADIUS + 14), RADIUS + unit.Y * (RADIUS + 14))
				b.Arrow.Rotation = math.deg(math.atan2(unit.Y, unit.X))
				-- Bigger bubble the closer they are; a far-off fighter shrinks a little.
				local over = math.max(0, (Vector2.new(screen.X, screen.Y) - pos).Magnitude - RADIUS)
				local size = math.floor(math.clamp(RADIUS * 2 * (1.15 - over / 2000), RADIUS * 1.5, RADIUS * 2.3))
				b.Frame.Size = UDim2.fromOffset(size, size)
				b.Damage.Text = math.floor(model:GetAttribute("Damage") or 0) .. "%"
				-- Live pose: copy each body part's place relative to the fighter.
				local rootCF = root.CFrame
				for part, copy in b.Parts do
					if part.Parent then
						copy.CFrame = CFrame.new(part.Position - rootCF.Position) * (part.CFrame - part.Position)
					end
				end
				local look = camera.CFrame.LookVector
				b.Camera.CFrame = CFrame.lookAt(-look * 11 + Vector3.new(0, 0.6, 0), Vector3.new(0, 0.4, 0))
				b.Frame.Visible = true
			end
		end
	end
	for model, b in bubbles do
		if not seen[model] then
			b.Frame:Destroy()
			bubbles[model] = nil
		end
	end
end)

-- Readability in fights: every fighter gets a clean outline (yours gold, everyone else red, like RIVALS: a
-- white outline vanished on the bright white maps like Maglev Line), and the background is softly
-- blurred (depth of field focused on the fight) so the fighters pop. Off again in the lobby.
local Lighting = game:GetService("Lighting")
local outlined = {} -- [Model] = Highlight
local lobbyDof = nil
RunService.Heartbeat:Connect(function()
	local camera = Workspace.CurrentCamera
	local dof = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
	if match and match.Fighters then
		local seen = {}
		for _, fighter in match.Fighters do
			local model = fighter.Model
			if model and model.Parent and not fighter.Out then
				seen[model] = true
				if not outlined[model] or not outlined[model].Parent then
					local h = Instance.new("Highlight")
					h.Name = "FighterOutline"
					h.FillTransparency = 1
					h.OutlineTransparency = 0.15
					h.OutlineColor = model == player.Character and GOLD or Color3.fromRGB(255, 60, 70)
					h.DepthMode = Enum.HighlightDepthMode.Occluded
					h.Parent = model
					outlined[model] = h
				end
			end
		end
		for model, h in outlined do
			if not seen[model] then
				h:Destroy()
				outlined[model] = nil
			end
		end
		if dof and dof.Enabled and camera then
			lobbyDof = lobbyDof or { dof.FocusDistance, dof.InFocusRadius, dof.FarIntensity }
			local sum, n = Vector3.zero, 0
			for model in seen do
				local root = model:FindFirstChild("HumanoidRootPart")
				if root then
					sum += root.Position
					n += 1
				end
			end
			if n > 0 then
				dof.FocusDistance = (camera.CFrame.Position - sum / n).Magnitude
			end
			dof.InFocusRadius = 24
			dof.FarIntensity = 0.32
		end
	else
		for model, h in outlined do
			h:Destroy()
			outlined[model] = nil
		end
		if dof and lobbyDof then
			dof.FocusDistance, dof.InFocusRadius, dof.FarIntensity = lobbyDof[1], lobbyDof[2], lobbyDof[3]
			lobbyDof = nil
		end
	end
end)

-- A fighter's body can change between matches (new loadout, respawn): rebuild its mini-view then.
Remotes.Match.OnClientEvent:Connect(function(state)
	if state.Phase == "None" then
		for model, b in bubbles do
			b.Frame:Destroy()
			bubbles[model] = nil
		end
	end
end)

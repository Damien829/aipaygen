-- Free daily spin: a big round 🎡 button on the left (red dot when a spin is ready). The spin screen
-- lists every prize with its exact % chance BEFORE you spin. Once a day, free, never sold.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local player = Players.LocalPlayer
local BG = Color3.fromRGB(16, 17, 24)
local CARD = Color3.fromRGB(32, 34, 46)
local GOLD = Color3.fromRGB(255, 205, 70)
local GREEN = Color3.fromRGB(70, 210, 120)

local canSpin = false
local spinning = false

local gui = Instance.new("ScreenGui")
gui.Name = "SpinUI"
gui.ResetOnSpawn = false
gui.DisplayOrder = 4
gui.Parent = player:WaitForChild("PlayerGui")

local function corner(inst, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = inst
end
local function stroke(inst, color, t)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = t or 2
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
end
local function text(parent, props)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.GothamBold
	l.TextColor3 = Color3.new(1, 1, 1)
	for k, v in props do
		l[k] = v
	end
	l.Parent = parent
	return l
end
local function ping(speed)
	local s = Instance.new("Sound")
	s.SoundId = "rbxasset://sounds/electronicpingshort.wav"
	s.PlaybackSpeed = speed
	s.Volume = 0.3
	s.Parent = SoundService
	s:Play()
	task.delay(2, function()
		s:Destroy()
	end)
end

-- The round button (under the emote button).
local open = Instance.new("TextButton")
open.Name = "SpinButton"
open.AnchorPoint = Vector2.new(0, 0.5)
open.Position = UDim2.new(0, 14, 0.45, 72)
open.Size = UDim2.fromOffset(58, 58)
open.BackgroundColor3 = Color3.fromRGB(255, 120, 60)
open.Text = "🎡"
open.TextSize = 32
open.Font = Enum.Font.GothamBlack
open.Parent = gui
corner(open, 29)
stroke(open, Color3.new(1, 1, 1), 3)
local dot = Instance.new("Frame")
dot.Size = UDim2.fromOffset(18, 18)
dot.Position = UDim2.new(1, -14, 0, -4)
dot.BackgroundColor3 = Color3.fromRGB(235, 60, 90)
dot.Visible = false
dot.Parent = open
corner(dot, 9)
stroke(dot, Color3.new(1, 1, 1), 2)

-- The spin screen.
local panel = Instance.new("Frame")
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.new(0.9, 0, 0, 470)
panel.BackgroundColor3 = BG
panel.Visible = false
panel.ZIndex = 20
panel.Parent = gui
corner(panel, 18)
stroke(panel, GOLD, 3)
local limit = Instance.new("UISizeConstraint")
limit.MaxSize = Vector2.new(480, 470)
limit.Parent = panel
local scale = Instance.new("UIScale")
scale.Parent = panel
text(panel, { Size = UDim2.new(1, -60, 0, 44), Position = UDim2.fromOffset(16, 10), Text = "🎡 FREE DAILY SPIN", TextSize = 28, Font = Enum.Font.GothamBlack, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 21 })
text(panel, { Size = UDim2.new(1, -32, 0, 22), Position = UDim2.fromOffset(16, 54), Text = "Free once a day. Here are the exact chances:", TextSize = 16, TextColor3 = Color3.fromRGB(220, 220, 235), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 21 })
local close = Instance.new("TextButton")
close.AnchorPoint = Vector2.new(1, 0)
close.Position = UDim2.new(1, -10, 0, 10)
close.Size = UDim2.fromOffset(44, 44)
close.BackgroundColor3 = Color3.fromRGB(235, 60, 90)
close.Text = "X"
close.TextSize = 22
close.Font = Enum.Font.GothamBlack
close.TextColor3 = Color3.new(1, 1, 1)
close.ZIndex = 21
close.Parent = panel
corner(close, 10)

local total = 0
for _, prize in Config.Spin do
	total += prize.Weight
end
local rows = {}
for i, prize in Config.Spin do
	local row = Instance.new("Frame")
	row.Position = UDim2.fromOffset(16, 82 + (i - 1) * 48)
	row.Size = UDim2.new(1, -32, 0, 42)
	row.BackgroundColor3 = CARD
	row.ZIndex = 21
	row.Parent = panel
	corner(row, 10)
	local edge = Instance.new("UIStroke")
	edge.Color = GOLD
	edge.Thickness = 3
	edge.Transparency = 1
	edge.Parent = row
	text(row, { Size = UDim2.fromOffset(40, 42), Position = UDim2.fromOffset(6, 0), Text = prize.Icon, TextSize = 26, ZIndex = 22 })
	text(row, { Size = UDim2.new(1, -140, 1, 0), Position = UDim2.fromOffset(50, 0), Text = prize.Name, TextSize = 19, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 22 })
	text(row, { Size = UDim2.fromOffset(80, 42), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 0), Text = math.floor(prize.Weight / total * 100 + 0.5) .. "%", TextSize = 20, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 22 })
	rows[i] = { Frame = row, Edge = edge }
end
local go = Instance.new("TextButton")
go.AnchorPoint = Vector2.new(0.5, 1)
go.Position = UDim2.new(0.5, 0, 1, -14)
go.Size = UDim2.fromOffset(240, 54)
go.BackgroundColor3 = GREEN
go.Text = "SPIN!"
go.TextSize = 24
go.Font = Enum.Font.GothamBlack
go.TextColor3 = Color3.new(1, 1, 1)
go.ZIndex = 21
go.Parent = panel
corner(go, 12)

local function light(index)
	for i, r in rows do
		r.Edge.Transparency = i == index and 0 or 1
		r.Frame.BackgroundColor3 = i == index and Color3.fromRGB(70, 60, 30) or CARD
	end
end

local function refresh()
	dot.Visible = canSpin
	if not spinning then
		go.Text = canSpin and "SPIN!" or "Come back tomorrow!"
		go.BackgroundColor3 = canSpin and GREEN or Color3.fromRGB(95, 95, 120)
		go.AutoButtonColor = canSpin
	end
end

local function fit()
	local camera = workspace.CurrentCamera
	local h = camera and camera.ViewportSize.Y or 700
	scale.Scale = math.clamp((h - 40) / 480, 0.55, 1)
end

open.Activated:Connect(function()
	fit()
	light(0)
	panel.Visible = not panel.Visible
	refresh()
end)
close.Activated:Connect(function()
	panel.Visible = false
end)
go.Activated:Connect(function()
	if not canSpin or spinning then
		return
	end
	spinning = true
	go.Text = "..."
	local ok, result = pcall(function()
		return Remotes.Spin:InvokeServer()
	end)
	if not ok or type(result) ~= "table" then
		spinning = false
		canSpin = false
		refresh()
		return
	end
	canSpin = false
	-- The highlight runs down the list, slows, and stops on the prize the server picked.
	local steps = #rows * 3 + result.Index
	for s = 1, steps do
		light((s - 1) % #rows + 1)
		ping(1 + s / steps)
		task.wait(0.04 + (s / steps) ^ 3 * 0.35)
	end
	light(result.Index)
	go.Text = result.Text
	go.BackgroundColor3 = GOLD
	TweenService:Create(rows[result.Index].Frame, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, true), { Size = UDim2.new(1, -24, 0, 46) }):Play()
	ping(2)
	task.wait(2.5)
	spinning = false
	refresh()
end)

-- The showcase stage's DAILY SPIN button opens this screen.
player:GetAttributeChangedSignal("OpenSpin"):Connect(function()
	fit()
	light(0)
	panel.Visible = true
	refresh()
end)
-- Opening any MENU panel closes the spin screen, so two screens never stack on a phone.
player:GetAttributeChangedSignal("PanelOpen"):Connect(function()
	if player:GetAttribute("PanelOpen") then
		panel.Visible = false
	end
end)

Remotes.State.OnClientEvent:Connect(function(state)
	if state and state.CanSpin ~= nil then
		canSpin = state.CanSpin
		refresh()
	end
end)

-- Hidden during fights and the intro (same as the emote button).
local function visibility()
	local character = player.Character
	local fighting = character and character:GetAttribute("Fighting") == true
	open.Visible = false -- (lives in MENU now: one less button on the screen)
	if fighting then
		panel.Visible = false
	end
end
task.spawn(function()
	while true do
		visibility()
		task.wait(0.5)
	end
end)

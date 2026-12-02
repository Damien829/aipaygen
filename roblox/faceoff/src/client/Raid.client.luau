-- Boss Raid on your screen: a big boss health bar at the top (name, phase, health), a giant phase
-- banner ("ENRAGED!"), and the red warning ring where a ground slam is about to land.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage.Shared.Remotes)

local player = Players.LocalPlayer
local RED = Color3.fromRGB(235, 55, 55)
local GOLD = Color3.fromRGB(255, 205, 70)

local gui = Instance.new("ScreenGui")
gui.Name = "RaidHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.DisplayOrder = 8
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local frame = Instance.new("Frame")
frame.AnchorPoint = Vector2.new(0.5, 0)
frame.Position = UDim2.new(0.5, 0, 0, 190) -- under the fighters' damage bars
frame.Size = UDim2.new(0.5, 0, 0, 58)
frame.BackgroundColor3 = Color3.fromRGB(16, 17, 24)
frame.BackgroundTransparency = 0.1
frame.Parent = gui
Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 12)
local limit = Instance.new("UISizeConstraint")
limit.MinSize = Vector2.new(300, 58)
limit.MaxSize = Vector2.new(640, 58)
limit.Parent = frame
local edge = Instance.new("UIStroke")
edge.Color = RED
edge.Thickness = 2
edge.Parent = frame

local nameLabel = Instance.new("TextLabel")
nameLabel.BackgroundTransparency = 1
nameLabel.Position = UDim2.fromOffset(12, 3)
nameLabel.Size = UDim2.new(1, -24, 0, 24)
nameLabel.Font = Enum.Font.GothamBlack
nameLabel.TextSize = 20
nameLabel.TextColor3 = Color3.new(1, 1, 1)
nameLabel.TextXAlignment = Enum.TextXAlignment.Left
nameLabel.Text = ""
nameLabel.Parent = frame

local hpText = Instance.new("TextLabel")
hpText.BackgroundTransparency = 1
hpText.Position = UDim2.fromOffset(12, 3)
hpText.Size = UDim2.new(1, -24, 0, 24)
hpText.Font = Enum.Font.GothamBold
hpText.TextSize = 17
hpText.TextColor3 = GOLD
hpText.TextXAlignment = Enum.TextXAlignment.Right
hpText.Text = ""
hpText.Parent = frame

local barBack = Instance.new("Frame")
barBack.Position = UDim2.fromOffset(12, 31)
barBack.Size = UDim2.new(1, -24, 0, 18)
barBack.BackgroundColor3 = Color3.fromRGB(50, 30, 34)
barBack.BorderSizePixel = 0
barBack.Parent = frame
Instance.new("UICorner", barBack).CornerRadius = UDim.new(0, 9)
-- A pale "recent damage" bar that drains a moment after the real one (shows how big a hit was).
local lag = Instance.new("Frame")
lag.Size = UDim2.fromScale(1, 1)
lag.BackgroundColor3 = Color3.fromRGB(255, 230, 200)
lag.BorderSizePixel = 0
lag.Parent = barBack
Instance.new("UICorner", lag).CornerRadius = UDim.new(0, 9)
local fill = Instance.new("Frame")
fill.Size = UDim2.fromScale(1, 1)
fill.BackgroundColor3 = RED
fill.BorderSizePixel = 0
fill.Parent = barBack
Instance.new("UICorner", fill).CornerRadius = UDim.new(0, 9)
-- Phase marks at 66% and 33%.
for _, k in { 0.66, 0.33 } do
	local mark = Instance.new("Frame")
	mark.AnchorPoint = Vector2.new(0.5, 0)
	mark.Position = UDim2.fromScale(k, 0)
	mark.Size = UDim2.new(0, 3, 1, 0)
	mark.BackgroundColor3 = Color3.new(1, 1, 1)
	mark.BackgroundTransparency = 0.3
	mark.BorderSizePixel = 0
	mark.ZIndex = 3
	mark.Parent = barBack
end

local banner = Instance.new("TextLabel")
banner.AnchorPoint = Vector2.new(0.5, 0.5)
banner.Position = UDim2.fromScale(0.5, 0.48) -- below the boss bar
banner.Size = UDim2.fromScale(0.8, 0.14)
banner.BackgroundTransparency = 1
banner.Font = Enum.Font.GothamBlack
banner.TextScaled = true
banner.TextColor3 = RED
banner.TextStrokeColor3 = Color3.new(0, 0, 0)
banner.TextStrokeTransparency = 0
banner.Visible = false
banner.Parent = gui
local bannerScale = Instance.new("UIScale")
bannerScale.Parent = banner

local PHASES = { "", " · ENRAGED", " · LAST STAND" }

local function setHP(msg)
	local k = msg.Max > 0 and math.clamp(msg.HP / msg.Max, 0, 1) or 0
	nameLabel.Text = "👹 " .. (msg.Name or "BOSS") .. (PHASES[msg.Phase or 1] or "")
	hpText.Text = msg.HP .. " / " .. msg.Max
	TweenService:Create(fill, TweenInfo.new(0.15), { Size = UDim2.fromScale(k, 1) }):Play()
	task.delay(0.5, function()
		TweenService:Create(lag, TweenInfo.new(0.4), { Size = UDim2.fromScale(k, 1) }):Play()
	end)
	fill.BackgroundColor3 = (msg.Phase or 1) >= 3 and Color3.fromRGB(255, 60, 160) or ((msg.Phase or 1) == 2 and Color3.fromRGB(255, 110, 40) or RED)
end

local bannerToken = 0
local function showBanner(text)
	bannerToken += 1
	local mine = bannerToken
	banner.Text = text
	banner.Visible = true
	bannerScale.Scale = 0.4
	TweenService:Create(bannerScale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(2, function()
		if bannerToken == mine then
			banner.Visible = false
		end
	end)
end

-- The red warning ring (local parts only) that pulses until the slam lands.
local function ring(position, radius, seconds, color, transparency)
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Shape = Enum.PartType.Cylinder
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Transparency = transparency
	part.Size = Vector3.new(0.3, radius * 2, radius * 2)
	part.CFrame = CFrame.new(position + Vector3.new(0, 0.25, 0)) * CFrame.Angles(0, 0, math.rad(90))
	part.Parent = Workspace
	task.delay(seconds, function()
		part:Destroy()
	end)
	return part
end

-- King of the Hill: a score box in the same spot (a match is never both).
local hillGui = Instance.new("ScreenGui")
hillGui.Name = "HillHud"
hillGui.ResetOnSpawn = false
hillGui.DisplayOrder = 8
hillGui.Enabled = false
hillGui.Parent = player:WaitForChild("PlayerGui")
local hillBox = Instance.new("TextLabel")
hillBox.AnchorPoint = Vector2.new(0.5, 0)
hillBox.Position = UDim2.new(0.5, 0, 0, 190)
hillBox.Size = UDim2.new(0.5, 0, 0, 56)
hillBox.BackgroundColor3 = Color3.fromRGB(16, 17, 24)
hillBox.BackgroundTransparency = 0.1
hillBox.Font = Enum.Font.GothamBlack
hillBox.TextSize = 20
hillBox.TextColor3 = Color3.new(1, 1, 1)
hillBox.RichText = true
hillBox.Text = ""
hillBox.Parent = hillGui
Instance.new("UICorner", hillBox).CornerRadius = UDim.new(0, 12)
local hillLimit = Instance.new("UISizeConstraint")
hillLimit.MinSize = Vector2.new(300, 56)
hillLimit.MaxSize = Vector2.new(640, 56)
hillLimit.Parent = hillBox
local hillEdge = Instance.new("UIStroke")
hillEdge.Color = GOLD
hillEdge.Thickness = 2
hillEdge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
hillEdge.Parent = hillBox
local inHill = false

local function showHill(msg)
	local mine, best, bestName = 0, -1, ""
	for _, s in msg.Scores do
		if s.Me == player.UserId then
			mine = s.Score
		end
		if s.Score > best then
			best, bestName = s.Score, s.Name
		end
	end
	local status = msg.Contested and "<font color='#FF6B6B'>CONTESTED!</font>"
		or (msg.Holder and ("👑 " .. msg.Holder .. " holds the hill") or "The hill is free: get in!")
	hillBox.Text = status .. "\n<font size='16'>You " .. mine .. "/" .. msg.Target .. "s  ·  Leader: " .. bestName .. " " .. best .. "s</font>"
	hillEdge.Color = msg.Contested and RED or GOLD
end

-- Shown only while a raid fight is on (it hides for the results screen).
local inRaid = false
Remotes.Match.OnClientEvent:Connect(function(payload)
	inRaid = payload.Kind == "Raid" and payload.Phase == "Fight"
	gui.Enabled = inRaid
	inHill = payload.Mode == "KotH" and payload.Phase == "Fight"
	hillGui.Enabled = inHill
end)

Remotes.Notify.OnClientEvent:Connect(function(msg)
	local t = msg.Type
	if t == "Results" then
		inRaid = false
		gui.Enabled = false
		inHill = false
		hillGui.Enabled = false
	elseif t == "Hill" then
		hillGui.Enabled = inHill
		showHill(msg)
	elseif t == "BossHP" then
		gui.Enabled = inRaid
		setHP(msg)
	elseif t == "BossPhase" then
		showBanner("👹 " .. msg.Text)
		edge.Color = msg.Phase >= 3 and Color3.fromRGB(255, 60, 160) or Color3.fromRGB(255, 110, 40)
	elseif t == "BossSlam" then
		local part = ring(msg.Position, msg.Radius, msg.Warn, RED, 0.55)
		task.spawn(function()
			local t0 = os.clock()
			while part.Parent and os.clock() - t0 < msg.Warn do
				part.Transparency = 0.35 + 0.35 * math.abs(math.sin((os.clock() - t0) * 10))
				task.wait(1 / 30)
			end
		end)
	elseif t == "BossSlamHit" then
		local part = ring(msg.Position, 2, 0.5, Color3.fromRGB(255, 210, 120), 0.2)
		TweenService:Create(part, TweenInfo.new(0.45, Enum.EasingStyle.Quad), { Size = Vector3.new(0.3, msg.Radius * 2.4, msg.Radius * 2.4), Transparency = 1 }):Play()
		local camera = Workspace.CurrentCamera
		if camera and player.Character and player.Character:FindFirstChild("HumanoidRootPart") then
			local d = (player.Character.HumanoidRootPart.Position - msg.Position).Magnitude
			if d < 60 then
				task.spawn(function() -- short screen shake for nearby players
					for _ = 1, 6 do
						camera.CFrame *= CFrame.new((math.random() - 0.5) * 0.6, (math.random() - 0.5) * 0.6, 0)
						task.wait(1 / 60)
					end
				end)
			end
		end
	end
end)

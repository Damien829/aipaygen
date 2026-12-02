-- Quick chat ("HOLD IT!" and friends: preset phrases only, no typing) on the right side, big enough
-- for thumbs. Emotes and the music switch open from MENU, so the screen stays clear.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "BBSocial"
gui.ResetOnSpawn = false
gui.DisplayOrder = 3
gui.Parent = player:WaitForChild("PlayerGui")

local function round(text, color, position, size)
	local b = Instance.new("TextButton")
	b.AnchorPoint = Vector2.new(1, 0.5)
	b.Position = position
	b.Size = UDim2.fromOffset(size or 72, size or 72)
	b.BackgroundColor3 = color
	b.Text = text
	b.TextSize = 36
	b.Font = Enum.Font.FredokaOne
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Parent = gui
	Instance.new("UICorner", b).CornerRadius = UDim.new(1, 0)
	local s = Instance.new("UIStroke")
	s.Color = Color3.new(1, 1, 1)
	s.Thickness = 3
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = b
	return b
end

local function fan(items, anchorY, color, onPick)
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(1, 0.5)
	frame.Position = UDim2.new(1, -100, anchorY, 0)
	frame.Size = UDim2.fromOffset(240, #items * 60)
	frame.BackgroundTransparency = 1
	frame.Visible = false
	frame.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Parent = frame
	for i, item in items do
		local b = Instance.new("TextButton")
		b.Size = UDim2.fromOffset(240, 54)
		b.BackgroundColor3 = color
		b.Text = item
		b.TextSize = 24
		b.Font = Enum.Font.FredokaOne
		b.TextColor3 = Color3.new(1, 1, 1)
		b.Parent = frame
		Instance.new("UICorner", b).CornerRadius = UDim.new(0, 14)
		b.Activated:Connect(function()
			frame.Visible = false
			onPick(i)
		end)
	end
	return frame
end

local chatFan = fan(Config.QuickChat, 0.42, Color3.fromRGB(255, 120, 170), function(i)
	Remotes.Chat:FireServer(i)
end)
local emoteNames = {}
for _, e in Config.Emotes do
	table.insert(emoteNames, e.Icon .. " " .. e.Name)
end
local emoteFan = fan(emoteNames, 0.6, Color3.fromRGB(120, 150, 255), function(i)
	Remotes.Emote:FireServer(Config.Emotes[i].Key)
end)

local chatButton = round("💬", Color3.fromRGB(255, 120, 170), UDim2.new(1, -14, 0.42, 0))
chatButton.Activated:Connect(function()
	emoteFan.Visible = false
	chatFan.Visible = not chatFan.Visible
end)
-- Emotes open from MENU > Emotes (one less button on the screen).
player:GetAttributeChangedSignal("OpenEmotes"):Connect(function()
	chatFan.Visible = false
	emoteFan.Visible = true
	local mine = player:GetAttribute("OpenEmotes")
	task.delay(8, function()
		if player:GetAttribute("OpenEmotes") == mine then
			emoteFan.Visible = false
		end
	end)
end)

-- Music: a calm playlist from Roblox's licensed library, with a mute button (top right).
local music = Instance.new("Sound")
music.Name = "BBMusic"
music.Volume = Config.Music.Volume
music.Parent = SoundService
local index = math.random(1, #Config.Music.Lobby)
local function play()
	music.SoundId = "rbxassetid://" .. Config.Music.Lobby[index]
	music:Play()
end
music.Ended:Connect(function()
	index = index % #Config.Music.Lobby + 1
	play()
end)
task.delay(3, play)
-- Mute lives in MENU > Music (sets the MusicMuted attribute).
player:GetAttributeChangedSignal("MusicMuted"):Connect(function()
	local muted = player:GetAttribute("MusicMuted") == true
	TweenService:Create(music, TweenInfo.new(0.4), { Volume = muted and 0 or Config.Music.Volume }):Play()
end)

-- The drawn logo over the lobby plaza.
task.spawn(function()
	local lobby = workspace:WaitForChild("Lobby", 60)
	local board = lobby and lobby:FindFirstChild("Logo", true)
	if board then
		require(game:GetService("ReplicatedFirst"):WaitForChild("Logo")).Build(board)
	end
end)

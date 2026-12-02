-- Background music: a calm playlist in the lobby, an energetic one in fights, crossfading between them.
-- Tracks are from Roblox's licensed music library (Config.Music). A 🔊 button mutes music (sound effects
-- stay on), remembered for this session. Kept quiet on purpose so it never drowns out hits.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local player = Players.LocalPlayer
local muted = false
local inFight = false

local function makePlayer(name, list)
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.Volume = 0
	sound.Looped = false
	sound.Parent = SoundService
	return { Sound = sound, List = list, Index = math.random(1, #list), Target = 0 }
end
local lobby = makePlayer("LobbyMusic", Config.Music.Lobby)
local fight = makePlayer("FightMusic", Config.Music.Fight)

local function playCurrent(p)
	p.Sound.SoundId = "rbxassetid://" .. p.List[p.Index]
	p.Sound.TimePosition = 0
	p.Sound:Play()
end

-- When a track ends, the next one in its playlist starts.
for _, p in { lobby, fight } do
	p.Sound.Ended:Connect(function()
		p.Index = p.Index % #p.List + 1
		playCurrent(p)
	end)
end

local function fade(p, volume)
	p.Target = volume
	TweenService:Create(p.Sound, TweenInfo.new(1.2, Enum.EasingStyle.Sine), { Volume = volume }):Play()
	if volume > 0 and not p.Sound.IsPlaying then
		playCurrent(p)
	end
end

local function refresh()
	local level = muted and 0 or 1
	if inFight then
		fade(lobby, 0)
		fade(fight, Config.Music.FightVolume * level)
	else
		fade(fight, 0)
		fade(lobby, Config.Music.LobbyVolume * level)
	end
end

Remotes.Match.OnClientEvent:Connect(function(state)
	local now = state.Phase ~= "None"
	if now ~= inFight then
		inFight = now
		refresh()
	end
end)

-- Mute button (top right, under the fight bars so it's never in the way).
local gui = Instance.new("ScreenGui")
gui.Name = "MixMusic"
gui.ResetOnSpawn = false
gui.DisplayOrder = 3
gui.Parent = player:WaitForChild("PlayerGui")
local button = Instance.new("TextButton")
button.Name = "Mute"
button.AnchorPoint = Vector2.new(1, 0)
button.Position = UDim2.new(1, -12, 0, 132)
button.Size = UDim2.fromOffset(46, 46) -- thumb-sized on iPads
button.BackgroundColor3 = Color3.fromRGB(32, 34, 46)
button.BackgroundTransparency = 0.15
button.Font = Enum.Font.GothamBold
button.TextScaled = true
button.Text = "🔊"
button.TextColor3 = Color3.new(1, 1, 1)
button.Parent = gui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(1, 0)
corner.Parent = button
local pad = Instance.new("UIPadding")
pad.PaddingTop = UDim.new(0, 8)
pad.PaddingBottom = UDim.new(0, 8)
pad.Parent = button
button.Visible = false -- (moved into MENU > Settings so the screen stays clear)
button.Activated:Connect(function()
	muted = not muted
	button.Text = muted and "🔇" or "🔊"
	refresh()
end)
player:GetAttributeChangedSignal("MusicMuted"):Connect(function()
	muted = player:GetAttribute("MusicMuted") == true
	button.Text = muted and "🔇" or "🔊"
	refresh()
end)

task.delay(2, refresh) -- start the lobby music once the game has loaded

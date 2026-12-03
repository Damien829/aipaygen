-- Cinematic intro: a camera fly-over of the lobby with big titles, then it lands behind you.
-- New players see the full tour; returning players get a short title shot. Always skippable.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage.Shared.Remotes)

local GuiService = game:GetService("GuiService")

local player = Players.LocalPlayer
player:SetAttribute("IntroPlaying", true) -- the UI waits for this before opening any panel
pcall(function()
	GuiService.TouchControlsEnabled = false -- no thumbstick / jump button over the intro movie on phones and iPads
end)

local function look(from, at)
	return CFrame.lookAt(from, at)
end

-- First-timer tour: the camera visits each activity with one big, plain label (returning players skip
-- straight to the lobby; the branded loading screen already showed the logo).
local function stop(at, from, title, caption)
	return { From = look(at + from, at), To = look(at + from * 0.8 + Vector3.new(from.Z * 0.15, 0, -from.X * 0.15), at), Time = 2.6, Title = title, Caption = caption }
end
local SHOTS = {
	stop(Vector3.new(0, 6, -82), Vector3.new(-20, 18, 40), "⚔️ FIGHT HERE!", "Step on a glowing pad to start a match."),
	stop(Vector3.new(88, 5, -4), Vector3.new(-30, 16, 26), "🔧 BUILD YOUR FIGHTER", "Pick heads, arms and legs at the Part Forge."),
	stop(Vector3.new(22, 4, 22), Vector3.new(-14, 12, 26), "🛒 SHOP & DAILY REWARD", "Grab your free daily chest every day."),
	stop(Vector3.new(0, 4, 82), Vector3.new(-26, 16, -30), "⭐ STAR ROAD", "Free rewards as you play."),
	stop(Vector3.new(100, 6, 95), Vector3.new(-36, 22, -30), "🎈 PLAYGROUND", "Bounce, slide and find the stars!"),
	stop(Vector3.new(-80, 4, 6), Vector3.new(26, 14, 30), "🎯 PRACTICE", "Try your moves on the training dummies."),
	stop(Vector3.new(100, 8, -98), Vector3.new(-50, 26, 40), "🎉 SOCIAL CLUB", "Dance, bounce and play mini-games with friends."),
}

-- UI ---------------------------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "MixIntro"
gui.IgnoreGuiInset = true
gui.DisplayOrder = 50
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local function bar(top)
	local f = Instance.new("Frame")
	f.BackgroundColor3 = Color3.new(0, 0, 0)
	f.BorderSizePixel = 0
	f.Size = UDim2.fromScale(1, 0.12)
	f.Position = top and UDim2.fromScale(0, 0) or UDim2.fromScale(0, 0.88)
	f.Parent = gui
	return f
end
bar(true)
bar(false)

local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.AnchorPoint = Vector2.new(0.5, 0.5)
title.Position = UDim2.fromScale(0.5, 0.42)
title.Size = UDim2.fromScale(0.8, 0.16)
title.Font = Enum.Font.GothamBlack
title.TextScaled = true
title.TextColor3 = Color3.fromRGB(255, 215, 70)
title.TextStrokeTransparency = 0
title.TextStrokeColor3 = Color3.fromRGB(40, 20, 60)
title.Text = ""
title.Parent = gui
local titleScale = Instance.new("UIScale")
titleScale.Parent = title

local caption = Instance.new("TextLabel")
caption.BackgroundTransparency = 1
caption.AnchorPoint = Vector2.new(0.5, 0.5)
caption.Position = UDim2.fromScale(0.5, 0.94)
caption.Size = UDim2.fromScale(0.85, 0.06)
caption.Font = Enum.Font.GothamBlack
caption.TextScaled = true
caption.TextColor3 = Color3.new(1, 1, 1)
caption.Text = ""
caption.Parent = gui

local skip = Instance.new("TextButton")
skip.AnchorPoint = Vector2.new(1, 0.5)
skip.Position = UDim2.new(1, -16, 0.06, 0)
skip.Size = UDim2.fromOffset(190, 64) -- big and easy to hit
skip.BackgroundColor3 = Color3.fromRGB(60, 55, 90)
skip.TextColor3 = Color3.new(1, 1, 1)
skip.Font = Enum.Font.GothamBlack
skip.TextSize = 30
skip.Text = "Skip ⏭"
skip.Parent = gui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 10)
corner.Parent = skip

-- Flow ---------------------------------------------------------------------------------------------
local skipped = false
local touring = false
local running = true
local function finish()
	if not running then
		return
	end
	running = false
	gui.Enabled = false
	local camera = Workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Custom
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		camera.CameraSubject = humanoid
	end
	local mixUI = player.PlayerGui:FindFirstChild("MixUI")
	if mixUI then
		mixUI.Enabled = true
	end
	local actions = player.PlayerGui:FindFirstChild("MixActions")
	if actions then
		actions.Enabled = true
	end
	player:SetAttribute("IntroPlaying", false)
	pcall(function()
		GuiService.TouchControlsEnabled = true
	end)
	Remotes.RequestState:FireServer("IntroDone") -- new players start the guided first fight now
	if touring and player:GetAttribute("TourSeen") ~= true then
		Remotes.RequestState:FireServer("TourSeen")
	end
end
skip.Activated:Connect(function()
	skipped = true
	finish()
end)
UserInputService.InputBegan:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.Return then
		skipped = true
		finish()
	end
end)

local function showText(t, c)
	title.Text = t
	caption.Text = c
	titleScale.Scale = 0.4
	TweenService:Create(titleScale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

local playTour -- defined at the bottom
task.spawn(function()
	-- Wait for the loading screen to finish, then the lobby and your profile (to know whether you're new).
	local w = 0
	while player:GetAttribute("Loading") ~= false and w < 45 do
		w += task.wait(0.1)
	end
	local lobby = Workspace:WaitForChild("Lobby", 30)
	-- The server sets TourSeen on your player as your profile loads (no waiting on the state push).
	local seenHelp = false
	local waited = 0
	while player:GetAttribute("TourSeen") == nil and waited < 3 do
		waited += task.wait(0.1)
	end
	if not lobby or skipped then
		finish()
		return
	end
	for _, name in { "MixUI", "MixActions" } do
		local other = player.PlayerGui:FindFirstChild(name)
		if other then
			other.Enabled = false
		end
	end
	local camera = Workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	if seenHelp or player:GetAttribute("TourSeen") == true then
		finish() -- returning players go straight to the lobby
		return
	end
	touring = true
	playTour(camera)
end)

-- Menu > Help > "Replay tour" sets this attribute: play the activity tour again.
player:GetAttributeChangedSignal("ReplayTour"):Connect(function()
	if not player:GetAttribute("ReplayTour") or running then
		return
	end
	player:SetAttribute("ReplayTour", false)
	running = true
	skipped = false
	touring = true
	gui.Enabled = true
	player:SetAttribute("IntroPlaying", true)
	for _, name in { "MixUI", "MixActions" } do
		local other = player.PlayerGui:FindFirstChild(name)
		if other then
			other.Enabled = false
		end
	end
	local camera = Workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	task.spawn(playTour, camera)
end)

-- (the tour itself; defined below the flow so both the first visit and replays use it)
playTour = function(camera)
	for _, shot in SHOTS do
		if skipped then
			return
		end
		camera.CFrame = shot.From
		showText(shot.Title, shot.Caption)
		local tween = TweenService:Create(camera, TweenInfo.new(shot.Time, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { CFrame = shot.To })
		tween:Play()
		task.wait(shot.Time)
	end
	if skipped then
		return
	end
	-- Swoop down behind your fighter.
	local character = player.Character or player.CharacterAdded:Wait()
	local root = character:WaitForChild("HumanoidRootPart", 5)
	if root then
		local touchOnly = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
		showText("LET'S GO!", touchOnly and "Left thumb: move · Right side: big attack buttons" or "Click or J: jab · E/K: heavy · Q/L: special · F/Shift: dodge")
		local behind = root.CFrame * CFrame.new(0, 4, 12)
		local tween = TweenService:Create(camera, TweenInfo.new(1.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = CFrame.lookAt(behind.Position, root.Position + Vector3.new(0, 2, 0)) })
		tween:Play()
		task.wait(1.4)
	end
	finish()
end

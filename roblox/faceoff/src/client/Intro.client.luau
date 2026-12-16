-- New players see the training goal and controls. Returning players skip the intro.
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

-- Replay tour visits each activity before showing the controls.
local function stop(at, from, title, caption)
	return { From = look(at + from, at), To = look(at + from * 0.8 + Vector3.new(from.Z * 0.15, 0, -from.X * 0.15), at), Time = 2.2, Title = title, Caption = caption }
end
-- Three stops, about 7 seconds: get kids fighting fast. The Forge, Shop, Practice and Social Club are all
-- one tap away in MENU, and kids find them walking around the lobby.
local SHOTS = {
	stop(Vector3.new(0, 6, -82), Vector3.new(-20, 18, 40), "⚔️ FIGHT HERE!", "Step on a glowing pad to start a match."),
	stop(Vector3.new(100, 6, 95), Vector3.new(-36, 22, -30), "🎈 PLAYGROUND", "Bounce, slide and find the stars!"),
	stop(Vector3.new(0, 4, 82), Vector3.new(-26, 16, -30), "⭐ STAR ROAD", "Free rewards as you play."),
}

-- UI ---------------------------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "MixIntro"
gui.IgnoreGuiInset = true
gui.DisplayOrder = 50
gui.ResetOnSpawn = false
local tour = { finished = false }
local touring = false
local function finish()
	if tour.finished then
		return
	end
	tour.finished = true
	player:SetAttribute("QuickBuild", false)
	if tour.tween then tour.tween:Cancel() end
	gui.Enabled = false
	local camera = Workspace.CurrentCamera
	if camera then camera.CameraType = Enum.CameraType.Custom end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if camera and humanoid then
		camera.CameraSubject = humanoid
	end
	local playerGui = player:FindFirstChild("PlayerGui")
	local mixUI = playerGui and playerGui:FindFirstChild("MixUI")
	if mixUI then
		mixUI.Enabled = true
	end
	local actions = playerGui and playerGui:FindFirstChild("MixActions")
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

local inMatch = false
Remotes.Match.OnClientEvent:Connect(function(payload)
	inMatch = payload.Phase ~= "None"
	if inMatch then
		finish()
	end
end)

local playerGui = player:WaitForChild("PlayerGui")
-- No early return here even if a fight already started: the Skip and Replay Tour hookups below must still
-- register. finish() already hid the gui, and the first-visit flow checks initialTour.finished itself.
gui.Enabled = false
gui.Parent = playerGui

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
skip.Activated:Connect(finish)
UserInputService.InputBegan:Connect(function(input)
	if player:GetAttribute("QuickBuild") then return end
	if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.Return then
		finish()
	end
end)

local function showText(t, c)
	title.Text = t
	caption.Text = c
	titleScale.Scale = 0.4
	TweenService:Create(titleScale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

local function playTour(camera, run, firstVisit)
	local shots = if firstVisit then {} else SHOTS
	for _, shot in shots do
		if run.finished then
			return
		end
		camera.CFrame = shot.From
		showText(shot.Title, shot.Caption)
		local tween = TweenService:Create(camera, TweenInfo.new(shot.Time, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { CFrame = shot.To })
		run.tween = tween
		tween:Play()
		task.wait(shot.Time)
		if run.finished then return end
	end
	-- Swoop down behind your fighter.
	local character = player.Character or player.CharacterAdded:Wait()
	if run.finished then return end
	local root = character:WaitForChild("HumanoidRootPart", 5)
	if run.finished then return end
	if root then
		local touchOnly = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
		local controls = touchOnly and "Left thumb: move · Right side: big attack buttons" or "Click or J: jab · E/K: heavy · Q/L: special · F/Shift: dodge"
		showText("LET'S GO!", if firstVisit then "First: beat the training robot! " .. controls else controls)
		local behind = root.CFrame * CFrame.new(0, 4, 12)
		local tween = TweenService:Create(camera, TweenInfo.new(1.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = CFrame.lookAt(behind.Position, root.Position + Vector3.new(0, 2, 0)) })
		run.tween = tween
		tween:Play()
		task.wait(1.4)
		if run.finished then return end
	end
	finish()
end

local initialTour = tour
task.spawn(function()
	-- Wait for the loading screen to finish, then the lobby and your profile (to know whether you're new).
	local w = 0
	while player:GetAttribute("Loading") ~= false and w < 45 do
		w += task.wait(0.1)
		if initialTour.finished then return end
	end
	local lobby = Workspace:WaitForChild("Lobby", 30)
	if initialTour.finished then return end
	local QuickBuild = require(ReplicatedStorage.Shared.QuickBuild)
	local deadline = os.clock() + 15
	local route
	repeat
		if initialTour.finished then return end
		route = QuickBuild.route(player:GetAttribute("QuickBuildEligible"), player:GetAttribute("TourSeen"))
		if route or os.clock() >= deadline then break end
		task.wait(0.1)
	until false
	-- Never guess a tour when the profile is still unresolved.
	if not lobby or not route or route == "Skip" then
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
	touring = true
	if route == "Build" then
		player:SetAttribute("QuickBuild", true)
		local deadline = os.clock() + QuickBuild.Seconds + 1
		while player:GetAttribute("QuickBuild") and os.clock() < deadline do
			task.wait(0.05)
		end
		finish()
	else
		gui.Enabled = true
		playTour(camera, initialTour, true)
	end
end)

-- Menu > Help > "Replay tour" sets this attribute: play the activity tour again.
player:GetAttributeChangedSignal("ReplayTour"):Connect(function()
	if not player:GetAttribute("ReplayTour") or not tour.finished then
		return
	end
	player:SetAttribute("ReplayTour", false)
	if inMatch then return end
	tour = { finished = false }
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
	task.spawn(playTour, camera, tour, false)
end)

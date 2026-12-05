-- Social Club, on each player's own screen: trampolines bounce you, the dance floor lights cycle,
-- the course/arcade timer, the photo booth camera, and the emote wheel (😀 button, or G).
-- No text input anywhere: everything here is a preset action.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local player = Players.LocalPlayer
local inMatch = false

Remotes.Match.OnClientEvent:Connect(function(state)
	inMatch = state.Phase ~= "None"
end)

local function busy()
	local character = player.Character
	return inMatch or player:GetAttribute("Showcase") == true or (character and character:GetAttribute("Fighting") == true)
end

-- Trampolines: a position check each frame (more reliable than Touched: the character's body
-- floats on its hip height, so its parts may never touch the thin pad).
local pads = {}
for _, pad in CollectionService:GetTagged("Trampoline") do
	table.insert(pads, pad)
end
CollectionService:GetInstanceAddedSignal("Trampoline"):Connect(function(pad)
	table.insert(pads, pad)
end)
local lastBounce = 0
RunService.Heartbeat:Connect(function()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or os.clock() - lastBounce < 0.4 or busy() then
		return
	end
	local pos = root.Position
	for _, pad in pads do
		local top = pad.Position.Y + 0.2
		local flat = Vector3.new(pos.X - pad.Position.X, 0, pos.Z - pad.Position.Z).Magnitude
		if flat < pad.Size.Y / 2 and pos.Y - top < 4.2 and pos.Y > top and root.AssemblyLinearVelocity.Y <= 1 then
			lastBounce = os.clock()
			local v = root.AssemblyLinearVelocity
			humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
			root.AssemblyLinearVelocity = Vector3.new(v.X, pad:GetAttribute("Boost") or 70, v.Z)
			pad.Transparency = 0.6
			TweenService:Create(pad, TweenInfo.new(0.25), { Transparency = 0.1 }):Play()
			break
		end
	end
end)

-- Dance floor lights ----------------------------------------------------------------------------------------
local tiles = {}
for _, t in CollectionService:GetTagged("DanceTile") do
	table.insert(tiles, t)
end
CollectionService:GetInstanceAddedSignal("DanceTile"):Connect(function(t)
	table.insert(tiles, t)
end)
task.spawn(function()
	while true do
		task.wait(0.12)
		local camera = Workspace.CurrentCamera
		local first = tiles[1]
		if first and first.Parent and camera and (camera.CFrame.Position - first.Position).Magnitude < 220 then
			local t = os.clock()
			local beat = math.floor(t * 2) -- two beats a second
			for _, tile in tiles do
				local phase = tile:GetAttribute("Phase") or 0
				local hue = (beat * 0.13 + phase) % 1
				tile.Color = Color3.fromHSV(hue, 0.75, 1)
			end
		end
	end
end)

-- HUD: timer + emote wheel -------------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "ClubHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 6
gui.Parent = player:WaitForChild("PlayerGui")

local timerLabel = Instance.new("TextLabel")
timerLabel.AnchorPoint = Vector2.new(0.5, 0)
timerLabel.Position = UDim2.new(0.5, 0, 0, 74)
timerLabel.Size = UDim2.fromOffset(260, 54)
timerLabel.BackgroundColor3 = Color3.fromRGB(20, 22, 34)
timerLabel.BackgroundTransparency = 0.2
timerLabel.Font = Enum.Font.GothamBlack
timerLabel.TextColor3 = Color3.new(1, 1, 1)
timerLabel.TextSize = 30
timerLabel.Visible = false
timerLabel.Parent = gui
Instance.new("UICorner", timerLabel).CornerRadius = UDim.new(0, 14)

local timerToken = 0
Remotes.Notify.OnClientEvent:Connect(function(msg)
	if msg.Type ~= "ClubTimer" then
		return
	end
	timerToken += 1
	local token = timerToken
	local icon = msg.Label or "🏁"
	if msg.Running then
		local started = os.clock()
		timerLabel.Visible = true
		task.spawn(function()
			while timerToken == token do
				local t = os.clock() - started
				if msg.Countdown then
					timerLabel.Text = icon .. " " .. math.max(0, math.ceil(msg.Countdown - t))
				else
					timerLabel.Text = string.format("%s %.1f s", icon, t)
				end
				task.wait(0.05)
			end
		end)
	else
		if msg.Fell then
			timerLabel.Text = "Fell! Back to the start 🏁"
		elseif msg.Seconds then
			timerLabel.Text = string.format("%s %.1f s!", icon, msg.Seconds)
		else
			timerLabel.Visible = false
			return
		end
		timerLabel.Visible = true
		task.delay(3, function()
			if timerToken == token then
				timerLabel.Visible = false
			end
		end)
	end
end)

-- Emote wheel: a round button; tapping it fans out the emotes. Hidden during fights.
local wheelButton = Instance.new("TextButton")
wheelButton.Name = "EmoteButton"
wheelButton.AnchorPoint = Vector2.new(0, 0.5)
wheelButton.Position = UDim2.new(0, 14, 0.45, 0) -- left side: the fight buttons live on the right
wheelButton.Size = UDim2.fromOffset(58, 58)
wheelButton.BackgroundColor3 = Color3.fromRGB(255, 200, 60)
wheelButton.Text = "😀"
wheelButton.TextSize = 32
wheelButton.Font = Enum.Font.GothamBlack
wheelButton.AutoButtonColor = true
wheelButton.Parent = gui
Instance.new("UICorner", wheelButton).CornerRadius = UDim.new(1, 0)
local ring = Instance.new("UIStroke")
ring.Thickness = 3
ring.Color = Color3.new(1, 1, 1)
ring.Parent = wheelButton

local wheel = Instance.new("Frame")
wheel.Name = "EmoteWheel"
wheel.AnchorPoint = Vector2.new(0.5, 0.5)
wheel.BackgroundTransparency = 1
wheel.Size = UDim2.fromOffset(10, 10)
wheel.Visible = false
wheel.Parent = gui

local open = false
local function setOpen(value)
	open = value
	wheel.Visible = value
end
local lastEmote = 0
local starTier = 0 -- your Star Road level (emotes unlock by level)
local emoteButtons = {}
local function refreshEmotes()
	for _, entry in emoteButtons do
		local unlocked = Config.EmoteUnlocked(entry.Emote.Key, starTier)
		entry.Button.Text = unlocked and (entry.Emote.Icon .. "\n" .. entry.Emote.Name) or ("🔒\nLv " .. entry.Emote.Level)
		entry.Button.BackgroundColor3 = unlocked and Color3.fromRGB(30, 34, 52) or Color3.fromRGB(60, 60, 70)
		entry.Button.TextTransparency = unlocked and 0 or 0.25
	end
end
Remotes.State.OnClientEvent:Connect(function(state)
	if state and state.StarTier then
		starTier = state.StarTier
		refreshEmotes()
	end
end)
for i, emote in Config.Emotes do
	local a = math.rad(90 - (i - 1) * (180 / (#Config.Emotes - 1))) -- a half circle opening to the right
	local b = Instance.new("TextButton")
	b.Name = emote.Key
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = UDim2.fromOffset(math.cos(a) * 110, -math.sin(a) * 110)
	b.Size = UDim2.fromOffset(74, 74)
	b.BackgroundColor3 = Color3.fromRGB(30, 34, 52)
	b.BackgroundTransparency = 0.1
	b.Text = emote.Icon .. "\n" .. emote.Name
	b.TextColor3 = Color3.new(1, 1, 1)
	b.TextSize = 17
	b.Font = Enum.Font.GothamBlack
	b.Parent = wheel
	Instance.new("UICorner", b).CornerRadius = UDim.new(1, 0)
	local s = Instance.new("UIStroke")
	s.Color = Color3.fromRGB(255, 200, 60)
	s.Thickness = 2
	s.Parent = b
	table.insert(emoteButtons, { Button = b, Emote = emote })
	b.Activated:Connect(function()
		setOpen(false)
		if not Config.EmoteUnlocked(emote.Key, starTier) then
			return -- locked: the button says which level unlocks it
		end
		if os.clock() - lastEmote > 1.2 and not busy() then
			lastEmote = os.clock()
			Remotes.Emote:FireServer(emote.Key)
		end
	end)
end

refreshEmotes()

local function placeWheel()
	local abs = wheelButton.AbsolutePosition
	local size = wheelButton.AbsoluteSize
	wheel.Position = UDim2.fromOffset(abs.X + size.X / 2, abs.Y + size.Y / 2)
end
wheelButton.Activated:Connect(function()
	if busy() then
		return
	end
	placeWheel()
	setOpen(not open)
end)
UserInputService.InputBegan:Connect(function(input, processed)
	if processed or input.KeyCode ~= Enum.KeyCode.G or busy() then
		return
	end
	placeWheel()
	setOpen(not open)
end)
RunService.Heartbeat:Connect(function()
	-- The round button is gone (MENU > Emotes opens the wheel), so the screen stays clear.
	if wheelButton.Visible then
		wheelButton.Visible = false
	end
	if busy() and open then
		setOpen(false)
	end
end)
player:GetAttributeChangedSignal("OpenEmotes"):Connect(function()
	if busy() then
		return
	end
	wheel.Position = UDim2.fromScale(0.42, 0.55)
	setOpen(true)
	local mine = player:GetAttribute("OpenEmotes")
	task.delay(8, function()
		if player:GetAttribute("OpenEmotes") == mine then
			setOpen(false)
		end
	end)
end)
-- Opening any MENU panel folds the emote wheel away (no stacked screens on phones).
player:GetAttributeChangedSignal("PanelOpen"):Connect(function()
	if player:GetAttribute("PanelOpen") then
		setOpen(false)
	end
end)

-- Photo booth: frame a nice shot, count down, flash, and offer to save it (Roblox's own capture prompt).
local shooting = false
Remotes.Notify.OnClientEvent:Connect(function(msg)
	if msg.Type ~= "PhotoBooth" or shooting then
		return
	end
	shooting = true
	local camera = Workspace.CurrentCamera
	local hidden = {}
	for _, g in player.PlayerGui:GetChildren() do
		if g:IsA("ScreenGui") and g.Enabled then
			g.Enabled = false
			table.insert(hidden, g)
		end
	end
	local coreOk = pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.All, false)
	local shotGui = Instance.new("ScreenGui")
	shotGui.IgnoreGuiInset = true
	shotGui.DisplayOrder = 50
	shotGui.Parent = player.PlayerGui
	local count = Instance.new("TextLabel")
	count.Size = UDim2.fromScale(1, 1)
	count.BackgroundTransparency = 1
	count.Font = Enum.Font.GothamBlack
	count.TextColor3 = Color3.new(1, 1, 1)
	count.TextStrokeTransparency = 0
	count.TextSize = 120
	count.Parent = shotGui
	local previousType = camera.CameraType
	camera.CameraType = Enum.CameraType.Scriptable
	local bind = "PhotoBoothCam"
	RunService:BindToRenderStep(bind, Enum.RenderPriority.Camera.Value + 1, function()
		camera.CFrame = CFrame.lookAt(msg.Camera, msg.Spot)
	end)
	for n = 3, 1, -1 do
		count.Text = tostring(n)
		if n == 1 then
			Remotes.Emote:FireServer("EmoteCheer") -- a free emote (Flex unlocks at level 6)
		end
		task.wait(0.8)
	end
	count.Text = ""
	task.wait(0.5) -- mid-pose
	local CaptureService = game:GetService("CaptureService")
	pcall(CaptureService.CaptureScreenshot, CaptureService, function(contentId)
		pcall(CaptureService.PromptSaveCapturesToGallery, CaptureService, { contentId }, function() end)
	end)
	local flash = Instance.new("Frame")
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = Color3.new(1, 1, 1)
	flash.Parent = shotGui
	TweenService:Create(flash, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
	count.Text = "📸"
	task.wait(1.2)
	RunService:UnbindFromRenderStep(bind)
	camera.CameraType = previousType == Enum.CameraType.Scriptable and Enum.CameraType.Custom or previousType
	shotGui:Destroy()
	for _, g in hidden do
		if g.Parent then
			g.Enabled = true
		end
	end
	if coreOk then
		pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.All, true)
	end
	shooting = false
end)

-- Block list: send Roblox's own block list to the server so blocked players' challenges never arrive.
task.spawn(function()
	for _ = 1, 10 do
		local ok, ids = pcall(StarterGui.GetCore, StarterGui, "GetBlockedUserIds")
		if ok and type(ids) == "table" then
			Remotes.Block:FireServer("Sync", ids)
			break
		end
		task.wait(2)
	end
	local ok, blockedEvent = pcall(StarterGui.GetCore, StarterGui, "PlayerBlockedEvent")
	if ok and blockedEvent then
		blockedEvent.Event:Connect(function(other)
			Remotes.Block:FireServer("Add", other.UserId)
		end)
	end
	local ok2, unblockedEvent = pcall(StarterGui.GetCore, StarterGui, "PlayerUnblockedEvent")
	if ok2 and unblockedEvent then
		unblockedEvent.Event:Connect(function(other)
			Remotes.Block:FireServer("Remove", other.UserId)
		end)
	end
end)

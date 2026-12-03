-- Showcase lobby (the screen you see when you join and after every match): your fighter stands on a
-- glowing stage with your party beside you, big menu buttons on the left, the mode picker and a huge
-- PLAY button bottom-right, and EXPLORE to walk around the 3D lobby. Our own stage and art.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local player = Players.LocalPlayer
local camera = Workspace.CurrentCamera

local GOLD = Color3.fromRGB(255, 205, 70)
local BG = Color3.fromRGB(16, 17, 24)
local STAGE = Vector3.new(0, 900, 1600) -- far away from everything else (only this client builds it)

local state = nil
local inMatch = false
local queued = false
local active = false
local exploring = false -- chose EXPLORE: stay out until the next match ends
local partyNames = {}
local MODES = {
	{ Key = "FFA", Name = "Quick Match", Icon = "💥" },
	{ Key = "Raid", Name = "Boss Raid", Icon = "👹" },
	{ Key = "Chaos", Name = "Chaos FFA", Icon = "🌪️" },
	{ Key = "KotH", Name = "King of the Hill", Icon = "👑" },
	{ Key = "Duo", Name = "2v2 Teams", Icon = "👥" },
	{ Key = "Tag", Name = "Tag Team", Icon = "🤝" },
	{ Key = "Ranked", Name = "Ranked 1v1", Icon = "🏆" },
}
local modeIndex = 1

-- The stage (local parts) --------------------------------------------------------------------------
local stage = Instance.new("Model")
stage.Name = "ShowcaseStage"
local function part(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	for k, v in props do
		p[k] = v
	end
	p.Parent = stage
	return p
end
-- Floor, a curved backdrop wall, light strips and three pedestals (you in the middle, party at the sides).
part({ Size = Vector3.new(120, 1, 80), CFrame = CFrame.new(STAGE + Vector3.new(0, -0.5, -10)), Color = Color3.fromRGB(28, 24, 48) })
for i = -7, 7 do
	local a = math.rad(i * 9)
	local r = 46
	local pos = STAGE + Vector3.new(math.sin(a) * r, 22, -math.cos(a) * r + 6)
	part({ Size = Vector3.new(7.4, 46, 1), CFrame = CFrame.lookAt(pos, STAGE + Vector3.new(0, 22, 6)), Color = Color3.fromRGB(70, 40, 140):Lerp(Color3.fromRGB(30, 120, 200), (i + 7) / 14) })
	if i % 2 == 0 then
		part({ Size = Vector3.new(0.6, 40, 0.4), CFrame = CFrame.lookAt(pos, STAGE + Vector3.new(0, 22, 6)) * CFrame.new(0, 0, -0.6), Color = Color3.fromRGB(120, 230, 255), Material = Enum.Material.Neon })
	end
end
local pedestals = {}
for i, x in { 0, -7, 7, -13, 13 } do
	local base = STAGE + Vector3.new(x, 0, i == 1 and 0 or 3)
	part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.2, i == 1 and 9 or 7, i == 1 and 9 or 7), CFrame = CFrame.new(base + Vector3.new(0, 0.6, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(40, 36, 70) })
	local ring = part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.15, i == 1 and 9.4 or 7.4, i == 1 and 9.4 or 7.4), CFrame = CFrame.new(base + Vector3.new(0, 1.1, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = i == 1 and GOLD or Color3.fromRGB(120, 230, 255), Material = Enum.Material.Neon, Transparency = 0.6 })
	pedestals[i] = { Base = base + Vector3.new(0, 1.25, 0), Ring = ring }
end
local spot = part({ Size = Vector3.new(1, 1, 1), Transparency = 1, CFrame = CFrame.lookAt(STAGE + Vector3.new(0, 18, 14), STAGE) })
local light = Instance.new("SpotLight")
light.Brightness = 2
light.Range = 40
light.Angle = 50
light.Color = Color3.fromRGB(255, 240, 220)
light.Face = Enum.NormalId.Front
light.Parent = spot

-- Fighters on the pedestals: local copies of real characters, posed by the normal animation code.
local copies = {}
local function clearCopies()
	for _, m in copies do
		m:Destroy()
	end
	table.clear(copies)
end
local function copyOf(character, slot)
	if not character or not character:FindFirstChild("HumanoidRootPart") then
		return
	end
	character.Archivable = true
	local ok, clone = pcall(function()
		return character:Clone()
	end)
	if not ok or not clone then
		return
	end
	for _, d in clone:GetDescendants() do
		if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("BillboardGui") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	local root = clone:FindFirstChild("HumanoidRootPart")
	root.Anchored = true
	local humanoid = clone:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
	local p = pedestals[slot].Base
	local height = humanoid and humanoid.HipHeight + root.Size.Y / 2 or 3
	clone:PivotTo(CFrame.lookAt(p + Vector3.new(0, height, 0), p + Vector3.new(0, height, 20)))
	clone:SetAttribute("Fighting", true) -- guard stance and breathing from the animation code
	CollectionService:AddTag(clone, "Fighter")
	CollectionService:AddTag(clone, "NpcFighter")
	clone.Parent = stage
	table.insert(copies, clone)
end
local function refreshCopies()
	clearCopies()
	copyOf(player.Character, 1)
	local slot = 2
	for _, name in partyNames do
		for _, other in Players:GetPlayers() do
			if other ~= player and other.DisplayName == name and slot <= #pedestals then
				copyOf(other.Character, slot)
				slot += 1
			end
		end
	end
end

-- The screen -------------------------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "ShowcaseUI"
gui.ResetOnSpawn = false
gui.DisplayOrder = 2
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")
local uiScale = Instance.new("UIScale")
uiScale.Parent = gui

local function corner(inst, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = inst
end
local function bigButton(textValue, color, size, position, anchor)
	local b = Instance.new("TextButton")
	b.Size = size
	b.Position = position
	b.AnchorPoint = anchor or Vector2.zero
	b.BackgroundColor3 = color
	b.Text = textValue
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamBlack
	b.TextSize = 22
	b.TextXAlignment = Enum.TextXAlignment.Left
	b.Parent = gui
	corner(b, 12)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 14)
	pad.Parent = b
	local s = Instance.new("UIStroke")
	s.Color = Color3.new(1, 1, 1)
	s.Transparency = 0.6
	s.Thickness = 2
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = b
	return b
end

-- Left column: big menu buttons.
-- One big MENU button (everything else lives inside it): a clear screen on phones too.
local menuItems = {
	{ "📋  MENU", "Menu" },
}
local menuButtons = {}
for i, item in menuItems do
	local b = bigButton(item[1], Color3.fromRGB(60, 70, 110), UDim2.fromOffset(200, 64), UDim2.fromOffset(14, 62 + (i - 1) * 70))
	b.TextSize = 26
	b.BackgroundTransparency = 0.15
	b.Activated:Connect(function()
		if item[2] == "Spin" then
			player:SetAttribute("OpenSpin", os.clock())
			return
		end
		local bridge = player.PlayerGui:FindFirstChild("MixUI") and player.PlayerGui.MixUI:FindFirstChild("OpenPanelBridge")
		if bridge then
			bridge:Fire(item[2])
		end
	end)
	table.insert(menuButtons, b)
end

-- Bottom-right: the mode picker and a huge PLAY button.
local modeButton = bigButton("", Color3.fromRGB(40, 44, 70), UDim2.fromOffset(330, 56), UDim2.new(1, -20, 1, -112), Vector2.new(1, 1))
local playButton = bigButton("▶  PLAY", GOLD, UDim2.fromOffset(330, 84), UDim2.new(1, -20, 1, -20), Vector2.new(1, 1))
playButton.TextColor3 = Color3.fromRGB(40, 25, 0)
playButton.TextSize = 40
playButton.TextXAlignment = Enum.TextXAlignment.Center
local exploreButton = bigButton("🚶  EXPLORE LOBBY", Color3.fromRGB(60, 140, 90), UDim2.fromOffset(250, 56), UDim2.new(0, 14, 1, -20), Vector2.new(0, 1))
local inviteButton = bigButton("👥  PLAY WITH A FRIEND", Color3.fromRGB(70, 200, 120), UDim2.fromOffset(330, 60), UDim2.new(1, -20, 1, -178), Vector2.new(1, 1))
inviteButton.TextSize = 21
local nameplate = Instance.new("TextLabel")
nameplate.AnchorPoint = Vector2.new(0.5, 1)
nameplate.Position = UDim2.new(0.5, 0, 1, -24)
nameplate.Size = UDim2.fromOffset(460, 60)
nameplate.BackgroundColor3 = BG
nameplate.BackgroundTransparency = 0.2
nameplate.TextColor3 = Color3.new(1, 1, 1)
nameplate.Font = Enum.Font.GothamBlack
nameplate.TextSize = 22
nameplate.RichText = true
nameplate.Parent = gui
corner(nameplate, 14)

local function refreshMode()
	local m = MODES[modeIndex]
	local featured = state and state.Featured == m.Key
	modeButton.Text = m.Icon .. "  " .. m.Name .. (featured and "  ⭐+25%" or "") .. "   >"
end
local function refreshNameplate()
	local tier = state and state.StarTier or 0
	local char = state and Config.Characters[state.Character]
	nameplate.Text = player.DisplayName .. "\n<font size='17' color='#FFD23C'>⭐ Level " .. tier .. (char and ("  ·  " .. char.Icon .. " " .. char.Name) or "") .. "</font>"
end

-- Enter / leave -------------------------------------------------------------------------------------
local orbit = nil
local function leave()
	if not active then
		return
	end
	active = false
	gui.Enabled = false
	player:SetAttribute("Showcase", false)
	if orbit then
		orbit:Disconnect()
		orbit = nil
	end
	stage.Parent = nil
	clearCopies()
	camera.CameraType = Enum.CameraType.Custom
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		camera.CameraSubject = humanoid
	end
end
local function enter()
	if active then
		return
	end
	active = true
	stage.Parent = Workspace
	refreshCopies()
	refreshMode()
	refreshNameplate()
	gui.Enabled = true
	player:SetAttribute("Showcase", true)
	Remotes.Track:FireServer("PlayView", "Showcase")
	camera.CameraType = Enum.CameraType.Scriptable
	local t0 = os.clock()
	orbit = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		local sway = math.sin(t * 0.35) * 2.2
		camera.CFrame = CFrame.lookAt(STAGE + Vector3.new(sway, 5.2, 14), STAGE + Vector3.new(0, 4.4, 0))
		camera.FieldOfView = 50
		for i, p in pedestals do
			p.Ring.Transparency = 0.6 + 0.15 * math.sin(t * 2 + i)
		end
	end)
	-- Fit the buttons on small screens.
	uiScale.Scale = math.clamp(camera.ViewportSize.Y / 720, 0.6, 1)
end

-- The whole lobby is the place to be: you join (and come back from matches) walking around it, with
-- the normal lobby buttons (big PLAY at the bottom). The stage screen stays here, switched off.
local USE_STAGE = false
local function canShow()
	return USE_STAGE
		and not inMatch
		and not queued
		and not exploring
		and state ~= nil
		and state.TutorialDone == true
		and not player:GetAttribute("IntroPlaying")
		and not player:GetAttribute("Loading")
		and player.Character ~= nil
end
local function update()
	if canShow() then
		enter()
	else
		leave()
	end
	-- A menu panel is open: hide the showcase buttons so they never cover it.
	local panelOpen = player:GetAttribute("PanelOpen") == true
	for _, b in menuButtons do
		b.Visible = not panelOpen
	end
	for _, b in { modeButton, playButton, exploreButton, inviteButton, nameplate } do
		b.Visible = not panelOpen
	end
end

playButton.Activated:Connect(function()
	local m = MODES[modeIndex]
	Remotes.Track:FireServer("PlayClick", "Showcase " .. m.Key)
	queued = true
	leave()
	Remotes.Queue:FireServer(m.Key)
end)
modeButton.Activated:Connect(function()
	modeIndex = modeIndex % #MODES + 1
	refreshMode()
end)
exploreButton.Activated:Connect(function()
	exploring = true
	leave()
end)
inviteButton.Activated:Connect(function()
	Remotes.Track:FireServer("PlayClick", "Showcase friend")
	local bridge = player.PlayerGui:FindFirstChild("MixUI") and player.PlayerGui.MixUI:FindFirstChild("OpenPanelBridge")
	if bridge then
		bridge:Fire("Friends")
	end
end)

local lookKey = nil
Remotes.State.OnClientEvent:Connect(function(s)
	state = s
	-- New fighter / skin / trail: refresh your copy on the stage (after the new look is applied).
	local key = tostring(s.Character) .. "|" .. tostring(s.Skin and s.Skin[s.Character]) .. "|" .. tostring(s.Trail)
	if active and lookKey and key ~= lookKey then
		task.delay(1.5, function()
			if active then
				refreshCopies()
			end
		end)
	end
	lookKey = key
	if active then
		refreshMode()
		refreshNameplate()
	end
	update()
end)
Remotes.Match.OnClientEvent:Connect(function(payload)
	local was = inMatch
	inMatch = payload.Phase ~= "None"
	if was and not inMatch then
		-- Back from a match: show the stage again once the results have had their moment.
		exploring = false
		task.delay(7, update)
	else
		update()
	end
end)
Remotes.Notify.OnClientEvent:Connect(function(msg)
	if msg.Type == "Queue" then
		queued = msg.Mode ~= nil
		update()
	elseif msg.Type == "Party" then
		partyNames = msg.Members or {}
		-- In a party? Tag Team (made for two friends) is picked for you; you can still change it.
		for i, m in MODES do
			if m.Key == (#partyNames >= 2 and "Tag" or "FFA") then
				modeIndex = i
			end
		end
		refreshMode()
		if active then
			refreshCopies()
		end
	end
end)
for _, attr in { "IntroPlaying", "Loading", "PanelOpen" } do
	player:GetAttributeChangedSignal(attr):Connect(update)
end
player.CharacterAdded:Connect(function()
	task.wait(1)
	if active then
		refreshCopies()
	end
	update()
end)

-- The whole UI, big and touch-first: top bar (Stars, level, wins), next-goal card, run bar in towers,
-- MENU (Towers, Shop, Quests, Daily, Buddies), hints, toasts, celebrations, finish card and invites.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Goals = require(ReplicatedStorage.Shared.Goals)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SafeArea = require(ReplicatedStorage.Shared.SafeArea)

local player = Players.LocalPlayer

local BG = Color3.fromRGB(30, 26, 52)
local CARD = Color3.fromRGB(52, 46, 86)
local GOLD = Color3.fromRGB(255, 210, 70)
local GREEN = Color3.fromRGB(70, 200, 110)
local PINK = Color3.fromRGB(255, 120, 190)
local BLUE = Color3.fromRGB(80, 160, 255)
local RED = Color3.fromRGB(235, 70, 90)
local GRAY = Color3.fromRGB(110, 105, 140)
local WHITE = Color3.new(1, 1, 1)
local FONT = Enum.Font.FredokaOne

local state = nil
local run = nil -- { Tower, Checkpoint, Stages, Start } while in a tower
local team = {}

pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false) -- our own big UI instead of the tiny list
end)

-- Helpers ---------------------------------------------------------------------------------------------------
local function new(class, props, kids)
	local inst = Instance.new(class)
	local parent = props.Parent
	props.Parent = nil
	for k, v in props do
		inst[k] = v
	end
	for _, kid in kids or {} do
		kid.Parent = inst
	end
	inst.Parent = parent
	return inst
end
local function corner(r)
	return new("UICorner", { CornerRadius = UDim.new(0, r or 14) })
end
local function stroke(color, t)
	return new("UIStroke", { Color = color, Thickness = t or 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end
local function label(props)
	props.BackgroundTransparency = props.BackgroundTransparency or 1
	props.Font = props.Font or FONT
	props.TextColor3 = props.TextColor3 or WHITE
	props.TextSize = props.TextSize or 20
	return new("TextLabel", props)
end
local function button(text, color, size, parent, props)
	local b = new("TextButton", { Text = text, Font = FONT, TextSize = 22, TextColor3 = WHITE, BackgroundColor3 = color, Size = size, AutoButtonColor = true, Parent = parent }, { corner(14), stroke(color:Lerp(Color3.new(0, 0, 0), 0.35), 3) })
	for k, v in props or {} do
		b[k] = v
	end
	return b
end
local function sound(id, speed, volume)
	local s = new("Sound", { SoundId = id or "rbxasset://sounds/electronicpingshort.wav", PlaybackSpeed = speed or 1, Volume = volume or 0.5, Parent = SoundService })
	s:Play()
	task.delay(3, function()
		s:Destroy()
	end)
end
local function clear(frame)
	for _, child in frame:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end
local function invoke(remote, ...)
	local args = table.pack(...)
	task.spawn(function()
		pcall(function()
			remote:InvokeServer(table.unpack(args, 1, args.n))
		end)
	end)
end

local screen = new("ScreenGui", { Name = "BBUI", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = player:WaitForChild("PlayerGui") })
-- The screen fills edge to edge; buttons and text live in `gui`, which starts just under Roblox's top bar
-- (so nothing hides under Roblox's menu/chat buttons). Your stars move up INTO the top bar row (below).
local uiScale = new("UIScale", { Parent = screen })
local gui = SafeArea.Hud(screen, uiScale)
local function fit()
	local vp = Workspace.CurrentCamera.ViewportSize
	uiScale.Scale = math.clamp(math.min(vp.X / 1100, vp.Y / 650), 0.62, 1.15)
end
fit()
Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)

-- Top bar -------------------------------------------------------------------------------------------------------
local top = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(0, 50), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, Parent = gui }, {
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
})
local function pill(order, width, color)
	local f = new("Frame", { Size = UDim2.fromOffset(width, 50), BackgroundColor3 = BG, BackgroundTransparency = 0.1, LayoutOrder = order, Parent = top }, { corner(25), stroke(color, 3) })
	local t = label({ Size = UDim2.new(1, -16, 1, 0), Position = UDim2.fromOffset(8, 0), TextSize = 26, Text = "", Parent = f })
	return f, t
end
local _, starsText = pill(1, 170, GOLD)
local levelFrame, levelText = pill(2, 190, PINK)
local levelBar = new("Frame", { Size = UDim2.fromOffset(0, 6), Position = UDim2.new(0, 16, 1, -10), BackgroundColor3 = PINK, BorderSizePixel = 0, Parent = levelFrame }, { corner(3) })
local winsFrame, winsText = pill(3, 140, BLUE)
SafeArea.Topbar(screen, top) -- stars sit in Roblox's top bar row, between its buttons
-- A clear screen: only your stars stay up top. Level and wins are on the MENU "Me" tile.
levelFrame.Visible = false
winsFrame.Visible = false

-- Toast + feed ---------------------------------------------------------------------------------------------------
local toastLabel = label({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 74), Size = UDim2.fromOffset(640, 48), BackgroundColor3 = BG, BackgroundTransparency = 1, TextTransparency = 1, TextSize = 22, TextWrapped = true, ZIndex = 40, Parent = gui })
corner(14).Parent = toastLabel
local toastToken = 0
local function toast(text, color)
	toastToken += 1
	local token = toastToken
	toastLabel.Text = text
	toastLabel.TextColor3 = color or WHITE
	toastLabel.TextTransparency = 0
	toastLabel.BackgroundTransparency = 0.1
	task.delay(3.5, function()
		if toastToken == token then
			TweenService:Create(toastLabel, TweenInfo.new(0.3), { TextTransparency = 1, BackgroundTransparency = 1 }):Play()
		end
	end)
end
local feed = new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 12, 1, -120), Size = UDim2.fromOffset(420, 120), BackgroundTransparency = 1, Parent = gui }, {
	new("UIListLayout", { VerticalAlignment = Enum.VerticalAlignment.Bottom, SortOrder = Enum.SortOrder.LayoutOrder }),
})
local feedCount = 0
local function feedLine(text)
	feedCount += 1
	local l = label({ Size = UDim2.new(1, 0, 0, 26), Text = text, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left, TextStrokeTransparency = 0.3, LayoutOrder = feedCount, Parent = feed })
	task.delay(8, function()
		l:Destroy()
	end)
end

-- Next-goal card (lobby) and run bar (towers) --------------------------------------------------------------------
local GOAL_WIDE = UDim2.fromOffset(380, 60)
local GOAL_SMALL = UDim2.fromOffset(64, 60)
local goalCard = new("Frame", { Position = UDim2.fromOffset(194, 12), Size = GOAL_WIDE, ClipsDescendants = true, BackgroundColor3 = BG, BackgroundTransparency = 0.08, Visible = false, Parent = gui }, { corner(16), stroke(GOLD, 3) })
local goalIcon = label({ Size = UDim2.fromOffset(52, 52), Position = UDim2.fromOffset(6, 4), Text = "", TextSize = 34, Parent = goalCard })
local goalText = label({ Size = UDim2.new(1, -150, 0, 30), Position = UDim2.fromOffset(62, 4), Text = "", TextSize = 21, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Parent = goalCard })
local goalBack = new("Frame", { Size = UDim2.new(1, -150, 0, 14), Position = UDim2.fromOffset(62, 38), BackgroundColor3 = Color3.fromRGB(70, 64, 110), BorderSizePixel = 0, Parent = goalCard }, { corner(7) })
local goalFill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GOLD, BorderSizePixel = 0, Parent = goalBack }, { corner(7) })
local goalCount = label({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 30), Size = UDim2.fromOffset(80, 24), Text = "", TextSize = 18, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Right, Parent = goalCard })
local goalToken = 0
local goalShown = nil
local goalCollapsed = false
local function collapseGoal(value)
	goalCollapsed = value
	goalText.Visible = not value
	goalBack.Visible = not value
	goalCount.Visible = not value
	TweenService:Create(goalCard, TweenInfo.new(0.25), { Size = value and GOAL_SMALL or GOAL_WIDE }):Play()
end
local function showGoalForAWhile()
	goalToken += 1
	local mine = goalToken
	collapseGoal(false)
	task.delay(4, function()
		if goalToken == mine then
			collapseGoal(true)
		end
	end)
end
local goalTap = new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 5, Parent = goalCard })
goalTap.Activated:Connect(function()
	if goalCollapsed then
		showGoalForAWhile()
	else
		goalToken += 1
		collapseGoal(true)
	end
end)

local runBar = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(560, 60), BackgroundColor3 = BG, BackgroundTransparency = 0.08, Visible = false, Parent = gui }, { corner(16), stroke(GREEN, 3) })
local runText = label({ Size = UDim2.new(1, -130, 0, 30), Position = UDim2.fromOffset(14, 4), Text = "", TextSize = 21, TextXAlignment = Enum.TextXAlignment.Left, Parent = runBar })
local runTime = label({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 4), Size = UDim2.fromOffset(110, 30), Text = "", TextSize = 22, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Right, Parent = runBar })
local runBack = new("Frame", { Size = UDim2.new(1, -28, 0, 14), Position = UDim2.fromOffset(14, 38), BackgroundColor3 = Color3.fromRGB(70, 64, 110), BorderSizePixel = 0, Parent = runBar }, { corner(7) })
local runFill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GREEN, BorderSizePixel = 0, Parent = runBack }, { corner(7) })

-- Hint card (big, bottom middle) -------------------------------------------------------------------------------------
local hint = label({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -30), Size = UDim2.fromOffset(640, 130), BackgroundColor3 = Color3.fromRGB(255, 250, 230), BackgroundTransparency = 0.05, TextColor3 = Color3.fromRGB(60, 40, 90), TextSize = 18, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Bottom, Visible = false, Parent = gui })
-- The picture is the main message (most players can't read yet); the small words are for grown-ups.
local hintPicture = label({ Size = UDim2.new(1, 0, 0, 86), Position = UDim2.fromOffset(0, 4), Text = "", TextSize = 64, Parent = hint })
new("UIPadding", { PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), Parent = hint })
corner(18).Parent = hint
stroke(GOLD, 4).Parent = hint
local hintToken = 0
local function showHint(text, seconds, picture)
	hintToken += 1
	local token = hintToken
	hint.Text = text
	hintPicture.Text = picture or "💡"
	hint.Visible = true
	hint.Size = UDim2.fromOffset(600, 120)
	TweenService:Create(hint, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(640, 130) }):Play()
	sound("rbxasset://sounds/electronicpingshort.wav", 1.6, 0.4)
	task.delay(seconds or 7, function()
		if hintToken == token then
			hint.Visible = false
		end
	end)
end

-- Panels --------------------------------------------------------------------------------------------------------------
local panels = {}
local openName = nil
local function closePanels()
	for _, p in panels do
		p.Frame.Visible = false
	end
	openName = nil
end
local function openPanel(name)
	local p = panels[name]
	if not p then
		return
	end
	closePanels()
	p.Frame.Visible = true
	openName = name
	if p.Refresh and state then
		p.Refresh()
	end
	sound(nil, 1.2, 0.3)
end
local function makePanel(name, title, color)
	local frame = new("Frame", { Name = name, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.55), Size = UDim2.fromScale(0.92, 0.8), BackgroundColor3 = BG, Visible = false, ZIndex = 20, Parent = gui }, {
		corner(22),
		stroke(color, 4),
		new("UISizeConstraint", { MaxSize = Vector2.new(980, 600) }),
	})
	label({ Size = UDim2.new(1, -90, 0, 54), Position = UDim2.fromOffset(20, 8), Text = title, TextSize = 36, TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 21, Parent = frame })
	local x = button("X", RED, UDim2.fromOffset(56, 56), frame, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 10), TextSize = 28, ZIndex = 22 })
	x.Activated:Connect(closePanels)
	local body = new("ScrollingFrame", { Position = UDim2.fromOffset(16, 70), Size = UDim2.new(1, -32, 1, -84), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 10, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 21, Parent = frame })
	local p = { Frame = frame, Body = body }
	panels[name] = p
	return p
end
local function grid(body, w, h)
	return new("UIGridLayout", { CellSize = UDim2.fromOffset(w, h), CellPadding = UDim2.fromOffset(12, 12), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = body })
end
local function card(parent, order, color)
	return new("Frame", { BackgroundColor3 = CARD, LayoutOrder = order, ZIndex = 22, Parent = parent }, { corner(16), stroke(color or GRAY, 2) })
end

-- Towers panel
do
	local p = makePanel("Towers", "🗼 TOWERS", GREEN)
	grid(p.Body, 210, 300)
	p.Refresh = function()
		clear(p.Body)
		for i, key in { "Training", "Candy", "Space", "Jungle" } do
			local def = Config.Towers[key]
			local unlocked = (state.Wins or 0) >= def.Wins
			local c = card(p.Body, i, def.Accent)
			label({ Size = UDim2.new(1, 0, 0, 90), Position = UDim2.fromOffset(0, 10), Text = def.Icon, TextSize = 70, ZIndex = 23, Parent = c })
			label({ Size = UDim2.new(1, -16, 0, 34), Position = UDim2.fromOffset(8, 104), Text = def.Name, TextSize = 24, TextScaled = true, ZIndex = 23, Parent = c })
			local info = def.Training and "30-second lesson" or (#def.Stages .. " stages · 🏆 " .. ((state.TowerWins or {})[key] or 0))
			if not unlocked then
				info = "🔒 Needs " .. def.Wins .. " wins (" .. (state.Wins or 0) .. "/" .. def.Wins .. ")"
			end
			label({ Size = UDim2.new(1, -16, 0, 60), Position = UDim2.fromOffset(8, 142), Text = info, TextSize = 18, TextWrapped = true, TextColor3 = unlocked and Color3.fromRGB(220, 220, 240) or GOLD, ZIndex = 23, Parent = c })
			local go = button(unlocked and "GO ▶" or "🔒", unlocked and GREEN or GRAY, UDim2.new(1, -24, 0, 60), c, { Position = UDim2.new(0, 12, 1, -72), TextSize = 26, ZIndex = 23 })
			go.Activated:Connect(function()
				if unlocked then
					closePanels()
					Remotes.Travel:FireServer(key)
				end
			end)
		end
	end
end

-- Shop panel (Stars only; passes are a separate row with their real Robux price)
do
	local p = makePanel("Shop", "🛍️ SHOP", PINK)
	local tab = "Trail"
	local tabs = new("Frame", { Size = UDim2.new(1, 0, 0, 58), BackgroundTransparency = 1, ZIndex = 22, Parent = p.Body }, {
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), HorizontalAlignment = Enum.HorizontalAlignment.Center }),
	})
	local items = new("Frame", { Position = UDim2.fromOffset(0, 70), Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, ZIndex = 22, Parent = p.Body })
	grid(items, 200, 230)
	local lists = { Trail = Config.Trails, Skin = Config.ButtonSkins, Dance = Config.Dances }
	local names = { { "Trail", "✨ Trails" }, { "Skin", "🔘 Buttons" }, { "Dance", "💃 Dances" }, { "Pass", "💖 Passes" } }
	for _, t in names do
		local b = button(t[2], BLUE, UDim2.fromOffset(190, 54), tabs, { ZIndex = 23 })
		b.Activated:Connect(function()
			tab = t[1]
			p.Refresh()
		end)
	end
	p.Refresh = function()
		clear(items)
		if tab == "Pass" then
			local i = 0
			for key, info in Config.GamePasses do
				i += 1
				local owned = state.Passes and state.Passes[key]
				local c = card(items, i, GOLD)
				label({ Size = UDim2.new(1, 0, 0, 60), Position = UDim2.fromOffset(0, 8), Text = info.Icon, TextSize = 46, ZIndex = 23, Parent = c })
				label({ Size = UDim2.new(1, -12, 0, 30), Position = UDim2.fromOffset(6, 70), Text = info.Name, TextSize = 21, ZIndex = 23, Parent = c })
				label({ Size = UDim2.new(1, -12, 0, 60), Position = UDim2.fromOffset(6, 100), Text = info.Desc, TextSize = 14, TextWrapped = true, TextColor3 = Color3.fromRGB(220, 220, 240), ZIndex = 23, Parent = c })
				local b = button(owned and "✅ OWNED" or (info.Id == 0 and "SOON" or ("R$ " .. info.Price)), owned and GRAY or GREEN, UDim2.new(1, -20, 0, 50), c, { Position = UDim2.new(0, 10, 1, -60), ZIndex = 23 })
				b.Activated:Connect(function()
					if not owned and info.Id ~= 0 then
						pcall(MarketplaceService.PromptGamePassPurchase, MarketplaceService, player, info.Id)
					end
				end)
			end
			return
		end
		local list = lists[tab]
		local owned = tab == "Trail" and state.OwnedTrails or (tab == "Skin" and state.OwnedSkins or state.OwnedDances)
		local wearing = state[tab]
		local keys = {}
		for key in list do
			table.insert(keys, key)
		end
		table.sort(keys, function(a, b)
			return list[a].Order < list[b].Order
		end)
		for i, key in keys do
			local item = list[key]
			local has = owned and owned[key]
			local c = card(items, i, item.Color or PINK)
			local swatch = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 14), Size = UDim2.fromOffset(70, 70), BackgroundColor3 = item.Color or PINK, ZIndex = 23, Parent = c }, { corner(35) })
			if tab == "Dance" then
				swatch.BackgroundTransparency = 1
				label({ Size = UDim2.fromScale(1, 1), Text = "💃", TextSize = 50, ZIndex = 24, Parent = swatch })
			elseif item.Color2 then
				new("UIGradient", { Color = ColorSequence.new(item.Color, item.Color2), Parent = swatch })
			end
			label({ Size = UDim2.new(1, -12, 0, 30), Position = UDim2.fromOffset(6, 94), Text = item.Name, TextSize = 21, ZIndex = 23, Parent = c })
			local text, color
			if wearing == key then
				text, color = "✅ WEARING", GRAY
			elseif has then
				text, color = "WEAR", BLUE
			elseif item.Pass then
				text, color = "💖 PASS", GOLD:Lerp(Color3.new(0, 0, 0), 0.2)
			else
				text, color = "⭐ " .. item.Price, (state.Stars >= item.Price) and GREEN or GRAY
			end
			local b = button(text, color, UDim2.new(1, -20, 0, 54), c, { Position = UDim2.new(0, 10, 1, -64), TextSize = 22, ZIndex = 23 })
			b.Activated:Connect(function()
				if wearing == key and tab == "Trail" then
					invoke(Remotes.Equip, "Trail", "None")
				elseif has then
					invoke(Remotes.Equip, tab, key)
				elseif item.Pass then
					tab = "Pass"
					p.Refresh()
				else
					invoke(Remotes.Buy, tab, key)
				end
			end)
		end
	end
end

-- Quests panel (daily + weekly)
do
	local p = makePanel("Quests", "📜 QUESTS", GREEN)
	new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = p.Body })
	p.Refresh = function()
		clear(p.Body)
		local order = 0
		for _, section in { { "Today's quests", state.Quests, Remotes.ClaimQuest }, { "This week (new every Monday)", state.Weekly, Remotes.ClaimWeekly } } do
			order += 1
			label({ Size = UDim2.new(1, -10, 0, 34), Text = section[1], TextSize = 24, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = order, ZIndex = 22, Parent = p.Body })
			for i, q in section[2] or {} do
				order += 1
				local row = card(p.Body, order, q.Progress >= q.Goal and GREEN or GRAY)
				row.Size = UDim2.new(1, -14, 0, 74)
				-- A big picture for the quest, then progress as a bar and numbers (no reading needed).
				label({ Size = UDim2.fromOffset(64, 64), Position = UDim2.fromOffset(6, 5), Text = q.Icon or "📜", TextSize = 46, ZIndex = 23, Parent = row })
				label({ Size = UDim2.new(1, -270, 0, 26), Position = UDim2.fromOffset(78, 4), Text = q.Text, TextSize = 16, TextColor3 = Color3.fromRGB(200, 200, 225), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 23, Parent = row })
				local back = new("Frame", { Size = UDim2.new(1, -370, 0, 16), Position = UDim2.fromOffset(78, 36), BackgroundColor3 = Color3.fromRGB(70, 64, 110), BorderSizePixel = 0, ZIndex = 23, Parent = row }, { corner(8) })
				new("Frame", { Size = UDim2.fromScale(math.clamp(q.Progress / math.max(q.Goal, 1), 0, 1), 1), BackgroundColor3 = GREEN, BorderSizePixel = 0, ZIndex = 24, Parent = back }, { corner(8) })
				label({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -180, 0, 26), Size = UDim2.fromOffset(110, 34), Text = q.Progress .. "/" .. q.Goal .. "  ⭐" .. q.Stars, TextSize = 20, TextColor3 = GOLD, ZIndex = 23, Parent = row })
				local ready = q.Progress >= q.Goal and not q.Claimed
				local b = button(q.Claimed and "✅" or (ready and "🎁 ⭐" or "⏳"), ready and GREEN or GRAY, UDim2.fromOffset(160, 56), row, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), TextSize = 30, ZIndex = 23 })
				local remote = section[3]
				b.Activated:Connect(function()
					if ready then
						invoke(remote, i)
					end
				end)
			end
		end
	end
end

-- Daily reward panel
do
	local p = makePanel("Daily", "📅 DAILY REWARD", GOLD)
	local info = label({ Size = UDim2.new(1, 0, 0, 40), Text = "", TextSize = 22, TextColor3 = GOLD, ZIndex = 22, Parent = p.Body })
	local row = new("Frame", { Position = UDim2.fromOffset(0, 50), Size = UDim2.new(1, 0, 0, 150), BackgroundTransparency = 1, ZIndex = 22, Parent = p.Body }, {
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), HorizontalAlignment = Enum.HorizontalAlignment.Center }),
	})
	local claim = button("CLAIM!", GREEN, UDim2.fromOffset(260, 70), p.Body, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 220), TextSize = 32, ZIndex = 23 })
	claim.Activated:Connect(function()
		if state.CanClaimDaily then
			invoke(Remotes.ClaimDaily)
			closePanels()
		end
	end)
	p.Refresh = function()
		clear(row)
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = row })
		local today = (state.DailyNext - 1) % #Config.Daily + 1
		for i, stars in Config.Daily do
			local c = card(row, i, i == today and GOLD or GRAY)
			c.Size = UDim2.fromOffset(110, 140)
			label({ Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 8), Text = "Day " .. i, TextSize = 20, ZIndex = 23, Parent = c })
			label({ Size = UDim2.new(1, 0, 0, 50), Position = UDim2.fromOffset(0, 40), Text = i == 7 and "🎁" or "⭐", TextSize = 40, ZIndex = 23, Parent = c })
			label({ Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 96), Text = stars .. " Stars", TextSize = 18, TextColor3 = GOLD, ZIndex = 23, Parent = c })
		end
		info.Text = state.CanClaimDaily and ("Day " .. state.DailyNext .. "! Missed a day? Your streak just waits for you.") or "Come back tomorrow for your next reward!"
		claim.Visible = state.CanClaimDaily
	end
end

-- Buddies panel: your team, and everyone in the server (invite / block). No typing anywhere.
local blockedHere = {}
do
	local p = makePanel("Buddies", "👥 BUDDIES", BLUE)
	new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = p.Body })
	p.Refresh = function()
		clear(p.Body)
		label({ Size = UDim2.new(1, -10, 0, 60), Text = #team >= 2 and ("Your team: " .. table.concat(team, ", ")) or "Team up! Invite someone, or stand on the team-up pad together.", TextSize = 22, TextWrapped = true, TextColor3 = GOLD, LayoutOrder = 0, ZIndex = 22, Parent = p.Body })
		if #team >= 2 then
			local leave = button("Leave team", RED, UDim2.fromOffset(220, 50), p.Body, { LayoutOrder = 1, ZIndex = 23 })
			leave.Activated:Connect(function()
				Remotes.Party:FireServer("Leave")
				closePanels()
			end)
		end
		local n = 1
		for _, other in Players:GetPlayers() do
			if other ~= player then
				n += 1
				local row = card(p.Body, n, GRAY)
				row.Size = UDim2.new(1, -14, 0, 66)
				label({ Size = UDim2.new(1, -330, 1, 0), Position = UDim2.fromOffset(16, 0), Text = other.DisplayName, TextSize = 24, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 23, Parent = row })
				local inv = button("👥 Invite", GREEN, UDim2.fromOffset(150, 52), row, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), ZIndex = 23 })
				inv.Activated:Connect(function()
					Remotes.Party:FireServer("Invite", other.UserId)
					inv.Text = "Sent ✓"
					inv.Active = false
				end)
				local blk = button(blockedHere[other.UserId] and "Blocked" or "🚫 Block", GRAY, UDim2.fromOffset(140, 52), row, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -170, 0.5, 0), TextSize = 18, ZIndex = 23 })
				blk.Activated:Connect(function()
					blockedHere[other.UserId] = true
					Remotes.Block:FireServer("Add", other.UserId)
					blk.Text = "Blocked"
				end)
			end
		end
		if n == 1 then
			label({ Size = UDim2.new(1, -10, 0, 60), Text = "Nobody else is here yet. Invite a friend from the Roblox menu!", TextSize = 20, TextWrapped = true, LayoutOrder = 2, ZIndex = 22, Parent = p.Body })
		end
	end
end

-- MENU: a grid of big cards.
do
	local p = makePanel("Menu", "📋 MENU", GOLD)
	grid(p.Body, 200, 170)
	local items = {
		{ "Towers", "🗼", "Towers", GREEN },
		{ "Shop", "🛍️", "Shop", PINK },
		{ "Quests", "📜", "Quests", Color3.fromRGB(120, 200, 90) },
		{ "Daily", "📅", "Daily", GOLD },
		{ "Buddies", "👥", "Buddies", BLUE },
		{ "Emotes", "😀", "Emotes", Color3.fromRGB(120, 150, 255) },
		{ "Sound", "🔊", "Music", Color3.fromRGB(110, 115, 140) },
		{ "Me", "🙂", "Me", Color3.fromRGB(150, 120, 255) },
	}
	local captions = {}
	for i, item in items do
		local b = button("", item[4], UDim2.fromScale(1, 1), p.Body, { LayoutOrder = i, ZIndex = 23 })
		local icon = label({ Size = UDim2.fromScale(1, 0.6), Text = item[2], TextSize = 64, ZIndex = 24, Parent = b })
		captions[item[1]] = { Icon = icon, Text = label({ Size = UDim2.fromScale(1, 0.3), Position = UDim2.fromScale(0, 0.64), Text = item[3], TextSize = 28, ZIndex = 24, Parent = b }) }
		b.Activated:Connect(function()
			if item[1] == "Emotes" then
				closePanels()
				player:SetAttribute("OpenEmotes", os.clock()) -- (Social.client opens the emote list)
			elseif item[1] == "Sound" then
				player:SetAttribute("MusicMuted", player:GetAttribute("MusicMuted") ~= true)
			elseif item[1] == "Me" then
				return -- (just shows your level and wins)
			else
				openPanel(item[1])
			end
		end)
	end
	local function showSound()
		local off = player:GetAttribute("MusicMuted") == true
		captions.Sound.Icon.Text = off and "🔇" or "🔊"
	end
	player:GetAttributeChangedSignal("MusicMuted"):Connect(showSound)
	showSound()
	p.Refresh = function()
		captions.Me.Text.Text = "Lv " .. state.Level .. " · 🏆 " .. state.Wins
	end
end

-- Left side: big MENU and LOBBY buttons.
local menuButton = button("📋 MENU", Color3.fromRGB(90, 80, 160), UDim2.fromOffset(170, 66), gui, { Position = UDim2.fromOffset(12, 10), TextSize = 28 })
local menuDot = new("Frame", { Size = UDim2.fromOffset(22, 22), Position = UDim2.new(1, -14, 0, -6), BackgroundColor3 = RED, Visible = false, Parent = menuButton }, { corner(11), stroke(WHITE, 2) })
menuButton.Activated:Connect(function()
	if openName then
		closePanels()
	else
		openPanel("Menu")
	end
end)
local lobbyButton = button("🏠 LOBBY", Color3.fromRGB(80, 150, 120), UDim2.fromOffset(170, 60), gui, { Position = UDim2.fromOffset(12, 86), TextSize = 24, Visible = false })
lobbyButton.Activated:Connect(function()
	Remotes.Travel:FireServer("Lobby")
end)
local skipButton = button("Skip training ⏭", GRAY, UDim2.fromOffset(170, 54), gui, { Position = UDim2.fromOffset(12, 156), TextSize = 18, Visible = false })
skipButton.Activated:Connect(function()
	Remotes.RequestState:FireServer("SkipTraining")
end)

-- Pop-ups: celebration, finish card, invite -----------------------------------------------------------------------------
local function popup(color, height)
	return new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.48), Size = UDim2.fromOffset(500, height), BackgroundColor3 = BG, Visible = false, ZIndex = 30, Parent = gui }, { corner(22), stroke(color, 4) })
end
local cel = popup(GOLD, 300)
local celIcon = label({ Size = UDim2.new(1, 0, 0, 80), Position = UDim2.fromOffset(0, 10), Text = "", TextSize = 64, ZIndex = 31, Parent = cel })
local celTitle = label({ Size = UDim2.new(1, -20, 0, 46), Position = UDim2.fromOffset(10, 92), Text = "", TextSize = 36, TextColor3 = GOLD, ZIndex = 31, Parent = cel })
local celText = label({ Size = UDim2.new(1, -30, 0, 70), Position = UDim2.fromOffset(15, 140), Text = "", TextSize = 22, TextWrapped = true, ZIndex = 31, Parent = cel })
local celOk = button("YAY!", GREEN, UDim2.fromOffset(200, 60), cel, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), TextSize = 28, ZIndex = 31 })
local celQueue, celShowing = {}, false
local function nextCel()
	local item = table.remove(celQueue, 1)
	if not item then
		celShowing = false
		cel.Visible = false
		return
	end
	celShowing = true
	celIcon.Text = item.Icon or "🎉"
	celTitle.Text = item.Title or ""
	celText.Text = item.Text or ""
	cel.Visible = true
	sound("rbxasset://sounds/electronicpingshort.wav", 2, 0.6)
	local mine = item
	task.delay(6, function()
		if celShowing and celTitle.Text == (mine.Title or "") then
			nextCel()
		end
	end)
end
celOk.Activated:Connect(nextCel)
local function celebrate(msg)
	table.insert(celQueue, msg)
	if not celShowing then
		nextCel()
	end
end

local fin = popup(GREEN, 360)
local finTitle = label({ Size = UDim2.new(1, -20, 0, 56), Position = UDim2.fromOffset(10, 14), Text = "", TextSize = 42, TextColor3 = GOLD, ZIndex = 31, Parent = fin })
local finLines = label({ Size = UDim2.new(1, -40, 0, 170), Position = UDim2.fromOffset(20, 80), Text = "", TextSize = 24, RichText = true, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 31, Parent = fin })
local finAgain = button("▶ AGAIN", GREEN, UDim2.fromOffset(210, 64), fin, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(0.5, -8, 1, -16), TextSize = 26, ZIndex = 31 })
local finLobby = button("🏠 LOBBY", BLUE, UDim2.fromOffset(210, 64), fin, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0.5, 8, 1, -16), TextSize = 26, ZIndex = 31 })
local finTower = nil
finAgain.Activated:Connect(function()
	fin.Visible = false
	if finTower then
		Remotes.Travel:FireServer(finTower)
	end
end)
finLobby.Activated:Connect(function()
	fin.Visible = false
	Remotes.Travel:FireServer("Lobby")
end)

local inv = popup(BLUE, 230)
local invText = label({ Size = UDim2.new(1, -30, 0, 100), Position = UDim2.fromOffset(15, 14), Text = "", TextSize = 24, TextWrapped = true, ZIndex = 31, Parent = inv })
local invYes = button("👥 YES!", GREEN, UDim2.fromOffset(180, 60), inv, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(0.5, -8, 1, -16), ZIndex = 31 })
local invNo = button("No thanks", GRAY, UDim2.fromOffset(180, 60), inv, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0.5, 8, 1, -16), ZIndex = 31 })
local invBlock = button("🚫", GRAY, UDim2.fromOffset(50, 40), inv, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 10), TextSize = 18, ZIndex = 32 })
local invFrom = nil
invYes.Activated:Connect(function()
	inv.Visible = false
	if invFrom then
		Remotes.Party:FireServer("Accept", invFrom)
	end
end)
invNo.Activated:Connect(function()
	inv.Visible = false
	if invFrom then
		Remotes.Party:FireServer("Decline", invFrom)
	end
end)
invBlock.Activated:Connect(function()
	inv.Visible = false
	if invFrom then
		blockedHere[invFrom] = true
		Remotes.Block:FireServer("Add", invFrom)
		Remotes.Party:FireServer("Decline", invFrom)
	end
end)

-- Refresh ----------------------------------------------------------------------------------------------------------------------
local function refresh()
	if not state then
		return
	end
	starsText.Text = "⭐ " .. Format.Number(state.Stars)
	levelText.Text = "Level " .. state.Level
	levelBar.Size = UDim2.new(math.clamp(state.XP / math.max(state.XPNeed, 1), 0, 1), -32, 0, 6)
	winsText.Text = "🏆 " .. state.Wins
	local goal = Goals.Pick(state)
	goalCard.Visible = goal ~= nil and run == nil and openName == nil
	if goal then
		goalIcon.Text = goal.Icon
		goalText.Text = goal.Text
		if goal.Text ~= goalShown then
			goalShown = goal.Text
			showGoalForAWhile() -- a new goal shows itself for a moment, then tucks away
		end
		TweenService:Create(goalFill, TweenInfo.new(0.4), { Size = UDim2.fromScale(math.clamp(goal.Progress / math.max(goal.Max, 1), 0, 1), 1) }):Play()
		goalCount.Text = goal.Max > 1 and (goal.Progress .. "/" .. goal.Max) or ""
	end
	local ready = state.CanClaimDaily
	for _, list in { state.Quests or {}, state.Weekly or {} } do
		for _, q in list do
			if q.Progress >= q.Goal and not q.Claimed then
				ready = true
			end
		end
	end
	menuDot.Visible = ready
	runBar.Visible = run ~= nil
	lobbyButton.Visible = run ~= nil
	skipButton.Visible = run ~= nil and run.Tower == "Training"
	if openName and panels[openName].Refresh then
		panels[openName].Refresh()
	end
end

task.spawn(function()
	while true do
		task.wait(0.25)
		if run and run.Start then
			runTime.Text = "⏱ " .. Format.Time(Workspace:GetServerTimeNow() - run.Start)
		end
		goalCard.Visible = goalCard.Visible and openName == nil
	end
end)

local firstState = true
Remotes.State.OnClientEvent:Connect(function(s)
	state = s
	refresh()
	if firstState then
		firstState = false
		task.delay(6, function()
			if state.CanClaimDaily and state.TrainingDone and not run then
				openPanel("Daily")
			end
		end)
	end
end)

Remotes.Notify.OnClientEvent:Connect(function(msg)
	local t = msg.Type
	if t == "Toast" then
		toast(msg.Text, msg.Color)
	elseif t == "Feed" then
		feedLine(msg.Text)
	elseif t == "Celebrate" then
		celebrate(msg)
	elseif t == "Open" then
		openPanel(msg.Panel)
	elseif t == "Hint" then
		showHint(msg.Text, 9, msg.Picture)
	elseif t == "Run" then
		run = msg.Tower and msg or nil
		if run then
			local def = Config.Towers[run.Tower]
			runText.Text = def.Icon .. " " .. def.Name .. "  ·  Stage " .. run.Checkpoint .. " / " .. run.Stages
			TweenService:Create(runFill, TweenInfo.new(0.4), { Size = UDim2.fromScale(run.Checkpoint / math.max(run.Stages, 1), 1) }):Play()
			closePanels()
			if run.Checkpoint == 0 then
				-- New climb: put the camera behind you, looking up the tower (easy to follow).
				task.delay(0.2, function()
					local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
					if root then
						Workspace.CurrentCamera.CFrame = CFrame.lookAt(root.Position + Vector3.new(0, 8, -16), root.Position + Vector3.new(0, 2, 12))
					end
				end)
			end
		end
		refresh()
	elseif t == "Checkpoint" then
		sound("rbxasset://sounds/electronicpingshort.wav", 1.3, 0.5)
		toast("✅  " .. msg.Index .. " / " .. msg.Stages .. "   ⭐ +1", Color3.fromRGB(150, 255, 170))
	elseif t == "Thanks" then
		toast("💖 " .. msg.Name .. " 🌉 ➡️ 👍", PINK)
	elseif t == "Splash" then
		sound("rbxasset://sounds/swoosh.wav", 0.8, 0.5)
		toast("💦 ➡️ ✅", Color3.fromRGB(150, 220, 255))
	elseif t == "Finish" then
		finTower = msg.Training and "Candy" or msg.TowerKey
		finTitle.Text = msg.Training and "🎓 TRAINING DONE!" or "🏆 YOU MADE IT!"
		-- Pictures first: a big trophy row, Stars and time as icons + numbers.
		local lines = {
			"<font size='56'>🏆 ⭐ +" .. msg.Stars .. "</font>",
			"<font size='34'>⏱️ " .. Format.Time(msg.Seconds) .. "</font>",
		}
		if msg.Buddy then
			table.insert(lines, "<font size='34'>👥 " .. msg.Buddy .. " 💖</font>")
		elseif not msg.Training then
			table.insert(lines, "<font size='30'>🧍 + 🧍 = ⭐⭐</font>")
		end
		finLines.Text = table.concat(lines, "\n")
		finAgain.Text = msg.Training and "🍭 CANDY ▶" or "▶ AGAIN"
		task.delay(1.5, function()
			fin.Visible = true
		end)
		task.delay(14, function()
			fin.Visible = false
		end)
	elseif t == "Team" then
		team = msg.Members or {}
		if openName == "Buddies" then
			panels.Buddies.Refresh()
		end
	elseif t == "Invite" then
		if blockedHere[msg.FromId] then
			return
		end
		invFrom = msg.FromId
		invText.Text = "👥 " .. msg.FromName .. " wants to be your buddy!\nClimb towers together?"
		inv.Visible = true
		sound(nil, 1.4, 0.5)
		task.delay(msg.Seconds or 20, function()
			if invFrom == msg.FromId then
				inv.Visible = false
			end
		end)
	end
end)

task.delay(1, function()
	Remotes.RequestState:FireServer()
end)

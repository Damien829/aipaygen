-- 231 top-level locals (222 declaration lines). Luau limits active registers to 200 per function.
-- Rule: new state goes on a table, not a new top-level local.
-- The whole UI, built in code: top bar, menu, Fight button + queue bar, panels (Build, Story,
-- Star Road, Quests, Shop, Help, Daily), fight HUD, story dialogue, results and pop-ups.
local Debris = game:GetService("Debris")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Goals = require(ReplicatedStorage.Shared.Goals)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SafeArea = require(ReplicatedStorage.Shared.SafeArea)

local player = Players.LocalPlayer

local BG = Color3.fromRGB(16, 17, 24)
local CARD = Color3.fromRGB(32, 34, 46)
local ACCENT = Color3.fromRGB(96, 150, 255)
local GOLD = Color3.fromRGB(255, 205, 70)
local GREEN = Color3.fromRGB(70, 210, 120)
local RED = Color3.fromRGB(235, 60, 90)
local GRAY = Color3.fromRGB(95, 95, 120)
local PINK = Color3.fromRGB(255, 90, 170)
local PURPLE = Color3.fromRGB(170, 90, 255)
local WHITE = Color3.new(1, 1, 1)
local FONT = Enum.Font.GothamBold -- clean, modern type (less "cartoon Roblox")

local state = nil
local match = nil
-- Listen for player data from the very first frame. Building this UI takes a while on phones; if the
-- handler were only connected at the bottom, the first State message could be dropped (live error:
-- "Remote event invocation queue exhausted") and the menus stayed empty (blank stats pill, empty Story list).
-- (The hook lives on the shared Remotes table, not in a local: this script is at Luau's 200-local limit.)
Remotes.State.OnClientEvent:Connect(function(newState)
	state = newState
	if Remotes.OnUIState then
		Remotes.OnUIState()
	end
end)
local queueMode, queueSince = nil, 0

-- Helpers ------------------------------------------------------------------------------------------
local function new(class, props, kids)
	local inst = Instance.new(class)
	local parent
	for k, v in props or {} do
		if k == "Parent" then
			parent = v
		else
			inst[k] = v
		end
	end
	for _, kid in kids or {} do
		kid.Parent = inst
	end
	inst.Parent = parent
	return inst
end

local function corner(radius)
	return new("UICorner", { CornerRadius = UDim.new(0, radius or 10) })
end

local function stroke(color, thickness)
	return new("UIStroke", { Color = color, Thickness = thickness or 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

local function label(props)
	props.BackgroundTransparency = props.BackgroundTransparency or 1
	props.Font = props.Font or FONT
	props.TextColor3 = props.TextColor3 or WHITE
	props.TextSize = props.TextSize or 16
	return new("TextLabel", props)
end

-- Buttons look and feel like real buttons: a soft top-light gradient (works with any colour, because a
-- UIGradient multiplies the BackgroundColor3), a dark rim, outlined text, and a quick squash when pressed.
local function button(text, color, size, parent, props)
	local b = new("TextButton", {
		Text = text,
		Font = Enum.Font.GothamBlack,
		TextSize = 17,
		TextColor3 = WHITE,
		TextStrokeTransparency = 0.55,
		BackgroundColor3 = color,
		Size = size,
		AutoButtonColor = false,
		Parent = parent,
	}, {
		corner(12),
		stroke(color:Lerp(Color3.new(0, 0, 0), 0.5), 2.5),
		new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(175, 175, 185)) }),
	})
	-- Press feedback darkens the button instead of shrinking it: a shrinking button moves its edges out from
	-- under a finger on phones, and the tap is lost (same bug the factory kit had).
	local shade = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = b.ZIndex + 1, Parent = b }, { corner(12) })
	b.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			shade.BackgroundTransparency = 0.72
		end
	end)
	b.InputEnded:Connect(function()
		TweenService:Create(shade, TweenInfo.new(0.18), { BackgroundTransparency = 1 }):Play()
	end)
	for k, v in props or {} do
		b[k] = v
	end
	return b
end

local function sound(speed, volume)
	local s = Instance.new("Sound")
	s.SoundId = "rbxasset://sounds/electronicpingshort.wav"
	s.PlaybackSpeed = speed or 1
	s.Volume = volume or 0.5
	s.Parent = SoundService
	s:Play()
	Debris:AddItem(s, 3)
end

local function serverNow()
	return Workspace:GetServerTimeNow()
end

local function clear(frame)
	for _, child in frame:GetChildren() do
		if not child:IsA("UIGridLayout") and not child:IsA("UIListLayout") and not child:IsA("UIPadding") and not child:IsA("UIScale") then
			child:Destroy()
		end
	end
end

local screen = new("ScreenGui", {
	Name = "MixUI",
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = player:WaitForChild("PlayerGui"),
})
-- The screen fills edge to edge; buttons and text live in `gui`, which starts just under Roblox's top bar
-- (so nothing hides under Roblox's menu/chat buttons). The coins move up INTO the top bar row (below).
local gui = SafeArea.Hud(screen)

-- Toast + feed ------------------------------------------------------------------------------------------
local toastLabel = label({
	Size = UDim2.new(0.6, 0, 0, 40),
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 48), -- under the event chip
	BackgroundColor3 = BG,
	BackgroundTransparency = 1,
	TextTransparency = 1,
	TextSize = 18,
	TextWrapped = true,
	ZIndex = 40,
	Parent = gui,
})
corner(10).Parent = toastLabel
new("UISizeConstraint", { MaxSize = Vector2.new(560, 60), Parent = toastLabel })
local toastToken = 0
local function toast(text, color)
	toastToken += 1
	local token = toastToken
	toastLabel.Text = text
	toastLabel.TextColor3 = color or WHITE
	toastLabel.TextTransparency = 0
	toastLabel.BackgroundTransparency = 0.15
	task.delay(3.2, function()
		if toastToken == token and toastLabel.Visible then
			TweenService:Create(toastLabel, TweenInfo.new(0.4), { TextTransparency = 1, BackgroundTransparency = 1 }):Play()
		end
	end)
end

local feed = new("Frame", {
	Size = UDim2.fromOffset(330, 150),
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 10, 1, -10),
	BackgroundTransparency = 1,
	Parent = gui,
}, {
	new("UIListLayout", { VerticalAlignment = Enum.VerticalAlignment.Bottom, Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }),
})
local feedOrder = 0
local function feedLine(text, color)
	feedOrder += 1
	local line = label({
		Size = UDim2.new(1, 0, 0, 22),
		Text = text,
		TextColor3 = color or WHITE,
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextStrokeTransparency = 0.4,
		TextTruncate = Enum.TextTruncate.AtEnd,
		LayoutOrder = feedOrder,
		Parent = feed,
	})
	local lines = {}
	for _, child in feed:GetChildren() do
		if child:IsA("TextLabel") then
			table.insert(lines, child)
		end
	end
	table.sort(lines, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	while #lines > 5 do
		table.remove(lines, 1):Destroy()
	end
	task.delay(9, function()
		if line.Parent then
			TweenService:Create(line, TweenInfo.new(0.6), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			Debris:AddItem(line, 0.7)
		end
	end)
end

-- Purchases (client prompts; the server grants) ------------------------------------------------------
local function buyProduct(key)
	local info = Config.Products[key]
	if not info or info.Id == 0 then
		toast("This item isn't for sale yet.")
		return
	end
	MarketplaceService:PromptProductPurchase(player, info.Id)
end

local function buyPass(key)
	local info = Config.GamePasses[key]
	if not info or info.Id == 0 then
		toast("This pass isn't for sale yet.")
		return
	end
	MarketplaceService:PromptGamePassPurchase(player, info.Id)
end

local function invoke(remote, ...)
	local args = table.pack(...)
	task.spawn(function()
		local ok, err = pcall(function()
			remote:InvokeServer(table.unpack(args, 1, args.n))
		end)
		if not ok then
			warn("[UI]", remote.Name, err)
		end
	end)
end

-- Top bar ----------------------------------------------------------------------------------------------------
local topBar = new("Frame", {
	Size = UDim2.fromOffset(0, 40),
	AutomaticSize = Enum.AutomaticSize.X,
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 8),
	BackgroundTransparency = 1,
	Parent = gui,
}, {
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Center }),
})

local function pill(order, width, color)
	local frame = new("Frame", { Size = UDim2.fromOffset(width, 38), BackgroundColor3 = BG, BackgroundTransparency = 0.1, LayoutOrder = order, Parent = topBar }, { corner(19), stroke(color, 2) })
	local text = label({ Size = UDim2.new(1, -12, 1, 0), Position = UDim2.fromOffset(6, 0), TextSize = 18, Text = "", TextColor3 = WHITE, Parent = frame })
	return frame, text
end
local coinFrame, coinText = pill(1, 160, GOLD)
coinText.TextSize = 24
coinFrame.Size = UDim2.fromOffset(160, 44)
-- Coins only at the top: rank, Star Road tier and streaks live in their own screens (Menu).
local starFrame, starText = pill(2, 170, Color3.fromRGB(255, 230, 110))
starFrame.Visible = false
local starBar = new("Frame", { Size = UDim2.fromOffset(0, 4), Position = UDim2.new(0, 14, 1, -7), BackgroundColor3 = GOLD, BorderSizePixel = 0, Parent = starFrame }, { corner(2) })
local rankFrame, rankText = pill(3, 150, ACCENT)
SafeArea.Topbar(screen, topBar) -- coins sit in Roblox's top bar row, between its buttons
local streakFrame, streakText = pill(4, 110, Color3.fromRGB(255, 130, 50))
rankFrame.Visible = false
streakFrame.Visible = false
local savingOff = label({
	Size = UDim2.fromOffset(520, 26),
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -10, 1, -8),
	Text = "Studio test: saving is off until the place is published",
	TextXAlignment = Enum.TextXAlignment.Right,
	TextColor3 = Color3.fromRGB(255, 120, 120),
	TextSize = 15,
	TextStrokeTransparency = 0.3,
	Visible = false,
	Parent = gui,
})

-- Event chip (top middle, under Roblox's top bar): what's on and the real time left, e.g.
-- "💰 COIN WEEKEND +50% · 1d 4h". Only shown while a free event is running.
local eventChip = label({
	Size = UDim2.fromOffset(330, 34),
	AnchorPoint = Vector2.new(1, 0), -- top-right: centred, it covered the goal icon beside MENU on phones
	Position = UDim2.new(1, -10, 0, 8),
	BackgroundColor3 = BG,
	BackgroundTransparency = 0.15,
	TextSize = 19,
	TextScaled = true, -- long event names shrink to fit narrow phones
	TextColor3 = GOLD,
	Text = "",
	Visible = false,
	Parent = gui,
})
new("UITextSizeConstraint", { MaxTextSize = 19, MinTextSize = 10, Parent = eventChip })
new("UICorner", { CornerRadius = UDim.new(0, 17), Parent = eventChip })
new("UIStroke", { Color = GOLD, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = eventChip })
task.spawn(function()
	while true do
		local event = state and state.Event
		if event and event.EndsAt then
			local left = math.max(0, event.EndsAt - Workspace:GetServerTimeNow())
			local d, h, m = math.floor(left / 86400), math.floor(left % 86400 / 3600), math.floor(left % 3600 / 60)
			local time = d > 0 and (d .. "d " .. h .. "h") or (h > 0 and (h .. "h " .. m .. "m") or (m .. "m"))
			if event.Scheduled then
				eventChip.Text = event.Coins .. "x COINS WEEKEND! Ends in " .. (left < 60 and "<1m" or time)
			else
				eventChip.Text = event.Icon .. " " .. string.upper(event.Name) .. " +" .. math.floor((event.Coins - 1) * 100 + 0.5) .. "% · " .. time
			end
			if left <= 0 then
				event = nil
			end
		end
		eventChip.Visible = event ~= nil and topBar.Visible and not player:GetAttribute("WinPopup")
		task.wait(1)
	end
end)

-- Keep the fraction in the same line as the action, including in the FFA clock.
local function goalCard(parent, props)
	local card = new("Frame", {
		Size = UDim2.new(0.9, 0, 0, 62),
		BackgroundColor3 = BG,
		BackgroundTransparency = 0.08,
		Parent = parent,
	}, { corner(14), stroke(GOLD, 2), new("UISizeConstraint", { MaxSize = Vector2.new(460, 62) }) })
	for k, v in props or {} do
		card[k] = v
	end
	local text = label({
		Name = "Objective", Size = UDim2.new(1, -16, 1, -14),
		Position = UDim2.fromOffset(8, 2), Text = "", TextScaled = true, TextWrapped = false,
		Parent = card,
	})
	local limits = new("UITextSizeConstraint", { MinTextSize = 18, MaxTextSize = 22, Parent = text })
	local scale = parent:FindFirstChildOfClass("UIScale")
	if scale then
		local function fitText()
			limits.MaxTextSize = math.ceil(22 / scale.Scale)
			limits.MinTextSize = math.ceil(18 / scale.Scale)
		end
		scale:GetPropertyChangedSignal("Scale"):Connect(fitText)
		fitText()
	end
	local barBack = new("Frame", { Size = UDim2.new(1, -24, 0, 5), Position = UDim2.new(0, 12, 1, -10), BackgroundColor3 = Color3.fromRGB(50, 52, 66), BorderSizePixel = 0, Parent = card }, { corner(3) })
	local fill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GOLD, BorderSizePixel = 0, Parent = barBack }, { corner(7) })
	local function update(goal)
		card:SetAttribute("HasGoal", goal ~= nil)
		text.Text = Goals.Compact(goal)
		if not goal then
			return
		end
		local k = goal.Max > 0 and math.clamp(goal.Progress / goal.Max, 0, 1) or 0
		TweenService:Create(fill, TweenInfo.new(0.5, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(k, 1) }):Play()
	end
	return card, update
end
local lobbyGoal, setLobbyGoal = goalCard(gui, { Position = UDim2.fromOffset(224, 8), Size = UDim2.fromOffset(320, 46), Visible = false })

-- Panels -----------------------------------------------------------------------------------------------------
local panels = {}
local openName = nil

local function closePanels()
	for _, p in panels do
		p.Frame.Visible = false
	end
	openName = nil
	player:SetAttribute("PanelOpen", nil) -- the move buttons come back
end

local function openPanel(name)
	local p = panels[name]
	if not p then
		return
	end
	if match and name ~= "Help" then
		toast("Finish your fight first!")
		return
	end
	closePanels()
	p.Frame.Visible = true
	local pop = p.Frame:FindFirstChild("Pop")
	if pop then -- quick pop-in instead of a hard cut
		pop.Scale = 0.88
		TweenService:Create(pop, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
	openName = name
	if name == "Play" or name == "Friends" then
		Remotes.Track:FireServer(name == "Play" and "PlayView" or "FriendsOpen", "Panel") -- analytics funnels
	end
	player:SetAttribute("PanelOpen", true) -- the move buttons hide so they never cover a menu
	if p.Refresh and state then
		p.Refresh()
	end
	sound(1.2, 0.3)
end

local function makePanel(name, title, maxSize, color)
	local frame = new("Frame", {
		Name = name,
		Size = UDim2.fromScale(0.94, 0.86),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.53),
		BackgroundColor3 = BG,
		Visible = false,
		ZIndex = 10,
		Parent = gui,
	}, { corner(18), stroke((color or ACCENT):Lerp(Color3.new(1, 1, 1), 0.2), 3), new("UISizeConstraint", { MaxSize = maxSize }), new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(170, 170, 185)) }), new("UIScale", { Name = "Pop" }) })
	-- A coloured header band (the panel's own colour) so every screen has a clear, game-like title bar.
	new("Frame", { Size = UDim2.new(1, 0, 0, 54), BackgroundColor3 = color or ACCENT, BorderSizePixel = 0, ZIndex = 10, Parent = frame }, {
		corner(18),
		new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(120, 120, 130)), Transparency = NumberSequence.new(0.15, 0.55) }),
	})
	label({ Size = UDim2.new(1, -70, 0, 48), Position = UDim2.fromOffset(18, 4), Text = title, TextSize = 28, Font = Enum.Font.GothamBlack, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = WHITE, TextStrokeTransparency = 0.4, ZIndex = 11, Parent = frame })
	local close = button("X", RED, UDim2.fromOffset(44, 44), frame, { Position = UDim2.new(1, -52, 0, 6), TextSize = 24, ZIndex = 12 })
	close.Activated:Connect(closePanels)
	local body = new("Frame", { Size = UDim2.new(1, -24, 1, -66), Position = UDim2.fromOffset(12, 56), BackgroundTransparency = 1, Parent = frame })
	local p = { Frame = frame, Body = body }
	panels[name] = p
	return p
end

local function scroller(parent, size, position)
	return new("ScrollingFrame", {
		Size = size or UDim2.fromScale(1, 1),
		Position = position or UDim2.new(),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 8,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Parent = parent,
	})
end

-- (Kept on a shared table, not a local: this script is at Luau's 200-local limit.)
-- Fits a row of fixed-size cards inside its panel body on any screen (phones too), without waiting for
-- player data. The row is resized by 1/scale so, once scaled, it still fills the body and the cards stay centred.
Remotes.FitRow = Remotes.FitRow or function(row, body, designW, designH, top)
	top = top or 0
	local uiScale = row:FindFirstChildOfClass("UIScale")
	local function fit()
		local size = body.AbsoluteSize
		if size.X < 1 or size.Y - top < 1 then
			return
		end
		local k = math.clamp(math.min(size.X / designW, (size.Y - top) / designH), 0.3, 1)
		uiScale.Scale = k
		row.Size = UDim2.fromOffset(size.X / k, (size.Y - top) / k)
	end
	body:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
end

-- Build panel ----------------------------------------------------------------------------------------------------
local build = makePanel("Build", "🔧 BUILD YOUR FIGHTER", Vector2.new(860, 600), Color3.fromRGB(255, 170, 60))
local buildTab = "Head"
local buildSummary = label({ Size = UDim2.new(1, 0, 0, 24), Text = "", TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(255, 225, 180), TextTruncate = Enum.TextTruncate.AtEnd, Parent = build.Body })
local tabRow = new("Frame", { Size = UDim2.new(1, 0, 0, 44), Position = UDim2.fromOffset(0, 28), BackgroundTransparency = 1, Parent = build.Body }, {
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
})
local buildGrid = scroller(build.Body, UDim2.new(1, 0, 1, -80), UDim2.fromOffset(0, 80))
new("UIGridLayout", { CellSize = UDim2.fromOffset(158, 212), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = buildGrid })
local tabs = {
	{ "Head", "🧠 HEAD" },
	{ "Arms", "💪 ARMS" },
	{ "Legs", "🦿 LEGS" },
	{ "Paint", "🎨 PAINT" },
	{ "Style", "🥋 STYLE" },
	{ "Title", "🏷️ TITLE" },
}
local tabButtons = {}
for i, tab in tabs do
	local b = button(tab[2], CARD, UDim2.fromOffset(100, 44), tabRow, { LayoutOrder = i, TextSize = 15 })
	tabButtons[tab[1]] = b
	b.Activated:Connect(function()
		buildTab = tab[1]
		build.Refresh()
	end)
end

local function card(parent, order, borderColor)
	return new("Frame", { BackgroundColor3 = CARD, LayoutOrder = order, Parent = parent }, { corner(12), stroke(borderColor, 2) })
end

local function moveStats(part)
	if part.Move then
		local m = part.Move
		local dmg = m.Hits and (m.Damage .. "% x" .. m.Hits) or (m.Damage .. "%")
		return m.Name .. " · " .. dmg .. " · " .. m.Cooldown .. "s"
	end
	local s = part.Stats
	return "Speed " .. s.Speed .. " · " .. (s.AirJumps + 1) .. " jumps · " .. (s.Weight < 1 and "Heavy" or (s.Weight > 1.05 and "Light" or "Medium"))
end

local function partCard(key, order)
	local part = Config.Parts[key]
	local rarity = Config.Rarities[part.Rarity]
	local c = card(buildGrid, order, rarity)
	label({ Size = UDim2.new(1, 0, 0, 46), Position = UDim2.fromOffset(0, 4), Text = part.Icon, TextSize = 38, Parent = c })
	label({ Size = UDim2.new(1, -10, 0, 22), Position = UDim2.fromOffset(5, 50), Text = part.Name, TextSize = 17, TextScaled = false, TextTruncate = Enum.TextTruncate.AtEnd, Parent = c })
	label({ Size = UDim2.new(1, -10, 0, 16), Position = UDim2.fromOffset(5, 72), Text = part.Rarity, TextSize = 13, TextColor3 = rarity, Parent = c })
	label({ Size = UDim2.new(1, -10, 0, 30), Position = UDim2.fromOffset(5, 88), Text = moveStats(part), TextSize = 12, TextWrapped = true, TextColor3 = Color3.fromRGB(200, 205, 255), Parent = c })
	label({ Size = UDim2.new(1, -10, 0, 40), Position = UDim2.fromOffset(5, 118), Text = part.Desc, TextSize = 12, TextWrapped = true, TextColor3 = Color3.fromRGB(210, 210, 225), TextYAlignment = Enum.TextYAlignment.Top, Parent = c })
	local equipped = state.Loadout[part.Slot] == key
	local owned = state.Owned[key]
	local text, color
	if equipped then
		text, color = "EQUIPPED", GRAY
	elseif owned then
		text, color = "EQUIP", GREEN
	elseif part.Price then
		text, color = "BUY 💰" .. Format.Number(part.Price), state.Coins >= part.Price and GOLD:Lerp(Color3.new(0, 0, 0), 0.15) or Color3.fromRGB(150, 120, 60)
	else
		text, color = "🔒 " .. part.Source, Color3.fromRGB(70, 70, 90)
	end
	local b = button(text, color, UDim2.new(1, -12, 0, 44), c, { Position = UDim2.new(0, 6, 1, -50), TextSize = 13, TextWrapped = true })
	b.Activated:Connect(function()
		if equipped then
			return
		elseif owned then
			invoke(Remotes.Equip, part.Slot, key)
		elseif part.Price then
			invoke(Remotes.BuyPart, key)
		else
			toast(part.Name .. " comes from: " .. part.Source)
		end
	end)
end

local function paintCard(key, order)
	local paint = Config.Paints[key]
	local color = paint.Color or Color3.fromRGB(230, 230, 235)
	local c = card(buildGrid, order, color)
	new("Frame", { Size = UDim2.fromOffset(60, 60), Position = UDim2.new(0.5, -30, 0, 14), BackgroundColor3 = color, Parent = c }, { corner(30), stroke(WHITE, 2) })
	label({ Size = UDim2.new(1, -10, 0, 24), Position = UDim2.fromOffset(5, 82), Text = paint.Name, TextSize = 17, Parent = c })
	label({ Size = UDim2.new(1, -10, 0, 40), Position = UDim2.fromOffset(5, 108), Text = "Just for looks. From: " .. paint.Source, TextSize = 12, TextWrapped = true, TextColor3 = Color3.fromRGB(210, 210, 225), Parent = c })
	local text, bcolor
	if state.Paint == key then
		text, bcolor = "IN USE", GRAY
	elseif state.Paints[key] then
		text, bcolor = "USE", GREEN
	elseif paint.Price then
		text, bcolor = "BUY 💰" .. Format.Number(paint.Price), GOLD:Lerp(Color3.new(0, 0, 0), 0.15)
	elseif paint.Product then
		text, bcolor = "R$ " .. Config.Products[paint.Product].Price, GREEN:Lerp(Color3.new(0, 0, 0), 0.1)
	elseif paint.Pass then
		text, bcolor = "👑 VIP", PURPLE
	else
		text, bcolor = "🔒 " .. paint.Source, Color3.fromRGB(70, 70, 90)
	end
	local b = button(text, bcolor, UDim2.new(1, -12, 0, 44), c, { Position = UDim2.new(0, 6, 1, -50), TextSize = 13, TextWrapped = true })
	b.Activated:Connect(function()
		if state.Paint == key then
			return
		elseif state.Paints[key] then
			invoke(Remotes.SetPaint, key)
		elseif paint.Product then
			buyProduct(paint.Product)
		elseif paint.Pass then
			buyPass(paint.Pass)
		elseif paint.Price then
			invoke(Remotes.BuyPaint, key)
		else
			toast(paint.Name .. " comes from: " .. paint.Source)
		end
	end)
end

build.Refresh = function()
	clear(buildGrid)
	for key, b in tabButtons do
		b.BackgroundColor3 = key == buildTab and ACCENT or CARD
	end
	local owned = 0
	for _ in state.Owned do
		owned += 1
	end
	local l = state.Loadout
	buildSummary.Text = "You: " .. Config.Parts[l.Head].Icon .. " " .. Config.Parts[l.Head].Name .. " + " .. Config.Parts[l.Arms].Icon .. " " .. Config.Parts[l.Arms].Name .. " + " .. Config.Parts[l.Legs].Icon .. " " .. Config.Parts[l.Legs].Name .. "   ·   Parts collected: " .. owned .. "/" .. Config.TotalParts
	if Config.PartOrder[buildTab] then
		for i, key in Config.PartOrder[buildTab] do
			partCard(key, i)
		end
	elseif buildTab == "Style" then
		local Pack = require(ReplicatedStorage.Shared.AnimPack)
		for i, key in Config.StyleOrder do
			local style = Pack.Styles[key]
			local price = Config.StylePrices[key]
			local learned = price == 0 or (state.Styles and state.Styles[key])
			local current = state.Style == key
			local c = card(buildGrid, i, current and GOLD or (learned and GREEN or GRAY))
			label({ Size = UDim2.new(1, 0, 0, 46), Position = UDim2.fromOffset(0, 4), Text = style.Icon, TextSize = 38, Parent = c })
			label({ Size = UDim2.new(1, -10, 0, 22), Position = UDim2.fromOffset(5, 50), Text = style.Name, TextSize = 18, Parent = c })
			label({ Size = UDim2.new(1, -10, 0, 70), Position = UDim2.fromOffset(5, 76), Text = style.Desc .. " (Changes how you move, not your damage.)", TextSize = 12, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = Color3.fromRGB(210, 210, 225), Parent = c })
			local text, color
			if current then
				text, color = "IN USE", GRAY
			elseif learned then
				text, color = "USE", GREEN
			else
				text, color = "LEARN 💰" .. Format.Number(price), GOLD:Lerp(Color3.new(0, 0, 0), 0.15)
			end
			local b = button(text, color, UDim2.new(1, -12, 0, 44), c, { Position = UDim2.new(0, 6, 1, -50), TextSize = 14 })
			b.Activated:Connect(function()
				if not current then
					invoke(Remotes.SetStyle, key)
				end
			end)
		end
	elseif buildTab == "Paint" then
		local keys = {}
		for key in Config.Paints do
			table.insert(keys, key)
		end
		table.sort(keys, function(a, b)
			return Config.Paints[a].Order < Config.Paints[b].Order
		end)
		for i, key in keys do
			paintCard(key, i)
		end
	else
		for i, title in state.Titles do
			local c = card(buildGrid, i, state.Title == title and GOLD or GRAY)
			label({ Size = UDim2.new(1, -10, 0, 90), Position = UDim2.fromOffset(5, 20), Text = "🏷️\n" .. title, TextSize = 18, TextWrapped = true, Parent = c })
			local b = button(state.Title == title and "WEARING" or "WEAR", state.Title == title and GRAY or GREEN, UDim2.new(1, -12, 0, 44), c, { Position = UDim2.new(0, 6, 1, -50) })
			b.Activated:Connect(function()
				invoke(Remotes.SetTitle, title)
			end)
		end
		local hint = card(buildGrid, 999, GRAY)
		label({ Size = UDim2.new(1, -10, 1, -10), Position = UDim2.fromOffset(5, 5), Text = "Earn more titles on the Star Road and in Story mode!", TextSize = 14, TextWrapped = true, TextColor3 = Color3.fromRGB(200, 200, 220), Parent = hint })
	end
end

-- Story panel ------------------------------------------------------------------------------------------------------
local storyPanel = makePanel("Story", "📖 STORY: THE SCRAPYARD SAGA", Vector2.new(760, 600), PURPLE)
local storyList = scroller(storyPanel.Body)
new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = storyList })
storyPanel.Refresh = function()
	clear(storyList)
	label({ Size = UDim2.new(1, -10, 0, 40), Text = "Dr. Junk stole every part in Mix City! Beat each boss to win their part. Act 2 starts at Chapter 6.", TextSize = 16, TextWrapped = true, TextColor3 = Color3.fromRGB(220, 200, 255), LayoutOrder = 0, Parent = storyList })
	for i, chapter in Config.Chapters do
		local cleared = i <= state.StoryCleared
		local unlocked = i <= state.StoryCleared + 1
		local c = new("Frame", { Size = UDim2.new(1, -12, 0, 96), BackgroundColor3 = unlocked and CARD or Color3.fromRGB(32, 30, 50), LayoutOrder = i, Parent = storyList }, { corner(12), stroke(cleared and GREEN or (unlocked and PURPLE or GRAY), 2) })
		local reward = Config.Parts[chapter.Reward]
		label({ Size = UDim2.new(1, -170, 0, 28), Position = UDim2.fromOffset(14, 6), Text = "Chapter " .. i .. ": " .. chapter.Name, TextSize = 21, TextXAlignment = Enum.TextXAlignment.Left, Parent = c })
		label({ Size = UDim2.new(1, -170, 0, 22), Position = UDim2.fromOffset(14, 36), Text = "Boss: " .. chapter.Boss, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(255, 150, 150), Parent = c })
		label({ Size = UDim2.new(1, -170, 0, 22), Position = UDim2.fromOffset(14, 60), Text = (cleared and "Replay: +" .. Config.StoryReplayCoins .. " coins" or ("Reward: " .. reward.Icon .. " " .. reward.Name .. " + " .. chapter.Coins .. " coins" .. (chapter.Title and (" + title \"" .. chapter.Title .. "\"") or ""))), TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Config.Rarities[reward.Rarity], TextTruncate = Enum.TextTruncate.AtEnd, Parent = c })
		local text = cleared and "✅ REPLAY" or (unlocked and "▶ PLAY" or "🔒 LOCKED")
		local b = button(text, unlocked and (cleared and GREEN or PURPLE) or GRAY, UDim2.fromOffset(140, 50), c, { Position = UDim2.new(1, -152, 0.5, -25), TextSize = 18 })
		b.Activated:Connect(function()
			if not unlocked then
				toast("Beat Chapter " .. (state.StoryCleared + 1) .. " first!")
				return
			end
			closePanels()
			invoke(Remotes.StartStory, i)
		end)
	end
end

-- Star Road panel ----------------------------------------------------------------------------------------------------
local starPanel = makePanel("StarRoad", "⭐ STAR ROAD (FREE)", Vector2.new(860, 460), GOLD)
local starHeader = label({ Size = UDim2.new(1, -180, 0, 26), Text = "", TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left, Parent = starPanel.Body })
local starBarBack = new("Frame", { Size = UDim2.new(1, -180, 0, 14), Position = UDim2.fromOffset(0, 30), BackgroundColor3 = CARD, Parent = starPanel.Body }, { corner(7) })
local starBarFill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GOLD, Parent = starBarBack }, { corner(7) })
local boostButton = button("🌟 2x Star XP", PURPLE, UDim2.fromOffset(170, 44), starPanel.Body, { Position = UDim2.new(1, -170, 0, 0), TextSize = 16 })
boostButton.Activated:Connect(function()
	buyPass("StarBoost")
end)
label({ Size = UDim2.new(1, 0, 0, 20), Position = UDim2.fromOffset(0, 48), Text = "Rewards are given the moment you reach a tier. Star XP comes from matches, story fights, quests and daily rewards. No end date.", TextSize = 13, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(220, 220, 240), Parent = starPanel.Body })
local starScroll = new("ScrollingFrame", {
	Size = UDim2.new(1, 0, 1, -80),
	Position = UDim2.fromOffset(0, 78),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 8,
	ScrollingDirection = Enum.ScrollingDirection.X,
	AutomaticCanvasSize = Enum.AutomaticSize.X,
	CanvasSize = UDim2.new(),
	Parent = starPanel.Body,
})
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = starScroll })
local function rewardText(reward)
	local bits = {}
	if reward.Coins then
		table.insert(bits, "💰 " .. reward.Coins)
	end
	if reward.Part then
		table.insert(bits, Config.Parts[reward.Part].Icon .. " " .. Config.Parts[reward.Part].Name)
	end
	if reward.Paint then
		table.insert(bits, "🎨 " .. Config.Paints[reward.Paint].Name .. " paint")
	end
	if reward.Title then
		table.insert(bits, "🏷️ \"" .. reward.Title .. "\"")
	end
	if reward.Revive then
		table.insert(bits, "💨 Second Wind")
	end
	if reward.Emote then
		for _, e in Config.Emotes do
			if e.Key == reward.Emote then
				table.insert(bits, e.Icon .. " " .. e.Name .. " emote")
			end
		end
	end
	if reward.Trail and Config.Trails[reward.Trail] then
		table.insert(bits, "✨ " .. Config.Trails[reward.Trail].Name .. " trail")
	end
	return table.concat(bits, "\n")
end
starPanel.Refresh = function()
	clear(starScroll)
	local total = #Config.StarRoad
	if state.StarTier >= total then
		starHeader.Text = "Tier " .. total .. "/" .. total .. " · MAXED! Extra XP now gives bonus coins."
		starBarFill.Size = UDim2.fromScale(1, 1)
	else
		starHeader.Text = "Tier " .. state.StarTier .. "/" .. total .. " · " .. state.StarXP .. " / " .. state.StarNeed .. " XP to tier " .. (state.StarTier + 1)
		starBarFill.Size = UDim2.fromScale(math.clamp(state.StarXP / state.StarNeed, 0, 1), 1)
	end
	boostButton.Visible = not state.StarBoost and Config.GamePasses.StarBoost.Id ~= 0
	for tier, reward in Config.StarRoad do
		local done = tier <= state.StarTier
		local nextUp = tier == state.StarTier + 1
		local big = reward.Part ~= nil or reward.Paint ~= nil
		local c = new("Frame", { Size = UDim2.new(0, 120, 1, -14), BackgroundColor3 = done and Color3.fromRGB(80, 65, 25) or CARD, LayoutOrder = tier, Parent = starScroll }, { corner(12), stroke(done and GOLD or (nextUp and Color3.fromRGB(90, 230, 255) or (big and PURPLE or GRAY)), nextUp and 3 or 2) })
		label({ Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 6), Text = tostring(tier), TextSize = 26, TextColor3 = done and GOLD or WHITE, Parent = c })
		label({ Size = UDim2.new(1, -10, 1, -80), Position = UDim2.fromOffset(5, 40), Text = rewardText(reward), TextSize = 14, TextWrapped = true, Parent = c })
		label({ Size = UDim2.new(1, 0, 0, 24), Position = UDim2.new(0, 0, 1, -30), Text = done and "✅ GOT IT" or (nextUp and "NEXT!" or "🔒"), TextSize = 15, TextColor3 = done and GREEN or (nextUp and Color3.fromRGB(90, 230, 255) or GRAY), Parent = c })
	end
	task.defer(function()
		local cardWidth = 128
		starScroll.CanvasPosition = Vector2.new(math.max(0, (state.StarTier - 2) * cardWidth), 0)
	end)
end

-- Quests panel ---------------------------------------------------------------------------------------------------------
local questPanel = makePanel("Quests", "📜 QUESTS", Vector2.new(660, 640), GREEN)
local questList = scroller(questPanel.Body)
new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = questList })
local function questCard(q, order, claimRemote, index, color)
	local c = new("Frame", { Size = UDim2.new(1, -12, 0, 84), BackgroundColor3 = CARD, LayoutOrder = order, Parent = questList }, { corner(12), stroke(q.Claimed and GRAY or color, 2) })
	label({ Size = UDim2.new(1, -170, 0, 26), Position = UDim2.fromOffset(12, 6), Text = q.Text, TextSize = 19, TextXAlignment = Enum.TextXAlignment.Left, Parent = c })
	label({ Size = UDim2.new(1, -170, 0, 20), Position = UDim2.fromOffset(12, 32), Text = "Reward: 💰 " .. q.Coins .. " + ⭐ " .. q.XP .. " XP", TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GOLD, Parent = c })
	local back = new("Frame", { Size = UDim2.new(1, -260, 0, 12), Position = UDim2.fromOffset(12, 60), BackgroundColor3 = BG, Parent = c }, { corner(6) })
	new("Frame", { Size = UDim2.fromScale(math.clamp(q.Progress / q.Goal, 0, 1), 1), BackgroundColor3 = color, Parent = back }, { corner(6) })
	label({ Size = UDim2.fromOffset(86, 18), Position = UDim2.new(1, -240, 0, 57), Text = math.floor(math.min(q.Progress, q.Goal)) .. " / " .. q.Goal, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, Parent = c })
	local ready = q.Progress >= q.Goal and not q.Claimed
	local b = button(q.Claimed and "✅ DONE" or (ready and "CLAIM!" or "IN PROGRESS"), ready and GOLD or GRAY, UDim2.fromOffset(140, 46), c, { Position = UDim2.new(1, -150, 0.5, -23), TextSize = 16 })
	b.Activated:Connect(function()
		if ready then
			invoke(claimRemote, index)
			sound(1.5, 0.5)
		end
	end)
end
questPanel.Refresh = function()
	clear(questList)
	label({ Size = UDim2.new(1, -12, 0, 26), Text = "TODAY · 3 new quests every day", TextSize = 17, TextColor3 = Color3.fromRGB(200, 255, 210), LayoutOrder = 0, Parent = questList })
	for i, q in state.Quests do
		questCard(q, i, Remotes.ClaimQuest, i, GREEN)
	end
	-- Weekly challenges: bigger goals that change every Monday.
	local days = math.max(1, math.ceil((state.WeekEndsIn or 0) / 86400))
	label({ Size = UDim2.new(1, -12, 0, 30), Text = "THIS WEEK · new challenges in " .. days .. (days == 1 and " day" or " days"), TextSize = 17, TextColor3 = Color3.fromRGB(255, 220, 150), LayoutOrder = 10, Parent = questList })
	for i, q in state.Weekly or {} do
		questCard(q, 10 + i, Remotes.ClaimWeekly, i, Color3.fromRGB(255, 170, 60))
	end
end

-- Shop panel -------------------------------------------------------------------------------------------------------------
local shopPanel = makePanel("Shop", "🛒 SHOP", Vector2.new(860, 600), GOLD)
label({ Size = UDim2.new(1, 0, 0, 22), Text = "Every item says exactly what you get. No random boxes, no timers.", TextSize = 15, TextColor3 = Color3.fromRGB(255, 235, 180), Parent = shopPanel.Body })
local shopGrid = scroller(shopPanel.Body, UDim2.new(1, 0, 1, -28), UDim2.fromOffset(0, 28))
new("UIGridLayout", { CellSize = UDim2.fromOffset(196, 210), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = shopGrid })
shopPanel.Refresh = function()
	clear(shopGrid)
	local order = 0
	local function shopCard(info, owned, onBuy, color)
		if info.Id == 0 and not owned then
			return -- not set up in the Creator Dashboard yet: hide it instead of showing a dead button
		end
		order += 1
		local c = card(shopGrid, order, color)
		label({ Size = UDim2.new(1, 0, 0, 50), Position = UDim2.fromOffset(0, 6), Text = info.Icon, TextSize = 40, Parent = c })
		label({ Size = UDim2.new(1, -10, 0, 24), Position = UDim2.fromOffset(5, 56), Text = info.Name, TextSize = 18, Parent = c })
		label({ Size = UDim2.new(1, -14, 0, 76), Position = UDim2.fromOffset(7, 82), Text = info.Desc, TextSize = 13, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = Color3.fromRGB(215, 215, 235), Parent = c })
		local text, bcolor
		if owned then
			text, bcolor = "✅ OWNED", GRAY
		else
			text, bcolor = "R$ " .. info.Price, GREEN
		end
		local b = button(text, bcolor, UDim2.new(1, -14, 0, 44), c, { Position = UDim2.new(0, 7, 1, -50) })
		b.Activated:Connect(function()
			if not owned then
				onBuy()
			end
		end)
	end
	-- Optional rewarded video: only shown when Roblox has an ad for this player (never for kids under
	-- 13), only in the lobby, and it says exactly what you get before you press it.
	local reward = Config.Products[Config.Ads.RewardProduct]
	if reward and reward.Id ~= 0 and not match then
		order += 1
		local c = card(shopGrid, order, Color3.fromRGB(120, 220, 160))
		c.Visible = false
		label({ Size = UDim2.new(1, 0, 0, 50), Position = UDim2.fromOffset(0, 6), Text = "🎬", TextSize = 40, Parent = c })
		label({ Size = UDim2.new(1, -10, 0, 24), Position = UDim2.fromOffset(5, 56), Text = "Free Coins", TextSize = 18, Parent = c })
		label({ Size = UDim2.new(1, -14, 0, 76), Position = UDim2.fromOffset(7, 82), Text = "Watch a short video ad to get " .. reward.Coins .. " coins. Totally optional.", TextSize = 13, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = Color3.fromRGB(215, 215, 235), Parent = c })
		local watch = button("Watch ad: +" .. reward.Coins .. " 💰", GREEN, UDim2.new(1, -14, 0, 44), c, { Position = UDim2.new(0, 7, 1, -50), TextSize = 15 })
		watch.Activated:Connect(function()
			c.Visible = false
			Remotes.WatchAd:FireServer()
		end)
		task.spawn(function()
			local AdService = game:GetService("AdService")
			local ok, result = pcall(function()
				return AdService:GetAdAvailabilityNowAsync(Enum.AdFormat.RewardedVideo)
			end)
			if ok and result and result.AdAvailabilityResult == Enum.AdAvailabilityResult.IsAvailable and c.Parent then
				c.Visible = true
				pcall(function()
					AdService:RegisterAdOpportunityAsync(watch)
				end)
			end
		end)
	end
	shopCard(Config.GamePasses.VIP, state.VIP, function()
		buyPass("VIP")
	end, GOLD)
	shopCard(Config.GamePasses.StarBoost, state.StarBoost, function()
		buyPass("StarBoost")
	end, Color3.fromRGB(255, 240, 120))
	for _, key in Config.ShopOrder do
		local info = Config.Products[key]
		local owned = (info.OneTime and state.StarterBought) or (info.Paint and state.Paints[info.Paint]) or false
		local desc = info
		if key == "SecondWind" and state.Revives > 0 then
			desc = table.clone(info)
			desc.Desc = info.Desc .. " You have " .. state.Revives .. " saved."
		end
		shopCard(desc, owned, function()
			buyProduct(key)
		end, key == "Starter" and GREEN or ACCENT)
	end
	if order == 0 then
		local c = card(shopGrid, 1, ACCENT)
		label({ Size = UDim2.new(1, 0, 0, 50), Position = UDim2.fromOffset(0, 6), Text = "🛒", TextSize = 40, Parent = c })
		label({ Size = UDim2.new(1, -10, 0, 24), Position = UDim2.fromOffset(5, 56), Text = "Coming soon!", TextSize = 18, Parent = c })
		label({ Size = UDim2.new(1, -14, 0, 110), Position = UDim2.fromOffset(7, 82), Text = "New items are on the way. Win fights to earn coins for parts in Build!", TextSize = 14, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = Color3.fromRGB(215, 215, 235), Parent = c })
	end
end

-- Help panel -------------------------------------------------------------------------------------------------------------
local helpPanel = makePanel("Help", "❓ HOW TO PLAY", Vector2.new(720, 600), ACCENT)
local helpScroll = scroller(helpPanel.Body)
new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = helpScroll })
local replayTour = button("🗺️ REPLAY THE LOBBY TOUR", ACCENT, UDim2.new(1, -16, 0, 56), helpScroll, { LayoutOrder = -1, TextSize = 22 })
replayTour.Activated:Connect(function()
	closePanels()
	player:SetAttribute("ReplayTour", true)
end)
do
	local ranks = {}
	for _, r in Config.Ranks do
		table.insert(ranks, r.Icon .. " " .. r.Name .. " (" .. r.Min .. "+)")
	end
	-- Short, simple words (most players are kids), with the controls for the device you're on.
	local touchOnly = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local controls = touchOnly
			and "Left thumb: move. Right thumb: the big buttons.\n👊 Jab · 🥊 Heavy · ⚡ Special · 💨 Dodge · ⬆ Jump · 🔥 SUPER (when the orange bar is full)"
		or "A / D: move · Space: jump · S: drop down\nClick: Jab · E: Heavy · Q: Special · F: Dodge · R: SUPER (when the orange bar is full)"
	local lines = {
		"<b>1. BUILD YOUR FIGHTER</b>\nYour <font color='#FFD23C'>HEAD</font> gives a special move. Your <font color='#FF6A6A'>ARMS</font> give a heavy hit. Your <font color='#6AD2FF'>LEGS</font> make you fast or strong.",
		"<b>2. KNOCK THEM OFF!</b>\nEvery hit adds damage %. The bigger the %, the farther they fly. Knock them off the stage to win!",
		"<b>3. CONTROLS</b>\n" .. controls .. "\nThe green bar is your energy. Don't spam, or you get tired!",
		"<b>4. FIGHT</b>\nPress PLAY, or stand on the red pad (1 vs 1) or the blue pad (up to 4). A bot joins if nobody is around.",
		"<b>5. NEW PARTS</b>\nWin coins in fights, beat Story bosses, and walk the free Star Road.",
		"<b>6. COME BACK TOMORROW</b>\nOpen the daily chest and do 3 new quests every day.",
		"<b>RANKS</b> (1 vs 1 with real players): win +" .. Config.TrophyWin .. " 🏆, lose -" .. Config.TrophyLoss .. "\n" .. table.concat(ranks, " · "),
	}
	for i, text in lines do
		label({ Size = UDim2.new(1, -14, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Text = text, RichText = true, TextSize = touchOnly and 20 or 17, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = i, Parent = helpScroll })
	end
end

-- Daily panel -------------------------------------------------------------------------------------------------------------
local dailyPanel = makePanel("Daily", "📅 DAILY REWARD", Vector2.new(760, 360), Color3.fromRGB(255, 200, 80))
local dailyRow = new("Frame", { Size = UDim2.new(1, 0, 0, 150), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 30), BackgroundTransparency = 1, Parent = dailyPanel.Body }, {
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }),
})
local dailyInfo = label({ Size = UDim2.new(1, 0, 0, 24), Text = "", TextSize = 16, TextColor3 = Color3.fromRGB(255, 230, 180), Parent = dailyPanel.Body })
local claimButton = button("CLAIM!", GOLD, UDim2.fromOffset(220, 52), dailyPanel.Body, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 196), TextSize = 22 })
claimButton.Activated:Connect(function()
	if state and state.CanClaimDaily then
		invoke(Remotes.ClaimDaily)
		closePanels()
	else
		closePanels()
	end
end)
dailyPanel.Refresh = function()
	clear(dailyRow)
	local today = state.CanClaimDaily and state.DailyNext or state.DailyStreak
	local index = math.max(1, (today - 1) % #Config.Daily + 1)
	for i, reward in Config.Daily do
		local isToday = i == index
		local c = new("Frame", { Size = UDim2.fromOffset(92, 140), BackgroundColor3 = isToday and Color3.fromRGB(90, 70, 20) or CARD, LayoutOrder = i, Parent = dailyRow }, { corner(12), stroke(isToday and GOLD or GRAY, isToday and 3 or 2) })
		label({ Size = UDim2.new(1, 0, 0, 26), Position = UDim2.fromOffset(0, 6), Text = "Day " .. i, TextSize = 18, Parent = c })
		label({ Size = UDim2.new(1, 0, 0, 40), Position = UDim2.fromOffset(0, 38), Text = i == 7 and "💰" or "💰", TextSize = 32, Parent = c })
		label({ Size = UDim2.new(1, -6, 0, 50), Position = UDim2.fromOffset(3, 82), Text = reward.Coins .. " coins" .. (reward.XP and ("\n+" .. reward.XP .. " XP") or ""), TextSize = 14, TextWrapped = true, Parent = c })
	end
	if state.CanClaimDaily then
		dailyInfo.Text = "Day " .. state.DailyNext .. " of your streak! Missed a day? Your streak just waits for you." .. (state.VIP and " (VIP: +50% coins)" or "")
		claimButton.Text = "CLAIM!"
		claimButton.BackgroundColor3 = GOLD
	else
		dailyInfo.Text = "Claimed! Your streak: " .. state.DailyStreak .. " days. Come back tomorrow."
		claimButton.Text = "OK"
		claimButton.BackgroundColor3 = GRAY
	end
end

-- Friends: invite friends to the game, or challenge anyone in this server to a private 1v1 ------------------------
-- Block: their challenges never reach you again (also opens Roblox's own block prompt).
local blockedHere = {} -- [userId] = true
local function blockPlayer(other)
	blockedHere[other.UserId] = true
	Remotes.Block:FireServer("Add", other.UserId)
	pcall(game:GetService("StarterGui").SetCore, game:GetService("StarterGui"), "PromptBlockPlayer", other)
end
local SocialService = game:GetService("SocialService")
local partyMembers = {} -- names in your party (empty = no party)
local friendsPanel = makePanel("Friends", "👥 PLAY WITH FRIENDS", Vector2.new(620, 520), Color3.fromRGB(255, 160, 60))
local inviteButton = button("📨 INVITE FRIENDS", GREEN, UDim2.new(1, -20, 0, 52), friendsPanel.Body, { Position = UDim2.fromOffset(10, 4), TextSize = 20 })
function friendsPanel.CanInvite()
	local ok, can = pcall(SocialService.CanSendGameInviteAsync, SocialService, player)
	return ok and can == true
end

function friendsPanel.Invite(queueToken)
	local canInvite = friendsPanel.CanInvite()
	if queueToken then
		if queueToken ~= friendsPanel.QueueInviteToken or not friendsPanel.QueueInvite.Parent.Visible then
			return
		end
		friendsPanel.QueueInvite.Visible = canInvite and not friendsPanel.InviteUntil
	end
	if canInvite then
		-- The invite carries who sent it, so a NEW friend who joins pays out coins to both of you (server/Invites).
		local options = Instance.new("ExperienceInviteOptions")
		options.LaunchData = game:GetService("HttpService"):JSONEncode({ inv = player.UserId })
		options.PromptMessage = "Invite a friend: +" .. Config.InviteRewardCoins .. " coins when a new friend joins you!"
		pcall(SocialService.PromptGameInvite, SocialService, player, options)
	else
		toast("Invites aren't available right now.")
	end
end
inviteButton.Activated:Connect(function()
	friendsPanel.Invite()
end)
label({ Size = UDim2.new(1, -20, 0, 22), Position = UDim2.fromOffset(10, 62), Text = "🎁 A new friend joins you: you get +" .. Config.InviteRewardCoins .. " coins, they get +" .. Config.InviteWelcomeCoins .. "!", TextSize = 15, TextColor3 = Color3.fromRGB(140, 255, 170), Parent = friendsPanel.Body })
label({ Size = UDim2.new(1, -20, 0, 22), Position = UDim2.fromOffset(10, 86), Text = "👥 Party up (+10% Star XP together) or ⚔ challenge to a private 1v1:", TextSize = 15, TextColor3 = Color3.fromRGB(255, 225, 180), Parent = friendsPanel.Body })
local friendsList = scroller(friendsPanel.Body, UDim2.new(1, 0, 1, -116), UDim2.fromOffset(0, 114))
new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = friendsList })
friendsPanel.Refresh = function()
	clear(friendsList)
	local count = 0
	for _, other in Players:GetPlayers() do
		if other ~= player then
			count += 1
			local row = new("Frame", { Size = UDim2.new(1, -14, 0, 58), BackgroundColor3 = CARD, LayoutOrder = count, Parent = friendsList }, { corner(10) })
			label({ Size = UDim2.new(1, -390, 1, 0), Position = UDim2.fromOffset(14, 0), Text = other.DisplayName, TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
			local blockButton = button(blockedHere[other.UserId] and "Blocked" or "🚫 Block", GRAY, UDim2.fromOffset(92, 46), row, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -282, 0.5, 0), TextSize = 15 })
			local inParty = table.find(partyMembers, other.DisplayName) ~= nil
			local partyButton = button(inParty and "In party ✓" or "👥 Party", GREEN, UDim2.fromOffset(110, 46), row, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -166, 0.5, 0), TextSize = 16 })
			partyButton.Activated:Connect(function()
				if not inParty then
					Remotes.Challenge:FireServer("Party", other.UserId)
					partyButton.Text = "Sent ✓"
					partyButton.Active = false
				end
			end)
			blockButton.Activated:Connect(function()
				if not blockedHere[other.UserId] then
					blockPlayer(other)
					blockButton.Text = "Blocked"
				end
			end)
			local b = button("⚔ Challenge", RED, UDim2.fromOffset(150, 46), row, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), TextSize = 17 })
			b.Activated:Connect(function()
				Remotes.Challenge:FireServer("Send", other.UserId)
				b.Text = "Sent ✓"
				b.Active = false
			end)
		end
	end
	if count == 0 then
		label({ Size = UDim2.new(1, -14, 0, 80), Text = "Nobody else is here yet. Invite a friend!", TextSize = 18, TextWrapped = true, Parent = friendsList })
	end
end
Players.PlayerAdded:Connect(function()
	if openName == "Friends" then
		friendsPanel.Refresh()
	end
end)
Players.PlayerRemoving:Connect(function()
	if openName == "Friends" then
		task.defer(friendsPanel.Refresh)
	end
end)

-- Fighters (character select) ------------------------------------------------------------------------------
local fightersPanel = makePanel("Fighters", "🧑 FIGHTERS", Vector2.new(900, 620), Color3.fromRGB(255, 120, 60))
label({ Size = UDim2.new(1, 0, 0, 22), Text = "Pick who you fight as. Characters change your look and signature style, never your power.", TextSize = 14, TextColor3 = Color3.fromRGB(230, 225, 215), Parent = fightersPanel.Body })
local fightersGrid = scroller(fightersPanel.Body, UDim2.new(1, 0, 1, -28), UDim2.fromOffset(0, 28))
new("UIGridLayout", { CellSize = UDim2.fromOffset(196, 290), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = fightersGrid })
local spinning = {} -- preview models turning in their viewports
local function preview(parent, key)
	local vp = new("ViewportFrame", { Size = UDim2.new(1, -12, 0, 160), Position = UDim2.fromOffset(6, 6), BackgroundColor3 = Color3.fromRGB(24, 26, 36), Ambient = Color3.fromRGB(150, 150, 165), LightColor = Color3.fromRGB(255, 240, 225), LightDirection = Vector3.new(-1, -1, -1), Parent = parent }, { corner(10) })
	local icon = label({ Size = UDim2.fromScale(1, 1), Text = Config.Characters[key].Icon, TextSize = 80, Parent = vp })
	if Config.Characters[key].Kit then
		fightersPanel.Pending[key] = { Viewport = vp, Icon = icon }
	end
end

function fightersPanel.ShowPreview(vp, source)
	local model = source:Clone()
	local _, size = model:GetBoundingBox()
	model:PivotTo(CFrame.new())
	model.Parent = vp
	local cam = new("Camera", { FieldOfView = 32, Parent = vp })
	local dist = size.Y * 1.9 + 2
	cam.CFrame = CFrame.lookAt(Vector3.new(0, size.Y * 0.1, -dist), Vector3.new(0, size.Y * 0.02, 0))
	vp.CurrentCamera = cam
	table.insert(spinning, model)
end
fightersPanel.Refresh = function()
	clear(fightersGrid)
	fightersPanel.Pending = {}
	fightersPanel.NextCheck = os.clock() + 0.05 -- wait for grid layout
	spinning = {}
	for i, key in Config.CharacterOrder do
		local def = Config.Characters[key]
		local unlocked = state.Characters and state.Characters[key]
		local current = state.Character == key
		local c = card(fightersGrid, i, current and GOLD or (unlocked and Color3.fromRGB(90, 200, 140) or GRAY))
		preview(c, key)
		label({ Size = UDim2.new(1, -10, 0, 24), Position = UDim2.fromOffset(5, 170), Text = def.Icon .. " " .. def.Name, TextSize = 19, Font = Enum.Font.GothamBlack, Parent = c })
		label({ Size = UDim2.new(1, -14, 0, 44), Position = UDim2.fromOffset(7, 196), Text = def.Desc, TextSize = 12, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = Color3.fromRGB(205, 205, 220), Parent = c })
		local text, color
		if current then
			text, color = "PLAYING", GRAY
		elseif unlocked then
			text, color = "SELECT", GREEN
		elseif def.Unlock == "Coins" then
			text, color = "UNLOCK 💰" .. Format.Number(def.Price), GOLD:Lerp(Color3.new(0, 0, 0), 0.15)
		elseif def.Unlock == "Story" then
			text, color = "🔒 Story Ch. " .. def.Chapter, Color3.fromRGB(70, 70, 90)
		else
			text, color = "🔒 " .. Config.RankFor(def.Rank).Name .. " rank", Color3.fromRGB(70, 70, 90)
		end
		local b = button(text, color, UDim2.new(1, -12, 0, 44), c, { Position = UDim2.new(0, 6, 1, -50), TextSize = 14 })
		b.Activated:Connect(function()
			if not current then
				invoke(Remotes.SetCharacter, key)
			end
		end)
	end
end
RunService.RenderStepped:Connect(function(dt)
	if fightersPanel.Frame.Visible then
		if fightersPanel.Pending and next(fightersPanel.Pending) and os.clock() >= fightersPanel.NextCheck then
			fightersPanel.NextCheck = os.clock() + 0.1
			-- Grid layout settles after Refresh. Only load cards intersecting the scroll window.
			local top = fightersGrid.AbsolutePosition.Y
			local bottom = top + fightersGrid.AbsoluteWindowSize.Y
			local folder = player.PlayerGui:FindFirstChild("CharacterPreviews")
			local now = os.clock()
			for key, item in fightersPanel.Pending do
				local vp = item.Viewport
				local y = vp.AbsolutePosition.Y
				if item.Deadline and now >= item.Deadline then
					item.Deadline = nil -- timed out: keep the icon, and ask again next time the card is on screen
				end
				if vp.AbsoluteSize.Y > 0 and y < bottom and y + vp.AbsoluteSize.Y > top then
					local source = folder and folder:FindFirstChild(key)
					if source and #source:GetDescendants() >= (source:GetAttribute("PreviewSize") or math.huge) then
						fightersPanel.Pending[key] = nil
						fightersPanel.ShowPreview(vp, source)
						item.Icon:Destroy()
					elseif not item.Deadline then
						item.Deadline = now + 8
						Remotes.RequestPreview:FireServer(key)
					end
				end
			end
		end
		for _, model in spinning do
			if model.Parent then
				model:PivotTo(model:GetPivot() * CFrame.Angles(0, dt * 0.8, 0))
			end
		end
	end
end)

-- Ranked ----------------------------------------------------------------------------------------------------
local rankedPanel = makePanel("Ranked", "🏆 RANKED", Vector2.new(900, 520), Color3.fromRGB(230, 70, 90))
local ladder = new("Frame", { Size = UDim2.new(1, 0, 0, 150), BackgroundTransparency = 1, Parent = rankedPanel.Body }, {
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }),
})
new("UIScale", { Parent = ladder })
local rankHeader = label({ Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 160), Text = "", TextSize = 22, Font = Enum.Font.GothamBlack, Parent = rankedPanel.Body })
local rankBarBack = new("Frame", { Size = UDim2.new(0.8, 0, 0, 16), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 196), BackgroundColor3 = CARD, Parent = rankedPanel.Body }, { corner(8) })
local rankBarFill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GOLD, Parent = rankBarBack }, { corner(8) })
local rankStats = label({ Size = UDim2.new(1, 0, 0, 24), Position = UDim2.fromOffset(0, 220), Text = "", TextSize = 16, TextColor3 = Color3.fromRGB(220, 220, 235), Parent = rankedPanel.Body })
label({ Size = UDim2.new(0.9, 0, 0, 60), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 250), Text = "1v1 against real players: win +" .. Config.TrophyWin .. ", lose -" .. Config.TrophyLoss .. ". If nobody is online, you fight a ranked bot matched to your trophies for half trophies. Reach Gold to unlock Mecha!", TextSize = 14, TextWrapped = true, TextColor3 = Color3.fromRGB(200, 200, 215), Parent = rankedPanel.Body })
local rankPlay = button("PLAY RANKED ▶", Color3.fromRGB(220, 60, 80), UDim2.fromOffset(260, 56), rankedPanel.Body, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 320), TextSize = 22 })
rankPlay.Activated:Connect(function()
	closePanels()
	Remotes.Queue:FireServer("Ranked")
end)
rankedPanel.Refresh = function()
	clear(ladder)
	local current = Config.RankFor(state.Trophies)
	local nextRank = nil
	for i, r in Config.Ranks do
		local reached = state.Trophies >= r.Min
		if not nextRank and not reached then
			nextRank = r
		end
		local isCurrent = r == current
		local c = new("Frame", { Size = UDim2.fromOffset(120, isCurrent and 146 or 128), BackgroundColor3 = reached and r.Color:Lerp(Color3.new(0, 0, 0), 0.55) or CARD, LayoutOrder = i, Parent = ladder }, { corner(12), stroke(isCurrent and GOLD or (reached and r.Color or GRAY), isCurrent and 2.5 or 1.5) })
		label({ Size = UDim2.new(1, 0, 0, 60), Position = UDim2.fromOffset(0, 10), Text = r.Icon, TextSize = 48, TextTransparency = reached and 0 or 0.6, Parent = c })
		label({ Size = UDim2.new(1, 0, 0, 22), Position = UDim2.fromOffset(0, 74), Text = r.Name, TextSize = 16, Font = Enum.Font.GothamBlack, TextColor3 = reached and r.Color or GRAY, Parent = c })
		label({ Size = UDim2.new(1, 0, 0, 18), Position = UDim2.fromOffset(0, 98), Text = r.Min .. "+ 🏆", TextSize = 13, TextColor3 = Color3.fromRGB(200, 200, 215), Parent = c })
		if isCurrent then
			label({ Size = UDim2.new(1, 0, 0, 18), Position = UDim2.fromOffset(0, 120), Text = "YOU", TextSize = 14, TextColor3 = GOLD, Font = Enum.Font.GothamBlack, Parent = c })
		end
	end
	if nextRank then
		rankHeader.Text = current.Icon .. " " .. current.Name .. " · " .. state.Trophies .. " trophies · " .. (nextRank.Min - state.Trophies) .. " to " .. nextRank.Name
		rankBarFill.Size = UDim2.fromScale(math.clamp((state.Trophies - current.Min) / (nextRank.Min - current.Min), 0, 1), 1)
	else
		rankHeader.Text = current.Icon .. " " .. current.Name .. " · " .. state.Trophies .. " trophies · TOP RANK!"
		rankBarFill.Size = UDim2.fromScale(1, 1)
	end
	rankStats.Text = "Wins " .. state.Wins .. " · Losses " .. state.Losses .. " · Best streak " .. state.BestStreak .. " · KOs " .. state.KOs
	local vp = Workspace.CurrentCamera.ViewportSize
	ladder.UIScale.Scale = math.clamp((math.min(vp.X * 0.94, 900) - 30) / 800, 0.45, 1)
end

-- Left menu + Fight button ---------------------------------------------------------------------------------------------------
-- On touch screens the menu is 2 columns at the top-left, so it never covers the thumbstick
-- (bottom-left) and every button stays thumb-sized.
local touchMenu = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
-- One big MENU button (top-left) instead of a column of small tiles: it opens a grid of big, clearly
-- labeled cards. Few and big beats many and small (easier to read, easier to tap).
local menu = new("Frame", {
	Size = UDim2.fromOffset(150, 64),
	Position = UDim2.fromOffset(10, 8),
	BackgroundTransparency = 1,
	Parent = gui,
})
local menuButton = button("📋 MENU", Color3.fromRGB(60, 70, 110), UDim2.fromScale(1, 1), menu, { TextSize = 26 })
local menuDot = new("Frame", { Size = UDim2.fromOffset(20, 20), Position = UDim2.new(1, -14, 0, -6), BackgroundColor3 = RED, Visible = false, Parent = menuButton }, { corner(10), stroke(WHITE, 2) })
local menuPanel = makePanel("Menu", "📋 MENU", Vector2.new(820, 560), Color3.fromRGB(150, 170, 255))
menuPanel.Goal = label({
	Name = "Objective", Size = UDim2.new(1, 0, 0, 26), Text = "", TextColor3 = GOLD,
	TextScaled = true, TextWrapped = false, Visible = false, Parent = menuPanel.Body,
})
local menuGrid = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = menuPanel.Body }, {
	new("UIGridLayout", { CellSize = UDim2.new(0.2, -10, 0.333, -10), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }),
})
local dots = {}
local menuItems = {
	{ "Fighters", "🧑", "Fighters", Color3.fromRGB(255, 120, 60) },
	{ "Build", "🔧", "Build", Color3.fromRGB(255, 160, 50) },
	{ "Shop", "🛒", "Shop", PINK },
	{ "Quests", "📜", "Quests", GREEN },
	{ "Story", "📖", "Story", PURPLE },
	{ "StarRoad", "⭐", "Star Road", Color3.fromRGB(230, 180, 30) },
	{ "Ranked", "🏆", "Ranked", Color3.fromRGB(230, 70, 90) },
	{ "Controls", "🎮", "Controls", Color3.fromRGB(90, 120, 200) },
	{ "Help", "❓", "Help & Tour", ACCENT },
	{ "Collection", "📚", "Collection", Color3.fromRGB(80, 200, 170) },
	{ "Spin", "🎡", "Daily Spin", Color3.fromRGB(255, 120, 60) },
	{ "Emotes", "😀", "Emotes", Color3.fromRGB(255, 190, 60) },
	{ "Settings", "⚙️", "Settings", Color3.fromRGB(110, 115, 140) },
	{ "Daily", "📅", "Daily", Color3.fromRGB(255, 120, 60) },
}
for i, item in menuItems do
	local tile = button("", item[4], UDim2.fromScale(1, 1), menuGrid, { LayoutOrder = i, Visible = item[1] ~= "Daily" })
	label({ Size = UDim2.fromScale(1, 0.55), Position = UDim2.fromScale(0, 0.06), Text = item[2], TextScaled = true, Parent = tile })
	label({ Size = UDim2.new(1, -8, 0.3, 0), Position = UDim2.new(0, 4, 0.64, 0), Text = item[3], TextScaled = true, Font = Enum.Font.GothamBlack, Parent = tile })
	tile.Activated:Connect(function()
		if item[1] == "Spin" then
			closePanels()
			player:SetAttribute("OpenSpin", os.clock()) -- (Spin.client shows the spin screen)
		elseif item[1] == "Emotes" then
			closePanels()
			player:SetAttribute("OpenEmotes", os.clock()) -- (Club.client fans out the emote wheel)
		else
			openPanel(item[1])
		end
	end)
	dots[item[1]] = new("Frame", { Size = UDim2.fromOffset(22, 22), Position = UDim2.new(1, -16, 0, -6), BackgroundColor3 = RED, Visible = false, Parent = tile }, { corner(11), stroke(WHITE, 2) })
end
menuButton.Activated:Connect(function()
	if openName == "Menu" then
		closePanels()
	else
		openPanel("Menu")
	end
end)
-- The MENU button gets a red dot only when something inside is really ready to claim.
task.spawn(function()
	while true do
		task.wait(0.5)
		local any = false
		for _, d in dots do
			if d.Visible then
				any = true
			end
		end
		menuDot.Visible = any
	end
end)

-- Controls: button size, see-through, move buttons (drag), reset. Saved to your profile.
local HttpService = game:GetService("HttpService")
local controlsPanel = makePanel("Controls", "🎮 CONTROLS", Vector2.new(640, 520), Color3.fromRGB(120, 150, 230))
local function currentPrefs()
	local raw = player:GetAttribute("ControlsDraft") or player:GetAttribute("Controls")
	local ok, data = pcall(HttpService.JSONDecode, HttpService, raw or "{}")
	data = ok and type(data) == "table" and data or {}
	data.Size = data.Size or 1
	data.Opacity = data.Opacity or 0.1
	data.Offsets = data.Offsets or {}
	return data
end
local function savePrefs(prefs)
	player:SetAttribute("ControlsDraft", nil)
	local encoded = HttpService:JSONEncode(prefs)
	player:SetAttribute("Controls", encoded) -- show it right away
	task.spawn(function()
		pcall(Remotes.SetControls.InvokeServer, Remotes.SetControls, prefs)
	end)
end
local function row(y, title, getText, minus, plus)
	label({ Size = UDim2.new(0.5, 0, 0, 60), Position = UDim2.fromOffset(10, y), Text = title, TextSize = 26, TextXAlignment = Enum.TextXAlignment.Left, Parent = controlsPanel.Body })
	local value = label({ Size = UDim2.fromOffset(110, 60), Position = UDim2.new(1, -200, 0, y), Text = getText(), TextSize = 26, Parent = controlsPanel.Body })
	local m = button("−", GRAY, UDim2.fromOffset(70, 60), controlsPanel.Body, { Position = UDim2.new(1, -280, 0, y), TextSize = 34 })
	local p = button("+", GREEN, UDim2.fromOffset(70, 60), controlsPanel.Body, { Position = UDim2.new(1, -80, 0, y), TextSize = 34 })
	m.Activated:Connect(function()
		minus()
		value.Text = getText()
	end)
	p.Activated:Connect(function()
		plus()
		value.Text = getText()
	end)
	return value
end
local sizeValue = row(4, "Button size", function()
	return math.floor(currentPrefs().Size * 100 + 0.5) .. "%"
end, function()
	local prefs = currentPrefs()
	prefs.Size = math.max(0.7, prefs.Size - 0.1)
	savePrefs(prefs)
end, function()
	local prefs = currentPrefs()
	prefs.Size = math.min(1.5, prefs.Size + 0.1)
	savePrefs(prefs)
end)
local opacityValue = row(76, "See-through", function()
	return math.floor(currentPrefs().Opacity * 100 + 0.5) .. "%"
end, function()
	local prefs = currentPrefs()
	prefs.Opacity = math.max(0, prefs.Opacity - 0.1)
	savePrefs(prefs)
end, function()
	local prefs = currentPrefs()
	prefs.Opacity = math.min(0.8, prefs.Opacity + 0.1)
	savePrefs(prefs)
end)
local moveButton = button("✋ MOVE BUTTONS", ACCENT, UDim2.new(1, -20, 0, 64), controlsPanel.Body, { Position = UDim2.fromOffset(10, 156), TextSize = 24 })
local resetButton = button("↺ RESET LAYOUT", GRAY, UDim2.new(1, -20, 0, 56), controlsPanel.Body, { Position = UDim2.fromOffset(10, 230), TextSize = 22 })
label({ Size = UDim2.new(1, -20, 0, 60), Position = UDim2.fromOffset(10, 296), Text = "Hold the Heavy attack to charge a smash. Let go to swing!", TextSize = 20, TextWrapped = true, TextColor3 = GOLD, Parent = controlsPanel.Body })
local doneMoving = button("✅ DONE", GREEN, UDim2.fromOffset(200, 64), gui, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), TextSize = 28, Visible = false, ZIndex = 30 })
moveButton.Activated:Connect(function()
	closePanels()
	player:SetAttribute("EditControls", true)
	doneMoving.Visible = true
	toast("Drag the buttons where you like, then press DONE.")
end)
doneMoving.Activated:Connect(function()
	player:SetAttribute("EditControls", false)
	doneMoving.Visible = false
	savePrefs(currentPrefs())
	toast("Controls saved!")
end)
resetButton.Activated:Connect(function()
	local prefs = currentPrefs()
	prefs.Offsets = {}
	savePrefs(prefs)
	toast("Buttons are back in their spots.")
end)
controlsPanel.Refresh = function()
	sizeValue.Text = math.floor(currentPrefs().Size * 100 + 0.5) .. "%"
	opacityValue.Text = math.floor(currentPrefs().Opacity * 100 + 0.5) .. "%"
end

-- Shrink the tall menu and the wide Daily row on small (phone) screens so nothing is cut off.
local menuScale = new("UIScale", { Parent = menu })
local dailyScale = new("UIScale", { Parent = dailyRow })
local function fitScreen()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local vp = camera.ViewportSize
	menuScale.Scale = math.clamp(vp.Y / 700, 0.8, 1.15)
	dailyScale.Scale = math.clamp((math.min(vp.X * 0.94, 760) - 24) / 690, 0.4, 1)
	local width = gui.AbsoluteSize.X
	local left = math.ceil(150 * menuScale.Scale) + 24
	local below = width - left < 280
	local y = below and math.ceil(64 * menuScale.Scale) + 20 or 8
	left = below and 10 or left
	local fullW = math.min(320, math.max(0, width - left - 10))
	lobbyGoal.Position = UDim2.fromOffset(left, y)
	lobbyGoal.Size = UDim2.fromOffset(fullW, 46)
	eventChip.Size = UDim2.fromOffset(math.clamp(width - 20, 180, 330), 34)
	eventChip.Position = UDim2.new(1, -10, 0, width >= left + fullW + 354 and 8 or y + 56)
end
fitScreen()
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitScreen)
Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(fitScreen)
if Workspace.CurrentCamera then
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fitScreen)
end

local fightButton = button("⚔️ FIGHT!", RED, UDim2.fromOffset(210, 62), gui, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), TextSize = 28 })
-- PLAY screen: fighting-game style mode cards ---------------------------------------------------------------
local playPanel = makePanel("Play", "▶ PLAY", Vector2.new(1440, 470), Color3.fromRGB(255, 90, 120))
local playRow = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = playPanel.Body }, {
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 12), HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }),
})
new("UIScale", { Parent = playRow })
local modeInfo = {}
local function modeCard(order, icon, title, subtitle, top, bottom, fn)
	local c = new("TextButton", {
		Size = UDim2.fromOffset(220, 360),
		BackgroundColor3 = Color3.new(1, 1, 1),
		AutoButtonColor = true,
		Text = "",
		LayoutOrder = order,
		Parent = playRow,
	}, {
		corner(14),
		stroke(top:Lerp(Color3.new(1, 1, 1), 0.3), 1.5),
		new("UIGradient", { Rotation = 90, Color = ColorSequence.new(top, bottom) }),
	})
	label({ Size = UDim2.new(1, 0, 0, 110), Position = UDim2.fromOffset(0, 22), Text = icon, TextSize = 84, Parent = c })
	local titleLabel = label({ Size = UDim2.new(1, -20, 0, 34), Position = UDim2.fromOffset(10, 140), Text = title, TextSize = 28, TextScaled = true, Font = Enum.Font.GothamBlack, Parent = c })
	new("UITextSizeConstraint", { MaxTextSize = 28, Parent = titleLabel })
	label({ Size = UDim2.new(1, -24, 0, 70), Position = UDim2.fromOffset(12, 178), Text = subtitle, TextSize = 15, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = Color3.fromRGB(235, 235, 245), Parent = c })
	local info = label({ Size = UDim2.new(1, -24, 0, 24), Position = UDim2.new(0, 12, 1, -84), Text = "", TextSize = 15, TextColor3 = GOLD, Parent = c })
	local go = new("Frame", { Size = UDim2.new(1, -24, 0, 44), Position = UDim2.new(0, 12, 1, -56), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.55, Parent = c }, { corner(10) })
	label({ Size = UDim2.fromScale(1, 1), Text = "PLAY ▶", TextSize = 20, Font = Enum.Font.GothamBlack, Parent = go })
	c.Activated:Connect(function()
		Remotes.Track:FireServer("PlayClick", title) -- which card gets clicked (CTR)
		closePanels()
		sound(1.3, 0.4)
		fn()
	end)
	return info
end
modeInfo.Ranked = modeCard(1, "🏆", "RANKED", "1v1. Win trophies and climb from Bronze to Champion.", Color3.fromRGB(230, 70, 90), Color3.fromRGB(90, 20, 40), function()
	Remotes.Queue:FireServer("Ranked")
end)
modeInfo.FFA = modeCard(2, "💥", "QUICK MATCH", "Free-for-all, up to 4 fighters. Last one standing wins.", Color3.fromRGB(70, 140, 255), Color3.fromRGB(20, 40, 100), function()
	Remotes.Queue:FireServer("FFA")
end)
modeInfo.Modes = modeCard(3, "🎲", "MODES", "Boss Raid and more. One mode is featured each week for bonus XP.", Color3.fromRGB(255, 120, 40), Color3.fromRGB(110, 30, 10), function()
	openPanel("Modes")
end)
modeInfo.Story = modeCard(4, "📖", "STORY", "Dr. Junk stole every part in Mix City. Beat his bosses.", Color3.fromRGB(160, 90, 255), Color3.fromRGB(50, 20, 100), function()
	openPanel("Story")
end)
modeInfo.Friends = modeCard(0, "👥", "PLAY WITH A FRIEND", "Party up and queue together: +10% XP. Tag Team and Boss Raid are best with a friend!", Color3.fromRGB(70, 200, 120), Color3.fromRGB(15, 80, 45), function()
	openPanel("Friends")
end)
modeInfo.Training = modeCard(5, "🎯", "TRAINING", "Practice combos on dummies and watch the live sparring ring.", Color3.fromRGB(60, 190, 150), Color3.fromRGB(15, 70, 60), function()
	Remotes.Queue:FireServer("Training")
end)
playPanel.Refresh = function()
	local rank = Config.RankFor(state.Trophies)
	modeInfo.Ranked.Text = rank.Icon .. " " .. rank.Name .. " · " .. state.Trophies .. " 🏆"
	modeInfo.FFA.Text = "🔥 Win streak: " .. state.WinStreak
	modeInfo.Story.Text = "Chapter " .. math.min(state.StoryCleared + 1, #Config.Chapters) .. " of " .. #Config.Chapters
	modeInfo.Training.Text = "No pressure, no lives lost"
	modeInfo.Friends.Text = "👥 " .. (#Players:GetPlayers() - 1) .. " other players here"
	local modeNames = { Raid = "Boss Raid", Chaos = "Chaos FFA", KotH = "King of the Hill", Duo = "2v2 Teams", Tag = "Tag Team" }
	modeInfo.Modes.Text = modeNames[state.Featured] and ("⭐ " .. modeNames[state.Featured] .. ": +25% XP") or "👹 Boss Raid · 🌪️ Chaos · 👑 Hill"
	if state.Featured == "Ranked" or state.Featured == "FFA" then
		modeInfo[state.Featured].Text = "⭐ FEATURED: +25% XP"
	end
end
Remotes.FitRow(playRow, playPanel.Body, 1400, 372) -- 6 cards of 220 x 360

do -- (block keeps these names local to the Modes panel)
-- Modes: the rotating modes, each a big card. One mode is "featured" each week (+25% Star XP),
-- a real calendar rotation that is the same for everyone.
local modesPanel = makePanel("Modes", "🎲 MODES", Vector2.new(1400, 470), Color3.fromRGB(255, 120, 40)) -- 5 tiles x 260
local modesHeader = label({ Size = UDim2.new(1, 0, 0, 26), Text = "", TextSize = 18, TextColor3 = GOLD, Parent = modesPanel.Body })
local modesRow = new("Frame", { Size = UDim2.new(1, 0, 1, -34), Position = UDim2.fromOffset(0, 34), BackgroundTransparency = 1, Parent = modesPanel.Body }, {
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 12), HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }),
})
new("UIScale", { Parent = modesRow })
task.defer(Remotes.FitRow, modesRow, modesPanel.Body, 1360, 352, 34) -- 5 tiles of 260 x 340, under the 34 px header
local modeTiles = {}
local function modeTile(key, order, icon, title, subtitle, top, bottom, fn)
	local c = new("TextButton", {
		Size = UDim2.fromOffset(260, 340),
		BackgroundColor3 = Color3.new(1, 1, 1),
		AutoButtonColor = true,
		Text = "",
		LayoutOrder = order,
		Parent = modesRow,
	}, { corner(14), stroke(top:Lerp(Color3.new(1, 1, 1), 0.3), 1.5), new("UIGradient", { Rotation = 90, Color = ColorSequence.new(top, bottom) }) })
	label({ Size = UDim2.new(1, 0, 0, 100), Position = UDim2.fromOffset(0, 16), Text = icon, TextSize = 80, Parent = c })
	label({ Size = UDim2.new(1, -20, 0, 34), Position = UDim2.fromOffset(10, 122), Text = title, TextSize = 28, Font = Enum.Font.GothamBlack, Parent = c })
	label({ Size = UDim2.new(1, -24, 0, 80), Position = UDim2.fromOffset(12, 160), Text = subtitle, TextSize = 15, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = Color3.fromRGB(235, 235, 245), Parent = c })
	local badge = label({ Size = UDim2.new(1, -24, 0, 24), Position = UDim2.new(0, 12, 1, -84), Text = "", TextSize = 16, TextColor3 = GOLD, Parent = c })
	local go = new("Frame", { Size = UDim2.new(1, -24, 0, 44), Position = UDim2.new(0, 12, 1, -56), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.55, Parent = c }, { corner(10) })
	label({ Size = UDim2.fromScale(1, 1), Text = "PLAY ▶", TextSize = 20, Font = Enum.Font.GothamBlack, Parent = go })
	c.Activated:Connect(function()
		closePanels()
		sound(1.3, 0.4)
		fn()
	end)
	modeTiles[key] = badge
end
modeTile("Raid", 1, "👹", "BOSS RAID", "Team up (1-4 players) against Mega Clank: a giant boss with a health bar and 3 phases.", Color3.fromRGB(230, 80, 40), Color3.fromRGB(90, 20, 10), function()
	Remotes.Queue:FireServer("Raid")
end)
modeTile("Chaos", 2, "🌪️", "CHAOS FFA", "Up to 6 fighters. Weapons rain down and the floor turns to lava often.", Color3.fromRGB(170, 90, 255), Color3.fromRGB(50, 20, 100), function()
	Remotes.Queue:FireServer("Chaos")
end)
modeTile("KotH", 3, "👑", "KING OF THE HILL", "Stand alone in the glowing zone to score. First to 30 seconds wins!", Color3.fromRGB(240, 180, 40), Color3.fromRGB(110, 70, 10), function()
	Remotes.Queue:FireServer("KotH")
end)
modeTile("Duo", 4, "👥", "2v2 TEAMS", "Team up with a friend (or a bot). Party mates are always on the same team.", Color3.fromRGB(60, 200, 130), Color3.fromRGB(15, 80, 50), function()
	Remotes.Queue:FireServer("Duo")
end)
modeTile("Tag", 0, "🤝", "TAG TEAM", "Best with a friend! One of you fights, the other rests. TAG to swap in. Your team shares 4 lives.", Color3.fromRGB(60, 170, 255), Color3.fromRGB(15, 50, 110), function()
	Remotes.Queue:FireServer("Tag")
end)
modesPanel.Refresh = function()
	local featured = state.Featured
	local names = { Raid = "Boss Raid", FFA = "Quick Match", Ranked = "Ranked", Chaos = "Chaos FFA", KotH = "King of the Hill", Duo = "2v2 Teams", Tag = "Tag Team" }
	modesHeader.Text = "⭐ Featured this week: " .. (names[featured] or "?") .. " (+25% Star XP) · changes every Monday"
	for key, badge in modeTiles do
		badge.Text = key == featured and "⭐ FEATURED: +25% XP" or ""
	end
	if modeTiles.Raid.Text == "" then
		modeTiles.Raid.Text = "🏆 Boss trophies: " .. (state.BossWins or 0)
	end
end
end
-- The showcase stage (Showcase.client) opens panels through this.
do
	local bridge = new("BindableEvent", { Name = "OpenPanelBridge", Parent = screen })
	bridge.Event:Connect(function(name)
		if type(name) == "string" then
			openPanel(name)
		end
	end)
end

-- Settings: music on/off (moved off the screen into the menu).
do
	local panel = makePanel("Settings", "⚙️ SETTINGS", Vector2.new(560, 360), Color3.fromRGB(150, 155, 180))
	local music = button("", GREEN, UDim2.new(1, -40, 0, 90), panel.Body, { Position = UDim2.fromOffset(20, 20), TextSize = 32 })
	local function show()
		local off = player:GetAttribute("MusicMuted") == true
		music.Text = off and "🔇  Music: OFF" or "🔊  Music: ON"
		music.BackgroundColor3 = off and GRAY or GREEN
	end
	music.Activated:Connect(function()
		player:SetAttribute("MusicMuted", not (player:GetAttribute("MusicMuted") == true))
		show()
	end)
	panel.Refresh = show
	show()
end

-- Collection book: everything you can earn, what you have, and how to get the rest. Tap to wear.
do
	local CollectionLib = require(ReplicatedStorage.Shared.Collection)
	local panel = makePanel("Collection", "📚 COLLECTION", Vector2.new(980, 620), Color3.fromRGB(80, 200, 170))
	local header = label({ Size = UDim2.new(1, 0, 0, 30), Text = "", TextSize = 22, TextColor3 = GOLD, Font = Enum.Font.GothamBlack, Parent = panel.Body })
	local list = scroller(panel.Body, UDim2.new(1, 0, 1, -36), UDim2.fromOffset(0, 36))
	new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })
	local function wear(item)
		if item.Kind == "Trail" or item.Kind == "KOEffect" then
			invoke(Remotes.SetCosmetic, item.Kind, item.Key)
		elseif item.Kind == "Skin" then
			invoke(Remotes.SetCosmetic, "Skin", item.Key, item.Variant)
		elseif item.Kind == "Title" then
			invoke(Remotes.SetTitle, item.Key)
		elseif item.Kind == "Fighter" then
			invoke(Remotes.SetCharacter, item.Key)
		end
		sound(1.5, 0.4)
	end
	panel.Refresh = function()
		clear(list)
		local book = CollectionLib.Build(state)
		header.Text = "📚 " .. book.Owned .. " / " .. book.Total .. " collected"
		for s, section in book.Sections do
			label({ Size = UDim2.new(1, -14, 0, 28), Text = section.Title, TextSize = 19, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = s * 2 - 1, Parent = list })
			local grid = new("Frame", { Size = UDim2.new(1, -14, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = s * 2, Parent = list }, {
				new("UIGridLayout", { CellSize = UDim2.fromOffset(136, 148), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
			})
			for i, item in section.Items do
				local tile = new("TextButton", {
					Text = "",
					AutoButtonColor = item.Owned,
					BackgroundColor3 = item.Owned and CARD or Color3.fromRGB(24, 24, 30),
					LayoutOrder = i,
					Parent = grid,
				}, { corner(12), stroke(item.Equipped and GREEN or (item.Owned and (item.Color or ACCENT) or Color3.fromRGB(60, 60, 70)), item.Equipped and 3 or 1.5) })
				-- Locked items: a dark silhouette of the icon with a lock, and how to earn it.
				label({ Size = UDim2.new(1, 0, 0, 56), Position = UDim2.fromOffset(0, 6), Text = item.Icon, TextSize = 44, TextTransparency = item.Owned and 0 or 0.75, Parent = tile })
				if item.Color and item.Owned then
					new("Frame", { Size = UDim2.fromOffset(18, 18), Position = UDim2.new(1, -26, 0, 8), BackgroundColor3 = item.Color, Parent = tile }, { corner(9) })
				end
				if not item.Owned then
					label({ Size = UDim2.fromOffset(30, 30), Position = UDim2.new(1, -34, 0, 4), Text = "🔒", TextSize = 22, Parent = tile })
				end
				label({ Size = UDim2.new(1, -10, 0, 36), Position = UDim2.fromOffset(5, 62), Text = item.Name, TextSize = 15, TextWrapped = true, TextColor3 = item.Owned and WHITE or Color3.fromRGB(150, 150, 165), Parent = tile })
				local wearable = item.Kind ~= "Emote"
				local status = item.Equipped and "✅ Wearing" or (item.Owned and (wearable and "Tap to wear" or "✅ Unlocked") or item.How)
				label({ Size = UDim2.new(1, -10, 0, 44), Position = UDim2.fromOffset(5, 100), Text = status, TextSize = 13, TextWrapped = true, TextColor3 = item.Owned and GREEN:Lerp(WHITE, 0.3) or GOLD, Parent = tile })
				if item.Owned and wearable then
					tile.Activated:Connect(function()
						wear(item)
					end)
				end
			end
		end
	end
end

fightButton.Text = "▶ PLAY"
fightButton.Activated:Connect(function()
	if openName == "Play" then
		closePanels()
	else
		openPanel("Play")
	end
end)
-- New players (no fights yet): a big gold arrow bounces over PLAY and the button glows, so the next thing to
-- do is obvious without reading. Gone after the first match.
local playArrow = label({ Size = UDim2.fromOffset(110, 100), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -6), Text = "⬇", TextScaled = true, TextColor3 = GOLD, TextStrokeTransparency = 0, Visible = false, Parent = fightButton })
local playGlow = new("UIStroke", { Color = GOLD, Thickness = 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = fightButton })
task.spawn(function()
	local t = 0
	while true do
		local dt = task.wait(1 / 20)
		t += dt
		local newbie = state ~= nil and state.TutorialDone and (state.Wins or 0) + (state.Losses or 0) == 0 and openName ~= "Play"
		playArrow.Visible = newbie
		playGlow.Thickness = newbie and (3 + math.sin(t * 5) * 2) or 0
		if newbie then
			playArrow.Position = UDim2.new(0.5, 0, 0, -6 - math.abs(math.sin(t * 4)) * 14)
		end
	end
end)
local fightChoices =new("Frame", { Visible = false, Parent = gui }) -- (kept so older code paths stay valid)

local queueBar = new("Frame", { Size = UDim2.fromOffset(420, 56), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), BackgroundColor3 = BG, Visible = false, Parent = gui }, { corner(14), stroke(GOLD, 2) })
local queueText = label({ Size = UDim2.new(1, -130, 1, 0), Position = UDim2.fromOffset(12, 0), Text = "", TextSize = 17, TextXAlignment = Enum.TextXAlignment.Left, Parent = queueBar })
local leaveButton = button("Leave", RED, UDim2.fromOffset(100, 44), queueBar, { Position = UDim2.new(1, -110, 0.5, -22) })
leaveButton.Activated:Connect(function()
	Remotes.Queue:FireServer(nil)
end)

-- Center the touch target above the bar, between the movement and jump controls.
friendsPanel.QueueInvite = button("INVITE A FRIEND", GREEN, UDim2.fromOffset(164, 46), queueBar, {
	Position = UDim2.new(0.5, -82, 0, -54), TextSize = 15, Visible = false,
})
friendsPanel.SkipWait = button("Play with bots now", GREEN, UDim2.fromOffset(180, 46), queueBar, {
	Position = UDim2.new(0.5, -90, 0, -54), TextSize = 15, Visible = false,
})
friendsPanel.SkipWait.Activated:Connect(function()
	Remotes.Queue:FireServer("SkipInviteWait")
end)
friendsPanel.QueueInvite.Activated:Connect(function()
	if not queueBar.Visible or not friendsPanel.QueueInvite.Visible then
		return
	end
	Remotes.Track:FireServer("QueueInviteTap")
	friendsPanel.Invite(friendsPanel.QueueInviteToken)
end)

function friendsPanel.UpdateQueueInvite()
	friendsPanel.QueueInvite.Visible = false
	friendsPanel.QueueInviteToken = {}
	if queueMode == "FFA" or queueMode == "Ranked" then
		local token = friendsPanel.QueueInviteToken
		task.defer(function()
			if friendsPanel.CanInvite() and token == friendsPanel.QueueInviteToken then
				friendsPanel.QueueInvite.Visible = true
			end
		end)
	end
end

-- Pop-ups: celebrate, offer, revive, results ---------------------------------------------------------------------------------
local function popupFrame(color, height)
	return new("Frame", {
		Size = UDim2.fromOffset(440, height),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		BackgroundColor3 = BG,
		Visible = false,
		ZIndex = 30,
		Parent = gui,
	}, { corner(18), stroke(color, 3), new("UISizeConstraint", { MaxSize = Vector2.new(440, height) }) })
end

local popups = {}
popups.celebrate = popupFrame(GOLD, 280)
popups.celebrate.Size = UDim2.new(0.92, 0, 0, 280)
popups.celIcon = label({ Size = UDim2.new(1, 0, 0, 70), Position = UDim2.fromOffset(0, 10), Text = "", TextSize = 56, Parent = popups.celebrate })
popups.celTitle = label({ Size = UDim2.new(1, -20, 0, 40), Position = UDim2.fromOffset(10, 82), Text = "", TextSize = 30, TextColor3 = GOLD, Parent = popups.celebrate })
popups.celText = label({ Size = UDim2.new(1, -30, 0, 80), Position = UDim2.fromOffset(15, 124), Text = "", TextSize = 17, TextWrapped = true, Parent = popups.celebrate })
popups.celOk = button("AWESOME!", GREEN, UDim2.fromOffset(180, 46), popups.celebrate, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), TextSize = 20 })
popups.celQueue = {}
popups.celShowing = false
popups.celCurrent = nil
popups.celBlocked = function()
	return false
end -- set below: celebrations wait while the results screen is up
local function confetti()
	for _ = 1, 26 do
		local piece = new("Frame", {
			Size = UDim2.fromOffset(10, 14),
			Position = UDim2.new(math.random(), 0, 0, -20),
			BackgroundColor3 = Color3.fromHSV(math.random(), 0.8, 1),
			Rotation = math.random(0, 360),
			ZIndex = 35,
			Parent = gui,
		})
		TweenService:Create(piece, TweenInfo.new(1.4 + math.random(), Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.fromScale(piece.Position.X.Scale + (math.random() - 0.5) * 0.2, 1.1), Rotation = piece.Rotation + 360 }):Play()
		Debris:AddItem(piece, 3)
	end
end
local function showNextCelebration()
	popups.celShowing = false
	popups.celCurrent = nil
	if popups.celBlocked() or #popups.celQueue == 0 then
		popups.celebrate.Visible = false
		return
	end
	local card = table.remove(popups.celQueue, 1)
	card.short = card.short or #popups.celQueue > 0
	popups.celCurrent = card
	-- Each presentation gets a fresh token, even when replaying an interrupted card.
	local token = { started = os.clock() }
	popups.celShowing = token
	local item = card.message
	popups.celIcon.Text = item.Icon or "🎉"
	popups.celTitle.Text = item.Title or ""
	popups.celText.Text = item.Text or ""
	popups.celebrate.Visible = true
	confetti()
	sound(1.6, 0.6)
	task.delay(card.short and 2.5 or 6, function()
		if popups.celShowing == token then
			showNextCelebration()
		end
	end)
end
popups.celOk.Activated:Connect(function()
	if popups.celShowing then
		showNextCelebration()
	end
end)
local function celebrateMsg(msg)
	table.insert(popups.celQueue, { message = msg, short = popups.celShowing ~= false or #popups.celQueue > 0 })
	if not popups.celShowing then
		showNextCelebration()
	elseif not popups.celCurrent.short then
		-- A second message can arrive after the first timer has already started.
		popups.celCurrent.short = true
		local token = popups.celShowing
		task.delay(math.max(0, 2.5 - (os.clock() - token.started)), function()
			if popups.celShowing == token then
				showNextCelebration()
			end
		end)
	end
end

popups.offer = popupFrame(GREEN, 220)
popups.offer.Size = UDim2.new(0.92, 0, 0, 220)
popups.offerText = label({ Size = UDim2.new(1, -30, 0, 100), Position = UDim2.fromOffset(15, 16), Text = "", TextSize = 18, TextWrapped = true, Parent = popups.offer })
popups.offerBuy = button("", GREEN, UDim2.fromOffset(180, 48), popups.offer, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(0.5, -6, 1, -16) })
popups.offerNo = button("No thanks", GRAY, UDim2.fromOffset(150, 48), popups.offer, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0.5, 6, 1, -16) })
popups.offerData = nil
popups.offerBuy.Activated:Connect(function()
	popups.offer.Visible = false
	if popups.offerData then
		if popups.offerData.Kind == "Pass" then
			buyPass(popups.offerData.Key)
		else
			buyProduct(popups.offerData.Key)
		end
	end
end)
popups.offerNo.Activated:Connect(function()
	popups.offer.Visible = false
end)

popups.revive = popupFrame(Color3.fromRGB(110, 200, 255), 240)
popups.revive.Size = UDim2.new(0.92, 0, 0, 240)
popups.reviveText = label({ Size = UDim2.new(1, -30, 0, 120), Position = UDim2.fromOffset(15, 14), Text = "", TextSize = 18, TextWrapped = true, Parent = popups.revive })
popups.reviveBuy = button("💨 Second Wind (R$ " .. Config.Products.SecondWind.Price .. ")", Color3.fromRGB(60, 160, 230), UDim2.fromOffset(240, 48), popups.revive, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(0.5, 40, 1, -16), TextSize = 16 })
task.spawn(function() -- once the live Roblox price is in, show that one
	require(ReplicatedStorage.Shared.Prices).Apply()
	popups.reviveBuy.Text = "💨 Second Wind (R$ " .. Config.Products.SecondWind.Price .. ")"
end)
popups.reviveNo = button("No thanks", GRAY, UDim2.fromOffset(120, 48), popups.revive, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0.5, 48, 1, -16) })
popups.reviveBuy.Activated:Connect(function()
	Remotes.RequestState:FireServer("BuyingRevive") -- keeps the fight waiting while the buy window is open
	buyProduct("SecondWind")
end)
popups.reviveNo.Activated:Connect(function()
	Remotes.RequestState:FireServer("DeclineRevive")
	popups.revive.Visible = false
end)

-- Incoming challenge: Accept / No thanks (it quietly expires if ignored).
popups.challengePopup = popupFrame(Color3.fromRGB(255, 160, 60), 200)
popups.challengePopup.Size = UDim2.new(0.92, 0, 0, 200)
popups.challengeText = label({ Size = UDim2.new(1, -30, 0, 90), Position = UDim2.fromOffset(15, 14), Text = "", TextSize = 22, TextWrapped = true, Parent = popups.challengePopup })
popups.challengeYes = button("⚔ ACCEPT", GREEN, UDim2.fromOffset(170, 50), popups.challengePopup, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(0.5, -8, 1, -16), TextSize = 19 })
popups.challengeNo = button("No thanks", GRAY, UDim2.fromOffset(150, 50), popups.challengePopup, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0.5, 8, 1, -16), TextSize = 17 })
popups.challengeBlock = button("🚫 Block", GRAY, UDim2.fromOffset(96, 34), popups.challengePopup, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 10), TextSize = 14 })
popups.challengeFrom = nil
popups.challengeKind = "Challenge" -- or "Party" (same safe pop-up, different question)
popups.challengeToken = 0
popups.challengeBlock.Activated:Connect(function()
	popups.challengePopup.Visible = false
	local other = popups.challengeFrom and Players:GetPlayerByUserId(popups.challengeFrom)
	if other then
		Remotes.Challenge:FireServer(popups.challengeKind == "Party" and "PartyDecline" or "Decline", popups.challengeFrom)
		blockPlayer(other)
		toast(other.DisplayName .. " is blocked. You won't get their challenges.")
	end
end)
popups.challengeYes.Activated:Connect(function()
	popups.challengePopup.Visible = false
	if popups.challengeFrom then
		closePanels()
		Remotes.Challenge:FireServer(popups.challengeKind == "Party" and "PartyAccept" or "Accept", popups.challengeFrom)
	end
end)
popups.challengeNo.Activated:Connect(function()
	popups.challengePopup.Visible = false
	if popups.challengeFrom then
		Remotes.Challenge:FireServer(popups.challengeKind == "Party" and "PartyDecline" or "Decline", popups.challengeFrom)
	end
end)

-- Party bar (under MENU): who is in your party, and a button to leave.
local refreshPartyBar
do
local partyBar = new("Frame", { Size = UDim2.fromOffset(250, 46), Position = UDim2.fromOffset(10, 80), BackgroundColor3 = BG, BackgroundTransparency = 0.1, Visible = false, Parent = gui }, { corner(12), stroke(GREEN, 2) })
local partyText = label({ Size = UDim2.new(1, -60, 1, 0), Position = UDim2.fromOffset(10, 0), Text = "", TextSize = 15, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Parent = partyBar })
local partyLeave = button("Leave", RED, UDim2.fromOffset(52, 34), partyBar, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), TextSize = 13 })
partyLeave.Activated:Connect(function()
	Remotes.Challenge:FireServer("PartyLeave", 0)
end)
function refreshPartyBar()
	partyBar.Visible = #partyMembers >= 2 and match == nil and not player:GetAttribute("WinPopup") and not player:GetAttribute("AskShowing")
	partyText.Text = "👥 " .. table.concat(partyMembers, ", ") .. "\n<font color='#6CFF9A'>+10% Star XP together</font>"
	partyText.RichText = true
end
end

local RES_H = 410
local results = popupFrame(GOLD, RES_H)
results.Size = UDim2.new(0.92, 0, 0, RES_H)
do
	local resScale = new("UIScale", { Parent = results }) -- shrinks on short (phone) screens
	local celScale = new("UIScale", { Parent = popups.celebrate })
	local function fitResults()
		local h = gui.AbsoluteSize.Y
		celScale.Scale = math.clamp(h * 0.88 / 280, 0.6, 1)
		resScale.Scale = math.clamp(h * 0.88 / RES_H, 0.6, 1)
	end
	fitResults()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitResults)
end
local resTitle = label({ Size = UDim2.new(1, -20, 0, 56), Position = UDim2.fromOffset(10, 10), Text = "", TextSize = 42, Parent = results })
local resSub = label({ Size = UDim2.new(1, -20, 0, 24), Position = UDim2.fromOffset(10, 66), Text = "", TextSize = 17, TextColor3 = Color3.fromRGB(220, 220, 240), Parent = results })
local resUI = {} -- the results screen's count-up row and level bar
-- Big count-up row: coins and Star XP earned.
resUI.Coins = label({ Size = UDim2.new(0.5, -20, 0, 36), Position = UDim2.fromOffset(20, 96), Text = "", TextSize = 28, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, Parent = results })
resUI.XP = label({ Size = UDim2.new(0.5, -20, 0, 36), Position = UDim2.new(0.5, 0, 0, 96), Text = "", TextSize = 28, TextColor3 = Color3.fromRGB(255, 230, 110), TextXAlignment = Enum.TextXAlignment.Right, Parent = results })
-- Level bar that fills up (and flashes LEVEL UP when it tops out).
resUI.Level = label({ Size = UDim2.fromOffset(110, 24), Position = UDim2.fromOffset(20, 138), Text = "", TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left, Parent = results })
resUI.BarBack = new("Frame", { Size = UDim2.new(1, -150, 0, 18), Position = UDim2.fromOffset(130, 141), BackgroundColor3 = Color3.fromRGB(50, 52, 66), BorderSizePixel = 0, Parent = results }, { corner(9) })
resUI.Bar = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(255, 220, 80), BorderSizePixel = 0, Parent = resUI.BarBack }, { corner(9) })
resUI.LevelUp = label({ Size = UDim2.fromScale(1, 1), Text = "", TextSize = 16, Font = Enum.Font.GothamBlack, TextStrokeTransparency = 0.2, Parent = resUI.BarBack })
-- Share the scroll area between the match summary and optional quest details.
resUI.Details = new("ScrollingFrame", {
	Size = UDim2.new(1, -40, 0, 100), Position = UDim2.fromOffset(20, 170),
	BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4,
	CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollingDirection = Enum.ScrollingDirection.Y, Parent = results,
})
local resLines = label({ Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Text = "", TextSize = 19, RichText = true, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, TextXAlignment = Enum.TextXAlignment.Left, Parent = resUI.Details })
resUI.Toggle = button("Details", CARD, UDim2.fromOffset(100, 44), results, {
	Position = UDim2.new(1, -120, 0, 172), TextSize = 18, Visible = false,
})
function resUI.showDetails(expanded)
	resUI.Expanded = expanded
	resUI.Toggle.Text = expanded and "Back" or "Details"
	resUI.Details.CanvasPosition = Vector2.zero
	resLines.Text = expanded and resUI.Extra or resUI.Summary
end
resUI.Toggle.Activated:Connect(function()
	resUI.showDetails(not resUI.Expanded)
end)
popups.celBlocked = function()
	-- also wait out the loading screen and the intro tour (the UI is hidden then, so a card would be lost)
	return match ~= nil or results.Visible or player:GetAttribute("Loading") == true or player:GetAttribute("IntroPlaying") == true
end
function popups.celQueue.refresh(delaySeconds)
	if popups.celBlocked() then
		if popups.celShowing then
			table.insert(popups.celQueue, 1, popups.celCurrent)
			popups.celCurrent = nil
			popups.celShowing = false
			popups.celebrate.Visible = false
		end
	elseif not popups.celShowing and #popups.celQueue > 0 then
		task.delay(delaySeconds, function()
			if not popups.celShowing then
				showNextCelebration()
			end
		end)
	end
end
for _, attr in { "Loading", "IntroPlaying" } do
	player:GetAttributeChangedSignal(attr):Connect(function()
		popups.celQueue.refresh(0.8)
	end)
end
results:GetPropertyChangedSignal("Visible"):Connect(function()
	popups.celQueue.refresh(0.3)
end)
local resGoal, setResGoal = goalCard(results, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -72), Size = UDim2.new(1, -30, 0, 62) })
local resOk = button("LOBBY", GRAY, UDim2.fromOffset(150, 48), results, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0.5, 8, 1, -14), TextSize = 20 })
local resAgain = button("▶ PLAY AGAIN", GREEN, UDim2.fromOffset(200, 48), results, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(0.5, -8, 1, -14), TextSize = 20 })
-- What PLAY AGAIN does for this result (re-queue the same mode, next/retry story chapter). It runs
-- the moment you're back in the lobby, so one tap takes you straight into the next fight.
local againAction = nil
local pendingAgain = nil
resOk.Activated:Connect(function()
	results.Visible = false
	pendingAgain = nil
end)
resAgain.Activated:Connect(function()
	results.Visible = false
	pendingAgain = againAction
	if pendingAgain and not match then
		local fn = pendingAgain
		pendingAgain = nil
		task.delay(0.6, fn) -- let the trip home (respawn) finish first
	end
	-- Still in the arena: it runs once we're home. Forget it if that takes too long (something else happened).
	local token = pendingAgain
	task.delay(8, function()
		if pendingAgain == token then
			pendingAgain = nil
		end
	end)
end)
function resUI.hideInvite()
	resUI.Invite.Visible = false
	if player:GetAttribute("AskShowing") == "Invite" then
		player:SetAttribute("AskShowing", nil)
	end
end
resUI.Token = 0 -- on resUI, not a local: UI.client is at the 200-local register limit
resUI.InviteShows = 0
resUI.Invite = button("👋 Invite a friend: +" .. Config.InviteRewardCoins .. " coins for you, +" .. Config.InviteWelcomeCoins .. " for a new friend",
	GREEN, resGoal.Size, results, {
		AnchorPoint = resGoal.AnchorPoint, Position = resGoal.Position,
		Visible = false, TextWrapped = true, TextScaled = true,
	})
new("UITextSizeConstraint", { MaxTextSize = 18, Parent = resUI.Invite })
resUI.Invite.Activated:Connect(function()
	if not results.Visible or not resUI.Invite.Visible then
		return
	end
	resUI.InviteTapped = true
	resUI.hideInvite()
	resGoal.Visible = resGoal:GetAttribute("HasGoal") == true
	Remotes.Track:FireServer("InviteResultsTap", "win")
	friendsPanel.Invite()
end)
-- Numbers that count up (0 -> +50) with a little tick sound: earning feels like earning.
local function countUp(target, token, render)
	task.spawn(function()
		local steps = math.clamp(math.floor(target / 3), 1, 24)
		for i = 1, steps do
			if resUI.Token ~= token then
				return
			end
			render(math.floor(target * i / steps + 0.5))
			if i % 3 == 0 then
				sound(1.4 + i / steps * 0.6, 0.15)
			end
			task.wait(0.9 / steps)
		end
		render(target)
	end)
end
-- The level bar fills from where it was; on a level up it tops out, flashes, then fills the new level.
local function animateLevel(before, after, token)
	if not before or not after then
		resUI.Level.Visible, resUI.BarBack.Visible = false, false
		return
	end
	resUI.Level.Visible, resUI.BarBack.Visible = true, true
	resUI.LevelUp.Text = ""
	resUI.Level.Text = "⭐ Level " .. before.Tier
	resUI.Bar.Size = UDim2.fromScale(math.clamp(before.XP / math.max(before.Need, 1), 0, 1), 1)
	task.spawn(function()
		task.wait(0.4)
		if after.Tier > before.Tier then
			local t1 = TweenService:Create(resUI.Bar, TweenInfo.new(0.7, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(1, 1) })
			t1:Play()
			t1.Completed:Wait()
			if resUI.Token ~= token then
				return
			end
			resUI.LevelUp.Text = "LEVEL UP!"
			resUI.Level.Text = "⭐ Level " .. after.Tier
			sound(2, 0.5)
			task.wait(0.6)
			resUI.Bar.Size = UDim2.fromScale(0, 1)
		end
		if resUI.Token ~= token then
			return
		end
		local k = after.Need > 0 and math.clamp(after.XP / after.Need, 0, 1) or 1
		TweenService:Create(resUI.Bar, TweenInfo.new(0.7, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(k, 1) }):Play()
	end)
end
local function showResults(msg)
	resUI.Token += 1
	local token = resUI.Token
	local lines, extra = {}, {}
	resUI.Coins.TextScaled = msg.CoinEventMult ~= nil
	resUI.Coins.Text, resUI.XP.Text = "", ""
	if (msg.Coins or 0) > 0 then
		countUp(msg.Coins, token, function(n)
			resUI.Coins.Text = "💰 +" .. Format.Number(n) .. (msg.CoinEventMult and (" x" .. msg.CoinEventMult .. " event") or "")
		end)
	end
	if (msg.XP or 0) > 0 then
		countUp(msg.XP, token, function(n)
			resUI.XP.Text = "+" .. n .. " ⭐ XP"
		end)
	end
	animateLevel(msg.Before, msg.After, token)
	resUI.hideInvite()
	local resultGoal = Goals.Pick(state)
	setResGoal(resultGoal)
	resGoal.Visible = resGoal:GetAttribute("HasGoal") == true
	if state and state.DailyNext then
		local today = state.DailyNext
		local reward = Config.Daily[today % #Config.Daily + 1]
		if state.CanClaimDaily then
			local current = Config.Daily[(today - 1) % #Config.Daily + 1]
			table.insert(extra, "<font size='16'>🎁 Claim " .. current.Coins .. " coins at the lobby chest! Come back tomorrow for " .. reward.Coins .. ".</font>")
		else
			local nextDay = today + 1
			table.insert(extra, "📅 Tomorrow: Day " .. nextDay .. " = 💰 " .. reward.Coins .. (reward.XP and (" + ⭐ " .. reward.XP .. " XP") or ""))
		end
	end
	if msg.Story then
		resTitle.Text = msg.Won and "CHAPTER CLEARED!" or "DEFEATED"
		resTitle.TextColor3 = msg.Won and GOLD or RED
		resSub.Text = "Chapter " .. msg.Chapter .. ": " .. msg.ChapterName
		if msg.Won then
			if msg.Part then
				local part = Config.Parts[msg.Part]
				table.insert(lines, part.Icon .. " <font color='#FFD23C'>NEW PART: " .. part.Name .. "</font>")
			end
		else
			table.insert(lines, "No worries! Retry the chapter anytime from the Story menu.")
			table.insert(lines, "Tip: try a different part combo in the Build menu.")
		end
	else
		if msg.Raid then
			resTitle.Text = msg.Won and "BOSS DEFEATED!" or "THE BOSS WON"
			resTitle.TextColor3 = msg.Won and GOLD or RED
		elseif msg.Won then
			resTitle.Text = "VICTORY!"
			resTitle.TextColor3 = GOLD
		elseif msg.Of > 2 then
			resTitle.Text = "#" .. msg.Place .. " of " .. msg.Of
			resTitle.TextColor3 = msg.Place == 2 and Color3.fromRGB(200, 210, 230) or WHITE
		else
			resTitle.Text = "DEFEAT"
			resTitle.TextColor3 = RED
		end
		resSub.Text = msg.Raid and ("👹 Boss Raid · " .. msg.Of .. (msg.Of == 1 and " hero" or " heroes") .. " · you hit for " .. (msg.BossDamage or 0))
			or msg.Private and "Friendly challenge · 60% rewards, no trophies"
			or ((msg.Ranked and "1v1 Ranked" or "Casual") .. (msg.RankedBot and " · vs a ranked bot (half trophies)" or (msg.Bots and " · vs bots (60% rewards, no trophies)" or "")))
		if msg.Raid and msg.Won then
			table.insert(lines, "<font color='#FFD23C'>🏆 Boss trophies: " .. (msg.BossWins or 1) .. "</font>")
		end
		if msg.Featured then
			table.insert(lines, "<font color='#FFD23C'>⭐ Featured mode: +25% Star XP</font>")
		end
		if msg.Hill then
			table.insert(lines, "👑 Time on the hill: " .. msg.Hill .. "s")
		end
		if msg.Team then
			table.insert(lines, (msg.Team == "Red" and "🔴 RED team" or "🔵 BLUE team") .. (msg.Won and " wins!" or " lost this one."))
		end
		if msg.PartyBonus then
			table.insert(lines, "<font color='#6CFF9A'>👥 Party bonus: +10% Star XP</font>")
		end
		if msg.PartyQuest then
			table.insert(extra, "👥 Party quest: " .. msg.PartyQuest.Count .. "/" .. msg.PartyQuest.Goal .. " matches together" .. (msg.PartyQuest.Done and " ✅" or ""))
		end
		if msg.Rookie then
			table.insert(lines, "<font color='#8CF0FF'>🐣 ROOKIE BONUS: 2x Star XP (match " .. msg.Rookie.Match .. " of " .. msg.Rookie.Of .. ")</font>")
		end
		if (msg.StreakBonus or 0) > 0 then
			table.insert(lines, "🔥 +" .. math.floor(msg.StreakBonus * 100 + 0.5) .. "% streak bonus on coins")
		end
		-- Keep individual quest updates available behind Details.
		for _, q in msg.Ticks or {} do
			local done = q.To >= q.Goal
			table.insert(extra, (done and "<font color='#6CFF9A'>✅ " or "📜 ") .. q.Text .. ": " .. q.To .. "/" .. q.Goal .. (done and " DONE!</font>" or ""))
		end
		if msg.FriendBonus then
			table.insert(lines, "👥 +20% coins for playing with a friend!")
		end
		table.insert(lines, "💥 KOs: " .. msg.KOs)
		if msg.Ranked then
			local delta = msg.Trophies
			table.insert(lines, (delta >= 0 and "<font color='#6CFF9A'>🏆 +" .. delta or "<font color='#FF7A7A'>🏆 " .. delta) .. " trophies</font> · " .. msg.Rank)
		end
		if msg.Won and msg.Streak >= 2 then
			table.insert(lines, "🔥 " .. msg.Streak .. " wins in a row!")
		end
	end
	-- PLAY AGAIN: same queue for matches, next chapter (or a retry) for story. Private matches just close.
	againAction = nil
	if msg.Story then
		local nextChapter = msg.Won and msg.Chapter + 1 or msg.Chapter
		if Config.Chapters[nextChapter] then
			resAgain.Text = msg.Won and "▶ NEXT CHAPTER" or "▶ TRY AGAIN"
			againAction = function()
				invoke(Remotes.StartStory, nextChapter)
			end
		end
	elseif msg.Mode == "Ranked" or msg.Mode == "FFA" or msg.Mode == "Raid" or msg.Mode == "Chaos" or msg.Mode == "KotH" or msg.Mode == "Duo" or msg.Mode == "Tag" then
		resAgain.Text = "▶ PLAY AGAIN"
		local mode = msg.Mode
		againAction = function()
			Remotes.Queue:FireServer(mode)
		end
	end
	resAgain.Visible = againAction ~= nil
	resOk.AnchorPoint = againAction and Vector2.new(0, 1) or Vector2.new(0.5, 1)
	resOk.Position = againAction and UDim2.new(0.5, 8, 1, -14) or UDim2.new(0.5, 0, 1, -14)
	resUI.Summary = table.concat(lines, "\n")
	resUI.Extra = table.concat(extra, "\n")
	resUI.Toggle.Visible = #extra > 0
	resUI.Details.Size = UDim2.new(1, #extra > 0 and -152 or -40, 0, 100)
	resUI.showDetails(false)
	results.Visible = true
	-- Only public queues offer a replay outside Story. Offer an invite only when the goal slot is empty.
	if msg.Won and againAction and not resultGoal and not msg.Story and not msg.Private and not resUI.InviteTapped and resUI.InviteShows < 3 then
		task.spawn(function()
			if friendsPanel.CanInvite() and resUI.Token == token and results.Visible and not resGoal.Visible then
				resUI.InviteShows += 1
				player:SetAttribute("AskShowing", "Invite")
				resUI.Invite.Visible = true
			end
		end)
	end
	sound(msg.Won and 1.6 or 0.8, 0.6)
	if msg.Won then
		confetti()
	end
	task.delay(againAction and 14 or 8, function()
		if resUI.Token == token then
			results.Visible = false
		end
	end)
end

-- Story dialogue -----------------------------------------------------------------------------------------------------
local letterTop = new("Frame", { Size = UDim2.new(1, 0, 0, 60), Position = UDim2.fromOffset(0, -60), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, Visible = false, ZIndex = 20, Parent = gui })
local dialogueBox = new("TextButton", {
	Size = UDim2.new(0.9, 0, 0, 160),
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -20),
	BackgroundColor3 = BG,
	BackgroundTransparency = 0.05,
	Text = "",
	AutoButtonColor = false,
	Visible = false,
	ZIndex = 21,
	Parent = gui,
}, { corner(18), stroke(WHITE, 3), new("UISizeConstraint", { MaxSize = Vector2.new(820, 160) }) })
local portrait = label({ Size = UDim2.fromOffset(110, 110), Position = UDim2.fromOffset(18, 24), Text = "", TextSize = 64, BackgroundTransparency = 0, BackgroundColor3 = CARD, ZIndex = 22, Parent = dialogueBox })
corner(55).Parent = portrait
local portraitStroke = stroke(WHITE, 4)
portraitStroke.Parent = portrait
local speakerName = label({ Size = UDim2.new(1, -170, 0, 30), Position = UDim2.fromOffset(146, 14), Text = "", TextSize = 24, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 22, Parent = dialogueBox })
local speechText = label({ Size = UDim2.new(1, -170, 0, 90), Position = UDim2.fromOffset(146, 46), Text = "", TextSize = 20, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 22, Parent = dialogueBox })
label({ Size = UDim2.fromOffset(240, 18), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -8), Text = "Click / tap / Space to continue ▶", TextSize = 13, TextColor3 = Color3.fromRGB(180, 180, 210), TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 22, Parent = dialogueBox })
local skipButton = button("Skip ⏭", GRAY, UDim2.fromOffset(90, 34), gui, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 8), Visible = false, ZIndex = 23 })

local dialogueLines, dialogueIndex = nil, 0
local typing = false
local typeToken = 0

local function finishDialogue()
	dialogueLines = nil
	dialogueBox.Visible = false
	letterTop.Visible = false
	skipButton.Visible = false
	Remotes.DialogueDone:FireServer()
end

local function showLine()
	local line = dialogueLines[dialogueIndex]
	local speaker = Config.Speakers[line.Speaker] or { Name = line.Speaker, Icon = "💬", Color = WHITE }
	local name = speaker.Name
	if line.Speaker == "You" then
		name = player.DisplayName
	end
	portrait.Text = speaker.Icon
	portraitStroke.Color = speaker.Color
	speakerName.Text = name
	speakerName.TextColor3 = speaker.Color
	speechText.Text = line.Text
	speechText.MaxVisibleGraphemes = 0
	typing = true
	typeToken += 1
	local token = typeToken
	sound(1.3, 0.25)
	task.spawn(function()
		local total = utf8.len(line.Text) or #line.Text
		local shown = 0
		while shown < total and typeToken == token do
			shown += 2
			speechText.MaxVisibleGraphemes = shown
			task.wait(1 / 45)
		end
		if typeToken == token then
			speechText.MaxVisibleGraphemes = -1
			typing = false
		end
	end)
end

local function advance()
	if not dialogueLines then
		return
	end
	if typing then
		typeToken += 1
		typing = false
		speechText.MaxVisibleGraphemes = -1
		return
	end
	dialogueIndex += 1
	if dialogueIndex > #dialogueLines then
		finishDialogue()
	else
		showLine()
	end
end

dialogueBox.Activated:Connect(advance)
skipButton.Activated:Connect(function()
	if dialogueLines then
		typeToken += 1
		finishDialogue()
	end
end)
UserInputService.InputBegan:Connect(function(input, processed)
	if processed or not dialogueLines then
		return
	end
	local key = input.KeyCode
	if key == Enum.KeyCode.Space or key == Enum.KeyCode.Return or key == Enum.KeyCode.R or key == Enum.KeyCode.ButtonA then
		advance()
	end
end)

Remotes.Dialogue.OnClientEvent:Connect(function(payload)
	closePanels()
	dialogueLines = payload.Lines
	dialogueIndex = 1
	if #dialogueLines == 0 then
		finishDialogue()
		return
	end
	dialogueBox.Visible = true
	letterTop.Visible = true
	letterTop.Position = UDim2.fromOffset(0, -60)
	skipButton.Visible = true
	showLine()
end)

-- Fight HUD -----------------------------------------------------------------------------------------------------------
local hud = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, Parent = gui })
local timerLabel = label({ Size = UDim2.fromOffset(160, 44), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6), Text = "", TextSize = 34, TextStrokeTransparency = 0.2, Parent = hud })
local bannerLabel = label({ Size = UDim2.fromOffset(600, 30), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 50), Text = "", TextSize = 22, TextColor3 = GOLD, TextStrokeTransparency = 0.2, Parent = hud })
new("UITextSizeConstraint", { MinTextSize = 18, MaxTextSize = 24, Parent = bannerLabel })
local bigLabel = label({ Size = UDim2.fromOffset(600, 140), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.4), Text = "", TextSize = 110, TextStrokeTransparency = 0, TextColor3 = GOLD, Parent = hud })
local splash = label({ Size = UDim2.fromOffset(700, 120), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.32), Text = "", TextSize = 90, TextStrokeTransparency = 0, TextTransparency = 1, TextStrokeColor3 = Color3.new(0, 0, 0), Parent = hud })
local cardsRow = new("Frame", { Size = UDim2.new(1, -20, 0, 96), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10), BackgroundTransparency = 1, Parent = hud }, {
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }),
})
local hint = label({ Size = UDim2.fromOffset(700, 20), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -112), Text = "Click jab · E heavy · Q special · R super · F dodge · Space jump · S drop", TextSize = 14, TextColor3 = Color3.fromRGB(220, 220, 240), TextStrokeTransparency = 0.4, Parent = hud })
local cards = {} -- { Model, Percent, Stocks, Frame }

-- 1v1 versus bars (Street Fighter style): you on the left, the opponent on the right, with a
-- damage bar that fills red as their % climbs, stocks and the Super meter under each bar.
local versus = new("Frame", { Size = UDim2.new(1, 0, 0, 110), BackgroundTransparency = 1, Visible = false, Parent = hud })
local roundLabel = label({ Size = UDim2.fromOffset(500, 50), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.26), Text = "", TextSize = 46, TextColor3 = WHITE, TextStrokeTransparency = 0, Parent = hud })
local flashFrame = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, ZIndex = 50, Parent = screen }) -- whole screen, top bar too
local function versusSide(right)
	local anchor = right and Vector2.new(1, 0) or Vector2.new(0, 0)
	local pos = right and UDim2.new(1, -16, 0, 12) or UDim2.fromOffset(16, 12)
	local align = right and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left
	local root = new("Frame", { Size = UDim2.new(0.38, 0, 0, 112), AnchorPoint = anchor, Position = pos, BackgroundTransparency = 1, Parent = versus })
	local name = label({ Size = UDim2.new(1, 0, 0, 22), Text = "", TextSize = 20, TextXAlignment = align, TextStrokeTransparency = 0.3, Parent = root })
	local track = new("Frame", { Size = UDim2.new(1, 0, 0, 26), Position = UDim2.fromOffset(0, 24), BackgroundColor3 = Color3.fromRGB(20, 22, 30), BackgroundTransparency = 0.1, Parent = root }, {
		corner(6),
		stroke(Color3.new(1, 1, 1), 2),
	})
	local fill = new("Frame", { Size = UDim2.fromScale(0, 1), AnchorPoint = anchor, Position = right and UDim2.fromScale(1, 0) or UDim2.fromScale(0, 0), BackgroundColor3 = GOLD, BorderSizePixel = 0, Parent = track }, {
		corner(6),
		new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(170, 170, 170)) }),
	})
	local staminaTrack = new("Frame", { Size = UDim2.new(0.7, 0, 0, 7), AnchorPoint = anchor, Position = UDim2.new(right and 1 or 0, 0, 0, 53), BackgroundColor3 = Color3.fromRGB(25, 30, 40), Parent = root }, { corner(3) })
	local stamina = new("Frame", { Size = UDim2.fromScale(1, 1), AnchorPoint = anchor, Position = right and UDim2.fromScale(1, 0) or UDim2.fromScale(0, 0), BackgroundColor3 = Color3.fromRGB(80, 220, 140), BorderSizePixel = 0, Parent = staminaTrack }, { corner(3) })
	local percent = label({ Size = UDim2.fromOffset(120, 40), AnchorPoint = anchor, Position = UDim2.new(right and 1 or 0, 0, 0, 60), Text = "0%", TextSize = 36, TextXAlignment = align, TextStrokeTransparency = 0.2, Parent = root })
	local stocks = label({ Size = UDim2.fromOffset(120, 22), AnchorPoint = anchor, Position = UDim2.new(right and 1 or 0, right and -124 or 124, 0, 68), Text = "", TextSize = 20, TextColor3 = GOLD, TextXAlignment = align, Parent = root })
	local superTrack = new("Frame", { Size = UDim2.new(0.55, 0, 0, 10), AnchorPoint = anchor, Position = UDim2.new(right and 1 or 0, 0, 0, 100), BackgroundColor3 = Color3.fromRGB(30, 30, 40), Parent = root }, { corner(5) })
	local superFill = new("Frame", { Size = UDim2.fromScale(0, 1), AnchorPoint = anchor, Position = right and UDim2.fromScale(1, 0) or UDim2.fromScale(0, 0), BackgroundColor3 = Color3.fromRGB(255, 150, 30), BorderSizePixel = 0, Parent = superTrack }, { corner(5) })
	local superText = label({ Size = UDim2.fromOffset(110, 14), AnchorPoint = anchor, Position = UDim2.new(right and 0.45 or 0.55, right and -6 or 6, 0, 98), Text = "SUPER", TextSize = 12, TextColor3 = Color3.fromRGB(255, 180, 80), TextXAlignment = align, Parent = root })
	return { Name = name, Fill = fill, Percent = percent, Stocks = stocks, Super = superFill, SuperText = superText, Stamina = stamina }
end
local vsLeft, vsRight = versusSide(false), versusSide(true)
local vsModels = {}

-- Guided first fight: one big step card at the top (short words for kids) and a Skip button.
local touchOnlyDevice = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local tutorialCard = new("Frame", {
	Size = UDim2.fromOffset(600, 132),
	-- PC: bottom center, under the fighters. Touch: the bottom belongs to the thumbstick and the move buttons
	-- (the card covered Dodge on iPad), and the middle belongs to the fighters (on a phone the card hid your
	-- own fighter), so it sits above the two health bars.
	AnchorPoint = touchOnlyDevice and Vector2.new(0.5, 0) or Vector2.new(0.5, 1),
	Position = touchOnlyDevice and UDim2.fromOffset(0, 4) + UDim2.fromScale(0.5, 0) or UDim2.new(0.5, 0, 1, -18),
	BackgroundColor3 = BG,
	BackgroundTransparency = 0.08,
	Visible = false,
	Parent = gui,
}, { corner(16), stroke(GOLD, 3), new("UIScale", {}) })
local tutStep = label({ Size = UDim2.new(1, -150, 0, 20), Position = UDim2.fromOffset(18, 10), Text = "", TextSize = 15, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, Parent = tutorialCard })
local tutTitle = label({ Size = UDim2.new(1, -150, 0, 40), Position = UDim2.fromOffset(18, 30), Text = "", TextSize = 32, TextXAlignment = Enum.TextXAlignment.Left, Parent = tutorialCard })
local tutHow = label({ Size = UDim2.new(1, -150, 0, 26), Position = UDim2.fromOffset(18, 72), Text = "", TextSize = 20, TextWrapped = true, TextColor3 = Color3.fromRGB(220, 225, 245), TextXAlignment = Enum.TextXAlignment.Left, Parent = tutorialCard })
local tutBarBack = new("Frame", { Size = UDim2.new(1, -36, 0, 10), Position = UDim2.new(0, 18, 1, -20), BackgroundColor3 = Color3.fromRGB(40, 42, 56), Parent = tutorialCard }, { corner(5) })
local tutBar = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GREEN, Parent = tutBarBack }, { corner(5) })
local tutSkip = button("Skip ⏭", GRAY, UDim2.fromOffset(116, 48), tutorialCard, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 14), TextSize = 18 })
tutSkip.Activated:Connect(function()
	tutorialCard.Visible = false
	Remotes.RequestState:FireServer("SkipTutorial")
end)
local function fitTutorial()
	local camera = Workspace.CurrentCamera
	if camera then
		local width = camera.ViewportSize.X
		local scale = math.clamp(touchOnlyDevice and (width - 24) / 640 or width * 0.56 / 600, 0.5, 1)
		tutorialCard.UIScale.Scale = scale
		tutSkip.Size = UDim2.fromOffset(116, math.max(48, math.ceil(44 / scale)))
		-- Reserve the full 140px intro height so the bars stay still during the tween.
		versus.Position = UDim2.fromOffset(0, touchOnlyDevice and tutorialCard.Visible and math.ceil(140 * scale) or 0)
	end
end
fitTutorial()
tutorialCard:GetPropertyChangedSignal("Visible"):Connect(fitTutorial)
if Workspace.CurrentCamera then
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fitTutorial)
end
-- "+25 💰" pops on the card when a step is done (the coins are real; the coin counter goes up too).
local tutCoins = label({ Size = UDim2.fromOffset(116, 34), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 68), Text = "", TextSize = 26, TextColor3 = GOLD, TextStrokeTransparency = 0.2, Visible = false, Parent = tutorialCard })
local tutCoinsScale = new("UIScale", { Parent = tutCoins })
function popups.coinPop(target, scale, text)
	target.Text = text
	target.Visible = true
	scale.Scale = 0.4
	TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.15 }):Play()
	sound(2.2, 0.4)
end
local function showTutorialStep(msg)
	tutorialCard.Visible = true
	if msg.Coins then
		popups.coinPop(tutCoins, tutCoinsScale, "+" .. msg.Coins .. " 💰")
		task.delay(1.6, function()
			tutCoins.Visible = false
		end)
	end
	tutStep.Text = "STEP " .. msg.Step .. " OF " .. msg.Total
	tutTitle.Text = msg.Title .. (msg.Goal and ("  " .. (msg.Count or 0) .. "/" .. msg.Goal) or "")
	tutHow.Text = touchOnlyDevice and msg.Touch or msg.Pc
	TweenService:Create(tutBar, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { Size = UDim2.fromScale((msg.Step - 1) / msg.Total, 1) }):Play()
	tutorialCard.Size = UDim2.fromOffset(640, 140)
	TweenService:Create(tutorialCard, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(600, 132) }):Play()
	sound(1.6, 0.35)
end

local splashToken = 0
local function showSplash(text, color)
	splashToken += 1
	local token = splashToken
	splash.Text = text
	splash.TextColor3 = color or WHITE
	splash.TextTransparency = 0
	splash.TextStrokeTransparency = 0
	splash.Size = UDim2.fromOffset(900, 160)
	TweenService:Create(splash, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(700, 120) }):Play()
	task.delay(1.1, function()
		if splashToken == token then
			TweenService:Create(splash, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end

local function rebuildCards()
	clear(cardsRow)
	cards = {}
	versus.Visible = false
	if not match then
		return
	end
	if #match.Fighters == 2 then
		-- 1v1: versus bars along the top instead of cards along the bottom.
		local a, b = match.Fighters[1], match.Fighters[2]
		if b.Model ~= nil and b.Model == player.Character then
			a, b = b, a
		end
		versus.Visible = true
		vsModels = { { Side = vsLeft, F = a }, { Side = vsRight, F = b } }
		for _, v in vsModels do
			local f = v.F
			local isMe = f.Model ~= nil and f.Model == player.Character
			v.Side.Name.Text = (isMe and "YOU \u{00B7} " or "") .. string.upper(f.Name)
			v.Side.Name.TextColor3 = isMe and GREEN:Lerp(WHITE, 0.3) or (f.Boss and RED:Lerp(WHITE, 0.3) or WHITE)
			v.Side.Stocks.Text = f.Out and "OUT" or (string.rep("\u{25CF}", math.max(0, f.Stocks)) .. string.rep("\u{25CB}", math.max(0, (f.MaxStocks or 3) - f.Stocks)))
		end
		return
	end
	for i, f in match.Fighters do
		if f.Out and not f.Hero then
			continue -- beaten bots/minions drop off the bar so it never runs off-screen
		end
		local isMe = f.Model ~= nil and f.Model == player.Character
		local teamColor = f.Team == "Red" and Color3.fromRGB(255, 80, 80) or (f.Team == "Blue" and Color3.fromRGB(80, 150, 255) or nil)
		local color = teamColor or (isMe and GREEN or (f.Boss and RED or (f.Hero and ACCENT or GRAY)))
		local frame = new("Frame", { Size = UDim2.fromOffset(f.Boss and 200 or 150, 96), BackgroundColor3 = BG, BackgroundTransparency = f.Out and 0.6 or 0.1, LayoutOrder = i, Parent = cardsRow }, { corner(12), stroke(color, isMe and 3 or 2) })
		label({ Size = UDim2.new(1, -10, 0, 20), Position = UDim2.fromOffset(5, 4), Text = (isMe and "YOU" or f.Name), TextSize = 15, TextColor3 = color:Lerp(WHITE, 0.4), TextTruncate = Enum.TextTruncate.AtEnd, Parent = frame })
		local percent = label({ Size = UDim2.new(1, 0, 0, 44), Position = UDim2.fromOffset(0, 22), Text = "0%", TextSize = 40, TextStrokeTransparency = 0.3, Parent = frame })
		local stocks = string.rep("●", math.max(0, f.Stocks)) .. string.rep("○", math.max(0, (f.MaxStocks or 3) - f.Stocks))
		label({ Size = UDim2.new(1, 0, 0, 20), Position = UDim2.new(0, 0, 1, -24), Text = f.Out and "OUT" or stocks, TextSize = 18, TextColor3 = f.Out and RED or GOLD, Parent = frame })
		local meter, stam = nil, nil
		if isMe then
			local track = new("Frame", { Size = UDim2.new(1, -16, 0, 5), Position = UDim2.new(0, 8, 1, -6), BackgroundColor3 = Color3.fromRGB(40, 40, 50), BorderSizePixel = 0, Parent = frame }, { corner(3) })
			meter = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(255, 150, 30), BorderSizePixel = 0, Parent = track }, { corner(3) })
			local stamTrack = new("Frame", { Size = UDim2.new(1, -16, 0, 4), Position = UDim2.new(0, 8, 1, -12), BackgroundColor3 = Color3.fromRGB(40, 40, 50), BorderSizePixel = 0, Parent = frame }, { corner(2) })
			stam = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(80, 220, 140), BorderSizePixel = 0, Parent = stamTrack }, { corner(2) })
		end
		table.insert(cards, { Model = f.Model, Percent = percent, Out = f.Out, Meter = meter, Stam = stam })
	end
end

local function percentColor(damage)
	local t = math.clamp(damage / 150, 0, 1)
	if t < 0.5 then
		return WHITE:Lerp(Color3.fromRGB(255, 200, 60), t * 2)
	end
	return Color3.fromRGB(255, 200, 60):Lerp(Color3.fromRGB(230, 30, 40), (t - 0.5) * 2)
end

-- When a fighter takes damage their % number jumps, shakes and flashes, so every hit is easy to see.
local function bumpPercent(text, damage)
	local last = text:GetAttribute("LastDamage") or 0
	text:SetAttribute("LastDamage", damage)
	if damage > last + 0.5 then
		text:SetAttribute("ShakeAt", os.clock())
	end
	local scale = text:FindFirstChild("Bump")
	if not scale then
		scale = Instance.new("UIScale")
		scale.Name = "Bump"
		scale.Parent = text
	end
	local k = 1 - (os.clock() - (text:GetAttribute("ShakeAt") or -10)) / 0.4
	if k > 0 then
		scale.Scale = 1 + 0.55 * k
		text.Rotation = math.sin(os.clock() * 70) * 10 * k
	elseif scale.Scale ~= 1 then
		scale.Scale = 1
		text.Rotation = 0
	end
end

RunService.RenderStepped:Connect(function()
	if match then
		for _, c in cards do
			if c.Model and c.Model.Parent and not c.Out then
				local damage = c.Model:GetAttribute("Damage") or 0
				c.Percent.Text = math.floor(damage) .. "%"
				c.Percent.TextColor3 = percentColor(damage)
				bumpPercent(c.Percent, damage)
				if c.Meter then
					c.Meter.Size = UDim2.fromScale(math.clamp((c.Model:GetAttribute("Super") or 0) / Config.Fight.SuperMax, 0, 1), 1)
					local stam = math.clamp((c.Model:GetAttribute("Stamina") or Config.Fight.StaminaMax) / Config.Fight.StaminaMax, 0, 1)
					c.Stam.Size = UDim2.fromScale(stam, 1)
					c.Stam.BackgroundColor3 = c.Model:GetAttribute("Winded") and RED or Color3.fromRGB(80, 220, 140)
				end
			end
		end
		if versus.Visible then
			for _, v in vsModels do
				local model = v.F.Model
				if model and model.Parent then
					local damage = model:GetAttribute("Damage") or 0
					local meter = (model:GetAttribute("Super") or 0) / Config.Fight.SuperMax
					local side = v.Side
					side.Percent.Text = math.floor(damage) .. "%"
					side.Percent.TextColor3 = percentColor(damage)
					bumpPercent(side.Percent, damage)
					-- The bar fills as damage climbs toward KO range (150%).
					local target = math.clamp(damage / 150, 0, 1)
					local current = side.Fill.Size.X.Scale
					side.Fill.Size = UDim2.fromScale(current + (target - current) * 0.15, 1)
					side.Fill.BackgroundColor3 = percentColor(damage)
					side.Super.Size = UDim2.fromScale(math.clamp(meter, 0, 1), 1)
					local stam = math.clamp((model:GetAttribute("Stamina") or Config.Fight.StaminaMax) / Config.Fight.StaminaMax, 0, 1)
					side.Stamina.Size = UDim2.fromScale(stam, 1)
					side.Stamina.BackgroundColor3 = model:GetAttribute("Winded") and RED or (stam < 0.3 and GOLD or Color3.fromRGB(80, 220, 140))
					local ready = meter >= 1
					side.SuperText.Text = ready and "SUPER READY! (R)" or "SUPER"
					side.SuperText.TextTransparency = ready and (0.5 + math.sin(os.clock() * 10) * 0.5) or 0
				end
			end
		end
		local left = (match.EndsAt or 0) - serverNow()
		if match.Phase == "Countdown" then
			bigLabel.Text = left > 0 and tostring(math.ceil(left)) or ""
			roundLabel.Text = left > 0 and (match.Kind == "Story" and "BOSS BATTLE" or "ROUND 1") or ""
			timerLabel.Text = ""
		elseif match.Phase == "Fight" then
			roundLabel.Text = ""
			bigLabel.Text = "" -- the last countdown digit must not stay on screen during the fight
			timerLabel.Text = match.Kind == "Match" and Format.Time(left) or ""
		else
			timerLabel.Text = ""
			bigLabel.Text = ""
		end
		if match.Mode == "FFA" then
			local clock = timerLabel.Text
			local objective = lobbyGoal.Objective.Text
			if objective == "" then
				objective = match.Banner or match.Arena or "" -- no goal: keep the arena info visible
			end
			bannerLabel.Text = clock .. (clock ~= "" and objective ~= "" and " · " or "") .. objective
		end
	end
	if queueMode == "FFA" or queueMode == "Ranked" then
		local now = serverNow()
		-- Queue notifications omit the count. The replicated pad sign shows "N/max waiting".
		local title = queueMode == "FFA" and "FREE-FOR-ALL" or "1v1 RANKED"
		local sign = Remotes.QueueSign
		if not sign or not sign:IsDescendantOf(workspace) or sign.Text:split("\n")[1] ~= title then
			sign = nil
			local lobby = workspace:FindFirstChild("Lobby")
			if lobby and now >= (Remotes.NextSignCheck or 0) then
				Remotes.NextSignCheck = now + 1
				for _, anchor in lobby:GetChildren() do
					local gui = anchor.Name == "Anchor" and anchor:FindFirstChild("Sign")
					local label = gui and gui:FindFirstChildOfClass("TextLabel")
					if label and label.Text:split("\n")[1] == title then
						sign = label
						break
					end
				end
			end
			Remotes.QueueSign = sign
		end
		local count = sign and tonumber(sign.Text:match("\n(%d+)/%d+ waiting")) or 0
		local deadline = friendsPanel.InviteUntil or (queueSince + Config.Fight.BotFillSeconds)
		local left = math.ceil(deadline - now)
		friendsPanel.SkipWait.Visible = friendsPanel.InviteUntil ~= nil and left > 0 and count < 2
		if count >= 2 then
			queueText.Text = count .. " players ready · starting soon"
		elseif friendsPanel.SkipWait.Visible then
			queueText.Text = "Waiting for your friend... " .. left .. "s"
		elseif left > 0 then
			queueText.Text = "Stay on the pad · bots join in " .. left .. "s"
		else
			queueText.Text = "Starting…"
		end
	elseif queueMode then
		local modeNames = { Ranked = "1v1 Ranked", FFA = "Free-for-All", Raid = "Boss Raid", Chaos = "Chaos FFA", KotH = "King of the Hill", Duo = "2v2 Teams", Tag = "Tag Team" }
		queueText.Text = "In " .. (modeNames[queueMode] or "a") .. " queue · " .. Format.Time(serverNow() - queueSince)
	end
end)

-- MENU mirrors the lobby objective while the HUD card is hidden behind panels.
local function updateLobbyGoal()
	local showGoal = state ~= nil
		and match == nil
		and lobbyGoal:GetAttribute("HasGoal") == true
		and not player:GetAttribute("IntroPlaying")
		and not results.Visible
		and not popups.celebrate.Visible
	lobbyGoal.Visible = showGoal and not player:GetAttribute("PanelOpen")
	menuPanel.Goal.Text = lobbyGoal.Objective.Text
	menuPanel.Goal.Visible = showGoal
	local inset = showGoal and 32 or 0
	menuGrid.Position = UDim2.fromOffset(0, inset)
	menuGrid.Size = UDim2.new(1, 0, 1, -inset)
end
player:GetAttributeChangedSignal("PanelOpen"):Connect(updateLobbyGoal)
player:GetAttributeChangedSignal("IntroPlaying"):Connect(updateLobbyGoal)

local refreshVisibility
player:GetAttributeChangedSignal("Showcase"):Connect(function()
	refreshVisibility()
end)
function refreshVisibility()
	updateLobbyGoal()
	refreshPartyBar()
	local inFight = match ~= nil
	local showcase = player:GetAttribute("Showcase") == true -- the showcase stage has its own buttons
	local popup = results.Visible or popups.celebrate.Visible
	hud.Visible = inFight and not popup
	menu.Visible = not inFight and not showcase
	fightButton.Visible = not popup and not inFight and queueMode == nil and not showcase
	queueBar.Visible = not popup and not inFight and queueMode ~= nil
	if inFight then
		fightChoices.Visible = false
	end
	topBar.Visible = not inFight
	eventChip.Visible = not popup and not inFight and state ~= nil and state.Event ~= nil
	-- Keyboard hints only make sense with a keyboard (touch players have labeled buttons).
	hint.Visible = inFight and not touchMenu and match.Kind ~= "Tutorial" and (match.Kind == "Story" or (state ~= nil and state.Wins < 3))
end

-- Top bar + dots refresh -----------------------------------------------------------------------------------------------
function resUI.popupChanged()
	if not results.Visible then
		resUI.hideInvite()
	end
	local popup = results.Visible or popups.celebrate.Visible
	player:SetAttribute("WinPopup", popup)
	-- Keep the latest toast and give it a full display interval after both popups close.
	toastLabel.Visible = not popup
	if not popup and toastLabel.TextTransparency == 0 then
		toast(toastLabel.Text, toastLabel.TextColor3)
	end
	feed.Visible = not popup and player:GetAttribute("AskShowing") ~= "Favorite"
	refreshVisibility()
	updateLobbyGoal() -- the lobby goal card hides under results and celebrations; bring it back when they close
end
player:GetAttributeChangedSignal("AskShowing"):Connect(function()
	refreshPartyBar()
	feed.Visible = not player:GetAttribute("WinPopup") and player:GetAttribute("AskShowing") ~= "Favorite"
end)
results:GetPropertyChangedSignal("Visible"):Connect(resUI.popupChanged)
popups.celebrate:GetPropertyChangedSignal("Visible"):Connect(resUI.popupChanged)

resUI.FirstState = true -- (register limit: kept on a table)
local function refresh()
	if not state then
		return
	end
	coinText.Text = "💰 " .. Format.Number(state.Coins)
	local goal = Goals.Pick(state)
	setLobbyGoal(goal)
	if results.Visible then
		setResGoal(goal) -- the new state (after the match) usually lands just after the results
		if goal and resUI.Invite.Visible then
			resUI.hideInvite()
		end
		resGoal.Visible = goal ~= nil
	end
	updateLobbyGoal()
	local total = #Config.StarRoad
	starText.Text = "⭐ Tier " .. state.StarTier .. (state.StarTier >= total and " MAX" or "")
	starBar.Size = UDim2.new(state.StarTier >= total and 1 or math.clamp(state.StarXP / state.StarNeed, 0, 1), -28, 0, 4)
	local rank = Config.RankFor(state.Trophies)
	rankText.Text = rank.Icon .. " " .. rank.Name .. " " .. state.Trophies
	rankText.TextColor3 = rank.Color
	streakText.Text = "🔥 " .. state.WinStreak .. "  📅 " .. state.DailyStreak
	savingOff.Visible = state.SavingOff and not match
	local questReady = false
	for _, list in { state.Quests, state.Weekly or {} } do
		for _, q in list do
			if q.Progress >= q.Goal and not q.Claimed then
				questReady = true
			end
		end
	end
	dots.Quests.Visible = questReady
	dots.Daily.Visible = state.CanClaimDaily
	dots.Daily.Parent.Visible = dots.Daily.Visible
	dots.Spin.Visible = state.CanSpin == true -- a free spin is ready: the dot shows on MENU too
	dots.Story.Visible = false -- red dots only for things that are really ready to claim
	if openName and panels[openName].Refresh then
		panels[openName].Refresh()
	end
	if resUI.FirstState then
		resUI.FirstState = false
		task.delay(1, function()
			while not player:GetAttribute("JoinReady") or player:GetAttribute("IntroPlaying") do
				task.wait(0.2) -- let the intro finish first
			end
			if match then
				return
			end
			if not state.TutorialDone then
				return -- the guided first fight teaches the game; no panel on top of it
			end
			if not state.SeenHelp then
				openPanel("Help")
				Remotes.RequestState:FireServer("HelpSeen")
			elseif state.CanClaimDaily then
				openPanel("Daily")
			end
		end)
	end
end

-- Remote handlers ---------------------------------------------------------------------------------------------------------
Remotes.OnUIState = function()
	refresh()
	refreshVisibility()
end
if state then
	Remotes.OnUIState()
end
Remotes.RequestState:FireServer("Resync") -- ask again in case a message was missed while the UI was building

Remotes.Match.OnClientEvent:Connect(function(payload)
	local wasIn = match ~= nil
	local oldPhase = match and match.Phase
	match = payload.Phase ~= "None" and payload or nil
	if wasIn ~= (match ~= nil) then
		popups.celQueue.refresh(0)
	end
	if match and not wasIn then
		closePanels()
		bigLabel.Text = ""
	end
	if match and match.Phase == "Fight" and oldPhase ~= "Fight" then
		showSplash(match.Kind == "Story" and (match.Banner or "FIGHT!") or "FIGHT!", GOLD)
	end
	savingOff.Visible = (state and state.SavingOff and not match) or false
	if not match and pendingAgain then
		local fn = pendingAgain
		pendingAgain = nil
		task.delay(0.6, fn)
	end
	if not match then
		bigLabel.Text = ""
		roundLabel.Text = ""
		tutorialCard.Visible = false
		popups.revive.Visible = false
		if dialogueLines then
			finishDialogue()
		end
	end
	local ffa = match and match.Mode == "FFA" or false
	timerLabel.Visible = not ffa
	bannerLabel.TextScaled = ffa
	bannerLabel.TextWrapped = false
	bannerLabel.Size = ffa and UDim2.new(1, -16, 0, 44) or UDim2.fromOffset(600, 30)
	bannerLabel.Position = UDim2.new(0.5, 0, 0, ffa and 6 or 50)
	bannerLabel.Text = match and (match.Banner or (match.Ranked and "1v1 RANKED · " .. match.Arena or (match.Arena or ""))) or ""
	rebuildCards()
	refreshVisibility()
end)

Remotes.WatchAd.OnClientEvent:Connect(function(ok, result)
	if not ok or result ~= tostring(Enum.ShowAdResult.ShowCompleted) then
		toast("No coins this time: the video didn't finish.")
	end
end)

Remotes.Notify.OnClientEvent:Connect(function(msg)
	local t = msg.Type
	if t == "Toast" then
		toast(msg.Text, msg.Color)
	elseif t == "Feed" then
		feedLine(msg.Text, msg.Color)
	elseif t == "QuickBuildReward" then
		-- MixUI is disabled during the build and normal celebrations wait out matches.
		local overlay = new("ScreenGui", { Name = "FirstReward", DisplayOrder = 56, ResetOnSpawn = false, Parent = player.PlayerGui })
		local banner = tutCoins:Clone()
		banner.AnchorPoint = Vector2.new(0.5, 0)
		banner.Position = UDim2.fromScale(0.5, 0.04)
		banner.Size = UDim2.new(0.84, 0, 0, 36)
		banner.TextScaled = true
		banner.Parent = overlay
		popups.coinPop(banner, banner.UIScale, "+" .. msg.Coins .. " coins! Nice fighter!")
		task.delay(1.6, function() overlay:Destroy() end)
	elseif t == "Celebrate" then
		celebrateMsg(msg)
	elseif t == "Open" then
		openPanel(msg.Panel)
	elseif t == "Offer" then
		if match then
			return
		end
		popups.offerData = msg
		local info = msg.Kind == "Pass" and Config.GamePasses[msg.Key] or Config.Products[msg.Key]
		popups.offerText.Text = msg.Text
		popups.offerBuy.Text = "Get it (R$ " .. info.Price .. ")"
		popups.offer.Visible = true
	elseif t == "QueueWait" then
		friendsPanel.InviteUntil = msg.Until
		friendsPanel.QueueInvite.Visible = false
	elseif t == "Queue" then
		friendsPanel.InviteUntil = nil
		friendsPanel.SkipWait.Visible = false
		queueMode = msg.Mode
		queueSince = msg.Since or serverNow()
		friendsPanel.UpdateQueueInvite()
		refreshVisibility()
		if msg.Mode then
			sound(1.4, 0.4)
		end
	elseif t == "KO" then
		local me = msg.Model == player.Character
		showSplash(me and "KO'd!" or "KO!", me and RED or GOLD)
		feedLine("💥 " .. msg.Name .. " got KO'd!" .. ((msg.Left or 0) > 0 and (" (" .. msg.Left .. " lives left)") or " OUT!"), Color3.fromRGB(255, 170, 90))
	elseif t == "Winner" then
		showSplash("GAME!", GOLD)
	elseif t == "Party" then
		partyMembers = msg.Members or {}
		refreshPartyBar()
		if openName == "Friends" then
			friendsPanel.Refresh()
		end
	elseif t == "Challenge" or t == "PartyInvite" then
		if match or blockedHere[msg.FromId] then
			return
		end
		popups.challengeFrom = msg.FromId
		popups.challengeKind = t == "PartyInvite" and "Party" or "Challenge"
		popups.challengeYes.Text = t == "PartyInvite" and "👥 JOIN" or "⚔ ACCEPT"
		popups.challengeText.Text = t == "PartyInvite" and ("👥 " .. msg.FromName .. " invites you to their party!\nQueue together and get +10% Star XP.")
			or ("⚔ " .. msg.FromName .. " challenges you to a 1v1!\nA friendly match: no bots, no trophies.")
		popups.challengePopup.Visible = true
		sound(1.2, 0.5)
		popups.challengeToken += 1
		local token = popups.challengeToken
		task.delay(msg.Seconds or 20, function()
			if popups.challengeToken == token then
				popups.challengePopup.Visible = false
			end
		end)
	elseif t == "Tutorial" then
		showTutorialStep(msg)
	elseif t == "TutorialDone" then
		tutorialCard.Visible = false
		if msg.Completed then
			showSplash("GREAT JOB!", GREEN)
		end
	elseif t == "Super" and match then
		-- Super cinematic: white flash, the move's name slams in.
		flashFrame.BackgroundTransparency = 0.25
		TweenService:Create(flashFrame, TweenInfo.new(0.45), { BackgroundTransparency = 1 }):Play()
		local me = msg.Model == player.Character
		showSplash((me and "SUPER! " or "\u{26A0} SUPER! ") .. string.upper(msg.Move or ""), Color3.fromRGB(255, 160, 40))
		sound(0.7, 0.6)
	elseif t == "Results" then
		task.delay(msg.Story and 0.3 or 1.2, function()
			showResults(msg)
		end)
	elseif t == "Revive" then
		popups.reviveText.Text = "Out of lives!\nSecond Wind refills your 3 lives right here.\nOr retry the chapter for free anytime from the Story menu."
		popups.revive.Visible = true
	elseif t == "ReviveClose" then
		popups.revive.Visible = false
	elseif t == "StarTier" then
		showSplash("⭐ TIER " .. msg.Tier .. "!", GOLD)
		local reward = Config.StarRoad[msg.Tier]
		if reward then
			feedLine("⭐ Star Road tier " .. msg.Tier .. ": " .. rewardText(reward):gsub("\n", ", "), GOLD)
		end
	end
end)

task.delay(1, function()
	Remotes.RequestState:FireServer()
end)
refreshVisibility()

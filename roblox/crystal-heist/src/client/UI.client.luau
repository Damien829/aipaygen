-- The whole UI, built in code: HUD, lock button, heist alerts, feed, event banners,
-- panels (Base / Shop / Daily / How to play), offers and floating text.
local Debris = game:GetService("Debris")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")
local StarterGui = game:GetService("StarterGui")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local player = Players.LocalPlayer

local BG = Color3.fromRGB(22, 24, 40)
local CARD = Color3.fromRGB(38, 42, 70)
local ACCENT = Color3.fromRGB(98, 126, 255)
local GOLD = Color3.fromRGB(255, 205, 70)
local GREEN = Color3.fromRGB(70, 210, 120)
local RED = Color3.fromRGB(235, 60, 80)
local GRAY = Color3.fromRGB(90, 90, 110)
local PURPLE = Color3.fromRGB(170, 90, 255)
local WHITE = Color3.new(1, 1, 1)
local FONT = Enum.Font.FredokaOne

local state = nil
local stateAt = os.clock()

-- Helpers ----------------------------------------------------------------------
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
	return new("UICorner", { CornerRadius = UDim.new(0, radius or 8) })
end

local function label(props)
	props.BackgroundTransparency = props.BackgroundTransparency or 1
	props.Font = props.Font or FONT
	props.TextColor3 = props.TextColor3 or WHITE
	props.TextSize = props.TextSize or 16
	return new("TextLabel", props)
end

local function button(text, color, size, parent)
	return new("TextButton", {
		Text = text,
		Font = FONT,
		TextSize = 18,
		TextColor3 = WHITE,
		BackgroundColor3 = color,
		Size = size,
		Parent = parent,
	}, { corner(10), new("UIStroke", { Thickness = 2, Color = color:Lerp(Color3.new(0, 0, 0), 0.4), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }) })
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

local gui = new("ScreenGui", {
	Name = "HeistUI",
	ResetOnSpawn = false,
	IgnoreGuiInset = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = player:WaitForChild("PlayerGui"),
})

-- Toast ------------------------------------------------------------------------------
local toastLabel = label({
	Size = UDim2.new(0.55, 0, 0, 40), -- shrinks on small screens so it never runs under the minimap
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 12),
	BackgroundColor3 = BG,
	BackgroundTransparency = 1,
	TextTransparency = 1,
	TextSize = 18,
	TextWrapped = true,
	ZIndex = 20,
	Parent = gui,
})
corner(10).Parent = toastLabel
new("UISizeConstraint", { MaxSize = Vector2.new(520, 40), Parent = toastLabel })
local toastToken = 0
local function toast(text)
	toastToken += 1
	local token = toastToken
	toastLabel.Text = text
	toastLabel.TextTransparency = 0
	toastLabel.BackgroundTransparency = 0.15
	task.delay(3, function()
		if token == toastToken then
			TweenService:Create(toastLabel, TweenInfo.new(0.4), { TextTransparency = 1, BackgroundTransparency = 1 }):Play()
		end
	end)
end

-- Event banner (big title in the middle-top) ------------------------------------------
local banner = new("Frame", {
	Size = UDim2.new(0.6, 0, 0, 96),
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 60),
	BackgroundColor3 = BG,
	BackgroundTransparency = 0.1,
	Visible = false,
	ZIndex = 15,
	Parent = gui,
}, {
	corner(14),
	new("UIStroke", { Thickness = 3, Color = GOLD }),
	new("UIScale", { Scale = 1 }),
	new("UISizeConstraint", { MaxSize = Vector2.new(560, 96) }),
})
local bannerTitle = label({ Size = UDim2.new(1, 0, 0, 50), TextSize = 40, TextColor3 = GOLD, ZIndex = 16, Parent = banner })
local bannerText = label({
	Size = UDim2.new(1, -20, 0, 40), Position = UDim2.fromOffset(10, 50), TextSize = 18, TextWrapped = true, ZIndex = 16, Parent = banner,
})
local bannerToken = 0
local function showBanner(title, text, color, seconds)
	bannerToken += 1
	local token = bannerToken
	bannerTitle.Text = title
	bannerTitle.TextColor3 = color or GOLD
	banner.UIStroke.Color = color or GOLD
	bannerText.Text = text or ""
	banner.Visible = true
	banner.UIScale.Scale = 0.3
	TweenService:Create(banner.UIScale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(seconds or 5, function()
		if token == bannerToken then
			banner.Visible = false
		end
	end)
end

-- Feed (left side) ------------------------------------------------------------------------
local feed = new("Frame", {
	Size = UDim2.fromOffset(330, 170),
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 12, 0.5, 30),
	BackgroundTransparency = 1,
	Parent = gui,
}, {
	new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Bottom, Padding = UDim.new(0, 4) }),
})
local feedOrder = 0
local function addFeed(text, color)
	feedOrder += 1
	local line = label({
		Size = UDim2.new(1, 0, 0, 26),
		Text = text,
		TextColor3 = color or WHITE,
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		BackgroundColor3 = BG,
		BackgroundTransparency = 0.35,
		LayoutOrder = feedOrder,
		Parent = feed,
	})
	corner(6).Parent = line
	new("UIPadding", { PaddingLeft = UDim.new(0, 8), Parent = line })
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
	task.delay(14, function()
		if line.Parent then
			TweenService:Create(line, TweenInfo.new(0.6), { TextTransparency = 1, BackgroundTransparency = 1 }):Play()
			Debris:AddItem(line, 0.7)
		end
	end)
end

-- Alarm: red flashing border when someone robs you ------------------------------------------
-- The stroke draws outside the frame, so inset the frame by the stroke's thickness to keep it on screen.
local alarm = new("Frame", {
	Size = UDim2.new(1, -36, 1, -36),
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	BackgroundTransparency = 1,
	Visible = false,
	ZIndex = 1,
	Parent = gui,
}, { new("UIStroke", { Thickness = 18, Color = RED, Transparency = 0.2 }) })
local alarmToken = 0
local function flashAlarm()
	alarmToken += 1
	local token = alarmToken
	alarm.Visible = true
	task.spawn(function()
		for i = 1, 6 do
			if token ~= alarmToken then
				return
			end
			alarm.UIStroke.Transparency = i % 2 == 0 and 0.7 or 0.1
			if i % 2 == 1 then
				sound(1.6, 0.6)
			end
			task.wait(0.35)
		end
		if token == alarmToken then
			alarm.Visible = false
		end
	end)
end

-- Carry status -------------------------------------------------------------------------------
local carryLabel = label({
	Size = UDim2.fromOffset(520, 44),
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 164),
	BackgroundColor3 = Color3.fromRGB(120, 20, 40),
	BackgroundTransparency = 0.15,
	TextSize = 20,
	Visible = false,
	Parent = gui,
})
corner(10).Parent = carryLabel
local function refreshCarry()
	local carrying = player:GetAttribute("Carrying")
	carryLabel.Visible = carrying ~= nil
	if carrying then
		carryLabel.Text = "Carrying " .. carrying .. "! Follow the green beam home!"
	end
end
player:GetAttributeChangedSignal("Carrying"):Connect(refreshCarry)

-- Floating world text --------------------------------------------------------------------------
local function floatText(position, text, color, size)
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.1
	anchor.Position = position + Vector3.new(0, 3, 0)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(size or 160, (size or 160) / 4)
	bb.AlwaysOnTop = true
	bb.Adornee = anchor
	local lbl = label({ Size = UDim2.fromScale(1, 1), Text = text, TextColor3 = color or GOLD, TextScaled = true, TextStrokeTransparency = 0.2, Parent = bb })
	bb.Parent = anchor
	anchor.Parent = workspace
	TweenService:Create(anchor, TweenInfo.new(1), { Position = anchor.Position + Vector3.new(0, 5, 0) }):Play()
	TweenService:Create(lbl, TweenInfo.new(1), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(anchor, 1.1)
end

local function shake(strength, seconds)
	local camera = workspace.CurrentCamera
	local stop = os.clock() + seconds
	task.spawn(function()
		while os.clock() < stop do
			local s = strength * (stop - os.clock()) / seconds
			camera.CFrame = camera.CFrame * CFrame.new(math.random() * s - s / 2, math.random() * s - s / 2, 0)
			task.wait()
		end
	end)
end

-- HUD ------------------------------------------------------------------------------------------
local hud = new("Frame", {
	Size = UDim2.fromOffset(250, 150),
	Position = UDim2.fromOffset(12, 12),
	BackgroundColor3 = BG,
	BackgroundTransparency = 0.15,
	Parent = gui,
}, {
	corner(12),
	new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingTop = UDim.new(0, 6) }),
	new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }),
})
local function hudLine(order, color, size)
	return label({
		Size = UDim2.new(1, 0, 0, (size or 16) + 7),
		LayoutOrder = order,
		TextColor3 = color,
		TextSize = size or 16,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = hud,
	})
end
local cashLabel = hudLine(1, GOLD, 24)
local incomeLabel = hudLine(2, GREEN, 17)
local vaultLabel = hudLine(3, WHITE, 15)
local stealsLabel = hudLine(4, Color3.fromRGB(255, 120, 140), 15)
local bonusLabel = hudLine(5, ACCENT, 14)

local function refreshHud()
	if not state then
		return
	end
	cashLabel.Text = "💵 " .. Format.Number(state.Coins)
	incomeLabel.Text = "+" .. Format.Number(state.Income) .. "/s  (x" .. string.format("%.2f", state.Multiplier) .. ")"
	vaultLabel.Text = "In your base: " .. Format.Number(state.Vault) .. " - step on COLLECT"
	stealsLabel.Text = "Steals: " .. state.Steals .. "   Robbed: " .. state.TimesRobbed
	local remaining = state.BoostUntil - (state.ServerTime + (os.clock() - stateAt))
	local luckLeft = (Workspace:GetAttribute("ServerLuckEnds") or 0) - serverNow()
	if luckLeft > 0 then
		bonusLabel.Text = "🍀 2x Server Luck: " .. Format.Time(luckLeft)
	elseif remaining > 0 then
		bonusLabel.Text = "2x Boost: " .. Format.Time(remaining)
	elseif state.Club then
		bonusLabel.Text = Config.Subscription.Name .. " active"
	elseif state.FriendBonus > 0 then
		bonusLabel.Text = string.format("Friends bonus: +%d%%", math.floor(state.FriendBonus * 100 + 0.5))
	else
		bonusLabel.Text = "Play with friends: +10% each"
	end
end

-- Lock button ------------------------------------------------------------------------------------
local lockButton = button("🔒 LOCK BASE", GREEN, UDim2.fromOffset(170, 64), gui)
lockButton.AnchorPoint = Vector2.new(1, 1)
lockButton.Position = UDim2.new(1, -16, 1, -84)
lockButton.TextSize = 22
lockButton.Activated:Connect(function()
	Remotes.Lock:FireServer()
end)
-- Invite friends: more friends in the server = +10% income each, and full servers are more fun.
local inviteButton = button("👋 Invite friends", PURPLE, UDim2.fromOffset(170, 40), gui)
inviteButton.AnchorPoint = Vector2.new(1, 1)
inviteButton.Position = UDim2.new(1, -16, 1, -156)
inviteButton.TextSize = 17
inviteButton.Activated:Connect(function()
	local ok, canInvite = pcall(function()
		return SocialService:CanSendGameInviteAsync(player)
	end)
	if ok and canInvite then
		pcall(function()
			SocialService:PromptGameInvite(player)
		end)
	else
		toast("Invites aren't available right now.")
	end
end)

-- On phones/tablets Roblox's jump button sits bottom-right: move our buttons clear of it.
if UserInputService.TouchEnabled then
	lockButton.Position = UDim2.new(1, -230, 1, -84)
	inviteButton.Position = UDim2.new(1, -230, 1, -156)
end

local function refreshLock()
	local t = serverNow()
	local lockUntil = player:GetAttribute("LockUntil") or 0
	local readyAt = player:GetAttribute("LockReadyAt") or 0
	if t < lockUntil then
		lockButton.Text = "🔒 LOCKED " .. math.ceil(lockUntil - t) .. "s"
		lockButton.BackgroundColor3 = ACCENT
	elseif t < readyAt then
		lockButton.Text = "Recharging " .. math.ceil(readyAt - t) .. "s"
		lockButton.BackgroundColor3 = GRAY
	else
		lockButton.Text = "🔒 LOCK BASE"
		lockButton.BackgroundColor3 = (player:GetAttribute("BeingRobbed") or 0) > 0 and RED or GREEN
	end
end

task.spawn(function()
	while true do
		task.wait(0.25)
		refreshHud()
		refreshLock()
	end
end)

-- Panels ---------------------------------------------------------------------------------------
local panel = new("Frame", {
	Size = UDim2.fromScale(0.9, 0.75),
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.48),
	BackgroundColor3 = BG,
	Visible = false,
	ZIndex = 5,
	Parent = gui,
}, { corner(16), new("UIStroke", { Thickness = 3, Color = ACCENT }), new("UISizeConstraint", { MaxSize = Vector2.new(560, 440) }) })
local panelTitle = label({
	Size = UDim2.new(1, -60, 0, 40),
	Position = UDim2.fromOffset(16, 6),
	TextSize = 26,
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = panel,
})
local closeButton = button("X", RED, UDim2.fromOffset(34, 34), panel)
closeButton.Position = UDim2.new(1, -44, 0, 8)
local content = new("Frame", {
	Size = UDim2.new(1, -24, 1, -58),
	Position = UDim2.fromOffset(12, 50),
	BackgroundTransparency = 1,
	Parent = panel,
})

local builders = {}
local current, lastSig = nil, nil
local activeTab = {} -- [panelName] = tab key

local function signature()
	return builders[current].sig(state) .. "#" .. tostring(activeTab[current])
end

local function rebuild()
	content:ClearAllChildren()
	if current and state then
		builders[current].build(content)
		lastSig = signature()
	end
end

-- A row of tab buttons at the top of a panel. Returns the area below it.
local function tabBar(parent, tabs, labels)
	activeTab[current] = activeTab[current] or tabs[1]
	local bar = new("Frame", { Size = UDim2.new(1, 0, 0, 36), BackgroundTransparency = 1, Parent = parent }, {
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) }),
	})
	for _, key in tabs do
		local selected = activeTab[current] == key
		local b = button(labels and labels[key] or key, selected and ACCENT or CARD, UDim2.fromOffset(104, 32), bar)
		b.TextSize = 16
		b.Activated:Connect(function()
			activeTab[current] = key
			rebuild()
		end)
	end
	return new("Frame", {
		Size = UDim2.new(1, 0, 1, -42),
		Position = UDim2.fromOffset(0, 42),
		BackgroundTransparency = 1,
		Parent = parent,
	}), activeTab[current]
end

local function closePanel()
	current = nil
	panel.Visible = false
end

local function openPanel(name)
	if current == name then
		return closePanel()
	end
	if not state then
		return
	end
	current = name
	panelTitle.Text = builders[name].title
	panel.Visible = true
	rebuild()
end
closeButton.Activated:Connect(closePanel)

local function refreshPanel()
	if current and state and signature() ~= lastSig then
		rebuild()
	end
end

local function scrollList(parent)
	return new("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 6,
		Parent = parent,
	}, { new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }) })
end

local function row(scroll, order, name, desc, buttonText, buttonColor, onClick, badge)
	local frame = new("Frame", {
		Size = UDim2.new(1, -10, 0, 58), BackgroundColor3 = CARD, LayoutOrder = order, Parent = scroll,
	}, { corner(10) })
	if badge then
		-- Value badges ("BEST VALUE", "SAVE 37%") are only ever true statements from Config.
		new("UIStroke", { Thickness = 2, Color = GOLD, Parent = frame })
		local tag = label({
			Size = UDim2.fromOffset(96, 18), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -140, 0, 6),
			Text = badge, TextSize = 12, TextColor3 = BG, BackgroundColor3 = GOLD, BackgroundTransparency = 0, Parent = frame,
		})
		corner(6).Parent = tag
	end
	label({
		Size = UDim2.new(1, -150, 0, 26), Position = UDim2.fromOffset(12, 4), Text = name, TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Left, Parent = frame,
	})
	label({
		Size = UDim2.new(1, -150, 0, 22), Position = UDim2.fromOffset(12, 30), Text = desc, TextSize = 13, TextWrapped = true,
		TextColor3 = Color3.fromRGB(190, 195, 220), TextXAlignment = Enum.TextXAlignment.Left, Parent = frame,
	})
	local b = button(buttonText, buttonColor, UDim2.fromOffset(124, 38), frame)
	b.Position = UDim2.new(1, -132, 0.5, -19)
	b.TextSize = 15
	if onClick then
		b.Activated:Connect(function()
			task.spawn(onClick)
		end)
	else
		b.AutoButtonColor = false
	end
	return frame
end

-- Purchases ------------------------------------------------------------------------------------
local function promptPass(info)
	if info.Id == 0 then
		return toast("Set this pass's Id in Config.luau first (see HANDOFF.md).")
	end
	MarketplaceService:PromptGamePassPurchase(player, info.Id)
end

local function promptProduct(info)
	if info.Id == 0 then
		return toast("Set this product's Id in Config.luau first (see HANDOFF.md).")
	end
	MarketplaceService:PromptProductPurchase(player, info.Id)
end

local function promptSubscription()
	if Config.Subscription.Id == "" then
		return toast("Set the subscription Id in Config.luau first (see HANDOFF.md).")
	end
	MarketplaceService:PromptSubscriptionPurchase(player, Config.Subscription.Id)
end

-- Base panel: pads + rebirth -----------------------------------------------------------------------
builders.Base = {
	title = "Your Base",
	sig = function(s)
		return table.concat({ s.Pads, s.MaxSlots, s.CrystalCount, tostring(s.PadCost), s.Rebirths,
			tostring(s.PadCost ~= nil and s.Coins >= s.PadCost), tostring(s.Coins >= s.RebirthCost) }, ":")
	end,
	build = function(c)
		local s = state
		local scroll = scrollList(c)
		label({
			Size = UDim2.new(1, -10, 0, 50), LayoutOrder = 0, TextWrapped = true, TextSize = 16,
			Text = string.format("Crystals: %d / %d pads   -   Income +%s/s", s.CrystalCount, s.MaxSlots, Format.Number(s.Income)),
			Parent = scroll,
		})
		if s.PadCost then
			local can = s.Coins >= s.PadCost
			row(scroll, 1, "New Crystal Pad", "Hold one more crystal (" .. s.Pads .. " / " .. Config.MaxPads .. " bought).",
				Format.Number(s.PadCost), can and GOLD or GRAY, function()
					Remotes.BuyPad:InvokeServer()
				end)
		else
			row(scroll, 1, "New Crystal Pad", "You bought every pad! The +2 Pads pass adds more.", "Maxed", GREEN, nil)
		end
		local canRebirth = s.Coins >= s.RebirthCost
		row(scroll, 2, "Rebirth " .. (s.Rebirths + 1),
			string.format("Reset cash + crystals for a permanent +%d%% income and +1 starting pad.", Config.RebirthBonus * 100),
			Format.Number(s.RebirthCost), canRebirth and GREEN or GRAY, function()
				if canRebirth then
					Remotes.Rebirth:InvokeServer()
				else
					toast("You need " .. Format.Number(s.RebirthCost) .. " cash to rebirth.")
				end
			end)
		label({
			Size = UDim2.new(1, -10, 0, 70), LayoutOrder = 3, TextWrapped = true, TextSize = 14,
			TextColor3 = Color3.fromRGB(190, 195, 220),
			Text = "Tip: hold E on one of your own crystals to sell it for half price. Lock your base when you see a thief coming!",
			Parent = scroll,
		})
	end,
}

-- Shop -------------------------------------------------------------------------------------------
builders.Shop = {
	title = "Shop",
	sig = function(s)
		local owned = {}
		for _, key in Config.PassOrder do
			table.insert(owned, tostring(s.Passes[key] == true))
		end
		return table.concat(owned, ",") .. tostring(s.Club) .. tostring(s.StarterBought)
	end,
	build = function(c)
		local area, tab = tabBar(c, { "Featured", "Passes", "Cash" })
		local scroll = scrollList(area)
		local order = 0
		local function add(...)
			order += 1
			row(scroll, order, ...)
		end
		local sub = Config.Subscription

		if tab == "Featured" then
			for _, key in Config.FeaturedOrder do
				local info = Config.Products[key]
				if not (info.OneTime and state.StarterBought) then
					add(info.Name, info.Desc, "R$ " .. info.Price, GOLD, function()
						promptProduct(info)
					end, info.Badge)
				end
			end
			if state.Club then
				add(sub.Name, sub.Desc, "Active", GREEN, nil)
			else
				add(sub.Name .. " (monthly)", sub.Desc, "R$ " .. sub.Price .. "/mo", PURPLE, promptSubscription)
			end
			if state.Premium then
				add("Roblox Premium", "Active: you earn +" .. math.floor(Config.PremiumBonus * 100) .. "% income here.", "Active", GREEN, nil)
			else
				add("Roblox Premium", "Premium members earn +" .. math.floor(Config.PremiumBonus * 100) .. "% income here, plus monthly Robux.", "Get Premium", ACCENT, function()
					MarketplaceService:PromptPremiumPurchase(player)
				end)
			end
		elseif tab == "Passes" then
			for _, key in Config.PassOrder do
				local info = Config.GamePasses[key]
				if state.Passes[key] then
					add(info.Name, info.Desc, "Owned", GREEN, nil)
				else
					add(info.Name, info.Desc, "R$ " .. info.Price, ACCENT, function()
						promptPass(info)
					end)
				end
			end
		else
			local scale = 1 + state.Rebirths
			local first = not state.FirstPackUsed
			if first then
				label({
					Size = UDim2.new(1, -10, 0, 28), LayoutOrder = 0, Text = "🎁 Your first cash pack gives DOUBLE cash!",
					TextColor3 = GOLD, TextSize = 18, Parent = scroll,
				})
			end
			local base = Config.Products.Cash1
			for _, key in Config.CashOrder do
				local info = Config.Products[key]
				local cash = info.Coins * scale * (first and Config.FirstPackMultiplier or 1)
				-- Coins per Robux compared with the smallest pack (a true number, shown as "+N% more").
				local extra = math.floor(((info.Coins / info.Price) / (base.Coins / base.Price) - 1) * 100 + 0.5)
				local desc = "+" .. Format.Number(cash) .. " cash" .. (extra > 0 and ("  (" .. extra .. "% more per Robux)") or "")
				add(info.Name, desc, "R$ " .. info.Price, GOLD, function()
					promptProduct(info)
				end, info.Badge)
			end
		end
	end,
}

-- Style (cosmetics) --------------------------------------------------------------------------------
local function canUse(category, key)
	local item = Config.Styles[category].Items[key]
	if item.Free or state.Owned[category .. "_" .. key] then
		return true
	end
	if item.VIPOnly then
		return state.Passes.VIP == true
	end
	if item.ClubOnly then
		return state.Club == true
	end
	if item.Steals then
		return state.Steals >= item.Steals
	end
	return false
end

local function swatchColor(category, item)
	if category == "Bat" then
		return item.Tip
	elseif category == "Theme" then
		return item.Accent or ACCENT
	elseif category == "Trail" then
		return item.Colors and item.Colors[1] or GRAY
	end
	return item.Color or WHITE
end

builders.Style = {
	title = "Style",
	sig = function(s)
		local owned = {}
		for key in s.Owned do
			table.insert(owned, key)
		end
		table.sort(owned)
		local equipped = {}
		for _, category in Config.StyleCategories do
			table.insert(equipped, s.Style[category])
		end
		return table.concat(owned, ",") .. ";" .. table.concat(equipped, ",") .. tostring(s.Club) .. tostring(s.Passes.VIP) .. s.Steals
	end,
	build = function(c)
		local area, category = tabBar(c, Config.StyleCategories, Config.StyleLabels)
		local scroll = new("ScrollingFrame", {
			Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6, Parent = area,
		}, { new("UIGridLayout", { CellSize = UDim2.fromOffset(122, 132), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }) })
		local group = Config.Styles[category]
		for i, key in group.Order do
			local item = group.Items[key]
			local usable = canUse(category, key)
			local equipped = state.Style[category] == key
			local card = new("Frame", { BackgroundColor3 = CARD, LayoutOrder = i, Parent = scroll }, {
				corner(12),
				new("UIStroke", { Thickness = equipped and 3 or 1, Color = equipped and GREEN or Color3.fromRGB(70, 75, 110) }),
			})
			new("Frame", {
				Size = UDim2.fromOffset(46, 46), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10),
				BackgroundColor3 = swatchColor(category, item), Parent = card,
			}, { new("UICorner", { CornerRadius = UDim.new(1, 0) }), new("UIStroke", { Thickness = 2, Color = WHITE, Transparency = 0.5 }) })
			label({ Size = UDim2.new(1, -8, 0, 22), Position = UDim2.fromOffset(4, 60), Text = item.Name, TextSize = 14, TextScaled = true, Parent = card })

			local text, color, onClick
			if equipped then
				text, color = "Equipped", GREEN
			elseif usable then
				text, color = "Equip", ACCENT
				onClick = function()
					Remotes.Style:InvokeServer("Equip", category, key)
				end
			elseif item.Cost then
				text, color = Format.Number(item.Cost), GOLD
				onClick = function()
					Remotes.Style:InvokeServer("Buy", category, key)
				end
			elseif item.Price then
				text, color = "R$ " .. item.Price, RED
				onClick = function()
					promptProduct(item)
				end
			elseif item.VIPOnly then
				text, color = "VIP only", GOLD
				onClick = function()
					promptPass(Config.GamePasses.VIP)
				end
			elseif item.ClubOnly then
				text, color = "Club only", PURPLE
				onClick = promptSubscription
			else
				text, color = item.Steals .. " steals", GRAY
			end
			local b = button(text, color, UDim2.new(1, -16, 0, 32), card)
			b.Position = UDim2.new(0, 8, 1, -40)
			b.TextSize = 15
			if onClick then
				b.Activated:Connect(function()
					task.spawn(onClick)
				end)
			end
		end
	end,
}

-- Daily --------------------------------------------------------------------------------------------
builders.Daily = {
	title = "Daily Reward",
	sig = function(s)
		return tostring(s.DailyReady) .. ":" .. s.DailyNext .. ":" .. s.Rebirths
	end,
	build = function(c)
		local s = state
		local strip = new("Frame", { Size = UDim2.new(1, 0, 0, 90), BackgroundTransparency = 1, Parent = c }, {
			new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) }),
		})
		local nextDay = s.DailyNext
		for i, reward in Config.DailyRewards do
			local box = new("Frame", {
				Size = UDim2.fromOffset(62, 84), BackgroundColor3 = i == nextDay and ACCENT or CARD, Parent = strip,
			}, { corner(8) })
			label({ Size = UDim2.new(1, 0, 0, 24), Text = "Day " .. i, TextSize = 14, Parent = box })
			label({
				Size = UDim2.new(1, 0, 0, 40), Position = UDim2.fromOffset(0, 30),
				Text = "+" .. Format.Number(reward * (1 + s.Rebirths)), TextSize = 14, TextColor3 = GOLD, Parent = box,
			})
		end
		label({
			Size = UDim2.new(1, 0, 0, 60), Position = UDim2.fromOffset(0, 110), TextWrapped = true, TextSize = 15,
			Text = "Come back every day to keep your streak going. VIP doubles every reward!", Parent = c,
		})
		local claim = button(s.DailyReady and "CLAIM" or "Come back later", s.DailyReady and GREEN or GRAY, UDim2.fromOffset(240, 50), c)
		claim.Position = UDim2.new(0.5, -120, 0, 190)
		claim.TextSize = 22
		claim.Activated:Connect(function()
			if s.DailyReady then
				task.spawn(function()
					Remotes.ClaimDaily:InvokeServer()
				end)
			end
		end)
	end,
}

-- Daily quests ------------------------------------------------------------------------------------
local function questsReady(s)
	for _, q in s.Quests or {} do
		if not q.Claimed and q.Progress >= q.Goal then
			return true
		end
	end
	return false
end

builders.Quests = {
	title = "Daily Quests",
	sig = function(s)
		local parts = {}
		for _, q in s.Quests or {} do
			table.insert(parts, q.Name .. q.Progress .. tostring(q.Claimed))
		end
		return table.concat(parts, "|") .. math.floor(math.max(0, s.NextSpin) / 60) .. math.floor(math.max(0, s.NextTower) / 60)
	end,
	build = function(c)
		local s = state
		local scroll = scrollList(c)
		for i, q in s.Quests or {} do
			local done = q.Progress >= q.Goal
			local text, color, onClick
			if q.Claimed then
				text, color = "Claimed ✔", GREEN
			elseif done then
				text, color = "CLAIM", GOLD
				onClick = function()
					Remotes.ClaimQuest:InvokeServer(i)
				end
			else
				text, color = Format.Number(q.Progress) .. " / " .. Format.Number(q.Goal), GRAY
			end
			row(scroll, i, q.Name, "Reward: 💵 " .. Format.Number(q.Reward), text, color, onClick)
		end
		label({
			Size = UDim2.new(1, -10, 0, 26), LayoutOrder = 10, TextSize = 15, TextColor3 = GOLD,
			Text = "Finish all three for a bonus! New quests every day.", Parent = scroll,
		})
		local function timer(seconds, ready, waiting)
			return seconds <= 0 and ready or (waiting .. Format.Time(seconds))
		end
		label({
			Size = UDim2.new(1, -10, 0, 48), LayoutOrder = 11, TextSize = 15, TextWrapped = true,
			TextColor3 = Color3.fromRGB(200, 205, 230),
			Text = "🎡 Lucky Wheel (hub): " .. timer(s.NextSpin, "FREE SPIN READY!", "next free spin in ")
				.. "\n🗼 Sky Tower chest: " .. timer(s.NextTower, "READY! Climb to the top", "refills in "),
			Parent = scroll,
		})
	end,
}

-- Minimap -----------------------------------------------------------------------------------------
-- A live map in the top-right: bases, the hub, the Sky Tower, thieves (red), free crystals (gold).
local MAP_HALF = 210
local minimap = new("Frame", {
	Size = UDim2.fromOffset(180, 180),
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -12, 0, 12),
	BackgroundColor3 = Color3.fromRGB(40, 90, 50),
	BackgroundTransparency = 0.15,
	ClipsDescendants = true,
	Parent = gui,
}, { corner(14), new("UIStroke", { Thickness = 2, Color = WHITE, Transparency = 0.4 }) })
local function toMap(position)
	return UDim2.fromScale((position.X + MAP_HALF) / (MAP_HALF * 2), (position.Z + MAP_HALF) / (MAP_HALF * 2))
end
local function dot(color, size, z)
	return new("Frame", {
		Size = UDim2.fromOffset(size, size), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = color,
		ZIndex = z or 2, Parent = minimap,
	}, { new("UICorner", { CornerRadius = UDim.new(1, 0) }) })
end
-- Hub.
local hubDot = dot(Color3.fromRGB(120, 125, 150), 26, 1)
hubDot.Position = toMap(Vector3.zero)
local plotIcons = {}
local towerIcon = label({ Size = UDim2.fromOffset(18, 18), AnchorPoint = Vector2.new(0.5, 0.5), Text = "🗼", TextScaled = true, ZIndex = 3, Parent = minimap })
towerIcon.Visible = false
local homeLabel = label({ Size = UDim2.fromOffset(40, 14), AnchorPoint = Vector2.new(0.5, 1), Text = "YOU", TextSize = 11, ZIndex = 5, Parent = minimap })
homeLabel.Visible = false
local playerDots, crystalDots = {}, {}

local function refreshMinimap()
	local world = workspace:FindFirstChild("World")
	if not world then
		return
	end
	local plotsFolder = world:FindFirstChild("Plots")
	local myIndex = player:GetAttribute("PlotIndex")
	if plotsFolder then
		for _, model in plotsFolder:GetChildren() do
			local floor = model:FindFirstChild("Floor")
			if floor then
				local icon = plotIcons[model]
				if not icon then
					icon = new("Frame", { Size = UDim2.fromOffset(22, 22), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 1, Parent = minimap }, { corner(4) })
					plotIcons[model] = icon
				end
				icon.Position = toMap(floor.Position)
				icon.Rotation = -floor.Orientation.Y
				local mine = myIndex and model.Name == "Plot" .. myIndex
				local beam = model:FindFirstChild("GateBeam")
				icon.BackgroundColor3 = mine and GREEN or (beam and beam.Color or GRAY)
				icon.BackgroundTransparency = mine and 0 or 0.35
				if mine then
					homeLabel.Visible = true
					homeLabel.Position = toMap(floor.Position) - UDim2.fromOffset(0, 12)
				end
			end
		end
	end
	local fun = world:FindFirstChild("Fun")
	local pillar = fun and fun:FindFirstChild("TowerPillar")
	if pillar then
		towerIcon.Visible = true
		towerIcon.Position = toMap(pillar.Position)
	end
	-- Players: you (white, big), thieves carrying (red), everyone else (light gray).
	local seen = {}
	for _, other in Players:GetPlayers() do
		local root = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
		if root then
			seen[other] = true
			local d = playerDots[other]
			if not d then
				d = dot(WHITE, 6, 6)
				playerDots[other] = d
			end
			d.Position = toMap(root.Position)
			local carrying = other:GetAttribute("Carrying") ~= nil
			d.BackgroundColor3 = other == player and WHITE or (carrying and RED or Color3.fromRGB(200, 200, 210))
			d.Size = UDim2.fromOffset(other == player and 10 or (carrying and 9 or 6), other == player and 10 or (carrying and 9 or 6))
		end
	end
	for other, d in playerDots do
		if not seen[other] then
			d:Destroy()
			playerDots[other] = nil
		end
	end
	-- Free crystals (meteors / dropped loot).
	local dynamic = workspace:FindFirstChild("Dynamic")
	local free = dynamic and dynamic:FindFirstChild("FreeCrystals")
	local seenCrystals = {}
	for _, crystal in free and free:GetChildren() or {} do
		if crystal:IsA("BasePart") then
			seenCrystals[crystal] = true
			local d = crystalDots[crystal]
			if not d then
				d = dot(GOLD, 8, 4)
				crystalDots[crystal] = d
			end
			d.Position = toMap(crystal.Position)
		end
	end
	for crystal, d in crystalDots do
		if not seenCrystals[crystal] then
			d:Destroy()
			crystalDots[crystal] = nil
		end
	end
end
task.spawn(function()
	while true do
		task.wait(0.2)
		refreshMinimap()
	end
end)

local homeButton = button("🏠 Go home", GREEN, UDim2.fromOffset(180, 34), gui)
homeButton.AnchorPoint = Vector2.new(1, 0)
homeButton.Position = UDim2.new(1, -12, 0, 198)

-- Our minimap sits where Roblox's player list would go. Name tags already show everyone's
-- steals, so hide the list instead of covering it.
pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
end)
-- Smaller screens (phones): a smaller map.
if UserInputService.TouchEnabled then
	minimap.Size = UDim2.fromOffset(130, 130)
	homeButton.Size = UDim2.fromOffset(130, 30)
	homeButton.Position = UDim2.new(1, -12, 0, 146)
end
homeButton.TextSize = 16
homeButton.Activated:Connect(function()
	Remotes.GoHome:FireServer()
end)

-- How to play ------------------------------------------------------------------------------------
builders.Help = {
	title = "How to play Crystal Heist",
	sig = function()
		return "help"
	end,
	build = function(c)
		local scroll = scrollList(c)
		local steps = {
			{ "1. Buy crystals", "Crystals ride the belt in the hub. Hold E to buy one. It goes onto a pad in your base." },
			{ "2. Collect cash", "Your crystals earn cash every second. Step on the green COLLECT plate in your base." },
			{ "3. Steal!", "Sneak into another base, hold E on a crystal and run it home. You'll be slower and glow red." },
			{ "4. Bonk thieves", "Click with your Bonk Bat to knock a thief down. They drop the crystal and it flies home." },
			{ "5. Lock your base", "The LOCK button keeps everyone out for 30 seconds. Use it when someone is coming!" },
			{ "6. Watch for events", "Meteor showers drop free rare crystals in the hub. Grab one and race home!" },
			{ "7. Explore!", "Launch pads fling you to bases, speed strips make you fast, and green cash shards hide all over the map." },
			{ "8. Free stuff", "Climb the Sky Tower for a chest, spin the free Lucky Wheel, and finish your 3 daily Quests." },
		}
		for i, step in steps do
			local frame = new("Frame", { Size = UDim2.new(1, -10, 0, 62), BackgroundColor3 = CARD, LayoutOrder = i, Parent = scroll }, { corner(10) })
			label({ Size = UDim2.new(1, -16, 0, 24), Position = UDim2.fromOffset(10, 4), Text = step[1], TextSize = 18, TextColor3 = GOLD,
				TextXAlignment = Enum.TextXAlignment.Left, Parent = frame })
			label({ Size = UDim2.new(1, -16, 0, 32), Position = UDim2.fromOffset(10, 28), Text = step[2], TextSize = 13, TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Parent = frame })
		end
	end,
}

-- Bottom bar -------------------------------------------------------------------------------------
local bar = new("Frame", {
	Size = UDim2.fromOffset(420, 56),
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -14),
	BackgroundTransparency = 1,
	Parent = gui,
}, {
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 8) }),
})
bar.Size = UDim2.fromOffset(624, 56)
local dailyDot, questDot
for _, entry in { { "Base", ACCENT }, { "Shop", GOLD }, { "Style", PURPLE }, { "Quests", GREEN }, { "Daily", RED }, { "Help", GRAY } } do
	local name, color = entry[1], entry[2]
	local b = button(name == "Help" and "?" or name, color, UDim2.fromOffset(name == "Help" and 56 or 96, 52), bar)
	b.TextSize = 20
	b.Activated:Connect(function()
		openPanel(name)
	end)
	if name == "Shop" then
		-- Gentle glow so the shop is easy to find (no fake urgency).
		local glow = b:FindFirstChildOfClass("UIStroke") -- reuse the button's own border
		glow.Thickness = 3
		glow.Color = WHITE
		glow.Transparency = 0.2
		TweenService:Create(glow, TweenInfo.new(1.1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Transparency = 0.9 }):Play()
	end
	if name == "Daily" or name == "Quests" then
		local notice = new("Frame", {
			Size = UDim2.fromOffset(16, 16), Position = UDim2.new(1, -8, 0, -8), BackgroundColor3 = WHITE, Visible = false, Parent = b,
		}, { new("UICorner", { CornerRadius = UDim.new(1, 0) }) })
		if name == "Daily" then
			dailyDot = notice
		else
			questDot = notice
		end
	end
end

-- Contextual purchase offer -------------------------------------------------------------------------
local offerFrame = new("Frame", {
	Size = UDim2.fromOffset(300, 104),
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -16, 1, -206),
	BackgroundColor3 = BG,
	Visible = false,
	Parent = gui,
}, { corner(12), new("UIStroke", { Thickness = 2, Color = GOLD }) })
if UserInputService.TouchEnabled then
	-- Short phone screens: sit centered just above the bottom bar, clear of the minimap and jump button.
	offerFrame.AnchorPoint = Vector2.new(0.5, 1)
	offerFrame.Position = UDim2.new(0.5, 0, 1, -80)
end
local offerText = label({
	Size = UDim2.new(1, -16, 0, 50), Position = UDim2.fromOffset(8, 6), TextWrapped = true, TextSize = 15,
	TextXAlignment = Enum.TextXAlignment.Left, Parent = offerFrame,
})
local offerBuy = button("Buy", GOLD, UDim2.fromOffset(134, 34), offerFrame)
offerBuy.Position = UDim2.fromOffset(8, 62)
local offerClose = button("No thanks", GRAY, UDim2.fromOffset(134, 34), offerFrame)
offerClose.Position = UDim2.fromOffset(152, 62)
local offerProduct, offerToken = nil, 0

local offerIsPass = false
local function showOffer(info)
	local product = info.Pass and Config.GamePasses[info.Pass] or Config.Products[info.Product or ""]
	if not product then
		return
	end
	offerToken += 1
	local token = offerToken
	offerProduct = product
	offerIsPass = info.Pass ~= nil
	offerText.Text = info.Text
	offerBuy.Text = "R$ " .. product.Price
	offerFrame.Visible = true
	task.delay(20, function()
		if token == offerToken then
			offerFrame.Visible = false
		end
	end)
end
offerBuy.Activated:Connect(function()
	if offerProduct then
		if offerIsPass then
			promptPass(offerProduct)
		else
			promptProduct(offerProduct)
		end
	end
	offerFrame.Visible = false
	offerToken += 1
end)
offerClose.Activated:Connect(function()
	offerFrame.Visible = false
	offerToken += 1
end)

-- "You're missing X cash" pop-up ------------------------------------------------------------------
-- Appears when you try to buy something you can't afford, offering the pack that covers the gap.
-- The bar shows when the pop-up closes by itself; the offer and price never change.
local missing = new("Frame", {
	Size = UDim2.fromOffset(380, 196),
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.42),
	BackgroundColor3 = Color3.fromRGB(18, 60, 34),
	Visible = false,
	ZIndex = 30,
	Parent = gui,
}, { corner(18), new("UIStroke", { Thickness = 4, Color = Color3.fromRGB(110, 255, 150) }), new("UIScale", { Scale = 1 }) })
label({
	Size = UDim2.new(1, -20, 0, 36), Position = UDim2.fromOffset(10, 8), TextSize = 26, TextColor3 = WHITE, ZIndex = 31,
	Text = "NOT ENOUGH CASH", Parent = missing,
})
local missingAmount = label({
	Size = UDim2.new(1, -20, 0, 40), Position = UDim2.fromOffset(10, 42), TextSize = 30, ZIndex = 31,
	TextColor3 = Color3.fromRGB(255, 225, 80), Parent = missing,
})
local missingDeal = label({
	Size = UDim2.new(1, -20, 0, 40), Position = UDim2.fromOffset(10, 84), TextSize = 16, TextWrapped = true, ZIndex = 31,
	Parent = missing,
})
local missingBuy = button("BUY", Color3.fromRGB(60, 200, 90), UDim2.fromOffset(220, 44), missing)
missingBuy.Position = UDim2.new(0.5, -150, 0, 130)
missingBuy.TextSize = 22
missingBuy.ZIndex = 31
local missingClose = button("X", GRAY, UDim2.fromOffset(70, 44), missing)
missingClose.Position = UDim2.new(0.5, 80, 0, 130)
missingClose.ZIndex = 31
local missingBarBack = new("Frame", {
	Size = UDim2.new(1, -24, 0, 6), Position = UDim2.new(0, 12, 1, -12), BackgroundColor3 = Color3.fromRGB(10, 30, 18),
	ZIndex = 31, Parent = missing,
}, { corner(3) })
local missingBar = new("Frame", {
	Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(110, 255, 150), ZIndex = 32, Parent = missingBarBack,
}, { corner(3) })
local missingProduct, missingToken = nil, 0

local function hideMissing()
	missingToken += 1
	missing.Visible = false
end

local function showMissing(info)
	local product = Config.Products[info.Product]
	if not product then
		return
	end
	missingToken += 1
	local token = missingToken
	missingProduct = product
	missingAmount.Text = "You're missing 💵 " .. Format.Number(info.Shortfall)
	missingDeal.Text = "for " .. tostring(info.What) .. ". " .. product.Name .. " gives 💵 " .. Format.Number(info.Gives)
		.. (info.First and " (2x first pack!)" or "") .. (info.Product == "StarterPack" and " + a Ruby crystal" or "")
		.. (info.Covers == false and (". That gets you " .. math.floor(info.Gives / info.Shortfall * 100) .. "% of the way.") or "")
	missingBuy.Text = "BUY  R$ " .. product.Price
	missing.Visible = true
	missing.UIScale.Scale = 0.4
	TweenService:Create(missing.UIScale, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	missingBar.Size = UDim2.fromScale(1, 1)
	TweenService:Create(missingBar, TweenInfo.new(info.Seconds or 12, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(0, 1) }):Play()
	sound(0.7, 0.5)
	task.delay(info.Seconds or 12, function()
		if token == missingToken then
			hideMissing()
		end
	end)
end
missingBuy.Activated:Connect(function()
	if missingProduct then
		promptProduct(missingProduct)
	end
	hideMissing()
end)
missingClose.Activated:Connect(hideMissing)

-- Remote handlers ------------------------------------------------------------------------------------
local warnedSaving = false
local shownHelp = false
Remotes.State.OnClientEvent:Connect(function(newState)
	local first = state == nil
	if first and player:GetAttribute("SavingOff") and not warnedSaving then
		warnedSaving = true
		task.delay(1, toast, "Test mode: progress won't save. Turn on Studio API access (see Output).")
	end
	state = newState
	stateAt = os.clock()
	dailyDot.Visible = newState.DailyReady
	questDot.Visible = questsReady(newState)
	if first and not shownHelp and newState.CrystalCount == 0 and newState.Rebirths == 0 then
		shownHelp = true
		task.delay(1.5, openPanel, "Help")
	end
	refreshHud()
	refreshPanel()
end)

-- Keep asking until the server has our state (it may still be loading our data).
task.spawn(function()
	while not state do
		Remotes.RequestState:FireServer()
		task.wait(2)
	end
end)

Remotes.Notify.OnClientEvent:Connect(function(info)
	local kind = info.Type
	if kind == "Toast" then
		toast(info.Text)
	elseif kind == "Feed" then
		addFeed(info.Text, info.Color)
	elseif kind == "Banner" then
		showBanner(info.Title, info.Text, GOLD, 6)
		sound(0.8, 0.7)
	elseif kind == "Offer" then
		showOffer(info)
	elseif kind == "MissingCash" then
		showMissing(info)
	elseif kind == "Collect" then
		floatText(info.Position, "+" .. Format.Number(info.Amount), GOLD, 200)
		sound(1.2, 0.5)
	elseif kind == "Buy" then
		sound(1, 0.5)
	elseif kind == "Bonk" then
		floatText(info.Position, "BONK!", Color3.fromRGB(255, 90, 120), 220)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and (root.Position - info.Position).Magnitude < 4 then
			shake(1.2, 0.4)
		end
	elseif kind == "Meteor" then
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and (root.Position - info.Position).Magnitude < 80 then
			shake(0.8, 0.5)
		end
	elseif kind == "Alarm" then
		flashAlarm()
		showBanner("THIEF!", info.Text, RED, 4)
	elseif kind == "Robbed" then
		showBanner("ROBBED!", info.Text, RED, 4)
	elseif kind == "Secured" then
		showBanner("SECURED!", info.Text, GREEN, 3)
		sound(1.5, 0.7)
	elseif kind == "Rate" then
		showBanner("HAVING FUN?", "Tap 👍 on the game page. It helps other players find Crystal Heist!", GOLD, 6)
	end
end)

refreshCarry()

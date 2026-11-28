-- The shop plaza: eight bright stalls in a ring between the hub and the bases.
-- Everything in the shop menus is also here as a real object you walk up to and buy,
-- so nothing is hidden behind a button.
local CollectionService = game:GetService("CollectionService")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Cosmetics = require(script.Parent.Cosmetics)
local DataService = require(script.Parent.DataService)
local Economy = require(script.Parent.Economy)
local Visuals = require(script.Parent.Visuals)
local World = require(script.Parent.World)

local Plaza = {}

local RADIUS = 86
local folder

local PASS_ICONS = { DoubleIncome = "💰", FastHands = "⚡", LongLock = "🔒", ExtraPads = "➕", VIP = "👑" }
local PRODUCT_ICONS = { ServerLuck = "🍀", Boost = "🔥", GalaxyBundle = "🌌", InstantLock = "🔐", StarterPack = "🎁" }

-- Purchase helpers (the server can open Roblox purchase prompts directly) ----------------
local function notSetUp(player)
	Economy.Toast(player, "This item isn't on sale yet (its Id in Config.luau is 0).")
end

-- Purchase prompts can throw (bad Id, service hiccup); never let that break the stall.
local function safePrompt(player, fn)
	local ok, err = pcall(fn)
	if not ok then
		warn("[Plaza] purchase prompt failed:", err)
		Economy.Toast(player, "The shop couldn't open that right now. Try again in a moment.")
	end
end

local function buyProduct(player, key)
	local info = Config.Products[key]
	local data = DataService.Get(player)
	if info.OneTime and data and data.StarterBought then
		return Economy.Toast(player, "You already got the " .. info.Name .. "!")
	end
	if info.Id == 0 then
		return notSetUp(player)
	end
	safePrompt(player, function()
		MarketplaceService:PromptProductPurchase(player, info.Id)
	end)
end

local function buyPass(player, key)
	local info = Config.GamePasses[key]
	if Economy.HasPass(player, key) then
		return Economy.Toast(player, "You own " .. info.Name .. "!")
	end
	if info.Id == 0 then
		return notSetUp(player)
	end
	safePrompt(player, function()
		MarketplaceService:PromptGamePassPurchase(player, info.Id)
	end)
end

local function buyClub(player)
	if Economy.IsClub(player) then
		return Economy.Toast(player, "You're in " .. Config.Subscription.Name .. "!")
	end
	if Config.Subscription.Id == "" then
		return notSetUp(player)
	end
	safePrompt(player, function()
		MarketplaceService:PromptSubscriptionPurchase(player, Config.Subscription.Id)
	end)
end

local function getStyle(player, category, key)
	local item = Config.Styles[category].Items[key]
	local data = DataService.Get(player)
	if not data then
		return
	end
	if Cosmetics.CanUse(player, category, key) then
		if data.Style[category] == key then
			return Economy.Toast(player, item.Name .. " is already equipped.")
		end
		return Cosmetics.Handle(player, "Equip", category, key)
	end
	if item.Cost then
		return Cosmetics.Handle(player, "Buy", category, key)
	elseif item.Price then
		if item.Id == 0 then
			return notSetUp(player)
		end
		return safePrompt(player, function()
			MarketplaceService:PromptProductPurchase(player, item.Id)
		end)
	elseif item.VIPOnly then
		return buyPass(player, "VIP")
	elseif item.ClubOnly then
		return buyClub(player)
	elseif item.Steals then
		return Economy.Toast(player, "Steal " .. item.Steals .. " crystals to earn this title!")
	end
end

-- Building blocks --------------------------------------------------------------------------
local function part(props)
	props.Parent = props.Parent or folder
	return Visuals.Part(props)
end

-- A stall facing the hub. Returns a function that gives the CFrame of item slot i of n.
local function stall(index, title, subtitle, color)
	local angle = (index - 0.5) / 8 * math.pi * 2
	local center = Vector3.new(math.cos(angle) * RADIUS, 0, math.sin(angle) * RADIUS)
	local cf = CFrame.lookAt(center, World.HubCenter)
	local function at(offset)
		return cf * CFrame.new(offset)
	end
	part({ Name = "Stall", Size = Vector3.new(32, 1, 16), CFrame = at(Vector3.new(0, 0.5, 0)), Color = color:Lerp(Color3.new(0.1, 0.1, 0.15), 0.6), Material = Enum.Material.SmoothPlastic })
	part({ Name = "Trim", Size = Vector3.new(33, 0.4, 17), CFrame = at(Vector3.new(0, 0.2, 0)), Color = color, Material = Enum.Material.Neon })
	part({ Name = "Back", Size = Vector3.new(32, 12, 1), CFrame = at(Vector3.new(0, 6.5, 8)), Color = color:Lerp(Color3.new(1, 1, 1), 0.15), Material = Enum.Material.SmoothPlastic })
	for _, x in { -15.5, 15.5 } do
		part({ Name = "Pillar", Size = Vector3.new(1.2, 16, 1.2), CFrame = at(Vector3.new(x, 8.5, -7)), Color = color, Material = Enum.Material.Neon })
	end
	local roof = part({ Name = "Roof", Size = Vector3.new(34, 1.2, 18), CFrame = at(Vector3.new(0, 16.8, 0.5)), Color = color, Material = Enum.Material.Neon, Transparency = 0.2 })
	Visuals.Billboard(roof, {
		{ title, Color3.new(1, 1, 1), 44 },
		{ subtitle, color:Lerp(Color3.new(1, 1, 1), 0.5), 22 },
	}, 4, 420, 260)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 26
	light.Brightness = 2
	light.Parent = roof
	return function(i, n)
		local spacing = math.min(6, 28 / n)
		local x = (i - (n + 1) / 2) * spacing
		return at(Vector3.new(x, 1, 2))
	end
end

-- A pedestal with a display on top, a label and a "Get" prompt.
local function display(slotCF, color, lines, onTrigger, buildTop, hold, actionText)
	local pedestal = part({
		Name = "Pedestal",
		Size = Vector3.new(3.4, 2.4, 3.4),
		CFrame = slotCF * CFrame.new(0, 1.2, 0),
		Color = color:Lerp(Color3.new(0, 0, 0), 0.35),
		Material = Enum.Material.SmoothPlastic,
	})
	part({ Name = "Rim", Size = Vector3.new(3.8, 0.3, 3.8), CFrame = slotCF * CFrame.new(0, 2.5, 0), Color = color, Material = Enum.Material.Neon })
	local top = buildTop(slotCF * CFrame.new(0, 4.6, 0))
	Visuals.Billboard(top, lines, 3.2, 150, 28)
	local prompt = Visuals.Prompt(pedestal, actionText or "Get", "", hold or 0.25, 7)
	prompt.Triggered:Connect(onTrigger)
	return pedestal, top
end

local function orb(cf, color, icon, size)
	local ball = part({ Name = "Orb", Shape = Enum.PartType.Ball, Size = Vector3.one * (size or 2.6), CFrame = cf, Color = color, Material = Enum.Material.Neon, CanCollide = false })
	CollectionService:AddTag(ball, "Bob")
	if icon then
		local gui = Instance.new("BillboardGui")
		gui.Size = UDim2.fromOffset(60, 60)
		gui.AlwaysOnTop = false
		gui.LightInfluence = 0
		gui.Adornee = ball
		local text = Instance.new("TextLabel")
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundTransparency = 1
		text.TextScaled = true
		text.Text = icon
		text.Parent = gui
		gui.Parent = ball
	end
	local sparkles = Instance.new("Sparkles")
	sparkles.SparkleColor = color
	sparkles.Parent = ball
	return ball
end

local GREEN = Color3.fromRGB(70, 220, 110)
local GOLD = Color3.fromRGB(255, 205, 60)
local PRICE = Color3.fromRGB(255, 225, 90)
local DESC = Color3.fromRGB(220, 225, 245)

-- Stalls --------------------------------------------------------------------------------------
local function cashStand()
	local slot = stall(1, "💵 CASH STAND", "Bigger stacks = more cash per Robux", GREEN)
	for i, key in Config.CashOrder do
		local info = Config.Products[key]
		local lines = {
			{ info.Name, Color3.new(1, 1, 1), 22 },
			{ "💵 " .. Format.Number(info.Coins) .. " (x rebirths)", PRICE, 18 },
			{ "R$ " .. info.Price, GREEN, 22 },
		}
		if info.Badge then
			table.insert(lines, 1, { info.Badge, GOLD, 18 })
		end
		display(slot(i, #Config.CashOrder), GREEN, lines, function(player)
			buyProduct(player, key)
		end, function(cf)
			-- A stack of cash bricks: taller for bigger packs.
			local layers = info.Size or 1
			local top
			for layer = 1, layers do
				top = part({
					Name = "Cash",
					Size = Vector3.new(2.4, 0.5, 1.3),
					CFrame = cf * CFrame.new(0, -2 + layer * 0.55, 0) * CFrame.Angles(0, math.rad(layer * 9), 0),
					Color = Color3.fromRGB(60, 190, 90),
					Material = Enum.Material.SmoothPlastic,
					CanCollide = false,
				})
				part({
					Name = "Band",
					Size = Vector3.new(0.5, 0.55, 1.35),
					CFrame = top.CFrame,
					Color = GOLD,
					Material = Enum.Material.Neon,
					CanCollide = false,
				})
			end
			return top
		end)
	end
end

local function passHall()
	local color = Color3.fromRGB(90, 130, 255)
	local slot = stall(2, "🏆 PASS HALL", "Buy once, keep forever", color)
	for i, key in Config.PassOrder do
		local info = Config.GamePasses[key]
		display(slot(i, #Config.PassOrder), color, {
			{ info.Name, Color3.new(1, 1, 1), 22 },
			{ info.Desc, DESC, 40 },
			{ "R$ " .. info.Price, GREEN, 22 },
		}, function(player)
			buyPass(player, key)
		end, function(cf)
			return orb(cf, key == "VIP" and GOLD or color, PASS_ICONS[key])
		end)
	end
end

local function styleLines(item)
	local how
	if item.Free then
		how = "FREE"
	elseif item.Cost then
		how = "💵 " .. Format.Number(item.Cost)
	elseif item.Price then
		how = "R$ " .. item.Price
	elseif item.VIPOnly then
		how = "VIP only"
	elseif item.ClubOnly then
		how = "Club only"
	else
		how = "Earned"
	end
	return { { item.Name, Color3.new(1, 1, 1), 22 }, { how, GREEN, 22 } }
end

local function batRack()
	local color = Color3.fromRGB(255, 90, 140)
	local slot = stall(3, "🏏 BAT RACK", "Walk up to equip or buy a bat skin", color)
	local group = Config.Styles.Bat
	for i, key in group.Order do
		local item = group.Items[key]
		display(slot(i, #group.Order), color, styleLines(item), function(player)
			getStyle(player, "Bat", key)
		end, function(cf)
			local handle = part({
				Name = "BatHandle", Size = Vector3.new(0.6, 3.6, 0.6), CFrame = cf * CFrame.Angles(0, 0, math.rad(25)),
				Color = item.Handle, Material = item.Material, CanCollide = false,
			})
			local tip = part({
				Name = "BatTip", Shape = Enum.PartType.Ball, Size = Vector3.one * 1.3, CFrame = handle.CFrame * CFrame.new(0, 1.9, 0),
				Color = item.Tip, Material = item.Material == Enum.Material.Wood and Enum.Material.Neon or item.Material, CanCollide = false,
			})
			if item.Sparkles then
				local s = Instance.new("Sparkles")
				s.SparkleColor = item.Tip
				s.Parent = tip
			end
			return tip
		end)
	end
end

local function themeStall()
	local color = Color3.fromRGB(255, 150, 50)
	local slot = stall(4, "🏰 BASE THEMES", "Make your base the one everyone wants to rob", color)
	local group = Config.Styles.Theme
	for i, key in group.Order do
		local item = group.Items[key]
		display(slot(i, #group.Order), color, styleLines(item), function(player)
			getStyle(player, "Theme", key)
		end, function(cf)
			local cube = part({
				Name = "MiniBase", Size = Vector3.new(3, 2, 3), CFrame = cf * CFrame.new(0, -0.6, 0),
				Color = item.Wall or Color3.fromRGB(200, 120, 90), Material = item.WallMaterial or Enum.Material.Brick, CanCollide = false,
			})
			part({
				Name = "MiniFloor", Size = Vector3.new(3.2, 0.3, 3.2), CFrame = cf * CFrame.new(0, 0.55, 0),
				Color = item.Accent or Color3.fromRGB(255, 200, 80), Material = Enum.Material.Neon, CanCollide = false,
			})
			return cube
		end)
	end
end

local function trailStall()
	local color = Color3.fromRGB(80, 220, 255)
	local slot = stall(5, "✨ TRAILS", "Leave a glowing trail wherever you run", color)
	local group = Config.Styles.Trail
	for i, key in group.Order do
		local item = group.Items[key]
		display(slot(i, #group.Order), color, styleLines(item), function(player)
			getStyle(player, "Trail", key)
		end, function(cf)
			local first = item.Colors and item.Colors[1] or Color3.fromRGB(120, 120, 130)
			local ball = orb(cf, first, nil, 2)
			if item.Colors then
				local points = {}
				for j, c in item.Colors do
					table.insert(points, ColorSequenceKeypoint.new(#item.Colors == 1 and 0 or (j - 1) / (#item.Colors - 1), c))
				end
				if #points == 1 then
					table.insert(points, ColorSequenceKeypoint.new(1, item.Colors[1]))
				end
				local emitter = Instance.new("ParticleEmitter")
				emitter.Color = ColorSequence.new(points)
				emitter.LightEmission = 1
				emitter.Rate = 18
				emitter.Lifetime = NumberRange.new(0.8, 1.4)
				emitter.Speed = NumberRange.new(2, 4)
				emitter.SpreadAngle = Vector2.new(180, 180)
				emitter.Size = NumberSequence.new(0.5, 0)
				emitter.Parent = ball
			end
			return ball
		end)
	end
end

local function powerStall()
	local color = Color3.fromRGB(120, 255, 140)
	local slot = stall(6, "🍀 POWER-UPS", "Luck, boosts and bundles", color)
	local keys = { "ServerLuck", "Boost", "GalaxyBundle", "InstantLock" }
	for i, key in keys do
		local info = Config.Products[key]
		local lines = { { info.Name, Color3.new(1, 1, 1), 22 }, { info.Desc, DESC, 40 }, { "R$ " .. info.Price, GREEN, 22 } }
		if info.Badge then
			table.insert(lines, 1, { info.Badge, GOLD, 18 })
		end
		display(slot(i, #keys), color, lines, function(player)
			buyProduct(player, key)
		end, function(cf)
			return orb(cf, key == "GalaxyBundle" and Color3.fromRGB(150, 90, 255) or color, PRODUCT_ICONS[key])
		end)
	end
end

local function vipLounge()
	local slot = stall(7, "👑 VIP LOUNGE", "The best deals in the game", GOLD)
	local starter = Config.Products.StarterPack
	display(slot(1, 3), GOLD, {
		{ starter.Badge, GOLD, 18 }, { starter.Name, Color3.new(1, 1, 1), 22 }, { starter.Desc, DESC, 40 }, { "R$ " .. starter.Price, GREEN, 22 },
	}, function(player)
		buyProduct(player, "StarterPack")
	end, function(cf)
		return orb(cf, Color3.fromRGB(255, 90, 90), PRODUCT_ICONS.StarterPack, 3)
	end)
	local sub = Config.Subscription
	display(slot(2, 3), GOLD, {
		{ sub.Name, Color3.new(1, 1, 1), 22 }, { sub.Desc, DESC, 40 }, { "R$ " .. sub.Price .. "/month", GREEN, 22 },
	}, buyClub, function(cf)
		return orb(cf, Color3.fromRGB(255, 120, 200), "💎", 3)
	end)
	display(slot(3, 3), GOLD, {
		{ "Roblox Premium", Color3.new(1, 1, 1), 22 }, { "+" .. math.floor(Config.PremiumBonus * 100) .. "% income here", DESC, 22 },
	}, function(player)
		if player.MembershipType == Enum.MembershipType.Premium then
			return Economy.Toast(player, "You have Premium: +10% income is on!")
		end
		safePrompt(player, function()
			MarketplaceService:PromptPremiumPurchase(player)
		end)
	end, function(cf)
		return orb(cf, Color3.fromRGB(255, 240, 160), "⭐", 3)
	end)
end

local function altarStall(handlers)
	local color = Color3.fromRGB(190, 100, 255)
	local slot = stall(8, "🌀 REBIRTH & DAILY", "Free daily reward + permanent power", color)
	display(slot(1, 2), color, {
		{ "REBIRTH", Color3.new(1, 1, 1), 26 }, { "+" .. math.floor(Config.RebirthBonus * 100) .. "% income forever", DESC, 22 },
	}, handlers.Rebirth, function(cf)
		local ring = part({
			Name = "Altar", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.6, 3.6, 3.6),
			CFrame = cf * CFrame.Angles(0, math.rad(90), 0), Color = color, Material = Enum.Material.Neon, CanCollide = false,
		})
		CollectionService:AddTag(ring, "Spin")
		return ring
	end, 2, "Hold to REBIRTH (resets cash + crystals)")
	display(slot(2, 2), GOLD, {
		{ "FREE DAILY", Color3.new(1, 1, 1), 26 }, { "Come back every day!", DESC, 22 },
	}, handlers.Daily, function(cf)
		local chest = part({ Name = "Chest", Size = Vector3.new(3, 2, 2), CFrame = cf * CFrame.new(0, -0.6, 0), Color = Color3.fromRGB(150, 90, 40), Material = Enum.Material.Wood, CanCollide = false })
		part({ Name = "Lid", Size = Vector3.new(3.1, 0.6, 2.1), CFrame = chest.CFrame * CFrame.new(0, 1.1, 0), Color = GOLD, Material = Enum.Material.Neon, CanCollide = false })
		return chest
	end)
end

function Plaza.Build(handlers)
	folder = Instance.new("Folder")
	folder.Name = "Plaza"
	folder.Parent = workspace:FindFirstChild("World") or workspace
	cashStand()
	passHall()
	batRack()
	themeStall()
	trailStall()
	powerStall()
	vipLounge()
	altarStall(handlers)
end

return Plaza

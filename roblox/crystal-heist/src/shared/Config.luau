-- All game balance + monetization settings live here.
-- Fill in the GamePasses / Products `Id` fields after creating them on the Roblox Creator
-- Dashboard (see HANDOFF.md). Id = 0 means "not set up yet" (the shop shows a reminder).

local Config = {}

Config.GameName = "Crystal Heist"
Config.MaxPlots = 8 -- set the place's Max Players to 8 in Game Settings

-- Economy ----------------------------------------------------------------
Config.StartCoins = 100
Config.StartPads = 4
Config.MaxPads = 12
function Config.PadCost(pads) -- price of the next pad when you own `pads`
	return math.floor(1000 * 3 ^ (pads - Config.StartPads))
end
Config.SellRefund = 0.5 -- selling a crystal returns half its market price
Config.OfflineHours = 2 -- crystals keep earning while you're away, up to this long...
Config.OfflineRate = 0.5 -- ...at half speed

Config.RebirthBonus = 0.5 -- +50% income per rebirth
Config.RebirthPadBonus = 1 -- +1 starting pad per rebirth (up to MaxPads)
function Config.RebirthCost(rebirths)
	return math.floor(1000000 * 4 ^ rebirths)
end

Config.VIPMultiplier = 1.25
Config.BoostMultiplier = 2
Config.FriendBonus = 0.10 -- +10% income per friend in the server...
Config.FriendBonusCap = 5 -- ...up to +50%

-- Daily rewards (multiplied by 1 + rebirths, doubled for VIP)
Config.DailyRewards = { 250, 500, 1000, 2500, 5000, 10000, 50000 }
Config.DailyCooldown = 20 * 3600
Config.DailyStreakWindow = 48 * 3600

-- Heist ------------------------------------------------------------------
Config.StealHold = 1.5 -- seconds to hold E to grab a crystal
Config.FastStealHold = 0.6 -- with the Fast Hands pass
Config.CarrySpeed = 13 -- walk speed while carrying (normal is 16)
Config.FastCarrySpeed = 17 -- with the Fast Hands pass
Config.CarryTimeout = 90 -- seconds before a carried crystal snaps back home
Config.LockDuration = 30
Config.LockCooldown = 60 -- counted from when the lock ends
Config.LongLockMultiplier = 2

-- Bonk bat
Config.BonkRange = 9
Config.BonkCooldown = 0.8
Config.BonkStun = 1.2
Config.BonkImmunity = 2.5 -- can't be bonked again right away
Config.BonkForce = 70
Config.SafeRadius = 22 -- no bonking near the hub spawn

-- Market belt
Config.MarketInterval = 2.5 -- a new crystal every N seconds
Config.MarketTravelTime = 32 -- seconds to ride the whole belt

-- Rarities (Weight = how often the market rolls one) ---------------------
Config.RarityOrder = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret" }
Config.Rarities = {
	Common = { Color = Color3.fromRGB(200, 200, 200), Weight = 45 },
	Uncommon = { Color = Color3.fromRGB(90, 220, 120), Weight = 28 },
	Rare = { Color = Color3.fromRGB(70, 150, 255), Weight = 15 },
	Epic = { Color = Color3.fromRGB(180, 90, 255), Weight = 7.5 },
	Legendary = { Color = Color3.fromRGB(255, 170, 40), Weight = 3.5 },
	Mythic = { Color = Color3.fromRGB(255, 60, 120), Weight = 0.9 },
	Secret = { Color = Color3.fromRGB(20, 20, 20), Weight = 0.1 },
}
Config.AnnounceRarity = { Legendary = true, Mythic = true, Secret = true }

-- Crystals: Income = cash per second while it sits on one of your pads --------
Config.CrystalOrder = {
	"Pebble", "Glass", "Amethyst", "Jade", "Sapphire", "Ruby", "Emerald", "Frost",
	"Sun", "Void", "DragonEye", "Starfall", "Heart",
}
Config.Crystals = {
	Pebble = { Name = "Quartz Pebble", Rarity = "Common", Income = 1, Price = 25, Color = Color3.fromRGB(235, 235, 240), Size = 1.6 },
	Glass = { Name = "Glass Shard", Rarity = "Common", Income = 2, Price = 60, Color = Color3.fromRGB(170, 230, 255), Size = 1.8 },
	Amethyst = { Name = "Amethyst", Rarity = "Uncommon", Income = 5, Price = 200, Color = Color3.fromRGB(160, 90, 230), Size = 2 },
	Jade = { Name = "Jade Chunk", Rarity = "Uncommon", Income = 9, Price = 400, Color = Color3.fromRGB(60, 200, 120), Size = 2.1 },
	Sapphire = { Name = "Sapphire", Rarity = "Rare", Income = 20, Price = 1200, Color = Color3.fromRGB(40, 90, 255), Size = 2.3 },
	Ruby = { Name = "Ruby", Rarity = "Rare", Income = 35, Price = 2500, Color = Color3.fromRGB(230, 30, 60), Size = 2.4 },
	Emerald = { Name = "Emerald Heart", Rarity = "Epic", Income = 90, Price = 9000, Color = Color3.fromRGB(20, 230, 110), Size = 2.6 },
	Frost = { Name = "Frost Prism", Rarity = "Epic", Income = 150, Price = 18000, Color = Color3.fromRGB(150, 240, 255), Size = 2.7 },
	Sun = { Name = "Sun Crystal", Rarity = "Legendary", Income = 400, Price = 60000, Color = Color3.fromRGB(255, 200, 40), Size = 3 },
	Void = { Name = "Void Geode", Rarity = "Legendary", Income = 700, Price = 120000, Color = Color3.fromRGB(70, 20, 120), Size = 3.1 },
	DragonEye = { Name = "Dragon Eye", Rarity = "Mythic", Income = 2000, Price = 500000, Color = Color3.fromRGB(255, 80, 20), Size = 3.4 },
	Starfall = { Name = "Starfall Core", Rarity = "Mythic", Income = 4000, Price = 1200000, Color = Color3.fromRGB(255, 120, 220), Size = 3.5 },
	Heart = { Name = "Heart of the Mountain", Rarity = "Secret", Income = 15000, Price = 6000000, Color = Color3.fromRGB(255, 255, 255), Size = 4 },
}

-- Mutations: rolled when a market crystal spawns. Mult multiplies income and price. ---
Config.MutationOrder = { "Gold", "Diamond", "Rainbow" }
Config.Mutations = {
	Gold = { Mult = 2, Chance = 0.06, Color = Color3.fromRGB(255, 200, 30), Label = "GOLD" },
	Diamond = { Mult = 3, Chance = 0.025, Color = Color3.fromRGB(200, 250, 255), Label = "DIAMOND" },
	Rainbow = { Mult = 5, Chance = 0.008, Color = Color3.fromRGB(255, 100, 200), Label = "RAINBOW" },
}

function Config.CrystalIncome(typeId, mutation)
	local info = Config.Crystals[typeId]
	if not info then
		return 0
	end
	local mut = Config.Mutations[mutation or ""]
	return info.Income * (mut and mut.Mult or 1)
end

function Config.CrystalPrice(typeId, mutation)
	local info = Config.Crystals[typeId]
	if not info then
		return 0
	end
	local mut = Config.Mutations[mutation or ""]
	return info.Price * (mut and mut.Mult or 1)
end

function Config.CrystalTitle(typeId, mutation)
	local info = Config.Crystals[typeId]
	local mut = Config.Mutations[mutation or ""]
	return (mut and (mut.Label .. " ") or "") .. (info and info.Name or typeId)
end

-- Server events (one every EventInterval seconds) --------------------------
Config.EventInterval = 300
Config.Events = {
	MeteorShower = { Name = "METEOR SHOWER", Desc = "Free crystals are falling in the hub! Grab one and run home!", Duration = 45, Meteors = 5 },
	GoldenHour = { Name = "GOLDEN HOUR", Desc = "Every market crystal is GOLD for 60 seconds!", Duration = 60 },
	LuckyMarket = { Name = "LUCKY MARKET", Desc = "Rare crystals are 3x more common for 90 seconds!", Duration = 90, Luck = 3 },
}
Config.MeteorRarities = { { "Epic", 60 }, { "Legendary", 32 }, { "Mythic", 8 } }

-- Monetization ----------------------------------------------------------------
-- Recurring revenue: create a Subscription on the Creator Dashboard and paste its Id
-- (looks like "EXS-1234567890"). Empty string = disabled.
Config.Subscription = {
	Id = "",
	Name = "Heist Club",
	Price = 199,
	IncomeMultiplier = 1.5,
	ExtraPads = 1,
	Desc = "x1.5 income and +1 crystal pad, every month.",
}

Config.PassOrder = { "DoubleIncome", "FastHands", "LongLock", "ExtraPads", "VIP" }
Config.GamePasses = {
	DoubleIncome = { Id = 0, Name = "2x Income", Price = 299, Desc = "Every crystal earns double, forever." },
	FastHands = { Id = 0, Name = "Fast Hands", Price = 249, Desc = "Steal in 0.6s and run faster while carrying." },
	LongLock = { Id = 0, Name = "Long Lock", Price = 199, Desc = "Your base lock lasts twice as long." },
	ExtraPads = { Id = 0, Name = "+2 Crystal Pads", Price = 249, Desc = "Two extra pads beyond the normal max." },
	VIP = { Id = 0, Name = "VIP", Price = 399, Desc = "x1.25 income, double daily rewards, VIP tag." },
}
Config.ExtraPadsBonus = 2

-- Shop tabs. Featured = the items that convert best: one-time value, social, and "right now" buys.
Config.FeaturedOrder = { "StarterPack", "GalaxyBundle", "ServerLuck", "InstantLock", "Boost" }
Config.CashOrder = { "Cash1", "Cash2", "Cash3", "Cash4", "Cash5", "Cash6" }
Config.Products = {
	-- Coins granted = Coins * (1 + rebirths), so packs stay useful late-game.
	StarterPack = { Id = 0, Name = "Starter Pack", Price = 99, Coins = 5000, Crystal = "Ruby", OneTime = true,
		Badge = "ONE TIME", Desc = "5K cash + a Ruby crystal (+35/s). Best deal in the game." },
	GalaxyBundle = { Id = 0, Name = "Galaxy Bundle", Price = 499, Styles = { "Bat_Galaxy", "Theme_Galaxy", "Trail_Galaxy" },
		Badge = "SAVE 37%", Desc = "Galaxy Bat + Galaxy Vault base + Galaxy Trail." },
	ServerLuck = { Id = 0, Name = "Server Luck (15 min)", Price = 149, ServerLuckSeconds = 900,
		Desc = "2x rare crystals for EVERYONE here. Your name goes up in lights." },
	InstantLock = { Id = 0, Name = "Instant Lock", Price = 25, InstantLock = true,
		Desc = "Lock your base right now, even on cooldown." },
	Boost = { Id = 0, Name = "2x Income (15 min)", Price = 79, BoostSeconds = 900, Desc = "Double income for 15 minutes." },
	-- Cash Packs: bigger packs give more cash per Robux (the badges state that true fact).
	-- Size = how big the physical cash stack is at the Cash Stand.
	Cash1 = { Id = 0, Name = "Pocket Cash", Price = 25, Coins = 1000, Size = 1 },
	Cash2 = { Id = 0, Name = "Cash Stack", Price = 79, Coins = 5000, Size = 2 },
	Cash3 = { Id = 0, Name = "Cash Bag", Price = 199, Coins = 25000, Size = 3, Badge = "POPULAR" },
	Cash4 = { Id = 0, Name = "Cash Briefcase", Price = 449, Coins = 75000, Size = 4 },
	Cash5 = { Id = 0, Name = "Cash Safe", Price = 999, Coins = 250000, Size = 5 },
	Cash6 = { Id = 0, Name = "Cash Vault", Price = 1999, Coins = 750000, Size = 6, Badge = "BEST VALUE" },
	-- "Buy it now with Robux" on market belt crystals (press F). One product per rarity.
	BeltRare = { Id = 0, Name = "Instant Rare", Price = 19, BeltRarity = "Rare", Hidden = true },
	BeltEpic = { Id = 0, Name = "Instant Epic", Price = 49, BeltRarity = "Epic", Hidden = true },
	BeltLegendary = { Id = 0, Name = "Instant Legendary", Price = 129, BeltRarity = "Legendary", Hidden = true },
	BeltMythic = { Id = 0, Name = "Instant Mythic", Price = 349, BeltRarity = "Mythic", Hidden = true },
	BeltSecret = { Id = 0, Name = "Instant Secret", Price = 899, BeltRarity = "Secret", Hidden = true },
}
Config.BeltProductByRarity = {}
for key, info in Config.Products do
	if info.BeltRarity then
		Config.BeltProductByRarity[info.BeltRarity] = key
	end
end
Config.BeltReserveSeconds = 25 -- a crystal is held for you while the Robux prompt is open
Config.FirstPackMultiplier = 2 -- your first cash pack ever gives double cash
Config.ServerLuckMultiplier = 2
Config.PremiumBonus = 0.10 -- Roblox Premium members earn +10% (Roblox also pays creators for their playtime)

-- "You're missing X cash" pop-up: shown when you try to buy something you can't afford.
-- The countdown only shows when the pop-up closes on its own; the price never changes.
Config.MissingCashSeconds = 12

-- Fair play (good ratings come from players never feeling cheated) ----------------
Config.NewPlayerShield = 300 -- a brand-new player's base can't be robbed for their first 5 minutes of play
Config.GiftInterval = 300 -- a free gift chest appears in your base every 5 minutes you play
Config.GiftMinCash = 300
Config.GiftIncomeSeconds = 45 -- a gift is worth ~45 seconds of your income
Config.GiftCrystalChance = 0.15 -- ...and sometimes holds a free Rare crystal
-- Interactive map ----------------------------------------------------------------
Config.JumpPadPower = 120 -- upward launch speed (studs/s)
Config.SpeedPadBoost = 12 -- extra walk speed...
Config.SpeedPadSeconds = 5 -- ...for this long
Config.HomeCooldown = 20 -- "Go home" teleport cooldown (never while carrying a crystal)
Config.TowerCooldown = 15 * 60 -- the Sky Tower chest refills for you every 15 minutes
Config.TowerIncomeSeconds = 120 -- the chest is worth ~2 minutes of income...
Config.TowerMinCash = 1500 -- ...and at least this much
Config.ShardInterval = 15 -- a cash shard appears somewhere on the map every 15s...
Config.ShardMax = 14 -- ...up to this many at once
Config.ShardIncomeSeconds = 6
Config.ShardMinCash = 40
Config.SpinCooldown = 20 * 60 -- free Lucky Wheel spin every 20 minutes (no paid spins)
-- Wheel slices. Weight / total = the odds, which are printed on the wheel.
Config.WheelSlices = {
	{ Name = "Cash", Kind = "Cash", IncomeSeconds = 30, Min = 500, Weight = 35, Color = Color3.fromRGB(90, 220, 120) },
	{ Name = "Big Cash", Kind = "Cash", IncomeSeconds = 120, Min = 2000, Weight = 20, Color = Color3.fromRGB(255, 210, 60) },
	{ Name = "2x Income 5m", Kind = "Boost", Seconds = 300, Weight = 18, Color = Color3.fromRGB(255, 120, 60) },
	{ Name = "Rare Crystal", Kind = "Crystal", Rarity = "Rare", Weight = 17, Color = Color3.fromRGB(70, 150, 255) },
	{ Name = "Epic Crystal", Kind = "Crystal", Rarity = "Epic", Weight = 8, Color = Color3.fromRGB(180, 90, 255) },
	{ Name = "Legendary!", Kind = "Crystal", Rarity = "Legendary", Weight = 2, Color = Color3.fromRGB(255, 170, 40) },
}

-- Daily quests: QuestsPerDay are picked each day (the same for everyone). Reward x (1 + rebirths).
Config.QuestsPerDay = 3
Config.QuestAllBonus = 5000
Config.QuestOrder = { "Steal2", "Bonk3", "Collect", "Buy5", "Shards10", "Tower", "Spin" }
Config.Quests = {
	Steal2 = { Name = "Steal 2 crystals", Kind = "Steal", Goal = 2, Reward = 3000 },
	Bonk3 = { Name = "Bonk 3 players", Kind = "Bonk", Goal = 3, Reward = 2000 },
	Collect = { Name = "Collect 10K cash from your vault", Kind = "Collect", Goal = 10000, Reward = 2500 },
	Buy5 = { Name = "Buy 5 crystals at the market", Kind = "Buy", Goal = 5, Reward = 2000 },
	Shards10 = { Name = "Grab 10 cash shards", Kind = "Shard", Goal = 10, Reward = 1500 },
	Tower = { Name = "Reach the top of the Sky Tower", Kind = "Tower", Goal = 1, Reward = 2500 },
	Spin = { Name = "Spin the Lucky Wheel", Kind = "Spin", Goal = 1, Reward = 1000 },
}

Config.RateReminderSteals = 1 -- after your first successful steal each session, a friendly "tap 👍" note (no reward)

-- Styles (cosmetics) ------------------------------------------------------------
-- How each item is unlocked: Free, Cost (coins), Id/Price (Robux developer product),
-- VIPOnly / ClubOnly (from the pass / subscription), Steals (earned by stealing).
-- Owned items are saved as "<Category>_<Key>", for example "Bat_Gold".
Config.StyleCategories = { "Bat", "Theme", "Trail", "Title" }
Config.StyleLabels = { Bat = "Bats", Theme = "Bases", Trail = "Trails", Title = "Titles" }
Config.StyleDefaults = { Bat = "Classic", Theme = "Default", Trail = "None", Title = "Rookie" }
Config.Styles = {
	Bat = {
		Order = { "Classic", "Candy", "Gold", "Neon", "Galaxy", "VIP", "Club" },
		Items = {
			Classic = { Name = "Classic Bat", Free = true, Handle = Color3.fromRGB(150, 95, 50), Tip = Color3.fromRGB(255, 90, 120), Material = Enum.Material.Wood },
			Candy = { Name = "Candy Bat", Cost = 15000, Handle = Color3.fromRGB(255, 255, 255), Tip = Color3.fromRGB(255, 60, 90), Material = Enum.Material.SmoothPlastic },
			Gold = { Name = "Golden Bat", Id = 0, Price = 99, Handle = Color3.fromRGB(255, 200, 50), Tip = Color3.fromRGB(255, 230, 120), Material = Enum.Material.Metal, Shine = true },
			Neon = { Name = "Neon Bat", Id = 0, Price = 149, Handle = Color3.fromRGB(40, 230, 255), Tip = Color3.fromRGB(255, 50, 220), Material = Enum.Material.Neon },
			Galaxy = { Name = "Galaxy Bat", Id = 0, Price = 249, Handle = Color3.fromRGB(45, 25, 110), Tip = Color3.fromRGB(180, 110, 255), Material = Enum.Material.Neon, Sparkles = true },
			VIP = { Name = "VIP Bat", VIPOnly = true, Handle = Color3.fromRGB(25, 25, 30), Tip = Color3.fromRGB(255, 205, 60), Material = Enum.Material.Neon, Sparkles = true },
			Club = { Name = "Club Bat", ClubOnly = true, Handle = Color3.fromRGB(255, 120, 200), Tip = Color3.fromRGB(255, 255, 255), Material = Enum.Material.Neon, Sparkles = true },
		},
	},
	Theme = {
		Order = { "Default", "Ice", "Lava", "Galaxy", "Gold" },
		Items = {
			Default = { Name = "Classic Base", Free = true },
			Ice = { Name = "Ice Fortress", Cost = 50000, Floor = Color3.fromRGB(205, 235, 255), FloorMaterial = Enum.Material.Ice,
				Wall = Color3.fromRGB(150, 210, 255), WallMaterial = Enum.Material.Glacier, Accent = Color3.fromRGB(120, 225, 255) },
			Lava = { Name = "Lava Lair", Id = 0, Price = 199, Floor = Color3.fromRGB(55, 25, 20), FloorMaterial = Enum.Material.Basalt,
				Wall = Color3.fromRGB(110, 35, 20), WallMaterial = Enum.Material.CrackedLava, Accent = Color3.fromRGB(255, 110, 30) },
			Galaxy = { Name = "Galaxy Vault", Id = 0, Price = 299, Floor = Color3.fromRGB(25, 15, 60), FloorMaterial = Enum.Material.Glass,
				Wall = Color3.fromRGB(60, 30, 130), WallMaterial = Enum.Material.Foil, Accent = Color3.fromRGB(180, 100, 255) },
			Gold = { Name = "Golden Palace", VIPOnly = true, Floor = Color3.fromRGB(240, 225, 190), FloorMaterial = Enum.Material.Marble,
				Wall = Color3.fromRGB(255, 200, 60), WallMaterial = Enum.Material.Metal, Accent = Color3.fromRGB(255, 220, 100) },
		},
	},
	Trail = {
		Order = { "None", "Sparkle", "Ocean", "Rainbow", "Galaxy", "Club" },
		Items = {
			None = { Name = "No Trail", Free = true },
			Sparkle = { Name = "Gold Sparkle", Cost = 5000, Colors = { Color3.fromRGB(255, 220, 90), Color3.fromRGB(255, 255, 255) } },
			Ocean = { Name = "Ocean Wave", Cost = 50000, Colors = { Color3.fromRGB(60, 200, 255), Color3.fromRGB(40, 80, 255) } },
			Rainbow = { Name = "Rainbow Trail", Id = 0, Price = 149, Colors = {
				Color3.fromRGB(255, 70, 70), Color3.fromRGB(255, 200, 60), Color3.fromRGB(90, 220, 110),
				Color3.fromRGB(60, 200, 255), Color3.fromRGB(150, 90, 255),
			} },
			Galaxy = { Name = "Galaxy Trail", Id = 0, Price = 249, Colors = { Color3.fromRGB(30, 20, 90), Color3.fromRGB(170, 90, 255), Color3.fromRGB(255, 255, 255) } },
			Club = { Name = "Club Gold", ClubOnly = true, Colors = { Color3.fromRGB(255, 190, 40), Color3.fromRGB(255, 120, 200), Color3.fromRGB(255, 255, 255) } },
		},
	},
	Title = {
		Order = { "Rookie", "Pickpocket", "Thief", "MasterThief", "Legend", "VIP", "Club" },
		Items = {
			Rookie = { Name = "Rookie", Free = true, Color = Color3.fromRGB(200, 200, 200) },
			Pickpocket = { Name = "Pickpocket", Steals = 10, Color = Color3.fromRGB(90, 220, 120) },
			Thief = { Name = "Thief", Steals = 50, Color = Color3.fromRGB(70, 150, 255) },
			MasterThief = { Name = "Master Thief", Steals = 200, Color = Color3.fromRGB(180, 90, 255) },
			Legend = { Name = "Heist Legend", Steals = 1000, Color = Color3.fromRGB(255, 170, 40) },
			VIP = { Name = "VIP", VIPOnly = true, Color = Color3.fromRGB(255, 205, 60) },
			Club = { Name = "Heist Club", ClubOnly = true, Color = Color3.fromRGB(255, 120, 200) },
		},
	},
}

-- Finds the style item sold as the Robux developer product `productId`. Returns "Category_Key".
function Config.StyleByProductId(productId)
	for category, group in Config.Styles do
		for key, item in group.Items do
			if item.Id and item.Id ~= 0 and item.Id == productId then
				return category .. "_" .. key
			end
		end
	end
	return nil
end

function Config.SplitStyle(ownKey)
	local category, key = string.match(ownKey, "^(%a+)_(%w+)$")
	return category, key
end

-- Lookups ---------------------------------------------------------------
function Config.RollWeighted(rng, list) -- list = { {key, weight}, ... }
	local total = 0
	for _, entry in list do
		total += entry[2]
	end
	local roll = rng:NextNumber(0, total)
	for _, entry in list do
		roll -= entry[2]
		if roll <= 0 then
			return entry[1]
		end
	end
	return list[#list][1]
end

Config.CrystalsByRarity = {}
for _, typeId in Config.CrystalOrder do
	local rarity = Config.Crystals[typeId].Rarity
	Config.CrystalsByRarity[rarity] = Config.CrystalsByRarity[rarity] or {}
	table.insert(Config.CrystalsByRarity[rarity], typeId)
end

return Config

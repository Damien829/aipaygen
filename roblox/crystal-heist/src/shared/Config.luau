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

-- Crystals: Income = coins per second while it sits on one of your pads --------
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

Config.ProductOrder = { "StarterPack", "InstantLock", "CoinsSmall", "CoinsMedium", "CoinsLarge", "Boost" }
Config.Products = {
	-- Coins granted = Coins * (1 + rebirths), so packs stay useful late-game.
	StarterPack = { Id = 0, Name = "Starter Pack", Price = 99, Coins = 5000, Crystal = "Ruby", OneTime = true,
		Desc = "5K coins + a Ruby crystal." },
	InstantLock = { Id = 0, Name = "Instant Lock", Price = 25, InstantLock = true,
		Desc = "Lock your base right now, even on cooldown." },
	CoinsSmall = { Id = 0, Name = "Coin Pouch", Price = 49, Coins = 2500, Desc = "+2.5K coins (x rebirths)." },
	CoinsMedium = { Id = 0, Name = "Coin Bag", Price = 199, Coins = 25000, Desc = "+25K coins (x rebirths)." },
	CoinsLarge = { Id = 0, Name = "Coin Vault", Price = 799, Coins = 250000, Desc = "+250K coins (x rebirths)." },
	Boost = { Id = 0, Name = "2x Boost (15 min)", Price = 79, BoostSeconds = 900, Desc = "Double income for 15 minutes." },
}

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

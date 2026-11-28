-- Coins, income multipliers, passes, pads, rebirth, daily rewards, offers and state sync.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)

local Economy = {}

local passes = {} -- [Player] = { [passKey] = true }
local dirty = {} -- [Player] = true
local club = {} -- [Player] = true while subscribed
local friendSets = {} -- [Player] = { [Player] = true }
local lastOffer = {} -- [Player] = os.clock()
local lastMissing = {} -- [Player] = os.clock() of the last "missing cash" pop-up

local function toast(player, text)
	Remotes.Notify:FireClient(player, { Type = "Toast", Text = text })
end
Economy.Toast = toast

function Economy.Feed(text, color)
	Remotes.Notify:FireAllClients({ Type = "Feed", Text = text, Color = color })
end

-- Passes -----------------------------------------------------------------
function Economy.HasPass(player, key)
	local owned = passes[player]
	return owned ~= nil and owned[key] == true
end

function Economy.LoadPasses(player)
	passes[player] = {}
	for key, info in Config.GamePasses do
		if info.Id ~= 0 then
			local ok, owns = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, info.Id)
			end)
			if ok and owns then
				passes[player][key] = true
			end
		end
	end
	player:SetAttribute("FastHands", passes[player].FastHands == true)
	player:SetAttribute("VIP", passes[player].VIP == true)
	Economy.RefreshClub(player)
	Economy.Push(player)
end

function Economy.GrantPass(player, key)
	passes[player] = passes[player] or {}
	passes[player][key] = true
	player:SetAttribute("FastHands", passes[player].FastHands == true)
	player:SetAttribute("VIP", passes[player].VIP == true)
	toast(player, "Purchased " .. Config.GamePasses[key].Name .. "!")
	Economy.Push(player)
end

function Economy.ClearPlayer(player)
	passes[player] = nil
	dirty[player] = nil
	club[player] = nil
	lastOffer[player] = nil
	lastMissing[player] = nil
	for _, set in friendSets do
		set[player] = nil
	end
	friendSets[player] = nil
end

-- Subscription (Heist Club) -------------------------------------------------
function Economy.IsClub(player)
	return club[player] == true
end

function Economy.RefreshClub(player)
	local id = Config.Subscription.Id
	if id == "" then
		return
	end
	local ok, status = pcall(function()
		return MarketplaceService:GetUserSubscriptionStatusAsync(player, id)
	end)
	club[player] = ok and type(status) == "table" and status.IsSubscribed == true
	Economy.Push(player)
end

-- Friends bonus -------------------------------------------------------------
function Economy.TrackFriends(player)
	if not player.Parent then
		return
	end
	friendSets[player] = friendSets[player] or {}
	for _, other in Players:GetPlayers() do
		if other ~= player then
			local ok, isFriend = pcall(function()
				return player:IsFriendsWith(other.UserId)
			end)
			if ok and isFriend and player.Parent and other.Parent then
				friendSets[player][other] = true
				friendSets[other] = friendSets[other] or {}
				friendSets[other][player] = true
				Economy.Push(other)
			end
		end
	end
	if not player.Parent then
		-- Left during the friend checks (they yield); don't leak the set.
		for _, set in friendSets do
			set[player] = nil
		end
		friendSets[player] = nil
		return
	end
	Economy.Push(player)
end

function Economy.FriendBonus(player)
	local count = 0
	for other in friendSets[player] or {} do
		if other.Parent then
			count += 1
		end
	end
	return math.min(count, Config.FriendBonusCap) * Config.FriendBonus
end

-- Contextual purchase offers (only for products that are configured) --------
-- `cooldown` lets urgent offers (Instant Lock during a robbery) show more often.
function Economy.Offer(player, productKey, text, cooldown)
	local info = Config.Products[productKey]
	if not info or info.Id == 0 then
		return
	end
	if lastOffer[player] and os.clock() - lastOffer[player] < (cooldown or 180) then
		return
	end
	lastOffer[player] = os.clock()
	Remotes.Notify:FireClient(player, { Type = "Offer", Product = productKey, Text = text })
end

-- Same as Offer, for a game pass the player doesn't own yet.
function Economy.OfferPass(player, passKey, text, cooldown)
	local info = Config.GamePasses[passKey]
	if not info or info.Id == 0 or Economy.HasPass(player, passKey) then
		return
	end
	if lastOffer[player] and os.clock() - lastOffer[player] < (cooldown or 180) then
		return
	end
	lastOffer[player] = os.clock()
	Remotes.Notify:FireClient(player, { Type = "Offer", Pass = passKey, Text = text })
end

-- Base is full: once every pad is bought, the +2 Pads pass is the only way to grow.
function Economy.OfferMorePads(player)
	local data = DataService.Get(player)
	if data and data.Pads >= Config.MaxPads then
		Economy.OfferPass(player, "ExtraPads", "Base full! +2 Crystal Pads lets you hold two more crystals forever.", 120)
	end
end

-- The player is `shortfall` cash short: offer the smallest pack that covers it (honest, exact numbers).
-- Shown every time a purchase fails for lack of cash (it answers something the player just tried),
-- with only a short throttle so double-clicks don't stack.

function Economy.MissingCash(player, shortfall, what)
	local data = DataService.Get(player)
	if not data or shortfall <= 0 then
		return
	end
	if lastMissing[player] and os.clock() - lastMissing[player] < 3 then
		return
	end
	local scale = 1 + data.Rebirths
	local firstMult = data.FirstPackUsed and 1 or Config.FirstPackMultiplier
	local pick, gives
	if not data.StarterBought and Config.Products.StarterPack.Id ~= 0 and Config.Products.StarterPack.Coins * scale >= shortfall then
		pick, gives = "StarterPack", Config.Products.StarterPack.Coins * scale
	else
		for _, key in Config.CashOrder do
			local info = Config.Products[key]
			if info.Id ~= 0 then
				pick, gives = key, info.Coins * scale * firstMult
				if gives >= shortfall then
					break
				end
			end
		end
	end
	if not pick then
		return -- no cash packs set up yet
	end
	lastMissing[player] = os.clock()
	Remotes.Notify:FireClient(player, {
		Type = "MissingCash",
		Shortfall = shortfall,
		What = what,
		Product = pick,
		Gives = gives,
		First = not data.FirstPackUsed and pick ~= "StarterPack",
		Covers = gives >= shortfall, -- false = even the biggest pack only gets you part of the way
		Seconds = Config.MissingCashSeconds,
	})
end
Economy.OfferCoinsFor = Economy.MissingCash

-- Leaderstats ---------------------------------------------------------------
function Economy.SetupPlayer(player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	for _, name in { "Cash", "Steals" } do
		local value = Instance.new("IntValue")
		value.Name = name
		value.Parent = stats
	end
	stats.Parent = player
	Economy.SyncLeaderstats(player)
end

function Economy.SyncLeaderstats(player)
	local data = DataService.Get(player)
	local stats = player:FindFirstChild("leaderstats")
	if not data or not stats then
		return
	end
	stats.Cash.Value = math.min(math.floor(data.Coins), 2 ^ 53)
	stats.Steals.Value = data.Steals
end

-- Pads ----------------------------------------------------------------------
function Economy.GetMaxSlots(player)
	local data = DataService.Get(player)
	if not data then
		return 0
	end
	local slots = data.Pads
	if Economy.HasPass(player, "ExtraPads") then
		slots += Config.ExtraPadsBonus
	end
	if Economy.IsClub(player) then
		slots += Config.Subscription.ExtraPads
	end
	return slots
end

-- First empty pad index, skipping pads listed in `reserved` ([index] = true).
function Economy.FreePad(player, reserved)
	local data = DataService.Get(player)
	if not data then
		return nil
	end
	for i = 1, Economy.GetMaxSlots(player) do
		local key = tostring(i)
		if not data.Crystals[key] and not (reserved and reserved[i]) then
			return i
		end
	end
	return nil
end

function Economy.BuyPad(player)
	local data = DataService.Get(player)
	if not data then
		return false
	end
	if data.Pads >= Config.MaxPads then
		toast(player, "You already have every pad!")
		return false
	end
	local cost = Config.PadCost(data.Pads)
	if not Economy.SpendCoins(player, cost) then
		toast(player, "You need " .. Format.Number(cost) .. " cash for the next pad.")
		Economy.MissingCash(player, cost - data.Coins, "your next pad")
		return false
	end
	data.Pads += 1
	toast(player, "New crystal pad unlocked! (" .. data.Pads .. " pads)")
	Economy.Push(player)
	return true
end

-- Income --------------------------------------------------------------------
function Economy.GetMultiplier(player)
	local data = DataService.Get(player)
	if not data then
		return 1
	end
	local mult = 1 + Config.RebirthBonus * data.Rebirths
	if Economy.HasPass(player, "DoubleIncome") then
		mult *= 2
	end
	if Economy.HasPass(player, "VIP") then
		mult *= Config.VIPMultiplier
	end
	if data.BoostUntil > os.time() then
		mult *= Config.BoostMultiplier
	end
	if Economy.IsClub(player) then
		mult *= Config.Subscription.IncomeMultiplier
	end
	if player.MembershipType == Enum.MembershipType.Premium then
		mult *= 1 + Config.PremiumBonus
	end
	mult *= 1 + Economy.FriendBonus(player)
	return mult
end

-- Base income per second before multipliers. `skip` = { [padIndex] = true } (crystals being carried).
function Economy.BaseIncome(player, skip)
	local data = DataService.Get(player)
	if not data then
		return 0
	end
	local total = 0
	for key, crystal in data.Crystals do
		if not (skip and skip[tonumber(key)]) then
			total += Config.CrystalIncome(crystal.T, crystal.M)
		end
	end
	return total
end

-- Coins ---------------------------------------------------------------------
function Economy.AddCoins(player, amount)
	local data = DataService.Get(player)
	if not data then
		return
	end
	data.Coins += amount
	data.TotalEarned += amount
	Economy.SyncLeaderstats(player)
	Economy.Push(player)
end

function Economy.SpendCoins(player, amount)
	local data = DataService.Get(player)
	if not data or data.Coins < amount then
		return false
	end
	data.Coins -= amount
	Economy.SyncLeaderstats(player)
	Economy.Push(player)
	return true
end

-- Rebirth -------------------------------------------------------------------
-- The caller (Main) rebuilds the player's base afterwards.
function Economy.Rebirth(player)
	local data = DataService.Get(player)
	if not data then
		return false
	end
	if (player:GetAttribute("BeingRobbed") or 0) > 0 or player:GetAttribute("Carrying") then
		toast(player, "You can't rebirth in the middle of a heist!")
		return false
	end
	local cost = Config.RebirthCost(data.Rebirths)
	if data.Coins < cost then
		toast(player, "You need " .. Format.Number(cost) .. " cash to rebirth.")
		Economy.MissingCash(player, cost - data.Coins, "a rebirth")
		return false
	end
	data.Rebirths += 1
	data.Coins = Config.StartCoins
	data.Vault = 0
	data.Crystals = {}
	data.Pads = math.min(Config.MaxPads, Config.StartPads + Config.RebirthPadBonus * data.Rebirths)
	Economy.SyncLeaderstats(player)
	toast(player, "Rebirth " .. data.Rebirths .. "! Permanent +" .. math.floor(Config.RebirthBonus * 100 * data.Rebirths) .. "% income.")
	Economy.Feed(player.DisplayName .. " reached Rebirth " .. data.Rebirths .. "!", Color3.fromRGB(120, 255, 160))
	Economy.Offer(player, "Boost", "Rebirth complete! Rebuild twice as fast with a 2x Boost.")
	Economy.Push(player)
	return true
end

-- Daily reward --------------------------------------------------------------
local function dailyReady(data)
	return os.time() - data.LastDaily >= Config.DailyCooldown
end

function Economy.ClaimDaily(player)
	local data = DataService.Get(player)
	if not data or not dailyReady(data) then
		return false
	end
	local gap = os.time() - data.LastDaily
	if data.LastDaily > 0 and gap <= Config.DailyStreakWindow then
		data.DailyStreak = data.DailyStreak % #Config.DailyRewards + 1
	else
		data.DailyStreak = 1
	end
	data.LastDaily = os.time()
	local reward = Config.DailyRewards[data.DailyStreak] * (1 + data.Rebirths)
	if Economy.HasPass(player, "VIP") then
		reward *= 2
	end
	Economy.AddCoins(player, reward)
	toast(player, string.format("Daily reward day %d: +%s cash!", data.DailyStreak, Format.Number(reward)))
	return true
end

-- State sync (batched, ~5x per second max) -----------------------------------
local function buildState(player)
	local data = DataService.Get(player)
	if not data then
		return nil
	end
	local mult = Economy.GetMultiplier(player)
	local crystals = 0
	for _ in data.Crystals do
		crystals += 1
	end
	return {
		Coins = data.Coins,
		Vault = data.Vault,
		Rebirths = data.Rebirths,
		Pads = data.Pads,
		MaxSlots = Economy.GetMaxSlots(player),
		CrystalCount = crystals,
		PadCost = data.Pads < Config.MaxPads and Config.PadCost(data.Pads) or nil,
		Income = Economy.BaseIncome(player, Economy.GetCarried and Economy.GetCarried(player)) * mult,
		Multiplier = mult,
		Steals = data.Steals,
		TimesRobbed = data.TimesRobbed,
		Passes = passes[player] or {},
		BoostUntil = data.BoostUntil,
		Club = Economy.IsClub(player),
		FriendBonus = Economy.FriendBonus(player),
		StarterBought = data.StarterBought,
		FirstPackUsed = data.FirstPackUsed,
		Premium = player.MembershipType == Enum.MembershipType.Premium,
		Owned = data.Owned,
		Quests = Economy.GetQuests and Economy.GetQuests(player) or {},
		NextSpin = (data.LastSpin or 0) + Config.SpinCooldown - os.time(),
		NextTower = (data.LastTower or 0) + Config.TowerCooldown - os.time(),
		Style = data.Style,
		DailyReady = dailyReady(data),
		DailyStreak = data.DailyStreak,
		-- The day the next claim will give (the streak resets after the window passes).
		DailyNext = (data.LastDaily > 0 and os.time() - data.LastDaily <= Config.DailyStreakWindow)
				and (data.DailyStreak % #Config.DailyRewards + 1)
			or 1,
		RebirthCost = Config.RebirthCost(data.Rebirths),
		ServerTime = os.time(),
	}
end

function Economy.Push(player)
	dirty[player] = true
end

function Economy.Start()
	task.spawn(function()
		while true do
			task.wait(0.2)
			for player in dirty do
				dirty[player] = nil
				if player.Parent then
					local state = buildState(player)
					if state then
						Remotes.State:FireClient(player, state)
					end
				end
			end
		end
	end)
end

return Economy

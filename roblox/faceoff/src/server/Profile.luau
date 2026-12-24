-- Coins, Star Road, daily streak, quests, ranks, win streaks, parts/paints ownership, passes,
-- name tags and the state the UI shows.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local QuickBuild = require(ReplicatedStorage.Shared.QuickBuild)
local StarterGoal = require(script.Parent.StarterGoal)
local Goals = require(ReplicatedStorage.Shared.Goals)
local Format = require(ReplicatedStorage.Shared.Format)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Presence = require(script.Parent.Presence)
local DataService = require(script.Parent.DataService)
local Npc = require(script.Parent.Npc)
local Visuals = require(script.Parent.Visuals)
local Analytics = require(script.Parent.Analytics)
local Milestones = require(script.Parent.Milestones)
local Calendar = require(ReplicatedStorage.Shared.Calendar)
local DailyPreview = require(ReplicatedStorage.Shared.DailyPreview)

local Profile = {}

local passes = {} -- [Player] = { [key] = true }
local activity = {} -- [Player] = "Match" | "Story" | nil
local lastOffer = {} -- [Player] = os.clock()
local offered = {} -- [Player] = { [key] = true } (each offer at most once per visit)
local pushQueued = {} -- [Player] = true

local GOLD = Color3.fromRGB(255, 205, 70)
local DAY = 86400

local function toast(player, text, color)
	Remotes.Notify:FireClient(player, { Type = "Toast", Text = text, Color = color })
end
Profile.Toast = toast

function Profile.Feed(text, color)
	Remotes.Notify:FireAllClients({ Type = "Feed", Text = text, Color = color })
end

function Profile.Celebrate(player, title, text, icon)
	Remotes.Notify:FireClient(player, { Type = "Celebrate", Title = title, Text = text, Icon = icon })
end

function Profile.SetActivity(player, value)
	activity[player] = value
	player:SetAttribute("Activity", value)
end

function Profile.GetActivity(player)
	return activity[player]
end

-- Passes -----------------------------------------------------------------------------------------
function Profile.HasPass(player, key)
	local owned = passes[player]
	return owned ~= nil and owned[key] == true
end

-- Asks Roblox if the player owns a pass. Retries twice, so one web hiccup on join doesn't hide
-- a pass someone paid for. Returns nil if every try failed.
local function ownsPass(player, passId)
	for attempt = 1, 3 do
		local ok, owns = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passId)
		end)
		if ok then
			return owns
		end
		if attempt < 3 then
			task.wait(attempt)
		end
	end
	return nil
end

function Profile.LoadPasses(player)
	passes[player] = passes[player] or {}
	local failed = {}
	for key, info in Config.GamePasses do
		if info.Id ~= 0 then
			local owns = ownsPass(player, info.Id)
			if owns then
				passes[player][key] = true
			elseif owns == nil then
				table.insert(failed, key)
			end
		end
	end
	if #failed == 0 then
		return
	end
	-- Still failing: check again in the background and turn the pass on quietly if owned.
	task.delay(30, function()
		for _, key in failed do
			if not player.Parent or not passes[player] then
				return
			end
			if ownsPass(player, Config.GamePasses[key].Id) then
				passes[player][key] = true
				if key == "VIP" then
					Profile.DressCharacter(player)
				end
				Profile.RefreshTag(player)
				Profile.Push(player)
			end
		end
	end)
end

function Profile.GrantPass(player, key)
	passes[player] = passes[player] or {}
	passes[player][key] = true
	local info = Config.GamePasses[key]
	Profile.Celebrate(player, info.Name .. " unlocked!", info.Desc, info.Icon)
	Profile.Feed(player.DisplayName .. " got " .. info.Name .. "!", GOLD)
	Profile.RefreshTag(player)
	Profile.Push(player)
end

function Profile.ClearPlayer(player)
	passes[player] = nil
	activity[player] = nil
	lastOffer[player] = nil
	offered[player] = nil
	pushQueued[player] = nil
end

-- Robux prompts (only for items that have an Id set) ---------------------------------------------
function Profile.PromptProduct(player, key)
	local info = Config.Products[key]
	if not info or info.Id == 0 then
		toast(player, "This item isn't for sale yet.")
		return
	end
	MarketplaceService:PromptProductPurchase(player, info.Id)
end

function Profile.PromptPass(player, key)
	local info = Config.GamePasses[key]
	if not info or info.Id == 0 then
		toast(player, "This pass isn't for sale yet.")
		return
	end
	if Profile.HasPass(player, key) then
		toast(player, "You already own " .. info.Name .. "!")
		return
	end
	MarketplaceService:PromptGamePassPurchase(player, info.Id)
end

-- An honest, dismissable suggestion. Shown at most once per item per visit, never mid-fight.
function Profile.Offer(player, kind, key, text)
	local info = kind == "Pass" and Config.GamePasses[key] or Config.Products[key]
	if not info or info.Id == 0 then
		return
	end
	if kind == "Pass" and Profile.HasPass(player, key) then
		return
	end
	offered[player] = offered[player] or {}
	if offered[player][key] then
		return
	end
	if lastOffer[player] and os.clock() - lastOffer[player] < 240 then
		return
	end
	offered[player][key] = true
	lastOffer[player] = os.clock()
	Remotes.Notify:FireClient(player, { Type = "Offer", Kind = kind, Key = key, Text = text })
end

-- Coins and multipliers ----------------------------------------------------------------------------
function Profile.AddCoins(player, amount)
	local data = DataService.Get(player)
	if not data or amount == 0 then
		return
	end
	local before = data.Coins
	data.Coins = math.max(0, data.Coins + math.floor(amount))
	if data.Coins > before then
		Analytics.CoinsEarned(player, data.Coins - before, data.Coins, "Gameplay", "Bonus")
	elseif data.Coins < before then
		Analytics.CoinsSpent(player, before - data.Coins, data.Coins, "Gameplay", "Adjust")
	end
	Profile.Push(player)
end

function Profile.Spend(player, amount, sku)
	local data = DataService.Get(player)
	if not data or data.Coins < amount then
		return false
	end
	data.Coins -= amount
	Analytics.CoinsSpent(player, amount, data.Coins, "Shop", sku or "Shop")
	Analytics.Onboarding(player, Analytics.Steps.FirstPurchase)
	Profile.Push(player)
	return true
end

function Profile.CoinMult(player, matchReward)
	local now = os.time()
	local bonus, eventMult = Calendar.CoinBonus(Config.Events, matchReward and Calendar.CoinSchedule(Config, now), now)
	local vip = Profile.HasPass(player, "VIP") and Config.Rewards.VIPCoins or 1
	return vip * (Config.Rewards.LiveMultiplier or 1) * bonus, eventMult
end

function Profile.XPMult(player)
	local mult = 1
	if Profile.HasPass(player, "VIP") then
		mult *= Config.Rewards.VIPXP
	end
	if Profile.HasPass(player, "StarBoost") then
		mult *= Config.Rewards.BoostXP
	end
	return mult
end

-- Ownership -----------------------------------------------------------------------------------------
function Profile.OwnsPart(player, key)
	local data = DataService.Get(player)
	return data ~= nil and DataService.Owns(data, key)
end

function Profile.OwnsPaint(player, key)
	local data = DataService.Get(player)
	local paint = Config.Paints[key]
	if not data or not paint then
		return false
	end
	if key == "Default" or data.Paints[key] then
		return true
	end
	return paint.Pass ~= nil and Profile.HasPass(player, paint.Pass)
end

-- Gives a part. If already owned, pays its coin value instead so a reward is never wasted.
function Profile.GrantPart(player, key, quiet)
	local data = DataService.Get(player)
	local part = Config.Parts[key]
	if not data or not part then
		return
	end
	if DataService.Owns(data, key) then
		local refund = part.Price or 500
		data.Coins += refund
		Analytics.CoinsEarned(player, refund, data.Coins, "Gameplay", "DuplicateRefund")
		if not quiet then
			toast(player, "You already had " .. part.Name .. ", so you got " .. Format.Number(refund) .. " coins instead!")
		end
	else
		data.Parts[key] = true
		if not quiet then
			Profile.Celebrate(player, "NEW PART!", part.Icon .. " " .. part.Name .. "\n" .. part.Desc, part.Icon)
			Profile.Feed(player.DisplayName .. " unlocked " .. part.Name .. "!", Config.Rarities[part.Rarity])
		end
	end
	Profile.Push(player)
end

function Profile.GrantPaint(player, key, quiet)
	local data = DataService.Get(player)
	local paint = Config.Paints[key]
	if not data or not paint then
		return
	end
	data.Paints[key] = true
	if not quiet then
		Profile.Celebrate(player, "NEW PAINT!", paint.Name .. " paint. Equip it in the Build menu.", "🎨")
	end
	Profile.Push(player)
end

function Profile.GrantTitle(player, title)
	local data = DataService.Get(player)
	if not data then
		return
	end
	data.Titles[title] = true
	toast(player, "New title: " .. title .. "!", GOLD)
	Profile.Push(player)
end

-- Character dressing + name tag ---------------------------------------------------------------------
function Profile.RefreshTag(player)
	local data = DataService.Get(player)
	local character = player.Character
	if not data or not character then
		return
	end
	local rank = Config.RankFor(data.Trophies)
	local vip = Profile.HasPass(player, "VIP")
	local streak = data.WinStreak >= 3 and ("  🔥" .. data.WinStreak) or ""
	Visuals.Tag(character, (vip and "👑 " or "") .. player.DisplayName, rank.Icon .. " " .. rank.Name .. " · " .. data.Title .. streak, vip and GOLD or Color3.new(1, 1, 1), rank.Color)
	Visuals.SetDamageTag(character, character:GetAttribute("Damage") or 0, activity[player] ~= nil)
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		stats.Trophies.Value = data.Trophies
		stats.Wins.Value = data.Wins
	end
end

-- Hook set by Main: re-applies combat stats after an equip.
Profile.OnLoadoutChanged = nil

function Profile.OwnsSkin(data, charKey, variant)
	for _, v in Config.SkinVariants do
		if v.Key == variant then
			return (data.FighterWins[charKey] or 0) >= v.Wins
		end
	end
	return false
end

function Profile.OwnsKOEffect(data, key)
	local def = Config.KOEffects[key]
	if not def or not data then
		return false
	end
	if def.Level then
		return data.StarTier >= def.Level
	end
	if def.BossWins then
		return data.BossWins >= def.BossWins
	end
	return true
end

-- The KO effect a player shows when they KO someone (nil = classic).
function Profile.KOEffect(player)
	local data = DataService.Get(player)
	if data and data.KOEffect ~= "Confetti" and Profile.OwnsKOEffect(data, data.KOEffect) then
		return data.KOEffect
	end
	return nil
end

-- Collection book: equip a trail, skin or KO effect you own ("None" takes a trail off).
function Profile.SetCosmetic(player, kind, key, variant)
	local data = DataService.Get(player)
	if not data or type(kind) ~= "string" or type(key) ~= "string" then
		return false
	end
	if kind == "Trail" then
		if key ~= "None" and not Profile.OwnsTrail(data, key) then
			return false
		end
		data.Trail = (data.Trail == key) and "None" or key -- tap again to take it off
	elseif kind == "Skin" then
		if not Config.Characters[key] then
			return false
		end
		if type(variant) ~= "string" or not Profile.OwnsSkin(data, key, variant) then
			return false
		end
		if data.Skin[key] == variant then
			data.Skin[key] = nil -- tap again for the normal colors
		else
			data.Skin[key] = variant
		end
	elseif kind == "KOEffect" then
		if not Profile.OwnsKOEffect(data, key) then
			return false
		end
		data.KOEffect = key
	else
		return false
	end
	Profile.DressCharacter(player)
	Profile.Push(player)
	return true
end

function Profile.OwnsTrail(data, key)
	local trail = Config.Trails[key]
	if not trail or not data then
		return false
	end
	if trail.Level then
		return data.StarTier >= trail.Level
	end
	return data.Trails[key] == true
end

function Profile.DressCharacter(player)
	local data = DataService.Get(player)
	local character = player.Character
	if not data or not character then
		return
	end
	local suitDef = Config.Characters[data.Character]
	character:SetAttribute("HeroSuit", suitDef ~= nil and suitDef.Kit == "Hero")
	Visuals.Dress(character, data.Loadout, data.Paint, nil, data.StarterFinishes)
	local look = Config.Characters[data.Character]
	-- An equipped skin recolors the fighter's kit (gold, shadow, ...).
	local skinKey = look and data.Skin[data.Character]
	if skinKey and Profile.OwnsSkin(data, data.Character, skinKey) then
		for _, v in Config.SkinVariants do
			if v.Key == skinKey then
				look = table.clone(look)
				look.Color, look.Second, look.Glow = v.Color, v.Second, v.Glow
			end
		end
	end
	if look and look.Kit then
		Npc.AddKit(character, look) -- glowing eyes, armor and gadgets of the chosen character
	end
	character:SetAttribute("Style", data.Style) -- clients animate this fighting style
	-- Trail: a glowing streak between two points on the body (cosmetic only).
	local root = character:FindFirstChild("HumanoidRootPart")
	if root then
		for _, old in root:GetChildren() do
			if old.Name == "SmashTrail" or old.Name == "SmashTrailA" or old.Name == "SmashTrailB" then
				old:Destroy()
			end
		end
		local trail = Config.Trails[data.Trail]
		if trail and Profile.OwnsTrail(data, data.Trail) then
			local a = Instance.new("Attachment")
			a.Name = "SmashTrailA"
			a.Position = Vector3.new(0, 1, 0.4)
			a.Parent = root
			local b = Instance.new("Attachment")
			b.Name = "SmashTrailB"
			b.Position = Vector3.new(0, -1.2, 0.4)
			b.Parent = root
			local t = Instance.new("Trail")
			t.Name = "SmashTrail"
			t.Attachment0 = a
			t.Attachment1 = b
			t.Color = ColorSequence.new(trail.Color, trail.Color2 or trail.Color)
			t.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
			t.Lifetime = 0.35
			t.MinLength = 0.2
			t.LightEmission = 0.8
			t.FaceCamera = true
			t.Parent = root
		end
	end
	if Profile.OnLoadoutChanged then
		Profile.OnLoadoutChanged(player)
	end
end

function Profile.Equip(player, slot, key, finish)
	local data = DataService.Get(player)
	local part = Config.Parts[key]
	if not data or not part or part.Slot ~= slot then
		return false
	end
	if not DataService.Owns(data, key) then
		toast(player, part.Name .. " is locked. Get it from: " .. part.Source)
		return false
	end
	if activity[player] then
		toast(player, "You can change parts back in the lobby.")
		return false
	end
	if finish ~= nil then
		if not player:GetAttribute("QuickBuildEligible") or key ~= Config.StartParts[slot]
			or type(finish) ~= "number" or not Config.StarterFinishes[finish] then
			return false
		end
		QuickBuild.applyFinish(Config, data, finish)
	else
		data.StarterFinishes[slot] = nil
		data.Loadout[slot] = key
	end
	Profile.DressCharacter(player)
	if not finish then toast(player, "Equipped " .. part.Name .. "!") end
	Profile.Push(player)
	return true
end

function Profile.BuyPart(player, key)
	local data = DataService.Get(player)
	local part = Config.Parts[key]
	if not data or not part then
		return false
	end
	if DataService.Owns(data, key) then
		return Profile.Equip(player, part.Slot, key)
	end
	if not part.Price then
		toast(player, part.Name .. " can't be bought. Get it from: " .. part.Source)
		return false
	end
	if not Profile.Spend(player, part.Price, "Part_" .. key) then
		toast(player, "You need " .. Format.Number(part.Price - data.Coins) .. " more coins. Win matches to earn more!")
		Profile.Offer(player, "Product", "CoinsS", "Short on coins? A Pile of Coins gives 600.")
		return false
	end
	Profile.GrantPart(player, key)
	if not activity[player] then
		data.Loadout[part.Slot] = key
		Profile.DressCharacter(player)
	end
	Profile.Push(player)
	return true
end

function Profile.BuyPaint(player, key)
	local data = DataService.Get(player)
	local paint = Config.Paints[key]
	if not data or not paint then
		return false
	end
	if Profile.OwnsPaint(player, key) then
		return Profile.SetPaint(player, key)
	end
	if paint.Product then
		Profile.PromptProduct(player, paint.Product)
		return false
	end
	if paint.Pass then
		Profile.PromptPass(player, paint.Pass)
		return false
	end
	if not paint.Price then
		toast(player, paint.Name .. " comes from: " .. paint.Source)
		return false
	end
	if not Profile.Spend(player, paint.Price, "Paint_" .. key) then
		toast(player, "You need " .. Format.Number(paint.Price - data.Coins) .. " more coins.")
		return false
	end
	data.Paints[key] = true
	Profile.SetPaint(player, key)
	return true
end

function Profile.SetPaint(player, key)
	local data = DataService.Get(player)
	if not data or not Profile.OwnsPaint(player, key) then
		return false
	end
	data.Paint = key
	Profile.DressCharacter(player)
	Profile.Push(player)
	return true
end

-- Choose (or buy with coins) a fighting style. Styles change animations, not damage.
function Profile.SetStyle(player, key)
	local data = DataService.Get(player)
	local price = type(key) == "string" and Config.StylePrices[key]
	if not data or price == nil then
		return false
	end
	if price > 0 and not data.Styles[key] then
		if not Profile.Spend(player, price, "Style_" .. key) then
			toast(player, "You need " .. Format.Number(price - data.Coins) .. " more coins for that style.")
			return false
		end
		data.Styles[key] = true
		Profile.Celebrate(player, "NEW STYLE!", "You learned a new fighting style. Try it in a match!", "🥋")
	end
	data.Style = key
	if player.Character then
		player.Character:SetAttribute("Style", key)
	end
	Profile.Push(player)
	return true
end

-- Characters ----------------------------------------------------------------------------------------------
-- Is this character unlocked? Free ones always; coin ones once bought; story and rank ones by progress.
function Profile.HasCharacter(data, key)
	local def = Config.Characters[key]
	if not def then
		return false
	end
	if def.Unlock == "Free" then
		return true
	elseif def.Unlock == "Coins" then
		return data.Characters[key] == true
	elseif def.Unlock == "Story" then
		return data.StoryCleared >= def.Chapter
	elseif def.Unlock == "Rank" then
		return data.Trophies >= def.Rank or data.Characters[key] == true
	end
	return false
end

function Profile.SetCharacter(player, key)
	local data = DataService.Get(player)
	local def = type(key) == "string" and Config.Characters[key]
	if not data or not def then
		return false
	end
	if not Profile.HasCharacter(data, key) then
		if def.Unlock == "Coins" then
			if not Profile.Spend(player, def.Price, "Character_" .. key) then
				toast(player, "You need " .. Format.Number(def.Price - data.Coins) .. " more coins for " .. def.Name .. ".")
				return false
			end
			data.Characters[key] = true
			Profile.Celebrate(player, "NEW FIGHTER!", def.Icon .. " " .. def.Name .. " joined your roster!", def.Icon)
		elseif def.Unlock == "Story" then
			toast(player, def.Name .. " unlocks after Story Chapter " .. def.Chapter .. ".")
			return false
		elseif def.Unlock == "Rank" then
			toast(player, def.Name .. " unlocks at " .. Config.RankFor(def.Rank).Name .. " rank (" .. def.Rank .. " trophies).")
			return false
		end
	end
	if activity[player] then
		toast(player, "You can switch fighters back in the lobby.")
		return false
	end
	if def.Unlock == "Rank" then
		data.Characters[key] = true -- keep it even if your trophies drop later
	end
	data.Character = key
	-- A character comes with its signature fighting style.
	if def.Style then
		if (Config.StylePrices[def.Style] or 0) > 0 and not data.Styles[def.Style] then
			data.Styles[def.Style] = true
			toast(player, def.Name .. " taught you the " .. def.Style .. " style!")
		end
		data.Style = def.Style
	end
	Profile.Push(player)
	task.spawn(function()
		player:LoadCharacter() -- respawn; Main swaps in the new fighter's body
	end)
	return true
end

function Profile.SetTitle(player, title)
	local data = DataService.Get(player)
	if not data or type(title) ~= "string" then
		return false
	end
	if title ~= "Rookie" and not data.Titles[title] then
		return false
	end
	data.Title = title
	Profile.RefreshTag(player)
	Profile.Push(player)
	return true
end

-- Star Road -------------------------------------------------------------------------------------------
local function grantStarReward(player, tier)
	local reward = Config.StarRoad[tier]
	local data = DataService.Get(player)
	if reward.Coins then
		data.Coins += reward.Coins
		Analytics.CoinsEarned(player, reward.Coins, data.Coins, "Gameplay", "StarRoad")
	end
	if reward.Part then
		Profile.GrantPart(player, reward.Part)
	end
	if reward.Paint then
		Profile.GrantPaint(player, reward.Paint)
	end
	if reward.Title then
		Profile.GrantTitle(player, reward.Title)
	end
	if reward.Revive then
		data.Revives += reward.Revive
	end
	if reward.Trail and Config.Trails[reward.Trail] then
		data.Trail = reward.Trail -- wear your newest trail right away (change it in the Collection)
		Profile.DressCharacter(player)
	end
	-- Emotes unlock by level on their own (Config.EmoteUnlocked), nothing to store.
end

-- Short text for a reward, used by the big level-up reveal.
local function revealText(reward)
	local bits = {}
	for _, key in { "Emote", "Trail", "Part", "Paint", "Title" } do
		if reward[key] then
			table.insert(bits, Goals.RewardText({ [key] = reward[key] }))
		end
	end
	if reward.Coins then
		table.insert(bits, "💰 " .. reward.Coins .. " coins")
	end
	if reward.Revive then
		table.insert(bits, "💖 a Second Wind")
	end
	return table.concat(bits, "\n")
end

function Profile.AddXP(player, amount)
	local data = DataService.Get(player)
	if not data or amount <= 0 then
		return 0
	end
	amount = math.floor(amount * Profile.XPMult(player))
	local total = #Config.StarRoad
	if data.StarTier >= total then
		data.StarOverflow += amount
		while data.StarOverflow >= Config.StarOverflowXP do
			data.StarOverflow -= Config.StarOverflowXP
			data.Coins += Config.StarOverflowCoins
			Analytics.CoinsEarned(player, Config.StarOverflowCoins, data.Coins, "Gameplay", "StarRoadBonus")
			toast(player, "Star Road bonus: +" .. Config.StarOverflowCoins .. " coins!", GOLD)
		end
		Profile.Push(player)
		return amount
	end
	data.StarXP += amount
	while data.StarTier < total and data.StarXP >= Config.StarXPFor(data.StarTier + 1) do
		data.StarXP -= Config.StarXPFor(data.StarTier + 1)
		data.StarTier += 1
		grantStarReward(player, data.StarTier)
		Remotes.Notify:FireClient(player, { Type = "StarTier", Tier = data.StarTier })
		local step = ({ [2] = Analytics.Steps.Level2, [5] = Analytics.Steps.Level5, [10] = Analytics.Steps.Level10 })[data.StarTier]
		if step then
			Analytics.Onboarding(player, step)
		end
		-- The first 10 levels each get a big reveal card (the first session should feel rewarding).
		if data.StarTier <= 10 then
			Profile.Celebrate(player, "LEVEL " .. data.StarTier .. "!", "You unlocked:\n" .. revealText(Config.StarRoad[data.StarTier]), "⭐")
		end
		if data.StarTier == 3 then
			Profile.Offer(player, "Pass", "StarBoost", "Liking the Star Road? Star Boost doubles your Star XP forever.")
		end
	end
	if data.StarTier >= total then
		data.StarXP = 0
	end
	Profile.Push(player)
	return amount
end

-- Daily login streak -------------------------------------------------------------------------------------
local function dayNumber(t)
	return math.floor(t / DAY)
end

function Profile.CanClaimDaily(data)
	return Calendar.CanClaimDaily(data.LastDaily, os.time())
end

function Profile.DailyPreview(data)
	local claimedToday = not Profile.CanClaimDaily(data)
	local today = claimedToday and data.DailyStreak or Calendar.NextStreak(data.LastDaily, data.DailyStreak)
	return DailyPreview.Line(claimedToday, Config.Daily[today % #Config.Daily + 1].Coins)
end

function Profile.ClaimDaily(player)
	local data = DataService.Get(player)
	if not data or not Profile.CanClaimDaily(data) then
		return false
	end
	-- Forgiving streak: a missed day pauses it (never resets), so a skipped weekend doesn't hurt.
	data.DailyStreak = Calendar.NextStreak(data.LastDaily, data.DailyStreak)
	data.LastDaily = os.time()
	local index = (data.DailyStreak - 1) % #Config.Daily + 1
	local reward = Config.Daily[index]
	local coins = math.floor(reward.Coins * Profile.CoinMult(player))
	data.Coins += coins
	Analytics.CoinsEarned(player, coins, data.Coins, "TimedReward", "DailyChest")
	if reward.XP then
		Profile.AddXP(player, reward.XP)
	end
	Profile.Celebrate(player, "DAY " .. data.DailyStreak .. " STREAK!", "+" .. Format.Number(coins) .. " coins" .. (reward.XP and (" and +" .. reward.XP .. " Star XP") or "") .. "\nCome back tomorrow for day " .. (data.DailyStreak + 1) .. "!", "📅")
	Profile.Push(player)
	return true
end

-- Daily quests ------------------------------------------------------------------------------------------------
local function questDef(id)
	for _, q in Config.QuestPool do
		if q.Id == id then
			return q
		end
	end
	return nil
end

local function ensureQuests(player, data)
	local today = dayNumber(os.time())
	if data.Quests.Day == today and type(data.Quests.List) == "table" then
		return
	end
	local rng = Random.new(today * 7919 + player.UserId % 100000)
	local pool = table.clone(Config.QuestPool)
	local list = {}
	for _ = 1, Config.QuestsPerDay do
		local q = table.remove(pool, rng:NextInteger(1, #pool))
		table.insert(list, { Id = q.Id, Progress = 0, Claimed = false })
	end
	data.Quests = { Day = today, List = list }
end

local function weeklyDef(id)
	for _, q in Config.WeeklyPool do
		if q.Id == id then
			return q
		end
	end
	return nil
end

local function ensureWeekly(player, data)
	local week = Calendar.Week(os.time())
	if type(data.Weekly) == "table" and data.Weekly.Week == week and type(data.Weekly.List) == "table" then
		return
	end
	local rng = Random.new(week * 104729 + player.UserId % 100000)
	local pool = table.clone(Config.WeeklyPool)
	local list = {}
	for _ = 1, Config.WeeklyCount do
		local q = table.remove(pool, rng:NextInteger(1, #pool))
		table.insert(list, { Id = q.Id, Progress = 0, Claimed = false })
	end
	data.Weekly = { Week = week, List = list }
end

function Profile.ClaimWeekly(player, index)
	local data = DataService.Get(player)
	if not data or type(index) ~= "number" then
		return false
	end
	ensureWeekly(player, data)
	local q = data.Weekly.List[index]
	local def = q and weeklyDef(q.Id)
	if not def or q.Claimed or q.Progress < def.Goal then
		return false
	end
	q.Claimed = true
	local coins = math.floor(def.Coins * Profile.CoinMult(player))
	data.Coins += coins
	Analytics.CoinsEarned(player, coins, data.Coins, "Gameplay", "WeeklyChallenge")
	Profile.AddXP(player, def.XP)
	Profile.Celebrate(player, "WEEKLY CHALLENGE!", def.Text .. "\n+" .. Format.Number(coins) .. " coins and +" .. def.XP .. " Star XP", "🏆")
	Profile.Push(player)
	return true
end

function Profile.Quest(player, stat, amount)
	local data = DataService.Get(player)
	if not data then
		return
	end
	ensureQuests(player, data)
	ensureWeekly(player, data)
	local changed = false
	for _, q in data.Weekly.List do
		local def = weeklyDef(q.Id)
		if def and def.Stat == stat and not q.Claimed and q.Progress < def.Goal then
			q.Progress = math.min(def.Goal, q.Progress + amount)
			changed = true
			if q.Progress >= def.Goal then
				toast(player, "Weekly challenge done: " .. def.Text .. "! Claim it in Quests.", GOLD)
			end
		end
	end
	for _, q in data.Quests.List do
		local def = questDef(q.Id)
		if def and def.Stat == stat and not q.Claimed and q.Progress < def.Goal then
			q.Progress = math.min(def.Goal, q.Progress + amount)
			changed = true
			if q.Progress >= def.Goal then
				toast(player, "Quest done: " .. def.Text .. "! Claim it in Quests.", GOLD)
			end
		end
	end
	if changed then
		Profile.Push(player)
	end
end

function Profile.ClaimQuest(player, index)
	local data = DataService.Get(player)
	if not data or type(index) ~= "number" then
		return false
	end
	ensureQuests(player, data)
	local q = data.Quests.List[index]
	local def = q and questDef(q.Id)
	if not def or q.Claimed or q.Progress < def.Goal then
		return false
	end
	q.Claimed = true
	local coins = math.floor(def.Coins * Profile.CoinMult(player))
	data.Coins += coins
	Analytics.CoinsEarned(player, coins, data.Coins, "Gameplay", "Quest")
	Profile.AddXP(player, def.XP)
	toast(player, "+" .. coins .. " coins and Star XP!", GOLD)
	Profile.Push(player)
	return true
end

-- Match and story results --------------------------------------------------------------------------------
-- r = { Won, Placement, Players, KOs, Ranked, Bots }
-- Party: +10% Star XP and the daily "play 2 matches with your party" bonus quest (paid automatically).
local function partyProgress(player, data, partied)
	if not partied then
		return nil
	end
	local today = Calendar.Day(os.time())
	local q = data.PartyQuest
	if q.Day ~= today then
		q.Day, q.Count, q.Paid = today, 0, false
	end
	local P = Config.Party
	q.Count = math.min(q.Count + 1, P.QuestGoal)
	if q.Count >= P.QuestGoal and not q.Paid then
		q.Paid = true
		local coins = math.floor(P.QuestCoins * Profile.CoinMult(player))
		data.Coins += coins
		Analytics.CoinsEarned(player, coins, data.Coins, "Gameplay", "PartyQuest")
		Profile.AddXP(player, P.QuestXP)
		Profile.Celebrate(player, "PARTY QUEST DONE!", "You played " .. P.QuestGoal .. " matches with your party.\n+" .. coins .. " coins and +" .. P.QuestXP .. " Star XP", "👥")
	end
	return { Count = q.Count, Goal = P.QuestGoal, Done = q.Paid }
end

-- First win ever (any mode): a free fighter, with a big reveal.
local function firstWinGift(player, data)
	local gift = Config.FirstWinFighter
	if data.Wins == 1 and gift and Config.Characters[gift] and not data.Characters[gift] then
		data.Characters[gift] = true
		Analytics.Onboarding(player, Analytics.Steps.FirstUnlock)
		local def = Config.Characters[gift]
		Profile.Celebrate(player, "FIRST WIN!", def.Icon .. " " .. def.Name .. " joins your team, free!\nPick " .. def.Name .. " in MENU › Fighters.", "🏆")
	end
end

local function recordStarterMatch(player, data, result)
	local fighter = StarterGoal.Record(data, result)
	if fighter then
		Profile.Celebrate(player, "2/2 matches!", fighter.Name .. " unlocked! Pick " .. fighter.Name .. " in MENU › Fighters.", fighter.Icon)
	end
end

function Profile.MatchResult(player, r)
	local data = DataService.Get(player)
	if not data then
		return nil
	end
	local R = Config.Rewards
	local coins, xp
	-- Rookie bonus: your first few matches give double Star XP, so the first levels come fast.
	local played = data.Wins + data.Losses
	recordStarterMatch(player, data, r)
	local rookie = not r.Private and played < Config.RookieMatches
	if r.Won then
		coins, xp = R.WinCoins, R.WinXP
	elseif r.Placement == 2 and r.Players > 2 then
		coins, xp = R.SecondCoins, R.SecondXP
	else
		coins, xp = R.LossCoins, R.LossXP
	end
	coins += R.KOCoins * r.KOs
	xp += R.KOXP * r.KOs
	if r.Bots then
		coins = math.floor(coins * R.BotScale)
		xp = math.floor(xp * R.BotScale)
	end
	if rookie then
		xp *= Config.RookieXP
	end
	local featured = r.Mode ~= nil and not r.Private and Config.FeaturedMode(Calendar.Week(os.time())) == r.Mode
	if featured then
		xp = math.floor(xp * (1 + Config.FeaturedXP))
	end
	local partied = r.Party == true and not r.Private
	if partied then
		xp = math.floor(xp * (1 + Config.Party.XP))
	end

	-- Private (challenge) matches don't count toward wins, streaks or quests, so two accounts can't farm them.
	local streakBonus = 0
	if r.Private then
		streakBonus = 0
	elseif r.Won then
		data.Wins += 1
		data.WinStreak += 1
		firstWinGift(player, data)
		-- Wins as this fighter unlock its skins.
		local char = data.Character
		local def = Config.Characters[char]
		if def and def.Kit then
			data.FighterWins[char] = (data.FighterWins[char] or 0) + 1
			for _, v in Config.SkinVariants do
				if data.FighterWins[char] == v.Wins then
					Analytics.Onboarding(player, Analytics.Steps.FirstUnlock)
					Profile.Celebrate(player, "NEW SKIN!", v.Name .. " " .. def.Name .. " unlocked!\nWear it from MENU › Collection.", def.Icon or "🎨")
				end
			end
		end
		data.BestStreak = math.max(data.BestStreak, data.WinStreak)
		streakBonus = math.min((data.WinStreak - 1) * R.StreakStep, R.StreakMax)
	else
		data.Losses += 1
		data.WinStreak = 0
	end
	data.KOs += r.KOs
	-- Private (challenge) matches pay like bot matches so two accounts can't farm each other.
	if r.Private then
		coins = math.floor(coins * R.BotScale)
		xp = math.floor(xp * R.BotScale)
	end
	local friendBonus = (r.Friend and not r.Private) and 0.2 or 0
	local payoutMult, eventMult = Profile.CoinMult(player, true)
	coins = math.floor(coins * (1 + streakBonus + friendBonus) * payoutMult)
	data.Coins += coins
	Analytics.CoinsEarned(player, coins, data.Coins, "Gameplay", "Match")

	local trophyDelta = 0
	local oldRank = Config.RankFor(data.Trophies)
	if r.Ranked or r.RankedBot then
		local win = r.RankedBot and math.floor(Config.TrophyWin / 2) or Config.TrophyWin
		local loss = r.RankedBot and math.floor(Config.TrophyLoss / 2) or Config.TrophyLoss
		trophyDelta = r.Won and win or -math.min(loss, data.Trophies)
		if trophyDelta == 0 then
			trophyDelta = 0 -- turns -0 into 0 so the results never read "+-0"
		end
		data.Trophies += trophyDelta
	end
	local newRank = Config.RankFor(data.Trophies)
	-- For the results screen: the level bar fills from where it was, and the quests that moved tick up.
	local before = { Tier = data.StarTier, XP = data.StarXP, Need = Config.StarXPFor(math.min(data.StarTier + 1, #Config.StarRoad)) }
	local questBefore = {}
	for i, q in (data.Quests and data.Quests.List) or {} do
		questBefore[i] = q.Progress
	end
	local xpGained = Profile.AddXP(player, xp)

	if not r.Private then
		Profile.Quest(player, "Play", 1)
		if r.Won then
			Profile.Quest(player, "Win", 1)
		end
		if r.KOs > 0 then
			Profile.Quest(player, "KO", r.KOs)
		end
	end
	if newRank.Min > oldRank.Min then
		Profile.Celebrate(player, "RANK UP!", newRank.Icon .. " You reached " .. newRank.Name .. "!", newRank.Icon)
		Profile.Feed(player.DisplayName .. " ranked up to " .. newRank.Name .. "!", newRank.Color)
	end
	if data.WinStreak == 3 or data.WinStreak == 5 or data.WinStreak == 10 then
		Profile.Feed(player.DisplayName .. " is on a " .. data.WinStreak .. "-win streak! 🔥", Color3.fromRGB(255, 120, 40))
	end
	Profile.RefreshTag(player)
	Profile.Push(player)
	local ticks = {}
	for i, q in (data.Quests and data.Quests.List) or {} do
		local def = questDef(q.Id)
		if def and questBefore[i] and q.Progress > questBefore[i] then
			table.insert(ticks, { Text = def.Text, From = questBefore[i], To = math.min(q.Progress, def.Goal), Goal = def.Goal })
		end
	end
	return {
		Rookie = rookie and { Match = played + 1, Of = Config.RookieMatches } or nil,
		Featured = featured,
		PartyBonus = partied,
		PartyQuest = partyProgress(player, data, partied),
		Before = before,
		After = { Tier = data.StarTier, XP = data.StarXP, Need = Config.StarXPFor(math.min(data.StarTier + 1, #Config.StarRoad)) },
		Ticks = ticks,
		Coins = coins,
		CoinEventMult = eventMult,
		XP = xpGained,
		Trophies = trophyDelta,
		Streak = data.WinStreak,
		StreakBonus = streakBonus,
		FriendBonus = friendBonus > 0,
		Rank = newRank.Name,
	}
end

-- Boss Raid payout: something for trying, more for winning; the first win adds a title and a trail.
function Profile.RaidResult(player, r)
	local data = DataService.Get(player)
	if not data then
		return nil
	end
	local R = Config.Raid
	local coins = r.Won and R.WinCoins or R.LoseCoins
	local xp = r.Won and R.WinXP or R.LoseXP
	local played = data.Wins + data.Losses
	recordStarterMatch(player, data, r)
	local rookie = played < Config.RookieMatches
	if rookie then
		xp *= Config.RookieXP
	end
	local featured = Config.FeaturedMode(Calendar.Week(os.time())) == "Raid"
	if featured then
		xp = math.floor(xp * (1 + Config.FeaturedXP))
	end
	if r.Party then
		xp = math.floor(xp * (1 + Config.Party.XP))
	end
	local payoutMult, eventMult = Profile.CoinMult(player, true)
	coins = math.floor(coins * payoutMult)
	data.Coins += coins
	Analytics.CoinsEarned(player, coins, data.Coins, "Gameplay", "Raid")
	local firstClear = false
	if r.Won then
		data.Wins += 1
		firstWinGift(player, data)
		data.BossWins += 1
		if data.BossWins == 1 then
			firstClear = true
			Profile.GrantTitle(player, R.FirstClearTitle)
			data.Trails[R.FirstClearTrail] = true
			data.Trail = R.FirstClearTrail
			Profile.DressCharacter(player)
			Profile.Celebrate(player, "BOSS DEFEATED!", "🏆 Boss trophy #1\n🏷️ title \"" .. R.FirstClearTitle .. "\"\n✨ " .. Config.Trails[R.FirstClearTrail].Name .. " trail", "👹")
		end
		Profile.Feed(player.DisplayName .. "'s team beat " .. R.Boss.Name .. "! 👹", Color3.fromRGB(255, 140, 60))
	else
		data.Losses += 1
	end
	data.KOs += r.KOs or 0
	local before = { Tier = data.StarTier, XP = data.StarXP, Need = Config.StarXPFor(math.min(data.StarTier + 1, #Config.StarRoad)) }
	local questBefore = {}
	for i, q in (data.Quests and data.Quests.List) or {} do
		questBefore[i] = q.Progress
	end
	local xpGained = Profile.AddXP(player, xp)
	Profile.Quest(player, "Play", 1)
	if r.Won then
		Profile.Quest(player, "Win", 1)
	end
	if (r.KOs or 0) > 0 then
		Profile.Quest(player, "KO", r.KOs)
	end
	Profile.Push(player)
	local ticks = {}
	for i, q in (data.Quests and data.Quests.List) or {} do
		local def = questDef(q.Id)
		if def and questBefore[i] and q.Progress > questBefore[i] then
			table.insert(ticks, { Text = def.Text, From = questBefore[i], To = math.min(q.Progress, def.Goal), Goal = def.Goal })
		end
	end
	return {
		Coins = coins,
		CoinEventMult = eventMult,
		XP = xpGained,
		BossWins = data.BossWins,
		FirstClear = firstClear,
		Featured = featured,
		PartyBonus = r.Party == true,
		PartyQuest = partyProgress(player, data, r.Party == true),
		Rookie = rookie and { Match = played + 1, Of = Config.RookieMatches } or nil,
		Before = before,
		After = { Tier = data.StarTier, XP = data.StarXP, Need = Config.StarXPFor(math.min(data.StarTier + 1, #Config.StarRoad)) },
		Ticks = ticks,
	}
end

function Profile.StoryResult(player, chapterIndex)
	local data = DataService.Get(player)
	local chapter = Config.Chapters[chapterIndex]
	if not data or not chapter then
		return nil
	end
	local first = chapterIndex > data.StoryCleared
	local coins = first and chapter.Coins or Config.StoryReplayCoins
	local xp = first and chapter.XP or Config.StoryReplayXP
	coins = math.floor(coins * Profile.CoinMult(player))
	data.Coins += coins
	Analytics.CoinsEarned(player, coins, data.Coins, "Gameplay", "Story")
	if first then
		data.StoryCleared = chapterIndex
		Profile.GrantPart(player, chapter.Reward)
		if chapter.Title then
			Profile.GrantTitle(player, chapter.Title)
		end
		Profile.Feed(player.DisplayName .. " beat " .. chapter.Boss .. " in Story Chapter " .. chapterIndex .. "!", Color3.fromRGB(180, 120, 255))
	end
	local xpGained = Profile.AddXP(player, xp)
	Profile.Quest(player, "Story", 1)
	Profile.Push(player)
	return { Coins = coins, XP = xpGained, First = first, Part = first and chapter.Reward or nil }
end

-- State sync ------------------------------------------------------------------------------------------------
local function snapshot(player, data)
	ensureQuests(player, data)
	ensureWeekly(player, data)
	local weekly = {}
	for _, q in data.Weekly.List do
		local def = weeklyDef(q.Id)
		if def then
			table.insert(weekly, { Text = def.Text, Progress = q.Progress, Goal = def.Goal, Claimed = q.Claimed, Coins = def.Coins, XP = def.XP })
		end
	end
	local quests = {}
	for _, q in data.Quests.List do
		local def = questDef(q.Id)
		if def then
			table.insert(quests, { Text = def.Text, Progress = q.Progress, Goal = def.Goal, Claimed = q.Claimed, Coins = def.Coins, XP = def.XP })
		end
	end
	local owned = {}
	for key in Config.Parts do
		if DataService.Owns(data, key) then
			owned[key] = true
		end
	end
	local paints = {}
	for key in Config.Paints do
		if Profile.OwnsPaint(player, key) then
			paints[key] = true
		end
	end
	local titles = { "Rookie" }
	for title in data.Titles do
		table.insert(titles, title)
	end
	local rank = Config.RankFor(data.Trophies)
	local nextTier = math.min(data.StarTier + 1, #Config.StarRoad)
	return {
		Coins = data.Coins,
		StarXP = data.StarXP,
		StarTier = data.StarTier,
		StarNeed = Config.StarXPFor(nextTier),
		Trophies = data.Trophies,
		Rank = rank.Name,
		Wins = data.Wins,
		StarterMatches = data.StarterMatches,
		Losses = data.Losses,
		KOs = data.KOs,
		WinStreak = data.WinStreak,
		BestStreak = data.BestStreak,
		DailyStreak = data.DailyStreak,
		CanClaimDaily = Profile.CanClaimDaily(data),
		-- The streak day you'd get by claiming now (back to 1 if a day was missed).
		DailyNext = Profile.CanClaimDaily(data) and Calendar.NextStreak(data.LastDaily, data.DailyStreak) or data.DailyStreak,
		Owned = owned,
		Loadout = data.Loadout,
		Paint = data.Paint,
		Paints = paints,
		Style = data.Style,
		Styles = data.Styles,
		Character = data.Character,
		Characters = (function()
			local list = {}
			for key in Config.Characters do
				list[key] = Profile.HasCharacter(data, key)
			end
			return list
		end)(),
		Titles = titles,
		Title = data.Title,
		StoryCleared = data.StoryCleared,
		Revives = data.Revives,
		Quests = quests,
		Weekly = weekly,
		WeekEndsIn = Calendar.SecondsToNextWeek(os.time()),
		TutorialDone = data.TutorialDone == true,
		StarterBought = data.StarterBought,
		VIP = Profile.HasPass(player, "VIP"),
		StarBoost = Profile.HasPass(player, "StarBoost"),
		SeenHelp = data.SeenHelp,
		SavingOff = player:GetAttribute("SavingOff") == true,
		Trail = data.Trail,
		CanSpin = Calendar.CanClaimDaily(data.LastSpin, os.time()),
		PlayMinutes = (data.PlayDay == Calendar.Day(os.time())) and math.floor(data.PlayToday / 60) or 0,
		PlayPaid = data.PlayDay == Calendar.Day(os.time()) and data.PlayPaid or false,
		FighterWins = data.FighterWins,
		Skin = data.Skin,
		KOEffect = data.KOEffect,
		Trails = (function()
			local list = {}
			for key in Config.Trails do
				list[key] = Profile.OwnsTrail(data, key)
			end
			return list
		end)(),
		BossWins = data.BossWins,
		Featured = Config.FeaturedMode(Calendar.Week(os.time())),
		Event = (function()
			local now = os.time()
			local weekend = Calendar.CoinEvent(Calendar.CoinSchedule(Config, now), now)
			if weekend then
				Milestones.CoinEvent(player, data, weekend)
				return { Scheduled = true, Coins = weekend.mult, EndsAt = weekend.endUtc }
			end
			local event, endsAt = Calendar.ActiveEvent(Config.Events, now)
			return event and { Name = event.Name, Icon = event.Icon, Coins = event.Coins, EndsAt = endsAt } or nil
		end)(),
	}
end

-- Batches several changes in one frame into one network message.
function Profile.Push(player)
	if pushQueued[player] then
		return
	end
	pushQueued[player] = true
	task.defer(function()
		pushQueued[player] = nil
		local data = player.Parent and DataService.Get(player)
		if data then
			Remotes.State:FireClient(player, snapshot(player, data))
		end
	end)
end

function Profile.SetupPlayer(player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local trophies = Instance.new("IntValue")
	trophies.Name = "Trophies"
	trophies.Parent = stats
	local wins = Instance.new("IntValue")
	wins.Name = "Wins"
	wins.Parent = stats
	stats.Parent = player
	local data = DataService.Get(player)
	if data then
		trophies.Value = data.Trophies
		wins.Value = data.Wins
		-- The loading screen's logo color takes turns each visit (gold, electric, fire).
		data.LogoIndex = (data.LogoIndex or 0) % 3 + 1
		player:SetAttribute("LogoIndex", data.LogoIndex)
		player:SetAttribute("TourSeen", data.TourSeen == true)
		player:SetAttribute("Controls", game:GetService("HttpService"):JSONEncode(data.Controls or {}))
		-- Coming back: ONE picture-first card with what's new since the last visit (never more than one).
		-- New week: the new weekly challenges and featured mode (plus any free event). Another day while a free
		-- event is on: "welcome back" with the event. A first visit gets the tutorial instead.
		local week = Calendar.Week(os.time())
		local event = Calendar.ActiveEvent(Config.Events, os.time())
		local now = os.time()
		local weekend = Calendar.CoinEvent(Calendar.CoinSchedule(Config, now), now)
		local eventLine = event and ("\n" .. event.Icon .. " " .. event.Name .. ": +" .. math.floor((event.Coins - 1) * 100 + 0.5) .. "% coins!") or ""
		if weekend then
			event = { Icon = "💰" }
			eventLine = "\n💰 " .. weekend.name .. ": " .. weekend.mult .. "x match and raid coins!"
		end
		local returning = data.FirstSeen ~= 0 and Calendar.Day(os.time()) > Calendar.Day(data.FirstSeen)
		if data.LastWeekSeen ~= 0 and data.LastWeekSeen ~= week then
			local names = { Raid = "Boss Raid", Chaos = "Chaos FFA", FFA = "Quick Match", KotH = "King of the Hill", Duo = "2v2 Teams", Tag = "Tag Team", Ranked = "Ranked" }
			Presence.Delay(player, 12, function() -- after the loading screen and daily reward
				if player.Parent then
					Profile.Celebrate(player, "NEW WEEK!", "3 new weekly challenges are up (MENU › Quests).\n⭐ Featured mode: " .. (names[Config.FeaturedMode(week)] or "?") .. " (+25% XP)" .. eventLine, "🗓️")
				end
			end)
		elseif returning and data.TutorialDone and event and data.EventCardDay ~= Calendar.Day(os.time()) then
			-- (The daily chest already opens by itself on join, so this card only tells what's on.)
			data.EventCardDay = Calendar.Day(os.time()) -- once a day, not on every rejoin
			Presence.Delay(player, 12, function() -- after the loading screen and daily reward
				if player.Parent then
					Profile.Celebrate(player, "WELCOME BACK!", string.sub(eventLine, 2) .. "\nIt's free: just play!", event.Icon)
				end
			end)
		end
		data.LastWeekSeen = week
		-- Retention milestone: came back the day after the first visit.
		local today = Calendar.Day(os.time())
		if data.FirstSeen == 0 then
			data.FirstSeen = os.time()
		elseif today == Calendar.Day(data.FirstSeen) + 1 then
			Analytics.Onboarding(player, Analytics.Steps.CameBackNextDay)
			Milestones.Record(player, "ReturnNextDay")
		end
	else
		player:SetAttribute("LogoIndex", math.random(1, 3))
	end
end

-- Free daily spin (once a calendar day, free, odds shown). Returns the prize index for the animation.
function Profile.Spin(player)
	local data = DataService.Get(player)
	if not data or not Calendar.CanClaimDaily(data.LastSpin, os.time()) then
		return nil
	end
	data.LastSpin = os.time()
	local total = 0
	for _, prize in Config.Spin do
		total += prize.Weight
	end
	local roll = Random.new():NextNumber(0, total)
	local index = #Config.Spin
	for i, prize in Config.Spin do
		roll -= prize.Weight
		if roll <= 0 then
			index = i
			break
		end
	end
	local prize = Config.Spin[index]
	local text
	if prize.Trail and not data.Trails[prize.Trail] then
		data.Trails[prize.Trail] = true
		data.Trail = prize.Trail
		Profile.DressCharacter(player)
		text = "🍀 The Lucky trail! It's on you now."
	elseif prize.Coins then
		data.Coins += prize.Coins
		Analytics.CoinsEarned(player, prize.Coins, data.Coins, "TimedReward", "DailySpin")
		text = "💰 +" .. prize.Coins .. " coins"
	end
	if prize.XP then
		Profile.AddXP(player, prize.XP)
		text = "⭐ +" .. prize.XP .. " Star XP"
	end
	Profile.Push(player)
	return { Index = index, Text = text or prize.Name }
end

-- Called once a minute per player: today's play time, the 10-minute gift and the session funnel.
function Profile.TickPlaytime(player, sessionMinutes)
	local data = DataService.Get(player)
	if not data then
		return
	end
	local today = Calendar.Day(os.time())
	if data.PlayDay ~= today then
		data.PlayDay, data.PlayToday, data.PlayPaid = today, 0, false
	end
	data.PlayToday += 60
	if data.PlayToday >= Config.PlaytimeGoal and not data.PlayPaid then
		data.PlayPaid = true
		local coins = math.floor(Config.PlaytimeCoins * Profile.CoinMult(player))
		data.Coins += coins
		Analytics.CoinsEarned(player, coins, data.Coins, "TimedReward", "Playtime")
		Profile.Celebrate(player, "10 MINUTES PLAYED!", "+" .. coins .. " coins. Thanks for playing today!", "⏱️")
	end
	local step = ({ [5] = 2, [10] = 3, [15] = 4 })[sessionMinutes]
	if step then
		Analytics.SessionStep(player, step)
	end
	Profile.Push(player)
end

function Profile.MarkHelpSeen(player)
	local data = DataService.Get(player)
	if data then
		data.SeenHelp = true
	end
end

Players.PlayerRemoving:Connect(function(player)
	Profile.ClearPlayer(player)
end)

return Profile

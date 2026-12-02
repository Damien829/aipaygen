-- Player progress: Stars (currency + XP), levels, wins, daily reward, quests, weekly challenges,
-- the 10-minute playtime gift, the Stars shop and game passes. Sends one state snapshot to the client.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Calendar = require(ReplicatedStorage.Shared.Calendar)
local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Analytics = require(script.Parent.Analytics)
local DataService = require(script.Parent.DataService)

local Profile = {}

local passes = {} -- [Player] = { [key] = true }
local pushQueued = {}

function Profile.Toast(player, text, color)
	Remotes.Notify:FireClient(player, { Type = "Toast", Text = text, Color = color })
end

function Profile.Celebrate(player, title, text, icon)
	Remotes.Notify:FireClient(player, { Type = "Celebrate", Title = title, Text = text, Icon = icon })
end

function Profile.Feed(text)
	Remotes.Notify:FireAllClients({ Type = "Feed", Text = text })
end

-- Passes -----------------------------------------------------------------------------------------------
function Profile.HasPass(player, key)
	return passes[player] ~= nil and passes[player][key] == true
end

function Profile.LoadPasses(player)
	passes[player] = {}
	for key, info in Config.GamePasses do
		if info.Id ~= 0 then
			local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, info.Id)
			if ok and owns then
				passes[player][key] = true
			end
		end
	end
end

function Profile.GrantPass(player, key)
	passes[player] = passes[player] or {}
	passes[player][key] = true
	local info = Config.GamePasses[key]
	Profile.Celebrate(player, "THANK YOU!", info.Name .. " is yours: " .. info.Desc, info.Icon)
	Profile.Dress(player)
	Profile.Push(player)
end

-- Looks: trail, gold name tag, supporter tag ---------------------------------------------------------------
function Profile.OwnsTrail(player, data, key)
	local t = Config.Trails[key]
	if not t then
		return false
	end
	if t.Pass then
		return Profile.HasPass(player, t.Pass)
	end
	return data.Trails[key] == true
end

function Profile.Dress(player)
	local data = DataService.Get(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not data or not root then
		return
	end
	for _, old in root:GetChildren() do
		if old.Name == "BBTrail" or old.Name == "BBTrailA" or old.Name == "BBTrailB" then
			old:Destroy()
		end
	end
	local trail = Config.Trails[data.Trail]
	if trail and Profile.OwnsTrail(player, data, data.Trail) then
		local a = Instance.new("Attachment")
		a.Name = "BBTrailA"
		a.Position = Vector3.new(0, 0.9, 0.3)
		a.Parent = root
		local b = Instance.new("Attachment")
		b.Name = "BBTrailB"
		b.Position = Vector3.new(0, -1.1, 0.3)
		b.Parent = root
		local t = Instance.new("Trail")
		t.Name = "BBTrail"
		t.Attachment0 = a
		t.Attachment1 = b
		t.Color = ColorSequence.new(trail.Color, trail.Color2 or trail.Color)
		t.Transparency = NumberSequence.new(0.15, 1)
		t.Lifetime = 0.4
		t.LightEmission = 0.7
		t.FaceCamera = true
		t.Parent = root
	end
	character:SetAttribute("GoldTag", Profile.HasPass(player, "GoldTag"))
	character:SetAttribute("Supporter", Profile.HasPass(player, "Supporter"))
	character:SetAttribute("Skin", data.Skin)
end

-- Stars, XP and levels ----------------------------------------------------------------------------------------
-- Every Star you earn is also XP. Each level gives a Stars bonus (shown with a big card).
function Profile.AddStars(player, amount, source)
	local data = DataService.Get(player)
	if not data or amount <= 0 then
		return 0
	end
	if Profile.HasPass(player, "Supporter") then
		amount = amount -- (thank-you pass: no gameplay or currency boost, on purpose)
	end
	data.Stars += amount
	Analytics.StarsEarned(player, amount, data.Stars, "Gameplay", source or "Play")
	data.XP += amount
	while data.XP >= Config.XPFor(data.Level) do
		data.XP -= Config.XPFor(data.Level)
		data.Level += 1
		local bonus = Config.LevelReward(data.Level)
		data.Stars += bonus
		Analytics.StarsEarned(player, bonus, data.Stars, "Gameplay", "LevelUp")
		Profile.Celebrate(player, "LEVEL " .. data.Level .. "!", "+⭐ " .. bonus .. " Stars. Spend them in the Shop!", "⭐")
		if data.Level == 5 then
			Analytics.Onboarding(player, Analytics.Steps.Level5)
		end
	end
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		stats.Stars.Value = data.Stars
	end
	Profile.Push(player)
	return amount
end

function Profile.AddWin(player)
	local data = DataService.Get(player)
	if not data then
		return
	end
	data.Wins += 1
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		stats.Wins.Value = data.Wins
	end
end

-- Quests --------------------------------------------------------------------------------------------------------
local function pick(pool, count, seed)
	local rng = Random.new(seed)
	local copy = table.clone(pool)
	local out = {}
	for _ = 1, math.min(count, #copy) do
		local i = rng:NextInteger(1, #copy)
		table.insert(out, { Id = copy[i].Id, Progress = 0, Claimed = false })
		table.remove(copy, i)
	end
	return out
end

local function def(pool, id)
	for _, q in pool do
		if q.Id == id then
			return q
		end
	end
	return nil
end

local function ensureQuests(player, data)
	local today = Calendar.Day(os.time())
	if data.Quests.Day ~= today or type(data.Quests.List) ~= "table" then
		data.Quests = { Day = today, List = pick(Config.QuestPool, Config.QuestsPerDay, player.UserId + today) }
	end
	local week = Calendar.Week(os.time())
	if data.Weekly.Week ~= week or type(data.Weekly.List) ~= "table" then
		data.Weekly = { Week = week, List = pick(Config.WeeklyPool, Config.WeeklyCount, player.UserId * 7 + week) }
	end
end

function Profile.Quest(player, stat, amount)
	local data = DataService.Get(player)
	if not data then
		return
	end
	ensureQuests(player, data)
	local changed = false
	for _, pair in { { data.Quests.List, Config.QuestPool }, { data.Weekly.List, Config.WeeklyPool } } do
		for _, q in pair[1] do
			local d = def(pair[2], q.Id)
			if d and d.Stat == stat and not q.Claimed and q.Progress < d.Goal then
				q.Progress = math.min(d.Goal, q.Progress + (amount or 1))
				changed = true
				if q.Progress >= d.Goal then
					Profile.Toast(player, "📜 Quest done: " .. d.Text .. "! Claim it in MENU › Quests", Color3.fromRGB(120, 255, 150))
				end
			end
		end
	end
	if changed then
		Profile.Push(player)
	end
end

local function claim(player, list, pool, index)
	local data = DataService.Get(player)
	if not data or type(index) ~= "number" then
		return false
	end
	ensureQuests(player, data)
	local q = data[list].List[index]
	local d = q and def(pool, q.Id)
	if not d or q.Claimed or q.Progress < d.Goal then
		return false
	end
	q.Claimed = true
	Profile.AddStars(player, d.Stars, "Quest")
	Profile.Toast(player, "+⭐ " .. d.Stars .. " Stars!", Color3.fromRGB(255, 220, 90))
	Profile.Push(player)
	return true
end
function Profile.ClaimQuest(player, index)
	return claim(player, "Quests", Config.QuestPool, index)
end
function Profile.ClaimWeekly(player, index)
	return claim(player, "Weekly", Config.WeeklyPool, index)
end

-- Daily reward (forgiving streak) ------------------------------------------------------------------------------
function Profile.ClaimDaily(player)
	local data = DataService.Get(player)
	if not data or not Calendar.CanClaimDaily(data.LastDaily, os.time()) then
		return false
	end
	data.DailyStreak = Calendar.NextStreak(data.LastDaily, data.DailyStreak)
	data.LastDaily = os.time()
	local stars = Config.Daily[(data.DailyStreak - 1) % #Config.Daily + 1]
	Profile.AddStars(player, stars, "Daily")
	Profile.Celebrate(player, "DAY " .. data.DailyStreak .. "!", "+⭐ " .. stars .. " Stars. Come back tomorrow for more!", "📅")
	Profile.Push(player)
	return true
end

-- Playtime gift (10 minutes a day) ----------------------------------------------------------------------------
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
		Profile.AddStars(player, Config.PlaytimeStars, "Playtime")
		Profile.Celebrate(player, "10 MINUTES!", "+⭐ " .. Config.PlaytimeStars .. " Stars. Thanks for playing today!", "⏱️")
	end
	local step = ({ [5] = 2, [10] = 3, [15] = 4 })[sessionMinutes]
	if step then
		Analytics.SessionStep(player, step)
	end
	Profile.Push(player)
end

-- Shop (Stars only) ---------------------------------------------------------------------------------------------
local SHOP = { Trail = { Config.Trails, "Trails", "Trail" }, Skin = { Config.ButtonSkins, "Skins", "Skin" }, Dance = { Config.Dances, "Dances", "Dance" } }

local function owns(player, data, kind, key)
	local item = SHOP[kind][1][key]
	if not item then
		return false
	end
	if kind == "Trail" then
		return Profile.OwnsTrail(player, data, key)
	end
	return item.Price == 0 or data[SHOP[kind][2]][key] == true
end

function Profile.Buy(player, kind, key)
	local data = DataService.Get(player)
	local shop = type(kind) == "string" and SHOP[kind]
	local item = shop and type(key) == "string" and shop[1][key]
	if not data or not item or item.Pass or owns(player, data, kind, key) then
		return false
	end
	if data.Stars < item.Price then
		Profile.Toast(player, "You need ⭐ " .. (item.Price - data.Stars) .. " more Stars. Climb a tower to earn them!")
		return false
	end
	data.Stars -= item.Price
	Analytics.StarsSpent(player, item.Price, data.Stars, kind .. ":" .. key)
	Analytics.Onboarding(player, Analytics.Steps.FirstBuy)
	data[shop[2]][key] = true
	data[shop[3]] = key -- wear it right away
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		stats.Stars.Value = data.Stars
	end
	Profile.Celebrate(player, "NEW " .. string.upper(kind) .. "!", item.Name .. " is yours and you're wearing it now.", "🛍️")
	Profile.Dress(player)
	Profile.Push(player)
	return true
end

function Profile.Equip(player, kind, key)
	local data = DataService.Get(player)
	if not data or type(kind) ~= "string" or not SHOP[kind] then
		return false
	end
	if kind == "Trail" and key == "None" then
		data.Trail = "None"
	elseif type(key) == "string" and owns(player, data, kind, key) then
		data[SHOP[kind][3]] = key
	else
		return false
	end
	Profile.Dress(player)
	Profile.Push(player)
	return true
end

-- State sync -----------------------------------------------------------------------------------------------------
local function snapshot(player, data)
	ensureQuests(player, data)
	local function view(list, pool)
		local out = {}
		for _, q in list do
			local d = def(pool, q.Id)
			if d then
				table.insert(out, { Text = d.Text, Progress = q.Progress, Goal = d.Goal, Claimed = q.Claimed, Stars = d.Stars, Icon = Config.StatIcons[d.Stat] })
			end
		end
		return out
	end
	local ownedTrails, ownedSkins, ownedDances = {}, {}, {}
	for key in Config.Trails do
		ownedTrails[key] = owns(player, data, "Trail", key)
	end
	for key in Config.ButtonSkins do
		ownedSkins[key] = owns(player, data, "Skin", key)
	end
	for key in Config.Dances do
		ownedDances[key] = owns(player, data, "Dance", key)
	end
	local passList = {}
	for key in Config.GamePasses do
		passList[key] = Profile.HasPass(player, key)
	end
	local today = Calendar.Day(os.time())
	return {
		Stars = data.Stars,
		Wins = data.Wins,
		Level = data.Level,
		XP = data.XP,
		XPNeed = Config.XPFor(data.Level),
		Helps = data.Helps,
		TowerWins = data.TowerWins,
		BestStage = data.BestStage,
		TrainingDone = data.TrainingDone,
		Trail = data.Trail,
		Skin = data.Skin,
		Dance = data.Dance,
		OwnedTrails = ownedTrails,
		OwnedSkins = ownedSkins,
		OwnedDances = ownedDances,
		Passes = passList,
		Quests = view(data.Quests.List, Config.QuestPool),
		Weekly = view(data.Weekly.List, Config.WeeklyPool),
		WeekEndsIn = Calendar.SecondsToNextWeek(os.time()),
		CanClaimDaily = Calendar.CanClaimDaily(data.LastDaily, os.time()),
		DailyNext = Calendar.CanClaimDaily(data.LastDaily, os.time()) and Calendar.NextStreak(data.LastDaily, data.DailyStreak) or data.DailyStreak,
		PlayMinutes = data.PlayDay == today and math.floor(data.PlayToday / 60) or 0,
		PlayPaid = data.PlayDay == today and data.PlayPaid or false,
		SavingOff = player:GetAttribute("SavingOff") == true,
	}
end

function Profile.Push(player)
	if pushQueued[player] then
		return
	end
	pushQueued[player] = true
	task.defer(function()
		pushQueued[player] = nil
		local data = DataService.Get(player)
		if data and player.Parent then
			Remotes.State:FireClient(player, snapshot(player, data))
		end
	end)
end

function Profile.SetupPlayer(player)
	local data = DataService.Get(player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local stars = Instance.new("IntValue")
	stars.Name = "Stars"
	stars.Value = data and data.Stars or 0
	stars.Parent = stats
	local wins = Instance.new("IntValue")
	wins.Name = "Wins"
	wins.Value = data and data.Wins or 0
	wins.Parent = stats
	stats.Parent = player
	if data and data.FirstSeen == 0 then
		data.FirstSeen = os.time()
	end
end

Players.PlayerRemoving:Connect(function(player)
	passes[player] = nil
	pushQueued[player] = nil
end)

return Profile

-- Safe DataStore wrapper: session lock, retries, reconcile, never overwrites on a failed load.
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

local DataService = {}

-- GetDataStore throws in an unpublished place; never let that stop the whole game from starting.
local storeOk, store = pcall(function()
	return DataStoreService:GetDataStore("MixAndSmash_v1")
end)
if not storeOk then
	warn("[DataService] DataStore unavailable:", store)
	store = nil
end

-- Session lock: stops two servers from editing the same player's data at once
-- (e.g. rapid server hopping), which could roll back or duplicate coins.
local JOB_ID = game.JobId ~= "" and game.JobId or "studio"
local LOCK_TIMEOUT = 90 -- a lock older than this (crashed server) can be taken over
local LOCK_RETRIES = 8
local LOCK_WAIT = 3

local function lockedByOther(data)
	local lock = type(data) == "table" and data.SessionLock
	return lock and lock.JobId ~= JOB_ID and os.time() - lock.Time < LOCK_TIMEOUT
end

local releasing = {} -- [key] = true while a leaving player's last save is still on its way
local profiles = {} -- [Player] = { Data, Key, CanSave }

local DEFAULT = {
	Coins = Config.StartCoins,
	StarXP = 0, -- XP toward the next Star Road tier
	StarTier = 0, -- tiers reached (rewards are granted automatically)
	StarOverflow = 0, -- XP past tier 30 toward the next coin bonus
	Trophies = 0,
	Wins = 0,
	Losses = 0,
	StarterMatches = 0, -- capped at two, saved with the fighter grant
	KOs = 0,
	WinStreak = 0,
	BestStreak = 0,
	Parts = {}, -- ["Blaster"] = true (starter parts are always owned)
	StarterFinishes = {},
	Loadout = { Head = Config.StartParts.Head, Arms = Config.StartParts.Arms, Legs = Config.StartParts.Legs },
	Paints = {}, -- ["Chrome"] = true
	Paint = "Default",
	Styles = {}, -- ["KungFu"] = true (Boxer and Kickboxer are free)
	Style = "Boxer",
	Characters = {}, -- ["Frost"] = true (bought with coins; story and rank characters unlock automatically)
	Character = "Avatar",
	Titles = {}, -- ["Mixer"] = true
	Title = "Rookie",
	StoryCleared = 0, -- highest chapter cleared
	Revives = 0, -- saved Second Winds
	Quests = {}, -- { Day = n, List = { { Id, Progress, Claimed }, ... } }
	Weekly = {}, -- { Week = n, List = { { Id, Progress, Claimed }, ... } } (resets every Monday)
	TutorialFirstPaid = false, -- shared by Quick Build and Move
	TutorialDone = false, -- finished (or skipped) the guided first fight
	LogoIndex = 0, -- which of the 3 SMASH logos the loading screen showed last (they take turns)
	TourSeen = false, -- saw the first-timer lobby tour
	Controls = { Size = 1, Opacity = 0.1, Offsets = {} }, -- touch/fight button settings (Menu > Controls)
	Trail = "None", -- equipped trail (Config.Trails; unlocked by Star Road level)
	Trails = {}, -- ["Inferno"] = true: trails earned outside the Star Road (Boss Raid)
	BossWins = 0, -- Boss Raids won
	FighterWins = {}, -- ["Blaze"] = wins as that fighter (unlocks skins)
	Skin = {}, -- ["Blaze"] = "Gold": equipped skin per fighter
	KOEffect = "Confetti", -- equipped KO effect (Config.KOEffects)
	PlayDay = 0, -- calendar day of PlayToday
	PlayToday = 0, -- seconds played today (10-minute playtime gift)
	PlayPaid = false, -- the playtime gift was paid today
	LastSpin = 0, -- os.time() of the last free daily spin
	LastWeekSeen = 0, -- the week number of the last visit (shows the "new week" banner)
	FirstSeen = 0, -- os.time() of the very first visit (for the "came back the next day" analytics step)
	PartyQuest = { Day = 0, Count = 0, Paid = false }, -- daily "play 2 matches with your party" bonus
	LastSave = 0,
	LastDaily = 0,
	EventCardDay = 0, -- last day the "welcome back, a free event is on" card showed
	PlayStarsDay = 0, -- day number (os.time() // 86400) the playground star-hunt gift was paid
	DailyStreak = 0,
	StarterBought = false,
	InvitedFriends = {}, -- ["<UserId>"] = true: new friends who joined from this player's invite (rewarded once each)
	SeenHelp = false,
	Onboarded = {}, -- ["3"] = true: onboarding funnel steps already logged (once per player, ever)
	CoinEventsSeen = {}, -- scheduled event exposures, persisted across rejoins
	FirstSession = {}, -- enrollment and independent custom event flags
	Receipts = {}, -- recent PurchaseIds (idempotent ProcessReceipt)
}

local function deepCopy(value)
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for k, v in value do
		copy[k] = deepCopy(v)
	end
	return copy
end

local function reconcile(data, template)
	for k, v in template do
		if data[k] == nil then
			data[k] = deepCopy(v)
		elseif type(v) == "table" and type(data[k]) == "table" then
			reconcile(data[k], v)
		end
	end
end

local function owns(data, key)
	local part = Config.Parts[key]
	return part ~= nil and (part.Source == "Starter part" or data.Parts[key] == true)
end
DataService.Owns = owns

local function sanitize(data)
	data.LogoIndex = math.clamp(math.floor(tonumber(data.LogoIndex) or 0), 0, 3)
	data.TourSeen = data.TourSeen == true
	data.Controls = type(data.Controls) == "table" and data.Controls or {}
	data.Controls.Size = math.clamp(tonumber(data.Controls.Size) or 1, 0.7, 1.5)
	data.Controls.Opacity = math.clamp(tonumber(data.Controls.Opacity) or 0.1, 0, 0.8)
	if type(data.Controls.Offsets) ~= "table" then
		data.Controls.Offsets = {}
	end
	for _, slot in Config.Slots do
		local key = data.Loadout[slot]
		local part = type(key) == "string" and Config.Parts[key]
		if not part or part.Slot ~= slot or not owns(data, key) then
			data.Loadout[slot] = Config.StartParts[slot]
		end
	end
	if type(data.Paint) ~= "string" or not Config.Paints[data.Paint] then
		data.Paint = "Default"
	end
	if type(data.Character) ~= "string" or not Config.Characters[data.Character] then
		data.Character = "Avatar"
	end
	if type(data.Style) ~= "string" or Config.StylePrices[data.Style] == nil or (Config.StylePrices[data.Style] > 0 and not data.Styles[data.Style]) then
		data.Style = "Boxer"
	end
	data.StarTier = math.clamp(math.floor(tonumber(data.StarTier) or 0), 0, #Config.StarRoad)
	data.StoryCleared = math.clamp(math.floor(tonumber(data.StoryCleared) or 0), 0, #Config.Chapters)
	data.Trophies = math.max(0, math.floor(tonumber(data.Trophies) or 0))
	data.Coins = math.max(0, math.floor(tonumber(data.Coins) or 0))
	-- Players from before the tutorial existed have already played: never send them through it.
	if not data.TutorialDone and ((tonumber(data.Wins) or 0) + (tonumber(data.Losses) or 0) > 0 or data.StoryCleared > 0) then
		data.TutorialDone = true
	end
end

function DataService.Load(player)
	local key = "Player_" .. player.UserId
	-- Back in the same server before the last save landed? Wait for it. The session lock can't catch
	-- this (same server), and loading early would bring back the older coins.
	local deadline = os.clock() + 15
	while releasing[key] and os.clock() < deadline do
		task.wait(0.1)
	end
	local ok, result
	local errors = 0
	for _ = 1, LOCK_RETRIES do
		if not store then
			ok, result = false, "DataStore unavailable (place not published?)"
			break
		end
		local locked = false
		ok, result = pcall(function()
			return store:UpdateAsync(key, function(old)
				locked = false
				if lockedByOther(old) then
					locked = true
					return nil -- cancel: another server still owns this player
				end
				old = type(old) == "table" and old or {}
				old.SessionLock = { JobId = JOB_ID, Time = os.time() }
				return old
			end)
		end)
		if ok and not locked then
			break
		end
		if ok and locked then
			ok, result = false, "session locked by another server"
		else
			-- A real DataStore error (not a lock). In Studio this almost always means the place is not
			-- published or API access is off, so fail fast instead of stalling the player.
			errors += 1
			if RunService:IsStudio() or errors >= 3 then
				break
			end
		end
		task.wait(LOCK_WAIT)
	end

	local data
	if ok then
		data = type(result) == "table" and result or deepCopy(DEFAULT)
		-- Profiles saved before the starter goal start it at 0 (via reconcile), so everyone can earn the reward.
		reconcile(data, DEFAULT)
	else
		warn("[DataService] Failed to load data for", player.Name, result)
		if not RunService:IsStudio() then
			return nil -- caller kicks the player so we never overwrite real progress
		end
		warn(
			"[DataService] SAVING IS OFF in this test. Fix: File > Save to Roblox, then Home > Game Settings >"
				.. " Security > Enable Studio Access to API Services, then press Play again."
		)
		player:SetAttribute("SavingOff", true)
		data = deepCopy(DEFAULT)
	end

	sanitize(data)
	profiles[player] = { Data = data, Key = key, CanSave = ok }
	return data
end

function DataService.Get(player)
	local profile = profiles[player]
	return profile and profile.Data
end

function DataService.Save(player, release)
	local profile = profiles[player]
	if not profile or not profile.CanSave then
		return false
	end
	-- One save at a time per player, each copying the data only when its turn comes. So a slow
	-- older save can never land after a newer one, and nothing re-takes the lock after a release.
	while profile.Saving do
		task.wait()
	end
	if profile.Released then
		return false
	end
	profile.Saving = true
	if release then
		profile.Released = true
	end
	local ok = DataService._write(profile, release)
	profile.Saving = false
	return ok
end

function DataService._write(profile, release)
	local snapshot = deepCopy(profile.Data)
	snapshot.LastSave = os.time()
	for attempt = 1, 3 do
		local lost = false
		local ok, err = pcall(function()
			store:UpdateAsync(profile.Key, function(old)
				lost = false
				if lockedByOther(old) then
					lost = true
					return nil -- we lost the lock; never overwrite the other server's data
				end
				snapshot.SessionLock = if release then nil else { JobId = JOB_ID, Time = os.time() }
				return snapshot
			end)
		end)
		if ok and lost then
			warn("[DataService] Lost session lock for", profile.Key, "- not saving")
			return false
		end
		if ok then
			return true
		end
		warn("[DataService] Save failed for", profile.Key, err)
		if attempt < 3 then
			task.wait(2 ^ (attempt - 1)) -- back off: 1s, then 2s (gives a busy DataStore room to recover)
		end
	end
	return false
end

function DataService.Release(player)
	local profile = profiles[player]
	if not profile then
		return
	end
	releasing[profile.Key] = true
	DataService.Save(player, true)
	releasing[profile.Key] = nil
	profiles[player] = nil
end

return DataService

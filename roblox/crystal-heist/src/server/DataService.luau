-- Safe DataStore wrapper: session lock, retries, reconcile, never overwrites on a failed load.
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

local DataService = {}

-- GetDataStore throws in an unpublished place; never let that stop the whole game from starting.
local storeOk, store = pcall(function()
	return DataStoreService:GetDataStore("CrystalHeist_v1")
end)
if not storeOk then
	warn("[DataService] DataStore unavailable:", store)
	store = nil
end

-- Session lock: stops two servers from editing the same player's data at once
-- (e.g. rapid server hopping), which could roll back or duplicate crystals.
local JOB_ID = game.JobId ~= "" and game.JobId or "studio"
local LOCK_TIMEOUT = 90 -- a lock older than this (crashed server) can be taken over
local LOCK_RETRIES = 8
local LOCK_WAIT = 3

local function lockedByOther(data)
	local lock = type(data) == "table" and data.SessionLock
	return lock and lock.JobId ~= JOB_ID and os.time() - lock.Time < LOCK_TIMEOUT
end

local profiles = {} -- [Player] = { Data, Key, CanSave }

local DEFAULT = {
	Coins = Config.StartCoins,
	Rebirths = 0,
	Pads = Config.StartPads,
	Crystals = {}, -- [tostring(padIndex)] = { T = typeId, M = mutation or "" }
	Vault = 0, -- earned but not collected yet
	Steals = 0,
	TimesRobbed = 0,
	TotalEarned = 0,
	PlaySeconds = 0, -- lifetime time in game (new-player shield)
	LastSpin = 0, -- free Lucky Wheel spin
	LastTower = 0, -- Sky Tower chest
	Quests = {}, -- { Day = n, List = { { Id, Progress, Claimed }, ... } }
	LastSave = 0,
	LastDaily = 0,
	DailyStreak = 0,
	BoostUntil = 0,
	StarterBought = false,
	FirstPackUsed = false, -- the first cash pack ever gives double cash
	Owned = {}, -- ["Bat_Gold"] = true, ... (styles bought with cash or Robux)
	Style = { Bat = "Classic", Theme = "Default", Trail = "None", Title = "Rookie" }, -- equipped styles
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

local MAX_SLOTS = Config.MaxPads + Config.ExtraPadsBonus + Config.Subscription.ExtraPads

local function sanitize(data)
	data.Pads = math.clamp(math.floor(tonumber(data.Pads) or Config.StartPads), Config.StartPads, Config.MaxPads)
	local cleaned = {}
	for key, crystal in data.Crystals do
		local index = tonumber(key)
		if
			index
			and index >= 1
			and index <= MAX_SLOTS
			and type(crystal) == "table"
			and Config.Crystals[crystal.T]
		then
			local mutation = Config.Mutations[crystal.M or ""] and crystal.M or ""
			cleaned[tostring(index)] = { T = crystal.T, M = mutation }
		end
	end
	data.Crystals = cleaned
	for _, category in Config.StyleCategories do
		local key = data.Style[category]
		if type(key) ~= "string" or not Config.Styles[category].Items[key] then
			data.Style[category] = Config.StyleDefaults[category]
		end
	end
end

function DataService.Load(player)
	local key = "Player_" .. player.UserId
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
	for _ = 1, 3 do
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
		task.wait(1)
	end
	return false
end

function DataService.Release(player)
	DataService.Save(player, true)
	profiles[player] = nil
end

return DataService

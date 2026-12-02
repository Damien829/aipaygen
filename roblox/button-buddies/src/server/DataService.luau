-- Safe DataStore wrapper (same pattern as SMASH): session lock, retries, reconcile, and it never
-- overwrites real progress after a failed load. Its own DataStore key: never share SMASH's.
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

local DataService = {}

local storeOk, store = pcall(function()
	return DataStoreService:GetDataStore("ButtonBuddies_v1")
end)
if not storeOk then
	warn("[DataService] DataStore unavailable:", store)
	store = nil
end

local JOB_ID = game.JobId ~= "" and game.JobId or "studio"
local LOCK_TIMEOUT = 90
local LOCK_RETRIES = 8
local LOCK_WAIT = 3

local function lockedByOther(data)
	local lock = type(data) == "table" and data.SessionLock
	return lock and lock.JobId ~= JOB_ID and os.time() - lock.Time < LOCK_TIMEOUT
end

local profiles = {} -- [Player] = { Data, Key, CanSave }

local DEFAULT = {
	Stars = 0,
	Wins = 0,
	Level = 1,
	XP = 0,
	Helps = 0, -- buddies helped across (all time)
	TowerWins = {}, -- ["Candy"] = wins there
	BestStage = {}, -- ["Candy"] = highest stage reached
	TrainingDone = false,
	Trails = {}, -- ["Sparkle"] = true
	Trail = "None",
	Skins = {}, -- button skins owned
	Skin = "Classic",
	Dances = {},
	Dance = "Hop",
	Quests = {}, -- { Day, List = { { Id, Progress, Claimed } } }
	Weekly = {},
	LastDaily = 0,
	DailyStreak = 0,
	PlayDay = 0,
	PlayToday = 0,
	PlayPaid = false,
	FirstSeen = 0,
	Receipts = {},
	LastSave = 0,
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
DataService.DeepCopy = deepCopy

local function reconcile(data, template)
	for k, v in template do
		if data[k] == nil then
			data[k] = deepCopy(v)
		elseif type(v) == "table" and type(data[k]) == "table" then
			reconcile(data[k], v)
		end
	end
end

local function sanitize(data)
	data.Stars = math.max(0, math.floor(tonumber(data.Stars) or 0))
	data.Wins = math.max(0, math.floor(tonumber(data.Wins) or 0))
	data.Level = math.max(1, math.floor(tonumber(data.Level) or 1))
	data.XP = math.max(0, tonumber(data.XP) or 0)
	if data.Trail ~= "None" and not Config.Trails[data.Trail] then
		data.Trail = "None"
	end
	if not Config.ButtonSkins[data.Skin] then
		data.Skin = "Classic"
	end
	if not Config.Dances[data.Dance] then
		data.Dance = "Hop"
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
					return nil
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
	local snapshot = deepCopy(profile.Data)
	snapshot.LastSave = os.time()
	local saved = false
	for attempt = 1, 3 do
		local lost = false
		local okWrite, err = pcall(function()
			store:UpdateAsync(profile.Key, function(old)
				lost = false
				if lockedByOther(old) then
					lost = true
					return nil
				end
				snapshot.SessionLock = if release then nil else { JobId = JOB_ID, Time = os.time() }
				return snapshot
			end)
		end)
		if okWrite and lost then
			warn("[DataService] Lost session lock for", profile.Key, "- not saving")
			break
		end
		if okWrite then
			saved = true
			break
		end
		warn("[DataService] Save failed for", profile.Key, err)
		if attempt < 3 then
			task.wait(2 ^ (attempt - 1))
		end
	end
	profile.Saving = false
	return saved
end

function DataService.Release(player)
	DataService.Save(player, true)
	profiles[player] = nil
end

return DataService

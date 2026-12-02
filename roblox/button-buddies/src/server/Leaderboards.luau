-- Leaderboards (OrderedDataStore): most Stars ever, and the fastest DUO climbs of each tower.
-- Duo keys are the two user ids, lowest first ("12_34"), so a pair always shares one entry.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Leaderboards = {}

local function store(name)
	local ok, s = pcall(DataStoreService.GetOrderedDataStore, DataStoreService, name)
	return ok and s or nil
end

local starsStore = store("BB_Stars_v1")
local duoStores = {}
for _, key in Config.TowerOrder do
	duoStores[key] = store("BB_Duo_" .. key .. "_v1")
end

local nameCache = {}
local function nameOf(userId)
	if nameCache[userId] then
		return nameCache[userId]
	end
	local p = Players:GetPlayerByUserId(userId)
	local name = p and p.DisplayName
	if not name then
		local ok, n = pcall(Players.GetNameFromUserIdAsync, Players, userId)
		name = ok and n or "Player"
	end
	nameCache[userId] = name
	return name
end

function Leaderboards.PairKey(a, b)
	local x, y = math.min(a, b), math.max(a, b)
	return x .. "_" .. y
end

-- Time is saved in tenths of a second; lower is better (we only ever keep the best).
function Leaderboards.SubmitDuo(towerKey, a, b, seconds)
	local s = duoStores[towerKey]
	if not s then
		return
	end
	local tenths = math.max(1, math.floor(seconds * 10))
	task.spawn(pcall, function()
		s:UpdateAsync(Leaderboards.PairKey(a.UserId, b.UserId), function(old)
			if type(old) == "number" and old <= tenths then
				return nil
			end
			return tenths
		end)
	end)
end

function Leaderboards.SubmitStars(player, stars)
	if starsStore then
		task.spawn(pcall, function()
			starsStore:SetAsync("U_" .. player.UserId, math.floor(stars))
		end)
	end
end

-- Returns { Stars = { {Name, Value} }, Duo = { [tower] = { {Names, Seconds} } } }
function Leaderboards.Fetch()
	local out = { Stars = {}, Duo = {} }
	if starsStore then
		local ok, pages = pcall(starsStore.GetSortedAsync, starsStore, false, 8)
		if ok then
			for _, row in pages:GetCurrentPage() do
				local id = tonumber(string.sub(row.key, 3))
				table.insert(out.Stars, { Name = id and nameOf(id) or "?", Value = row.value })
			end
		end
	end
	for key, s in duoStores do
		out.Duo[key] = {}
		local ok, pages = pcall(s.GetSortedAsync, s, true, 5)
		if ok then
			for _, row in pages:GetCurrentPage() do
				local a, b = string.match(row.key, "^(%d+)_(%d+)$")
				table.insert(out.Duo[key], { Names = nameOf(tonumber(a)) .. " + " .. nameOf(tonumber(b)), Seconds = row.value / 10 })
			end
		end
	end
	return out
end

return Leaderboards

-- World trophy board: the top fighters across every server, from an OrderedDataStore.
-- Uses its own store (SmashTrophies_v1). Player save data (MixAndSmash_v1) is never touched here.
-- Shows Roblox display names only. Everything fails quietly (Studio, unpublished place, outages).
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local UserService = game:GetService("UserService")

local WorldBoard = {}

local SUBMIT_GAP = 60 -- seconds between writes for one player
local SUBMIT_EVERY = 30
local REFRESH_EVERY = 120
local SHOW = 8

local storeOk, store = pcall(function()
	return DataStoreService:GetOrderedDataStore("SmashTrophies_v1")
end)
if not storeOk then
	warn("[WorldBoard] OrderedDataStore unavailable:", store)
	store = nil
end

local lastValue = {}
local lastTime = {}
local names = {}
local top = {}
local started = false

function WorldBoard.Submit(player, trophies, force)
	trophies = math.max(0, math.floor(tonumber(trophies) or 0))
	local id = player.UserId
	if not store or id <= 0 or lastValue[id] == trophies then
		return
	end
	if not force and lastTime[id] and os.clock() - lastTime[id] < SUBMIT_GAP then
		return
	end
	lastValue[id] = trophies
	lastTime[id] = os.clock()
	task.spawn(function()
		local ok, err = pcall(function()
			store:SetAsync(tostring(id), trophies)
		end)
		if not ok then
			lastValue[id] = nil -- try again next round
			warn("[WorldBoard] submit failed:", err)
		end
	end)
end

function WorldBoard.Refresh()
	if not store then
		return
	end
	local ok, page = pcall(function()
		return store:GetSortedAsync(false, 10):GetCurrentPage()
	end)
	if not ok or type(page) ~= "table" then
		return
	end
	local missing = {}
	for _, entry in page do
		local id = tonumber(entry.key)
		if id and not names[id] then
			table.insert(missing, id)
		end
	end
	if #missing > 0 then
		local okNames, infos = pcall(function()
			return UserService:GetUserInfosByUserIdsAsync(missing)
		end)
		if okNames and type(infos) == "table" then
			for _, info in infos do
				names[info.Id] = info.DisplayName
			end
		end
	end
	local list = {}
	for _, entry in page do
		local id = tonumber(entry.key)
		if id and #list < 10 then
			table.insert(list, { Name = names[id] or "Player", Trophies = tonumber(entry.value) or 0 })
		end
	end
	top = list
end

function WorldBoard.Top()
	return top
end

local function escape(text)
	return (tostring(text):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

-- Pure: the board text lines for a list of { Name, Trophies }.
function WorldBoard.Lines(list, rankFor)
	local lines = { '<font size="26" color="#7FD4FF">🌍 TOP FIGHTERS IN THE WORLD</font>' }
	for i = 1, math.min(SHOW, #list) do
		local e = list[i]
		local rank = rankFor(e.Trophies)
		table.insert(lines, i .. ". " .. rank.Icon .. " " .. escape(e.Name) .. "  ·  " .. e.Trophies .. " 🏆")
	end
	return lines
end

-- getTrophies(player) -> number or nil (nil = data not loaded yet).
function WorldBoard.Start(getTrophies)
	if started then
		return
	end
	started = true
	Players.PlayerRemoving:Connect(function(player)
		local trophies = getTrophies(player)
		if trophies then
			WorldBoard.Submit(player, trophies, true)
		end
		lastValue[player.UserId] = nil
		lastTime[player.UserId] = nil
	end)
	task.spawn(function()
		local sinceRefresh = REFRESH_EVERY
		while true do
			for _, player in Players:GetPlayers() do
				local trophies = getTrophies(player)
				if trophies then
					WorldBoard.Submit(player, trophies)
				end
			end
			if sinceRefresh >= REFRESH_EVERY then
				sinceRefresh = 0
				pcall(WorldBoard.Refresh)
			end
			task.wait(SUBMIT_EVERY)
			sinceRefresh += SUBMIT_EVERY
		end
	end)
end

return WorldBoard

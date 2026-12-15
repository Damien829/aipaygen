-- Remote rate limits (a standard anti-exploit practice): each player gets a small "token bucket"
-- per remote. Normal play never comes close; an exploiter spamming a remote just gets ignored
-- instead of flooding the server. Pure logic (no Roblox services except cleanup), so it's unit tested.
local Guard = {}

-- remote name -> { Rate = tokens per second, Burst = most tokens saved up }
Guard.Limits = {
	Attack = { Rate = 12, Burst = 16 },
	Dodge = { Rate = 5, Burst = 6 },
	Queue = { Rate = 2, Burst = 4 },
	RequestPreview = { Rate = 5, Burst = 20 }, -- allow a fast scroll through the roster
	RequestState = { Rate = 2, Burst = 5 },
	StoryState = { Rate = 2, Burst = 5 },
	DialogueDone = { Rate = 4, Burst = 6 },
	WatchAd = { Rate = 0.2, Burst = 1 },
	Challenge = { Rate = 1, Burst = 3 },
	Emote = { Rate = 0.6, Burst = 2 },
	Club = { Rate = 8, Burst = 10 }, -- arcade target taps
	Block = { Rate = 2, Burst = 6 },
	Track = { Rate = 1, Burst = 6 }, -- analytics steps from the UI
	Shop = { Rate = 4, Burst = 8 }, -- every menu RemoteFunction (equip, buy, claim...)
}

-- A bucket set (one per player). `clock` lets tests control time.
function Guard.new(clock)
	return { Buckets = {}, Clock = clock or os.clock }
end

-- Returns true if this call is allowed (and spends a token), false if it should be ignored.
function Guard.Take(state, name)
	local limit = Guard.Limits[name]
	if not limit then
		return true
	end
	local now = state.Clock()
	local b = state.Buckets[name]
	if not b then
		b = { Tokens = limit.Burst, At = now }
		state.Buckets[name] = b
	end
	b.Tokens = math.min(limit.Burst, b.Tokens + (now - b.At) * limit.Rate)
	b.At = now
	if b.Tokens < 1 then
		return false
	end
	b.Tokens -= 1
	return true
end

-- Per-player convenience used by the remote handlers.
local perPlayer = {}
function Guard.Allow(player, name)
	local state = perPlayer[player]
	if not state then
		state = Guard.new()
		perPlayer[player] = state
	end
	return Guard.Take(state, name)
end

local ok, Players = pcall(game.GetService, game, "Players")
if ok and Players then
	Players.PlayerRemoving:Connect(function(player)
		perPlayer[player] = nil
	end)
end

return Guard

-- Tests for ServerScriptService.Server.Guard (per-player remote rate limits).
-- Time is injected through Guard.new(clock), so every case is deterministic.
return function(t)
	local Guard = require(game:GetService("ServerScriptService").Server.Guard)
	local expect = t.expect

	local function makeGuard()
		local now = 0
		local clock = {}
		function clock.get()
			return now
		end
		function clock.advance(seconds)
			now += seconds
		end
		return Guard.new(clock.get), clock
	end

	-- A burst up to the limit's Burst size is allowed straight away.
	t.test("allows a full burst", function()
		local state = makeGuard()
		local burst = Guard.Limits.Dodge.Burst
		for _ = 1, burst do
			expect.truthy(Guard.Take(state, "Dodge"))
		end
	end)

	-- The call after the burst is refused until time passes.
	t.test("refuses calls beyond the burst", function()
		local state = makeGuard()
		for _ = 1, Guard.Limits.Dodge.Burst do
			Guard.Take(state, "Dodge")
		end
		expect.falsy(Guard.Take(state, "Dodge"))
	end)

	-- Tokens refill at Rate per second.
	t.test("refills over time", function()
		local state, clock = makeGuard()
		for _ = 1, Guard.Limits.Dodge.Burst do
			Guard.Take(state, "Dodge")
		end
		clock.advance(1 / Guard.Limits.Dodge.Rate)
		expect.truthy(Guard.Take(state, "Dodge"))
	end)

	-- Waiting a long time never stores more than Burst tokens.
	t.test("never saves more than the burst", function()
		local state, clock = makeGuard()
		Guard.Take(state, "Queue")
		clock.advance(1000)
		local allowed = 0
		for _ = 1, Guard.Limits.Queue.Burst + 5 do
			if Guard.Take(state, "Queue") then
				allowed += 1
			end
		end
		expect.equal(allowed, Guard.Limits.Queue.Burst)
	end)

	-- Remotes without a configured limit are never blocked.
	t.test("unknown remotes are always allowed", function()
		local state = makeGuard()
		for _ = 1, 100 do
			expect.truthy(Guard.Take(state, "NotARealRemote"))
		end
	end)

	-- Each remote has its own bucket: spamming one doesn't block another.
	t.test("buckets are separate per remote", function()
		local state = makeGuard()
		for _ = 1, Guard.Limits.WatchAd.Burst do
			Guard.Take(state, "WatchAd")
		end
		expect.falsy(Guard.Take(state, "WatchAd"))
		expect.truthy(Guard.Take(state, "Attack"))
	end)
end

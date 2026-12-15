return function(t)
	local shared = game:GetService("ReplicatedStorage").Shared
	local Calendar = require(shared.Calendar)
	local expect = t.expect
	local window = { name = "Double Coins Weekend", startUtc = 1797613200, endUtc = 1797829200, mult = 2 }
	local schedule = { window }

	local rule = { name = window.name, everyNWeeks = 2, anchorUtc = window.startUtc, durationHours = 60, mult = 2 }

	t.test("recurring weekends include the start, exclude the end and skip alternate weeks", function()
		local first = window.startUtc
		local second = first + 2 * Calendar.WEEK
		local function check(now, start, factor)
			local events = Calendar.RecurringCoinEvents(now, rule)
			expect.equal(#events, 1)
			expect.equal(events[1].name, window.name)
			expect.equal(events[1].startUtc, start)
			expect.equal(events[1].endUtc, start + 60 * 3600)
			local _, mult = Calendar.CoinEvent(events, now)
			expect.equal(mult, factor)
		end
		check(first - 2 * Calendar.WEEK, first, 1)
		check(first - 1, first, 1)
		check(first, first, 2)
		check(window.endUtc - 1, first, 2)
		check(window.endUtc, second, 1)
		check(first + Calendar.WEEK, second, 1)
		check(second, second, 2)
	end)

	t.test("explicit dates win overlaps without accumulating recurring windows", function()
		local config = { CoinEvents = schedule, CoinEventRule = rule }
		local active = Calendar.CoinEvent(Calendar.CoinSchedule(config, window.startUtc), window.startUtc)
		expect.equal(active, window)
		expect.equal(#schedule, 1)
	end)

	t.test("coin weekend includes the start and excludes the end", function()
		local function check(now, expected, factor)
			local active, mult = Calendar.CoinEvent(schedule, now)
			expect.equal(active, expected)
			expect.equal(mult, factor)
		end
		check(window.startUtc - 1, nil, 1)
		check(window.startUtc, window, 2)
		check(window.endUtc - 1, window, 2)
		check(window.endUtc, nil, 1)
	end)

	t.test("invalid windows are skipped and first valid match wins", function()
		local other = { name = "Other", startUtc = 1, endUtc = window.endUtc, mult = 3 }
		local active, mult = Calendar.CoinEvent({ {}, window, other }, window.startUtc)
		expect.equal(active, window)
		expect.equal(mult, 2)
		local missing, default = Calendar.CoinEvent(nil, window.startUtc)
		expect.equal(missing, nil)
		expect.equal(default, 1)
	end)

	t.test("scheduled match coins supersede weekly coins without changing other payouts", function()
		local weekly = { { Weekly = { StartDay = 5, Days = 2 }, Coins = 1.5 } }
		local saturday = window.startUtc + 86400
		local bonus, label = Calendar.CoinBonus(weekly, schedule, saturday)
		expect.equal(bonus, 2)
		expect.equal(label, 2)
		local regular, noLabel = Calendar.CoinBonus(weekly, nil, saturday)
		expect.equal(regular, 1.5)
		expect.equal(noLabel, nil)
		expect.equal(Calendar.CoinBonus(weekly, nil, window.startUtc), 1)
	end)

	t.test("live window accepts JSON and falls back on malformed or deleted values", function()
		local config = require(shared.Config)
		local live = require(game:GetService("ServerScriptService").Server.LiveConfig)
		local saved = config.CoinEvents
		local savedRule = config.CoinEventRule
		local nextStart = window.startUtc + 2 * Calendar.WEEK
		local function nextMultiplier()
			local _, mult = Calendar.CoinEvent(Calendar.CoinSchedule(config, nextStart), nextStart)
			return mult
		end
		local ok, err = pcall(function()
			live.ApplyCoinEvent([[{"name":"Test","startUtc":1,"endUtc":10,"mult":3}]])
			expect.equal(config.CoinEvents[1].mult, 3)
			expect.equal(nextMultiplier(), 1)
			live.ApplyCoinEvent({ name = "Bad", startUtc = 10, endUtc = 1, mult = 2 })
			expect.equal(config.CoinEvents[1].startUtc, window.startUtc)
			expect.equal(nextMultiplier(), 2)
			live.ApplyCoinEvent({ name = "Test", startUtc = 1, endUtc = 10, mult = 3 })
			live.ApplyCoinEvent(nil)
			expect.equal(nextMultiplier(), 2)
			expect.equal(config.CoinEvents[1].endUtc, window.endUtc)
			expect.equal(config.CoinEvents[1].mult, 2)
		end)
		config.CoinEvents = saved
		config.CoinEventRule = savedRule
		if not ok then
			error(err, 0)
		end
	end)
end

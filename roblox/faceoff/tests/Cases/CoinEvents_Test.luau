return function(t)
	local shared = game:GetService("ReplicatedStorage").Shared
	local Calendar = require(shared.Calendar)
	local expect = t.expect
	local window = { name = "Double Coins Weekend", startUtc = 1797613200, endUtc = 1797829200, mult = 2 }
	local schedule = { window }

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
		local ok, err = pcall(function()
			live.ApplyCoinEvent([[{"name":"Test","startUtc":1,"endUtc":10,"mult":3}]])
			expect.equal(config.CoinEvents[1].mult, 3)
			live.ApplyCoinEvent({ name = "Bad", startUtc = 10, endUtc = 1, mult = 2 })
			expect.equal(config.CoinEvents[1].startUtc, window.startUtc)
			live.ApplyCoinEvent(nil)
			expect.equal(config.CoinEvents[1].endUtc, window.endUtc)
			expect.equal(config.CoinEvents[1].mult, 2)
		end)
		config.CoinEvents = saved
		if not ok then
			error(err, 0)
		end
	end)
end

-- Tests for ReplicatedStorage.Shared.Calendar (daily chest, forgiving streak, weekly reset).
return function(t)
	local Calendar = require(game:GetService("ReplicatedStorage").Shared.Calendar)
	local expect = t.expect
	local DAY = 86400
	-- 2026-11-30 00:00 UTC is a Monday.
	local MONDAY = 1795996800

	-- Monday really is the first day of a new week, and Sunday the last of the previous one.
	t.test("weeks start on Monday", function()
		expect.equal(Calendar.Week(MONDAY), Calendar.Week(MONDAY + 6 * DAY + DAY - 1))
		expect.equal(Calendar.Week(MONDAY - 1), Calendar.Week(MONDAY) - 1)
	end)

	-- Time until the weekly reset counts down to the next Monday.
	t.test("counts down to next Monday", function()
		expect.equal(Calendar.SecondsToNextWeek(MONDAY), 7 * DAY)
		expect.equal(Calendar.SecondsToNextWeek(MONDAY + 6 * DAY), DAY)
	end)

	-- The chest can be claimed once per calendar day.
	t.test("daily chest once per day", function()
		expect.falsy(Calendar.CanClaimDaily(MONDAY + 100, MONDAY + 5000))
		expect.truthy(Calendar.CanClaimDaily(MONDAY + 100, MONDAY + DAY))
		expect.truthy(Calendar.CanClaimDaily(0, MONDAY))
	end)

	-- First claim ever starts at day 1.
	t.test("first claim is day 1", function()
		expect.equal(Calendar.NextStreak(0, 0), 1)
	end)

	-- Claiming the next day continues the streak.
	t.test("next day continues", function()
		expect.equal(Calendar.NextStreak(MONDAY, 4), 5)
	end)

	-- A missed day pauses the streak instead of resetting it (forgiving).
	t.test("missed days pause instead of resetting", function()
		expect.equal(Calendar.NextStreak(MONDAY - 3 * DAY, 4), 5)
	end)
end

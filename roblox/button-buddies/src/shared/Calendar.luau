-- Day/week math for daily rewards and weekly challenges (UTC). Pure functions, unit tested.
local Calendar = {}

Calendar.DAY = 86400
Calendar.WEEK = 7 * 86400

-- Whole days since 1970-01-01 (UTC).
function Calendar.Day(t)
	return math.floor(t / Calendar.DAY)
end

-- Week number, with weeks starting on Monday (1970-01-01 was a Thursday, hence the +3 days).
function Calendar.Week(t)
	return math.floor((Calendar.Day(t) + 3) / 7)
end

-- Seconds until the next Monday 00:00 UTC (when weekly challenges change).
function Calendar.SecondsToNextWeek(t)
	local nextWeekStartDay = (Calendar.Week(t) + 1) * 7 - 3
	return nextWeekStartDay * Calendar.DAY - t
end

-- Can the daily chest be claimed at time `now` (once per calendar day)?
function Calendar.CanClaimDaily(lastDaily, now)
	return Calendar.Day(now) > Calendar.Day(lastDaily or 0)
end

-- The streak day you get by claiming. Forgiving: a missed day PAUSES the streak instead of
-- resetting it, so a kid who skips a weekend doesn't lose their progress.
function Calendar.NextStreak(lastDaily, streak)
	if (lastDaily or 0) <= 0 or (streak or 0) <= 0 then
		return 1
	end
	return streak + 1
end

return Calendar

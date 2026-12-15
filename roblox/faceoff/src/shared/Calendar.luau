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

-- Events (Config.Events): the one on at time t, and when it ends. Weekly events repeat every week
-- (Weekly = { StartDay = 0..6 with Monday = 0, Days = how long }); dated ones use Start/End (unix time).
-- Every end time is real: the countdown players see is the true one, never reset to fake urgency.
function Calendar.ActiveEvent(events, t)
	for _, event in events or {} do
		local from, to
		if event.Weekly then
			local weekStartDay = Calendar.Week(t) * 7 - 3
			from = (weekStartDay + event.Weekly.StartDay) * Calendar.DAY
			to = from + event.Weekly.Days * Calendar.DAY
		else
			from, to = event.Start, event.End
		end
		if from and to and t >= from and t < to then
			return event, to
		end
	end
	return nil, nil
end

-- First matching window wins. Callers supply server time so boundary tests need no clock.
function Calendar.ValidCoinEvent(event)
	local function integer(n)
		return type(n) == "number" and n >= 0 and n % 1 == 0
	end
	return type(event) == "table" and type(event.name) == "string" and event.name ~= ""
		and integer(event.startUtc) and integer(event.endUtc) and event.startUtc < event.endUtc
		and integer(event.mult) and event.mult > 1
end

-- The anchor is the first occurrence. In a gap, return the upcoming window.
function Calendar.RecurringCoinEvents(now, rule)
	local period = rule.everyNWeeks * Calendar.WEEK
	local duration = rule.durationHours * 3600
	local cycles = math.max(0, math.floor((now - rule.anchorUtc) / period))
	local start = rule.anchorUtc + cycles * period
	if now >= start + duration then
		start += period
	end
	return { { name = rule.name, startUtc = start, endUtc = start + duration, mult = rule.mult } }
end

-- Explicit windows take priority over the recurring weekend.
function Calendar.CoinSchedule(config, now)
	local events = config.CoinEvents or {}
	if not config.CoinEventRule then
		return events
	end
	local schedule = table.clone(events)
	table.insert(schedule, Calendar.RecurringCoinEvents(now, config.CoinEventRule)[1])
	return schedule
end

function Calendar.CoinEvent(events, now)
	for _, event in ipairs(events or {}) do
		if Calendar.ValidCoinEvent(event) and now >= event.startUtc and now < event.endUtc then
			return event, event.mult
		end
	end
	return nil, 1
end

-- Only match and raid payouts supply a schedule. It supersedes the weekly bonus.
function Calendar.CoinBonus(recurring, schedule, now)
	if schedule then
		local event, mult = Calendar.CoinEvent(schedule, now)
		if event then
			return mult, mult
		end
	end
	local regular = Calendar.ActiveEvent(recurring, now)
	return regular and regular.Coins or 1, nil
end

return Calendar

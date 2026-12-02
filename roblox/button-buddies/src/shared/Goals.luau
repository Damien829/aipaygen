-- "Always a next goal": the ONE goal to show right now (pure function of the state snapshot, tested).
local Config = require(script.Parent.Config)

local Goals = {}

function Goals.Pick(state)
	if not state then
		return nil
	end
	for _, list in { state.Quests or {}, state.Weekly or {} } do
		for _, q in list do
			if q.Progress >= q.Goal and not q.Claimed then
				return { Icon = "🎁", Text = "Quest done! Claim it in MENU › Quests", Progress = 1, Max = 1, Kind = "Claim" }
			end
		end
	end
	if not state.TrainingDone then
		return { Icon = "🎓", Text = "Finish Training Hill (30 seconds)", Progress = 0, Max = 1, Kind = "Training" }
	end
	if (state.Wins or 0) == 0 then
		return { Icon = "🏆", Text = "Climb to the top of Candy Tower", Progress = state.BestStage and state.BestStage.Candy or 0, Max = #Config.Towers.Candy.Stages, Kind = "FirstWin" }
	end
	local options = {}
	-- The next tower to unlock.
	for _, key in Config.TowerOrder do
		local t = Config.Towers[key]
		if (state.Wins or 0) < t.Wins then
			table.insert(options, { Icon = t.Icon, Text = "Unlock " .. t.Name, Progress = state.Wins or 0, Max = t.Wins, Kind = "Tower", Bias = 0.05 })
			break
		end
	end
	for _, q in state.Quests or {} do
		if not q.Claimed and q.Goal > 0 then
			table.insert(options, { Icon = "📜", Text = q.Text, Progress = q.Progress, Max = q.Goal, Kind = "Quest", Bias = 0.04 })
		end
	end
	if (state.XPNeed or 0) > 0 then
		table.insert(options, {
			Icon = "⭐",
			Text = "Level " .. ((state.Level or 1) + 1) .. " → ⭐ " .. Config.LevelReward((state.Level or 1) + 1) .. " Stars",
			Progress = state.XP or 0,
			Max = state.XPNeed,
			Kind = "Level",
			Bias = 0.02,
		})
	end
	if state.PlayPaid == false then
		table.insert(options, { Icon = "⏱️", Text = "Play 10 minutes today → ⭐ " .. Config.PlaytimeStars, Progress = state.PlayMinutes or 0, Max = 10, Kind = "Playtime", Bias = 0.01 })
	end
	local best, bestScore = nil, -1
	for _, o in options do
		local score = math.clamp(o.Progress / math.max(o.Max, 1), 0, 1) + o.Bias
		if score > bestScore then
			best, bestScore = o, score
		end
	end
	if best then
		best.Bias = nil
	end
	return best
end

return Goals

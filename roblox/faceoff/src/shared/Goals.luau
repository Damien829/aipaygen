-- "Always a next goal": picks the ONE goal to show a player right now (lobby card and results screen).
-- Pure function of the state the server already sends (state snapshot), so the client can show it
-- instantly and tests can check it. Honest: every goal is real progress the player can make by playing.
local Config = require(script.Parent.Config)

local Goals = {}

-- Short text for a Star Road (level) reward, e.g. "+100 coins", "Chrome paint", "title Mixer".
function Goals.RewardText(reward)
	if not reward then
		return "a reward"
	end
	if reward.Emote then
		for _, e in Config.Emotes do
			if e.Key == reward.Emote then
				return e.Icon .. " " .. e.Name .. " emote"
			end
		end
	end
	if reward.Trail and Config.Trails and Config.Trails[reward.Trail] then
		return "✨ " .. Config.Trails[reward.Trail].Name .. " trail"
	end
	if reward.Part and Config.Parts[reward.Part] then
		return Config.Parts[reward.Part].Icon .. " " .. Config.Parts[reward.Part].Name
	end
	if reward.Paint and Config.Paints[reward.Paint] then
		return "🎨 " .. Config.Paints[reward.Paint].Name .. " paint"
	end
	if reward.Title then
		return "🏷️ title \"" .. reward.Title .. "\""
	end
	if reward.Revive then
		return "💖 a Second Wind"
	end
	if reward.Coins then
		return "💰 " .. reward.Coins .. " coins"
	end
	return "a reward"
end

-- The cheapest coin fighter you don't have yet (nil if you own them all).
local function nextFighter(state)
	local best, bestKey = nil, nil
	for key, def in Config.Characters do
		if def.Unlock == "Coins" and def.Price and not (state.Characters and state.Characters[key]) then
			if not best or def.Price < best.Price or (def.Price == best.Price and key < bestKey) then
				best, bestKey = def, key
			end
		end
	end
	return best, bestKey
end

-- Returns { Icon, Text, Progress, Max, Kind } or nil. One goal only: big and readable beats a list.
function Goals.Pick(state)
	if not state then
		return nil
	end
	local matches = state.StarterMatches or 0
	if matches < 2 then
		local fighter = Config.Characters[Config.StarterFighter]
		return {
			Icon = fighter.Icon,
			Text = (matches == 0 and "Play 2 matches" or "1/2 matches") .. " → free fighter " .. fighter.Name,
			Progress = matches,
			Max = 2,
			Kind = "Starter",
		}
	end
	-- 1. Something is ready to claim right now.
	for _, list in { state.Quests or {}, state.Weekly or {} } do
		for _, q in list do
			if q.Progress >= q.Goal and not q.Claimed then
				return { Icon = "🎁", Text = "Quest done! Claim it in MENU › Quests", Progress = 1, Max = 1, Kind = "Claim" }
			end
		end
	end
	-- 2. Keep first win featured until an unpaid gift is at least 80% complete.
	local minutes, giftMinutes = state.PlayMinutes or 0, 10
	local giftPending = state.PlayPaid == false and minutes < giftMinutes
	if (state.Wins or 0) == 0 and not (giftPending and minutes / giftMinutes >= 0.8) then
		local gift = Config.FirstWinFighter and Config.Characters[Config.FirstWinFighter]
		return {
			Icon = "🏆",
			Text = "Win your first match" .. (gift and (" → free fighter " .. gift.Name) or ""),
			Progress = 0,
			Max = 1,
			Kind = "FirstWin",
		}
	end
	-- 3. Rank the gift alongside quests, levels and fighters by progress.
	local options = {}
	for _, q in state.Quests or {} do
		if not q.Claimed and q.Goal > 0 then
			table.insert(options, { Icon = "📜", Text = q.Text, Progress = q.Progress, Max = q.Goal, Kind = "Quest", Bias = 0.05 })
		end
	end
	local total = #Config.StarRoad
	if (state.StarTier or 0) < total and (state.StarNeed or 0) > 0 then
		local nextTier = state.StarTier + 1
		table.insert(options, {
			Icon = "⭐",
			Text = "Level " .. nextTier .. " → " .. Goals.RewardText(Config.StarRoad[nextTier]),
			Progress = state.StarXP,
			Max = state.StarNeed,
			Kind = "Level",
			Bias = 0.02,
		})
	end
	if giftPending then
		table.insert(options, {
			Icon = "⏱️",
			Text = "Play " .. giftMinutes .. " minutes today → 💰 " .. (Config.PlaytimeCoins or 100) .. " coins",
			Progress = minutes,
			Max = giftMinutes,
			Kind = "Playtime",
			Bias = 0.01,
		})
	end
	local fighter = nextFighter(state)
	if fighter then
		table.insert(options, {
			Icon = fighter.Icon or "🧑",
			Text = "Unlock " .. fighter.Name,
			Progress = math.min(state.Coins or 0, fighter.Price),
			Max = fighter.Price,
			Kind = "Fighter",
			Bias = 0,
		})
	end
	local best, bestScore = nil, -1
	for _, o in options do
		local score = math.clamp(o.Progress / o.Max, 0, 1) + o.Bias
		if score > bestScore then
			best, bestScore = o, score
		end
	end
	if best then
		best.Bias = nil
	end
	return best
end

-- The snapshot carries quest text, so resolve its stat from the same definitions.
local questActions = {
	Win = "Win %s matches", KO = "Get %s KOs", Play = "Play %s matches",
	Damage = "Deal %s%% damage", Special = "Use special %s",
	Story = "Clear story %s", Train = "Hit dummies %s%%",
}

function Goals.Compact(goal)
	if not goal then
		return ""
	end
	local fraction = math.floor(goal.Progress) .. "/" .. goal.Max
	if goal.Kind == "Starter" then
		return "Play " .. fraction .. " matches → " .. Config.Characters[Config.StarterFighter].Name
	elseif goal.Kind == "Claim" then
		return "Claim in Quests " .. fraction
	elseif goal.Kind == "FirstWin" then
		return "Win first match " .. fraction
	elseif goal.Kind == "Level" then
		return "Earn " .. fraction .. " Star XP"
	elseif goal.Kind == "Playtime" then
		return "Play " .. fraction .. " min today"
	elseif goal.Kind == "Quest" then
		for _, def in Config.QuestPool do
			if def.Text == goal.Text and questActions[def.Stat] then
				return string.format(questActions[def.Stat], fraction)
			end
		end
	end
	return goal.Text .. " " .. fraction
end

return Goals

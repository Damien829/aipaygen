-- Roblox AnalyticsService, the way live-ops teams instrument a game (Creator Hub > Analytics):
--   Economy:     every coin earned (Source) and spent (Sink), with the balance AFTER the change.
--   Onboarding:  a new player's first steps (join > first fight > first hit > finish > 2nd match > first win > first buy).
--   Tutorial:    the guided first fight, step by step (started > walked > hit 3 times > knocked it off), plus a
--                TutorialSkipped custom event with the step they skipped on.
--   MatchFlow:   every match from queue to results (where do players drop out?).
--   Custom:      MatchOutcome (mode/map/result), WeaponPickup, SuperUsed.
-- Server only. Calls from Studio playtests are dropped by Roblox, so this is silent until published.
-- Limits respected: 1 currency, 7 funnels (limit 10), 7 custom event names (limit 100), at most 3 custom fields each.
local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")

local DataService = require(script.Parent.DataService)

local Analytics = {}

local CF1 = Enum.AnalyticsCustomFieldKeys.CustomField01.Name
local CF2 = Enum.AnalyticsCustomFieldKeys.CustomField02.Name
local CF3 = Enum.AnalyticsCustomFieldKeys.CustomField03.Name

local function safe(fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok then
		warn("[Analytics]", err)
	end
end

-- Economy ------------------------------------------------------------------------------------------
-- `kind`: an Enum.AnalyticsEconomyTransactionType name (IAP, TimedReward, Shop, Gameplay, ...).
function Analytics.CoinsEarned(player, amount, balance, kind, sku)
	if amount <= 0 then
		return
	end
	safe(AnalyticsService.LogEconomyEvent, AnalyticsService, player, Enum.AnalyticsEconomyFlowType.Source, "Coins", amount, balance, kind, sku)
end

function Analytics.CoinsSpent(player, amount, balance, kind, sku)
	if amount <= 0 then
		return
	end
	safe(AnalyticsService.LogEconomyEvent, AnalyticsService, player, Enum.AnalyticsEconomyFlowType.Sink, "Coins", amount, balance, kind, sku)
end

-- Onboarding funnel (first time each step happens for a player) ------------------------------------
-- Steps 8-13 are the retention milestones (level 2/5/10, first unlock, party, next-day return).
-- (Renumbered on 2026-12-04 to add "Second match finished" while the game still had 0 visits, so no history
-- was split. From now on only APPEND new steps: the dashboard keeps history per step number.)
-- "Mode picked" is already in MatchFlow (step 1 carries "Mode - <mode>") and MatchOutcome.
Analytics.Steps = {
	Joined = 1,
	FirstFight = 2,
	FirstHit = 3,
	FirstMatchDone = 4,
	SecondMatchDone = 5,
	FirstWin = 6,
	FirstPurchase = 7,
	Level2 = 8,
	Level5 = 9,
	Level10 = 10,
	FirstUnlock = 11,
	PartyFormed = 12,
	CameBackNextDay = 13,
}
local STEP_NAMES = {
	"Joined",
	"First fight started",
	"First hit landed",
	"First match finished",
	"Second match finished",
	"First win",
	"First coin purchase",
	"Reached level 2",
	"Reached level 5",
	"Reached level 10",
	"First unlock - fighter skin or trail", -- (no commas or quotes: Roblox rejects them)
	"Joined a party",
	"Came back the next day",
}
Analytics.StepNames = STEP_NAMES
local onboarded = {} -- [player] = { [step] = true } (avoids resending the same step this session)

-- Each step is logged once per player EVER (saved in data.Onboarded), not once per visit, so a
-- returning player doesn't count as "Joined" or "First win" again. Players from before this was
-- saved may log a step one last time.
function Analytics.Onboarding(player, step)
	local done = onboarded[player]
	if not done then
		done = {}
		onboarded[player] = done
	end
	local data = DataService.Get(player)
	local saved = data and data.Onboarded
	local key = tostring(step)
	if done[step] or (saved and saved[key]) then
		return
	end
	done[step] = true
	if saved then
		saved[key] = true
	end
	safe(AnalyticsService.LogOnboardingFunnelStepEvent, AnalyticsService, player, step, STEP_NAMES[step])
end

-- Roblox credits skipped steps. Appending early events after legacy step 13 would
-- count loading as a next-day return. Use a separate one-time funnel and require
-- consecutive evidence, including a first-session win before the day-one return.
local FIRST_SESSION = {
	"Joined",
	"Loading done",
	"Tutorial started",
	"Tutorial complete",
	"Public queue joined",
	"Public match started",
	"Public match finished",
	"Public win",
	"Returned next UTC day",
}
Analytics.FirstSessionNames = FIRST_SESSION
local newPlayers = {}

function Analytics.FirstSession(player, step)
	local data = DataService.Get(player)
	if not data or not player.Parent or not FIRST_SESSION[step] then
		return
	end
	local saved = data.Onboarded
	if step == 1 and data.FirstSeen == 0 and not saved["1"] then
		newPlayers[player] = true
	end
	if (step ~= 9 and not newPlayers[player]) or (saved.FirstSession or 0) + 1 ~= step then
		return
	end
	saved.FirstSession = step
	safe(AnalyticsService.LogFunnelStepEvent, AnalyticsService, player, "FirstSession", nil, step, FIRST_SESSION[step])
end

-- MatchFlow funnel (each match is its own session) ---------------------------------------------------
local MATCH_STEPS = { "Queued", "Fight started", "First hit", "Match finished" }
local matchSession = {} -- [player] = { Id, Logged = {} }
local matchCounter = 0

function Analytics.MatchQueued(player, mode)
	matchCounter += 1
	matchSession[player] = { Id = player.UserId .. ":" .. matchCounter, Logged = {}, Mode = mode }
	Analytics.MatchStep(player, 1)
end

function Analytics.MatchStep(player, step)
	local s = matchSession[player]
	if not s or s.Logged[step] then
		return
	end
	s.Logged[step] = true
	local fields = step == 1 and { [CF1] = "Mode - " .. tostring(s.Mode) } or nil -- segments use the first step's fields
	safe(AnalyticsService.LogFunnelStepEvent, AnalyticsService, player, "MatchFlow", s.Id, step, MATCH_STEPS[step], fields)
end

-- Custom events ------------------------------------------------------------------------------------
function Analytics.MatchOutcome(player, mode, map, won, placement)
	if mode ~= "Private" then
		Analytics.FirstSession(player, 7)
		if won then
			Analytics.FirstSession(player, 8)
		end
	end
	Analytics.MatchStep(player, 4)
	matchSession[player] = nil
	safe(AnalyticsService.LogCustomEvent, AnalyticsService, player, "MatchOutcome", placement or 1, {
		[CF1] = "Mode - " .. tostring(mode),
		[CF2] = "Map - " .. tostring(map),
		[CF3] = "Outcome - " .. (won and "Win" or "Loss"),
	})
end

function Analytics.Share(player, kind, label)
	safe(AnalyticsService.LogCustomEvent, AnalyticsService, player, kind, 1, { [CF1] = "Label - " .. tostring(label) })
end

function Analytics.WeaponPickup(player, weapon)
	safe(AnalyticsService.LogCustomEvent, AnalyticsService, player, "WeaponPickup", 1, { [CF1] = "Weapon - " .. tostring(weapon) })
end

function Analytics.SuperUsed(player, move)
	safe(AnalyticsService.LogCustomEvent, AnalyticsService, player, "SuperUsed", 1, { [CF1] = "Move - " .. tostring(move) })
end

-- Extra funnels (Roblox allows 10 funnels and 100 custom event names) ------------------------------
-- PlayScreen (recurring, one per time you see a Play screen): 1 saw it, 2 clicked a play button.
-- Party (one-time per player): 1 opened the friends screen, 2 sent a party invite, 3 party formed,
--   4 played a match with the party.
-- Session (one per visit): 1 joined, 2 played 5 min, 3 10 min (Creator Rewards count 10+ min/day), 4 15 min.
local playView = {} -- [player] = { Id, Clicked }
local sessionId = {} -- [player] = id
local viewCounter = 0

function Analytics.PlayView(player, where)
	viewCounter += 1
	local id = player.UserId .. ":view" .. viewCounter
	playView[player] = { Id = id, Clicked = false }
	safe(AnalyticsService.LogFunnelStepEvent, AnalyticsService, player, "PlayScreen", id, 1, "Saw a Play screen", { [CF1] = "Where - " .. tostring(where) })
end

function Analytics.PlayClick(player, card)
	local v = playView[player]
	if v and not v.Clicked then
		v.Clicked = true
		safe(AnalyticsService.LogFunnelStepEvent, AnalyticsService, player, "PlayScreen", v.Id, 2, "Clicked a play button")
	end
	safe(AnalyticsService.LogCustomEvent, AnalyticsService, player, "PlayCardClick", 1, { [CF1] = "Card - " .. tostring(card) })
end

local PARTY_STEPS = { "Opened friends screen", "Sent party invite", "Party formed", "Played with party" }
function Analytics.PartyStep(player, step)
	safe(AnalyticsService.LogFunnelStepEvent, AnalyticsService, player, "Party", nil, step, PARTY_STEPS[step])
end

local SESSION_STEPS = { "Joined", "Played 5 minutes", "Played 10 minutes", "Played 15 minutes" }
function Analytics.SessionStep(player, step)
	local id = sessionId[player]
	if not id then
		id = player.UserId .. ":" .. os.time()
		sessionId[player] = id
	end
	safe(AnalyticsService.LogFunnelStepEvent, AnalyticsService, player, "Session", id, step, SESSION_STEPS[step])
end

-- Tutorial funnel (one-time per player): where do new players stop in the guided first fight?
-- Its own funnel (not onboarding steps) so a skip doesn't count as finishing the earlier steps.
local TUTORIAL_STEPS = { "Tutorial started", "Walked to the robot", "Hit the robot 3 times", "Knocked the robot off" }
function Analytics.TutorialStep(player, step)
	if TUTORIAL_STEPS[step] then
		safe(AnalyticsService.LogFunnelStepEvent, AnalyticsService, player, "Tutorial", nil, step, TUTORIAL_STEPS[step])
	end
end

-- Skipped the tutorial: the value is the step they were on (1 = skipped right away).
function Analytics.TutorialSkipped(player, step)
	safe(AnalyticsService.LogCustomEvent, AnalyticsService, player, "TutorialSkipped", step, { [CF1] = "Step - " .. tostring(step) })
end

Players.PlayerRemoving:Connect(function(player)
	newPlayers[player] = nil
	onboarded[player] = nil
	matchSession[player] = nil
	playView[player] = nil
	sessionId[player] = nil
end)

return Analytics

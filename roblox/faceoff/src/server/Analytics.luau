-- Roblox AnalyticsService, the way live-ops teams instrument a game (Creator Hub > Analytics):
--   Economy:     every coin earned (Source) and spent (Sink), with the balance AFTER the change.
--   Onboarding:  a new player's first steps (join > first fight > first hit > finish > 2nd match > first win > first buy).
--   Tutorial:    the guided first fight, step by step (started > walked > hit 3 times > knocked it off), plus a
--                TutorialSkipped custom event with the step they skipped on.
--   MatchFlow:   every match from queue to results (where do players drop out?).
--   Custom:      MatchOutcome (mode/map/result), WeaponPickup, SuperUsed.
-- Server only. Calls from Studio playtests are dropped by Roblox, so this is silent until published.
-- Limits respected: 1 currency, 6 funnels (limit 10), 7 custom event names (limit 100), at most 3 custom fields each.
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
-- Quick Build shifted dashboard steps after Joined by two. Keep the original save keys below.
Analytics.Steps = {
	Joined = 1,
	QuickBuildShown = 2,
	QuickBuildDone = 3,
	FirstFight = 4,
	FirstHit = 5,
	FirstMatchDone = 6,
	SecondMatchDone = 7,
	FirstWin = 8,
	FirstPurchase = 9,
	Level2 = 10,
	Level5 = 11,
	Level10 = 12,
	FirstUnlock = 13,
	PartyFormed = 14,
	CameBackNextDay = 15,
}
local STEP_NAMES = {
	"Joined",
	"QuickBuildShown",
	"QuickBuildDone",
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

-- Existing profiles store Joined as "1" and FirstFight through CameBackNextDay as "2" to "13".
function Analytics.ClaimStep(saved, step)
	local key
	if step == Analytics.Steps.QuickBuildShown or step == Analytics.Steps.QuickBuildDone then
		key = STEP_NAMES[step]
	elseif step >= Analytics.Steps.FirstFight and step <= Analytics.Steps.CameBackNextDay then
		key = tostring(step - 2)
	else
		key = tostring(step)
	end
	if saved[key] then return false end
	saved[key] = true
	return true
end

function Analytics.Onboarding(player, step)
	local done = onboarded[player]
	if not done then
		done = {}
		onboarded[player] = done
	end
	local data = DataService.Get(player)
	local saved = data and data.Onboarded
	if done[step] or (saved and not Analytics.ClaimStep(saved, step)) then
		return
	end
	done[step] = true
	safe(AnalyticsService.LogOnboardingFunnelStepEvent, AnalyticsService, player, step, STEP_NAMES[step])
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
	onboarded[player] = nil
	matchSession[player] = nil
	playView[player] = nil
	sessionId[player] = nil
end)

return Analytics

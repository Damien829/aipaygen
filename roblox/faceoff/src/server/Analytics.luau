-- Roblox AnalyticsService, the way live-ops teams instrument a game (Creator Hub > Analytics):
--   Economy:     every coin earned (Source) and spent (Sink), with the balance AFTER the change.
--   Onboarding:  a new player's first steps (join > first fight > first hit > finish > first win > first buy).
--   MatchFlow:   every match from queue to results (where do players drop out?).
--   Custom:      MatchOutcome (mode/map/result), WeaponPickup, SuperUsed.
-- Server only. Calls from Studio playtests are dropped by Roblox, so this is silent until published.
-- Limits respected: 1 currency, 1 extra funnel, 3 custom event names, at most 3 custom fields each.
local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")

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
-- Steps 7-12 are the retention milestones (level 2/5/10, first unlock, party, next-day return).
-- "Mode picked" is already in MatchFlow (step 1 carries "Mode - <mode>") and MatchOutcome.
Analytics.Steps = {
	Joined = 1,
	FirstFight = 2,
	FirstHit = 3,
	FirstMatchDone = 4,
	FirstWin = 5,
	FirstPurchase = 6,
	Level2 = 7,
	Level5 = 8,
	Level10 = 9,
	FirstUnlock = 10,
	PartyFormed = 11,
	CameBackNextDay = 12,
}
local STEP_NAMES = {
	"Joined",
	"First fight started",
	"First hit landed",
	"First match finished",
	"First win",
	"First coin purchase",
	"Reached level 2",
	"Reached level 5",
	"Reached level 10",
	"First unlock - fighter skin or trail", -- (no commas or quotes: Roblox rejects them)
	"Joined a party",
	"Came back the next day",
}
local onboarded = {} -- [player] = { [step] = true } (avoids resending the same step this session)

function Analytics.Onboarding(player, step)
	local done = onboarded[player]
	if not done then
		done = {}
		onboarded[player] = done
	end
	if done[step] then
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

function Analytics.WeaponPickup(player, weapon)
	safe(AnalyticsService.LogCustomEvent, AnalyticsService, player, "WeaponPickup", 1, { [CF1] = "Weapon - " .. tostring(weapon) })
end

function Analytics.SuperUsed(player, move)
	safe(AnalyticsService.LogCustomEvent, AnalyticsService, player, "SuperUsed", 1, { [CF1] = "Move - " .. tostring(move) })
end

Players.PlayerRemoving:Connect(function(player)
	onboarded[player] = nil
	matchSession[player] = nil
end)

return Analytics

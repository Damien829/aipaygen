-- Roblox AnalyticsService (Creator Hub > Analytics). Silent in Studio; fills in after publishing.
--   Economy: Stars earned (sources) and spent (sinks).
--   Onboarding: joined > training done > first checkpoint > first help > first win > first buy > level 5.
--   Session funnel: joined > 5 > 10 > 15 minutes (Creator Rewards count 10+ minutes a day).
--   Custom: TowerDone (tower / solo or duo / seconds), Pairing (party, pad or auto).
local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")

local Analytics = {}

local CF1 = Enum.AnalyticsCustomFieldKeys.CustomField01.Name
local CF2 = Enum.AnalyticsCustomFieldKeys.CustomField02.Name

local function safe(fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok then
		warn("[Analytics]", err)
	end
end

function Analytics.StarsEarned(player, amount, balance, kind, sku)
	if amount > 0 then
		safe(AnalyticsService.LogEconomyEvent, AnalyticsService, player, Enum.AnalyticsEconomyFlowType.Source, "Stars", amount, balance, kind, sku)
	end
end

function Analytics.StarsSpent(player, amount, balance, sku)
	if amount > 0 then
		safe(AnalyticsService.LogEconomyEvent, AnalyticsService, player, Enum.AnalyticsEconomyFlowType.Sink, "Stars", amount, balance, "Shop", sku)
	end
end

Analytics.Steps = { Joined = 1, TrainingDone = 2, FirstCheckpoint = 3, FirstHelp = 4, FirstWin = 5, FirstBuy = 6, Level5 = 7 }
local STEP_NAMES = { "Joined", "Finished training", "First checkpoint", "First help", "First win", "First shop buy", "Reached level 5" }
local onboarded = {}

function Analytics.Onboarding(player, step)
	local done = onboarded[player] or {}
	onboarded[player] = done
	if done[step] then
		return
	end
	done[step] = true
	safe(AnalyticsService.LogOnboardingFunnelStepEvent, AnalyticsService, player, step, STEP_NAMES[step])
end

local SESSION_STEPS = { "Joined", "Played 5 minutes", "Played 10 minutes", "Played 15 minutes" }
local sessionId = {}
function Analytics.SessionStep(player, step)
	local id = sessionId[player] or (player.UserId .. ":" .. os.time())
	sessionId[player] = id
	safe(AnalyticsService.LogFunnelStepEvent, AnalyticsService, player, "Session", id, step, SESSION_STEPS[step])
end

function Analytics.TowerDone(player, tower, duo, seconds)
	safe(AnalyticsService.LogCustomEvent, AnalyticsService, player, "TowerDone", math.floor(seconds), {
		[CF1] = "Tower - " .. tostring(tower),
		[CF2] = duo and "Team - Duo" or "Team - Solo",
	})
end

function Analytics.Pairing(player, how)
	safe(AnalyticsService.LogCustomEvent, AnalyticsService, player, "Pairing", 1, { [CF1] = "How - " .. tostring(how) })
end

Players.PlayerRemoving:Connect(function(player)
	onboarded[player] = nil
	sessionId[player] = nil
end)

return Analytics

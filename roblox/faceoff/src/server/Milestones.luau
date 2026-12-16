-- Only the first visit can record gameplay. Enrollment survives for the next-day check.
local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local DataService = require(script.Parent.DataService)

local Milestones = {}
local firstVisit = {}
local queueInviteLogged = {}

function Milestones.Enroll(player, data)
	data.FirstSession.Enrolled = true
	firstVisit[player] = true
end

Players.PlayerRemoving:Connect(function(player)
	firstVisit[player] = nil
	queueInviteLogged[player] = nil
end)

-- Session only, including returning players. A failed log can retry on the next tap.
function Milestones.QueueInviteTap(player)
	if not player.Parent or queueInviteLogged[player] then
		return
	end
	local ok, err = pcall(AnalyticsService.LogCustomEvent, AnalyticsService, player, "QueueInviteTap", 1)
	if ok then
		queueInviteLogged[player] = true
	else
		warn("[Milestones]", err)
	end
end

function Milestones.Record(player, name, taps)
	if not player.Parent or (name ~= "ReturnNextDay" and not firstVisit[player]) then
		return
	end
	local data = DataService.Get(player)
	local flags = data and data.FirstSession
	if not flags or not flags.Enrolled or flags[name] then
		return
	end
	-- Claim before logging so overlapping callbacks cannot submit twice.
	flags[name] = true
	local fields = taps and { [Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = taps } or nil
	local ok, err = pcall(AnalyticsService.LogCustomEvent, AnalyticsService, player, name, 1, fields)
	if not ok then
		warn("[Milestones]", err)
	end
end

function Milestones.QuickBuildShown(player, data, analytics)
	local flags = data and data.FirstSession
	if not player:GetAttribute("QuickBuildEligible") or not flags or not flags.Enrolled or flags.QuickBuildShown then
		return
	end
	analytics = analytics or AnalyticsService
	local ok, err = pcall(analytics.LogCustomEvent, analytics, player, "QuickBuildShown", 1)
	if ok then
		flags.QuickBuildShown = true
	else
		warn("[Milestones]", err)
	end
end
function Milestones.CoinEvent(player, data, event)
	local key = event.name .. ":" .. event.startUtc
	if data.CoinEventsSeen[key] then
		return
	end
	local ok, err = pcall(AnalyticsService.LogCustomEvent, AnalyticsService, player, "CoinEventActive", 1)
	if ok then
		data.CoinEventsSeen[key] = true -- only after success, so a failed call retries on the next push
	else
		warn("[Milestones]", err)
	end
end

function Milestones.Result(player, won)
	Milestones.Record(player, "FirstMatchEnd")
	if won then
		Milestones.Record(player, "FirstWin")
	end
end

return Milestones

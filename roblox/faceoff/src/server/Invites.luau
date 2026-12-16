-- Invite rewards: when a friend who is NEW to SMASH joins from your invite, you both get coins.
-- Our invite button sets LaunchData.inv. Roblox also supplies a native referrer for other invites.
-- Honest and earnable only: the inviter must be in the same server when the friend arrives (invites join
-- your server), each friend counts once, and there is a cap. No chat, no text input, nothing tradeable.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local DataService = require(script.Parent.DataService)
local Presence = require(script.Parent.Presence)
local Profile = require(script.Parent.Profile)

local Invites = {}

function Invites.ParseInviter(launchData, selfId, referredByPlayerId)
	local id = referredByPlayerId
	if type(launchData) == "string" and #launchData > 0 and #launchData <= 200 then
		local ok, decoded = pcall(HttpService.JSONDecode, HttpService, launchData)
		if ok and type(decoded) == "table" and decoded.inv ~= nil then
			-- An explicit inv takes precedence, even if it fails validation.
			id = tonumber(decoded.inv)
		end
	end
	if type(id) ~= "number" or id <= 0 or id > 9007199254740991 or id % 1 ~= 0 or id == selfId then
		return nil
	end
	return id
end

local function count(t)
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end

-- Call once per join, after the player's data loaded. isNew = this is their first visit ever.
function Invites.OnJoin(player, isNew)
	if not isNew then
		return
	end
	local okJoin, joinData = pcall(player.GetJoinData, player)
	if not okJoin or type(joinData) ~= "table" then
		return
	end
	local inviterId = Invites.ParseInviter(joinData.LaunchData, player.UserId, joinData.ReferredByPlayerId)
	if not inviterId then
		return
	end
	Profile.AddCoins(player, Config.InviteWelcomeCoins)
	task.defer(function()
		local scheduled = os.clock()
		if not DataService.Save(player) then
			return
		end
		local ready = Presence.Wait(player)
		if not ready then
			return
		end
		task.wait(math.max(0, math.max(scheduled, ready) + 14 - os.clock()))
		local deadline = os.clock() + 120
		while player.Parent and Profile.GetActivity(player) do
			if os.clock() >= deadline then
				return
			end
			task.wait(2)
		end
		if player.Parent and os.clock() <= deadline then
			Profile.Celebrate(player, "A FRIEND INVITED YOU!", "+" .. Config.InviteWelcomeCoins .. " coins to start. Have fun!", "🎁")
		end
	end)
	local inviter = Players:GetPlayerByUserId(inviterId)
	local data = inviter and DataService.Get(inviter)
	if not data then
		return -- the inviter left before their friend arrived
	end
	data.InvitedFriends = type(data.InvitedFriends) == "table" and data.InvitedFriends or {}
	local key = tostring(player.UserId)
	if data.InvitedFriends[key] or count(data.InvitedFriends) >= Config.InviteRewardCap then
		return
	end
	data.InvitedFriends[key] = true
	Profile.AddCoins(inviter, Config.InviteRewardCoins)
	task.defer(function()
		if DataService.Save(inviter) and inviter.Parent then
			Profile.Celebrate(inviter, "YOUR FRIEND JOINED!", player.DisplayName .. " came from your invite.\n+" .. Config.InviteRewardCoins .. " coins!", "📨")
		end
	end)
end

return Invites

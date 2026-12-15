-- Invite rewards: when a friend who is NEW to SMASH joins from your invite, you both get coins.
-- The invite carries LaunchData {"inv": <inviter UserId>} (set by the client's INVITE FRIENDS button).
-- Honest and earnable only: the inviter must be in the same server when the friend arrives (invites join
-- your server), each friend counts once, and there is a cap. No chat, no text input, nothing tradeable.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local DataService = require(script.Parent.DataService)
local Profile = require(script.Parent.Profile)

local Invites = {}

-- Pure: the inviter's UserId from an invite's LaunchData, or nil (bad data, or yourself).
function Invites.ParseInviter(launchData, selfId)
	if type(launchData) ~= "string" or #launchData == 0 or #launchData > 200 then
		return nil
	end
	local ok, decoded = pcall(HttpService.JSONDecode, HttpService, launchData)
	if not ok or type(decoded) ~= "table" then
		return nil
	end
	local id = tonumber(decoded.inv)
	if not id or id <= 0 or id ~= math.floor(id) or id == selfId then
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
	local inviterId = okJoin and type(joinData) == "table" and Invites.ParseInviter(joinData.LaunchData, player.UserId)
	if not inviterId then
		return
	end
	Profile.AddCoins(player, Config.InviteWelcomeCoins)
	task.delay(14, function() -- after the loading screen
		-- Only defer the notification. The coins were already granted on join.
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
	Profile.Celebrate(inviter, "YOUR FRIEND JOINED!", player.DisplayName .. " came from your invite.\n+" .. Config.InviteRewardCoins .. " coins!", "📨")
end

return Invites

-- Buddies: parties (invite anyone in this server), the lobby pairing pad ("stand together to team up")
-- and auto-pairing (a solo player entering a tower gets paired with another solo player there).
-- Kid-safe: invites respect each player's chat settings (CanUsersChatAsync), are rate limited, and a
-- blocked player's invites never reach you. No custom text anywhere.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Analytics = require(script.Parent.Analytics)
local Profile = require(script.Parent.Profile)

local Teams = {}

local teamOf = {} -- [Player] = team { Members = { Player } }
local invites = {} -- [target] = { From, At }
local sentLog = {} -- [sender] = { times }
local blocked = {} -- [Player] = { [userId] = true }
local INVITE_SECONDS = 20

local function send(team)
	local names = {}
	for _, m in team.Members do
		table.insert(names, m.DisplayName)
	end
	for _, m in team.Members do
		if m.Parent then
			Remotes.Notify:FireClient(m, { Type = "Team", Members = names })
		end
	end
end

function Teams.Leave(player)
	local team = teamOf[player]
	if not team then
		return
	end
	teamOf[player] = nil
	local i = table.find(team.Members, player)
	if i then
		table.remove(team.Members, i)
	end
	if player.Parent then
		Remotes.Notify:FireClient(player, { Type = "Team", Members = {} })
	end
	if #team.Members == 1 then
		local last = team.Members[1]
		teamOf[last] = nil
		if last.Parent then
			Remotes.Notify:FireClient(last, { Type = "Team", Members = {} })
		end
	elseif #team.Members > 1 then
		send(team)
	end
end

-- Puts b into a's team (making one if needed). Returns true if it worked.
function Teams.Join(a, b, how)
	if a == b then
		return false
	end
	local team = teamOf[a]
	if team and teamOf[b] == team then
		return true
	end
	if not team then
		team = { Members = { a } }
		teamOf[a] = team
	end
	if #team.Members >= Config.PartyMax then
		Profile.Toast(b, "That team is full.")
		return false
	end
	Teams.Leave(b)
	table.insert(team.Members, b)
	teamOf[b] = team
	send(team)
	for _, m in team.Members do
		Profile.Toast(m, "👥 " .. a.DisplayName .. " and " .. b.DisplayName .. " are buddies! Help each other up.", Color3.fromRGB(120, 255, 170))
		Analytics.Pairing(m, how)
	end
	return true
end

function Teams.BuddiesOf(player)
	local team = teamOf[player]
	local list = {}
	if team then
		for _, m in team.Members do
			if m ~= player then
				table.insert(list, m)
			end
		end
	end
	return list
end

function Teams.IsLeader(player)
	local team = teamOf[player]
	return team ~= nil and team.Members[1] == player
end

local function canChat(a, b)
	local ok, allowed = pcall(TextChatService.CanUsersChatAsync, TextChatService, a.UserId, b.UserId)
	return not ok or allowed -- if the check itself fails, don't punish the kids for it
end

function Teams.Init(Tower)
	Remotes.Party.OnServerEvent:Connect(function(player, action, userId)
		if type(action) ~= "string" then
			return
		end
		if action == "Leave" then
			Teams.Leave(player)
			return
		end
		local other = type(userId) == "number" and Players:GetPlayerByUserId(userId)
		if not other or other == player then
			return
		end
		if action == "Invite" then
			local log = sentLog[player] or {}
			sentLog[player] = log
			while log[1] and os.clock() - log[1] > 60 do
				table.remove(log, 1)
			end
			if #log >= 6 then
				Profile.Toast(player, "That's a lot of invites! Try again in a minute.")
				return
			end
			if invites[other] and os.clock() - invites[other].At < INVITE_SECONDS then
				Profile.Toast(player, other.DisplayName .. " just got an invite. Try again soon!")
				return
			end
			if not canChat(player, other) then
				Profile.Toast(player, "You can't invite " .. other.DisplayName .. " because of their settings.")
				return
			end
			table.insert(log, os.clock())
			Profile.Toast(player, "Invite sent to " .. other.DisplayName .. "!")
			if blocked[other] and blocked[other][player.UserId] then
				return -- blocked: nothing reaches them
			end
			invites[other] = { From = player, At = os.clock() }
			Remotes.Notify:FireClient(other, { Type = "Invite", FromName = player.DisplayName, FromId = player.UserId, Seconds = INVITE_SECONDS })
		elseif action == "Accept" or action == "Decline" then
			local inv = invites[player]
			if not inv or inv.From ~= other or os.clock() - inv.At > INVITE_SECONDS then
				return
			end
			invites[player] = nil
			if action == "Accept" then
				Teams.Join(other, player, "Party")
			else
				Profile.Toast(other, player.DisplayName .. " said no thanks this time.")
			end
		end
	end)
	Remotes.Block.OnServerEvent:Connect(function(player, action, value)
		local list = blocked[player] or {}
		blocked[player] = list
		if action == "Add" and type(value) == "number" then
			list[value] = true
		elseif action == "Sync" and type(value) == "table" then
			for i, id in value do
				if i > 500 then
					break
				end
				if type(id) == "number" then
					list[id] = true
				end
			end
		end
	end)
	Tower.GetBuddies = Teams.BuddiesOf
	Players.PlayerRemoving:Connect(function(player)
		Teams.Leave(player)
		invites[player] = nil
		sentLog[player] = nil
		blocked[player] = nil
	end)
end

-- Auto-pair: a solo player who just entered a tower is paired with another solo player in it.
function Teams.AutoPair(player, towerKey, runs)
	if teamOf[player] then
		return
	end
	for other, run in runs do
		if other ~= player and run.Tower == towerKey and not teamOf[other] and not run.Finished and other.Parent then
			if canChat(player, other) and not (blocked[player] and blocked[player][other.UserId]) and not (blocked[other] and blocked[other][player.UserId]) then
				Teams.Join(other, player, "Auto")
				return
			end
		end
	end
end

return Teams

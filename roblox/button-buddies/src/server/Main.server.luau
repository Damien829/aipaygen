-- Button Buddies server: loads profiles, builds the lobby and towers, and wires every remote.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local TowerSpec = require(ReplicatedStorage.Shared.TowerSpec)
local Analytics = require(script.Parent.Analytics)
local DataService = require(script.Parent.DataService)
local Guard = require(script.Parent.Guard)
local Leaderboards = require(script.Parent.Leaderboards)
local Lobby = require(script.Parent.Lobby)
local Monetization = require(script.Parent.Monetization)
local Profile = require(script.Parent.Profile)
local Teams = require(script.Parent.Teams)
local Tower = require(script.Parent.Tower)

Players.CharacterAutoLoads = true
Monetization.Init()
Tower.Build()
Teams.Init(Tower)

local function lobbyCFrame()
	local p = Config.Lobby.Spawn + Vector3.new(math.random(-6, 6), 0, math.random(-4, 4))
	return CFrame.lookAt(p, Vector3.new(0, p.Y, 0))
end

function Tower.SendHome(player)
	Tower.LeaveRun(player)
	local character = player.Character
	if character then
		character:PivotTo(lobbyCFrame())
	end
end

-- Travel: the team leader brings the buddies who are free (in the lobby) along.
local function travel(player, key)
	if key == "Lobby" then
		Tower.SendHome(player)
		return
	end
	if not Tower.Travel(player, key) then
		return
	end
	if Teams.IsLeader(player) then
		for _, buddy in Teams.BuddiesOf(player) do
			if not Tower.Runs[buddy] then
				Tower.Travel(buddy, key)
				Profile.Toast(buddy, "👥 Following " .. player.DisplayName .. " to " .. Config.Towers[key].Name .. "!")
			end
		end
	end
	Teams.AutoPair(player, key, Tower.Runs)
end

Tower.OnDuoFinish = function(key, player, buddy, seconds)
	if not Config.Towers[key].Training then
		Leaderboards.SubmitDuo(key, player, buddy, seconds)
	end
end

Lobby.Init({
	Travel = travel,
	InRun = function(player)
		return Tower.Runs[player] ~= nil
	end,
	Pair = function(a, b)
		Teams.Join(a, b, "Pad")
	end,
})

-- Players -------------------------------------------------------------------------------------------------
local function onCharacter(player, character)
	if not Tower.OnCharacter(player, character) then
		task.wait()
		if character.Parent then
			character:PivotTo(lobbyCFrame())
		end
	end
	character:WaitForChild("HumanoidRootPart", 5)
	Profile.Dress(player)
end

local function onPlayer(player)
	local data = DataService.Load(player)
	if not data then
		player:Kick("Your progress couldn't load. Please rejoin in a moment!")
		return
	end
	Analytics.Onboarding(player, Analytics.Steps.Joined)
	Analytics.SessionStep(player, 1)
	Profile.SetupPlayer(player)
	task.spawn(Profile.LoadPasses, player)
	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end
	Profile.Push(player)
	-- First visit: straight to the 30-second Training Hill (skippable).
	if not data.TrainingDone then
		task.delay(4, function()
			if player.Parent and not Tower.Runs[player] then
				travel(player, "Training")
			end
		end)
	end
	-- Play time: once a minute (10-minute gift, session funnel).
	task.spawn(function()
		local minutes = 0
		while player.Parent do
			task.wait(60)
			if not player.Parent then
				break
			end
			minutes += 1
			Profile.TickPlaytime(player, minutes)
			if minutes % 2 == 0 then
				DataService.Save(player)
			end
		end
	end)
end

Players.PlayerAdded:Connect(onPlayer)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayer, player)
end

Players.PlayerRemoving:Connect(function(player)
	local data = DataService.Get(player)
	if data then
		Leaderboards.SubmitStars(player, data.Stars)
	end
	DataService.Release(player)
end)

game:BindToClose(function()
	for _, player in Players:GetPlayers() do
		task.spawn(DataService.Release, player)
	end
	task.wait(3)
end)

-- Remotes --------------------------------------------------------------------------------------------------
local function guarded(fn)
	return function(player, ...)
		if not Guard.Allow(player, "Shop") then
			return false
		end
		return fn(player, ...)
	end
end
Remotes.Buy.OnServerInvoke = guarded(Profile.Buy)
Remotes.Equip.OnServerInvoke = guarded(Profile.Equip)
Remotes.ClaimDaily.OnServerInvoke = guarded(Profile.ClaimDaily)
Remotes.ClaimQuest.OnServerInvoke = guarded(Profile.ClaimQuest)
Remotes.ClaimWeekly.OnServerInvoke = guarded(Profile.ClaimWeekly)

Remotes.RequestState.OnServerEvent:Connect(function(player, what)
	if not Guard.Allow(player, "RequestState") then
		return
	end
	if what == "SkipTraining" then
		local data = DataService.Get(player)
		if data and not data.TrainingDone then
			data.TrainingDone = true
			if Tower.Runs[player] and Tower.Runs[player].Tower == "Training" then
				Tower.SendHome(player)
			end
		end
	end
	Profile.Push(player)
end)

Remotes.Travel.OnServerEvent:Connect(function(player, key)
	if Guard.Allow(player, "Travel") and (key == "Lobby" or (type(key) == "string" and Config.Towers[key])) then
		travel(player, key)
	end
end)

Remotes.Emote.OnServerEvent:Connect(function(player, key)
	if not Guard.Allow(player, "Emote") then
		return
	end
	for _, e in Config.Emotes do
		if e.Key == key and player.Character then
			Remotes.Notify:FireAllClients({ Type = "Emote", Model = player.Character, Anim = e.Anim })
			Profile.Quest(player, "Emote", 1)
		end
	end
end)

-- Quick chat: only the preset phrases (no typing), shown as a bubble over your head.
Remotes.Chat.OnServerEvent:Connect(function(player, index)
	if not Guard.Allow(player, "Chat") or type(index) ~= "number" then
		return
	end
	local phrase = Config.QuickChat[math.floor(index)]
	if phrase and player.Character then
		Remotes.Notify:FireAllClients({ Type = "Bubble", Model = player.Character, Text = phrase })
	end
end)

-- Leaderboard wall: refresh every minute.
task.spawn(function()
	while true do
		local ok, rows = pcall(Leaderboards.Fetch)
		if ok and rows then
			Lobby.SetBoard(rows)
		end
		task.wait(60)
	end
end)

-- Keep TowerSpec referenced for anyone reading this file: towers are laid out by shared/TowerSpec.luau.
local _ = TowerSpec

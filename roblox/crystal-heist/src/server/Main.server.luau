local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = require(ReplicatedStorage.Shared.Remotes) -- creates the remotes first
local DataService = require(script.Parent.DataService)
local Economy = require(script.Parent.Economy)
local World = require(script.Parent.World)
local Plots = require(script.Parent.Plots)
local Heist = require(script.Parent.Heist)
local Combat = require(script.Parent.Combat)
local Cosmetics = require(script.Parent.Cosmetics)
local Market = require(script.Parent.Market)
local Events = require(script.Parent.Events)
local Monetization = require(script.Parent.Monetization)
local Plaza = require(script.Parent.Plaza)
local MapFeatures = require(script.Parent.MapFeatures)
local Quests = require(script.Parent.Quests)

Economy.Start()
Monetization.Init()
local plots = World.Build()
Plots.Init(plots)
Heist.Init()
Market.Init()
Events.Init()
Cosmetics.Init()
MapFeatures.Init(plots)
Remotes.ClaimQuest.OnServerInvoke = Quests.Claim
Economy.GetQuests = Quests.State -- lets the state sync include quests (Economy can't require Quests)
Plaza.Build({
	Rebirth = function(player)
		if Economy.Rebirth(player) then
			Plots.Refresh(player)
		end
	end,
	Daily = function(player)
		if not Economy.ClaimDaily(player) then
			Economy.Toast(player, "You already claimed today's reward. Come back tomorrow!")
		end
	end,
})

Remotes.Style.OnServerInvoke = Cosmetics.Handle

Remotes.BuyPad.OnServerInvoke = function(player)
	local ok = Economy.BuyPad(player)
	if ok then
		Plots.Refresh(player)
	end
	return ok
end
Remotes.Rebirth.OnServerInvoke = function(player)
	local ok = Economy.Rebirth(player)
	if ok then
		Plots.Refresh(player)
	end
	return ok
end
Remotes.ClaimDaily.OnServerInvoke = Economy.ClaimDaily
Remotes.Lock.OnServerEvent:Connect(function(player)
	Plots.Lock(player, false)
end)
-- The client asks for its state once its UI is ready (the join-time push can arrive too early).
Remotes.RequestState.OnServerEvent:Connect(function(player)
	Economy.Push(player)
end)

local function onCharacter(player)
	task.delay(0.2, function() -- let Roblox finish placing the character first
		Combat.GiveBat(player)
		Cosmetics.ApplyCharacter(player) -- trail + name tag
		Plots.SendHome(player)
	end)
end

local function onPlayerAdded(player)
	Heist.SetupPlayer(player)
	local data = DataService.Load(player)
	if not data then
		player:Kick("Could not load your data. Please rejoin in a minute.")
		return
	end
	if not player.Parent then
		DataService.Release(player) -- left while loading
		return
	end
	Economy.SetupPlayer(player)
	Economy.LoadPasses(player) -- yields (one web call per pass)
	if not player.Parent then
		-- Left while passes loaded: PlayerRemoving already ran, so clean up here.
		DataService.Release(player)
		Economy.ClearPlayer(player)
		return
	end
	if not Plots.Assign(player) then
		DataService.Release(player)
		Economy.ClearPlayer(player)
		player:Kick("This server is full. Please join another one!")
		return
	end
	Plots.Refresh(player) -- again, now that passes are known (+pads)
	Cosmetics.Validate(player)
	Cosmetics.ApplyTheme(player)
	task.spawn(Economy.TrackFriends, player)

	player.CharacterAdded:Connect(function()
		onCharacter(player)
	end)
	if player.Character then
		onCharacter(player)
	end

	task.delay(90, function()
		local d = DataService.Get(player)
		if player.Parent and d and not d.StarterBought then
			Economy.Offer(player, "StarterPack", "New here? The Starter Pack gives 5K cash and a Ruby crystal!")
		end
	end)
	-- Players who stay 8 minutes are enjoying it: show the best long-term value once.
	task.delay(480, function()
		if player.Parent then
			Economy.OfferPass(player, "VIP", "Enjoying the heist? VIP: x1.25 income, double daily rewards, a gold name and VIP styles.")
		end
	end)
end

local function onPlayerRemoving(player)
	Heist.ClearPlayer(player)
	Combat.ClearPlayer(player)
	Market.ClearPlayer(player)
	MapFeatures.ClearPlayer(player)
	Plots.Release(player)
	DataService.Release(player)
	Economy.ClearPlayer(player)
end

Players.PlayerAdded:Connect(function(player)
	task.spawn(onPlayerAdded, player)
end)
Players.PlayerRemoving:Connect(onPlayerRemoving)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

-- Autosave every minute.
task.spawn(function()
	while true do
		task.wait(60)
		for _, player in Players:GetPlayers() do
			task.spawn(DataService.Save, player)
		end
	end
end)

game:BindToClose(function()
	local pending = 0
	for _, player in Players:GetPlayers() do
		pending += 1
		task.spawn(function()
			DataService.Save(player, true)
			pending -= 1
		end)
	end
	local deadline = os.clock() + 25
	while pending > 0 and os.clock() < deadline do
		task.wait()
	end
	if RunService:IsStudio() then
		task.wait(0.5)
	end
end)

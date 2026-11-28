-- Server-wide events every few minutes: Meteor Shower, Golden Hour, Lucky Market.
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Heist = require(script.Parent.Heist)
local Market = require(script.Parent.Market)
local Visuals = require(script.Parent.Visuals)
local World = require(script.Parent.World)

local Events = {}

local rng = Random.new()
local ORDER = { "MeteorShower", "GoldenHour", "LuckyMarket" }

local function banner(key)
	local info = Config.Events[key]
	Remotes.Notify:FireAllClients({ Type = "Banner", Title = info.Name, Text = info.Desc, Duration = info.Duration })
end

local function dropMeteor()
	local area = World.MeteorArea
	local angle = rng:NextNumber(0, math.pi * 2)
	local distance = math.sqrt(rng:NextNumber()) * area.Radius
	local landing = area.Center + Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance)

	local rarity = Config.RollWeighted(rng, Config.MeteorRarities)
	local typeId = Market.RandomOfRarity(rarity)
	local mutation = Market.RollMutation(2)
	local color = Config.Crystals[typeId].Color

	local rock = Visuals.Part({
		Name = "Meteor",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(5, 5, 5),
		Position = landing + Vector3.new(rng:NextNumber(-30, 30), 160, rng:NextNumber(-30, 30)),
		Color = color,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		Parent = World.Dynamic,
	})
	local fire = Instance.new("Fire")
	fire.Size = 10
	fire.Heat = 15
	fire.Color = color
	fire.Parent = rock
	local fall = TweenService:Create(rock, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = landing + Vector3.new(0, 2, 0) })
	fall:Play()
	fall.Completed:Wait()
	rock:Destroy()

	-- Impact flash.
	local flash = Visuals.Part({
		Name = "Impact",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(2, 2, 2),
		Position = landing,
		Color = color,
		Material = Enum.Material.Neon,
		Transparency = 0.2,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Parent = World.Dynamic,
	})
	TweenService:Create(flash, TweenInfo.new(0.5), { Size = Vector3.new(18, 18, 18), Transparency = 1 }):Play()
	Debris:AddItem(flash, 0.6)
	Remotes.Notify:FireAllClients({ Type = "Meteor", Position = landing })

	Heist.SpawnFree(typeId, mutation, landing, Config.Events.MeteorShower.Duration)
end

local function run(key)
	local info = Config.Events[key]
	banner(key)
	if key == "MeteorShower" then
		for _ = 1, info.Meteors do
			task.spawn(dropMeteor)
			task.wait(rng:NextNumber(1.5, 4))
		end
	elseif key == "GoldenHour" then
		Market.ForceGold = true
		task.wait(info.Duration)
		Market.ForceGold = false
	elseif key == "LuckyMarket" then
		Market.Luck = info.Luck
		task.wait(info.Duration)
		Market.Luck = 1
	end
end

function Events.Init()
	task.spawn(function()
		task.wait(120) -- first event two minutes after the server starts
		local last
		while true do
			local key
			repeat
				key = ORDER[rng:NextInteger(1, #ORDER)]
			until key ~= last
			last = key
			local ok, err = pcall(run, key)
			if not ok then
				warn("[Events]", key, err)
			end
			task.wait(Config.EventInterval)
		end
	end)
end

return Events

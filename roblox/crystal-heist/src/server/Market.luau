-- The Crystal Market: random crystals ride a belt through the hub. First to buy one gets it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)
local Economy = require(script.Parent.Economy)
local Plots = require(script.Parent.Plots)
local Visuals = require(script.Parent.Visuals)
local World = require(script.Parent.World)

local Market = {}

local rng = Random.new()
local items = {} -- array of { Part, Born, T, M, Sold }
local folder

-- Event modifiers (set by Events).
Market.Luck = 1 -- multiplies the weight of Rare and better
Market.ForceGold = false

function Market.RollRarity(luck)
	local list = {}
	for i, rarity in Config.RarityOrder do
		local weight = Config.Rarities[rarity].Weight
		if i >= 3 then
			weight *= luck or 1
		end
		table.insert(list, { rarity, weight })
	end
	return Config.RollWeighted(rng, list)
end

function Market.RollMutation(chanceMult)
	chanceMult = chanceMult or 1
	for i = #Config.MutationOrder, 1, -1 do -- rarest first
		local key = Config.MutationOrder[i]
		if rng:NextNumber() < Config.Mutations[key].Chance * chanceMult then
			return key
		end
	end
	return ""
end

function Market.RandomOfRarity(rarity)
	local options = Config.CrystalsByRarity[rarity]
	return options[rng:NextInteger(1, #options)]
end

local function buy(player, item)
	if item.Sold then
		return
	end
	local data = DataService.Get(player)
	if not data or not Plots.Get(player) then
		return
	end
	local title = Config.CrystalTitle(item.T, item.M)
	local price = Config.CrystalPrice(item.T, item.M)
	local pad = Economy.FreePad(player)
	if not pad then
		return Economy.Toast(player, "Your base is full! Buy another pad or sell a crystal (hold E on it).")
	end
	if not Economy.SpendCoins(player, price) then
		Economy.Toast(player, "You need " .. Format.Number(price) .. " coins for the " .. title .. ".")
		if data.StarterBought then
			Economy.Offer(player, "CoinsSmall", "Short on coins? Grab a Coin Pouch and buy it before someone else does!")
		else
			Economy.Offer(player, "StarterPack", "Starter Pack: 5K coins + a Ruby crystal for a great price!")
		end
		return
	end
	item.Sold = true
	item.Part:Destroy()
	data.Crystals[tostring(pad)] = { T = item.T, M = item.M }
	Plots.RenderPad(player, pad)
	Economy.Push(player)
	Economy.Toast(player, "Bought " .. title .. "! It's on a pad in your base. Guard it!")
	Remotes.Notify:FireClient(player, { Type = "Buy" })
	local rarity = Config.Crystals[item.T].Rarity
	if Config.AnnounceRarity[rarity] or item.M == "Diamond" or item.M == "Rainbow" then
		Economy.Feed(player.DisplayName .. " bought a " .. string.upper(rarity) .. " " .. title .. "!", Config.Rarities[rarity].Color)
	end
end

local function spawnItem()
	local rarity = Market.RollRarity(Market.Luck)
	local typeId = Market.RandomOfRarity(rarity)
	local mutation = Market.RollMutation()
	if Market.ForceGold and mutation == "" then
		mutation = "Gold"
	end
	local part = Visuals.Crystal(typeId, mutation, { Price = true, MaxDistance = 70 })
	part.CFrame = CFrame.new(World.BeltStart + Vector3.new(0, part.Size.Y / 2, 0))
	local item = { Part = part, Born = os.clock(), T = typeId, M = mutation, Sold = false, Lift = part.Size.Y / 2 }
	local prompt = Visuals.Prompt(part, "Buy", Config.CrystalTitle(typeId, mutation), 0.3, 12)
	prompt.Triggered:Connect(function(player)
		buy(player, item)
	end)
	part.Parent = folder
	table.insert(items, item)
	if rarity == "Secret" or rarity == "Mythic" then
		Economy.Feed("A " .. string.upper(rarity) .. " " .. Config.CrystalTitle(typeId, mutation) .. " is on the market belt!", Config.Rarities[rarity].Color)
	end
end

function Market.Init()
	folder = Instance.new("Folder")
	folder.Name = "Market"
	folder.Parent = World.Dynamic

	task.spawn(function()
		while true do
			spawnItem()
			task.wait(Config.MarketInterval)
		end
	end)

	RunService.Heartbeat:Connect(function()
		local t = os.clock()
		for i = #items, 1, -1 do
			local item = items[i]
			local alpha = (t - item.Born) / Config.MarketTravelTime
			if item.Sold or alpha >= 1 then
				if not item.Sold then
					item.Part:Destroy()
				end
				table.remove(items, i)
			else
				local position = World.BeltStart:Lerp(World.BeltEnd, alpha) + Vector3.new(0, item.Lift, 0)
				item.Part.CFrame = CFrame.new(position) * CFrame.Angles(0, t * 1.5, 0)
			end
		end
	end)
end

return Market

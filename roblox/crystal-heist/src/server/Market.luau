-- The Crystal Market: random crystals ride a belt through the hub. First to buy one gets it.
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)
local Economy = require(script.Parent.Economy)
local Plots = require(script.Parent.Plots)
local Quests = require(script.Parent.Quests)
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

local pending = {} -- [Player] = item they are buying with Robux right now

Market.ServerLuckUntil = 0 -- os.clock(); set by the Server Luck product

function Market.CurrentLuck()
	local luck = Market.Luck
	if os.clock() < Market.ServerLuckUntil then
		luck *= Config.ServerLuckMultiplier
	end
	return luck
end

local function reservedByOther(item, player)
	return item.ReservedBy ~= nil and item.ReservedBy ~= player and os.clock() < item.ReservedUntil
end

local function buy(player, item)
	if item.Sold then
		return
	end
	local data = DataService.Get(player)
	if not data or not Plots.Get(player) then
		return
	end
	if reservedByOther(item, player) then
		return Economy.Toast(player, "Someone is buying this one right now!")
	end
	local title = Config.CrystalTitle(item.T, item.M)
	local price = Config.CrystalPrice(item.T, item.M)
	local pad = Economy.FreePad(player)
	if not pad then
		Economy.OfferMorePads(player)
		return Economy.Toast(player, "Your base is full! Buy another pad or sell a crystal (hold E on it).")
	end
	if not Economy.SpendCoins(player, price) then
		Economy.Toast(player, "You need " .. Format.Number(price) .. " cash for the " .. title .. ".")
		Economy.OfferCoinsFor(player, price - data.Coins, "the " .. title)
		return
	end
	item.Sold = true
	item.Part:Destroy()
	data.Crystals[tostring(pad)] = { T = item.T, M = item.M }
	Plots.RenderPad(player, pad)
	Economy.Push(player)
	Economy.Toast(player, "Bought " .. title .. "! It's on a pad in your base. Guard it!")
	Remotes.Notify:FireClient(player, { Type = "Buy" })
	Quests.Progress(player, "Buy", 1)
	local rarity = Config.Crystals[item.T].Rarity
	if Config.AnnounceRarity[rarity] or item.M == "Diamond" or item.M == "Rainbow" then
		Economy.Feed(player.DisplayName .. " bought a " .. string.upper(rarity) .. " " .. title .. "!", Config.Rarities[rarity].Color)
	end
end

-- Press F on a belt crystal: buy it with Robux. It's held for you while the purchase prompt is open.
local function robuxBuy(player, item, productKey)
	local info = Config.Products[productKey]
	if item.Sold or not Plots.Get(player) or info.Id == 0 then
		return
	end
	if reservedByOther(item, player) then
		return Economy.Toast(player, "Someone is buying this one right now!")
	end
	if not Economy.FreePad(player) then
		Economy.OfferMorePads(player)
		return Economy.Toast(player, "Your base is full! Buy another pad or sell a crystal first.")
	end
	item.ReservedBy = player
	item.ReservedUntil = os.clock() + Config.BeltReserveSeconds
	item.ProductKey = productKey
	pending[player] = item
	MarketplaceService:PromptProductPurchase(player, info.Id)
end

-- Called by Monetization when a belt product is paid for. Always grants a crystal of that rarity:
-- the one the player picked if it's still held for them, otherwise a fresh one.
function Market.GrantBelt(player, rarity)
	local item = pending[player]
	pending[player] = nil
	local typeId, mutation
	if item and not item.Sold and Config.Crystals[item.T].Rarity == rarity then
		typeId, mutation = item.T, item.M
		item.Sold = true
		item.Part:Destroy()
	else
		typeId, mutation = Market.RandomOfRarity(rarity), ""
	end
	local data = DataService.Get(player)
	if not data then
		return false
	end
	local title = Config.CrystalTitle(typeId, mutation)
	local pad = Economy.FreePad(player)
	if pad then
		data.Crystals[tostring(pad)] = { T = typeId, M = mutation }
		Plots.RenderPad(player, pad)
		Economy.Toast(player, title .. " is yours! It's on a pad in your base.")
	else
		Economy.AddCoins(player, Config.CrystalPrice(typeId, mutation))
		Economy.Toast(player, "Your base was full, so you got " .. Format.Number(Config.CrystalPrice(typeId, mutation)) .. " cash instead.")
	end
	Economy.Feed(player.DisplayName .. " grabbed a " .. string.upper(rarity) .. " " .. title .. "!", Config.Rarities[rarity].Color)
	Economy.Push(player)
	return true
end

-- Server Luck product: 2x rare odds for everyone, and the buyer gets the credit on everyone's screen.
function Market.ActivateServerLuck(player, seconds)
	Market.ServerLuckUntil = math.max(os.clock(), Market.ServerLuckUntil) + seconds
	local remaining = Market.ServerLuckUntil - os.clock()
	Workspace:SetAttribute("ServerLuckEnds", Workspace:GetServerTimeNow() + remaining)
	Remotes.Notify:FireAllClients({
		Type = "Banner",
		Title = "2x SERVER LUCK!",
		Text = player.DisplayName .. " made rare crystals twice as common for everyone. Say thanks!",
		Duration = 6,
	})
	Economy.Feed(player.DisplayName .. " activated SERVER LUCK for " .. math.floor(remaining / 60 + 0.5) .. " minutes!", Color3.fromRGB(120, 255, 160))
end

function Market.ClearPlayer(player)
	local item = pending[player]
	pending[player] = nil
	if item and item.ReservedBy == player then
		item.ReservedBy = nil
	end
end

local function spawnItem()
	local rarity = Market.RollRarity(Market.CurrentLuck())
	local typeId = Market.RandomOfRarity(rarity)
	local mutation = Market.RollMutation()
	if Market.ForceGold and mutation == "" then
		mutation = "Gold"
	end
	local productKey = Config.BeltProductByRarity[rarity]
	local robux = productKey and Config.Products[productKey].Id ~= 0 and Config.Products[productKey].Price or nil
	local part = Visuals.Crystal(typeId, mutation, { Price = true, Robux = robux, MaxDistance = 70 })
	part.CFrame = CFrame.new(World.BeltStart + Vector3.new(0, part.Size.Y / 2, 0))
	local item = { Part = part, Born = os.clock(), T = typeId, M = mutation, Sold = false, Lift = part.Size.Y / 2 }
	local prompt = Visuals.Prompt(part, "Buy", Config.CrystalTitle(typeId, mutation), 0.3, 12)
	prompt.Triggered:Connect(function(player)
		buy(player, item)
	end)
	if robux then
		local robuxPrompt = Visuals.Prompt(part, "Buy now: R$ " .. robux, Config.CrystalTitle(typeId, mutation), 0, 12)
		robuxPrompt.KeyboardKeyCode = Enum.KeyCode.F
		robuxPrompt.GamepadKeyCode = Enum.KeyCode.ButtonY
		robuxPrompt.UIOffset = Vector2.new(0, 70) -- sits under the cash prompt
		robuxPrompt.Triggered:Connect(function(player)
			robuxBuy(player, item, productKey)
		end)
	end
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
			local held = item.ReservedBy ~= nil and t < item.ReservedUntil
			if held and alpha >= 1 then
				alpha = 0.999 -- wait at the end of the belt while someone's purchase prompt is open
			end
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

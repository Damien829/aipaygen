-- Game pass + developer product handling. Receipts are idempotent and saved immediately.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Cosmetics = require(script.Parent.Cosmetics)
local DataService = require(script.Parent.DataService)
local Economy = require(script.Parent.Economy)
local Market = require(script.Parent.Market)
local Plots = require(script.Parent.Plots)

local Monetization = {}

local MAX_RECEIPTS = 50
local GOLD = Color3.fromRGB(255, 205, 70)

local function findByProductId(productId)
	for key, info in Config.Products do
		if info.Id ~= 0 and info.Id == productId then
			return key, info
		end
	end
	return nil, nil
end

-- Grants the product. Returns false only if nothing could be granted (unknown product).
local function grant(player, data, productId)
	local styleKey = Config.StyleByProductId(productId)
	if styleKey then
		Cosmetics.Grant(player, styleKey)
		return true
	end

	local key, info = findByProductId(productId)
	if not key then
		warn("[Monetization] Unknown product id", productId)
		return false
	end

	if info.Coins then
		local amount = info.Coins * (1 + data.Rebirths)
		local first = not data.FirstPackUsed and key ~= "StarterPack"
		if first then
			amount *= Config.FirstPackMultiplier
			data.FirstPackUsed = true
		end
		Economy.AddCoins(player, amount)
		Economy.Toast(player, "+" .. Format.Number(amount) .. " coins!" .. (first and " (2x first-pack bonus!)" or ""))
	end
	if info.Crystal and Config.Crystals[info.Crystal] then
		local pad = Economy.FreePad(player)
		if pad then
			data.Crystals[tostring(pad)] = { T = info.Crystal, M = "" }
			Plots.RenderPad(player, pad)
		else
			-- Base full: pay out the crystal's full price instead so the buyer never loses value.
			Economy.AddCoins(player, Config.CrystalPrice(info.Crystal, ""))
		end
	end
	if info.OneTime then
		data.StarterBought = true
	end
	if info.Styles then
		for _, styleId in info.Styles do
			Cosmetics.Grant(player, styleId, true)
		end
		Economy.Toast(player, info.Name .. " unlocked! Check the Style menu.")
		Economy.Feed(player.DisplayName .. " unlocked the " .. info.Name .. "!", GOLD)
	end
	if info.BoostSeconds then
		data.BoostUntil = math.max(os.time(), data.BoostUntil) + info.BoostSeconds
		Economy.Toast(player, "2x Income active!")
	end
	if info.InstantLock then
		Plots.Lock(player, true)
	end
	if info.BeltRarity then
		Market.GrantBelt(player, info.BeltRarity)
	end
	if info.ServerLuckSeconds then
		Market.ActivateServerLuck(player, info.ServerLuckSeconds)
	end
	Economy.Push(player)
	return true
end

local function processReceipt(receipt)
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local data = player and DataService.Get(player)
	if not player or not data then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if table.find(data.Receipts, receipt.PurchaseId) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	if not grant(player, data, receipt.ProductId) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	table.insert(data.Receipts, receipt.PurchaseId)
	while #data.Receipts > MAX_RECEIPTS do
		table.remove(data.Receipts, 1)
	end

	if not DataService.Save(player) then
		-- Could not persist yet. The item is already granted, so KEEP the receipt id in memory:
		-- Roblox will retry, the table.find check above then confirms it without a second grant,
		-- and the normal autosave / leave-save persists the data and the receipt together.
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

function Monetization.Init()
	MarketplaceService.ProcessReceipt = processReceipt

	-- Closing a Robux prompt without buying frees the belt crystal it was holding.
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId, _productId, isPurchased)
		if not isPurchased then
			local player = Players:GetPlayerByUserId(userId)
			if player then
				Market.ClearPlayer(player)
			end
		end
	end)

	MarketplaceService.PromptSubscriptionPurchaseFinished:Connect(function(player, subscriptionId)
		if subscriptionId == Config.Subscription.Id then
			task.spawn(function()
				Economy.RefreshClub(player)
				Plots.Refresh(player)
				Cosmetics.Refresh(player)
				if Economy.IsClub(player) then
					Economy.Toast(player, "Welcome to " .. Config.Subscription.Name .. "! Club styles unlocked.")
					Economy.Feed(player.DisplayName .. " joined " .. Config.Subscription.Name .. "!", GOLD)
				end
			end)
		end
	end)

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, wasPurchased)
		if not wasPurchased then
			return
		end
		for key, info in Config.GamePasses do
			if info.Id ~= 0 and info.Id == passId then
				Economy.GrantPass(player, key)
				Plots.Refresh(player) -- +2 pads light up
				Cosmetics.Refresh(player) -- VIP name tag and VIP styles
				Economy.Feed(player.DisplayName .. " got " .. info.Name .. "!", GOLD)
				return
			end
		end
	end)
end

return Monetization

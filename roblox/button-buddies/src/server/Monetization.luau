-- Game passes (cosmetic / thank-you only) and a receipt-safe developer product handler (same pattern as
-- SMASH: idempotent receipts, saved right away). There are no products yet: no random boxes, no skips.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local DataService = require(script.Parent.DataService)
local Profile = require(script.Parent.Profile)

local Monetization = {}

local MAX_RECEIPTS = 50

local function findByProductId(productId)
	for key, info in Config.Products do
		if info.Id ~= 0 and info.Id == productId then
			return key, info
		end
	end
	return nil, nil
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
	local key, info = findByProductId(receipt.ProductId)
	if not key then
		warn("[Monetization] Unknown product id", receipt.ProductId)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if info.Stars then
		Profile.AddStars(player, info.Stars, "IAP")
	end
	table.insert(data.Receipts, receipt.PurchaseId)
	while #data.Receipts > MAX_RECEIPTS do
		table.remove(data.Receipts, 1)
	end
	if not DataService.Save(player) then
		return Enum.ProductPurchaseDecision.NotProcessedYet -- granted; the receipt id stays, so no double grant
	end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

function Monetization.Prompt(player, key)
	local info = Config.GamePasses[key]
	if not info then
		return
	end
	if info.Id == 0 then
		Profile.Toast(player, info.Name .. " is coming soon!")
		return
	end
	pcall(MarketplaceService.PromptGamePassPurchase, MarketplaceService, player, info.Id)
end

function Monetization.Init()
	MarketplaceService.ProcessReceipt = processReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, wasPurchased)
		if not wasPurchased then
			return
		end
		for key, info in Config.GamePasses do
			if info.Id ~= 0 and info.Id == passId then
				Profile.GrantPass(player, key)
				return
			end
		end
	end)
end

return Monetization

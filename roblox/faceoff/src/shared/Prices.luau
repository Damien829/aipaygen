-- Honest prices: the price a player sees in the game is the real Roblox price.
-- The server reads each pass and product's live price from Roblox and shares it; clients overwrite the
-- Config prices with it. (Config prices are only the fallback until then, and the plan for the dashboard.)
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(script.Parent.Config)

local Prices = {}

local FOLDER = "LivePrices"

-- Server: look up every live price once, then share it.
function Prices.Publish()
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	folder.Parent = ReplicatedStorage
	task.spawn(function()
		local lists = {
			{ "Pass", Config.GamePasses, Enum.InfoType.GamePass },
			{ "Product", Config.Products, Enum.InfoType.Product },
		}
		for _, entry in lists do
			for key, item in entry[2] do
				if item.Id and item.Id ~= 0 then
					local ok, info = pcall(MarketplaceService.GetProductInfo, MarketplaceService, item.Id, entry[3])
					if ok and info and type(info.PriceInRobux) == "number" then
						item.Price = info.PriceInRobux
						folder:SetAttribute(entry[1] .. "_" .. key, info.PriceInRobux)
					end
				end
			end
		end
		folder:SetAttribute("Ready", true)
	end)
end

-- Client: wait briefly for the live prices, then show those.
function Prices.Apply()
	local folder = ReplicatedStorage:WaitForChild(FOLDER, 5)
	if not folder then
		return
	end
	local waited = 0
	while not folder:GetAttribute("Ready") and waited < 4 do
		waited += task.wait(0.1)
	end
	for name, value in folder:GetAttributes() do
		local kind, key = string.match(name, "^(%a+)_(.+)$")
		local list = kind == "Pass" and Config.GamePasses or kind == "Product" and Config.Products or nil
		if list and list[key] then
			list[key].Price = value
		end
	end
end

return Prices

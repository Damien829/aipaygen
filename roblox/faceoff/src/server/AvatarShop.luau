-- In-game Avatar Shop for the creator's own UGC items (sold through Roblox's own purchase prompt;
-- the creator earns a share of each sale). Hidden until Config.UGCItems has catalog IDs in it:
-- with an empty list nothing is built and nothing shows.
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Visuals = require(script.Parent.Visuals)

local AvatarShop = {}

local catalog = nil -- { { Id, Name, Price } } once looked up

local function loadCatalog()
	if catalog then
		return catalog
	end
	local list = {}
	for _, id in Config.UGCItems do
		if type(id) == "number" then
			local ok, info = pcall(MarketplaceService.GetProductInfo, MarketplaceService, id, Enum.InfoType.Asset)
			if ok and info and info.IsForSale then
				table.insert(list, { Id = id, Name = info.Name, Price = info.PriceInRobux })
			end
		end
	end
	catalog = list
	return list
end

-- Builds the kiosk (only when there are items). `position` = where it stands in the lobby.
function AvatarShop.Build(parent, position)
	if #Config.UGCItems == 0 then
		return nil -- nothing to sell yet: stay hidden
	end
	local stand = Visuals.Part({ Name = "AvatarShop", Size = Vector3.new(8, 6, 3), CFrame = CFrame.new(position + Vector3.new(0, 3, 0)), Color = Color3.fromRGB(80, 200, 170), Material = Enum.Material.SmoothPlastic, Parent = parent })
	Visuals.Sign(stand, "👕 AVATAR SHOP", Color3.fromRGB(150, 255, 220), UDim2.fromOffset(280, 54), Vector3.new(0, 6, 0))
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Open"
	prompt.ObjectText = "Avatar Shop"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.Parent = stand
	prompt.Triggered:Connect(function(player)
		Remotes.Notify:FireClient(player, { Type = "UGCShop", Items = loadCatalog() })
	end)
	return stand
end

return AvatarShop

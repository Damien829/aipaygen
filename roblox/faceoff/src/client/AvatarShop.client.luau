-- The Avatar Shop screen: the creator's UGC items with their Robux price and a BUY button that opens
-- Roblox's own purchase prompt. Only appears when the server sends a list (hidden while it's empty).
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)

local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "AvatarShopUI"
gui.ResetOnSpawn = false
gui.DisplayOrder = 12
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.fromScale(0.9, 0.8)
panel.BackgroundColor3 = Color3.fromRGB(16, 17, 24)
panel.Parent = gui
Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 18)
local limit = Instance.new("UISizeConstraint")
limit.MaxSize = Vector2.new(620, 520)
limit.Parent = panel

local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.Position = UDim2.fromOffset(16, 10)
title.Size = UDim2.new(1, -80, 0, 44)
title.Font = Enum.Font.GothamBlack
title.TextSize = 28
title.TextColor3 = Color3.fromRGB(150, 255, 220)
title.TextXAlignment = Enum.TextXAlignment.Left
title.Text = "👕 AVATAR SHOP"
title.Parent = panel

local close = Instance.new("TextButton")
close.AnchorPoint = Vector2.new(1, 0)
close.Position = UDim2.new(1, -10, 0, 10)
close.Size = UDim2.fromOffset(44, 44)
close.BackgroundColor3 = Color3.fromRGB(235, 60, 90)
close.Text = "X"
close.Font = Enum.Font.GothamBlack
close.TextSize = 22
close.TextColor3 = Color3.new(1, 1, 1)
close.Parent = panel
Instance.new("UICorner", close).CornerRadius = UDim.new(0, 10)
close.Activated:Connect(function()
	gui.Enabled = false
end)

local list = Instance.new("ScrollingFrame")
list.Position = UDim2.fromOffset(16, 64)
list.Size = UDim2.new(1, -32, 1, -80)
list.BackgroundTransparency = 1
list.BorderSizePixel = 0
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.CanvasSize = UDim2.new()
list.ScrollBarThickness = 8
list.Parent = panel
local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 8)
layout.Parent = list

local function show(items)
	for _, child in list:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for _, item in items do
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -10, 0, 70)
		row.BackgroundColor3 = Color3.fromRGB(32, 34, 46)
		row.Parent = list
		Instance.new("UICorner", row).CornerRadius = UDim.new(0, 12)
		local icon = Instance.new("ImageLabel")
		icon.Size = UDim2.fromOffset(60, 60)
		icon.Position = UDim2.fromOffset(5, 5)
		icon.BackgroundTransparency = 1
		icon.Image = "rbxthumb://type=Asset&id=" .. item.Id .. "&w=150&h=150"
		icon.Parent = row
		local name = Instance.new("TextLabel")
		name.BackgroundTransparency = 1
		name.Position = UDim2.fromOffset(74, 0)
		name.Size = UDim2.new(1, -230, 1, 0)
		name.Font = Enum.Font.GothamBold
		name.TextSize = 19
		name.TextColor3 = Color3.new(1, 1, 1)
		name.TextXAlignment = Enum.TextXAlignment.Left
		name.TextWrapped = true
		name.Text = item.Name
		name.Parent = row
		local buy = Instance.new("TextButton")
		buy.AnchorPoint = Vector2.new(1, 0.5)
		buy.Position = UDim2.new(1, -10, 0.5, 0)
		buy.Size = UDim2.fromOffset(140, 50)
		buy.BackgroundColor3 = Color3.fromRGB(70, 210, 120)
		buy.Font = Enum.Font.GothamBlack
		buy.TextSize = 19
		buy.TextColor3 = Color3.new(1, 1, 1)
		buy.Text = "R$ " .. tostring(item.Price or "?")
		buy.Parent = row
		Instance.new("UICorner", buy).CornerRadius = UDim.new(0, 10)
		buy.Activated:Connect(function()
			pcall(MarketplaceService.PromptPurchase, MarketplaceService, player, item.Id)
		end)
	end
end

Remotes.Notify.OnClientEvent:Connect(function(msg)
	if msg.Type == "UGCShop" and type(msg.Items) == "table" and #msg.Items > 0 then
		show(msg.Items)
		gui.Enabled = true
	end
end)

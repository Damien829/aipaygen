-- Styles: bat skins, base themes, trails and titles, plus the name tag over every player.
-- Owning a style is saved in data.Owned; equipped styles in data.Style.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local DataService = require(script.Parent.DataService)
local Economy = require(script.Parent.Economy)
local Plots = require(script.Parent.Plots)

local Cosmetics = {}

local function itemOf(category, key)
	local group = Config.Styles[category]
	return group and group.Items[key]
end

-- Can `player` equip this style right now? Returns ok, reason.
function Cosmetics.CanUse(player, category, key)
	local item = itemOf(category, key)
	local data = DataService.Get(player)
	if not item or not data then
		return false, "Unknown style."
	end
	if item.Free or data.Owned[category .. "_" .. key] then
		return true
	end
	if item.VIPOnly then
		return Economy.HasPass(player, "VIP"), "Get the VIP pass to use this."
	end
	if item.ClubOnly then
		return Economy.IsClub(player), "Join " .. Config.Subscription.Name .. " to use this."
	end
	if item.Steals then
		return data.Steals >= item.Steals, "Steal " .. item.Steals .. " crystals to earn this title."
	end
	return false, "You don't own this yet."
end

-- Styling helpers ------------------------------------------------------------------
function Cosmetics.StyleBat(player, tool)
	local data = DataService.Get(player)
	local item = itemOf("Bat", data and data.Style.Bat or "Classic") or Config.Styles.Bat.Items.Classic
	local handle = tool:FindFirstChild("Handle")
	local tip = tool:FindFirstChild("Tip")
	if not handle or not tip then
		return
	end
	handle.Color = item.Handle
	handle.Material = item.Material
	handle.Reflectance = item.Shine and 0.35 or 0
	tip.Color = item.Tip
	tip.Material = item.Material == Enum.Material.Wood and Enum.Material.Neon or item.Material
	tip.Reflectance = item.Shine and 0.35 or 0
	local old = tip:FindFirstChildOfClass("Sparkles")
	if old then
		old:Destroy()
	end
	if item.Sparkles then
		local sparkles = Instance.new("Sparkles")
		sparkles.SparkleColor = item.Tip
		sparkles.Parent = tip
	end
end

local function findBat(player)
	local character = player.Character
	return (character and character:FindFirstChild("Bonk Bat"))
		or (player:FindFirstChildOfClass("Backpack") and player:FindFirstChildOfClass("Backpack"):FindFirstChild("Bonk Bat"))
end

local function applyTrail(player)
	local data = DataService.Get(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not data or not root then
		return
	end
	for _, name in { "StyleTrail", "StyleTrailA0", "StyleTrailA1" } do
		local old = root:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	local item = itemOf("Trail", data.Style.Trail)
	if not item or not item.Colors then
		return
	end
	local a0 = Instance.new("Attachment")
	a0.Name = "StyleTrailA0"
	a0.Position = Vector3.new(0, 0.8, 0)
	a0.Parent = root
	local a1 = Instance.new("Attachment")
	a1.Name = "StyleTrailA1"
	a1.Position = Vector3.new(0, -0.8, 0)
	a1.Parent = root
	local keypoints = {}
	for i, color in item.Colors do
		table.insert(keypoints, ColorSequenceKeypoint.new(#item.Colors == 1 and 0 or (i - 1) / (#item.Colors - 1), color))
	end
	if #keypoints == 1 then
		table.insert(keypoints, ColorSequenceKeypoint.new(1, item.Colors[1]))
	end
	local trail = Instance.new("Trail")
	trail.Name = "StyleTrail"
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Color = ColorSequence.new(keypoints)
	trail.Lifetime = 0.6
	trail.LightEmission = 0.8
	trail.Transparency = NumberSequence.new(0.1, 1)
	trail.Parent = root
end

-- Name tag: name (gold for VIP), title, and a badge. Shown to everyone: it's what makes styles worth having.
local function applyNametag(player)
	local data = DataService.Get(player)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not data or not head then
		return
	end
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
	local old = head:FindFirstChild("Nametag")
	if old then
		old:Destroy()
	end
	local title = itemOf("Title", data.Style.Title) or Config.Styles.Title.Items.Rookie
	local vip = Economy.HasPass(player, "VIP")
	local club = Economy.IsClub(player)

	local gui = Instance.new("BillboardGui")
	gui.Name = "Nametag"
	gui.Size = UDim2.fromOffset(220, 54)
	gui.StudsOffset = Vector3.new(0, 2.6, 0)
	gui.MaxDistance = 70
	gui.LightInfluence = 0
	gui.Adornee = head
	local function line(text, color, y, h)
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.new(1, 0, 0, h)
		label.Position = UDim2.fromOffset(0, y)
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.TextStrokeTransparency = 0.2
		label.TextColor3 = color
		label.Text = text
		label.Parent = gui
		return label
	end
	local badge = (vip and "👑 " or "") .. (club and "💎 " or "")
	line(badge .. player.DisplayName, vip and Color3.fromRGB(255, 215, 70) or Color3.new(1, 1, 1), 0, 30)
	line(title.Name .. "  -  " .. Format.Number(data.Steals) .. " steals", title.Color, 30, 22)
	gui.Parent = head
end

function Cosmetics.ApplyCharacter(player)
	local bat = findBat(player)
	if bat then
		Cosmetics.StyleBat(player, bat)
	end
	applyTrail(player)
	applyNametag(player)
end

function Cosmetics.ApplyTheme(player)
	local data = DataService.Get(player)
	local plot = Plots.Get(player)
	if data and plot then
		Plots.ApplyTheme(plot, data.Style.Theme)
	end
end

-- Drop styles the player can no longer use (for example a lapsed subscription).
function Cosmetics.Validate(player)
	local data = DataService.Get(player)
	if not data then
		return
	end
	for _, category in Config.StyleCategories do
		if not Cosmetics.CanUse(player, category, data.Style[category]) then
			data.Style[category] = Config.StyleDefaults[category]
		end
	end
end

function Cosmetics.Refresh(player)
	Cosmetics.Validate(player)
	Cosmetics.ApplyTheme(player)
	Cosmetics.ApplyCharacter(player)
	Economy.Push(player)
end

-- Equip + celebrate a style bought with Robux (called from Monetization).
function Cosmetics.Grant(player, ownKey, quiet)
	local data = DataService.Get(player)
	local category, key = Config.SplitStyle(ownKey)
	local item = category and itemOf(category, key)
	if not data or not item then
		return
	end
	data.Owned[ownKey] = true
	data.Style[category] = key
	Cosmetics.Refresh(player)
	if not quiet then
		Economy.Toast(player, "Unlocked " .. item.Name .. "!")
		Economy.Feed(player.DisplayName .. " unlocked the " .. item.Name .. "!", Color3.fromRGB(255, 205, 70))
	end
end

-- Remote: Style:InvokeServer("Buy" | "Equip", category, key)
function Cosmetics.Handle(player, action, category, key)
	if type(category) ~= "string" or type(key) ~= "string" then
		return false
	end
	local item = itemOf(category, key)
	local data = DataService.Get(player)
	if not item or not data then
		return false
	end
	if action == "Equip" then
		local ok, reason = Cosmetics.CanUse(player, category, key)
		if not ok then
			Economy.Toast(player, reason)
			return false
		end
		data.Style[category] = key
		Cosmetics.Refresh(player)
		return true
	elseif action == "Buy" then
		if not item.Cost or data.Owned[category .. "_" .. key] then
			return false
		end
		if not Economy.SpendCoins(player, item.Cost) then
			Economy.Toast(player, "You need " .. Format.Number(item.Cost) .. " coins for " .. item.Name .. ".")
			Economy.OfferCoinsFor(player, item.Cost - data.Coins, "the " .. item.Name)
			return false
		end
		data.Owned[category .. "_" .. key] = true
		data.Style[category] = key
		Economy.Toast(player, "Unlocked " .. item.Name .. "!")
		Cosmetics.Refresh(player)
		return true
	end
	return false
end

-- Titles are earned by stealing: tell the player when a new one unlocks.
function Cosmetics.OnSteal(player)
	local data = DataService.Get(player)
	if not data then
		return
	end
	for _, key in Config.Styles.Title.Order do
		local item = Config.Styles.Title.Items[key]
		if item.Steals and data.Steals == item.Steals then
			Economy.Toast(player, "New title unlocked: " .. item.Name .. "! Equip it in Style.")
			Economy.Feed(player.DisplayName .. " earned the title " .. item.Name .. "!", item.Color)
		end
	end
	applyNametag(player)
end

function Cosmetics.Init()
	Players.PlayerMembershipChanged:Connect(function(player)
		Economy.Push(player)
	end)
end

return Cosmetics

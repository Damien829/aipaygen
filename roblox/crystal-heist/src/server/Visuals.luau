-- Small builders shared by the map, market, bases and carried crystals.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)

local Visuals = {}

function Visuals.Part(props)
	local part = Instance.new("Part")
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	local parent
	for k, v in props do
		if k == "Parent" then
			parent = v
		else
			part[k] = v
		end
	end
	part.Parent = parent
	return part
end

-- Billboard with one TextLabel per line: lines = { {Text, Color, Size?}, ... }. Returns the labels.
function Visuals.Billboard(adornee, lines, offsetY, width, maxDistance)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Info"
	local height = 0
	for _, line in lines do
		height += line[3] or 26
	end
	gui.Size = UDim2.fromOffset(width or 200, height)
	gui.StudsOffset = Vector3.new(0, offsetY or 3, 0)
	gui.MaxDistance = maxDistance or 80
	gui.LightInfluence = 0
	gui.Adornee = adornee
	local labels = {}
	local y = 0
	for i, line in lines do
		local h = line[3] or 26
		local label = Instance.new("TextLabel")
		label.Name = "Line" .. i
		label.Size = UDim2.new(1, 0, 0, h)
		label.Position = UDim2.fromOffset(0, y)
		label.BackgroundTransparency = 1
		label.TextScaled = true
		label.TextWrapped = true -- long lines wrap instead of shrinking to a tiny single line
		label.Font = Enum.Font.FredokaOne
		label.TextColor3 = line[2] or Color3.new(1, 1, 1)
		label.TextStrokeTransparency = 0.2
		label.Text = line[1]
		label.Parent = gui
		labels[i] = label
		y += h
	end
	gui.Parent = adornee
	return labels, gui
end

function Visuals.Prompt(parent, actionText, objectText, hold, distance)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.HoldDuration = hold
	prompt.MaxActivationDistance = distance or 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = parent
	return prompt
end

-- A crystal part with glow and a label. opts: { Price = bool, Owner = string?, Spin = bool }
function Visuals.Crystal(typeId, mutation, opts)
	opts = opts or {}
	local info = Config.Crystals[typeId]
	local rarity = Config.Rarities[info.Rarity]
	local mut = Config.Mutations[mutation or ""]
	local s = info.Size

	local part = Visuals.Part({
		Name = "Crystal",
		Size = Vector3.new(s * 0.75, s * 1.3, s * 0.75),
		Color = (mut and mutation == "Gold") and mut.Color or info.Color,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CastShadow = false,
	})
	if mutation == "Diamond" then
		part.Material = Enum.Material.Glass
		part.Color = mut.Color
		part.Reflectance = 0.4
		part.Transparency = 0.15
	end
	part:SetAttribute("T", typeId)
	part:SetAttribute("M", mutation or "")
	if mutation == "Rainbow" then
		CollectionService:AddTag(part, "Rainbow")
	end
	if opts.Spin then
		CollectionService:AddTag(part, "Spin")
	end

	local light = Instance.new("PointLight")
	light.Color = mut and mut.Color or info.Color
	light.Range = 6 + s * 2
	light.Brightness = 1.5
	light.Parent = part

	local order = table.find(Config.RarityOrder, info.Rarity) or 1
	if order >= 6 or mut then
		local sparkles = Instance.new("Sparkles")
		sparkles.SparkleColor = mut and mut.Color or rarity.Color
		sparkles.Parent = part
	end

	local income = Config.CrystalIncome(typeId, mutation)
	local lines = {
		{ Config.CrystalTitle(typeId, mutation), mut and mut.Color or rarity.Color, 24 },
		{ info.Rarity, rarity.Color, 18 },
		{ "+" .. Format.Number(income) .. "/s", Color3.fromRGB(120, 255, 140), 20 },
	}
	if opts.Price then
		table.insert(lines, { Format.Number(Config.CrystalPrice(typeId, mutation)) .. " cash", Color3.fromRGB(255, 215, 70), 22 })
	end
	if opts.Robux then
		table.insert(lines, { "or R$ " .. opts.Robux .. " now [F]", Color3.fromRGB(120, 255, 160), 18 })
	end
	if info.Rarity == "Secret" then
		lines[2][2] = Color3.new(1, 1, 1)
	end
	Visuals.Billboard(part, lines, s * 0.9 + 2, 220, opts.MaxDistance or 60)
	return part
end

return Visuals

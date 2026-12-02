-- The "BUTTON BUDDIES" logo, drawn with UI pieces (no uploaded image, so it always shows):
-- chunky rounded letters with a candy gradient and a thick outline, two big glowing buttons beside them.
local Logo = {}

local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)

local function words(parent, text, y, h, top, bottom)
	local shadow = Instance.new("TextLabel")
	shadow.AnchorPoint = Vector2.new(0.5, 0.5)
	shadow.Position = UDim2.new(0.5, 4, y, 5)
	shadow.Size = UDim2.fromScale(0.8, h)
	shadow.BackgroundTransparency = 1
	shadow.FontFace = FONT
	shadow.TextScaled = true
	shadow.Text = text
	shadow.TextColor3 = Color3.fromRGB(60, 30, 90)
	shadow.Parent = parent
	local word = shadow:Clone()
	word.Position = UDim2.fromScale(0.5, y)
	word.TextColor3 = Color3.new(1, 1, 1)
	word.Parent = parent
	local fill = Instance.new("UIGradient")
	fill.Rotation = 90
	fill.Color = ColorSequence.new(top, bottom)
	fill.Parent = word
	local edge = Instance.new("UIStroke")
	edge.Color = Color3.fromRGB(60, 30, 90)
	edge.Thickness = 4
	edge.Parent = word
	local function fit()
		edge.Thickness = math.clamp(parent.AbsoluteSize.Y * 0.025, 2, 8)
	end
	parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	return word
end

local function button(parent, x, color)
	local base = Instance.new("Frame")
	base.AnchorPoint = Vector2.new(0.5, 0.5)
	base.Position = UDim2.fromScale(x, 0.5)
	base.Size = UDim2.fromScale(0.13, 0.36)
	base.BackgroundColor3 = Color3.fromRGB(60, 30, 90)
	base.Parent = parent
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.Parent = base
	Instance.new("UICorner", base).CornerRadius = UDim.new(1, 0)
	local top = Instance.new("Frame")
	top.AnchorPoint = Vector2.new(0.5, 0.5)
	top.Position = UDim2.fromScale(0.5, 0.44)
	top.Size = UDim2.fromScale(0.78, 0.78)
	top.BackgroundColor3 = color
	top.Parent = base
	Instance.new("UICorner", top).CornerRadius = UDim.new(1, 0)
	local shine = Instance.new("Frame")
	shine.Position = UDim2.fromScale(0.22, 0.16)
	shine.Size = UDim2.fromScale(0.3, 0.2)
	shine.BackgroundColor3 = Color3.new(1, 1, 1)
	shine.BackgroundTransparency = 0.35
	shine.Parent = top
	Instance.new("UICorner", shine).CornerRadius = UDim.new(1, 0)
	return base
end

function Logo.Build(parent)
	local root = Instance.new("Frame")
	root.Name = "ButtonBuddiesLogo"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.Parent = parent
	words(root, "BUTTON", 0.3, 0.42, Color3.fromRGB(255, 240, 140), Color3.fromRGB(255, 150, 40))
	words(root, "BUDDIES", 0.72, 0.42, Color3.fromRGB(170, 240, 255), Color3.fromRGB(90, 150, 255))
	button(root, 0.06, Color3.fromRGB(255, 80, 80))
	button(root, 0.94, Color3.fromRGB(80, 230, 120))
	return root
end

return Logo

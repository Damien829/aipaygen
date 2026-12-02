-- The SMASH logo drawn with UI pieces (no image needed), so it ALWAYS shows: on the loading screen
-- and over the lobby, even when an uploaded logo image can't load for a player.
-- Same look as the original starburst logos: a two-layer spiky star behind bold, slanted
-- "SMASH" letters with a gold-to-orange fill and a thick dark outline. Three color themes.
local LogoArt = {}

LogoArt.Themes = {
	{ Outer = Color3.fromRGB(60, 230, 255), Inner = Color3.fromRGB(120, 60, 225), Top = Color3.fromRGB(255, 236, 140), Bottom = Color3.fromRGB(255, 140, 20), Edge = Color3.fromRGB(34, 14, 60) }, -- gold
	{ Outer = Color3.fromRGB(255, 230, 70), Inner = Color3.fromRGB(30, 110, 255), Top = Color3.fromRGB(220, 250, 255), Bottom = Color3.fromRGB(60, 200, 255), Edge = Color3.fromRGB(10, 20, 60) }, -- electric
	{ Outer = Color3.fromRGB(255, 200, 60), Inner = Color3.fromRGB(220, 40, 30), Top = Color3.fromRGB(255, 245, 170), Bottom = Color3.fromRGB(255, 110, 20), Edge = Color3.fromRGB(60, 10, 10) }, -- fire
}

local FONT = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy, Enum.FontStyle.Italic)

-- A spiky burst: a square core plus long thin rays at 15-degree steps (24 sharp points).
local function star(parent, size, color, z, name)
	local holder = Instance.new("Frame")
	holder.Name = name
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromScale(size, size)
	holder.BackgroundTransparency = 1
	holder.ZIndex = z
	holder.Parent = parent
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.Parent = holder
	for i = 0, 1 do
		local square = Instance.new("Frame")
		square.AnchorPoint = Vector2.new(0.5, 0.5)
		square.Position = UDim2.fromScale(0.5, 0.5)
		square.Size = UDim2.fromScale(0.56, 0.56)
		square.Rotation = i * 45
		square.BackgroundColor3 = color
		square.BorderSizePixel = 0
		square.ZIndex = z
		square.Parent = holder
	end
	for i = 0, 11 do
		local ray = Instance.new("Frame")
		ray.AnchorPoint = Vector2.new(0.5, 0.5)
		ray.Position = UDim2.fromScale(0.5, 0.5)
		ray.Size = UDim2.fromScale(i % 2 == 0 and 0.1 or 0.07, i % 2 == 0 and 1 or 0.82)
		ray.Rotation = i * 15 + 7.5
		ray.BackgroundColor3 = color
		ray.BorderSizePixel = 0
		ray.ZIndex = z
		ray.Parent = holder
		-- Fade the ends so each ray tapers to a soft point (no blocky tips).
		local taper = Instance.new("UIGradient")
		taper.Rotation = 90
		taper.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.2, 0),
			NumberSequenceKeypoint.new(0.8, 0),
			NumberSequenceKeypoint.new(1, 1),
		})
		taper.Parent = ray
	end
	return holder
end

-- Builds the logo inside `parent` (fills it). Returns the root frame and a setTheme(index) function.
function LogoArt.Build(parent, themeIndex)
	local root = Instance.new("Frame")
	root.Name = "SmashLogoArt"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.Parent = parent
	local outer = star(root, 1.05, Color3.new(1, 1, 1), 1, "Outer")
	local inner = star(root, 0.88, Color3.new(1, 1, 1), 2, "Inner")
	local function letters(name, offset, z)
		local t = Instance.new("TextLabel")
		t.Name = name
		t.AnchorPoint = Vector2.new(0.5, 0.5)
		t.Position = UDim2.new(0.5, offset, 0.5, offset)
		t.Size = UDim2.fromScale(1.25, 0.5) -- wider than the burst, like the original logo
		t.BackgroundTransparency = 1
		t.Text = "SMASH"
		t.FontFace = FONT
		t.TextScaled = true
		t.ZIndex = z
		t.Parent = root
		return t
	end
	local shadow = letters("Shadow", 6, 3)
	local word = letters("Word", 0, 4)
	word.TextColor3 = Color3.new(1, 1, 1)
	local fill = Instance.new("UIGradient")
	fill.Rotation = 90
	fill.Parent = word
	local edge = Instance.new("UIStroke")
	edge.Thickness = 5
	edge.LineJoinMode = Enum.LineJoinMode.Round
	edge.Parent = word
	local shadowEdge = Instance.new("UIStroke")
	shadowEdge.Thickness = 5
	shadowEdge.Parent = shadow
	-- Outline thickness follows the logo's size on screen.
	local function fit()
		local h = root.AbsoluteSize.Y
		edge.Thickness = math.clamp(h * 0.018, 2, 9)
		shadowEdge.Thickness = edge.Thickness
	end
	root:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	local function setTheme(index)
		local th = LogoArt.Themes[((index or 1) - 1) % #LogoArt.Themes + 1]
		for _, sq in outer:GetChildren() do
			if sq:IsA("Frame") then
				sq.BackgroundColor3 = th.Outer
			end
		end
		for _, sq in inner:GetChildren() do
			if sq:IsA("Frame") then
				sq.BackgroundColor3 = th.Inner
			end
		end
		fill.Color = ColorSequence.new(th.Top, th.Bottom)
		edge.Color = th.Edge
		shadow.TextColor3 = th.Edge
		shadowEdge.Color = th.Edge
	end
	setTheme(themeIndex)
	return root, setTheme
end

return LogoArt

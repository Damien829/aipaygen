-- The "BUTTON BUDDIES" logo, matching the store art (logo.png): two rows of chunky letters, each its own
-- candy colour (light on top, deeper below), dark outline, all sitting on a purple sticker backdrop.
-- Drawn with UI pieces so it always shows. If IMAGE is set to an uploaded copy of logo.png, that picture
-- is shown instead once it has loaded (the drawn one stays as the fallback).
local ContentProvider = game:GetService("ContentProvider")

local Logo = {}

Logo.IMAGE = "" -- e.g. "rbxassetid://123" once logo.png is uploaded as a Decal/Image

local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
local INK = Color3.fromRGB(32, 14, 64)
local PURPLE = Color3.fromRGB(86, 52, 200)
local RIM = Color3.fromRGB(150, 120, 255)

-- { top (light), bottom (deep) } per letter, same order as the store art.
local PINK = { Color3.fromRGB(255, 196, 220), Color3.fromRGB(255, 80, 130) }
local ORANGE = { Color3.fromRGB(255, 226, 180), Color3.fromRGB(255, 160, 40) }
local YELLOW = { Color3.fromRGB(255, 246, 190), Color3.fromRGB(255, 214, 50) }
local GREEN = { Color3.fromRGB(190, 240, 200), Color3.fromRGB(60, 200, 100) }
local BLUE = { Color3.fromRGB(190, 225, 255), Color3.fromRGB(60, 160, 255) }
local VIOLET = { Color3.fromRGB(225, 205, 255), Color3.fromRGB(160, 100, 255) }
local ROWS = {
	{ Text = "BUTTON", Y = 0.29, Colors = { PINK, ORANGE, YELLOW, GREEN, BLUE, VIOLET } },
	{ Text = "BUDDIES", Y = 0.71, Colors = { PINK, ORANGE, YELLOW, GREEN, BLUE, VIOLET, PINK } },
}
local TILT = { -4, 3, -2, 4, -3, 2, -4 }

local function corner(parent, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius or UDim.new(0.3, 0)
	c.Parent = parent
end

local function letter(parent, char, x, y, w, h, colors, tilt)
	local shadow = Instance.new("TextLabel")
	shadow.AnchorPoint = Vector2.new(0.5, 0.5)
	shadow.Position = UDim2.fromScale(x, y + 0.03)
	shadow.Size = UDim2.fromScale(w, h)
	shadow.Rotation = tilt
	shadow.BackgroundTransparency = 1
	shadow.FontFace = FONT
	shadow.TextScaled = true
	shadow.Text = char
	shadow.TextColor3 = INK
	shadow.Parent = parent
	local word = shadow:Clone()
	word.Position = UDim2.fromScale(x, y)
	word.TextColor3 = Color3.new(1, 1, 1)
	word.Parent = parent
	local fill = Instance.new("UIGradient")
	fill.Rotation = 90
	fill.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, colors[1]),
		ColorSequenceKeypoint.new(0.45, colors[1]),
		ColorSequenceKeypoint.new(0.55, colors[2]),
		ColorSequenceKeypoint.new(1, colors[2]),
	})
	fill.Parent = word
	local edge = Instance.new("UIStroke")
	edge.Color = INK
	edge.LineJoinMode = Enum.LineJoinMode.Round
	edge.Parent = word
	return edge
end

local function drawn(root)
	-- Purple sticker backdrop, one per row (like the art).
	for _, row in ROWS do
		local back = Instance.new("Frame")
		back.AnchorPoint = Vector2.new(0.5, 0.5)
		back.Position = UDim2.fromScale(0.5, row.Y)
		back.Size = UDim2.fromScale(#row.Text * 0.135, 0.46)
		back.BackgroundColor3 = PURPLE
		back.Parent = root
		corner(back)
		local rim = Instance.new("UIStroke")
		rim.Color = RIM
		rim.Thickness = 3
		rim.Parent = back
	end
	local edges = {}
	for _, row in ROWS do
		local n = #row.Text
		local step = 0.125
		local start = 0.5 - step * (n - 1) / 2
		for i = 1, n do
			table.insert(edges, letter(root, row.Text:sub(i, i), start + (i - 1) * step, row.Y, 0.14, 0.42, row.Colors[i], TILT[i]))
		end
	end
	local function fit()
		local t = math.clamp(root.AbsoluteSize.Y * 0.022, 2, 8)
		for _, e in edges do
			e.Thickness = t
		end
	end
	root:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
end

function Logo.Build(parent)
	local root = Instance.new("Frame")
	root.Name = "ButtonBuddiesLogo"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.Parent = parent
	local art = Instance.new("Frame")
	art.Name = "Drawn"
	art.Size = UDim2.fromScale(1, 1)
	art.BackgroundTransparency = 1
	art.Parent = root
	drawn(art)
	if Logo.IMAGE ~= "" then
		local image = Instance.new("ImageLabel")
		image.Name = "Picture"
		image.Size = UDim2.fromScale(1, 1)
		image.BackgroundTransparency = 1
		image.ScaleType = Enum.ScaleType.Fit
		image.Image = Logo.IMAGE
		image.Visible = false
		image.Parent = root
		task.spawn(function()
			ContentProvider:PreloadAsync({ image })
			if image.IsLoaded then
				image.Visible = true
				art.Visible = false
			end
		end)
	end
	return root
end

return Logo

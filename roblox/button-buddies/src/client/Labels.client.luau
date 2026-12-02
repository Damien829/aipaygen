-- Floating button labels, tidied: only the button nearest to you shows its label, on a dark pill so it
-- reads on any background. Nobody's name tag gets covered: when someone stands on a button, its label
-- lifts higher, above their head and name.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local styled = {}

local function style(gui)
	if styled[gui] then
		return
	end
	styled[gui] = true
	local label = gui:FindFirstChildOfClass("TextLabel")
	if not label then
		return
	end
	gui.AlwaysOnTop = false
	label.Size = UDim2.fromScale(0.8, 0.8)
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.BackgroundColor3 = Color3.fromRGB(25, 20, 45)
	label.BackgroundTransparency = 0.2
	label.TextStrokeTransparency = 1
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = label
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0.12, 0)
	pad.PaddingBottom = UDim.new(0.12, 0)
	pad.PaddingLeft = UDim.new(0.1, 0)
	pad.PaddingRight = UDim.new(0.1, 0)
	pad.Parent = label
	local rim = Instance.new("UIStroke")
	rim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	rim.Color = Color3.new(1, 1, 1)
	rim.Transparency = 0.4
	rim.Thickness = 2
	rim.Parent = label
end

-- Is any character standing on (or right next to) this button?
local function occupied(button)
	local r = button.Size.Y / 2 + 1.5
	for _, other in Players:GetPlayers() do
		local root = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
		if root then
			local d = root.Position - button.Position
			if Vector3.new(d.X, 0, d.Z).Magnitude < r and d.Y > -2 and d.Y < 8 then
				return true
			end
		end
	end
	return false
end

task.spawn(function()
	while true do
		task.wait(0.2)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local signs = {}
		for _, model in Workspace:GetChildren() do
			if model.Name:sub(1, 6) == "Tower_" then
				for _, part in model:GetChildren() do
					local gui = part.Name == "Button" and part:FindFirstChild("ButtonSign")
					if gui then
						table.insert(signs, gui)
					end
				end
			end
		end
		local nearest, best = nil, math.huge
		if root then
			for _, gui in signs do
				local d = (gui.Parent.Position - root.Position).Magnitude
				if d < best then
					nearest, best = gui, d
				end
			end
		end
		for _, gui in signs do
			style(gui)
			gui.Enabled = gui == nearest and best < 60
			if gui.Enabled then
				-- Someone on it: float the label well above their head and name tag.
				gui.StudsOffset = Vector3.new(0, occupied(gui.Parent) and 10.5 or 4.5, 0)
			end
		end
	end
end)

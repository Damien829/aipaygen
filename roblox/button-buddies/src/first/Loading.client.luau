-- Loading screen: the drawn logo bounces in over a soft sky gradient, with a tip and "Loading %".
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Logo = require(script.Parent:WaitForChild("Logo"))

local TIPS = {
	"Tip: one buddy holds the button, the other crosses!",
	"Tip: helping a buddy cross gives you MORE stars.",
	"Tip: fell in the goo? You pop back at your last checkpoint.",
	"Tip: stand on the team-up pad with a friend to be buddies.",
}

local player = Players.LocalPlayer
player:SetAttribute("Loading", true)
pcall(function()
	ReplicatedFirst:RemoveDefaultLoadingScreen()
end)

local gui = Instance.new("ScreenGui")
gui.Name = "BBLoading"
gui.IgnoreGuiInset = true
gui.DisplayOrder = 100
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local bg = Instance.new("Frame")
bg.Size = UDim2.fromScale(1, 1)
bg.BackgroundColor3 = Color3.new(1, 1, 1)
bg.BorderSizePixel = 0
bg.Parent = gui
local grad = Instance.new("UIGradient")
grad.Rotation = 90
grad.Color = ColorSequence.new(Color3.fromRGB(120, 200, 255), Color3.fromRGB(255, 190, 230))
grad.Parent = bg

local holder = Instance.new("Frame")
holder.AnchorPoint = Vector2.new(0.5, 0.5)
holder.Position = UDim2.fromScale(0.5, 0.42)
holder.Size = UDim2.fromScale(0.7, 0.42)
holder.BackgroundTransparency = 1
holder.Parent = bg
local limit = Instance.new("UISizeConstraint")
limit.MaxSize = Vector2.new(900, 380)
limit.Parent = holder
local scale = Instance.new("UIScale")
scale.Scale = 0.2
scale.Parent = holder
Logo.Build(holder)

local function label(text, position, size)
	local l = Instance.new("TextLabel")
	l.AnchorPoint = Vector2.new(0.5, 1)
	l.Position = position
	l.Size = size
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextStrokeTransparency = 0.3
	l.Text = text
	l.Parent = bg
	return l
end
label(TIPS[math.random(1, #TIPS)], UDim2.new(0.5, 0, 1, -70), UDim2.new(0.8, 0, 0, 36))
local percent = label("Loading 0%", UDim2.new(0.5, 0, 1, -20), UDim2.new(0.4, 0, 0, 40))

TweenService:Create(scale, TweenInfo.new(0.6, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()

local progress = 0
task.spawn(function()
	pcall(ContentProvider.PreloadAsync, ContentProvider, { holder })
	progress = 30
	if not game:IsLoaded() then
		game.Loaded:Wait()
	end
	progress = 60
	Workspace:WaitForChild("Lobby", 30)
	progress = 85
	if not player.Character then
		player.CharacterAdded:Wait()
	end
	progress = 100
end)

local shown, started = 0, os.clock()
while true do
	shown += (progress - shown) * 0.12
	percent.Text = "Loading " .. math.floor(shown + 0.5) .. "%"
	if (progress >= 100 and shown > 99 and os.clock() - started > 2.5) or os.clock() - started > 40 then
		break
	end
	holder.Rotation = math.sin(os.clock() * 2) * 2
	task.wait()
end
for _, d in gui:GetDescendants() do
	if d:IsA("GuiObject") then
		TweenService:Create(d, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
		if d:IsA("TextLabel") then
			TweenService:Create(d, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	elseif d:IsA("UIStroke") then
		TweenService:Create(d, TweenInfo.new(0.4), { Transparency = 1 }):Play()
	end
end
task.wait(0.45)
player:SetAttribute("Loading", false)
gui:Destroy()

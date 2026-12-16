-- Branded loading screen, shown on every join (runs from ReplicatedFirst, before anything else loads).
-- The SMASH logo slams in (squash and stretch, screen shake, flash, sparks, a shine sweep), then
-- pulses gently over slowly turning rays while the game loads, with a tip and "Loading %".
-- Three logo colors take turns: the server saves which one you saw last (player attribute LogoIndex).
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local LOGOS = { -- gold, electric, fire (marketing/logo/)
	"rbxassetid://84202687968107",
	"rbxassetid://129090432620615",
	"rbxassetid://116880049952536",
}
-- The same logo drawn with UI pieces: shown unless the image really loads (some players never get
-- uploaded images, and then the loading screen had no logo at all).
local LogoArt = require(script.Parent:WaitForChild("LogoArt"))
local THEMES = { -- background top, background bottom, ray color
	{ Color3.fromRGB(70, 30, 120), Color3.fromRGB(15, 8, 35), Color3.fromRGB(255, 200, 60) },
	{ Color3.fromRGB(20, 60, 140), Color3.fromRGB(5, 10, 35), Color3.fromRGB(90, 220, 255) },
	{ Color3.fromRGB(130, 30, 20), Color3.fromRGB(30, 5, 5), Color3.fromRGB(255, 130, 40) },
}
local TIPS = {
	"Tip: the more damage someone has, the farther they fly!",
	"Tip: knock your opponent off the stage to score a KO.",
	"Tip: mix heads, arms and legs to build your own fighter.",
	"Tip: fill your Super bar, then press it for a huge move!",
	"Tip: jump again in the air to get back to the stage.",
	"Tip: visit the Social Club to dance and play mini-games.",
}

local player = Players.LocalPlayer
player:SetAttribute("JoinClock", os.clock())
player:SetAttribute("Loading", true)
pcall(function()
	ReplicatedFirst:RemoveDefaultLoadingScreen()
end)

local gui = Instance.new("ScreenGui")
gui.Name = "SmashLoading"
gui.IgnoreGuiInset = true
gui.DisplayOrder = 100
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

-- Draw immediately, using a local theme until the server picks one.
local index = math.clamp(tonumber(player:GetAttribute("LogoIndex")) or (os.time() % 3 + 1), 1, 3)
local theme = THEMES[index]

local bg = Instance.new("Frame")
bg.Size = UDim2.fromScale(1, 1)
bg.BackgroundColor3 = Color3.new(1, 1, 1)
bg.BorderSizePixel = 0
bg.Parent = gui
local grad = Instance.new("UIGradient")
grad.Color = ColorSequence.new(theme[1], theme[2])
grad.Rotation = 90
grad.Parent = bg

-- Everything that shakes sits in one holder.
local holder = Instance.new("Frame")
holder.AnchorPoint = Vector2.new(0.5, 0.5)
holder.Position = UDim2.fromScale(0.5, 0.45)
holder.Size = UDim2.fromScale(1, 1)
holder.BackgroundTransparency = 1
holder.Parent = bg

-- Slowly turning rays behind the logo.
local rays = Instance.new("Frame")
rays.AnchorPoint = Vector2.new(0.5, 0.5)
rays.Position = UDim2.fromScale(0.5, 0.5)
rays.Size = UDim2.fromScale(0, 0)
rays.BackgroundTransparency = 1
rays.Parent = holder
for i = 1, 12 do
	local ray = Instance.new("Frame")
	ray.AnchorPoint = Vector2.new(0.5, 0.5)
	ray.Size = UDim2.fromOffset(2400, 90)
	ray.BackgroundColor3 = theme[3]
	ray.BackgroundTransparency = 0.88
	ray.BorderSizePixel = 0
	ray.Rotation = i * 15
	ray.Parent = rays
	local fade = Instance.new("UIGradient")
	fade.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) })
	fade.Parent = ray
end

local logo = Instance.new("ImageLabel")
logo.AnchorPoint = Vector2.new(0.5, 0.5)
logo.Position = UDim2.fromScale(0.5, 0.5)
logo.Size = UDim2.fromScale(0.62, 0.62)
logo.BackgroundTransparency = 1
logo.Image = LOGOS[index]
logo.ScaleType = Enum.ScaleType.Fit
logo.ImageTransparency = 1
logo.Parent = holder
local logoScale = Instance.new("UIScale")
logoScale.Scale = 3
logoScale.Parent = logo
local art, setTheme = LogoArt.Build(logo, index) -- a child of the logo, so it slams and pulses with it
local sizeLimit = Instance.new("UISizeConstraint")
sizeLimit.MaxSize = Vector2.new(900, 640)
sizeLimit.Parent = logo

-- A shine band that sweeps across the logo once it lands.
local shine = Instance.new("Frame")
shine.Size = UDim2.fromScale(1, 1)
shine.BackgroundColor3 = Color3.new(1, 1, 1)
shine.BackgroundTransparency = 0.55
shine.BorderSizePixel = 0
shine.Visible = false
shine.Parent = logo
local shineGrad = Instance.new("UIGradient")
shineGrad.Rotation = 20
shineGrad.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.45, 1),
	NumberSequenceKeypoint.new(0.5, 0.2),
	NumberSequenceKeypoint.new(0.55, 1),
	NumberSequenceKeypoint.new(1, 1),
})
shineGrad.Offset = Vector2.new(-1, 0)
shineGrad.Parent = shine

local flash = Instance.new("Frame")
flash.Size = UDim2.fromScale(1, 1)
flash.BackgroundColor3 = Color3.new(1, 1, 1)
flash.BackgroundTransparency = 1
flash.BorderSizePixel = 0
flash.ZIndex = 5
flash.Parent = bg

local function label(props)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.GothamBlack
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextStrokeTransparency = 0.3
	l.TextScaled = true
	for k, v in props do
		l[k] = v
	end
	l.Parent = bg
	return l
end
local tip = label({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -70), Size = UDim2.new(0.8, 0, 0, 34), Text = TIPS[math.random(1, #TIPS)], TextTransparency = 1 })
local percent = label({ AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -24, 1, -20), Size = UDim2.fromOffset(260, 40), Text = "Loading 0%", TextXAlignment = Enum.TextXAlignment.Right })

local function sparks()
	for i = 1, 16 do
		local s = Instance.new("Frame")
		s.AnchorPoint = Vector2.new(0.5, 0.5)
		s.Position = UDim2.fromScale(0.5, 0.5)
		s.Size = UDim2.fromOffset(14, 14)
		s.Rotation = 45
		s.BackgroundColor3 = i % 2 == 0 and theme[3] or Color3.new(1, 1, 1)
		s.BorderSizePixel = 0
		s.Parent = holder
		local a = (i / 16) * math.pi * 2 + math.random() * 0.3
		local r = math.random(260, 420)
		TweenService:Create(s, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.new(0.5, math.cos(a) * r, 0.5, math.sin(a) * r),
			Size = UDim2.fromOffset(2, 2),
			BackgroundTransparency = 1,
		}):Play()
		task.delay(0.6, function()
			s:Destroy()
		end)
	end
end

-- The intro: slam, squash, shake, flash, sparks, then the shine.
local landed = false
local fading = false
task.spawn(function()
	task.wait(0.25)
	if fading then return end
	TweenService:Create(logo, TweenInfo.new(0.18), { ImageTransparency = 0 }):Play() -- (no-op while the drawn logo is shown)
	local slam = TweenService:Create(logoScale, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.86 })
	slam:Play()
	slam.Completed:Wait()
	if fading then return end
	flash.BackgroundTransparency = 0.25
	TweenService:Create(flash, TweenInfo.new(0.35), { BackgroundTransparency = 1 }):Play()
	sparks()
	TweenService:Create(logoScale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	local t0 = os.clock()
	while not fading and os.clock() - t0 < 0.3 do -- screen shake
		local k = 1 - (os.clock() - t0) / 0.3
		holder.Position = UDim2.new(0.5, (math.random() - 0.5) * 30 * k, 0.45, (math.random() - 0.5) * 22 * k)
		task.wait()
	end
	holder.Position = UDim2.fromScale(0.5, 0.45)
	if fading then return end
	TweenService:Create(tip, TweenInfo.new(0.4), { TextTransparency = 0 }):Play()
	shine.Visible = true
	TweenService:Create(shineGrad, TweenInfo.new(0.7, Enum.EasingStyle.Sine), { Offset = Vector2.new(1, 0) }):Play()
	task.wait(0.7)
	if fading then return end
	shine.Visible = false
	landed = true
end)

-- Idle: rays turn, the logo breathes.
local idle = RunService.RenderStepped:Connect(function()
	rays.Rotation = (os.clock() * 6) % 360
	if landed then
		logoScale.Scale = 1 + math.sin(os.clock() * 3) * 0.025
	end
end)

-- Progress: game loaded -> lobby built -> your fighter -> your profile.
local progress = 0
local function setProgress(p)
	progress = math.max(progress, p)
end
task.spawn(function()
	-- The drawn logo is used for everyone: uploaded images can show as a broken picture for some
	-- players, the drawn one never does. (LOGOS stays for reference.)
	logo.Image = ""
	pcall(ContentProvider.PreloadAsync, ContentProvider, { art })
	setProgress(15)
	if not game:IsLoaded() then
		game.Loaded:Wait()
	end
	setProgress(45)
	Workspace:WaitForChild("Lobby", 30)
	setProgress(70)
	if not player.Character then
		player.CharacterAdded:Wait()
	end
	setProgress(88)
	local w = 0
	while player:GetAttribute("LogoIndex") == nil and w < 8 do
		w += task.wait(0.1)
	end
	setProgress(100)
end)

local started = os.clock()
local shown = 0
while true do
	local choice = tonumber(player:GetAttribute("LogoIndex"))
	if choice and THEMES[choice] and choice ~= index then
		index = choice
		theme = THEMES[index]
		setTheme(index)
		grad.Color = ColorSequence.new(theme[1], theme[2])
		for _, ray in rays:GetChildren() do
			ray.BackgroundColor3 = theme[3]
		end
	end
	shown += (progress - shown) * 0.15
	percent.Text = "Loading " .. math.floor(shown + 0.5) .. "%"
	if progress >= 100 then
		break
	end
	if os.clock() - started > 40 then
		break -- never hold anyone on the loading screen forever
	end
	task.wait()
end
percent.Text = "Loading 100%"
task.wait(0.25)
fading = true
idle:Disconnect()
local fadeTime = 0.35
for _, d in gui:GetDescendants() do
	if d:IsA("GuiObject") then
		TweenService:Create(d, TweenInfo.new(fadeTime), { BackgroundTransparency = 1 }):Play()
		if d:IsA("TextLabel") then
			TweenService:Create(d, TweenInfo.new(fadeTime), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		elseif d:IsA("ImageLabel") then
			TweenService:Create(d, TweenInfo.new(fadeTime), { ImageTransparency = 1 }):Play()
		end
	end
end
task.wait(fadeTime)
player:SetAttribute("Loading", false)
gui:Destroy()

-- The loading screen can time out before the server has loaded the profile.
if player:GetAttribute("LogoIndex") == nil then
	player:GetAttributeChangedSignal("LogoIndex"):Wait()
end
local remotes = game:GetService("ReplicatedStorage"):WaitForChild("Remotes")
remotes:WaitForChild("Track"):FireServer("LoadDone")

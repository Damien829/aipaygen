-- "Floor is Lava!" on your screen: a big, clear warning (3-2-1 banner and the stage edge flashing
-- orange) before the floor turns to lava, a reminder while it's on, and "cooled down" after.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage.Shared.Remotes)

local player = Players.LocalPlayer
local ORANGE = Color3.fromRGB(255, 120, 30)

local gui = Instance.new("ScreenGui")
gui.Name = "LavaBanner"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 9
gui.Parent = player:WaitForChild("PlayerGui")

local banner = Instance.new("TextLabel")
banner.AnchorPoint = Vector2.new(0.5, 0.5)
banner.Position = UDim2.fromScale(0.5, 0.3)
banner.Size = UDim2.fromScale(0.8, 0.14)
banner.BackgroundTransparency = 1
banner.Font = Enum.Font.GothamBlack
banner.TextScaled = true
banner.TextColor3 = Color3.fromRGB(255, 210, 60)
banner.TextStrokeColor3 = Color3.fromRGB(120, 20, 0)
banner.TextStrokeTransparency = 0
banner.Visible = false
banner.Parent = gui
local bannerScale = Instance.new("UIScale")
bannerScale.Parent = banner

local token = 0
local function show(text, seconds, color)
	token += 1
	local mine = token
	banner.Text = text
	banner.TextColor3 = color or Color3.fromRGB(255, 210, 60)
	banner.Visible = true
	bannerScale.Scale = 0.5
	TweenService:Create(bannerScale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(seconds, function()
		if token == mine then
			banner.Visible = false
		end
	end)
end

-- The flashing stage edge during the warning (local parts, gone after the countdown).
local function flashEdge(origin, half, seconds)
	if not origin or not half then
		return
	end
	local parts = {}
	local function strip(size, offset)
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Material = Enum.Material.Neon
		p.Color = ORANGE
		p.Size = size
		p.CFrame = CFrame.new(origin + offset)
		p.Parent = Workspace
		table.insert(parts, p)
	end
	strip(Vector3.new(half * 2 + 1, 0.5, 0.6), Vector3.new(0, 0.2, 8.3))
	strip(Vector3.new(half * 2 + 1, 0.5, 0.6), Vector3.new(0, 0.2, -8.3))
	strip(Vector3.new(0.6, 0.5, 17), Vector3.new(half + 0.3, 0.2, 0))
	strip(Vector3.new(0.6, 0.5, 17), Vector3.new(-half - 0.3, 0.2, 0))
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < seconds do
			local on = math.floor((os.clock() - t0) * 6) % 2 == 0
			for _, p in parts do
				p.Transparency = on and 0 or 0.85
			end
			task.wait(1 / 30)
		end
		for _, p in parts do
			p:Destroy()
		end
	end)
end

Remotes.Notify.OnClientEvent:Connect(function(msg)
	if msg.Type == "LavaWarn" then
		flashEdge(msg.Origin, msg.Half, msg.Seconds or 3)
		task.spawn(function()
			for n = msg.Seconds or 3, 1, -1 do
				show("🔥 FLOOR IS LAVA IN " .. n .. "! 🔥", 1)
				task.wait(1)
			end
		end)
	elseif msg.Type == "LavaOn" then
		show("🔥 JUMP TO A PLATFORM! 🔥", 2.2, ORANGE)
	elseif msg.Type == "LavaOff" then
		show("❄️ Lava cooled down", 1.6, Color3.fromRGB(140, 220, 255))
	end
end)

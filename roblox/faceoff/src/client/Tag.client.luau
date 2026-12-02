-- Tag Team on your screen: a big TAG button (or the T key) that swaps you with your partner, a cooldown
-- ring on it, and a clear message while you rest behind the stage.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage.Shared.Remotes)

local player = Players.LocalPlayer
local inTag = false
local tagState = nil

local gui = Instance.new("ScreenGui")
gui.Name = "TagHud"
gui.ResetOnSpawn = false
gui.DisplayOrder = 6
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local button = Instance.new("TextButton")
button.AnchorPoint = Vector2.new(0, 0.5)
button.Position = UDim2.new(0, 16, 0.5, 0)
button.Size = UDim2.fromOffset(140, 84)
button.BackgroundColor3 = Color3.fromRGB(70, 200, 120)
button.Text = "🤝 TAG\n(T)"
button.TextSize = 26
button.Font = Enum.Font.GothamBlack
button.TextColor3 = Color3.new(1, 1, 1)
button.Parent = gui
local c = Instance.new("UICorner")
c.CornerRadius = UDim.new(0, 16)
c.Parent = button
local edge = Instance.new("UIStroke")
edge.Color = Color3.new(1, 1, 1)
edge.Thickness = 3
edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
edge.Parent = button

local info = Instance.new("TextLabel")
info.AnchorPoint = Vector2.new(0.5, 0)
info.Position = UDim2.new(0.5, 0, 0, 190)
info.Size = UDim2.fromOffset(620, 50)
info.BackgroundColor3 = Color3.fromRGB(16, 17, 24)
info.BackgroundTransparency = 0.15
info.TextColor3 = Color3.new(1, 1, 1)
info.Font = Enum.Font.GothamBlack
info.TextSize = 20
info.Text = ""
info.Visible = false
info.Parent = gui
local ic = Instance.new("UICorner")
ic.CornerRadius = UDim.new(0, 12)
ic.Parent = info

local function request()
	if inTag then
		Remotes.Tag:FireServer()
	end
end
button.Activated:Connect(request)
UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.T then
		request()
	end
end)

RunService.RenderStepped:Connect(function()
	if not inTag or not tagState then
		return
	end
	local wait = math.max(0, (tagState.ReadyAt or 0) - Workspace:GetServerTimeNow())
	local ready = wait <= 0 and tagState.CanTag
	button.BackgroundColor3 = ready and Color3.fromRGB(70, 200, 120) or Color3.fromRGB(90, 90, 110)
	button.Text = ready and (tagState.Benched and "🤝 TAG IN\n(T)" or "🤝 TAG\n(T)") or ("🤝 " .. math.ceil(wait) .. "s")
	button.Visible = tagState.CanTag
	info.Visible = tagState.Benched == true
	info.Text = "😮‍💨 Resting! " .. (tagState.Active or "Your partner") .. " is fighting. Tap TAG IN to jump back in."
end)

Remotes.Match.OnClientEvent:Connect(function(payload)
	inTag = payload.Mode == "Tag" and payload.Phase == "Fight"
	gui.Enabled = inTag
end)
Remotes.Notify.OnClientEvent:Connect(function(msg)
	if msg.Type == "TagState" then
		tagState = msg
	elseif msg.Type == "Results" then
		inTag = false
		gui.Enabled = false
	end
end)

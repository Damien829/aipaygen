-- One optional favorite offer per client session.
local AvatarEditorService = game:GetService("AvatarEditorService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local wins = 0
local inMatch = false
local queued = false
local resultsPendingUntil = 0

local function idle()
	if inMatch or queued or os.clock() < resultsPendingUntil
		or player:GetAttribute("Loading") or player:GetAttribute("IntroPlaying")
		or player:GetAttribute("PanelOpen") then
		return false
	end

	-- UI.client's popupFrame puts results and celebrations directly under Safe at ZIndex 30.
	local ask = player:GetAttribute("AskShowing")
	if ask and ask ~= "Favorite" then
		return false
	end
	local screen = playerGui:FindFirstChild("MixUI")
	local hud = screen and screen:FindFirstChild("Safe")
	if not hud or not screen.Enabled or not hud.Visible then
		return false
	end
	for _, child in hud:GetChildren() do
		if child:IsA("Frame") and child.ZIndex == 30 and child.Visible then
			return false
		end
	end
	return true
end

local function track(kind)
	pcall(function()
		Remotes.Track:FireServer(kind, "win2")
	end)
end

local function showCard()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Favorite"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5

	local card = Instance.new("Frame")
	card.BackgroundColor3 = Color3.fromRGB(16, 17, 24)
	card.Size = UDim2.fromOffset(244, 116)
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Parent = gui
	Instance.new("UICorner", card).CornerRadius = UDim.new(0, 12)

	local message = Instance.new("TextLabel")
	message.BackgroundTransparency = 1
	message.Position = UDim2.fromOffset(8, 2)
	message.Size = UDim2.fromOffset(228, 54)
	message.Font = Enum.Font.GothamMedium
	message.TextSize = 15
	message.TextWrapped = true
	message.TextColor3 = Color3.new(1, 1, 1)
	message.Text = "⭐ Enjoying SMASH? Tap to favorite it so you can find it fast!"
	message.Parent = card

	local function button(label, x, width, background, foreground)
		local b = Instance.new("TextButton")
		b.Position = UDim2.fromOffset(x, 60)
		b.Size = UDim2.fromOffset(width, 48)
		b.BackgroundColor3 = background
		b.TextColor3 = foreground
		b.Text = label
		b.Font = Enum.Font.GothamBold
		b.TextSize = 18
		b.Parent = card
		Instance.new("UICorner", b)
		return b
	end

	local favorite = button("FAVORITE", 8, 172, Color3.fromRGB(255, 205, 70), card.BackgroundColor3)
	local close = button("✕", 188, 48, Color3.fromRGB(54, 56, 70), message.TextColor3)
	close.Activated:Connect(function()
		gui:Destroy()
	end)
	favorite.Activated:Connect(function()
		gui:Destroy()
		if idle() then
			track("FavTap")
			pcall(function()
				AvatarEditorService:PromptSetFavorite(game.PlaceId, Enum.AvatarItemType.Asset, true)
			end)
		end
	end)
	player:SetAttribute("AskShowing", "Favorite")
	local changed = player:GetAttributeChangedSignal("AskShowing"):Connect(function()
		if player:GetAttribute("AskShowing") ~= "Favorite" then
			gui:Destroy()
		end
	end)
	gui.Parent = playerGui
	track("FavShown")
	local expires = os.clock() + 8
	while gui.Parent and idle() and os.clock() < expires do
		task.wait(0.1)
	end
	changed:Disconnect()
	gui:Destroy()
	if player:GetAttribute("AskShowing") == "Favorite" then
		player:SetAttribute("AskShowing", nil)
	end
end

Remotes.Match.OnClientEvent:Connect(function(payload)
	inMatch = payload.Phase ~= "None"
end)

Remotes.Notify.OnClientEvent:Connect(function(msg)
	if type(msg) ~= "table" then
		return
	end
	if msg.Type == "Queue" then
		queued = msg.Mode ~= nil
	elseif msg.Type == "Results" then
		-- Results open up to 1.2s after Notify. Cover that gap even on a quick return.
		resultsPendingUntil = os.clock() + 1.5
		if msg.Won ~= true or msg.Private ~= false or msg.Story or msg.Raid then
			return
		end
		wins += 1
		if wins ~= 2 then
			return
		end

		-- Inventory access may be unavailable. Avoid a second consent prompt.
		local ok, favorited = pcall(function()
			return AvatarEditorService:GetFavoriteAsync(game.PlaceId, Enum.AvatarItemType.Asset)
		end)
		if ok and favorited then
			return
		end
		-- Give PLAY AGAIN time to requeue before treating the lobby as idle.
		repeat
			while not idle() do
				task.wait(0.25)
			end
			task.wait(1)
		until idle()
		showCard()
	end
end)

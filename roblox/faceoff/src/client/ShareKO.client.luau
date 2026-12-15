-- "Share this KO": after you knock someone out (or win), take a screenshot and offer a button that opens
-- Roblox's share sheet. Shared captures can show up in Roblox Moments, where viewers tap Join to play.
-- Kept in its own script because UI.client.luau is at Luau's 200-local limit.
-- Every CaptureService / PolicyService call is wrapped in pcall: the APIs may be missing in Studio or
-- in some regions, and the game must never error because of them.
local CaptureService = game:GetService("CaptureService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)

local player = Players.LocalPlayer
local GOLD = Color3.fromRGB(255, 205, 70)
local DARK = Color3.fromRGB(16, 17, 24)
local COOLDOWN = 25 -- seconds between offers
local SHOW_FOR = 6 -- seconds the button stays up

-- Sharing allowed for this player? Unknown (nil) until the policy check finishes; false hides the feature.
local allowed = nil
task.spawn(function()
	local ok, info = pcall(function()
		return PolicyService:GetPolicyInfoForPlayerAsync(player)
	end)
	allowed = ok and type(info) == "table" and info.IsContentSharingAllowed == true
end)

local gui, button
local capture = nil
local token = 0
local lastOffer = -math.huge

local function trackShare(kind, label)
	pcall(function()
		Remotes.Track:FireServer(kind, label)
	end)
end

local function hideShare()
	button.Visible = false
	capture = nil
	if player:GetAttribute("AskShowing") == "Share" then
		player:SetAttribute("AskShowing", nil)
	end
end

local function ensureButton()
	if button then
		return button
	end
	gui = Instance.new("ScreenGui")
	gui.Name = "ShareKO"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.Parent = player:WaitForChild("PlayerGui")
	button = Instance.new("TextButton")
	button.Name = "Share"
	button.Font = Enum.Font.GothamBold
	button.TextScaled = true
	Instance.new("UITextSizeConstraint", button).MaxTextSize = 20
	button.TextSize = 20
	button.TextColor3 = DARK
	button.BackgroundColor3 = GOLD
	-- Mid-left clears the expanding KO splash, bottom-left feed, and right-side fight controls.
	button.AnchorPoint = Vector2.new(0, 0.5)
	-- Leave the centre clear even for the unscaled 440px celebration.
	local function fit()
		local popup = player:GetAttribute("WinPopup")
		local width = popup and math.min(220, (gui.AbsoluteSize.X - 440) / 2 - 24) or 220
		button.Position = UDim2.new(0, 16, popup and 0.4 or 0.52, 0)
		button.Size = UDim2.fromOffset(math.max(0, width), 50)
		if button.Visible and width < 120 then
			hideShare()
		end
	end
	button.Visible = false
	player:GetAttributeChangedSignal("WinPopup"):Connect(fit)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	player:GetAttributeChangedSignal("AskShowing"):Connect(function()
		if button.Visible and player:GetAttribute("AskShowing") ~= "Share" then
			hideShare()
		end
	end)
	button.Parent = gui
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 12)
	c.Parent = button
	local s = Instance.new("UIStroke")
	s.Color = Color3.fromRGB(120, 90, 20)
	s.Thickness = 2.5
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = button
	button.Activated:Connect(function()
		local shot = capture
		hideShare()
		local label = button.Text:match("%S+$")
		trackShare("ShareTap", label)
		if not shot then
			return
		end
		pcall(function()
			CaptureService:PromptShareCapture(Content.fromObject(shot), "", function()
				trackShare("ShareAccepted", label)
			end, function() end)
		end)
	end)
	return button
end

local function offerShareCapture(label: string?)
	if allowed ~= true then
		return
	end
	if os.clock() - lastOffer < COOLDOWN then
		return
	end
	lastOffer = os.clock()
	task.delay(0.4, function() -- let the KO splash land on screen first
		pcall(function()
			CaptureService:TakeScreenshotCaptureAsync(function(result, shot)
				if result ~= Enum.ScreenshotCaptureResult.Success or not shot then
					return
				end
				local b = ensureButton()
				if player:GetAttribute("AskShowing") == "Invite" or b.Size.X.Offset < 120 then
					return
				end
				player:SetAttribute("AskShowing", "Share")
				capture = shot
				b.Text = label or "📸 Share this KO"
				b.Visible = true
				trackShare("ShareShown", b.Text:match("%S+$"))
				token += 1
				local mine = token
				task.delay(SHOW_FOR, function()
					if token == mine then
						hideShare()
					end
				end)
			end, { UICaptureMode = Enum.UICaptureMode.All })
		end)
	end)
end

Remotes.Notify.OnClientEvent:Connect(function(msg)
	if type(msg) ~= "table" then
		return
	end
	if msg.Type == "KO" then
		-- Only when someone else got knocked out (not you), and not in the tutorial dummy round.
		if msg.Model ~= nil and msg.Model ~= player.Character and msg.Name ~= "Dummy" then
			offerShareCapture()
		end
	elseif msg.Type == "Results" and msg.Won == true and (msg.Story == true or msg.Raid == true) then
		offerShareCapture("📸 Share this win")
	elseif msg.Type == "Winner" then
		-- Only the winner gets the offer.
		if msg.Name == player.DisplayName or msg.Name == player.Name then
			offerShareCapture()
		end
	end
end)

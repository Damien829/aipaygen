local player = game:GetService("Players").LocalPlayer
local shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(shared.Config)
local Remotes = require(shared.Remotes)
local QuickBuild = require(shared.QuickBuild)
local fighters = QuickBuild.fighters(Config)
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local function show()
	local gui = Instance.new("ScreenGui")
	gui.Name = "QuickBuild"
	gui.DisplayOrder = 55
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")

	local ink = Color3.fromRGB(18, 21, 46)
	local idle = Color3.fromRGB(56, 62, 99)
	local gold = Color3.fromRGB(255, 213, 67)
	local white = Color3.new(1, 1, 1)
	local function box(class, parent, x, y, w, h, color)
		local item = Instance.new(class)
		item.Position = UDim2.fromScale(x, y)
		item.Size = UDim2.fromScale(w, h)
		item.BackgroundColor3 = color
		item.BorderSizePixel = 0
		item.Parent = parent
		Instance.new("UICorner", item).CornerRadius = UDim.new(0, 12)
		return item
	end
	local card = box("Frame", gui, 0, 0, 1, 1, ink)
	card.Active = true
	card.BackgroundTransparency = 0.06
	local bounds = Instance.new("UISizeConstraint", card)
	bounds.MinSize = Vector2.new(245, 248)
	bounds.MaxSize = Vector2.new(490, 330)
	local function label(value, x, y, w, h, size, button)
		local item = box(button and "TextButton" or "TextLabel", card, x, y, w, h, idle)
		item.Text = value
		item.TextScaled = true
		item.TextColor3 = white
		item.Font = Enum.Font.GothamBold
		Instance.new("UITextSizeConstraint", item).MaxTextSize = size
		if not button then item.BackgroundTransparency = 1 end
		return item
	end
	label("QUICK BUILD", 0.04, 0.01, 0.66, 0.13, 26)
	local timer = label(QuickBuild.Seconds .. "s", 0.76, 0.01, 0.2, 0.13, 19)
	timer.TextColor3 = gold
	local sound = Instance.new("Sound", gui)
	sound.SoundId = "rbxasset://sounds/electronicpingshort.wav"
	sound.Volume = 0.35
	local taps = 0
	local rewardAt
	local function complete()
		if not player:GetAttribute("QuickBuild") then return end
		Remotes.Track:FireServer("QuickBuildDone", taps >= 3 and "3+" or tostring(taps))
		player:SetAttribute("QuickBuild", false)
	end
	local function row(title, y, choices, equip)
		label(title, 0.02, y, 0.2, 0.23, 16)
		local width = 0.75 / #choices

		local buttons = {}
		local selected = 1
		local revision = 0
		local function highlight(index)
			for i, button in buttons do
				button.BackgroundColor3 = i == index and (choices[i].Color or gold) or idle
				button.TextColor3 = i == index and ink or white
			end
		end
		for i, choice in choices do
			local button = label(choice.Name, 0.23 + (i - 1) * width, y, width - 0.015, 0.23, 17, true)
			buttons[i] = button
			local scale = Instance.new("UIScale", button)
			button.Activated:Connect(function()
				taps += 1
				revision += 1
				local request = revision
				sound:Play()
				scale.Scale = 0.92
				TweenService:Create(scale, TweenInfo.new(0.14), { Scale = 1 }):Play()
				highlight(i)
				local ok, equipped = pcall(equip, i)
				if ok and equipped then
					selected = i
					rewardAt = nil -- The server already claimed the reward on equip.
				end
				if request == revision and gui.Parent then highlight(selected) end
			end)
		end
		highlight(selected)
	end
	row("FIGHTER", 0.18, fighters, function(i)
		return Remotes.SetCharacter:InvokeServer(fighters[i].Key)
	end)
	row("COLOR", 0.47, Config.StarterFinishes, function(i)
		return Remotes.Equip:InvokeServer("Head", Config.StartParts.Head, i)
	end)
	local fight = label("FIGHT ▶", 0.04, 0.775, 0.92, 0.19, 24, true)
	fight.BackgroundColor3 = gold
	fight.TextColor3 = ink
	fight.Activated:Connect(complete)

	-- Frame the live avatar above the card in portrait and beside it in landscape.
	local keyboard = game:GetService("UserInputService").InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.Escape then
			complete()
		end
	end)
	Remotes.Track:FireServer("QuickBuildShown")
	local shown = os.clock()
	local deadline = QuickBuild.deadline(shown)
	rewardAt = QuickBuild.rewardAt(shown, player:GetAttribute("JoinClock"))
	while player:GetAttribute("QuickBuild") do
		local now = os.clock()
		if rewardAt and now >= rewardAt then
			Remotes.Track:FireServer("QuickBuildReward")
			rewardAt = nil
		end
		local remaining = deadline - now
		if remaining <= 0 then complete() break end
		timer.Text = math.ceil(remaining) .. "s"
		local camera = workspace.CurrentCamera
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local wide = gui.AbsoluteSize.X > gui.AbsoluteSize.Y
		card.AnchorPoint = wide and Vector2.new(1, 0.5) or Vector2.new(0.5, 1)
		card.Position = wide and UDim2.fromScale(0.98, 0.5) or UDim2.fromScale(0.5, 0.98)
		card.Size = wide and UDim2.fromScale(0.57, 0.94) or UDim2.fromScale(0.96, 0.48)
		if camera and root then
			local origin = root.Position + Vector3.new(0, 0.5, 0)
			local view = CFrame.lookAt(origin + root.CFrame.LookVector * (wide and 9 or 12), origin)
			local viewport = camera.ViewportSize
			local depth = (view.Position - origin).Magnitude
			local units = 2 * depth * math.tan(math.rad(camera.FieldOfView / 2)) / math.max(viewport.Y, 1)
			local shift = wide and Vector3.new((viewport.X - card.AbsolutePosition.X) / 2, 0, 0)
				or Vector3.new(0, -(viewport.Y - card.AbsolutePosition.Y) / 2, 0)
			camera.CFrame = view * CFrame.new(shift * units)
		end
		RunService.RenderStepped:Wait()
	end
	keyboard:Disconnect()
	gui:Destroy()
end

if not player:GetAttribute("QuickBuild") then
	player:GetAttributeChangedSignal("QuickBuild"):Wait()
end
if player:GetAttribute("QuickBuild") then show() end

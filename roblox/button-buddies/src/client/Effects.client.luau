-- Juice: button-press sparkles, the bridge "about to vanish" shimmer, confetti and fireworks at the top,
-- emotes, quick-chat bubbles, name tags (gold for the Gold Name Tag pass) and victory dances.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage.Shared.Remotes)

local player = Players.LocalPlayer
local fx = Instance.new("Folder")
fx.Name = "BBFX"
fx.Parent = Workspace

local function sound(id, position, speed, volume)
	local holder = Instance.new("Part")
	holder.Anchored = true
	holder.CanCollide = false
	holder.Transparency = 1
	holder.Size = Vector3.one
	holder.Position = position or Workspace.CurrentCamera.CFrame.Position
	holder.Parent = fx
	local s = Instance.new("Sound")
	s.SoundId = id
	s.PlaybackSpeed = speed or 1
	s.Volume = volume or 0.6
	s.RollOffMaxDistance = 120
	s.Parent = position and holder or SoundService
	s:Play()
	Debris:AddItem(holder, 3)
	if not position then
		Debris:AddItem(s, 3)
	end
end

local function burst(position, colors, count, speed)
	for i = 1, count do
		local p = Instance.new("Part")
		p.Anchored = false
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.Neon
		p.Color = colors[(i - 1) % #colors + 1]
		p.Size = Vector3.new(0.5, 0.5, 0.15)
		p.CFrame = CFrame.new(position) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
		p.AssemblyLinearVelocity = Vector3.new((math.random() - 0.5) * speed, speed * (0.6 + math.random()), (math.random() - 0.5) * speed)
		p.Parent = fx
		Debris:AddItem(p, 2.5)
	end
end

local CONFETTI = { Color3.fromRGB(255, 120, 190), Color3.fromRGB(255, 220, 80), Color3.fromRGB(120, 220, 255), Color3.fromRGB(140, 240, 140), Color3.fromRGB(200, 150, 255) }

-- Bridges about to vanish shimmer (blink) so nobody is surprised.
RunService.RenderStepped:Connect(function()
	local t = os.clock()
	for _, tile in CollectionService:GetTagged("BBBridge") do
		if tile:GetAttribute("Fading") then
			tile.LocalTransparencyModifier = 0.5 + 0.5 * math.sin(t * 14)
		elseif tile.LocalTransparencyModifier ~= 0 then
			tile.LocalTransparencyModifier = 0
		end
	end
end)

-- Name tags: big and readable; gold for the Gold Name Tag pass, a heart for Supporters.
local function tag(character)
	local owner = Players:GetPlayerFromCharacter(character)
	local head = character:WaitForChild("Head", 10)
	if not owner or not head or head:FindFirstChild("BBTag") then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "BBTag"
	gui.Size = UDim2.fromScale(6, 1.4) -- sized in studs: shrinks with distance, never covers the top bar
	gui.StudsOffset = Vector3.new(0, 2.6, 0)
	gui.MaxDistance = 80
	gui.Adornee = head
	local l = Instance.new("TextLabel")
	l.Size = UDim2.fromScale(1, 1)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.TextStrokeTransparency = 0.2
	l.Parent = gui
	local function update()
		local gold = character:GetAttribute("GoldTag")
		l.TextColor3 = gold and Color3.fromRGB(255, 215, 70) or Color3.new(1, 1, 1)
		l.Text = (character:GetAttribute("Supporter") and "💖 " or "") .. owner.DisplayName
	end
	update()
	character:GetAttributeChangedSignal("GoldTag"):Connect(update)
	character:GetAttributeChangedSignal("Supporter"):Connect(update)
	gui.Parent = head
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
end
local function watch(p)
	p.CharacterAdded:Connect(tag)
	if p.Character then
		task.spawn(tag, p.Character)
	end
end
for _, p in Players:GetPlayers() do
	watch(p)
end
Players.PlayerAdded:Connect(watch)

-- Victory dances (your own character; it replicates because you own it).
local function dance(kind)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then
		return
	end
	if kind == "Hop" then
		for _ = 1, 3 do
			humanoid.Jump = true
			task.wait(0.55)
		end
		return
	end
	humanoid.Jump = kind ~= "Spin"
	local start = root.CFrame
	local t0 = os.clock()
	local duration = 0.9
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local k = math.min((os.clock() - t0) / duration, 1)
		local pos = root.Position
		local base = CFrame.new(pos) * (start - start.Position)
		if kind == "Spin" or kind == "Twirl" then
			root.CFrame = base * CFrame.Angles(0, k * math.pi * 4, 0)
		elseif kind == "Flip" then
			root.CFrame = base * CFrame.Angles(-k * math.pi * 2, 0, 0)
		end
		if k >= 1 then
			conn:Disconnect()
			root.CFrame = CFrame.new(root.Position) * (start - start.Position)
		end
	end)
end

Remotes.Notify.OnClientEvent:Connect(function(msg)
	local t = msg.Type
	if t == "Press" then
		burst(msg.Position + Vector3.new(0, 1, 0), { Color3.fromRGB(120, 255, 160), Color3.new(1, 1, 1) }, 8, 14)
		sound("rbxasset://sounds/electronicpingshort.wav", msg.Position, 1.8, 0.5)
	elseif t == "Confetti" then
		burst(msg.Position + Vector3.new(0, 3, 0), CONFETTI, 60, 40)
		sound("rbxasset://sounds/electronicpingshort.wav", msg.Position, 1.2, 0.8)
	elseif t == "Finish" then
		task.spawn(dance, msg.Dance)
		if msg.Fireworks then
			for i = 1, 4 do
				task.delay(i * 0.4, function()
					local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
					if root then
						burst(root.Position + Vector3.new(math.random(-8, 8), 14, math.random(-8, 8)), CONFETTI, 30, 30)
					end
				end)
			end
		end
	elseif t == "Emote" then
		local humanoid = msg.Model and msg.Model:FindFirstChildOfClass("Humanoid")
		local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
		if animator then
			local anim = Instance.new("Animation")
			anim.AnimationId = "rbxassetid://" .. msg.Anim
			local ok, track = pcall(animator.LoadAnimation, animator, anim)
			if ok and track then
				track:Play()
				task.delay(3, function()
					track:Stop(0.3)
				end)
			end
		end
	elseif t == "Bubble" then
		local head = msg.Model and msg.Model:FindFirstChild("Head")
		if head then
			local old = head:FindFirstChild("BBBubble")
			if old then
				old:Destroy()
			end
			local gui = Instance.new("BillboardGui")
			gui.Name = "BBBubble"
			gui.Size = UDim2.fromOffset(220, 60)
			gui.StudsOffset = Vector3.new(0, 5, 0)
			gui.MaxDistance = 100
			gui.AlwaysOnTop = true
			gui.Adornee = head
			local l = Instance.new("TextLabel")
			l.Size = UDim2.fromScale(1, 1)
			l.BackgroundColor3 = Color3.new(1, 1, 1)
			l.TextColor3 = Color3.fromRGB(60, 40, 90)
			l.Font = Enum.Font.FredokaOne
			l.TextScaled = true
			l.Text = msg.Text
			l.Parent = gui
			Instance.new("UICorner", l).CornerRadius = UDim.new(0, 16)
			local scale = Instance.new("UIScale")
			scale.Scale = 0.3
			scale.Parent = l
			gui.Parent = head
			TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			sound("rbxasset://sounds/electronicpingshort.wav", head.Position, 2.2, 0.4)
			Debris:AddItem(gui, 3)
		end
	end
end)

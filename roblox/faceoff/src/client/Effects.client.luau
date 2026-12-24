-- Local visual effects: hit sparks, KO blasts, spinning part displays, rainbow paint,
-- Star Road tiles lighting up, and prompt labels that match what you own.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
task.spawn(require(ReplicatedStorage.Shared.Prices).Apply) -- shop labels show the real live price
local Format = require(ReplicatedStorage.Shared.Format)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local state = nil
local localPlayer = game:GetService("Players").LocalPlayer

-- Light mode for tablets and phones (and low graphics settings): skip the costly screen effects
-- (depth of field, sun rays), soften bloom, and use fewer particles. Looks almost the same,
-- runs much better on older iPads.
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local function lowQuality()
	local ok, level = pcall(function()
		return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
	end)
	return ok and level > 0 and level <= 4
end
local lightFX = (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled) or lowQuality()
localPlayer:SetAttribute("LightFX", lightFX)
local function applyLightFX()
	if not localPlayer:GetAttribute("LightFX") then
		return
	end
	for _, effect in Lighting:GetChildren() do
		if effect:IsA("DepthOfFieldEffect") or effect:IsA("SunRaysEffect") then
			effect.Enabled = false
		elseif effect:IsA("BloomEffect") then
			effect.Intensity = math.min(effect.Intensity, 0.2)
		end
	end
end
applyLightFX()
Lighting.ChildAdded:Connect(function()
	task.defer(applyLightFX)
end)

-- Getting hit: a red flash around the screen edge, stronger for harder hits.
local hurtGui = Instance.new("ScreenGui")
hurtGui.Name = "MixHurt"
hurtGui.IgnoreGuiInset = true
hurtGui.ResetOnSpawn = false
hurtGui.DisplayOrder = 5
hurtGui.Parent = localPlayer:WaitForChild("PlayerGui")
local vignette = Instance.new("ImageLabel")
vignette.Size = UDim2.fromScale(1, 1)
vignette.BackgroundTransparency = 1
vignette.Image = "rbxasset://textures/ui/TopBar/WhiteOverlayAsset.png"
vignette.ImageTransparency = 1
vignette.ImageColor3 = Color3.fromRGB(255, 30, 40)
vignette.Parent = hurtGui
local edge = Instance.new("UIStroke")
edge.Thickness = 0
edge.Color = Color3.fromRGB(255, 20, 40)
edge.Transparency = 1
edge.Parent = vignette
local function hurtFlash(power)
	local k = math.clamp(power / 150, 0.2, 1)
	edge.Thickness = 40 + 80 * k
	edge.Transparency = 0.25
	vignette.ImageTransparency = 1 - 0.18 * k
	TweenService:Create(edge, TweenInfo.new(0.35 + 0.3 * k), { Transparency = 1 }):Play()
	TweenService:Create(vignette, TweenInfo.new(0.35 + 0.3 * k), { ImageTransparency = 1 }):Play()
end

-- The struck fighter flashes white for a couple of frames (a classic fighting-game hit flash).
local function hitFlash(model)
	if not model or not model.Parent then
		return
	end
	-- White for a split second, then red as it fades, with a bright outline: unmistakable "that hurt".
	local h = Instance.new("Highlight")
	h.FillColor = Color3.new(1, 1, 1)
	h.FillTransparency = 0.05
	h.OutlineColor = Color3.fromRGB(255, 60, 60)
	h.OutlineTransparency = 0
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Parent = model
	TweenService:Create(h, TweenInfo.new(0.32, Enum.EasingStyle.Quad), { FillColor = Color3.fromRGB(255, 50, 50), FillTransparency = 1, OutlineTransparency = 1 }):Play()
	Debris:AddItem(h, 0.36)
end

local function floatText(model, text, color)
	local head = model and model:FindFirstChild("Head")
	if not head then
		return
	end
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(160, 40)
	bb.StudsOffset = Vector3.new(0, 3, 0)
	bb.AlwaysOnTop = true
	bb.Adornee = head
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBlack
	t.TextScaled = true
	t.Text = text
	t.TextColor3 = color
	t.TextStrokeTransparency = 0
	t.Parent = bb
	bb.Parent = hurtGui -- adorned to the head, shown in 3D
	TweenService:Create(bb, TweenInfo.new(0.8), { StudsOffset = Vector3.new(0, 5, 0) }):Play()
	TweenService:Create(t, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(bb, 0.85)
end

-- Your hits in a row ("2 HITS!", "3 HITS!") over the one you're hitting, and a big comic word
-- (POW! / BAM! / WHAM!) on finishers and really hard hits. Pictures-and-shouts, no reading needed.
local combo = { Victim = nil, Count = 0, At = 0 }
local lastWord = 0
local WORDS = { "POW!", "BAM!", "WHAM!", "BOOM!" }
local function comboPop(msg, power)
	local me = localPlayer.Character
	if me and msg.Attacker == me and msg.Victim then
		local t = os.clock()
		if combo.Victim == msg.Victim and t - combo.At < 1.2 then
			combo.Count += 1
		else
			combo.Victim, combo.Count = msg.Victim, 1
		end
		combo.At = t
		if combo.Count >= 2 then
			floatText(msg.Victim, combo.Count .. " HITS!", Color3.fromRGB(255, 220, 70))
		end
	end
	if (msg.Finisher or power >= 95) and os.clock() - lastWord > 0.3 and msg.Victim then
		lastWord = os.clock()
		floatText(msg.Victim, WORDS[math.random(#WORDS)], msg.Finisher and Color3.fromRGB(255, 120, 60) or Color3.fromRGB(255, 255, 255))
	end
end

local fxFolder = Instance.new("Folder")
fxFolder.Name = "LocalFX"
fxFolder.Parent = Workspace

local function sound(id, volume, speed, parent)
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume or 0.6
	s.PlaybackSpeed = speed or 1
	s.Parent = parent or SoundService
	s:Play()
	Debris:AddItem(s, 4)
end

-- A sound at a spot in the world (so hits sound like they come from where they landed).
local soundAnchor = Instance.new("Part")
soundAnchor.Name = "SoundAnchor"
soundAnchor.Anchored = true
soundAnchor.CanCollide = false
soundAnchor.CanQuery = false
soundAnchor.CanTouch = false
soundAnchor.Transparency = 1
soundAnchor.Size = Vector3.one * 0.1
soundAnchor.Parent = fxFolder
local function sfx(key, position, volumeScale, pitchScale)
	local def = Config.Sounds[key]
	if not def then
		return
	end
	local holder = soundAnchor
	if position then
		holder = soundAnchor:Clone()
		holder.Position = position
		holder.Parent = fxFolder
		Debris:AddItem(holder, 4)
	end
	local s = Instance.new("Sound")
	s.SoundId = "rbxassetid://" .. def.Id
	s.Volume = def.Volume * (volumeScale or 1)
	-- A little random pitch so the same hit twice never sounds robotic.
	s.PlaybackSpeed = def.Pitch * (pitchScale or 1) * (0.94 + math.random() * 0.12)
	s.RollOffMinDistance = 30
	s.RollOffMaxDistance = 220
	s.Parent = holder
	s:Play()
	Debris:AddItem(s, 4)
end

-- Ad billboards: players Roblox won't show ads to (kids under 13, some regions) see our own SMASH
-- poster instead of the empty Roblox logo. Only on this player's screen.
local PolicyService = game:GetService("PolicyService")
local adsAllowed = true
task.spawn(function()
	local ok, policy = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, localPlayer)
	adsAllowed = ok and policy and policy.AreAdsAllowed == true
	if adsAllowed then
		return
	end
	local tipIndex = 0
	local function poster(part)
		local ad = part:FindFirstChildOfClass("AdGui")
		if ad then
			ad:Destroy()
		end
		if part:FindFirstChild("HousePoster") then
			return
		end
		tipIndex = tipIndex % #Config.Ads.Posters + 1
		local gui = Instance.new("SurfaceGui")
		gui.Name = "HousePoster"
		gui.Face = Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 24
		gui.LightInfluence = 0
		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = Color3.fromRGB(22, 20, 40)
		bg.Parent = gui
		local grad = Instance.new("UIGradient")
		grad.Color = ColorSequence.new(Color3.fromRGB(255, 90, 160), Color3.fromRGB(80, 140, 255))
		grad.Rotation = 25
		grad.Parent = bg
		local title = Instance.new("TextLabel")
		title.BackgroundTransparency = 1
		title.Size = UDim2.fromScale(1, 0.55)
		title.Position = UDim2.fromScale(0, 0.06)
		title.Font = Enum.Font.GothamBlack
		title.TextScaled = true
		title.Text = "SMASH"
		title.TextColor3 = Color3.new(1, 1, 1)
		title.TextStrokeTransparency = 0.2
		title.Parent = bg
		local tip = Instance.new("TextLabel")
		tip.BackgroundTransparency = 1
		tip.Size = UDim2.fromScale(0.9, 0.28)
		tip.Position = UDim2.fromScale(0.05, 0.64)
		tip.Font = Enum.Font.GothamBold
		tip.TextScaled = true
		tip.TextWrapped = true
		tip.Text = Config.Ads.Posters[tipIndex]
		tip.TextColor3 = Color3.fromRGB(255, 235, 150)
		tip.TextStrokeTransparency = 0.3
		tip.Parent = bg
		gui.Parent = part
	end
	for _, part in CollectionService:GetTagged("AdSpot") do
		poster(part)
	end
	CollectionService:GetInstanceAddedSignal("AdSpot"):Connect(function(part)
		task.defer(poster, part)
	end)
end)

-- Swing sounds: every attack whooshes as it starts; weapons have their own swing.
local SWING = {}
for key in Config.ComboSound do
	SWING[key] = "Whoosh"
end
for _, key in { "Gloves", "Spring", "Hammer", "Claw" } do
	SWING[key] = "Swish"
end
for _, def in Config.Weapons do
	if def.Swing then
		SWING[def.Anim] = def.Swing
	end
end

local function burst(position, color, size, count, speed)
	if localPlayer:GetAttribute("LightFX") then
		count = math.max(3, math.floor(count * 0.5)) -- half the hit sparks on tablets
	end
	for _ = 1, count do
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.Neon
		p.Color = color
		p.Size = Vector3.one * size
		p.CFrame = CFrame.new(position)
		p.Parent = fxFolder
		local dir = Vector3.new(math.random() - 0.5, math.random() - 0.3, math.random() - 0.5)
		if dir.Magnitude < 0.01 then
			dir = Vector3.yAxis
		end
		local goal = position + dir.Unit * speed * (0.5 + math.random())
		TweenService:Create(p, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = CFrame.new(goal), Size = Vector3.one * 0.05, Transparency = 1 }):Play()
		Debris:AddItem(p, 0.4)
	end
end

local function ring(position, color, radius)
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Cylinder
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Transparency = 0.2
	p.Size = Vector3.new(0.4, 2, 2)
	p.CFrame = CFrame.new(position) * CFrame.Angles(0, math.rad(90), 0)
	p.Parent = fxFolder
	TweenService:Create(p, TweenInfo.new(0.6, Enum.EasingStyle.Quad), { Size = Vector3.new(0.4, radius * 2, radius * 2), Transparency = 1 }):Play()
	Debris:AddItem(p, 0.65)
end

-- The impact pop on every hit: a white-hot flash, a shock ring and speed streaks flying out.
-- About 4 to 10 short-lived parts per hit (half that on tablets).
local function impact(position, color, power)
	local light = localPlayer:GetAttribute("LightFX")
	local hot = color:Lerp(Color3.new(1, 1, 1), 0.6)
	local flash = Instance.new("Part")
	flash.Shape = Enum.PartType.Ball
	flash.Anchored = true
	flash.CanCollide = false
	flash.CanQuery = false
	flash.CanTouch = false
	flash.CastShadow = false
	flash.Material = Enum.Material.Neon
	flash.Color = hot
	flash.Size = Vector3.one
	flash.CFrame = CFrame.new(position)
	flash.Parent = fxFolder
	local big = math.clamp(2.5 + power / 25, 3, 9)
	TweenService:Create(flash, TweenInfo.new(0.07, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.one * big }):Play()
	task.delay(0.07, function()
		TweenService:Create(flash, TweenInfo.new(0.14), { Size = Vector3.one * big * 1.2, Transparency = 1 }):Play()
	end)
	Debris:AddItem(flash, 0.25)
	if power > 35 then
		ring(position, hot, math.clamp(3 + power / 20, 4, 10))
	end
	local streaks = math.clamp(math.floor(power / 20) + 3, 4, 9)
	if light then
		streaks = math.max(2, math.floor(streaks / 2))
	end
	for i = 1, streaks do
		local a = (i / streaks) * math.pi * 2 + math.random() * 0.6
		local dir = Vector3.new(math.cos(a), math.sin(a), 0)
		local s = Instance.new("Part")
		s.Anchored = true
		s.CanCollide = false
		s.CanQuery = false
		s.CanTouch = false
		s.CastShadow = false
		s.Material = Enum.Material.Neon
		s.Color = i % 2 == 0 and hot or color
		s.Size = Vector3.new(0.3, 0.3, 2.2 + power / 40)
		s.CFrame = CFrame.lookAt(position + dir * 1.2, position + dir * 3)
		s.Parent = fxFolder
		local reach = 4 + power / 14
		TweenService:Create(s, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = CFrame.lookAt(position + dir * reach, position + dir * (reach + 2)), Size = Vector3.new(0.05, 0.05, 0.6), Transparency = 1 }):Play()
		Debris:AddItem(s, 0.25)
	end
end

-- Launch trail: a fighter sent flying by a big hit leaves a line of smoke puffs behind them, so you can see
-- how hard (and where) they went. Really hard hits leave hot orange puffs. Ends when they slow down or land.
local trailing = {} -- [Model] = true while a trail is running
local function launchTrail(model, power, hitlag)
	local root = model and model:FindFirstChild("HumanoidRootPart")
	if not root or trailing[model] then
		return
	end
	trailing[model] = true
	local hot = power >= 130
	local step = localPlayer:GetAttribute("LightFX") and 0.1 or 0.05
	task.spawn(function()
		task.wait(hitlag or 0.1) -- the hitlag freeze, then the launch
		-- Speed from how far they really moved: someone else's fighter shows up a moment late on this screen
		-- (network delay), so wait up to half a second for the flight to start, and stop once it slows down.
		local started = os.clock()
		local last = root.Position
		local flying = false
		while root.Parent and os.clock() - started < 1.4 do
			local dt = task.wait(step)
			local speed = (root.Position - last).Magnitude / math.max(dt, 1 / 120)
			last = root.Position
			if speed > 28 then
				flying = true
			elseif flying or os.clock() - started > 0.5 then
				break
			end
			if not flying then
				continue -- not moving yet (still waiting for the launch to show up)
			end
			local puff = Instance.new("Part")
			puff.Shape = Enum.PartType.Ball
			puff.Anchored = true
			puff.CanCollide = false
			puff.CanQuery = false
			puff.CanTouch = false
			puff.CastShadow = false
			puff.Material = hot and Enum.Material.Neon or Enum.Material.SmoothPlastic
			puff.Color = hot and Color3.fromRGB(255, 150, 60) or Color3.fromRGB(235, 235, 240)
			puff.Transparency = hot and 0.2 or 0.25
			puff.Size = Vector3.one * (1.2 + math.random() * 0.6)
			puff.CFrame = CFrame.new(root.Position + Vector3.new(math.random() - 0.5, math.random() - 0.5, 0) * 0.8)
			puff.Parent = fxFolder
			TweenService:Create(puff, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.one * 2.6, Transparency = 1, Color = Color3.fromRGB(200, 200, 205) }):Play()
			Debris:AddItem(puff, 0.6)
		end
		trailing[model] = nil
	end)
end

-- Damage numbers that pop out of whoever got hit.
local function damageNumber(position, amount, power)
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.CFrame = CFrame.new(position + Vector3.new(math.random() * 2 - 1, 2.5, 0))
	anchor.Parent = fxFolder
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(170, 84) -- big and readable
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Parent = anchor
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.Text = "+" .. math.floor(amount) .. "%"
	label.TextColor3 = power > 110 and Color3.fromRGB(255, 70, 70) or (power > 60 and Color3.fromRGB(255, 190, 50) or Color3.new(1, 1, 1))
	label.TextStrokeTransparency = 0
	label.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Scale = 0.3
	scale.Parent = label
	TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = power > 110 and 1.5 or 1 }):Play()
	TweenService:Create(anchor, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = anchor.CFrame + Vector3.new(0, 4, 0) }):Play()
	task.delay(0.5, function()
		TweenService:Create(label, TweenInfo.new(0.3), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end)
	Debris:AddItem(anchor, 0.85)
end

Remotes.Notify.OnClientEvent:Connect(function(msg)
	if msg.Type == "Burn" then
		-- Lava: a fire burst, an "OUCH!" pop and the damage number (no instant KO, ever).
		local pos = msg.Position or Vector3.zero
		impact(pos, Color3.fromRGB(255, 120, 30), 70)
		burst(pos, Color3.fromRGB(255, 160, 40), 0.9, 12, 10)
		if msg.Model then
			floatText(msg.Model, "OUCH!", Color3.fromRGB(255, 150, 40))
			hitFlash(msg.Model)
			if msg.Model == localPlayer.Character then
				hurtFlash(60)
			end
		end
		if (msg.Amount or 12) > 0 then
			damageNumber(pos + Vector3.new(0, 2, 0), msg.Amount or 12, 70)
		end
		sfx("Slam", pos, 0.5, 1.2)
		return
	end
	if msg.Type == "Hit" then
		if msg.Amount then
			damageNumber(msg.Position, msg.Amount, msg.Power or 30)
		end
		local power = msg.Power or 30
		comboPop(msg, power)
		hitFlash(msg.Victim)
		if msg.Victim and msg.Victim == localPlayer.Character then
			hurtFlash(power)
		end
		impact(msg.Position, msg.Color or Color3.new(1, 1, 1), power)
		burst(msg.Position, msg.Color or Color3.new(1, 1, 1), 0.8, math.clamp(math.floor(power / 15), 4, 14), math.clamp(power / 10, 4, 14))
		-- The sound that matches the hit; harder hits are louder and a touch deeper.
		sfx(msg.Sound or "Punch", msg.Position, math.clamp(0.6 + power / 160, 0.6, 1.3), math.clamp(1.1 - power / 600, 0.85, 1.1))
		if msg.Tumble and power >= 85 and msg.Victim then
			launchTrail(msg.Victim, power, msg.Hitlag)
		end
		if power > 110 then
			ring(msg.Position, Color3.fromRGB(255, 240, 160), 8)
			sfx("Slam", msg.Position, 0.5, 0.8) -- a deep thud under the big ones
		end
	elseif msg.Type == "KO" then
		local p = msg.Position
		-- The KO effect the KO'er earned (Collection): extra colored bursts on top of the classic one.
		local fx = msg.Effect and Config.KOEffects[msg.Effect]
		if fx and fx.Colors then
			for i, color in fx.Colors do
				task.delay((i - 1) * 0.12, function()
					ring(p + Vector3.new(0, i * 1.5, 0), color, 22 + i * 6)
					burst(p, color, 1.2, 20, 30)
				end)
			end
		end
		ring(p, Color3.fromRGB(255, 60, 120), 30)
		ring(p, Color3.fromRGB(255, 220, 60), 18)
		burst(p, Color3.fromRGB(255, 120, 60), 1.4, 24, 26)
		local beam = Instance.new("Part")
		beam.Anchored = true
		beam.CanCollide = false
		beam.CanQuery = false
		beam.Material = Enum.Material.Neon
		beam.Color = Color3.fromRGB(255, 230, 120)
		beam.Size = Vector3.new(80, 3, 3)
		beam.CFrame = CFrame.new(p)
		beam.Parent = fxFolder
		TweenService:Create(beam, TweenInfo.new(0.5), { Size = Vector3.new(160, 0.2, 0.2), Transparency = 1 }):Play()
		Debris:AddItem(beam, 0.55)
		sound("rbxasset://sounds/collide.wav", 1, 0.6)
		sound("rbxasset://sounds/electronicpingshort.wav", 0.6, 0.5)
	elseif msg.Type == "Anim" then
		local swing = SWING[msg.Anim]
		local root = msg.Model and msg.Model:FindFirstChild("HumanoidRootPart")
		if swing and root then
			sfx(swing, root.Position, 0.9)
		end
	elseif msg.Type == "WeaponGrab" then
		sfx("Metal", msg.Position, 0.5, 1.4)
		if msg.Position then
			ring(msg.Position, Color3.fromRGB(255, 230, 150), 5)
		end
	elseif msg.Type == "Tired" then
		floatText(localPlayer.Character, "TIRED!", Color3.fromRGB(120, 200, 255))
		sound("rbxasset://sounds/electronicpingshort.wav", 0.4, 0.6)
	elseif msg.Type == "Super" then
		sound("rbxasset://sounds/electronicpingshort.wav", 0.9, 0.8)
		if msg.Model then
			local root = msg.Model:FindFirstChild("HumanoidRootPart")
			if root then
				ring(root.Position, msg.Color or Color3.fromRGB(255, 200, 60), 16)
				burst(root.Position, Color3.fromRGB(255, 200, 60), 0.8, 20, 18)
			end
		end
	elseif msg.Type == "StarTier" then
		sound("rbxasset://sounds/electronicpingshort.wav", 0.8, 1.6)
	end
end)

-- Spinning part displays + rainbow paint -----------------------------------------------------------------
local visible = require(ReplicatedStorage.Shared.CosmeticVisible)
-- Keep motion at 30 Hz and accumulate color time independently.
local elapsed = 0
local tagged = {}
local function keep(tag)
	tagged[tag] = CollectionService:GetTagged(tag)
	local function refresh()
		tagged[tag] = CollectionService:GetTagged(tag)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(refresh)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(refresh)
end
keep("Spin")
keep("Sweep")
keep("RainbowPart")
local colorAcc = 0
local acc = 0
RunService.RenderStepped:Connect(function(dt)
	colorAcc += dt
	acc += dt
	if acc < 1 / 30 then
		return
	end
	dt, acc = acc, 0
	elapsed += dt
	local spinAngle = elapsed * 0.8
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local eye = camera.CFrame.Position
	for _, model in tagged.Spin do
		local core = model.PrimaryPart
		if core and visible(camera, eye, core.Position) then
			local base = model:GetAttribute("BaseCFrame")
			if not base then
				model:SetAttribute("BaseCFrame", core.CFrame)
				base = core.CFrame
			end
			model:PivotTo(base * CFrame.new(0, math.sin(spinAngle * 2) * 0.3, 0) * CFrame.Angles(0, spinAngle, 0))
		end
	end
	-- Sweeping stage spotlights
	for _, rig in tagged.Sweep do
		if not visible(camera, eye, rig.Position) then continue end
		local base = rig:GetAttribute("BaseCFrame")
		if not base then
			rig:SetAttribute("BaseCFrame", rig.CFrame)
			base = rig.CFrame
		end
		local phase = rig:GetAttribute("SweepPhase") or 0
		rig.CFrame = CFrame.new(base.Position) * CFrame.Angles(0, math.sin(spinAngle * 0.7 + phase) * 0.6, 0) * (base - base.Position)
	end
	if colorAcc < 0.1 then return end
	colorAcc %= 0.1
	local hue = (elapsed * 0.25) % 1
	local color = Color3.fromHSV(hue, 0.85, 1)
	for _, part in tagged.RainbowPart do
		if visible(camera, eye, part.Position) then
			part.Color = color
		end
	end
end)

-- Star Road tiles + prompt labels follow your progress ----------------------------------------------------
local function paintTiles()
	if not state then
		return
	end
	local lobby = Workspace:FindFirstChild("Lobby")
	local road = lobby and lobby:FindFirstChild("StarRoad")
	if not road then
		return
	end
	for _, tile in road:GetChildren() do
		local tier = tile:GetAttribute("Tier")
		if tier then
			if tier <= state.StarTier then
				tile.Color = Color3.fromRGB(255, 205, 50)
				tile.Material = Enum.Material.Neon
			elseif tier == state.StarTier + 1 then
				tile.Color = Color3.fromRGB(90, 230, 255)
				tile.Material = Enum.Material.Neon
			else
				tile.Color = Color3.fromRGB(90, 90, 110)
				tile.Material = Enum.Material.SmoothPlastic
			end
		end
	end
end

local promptCache = nil
local function labelPrompts()
	if not state then
		return
	end
	if not promptCache or #promptCache < 28 then -- 18 parts + 10 paints (rebuild if the lobby was still loading)
		local lobby = Workspace:FindFirstChild("Lobby")
		if not lobby then
			return
		end
		promptCache = {}
		for _, pp in lobby:GetDescendants() do
			if pp:IsA("ProximityPrompt") and (pp:GetAttribute("PartKey") or pp:GetAttribute("PaintKey")) then
				table.insert(promptCache, pp)
			end
		end
	end
	for _, pp in promptCache do
		do
			local partKey = pp:GetAttribute("PartKey")
			local paintKey = pp:GetAttribute("PaintKey")
			if partKey then
				local part = Config.Parts[partKey]
				if state.Loadout[part.Slot] == partKey then
					pp.ActionText = "Equipped ✓"
				elseif state.Owned[partKey] then
					pp.ActionText = "Equip"
				elseif part.Price then
					pp.ActionText = "Buy (" .. Format.Number(part.Price) .. " coins)"
				else
					pp.ActionText = "Locked: " .. part.Source
				end
			elseif paintKey then
				local paint = Config.Paints[paintKey]
				if state.Paint == paintKey then
					pp.ActionText = "In use ✓"
				elseif state.Paints[paintKey] then
					pp.ActionText = "Use paint"
				elseif paint.Price then
					pp.ActionText = "Buy (" .. Format.Number(paint.Price) .. " coins)"
				elseif paint.Product then
					pp.ActionText = "Buy (R$ " .. Config.Products[paint.Product].Price .. ")"
				elseif paint.Pass then
					pp.ActionText = "Get VIP"
				else
					pp.ActionText = "Locked: " .. paint.Source
				end
			end
		end
	end
end

Remotes.State.OnClientEvent:Connect(function(newState)
	state = newState
	paintTiles()
	labelPrompts()
end)
task.delay(2, function()
	Remotes.RequestState:FireServer()
end)

-- Pop-up signs: lobby labels stay hidden until you walk close, then bounce in (and shrink away
-- when you leave), so the lobby never looks crowded.
local player = game:GetService("Players").LocalPlayer
local shown = {} -- [BillboardGui] = true while popped up
local POP_IN = TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local POP_OUT = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

local function setShown(gui, show)
	local label = gui:FindFirstChildOfClass("TextLabel")
	local scale = label and label:FindFirstChild("Pop")
	if not scale then
		return
	end
	if show then
		shown[gui] = true
		gui.Enabled = true
		TweenService:Create(scale, POP_IN, { Scale = 1 }):Play()
	else
		shown[gui] = nil
		local tween = TweenService:Create(scale, POP_OUT, { Scale = 0 })
		tween.Completed:Connect(function()
			if not shown[gui] then
				gui.Enabled = false
			end
		end)
		tween:Play()
	end
end

CollectionService:GetInstanceAddedSignal("PopSign"):Connect(function(gui)
	gui.Enabled = false
end)
for _, gui in CollectionService:GetTagged("PopSign") do
	gui.Enabled = false
end

task.spawn(function()
	while true do
		task.wait(0.15)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local here = root and root.Position
		for _, gui in CollectionService:GetTagged("PopSign") do
			local adornee = gui.Adornee
			local near = false
			if here and adornee and adornee:IsA("BasePart") then
				local range = gui:GetAttribute("PopRange") or 15
				local spot = adornee.Position + gui.StudsOffset
				local flat = Vector3.new(spot.X - here.X, 0, spot.Z - here.Z)
				near = flat.Magnitude <= range and math.abs(spot.Y - here.Y) < range + 20
			end
			if near ~= (shown[gui] == true) then
				setShown(gui, near)
			end
		end
		for gui in shown do
			if not gui.Parent then
				shown[gui] = nil
			end
		end
	end
end)

-- Damage you can see: smoke from fighters at high %, sparks near KO range, sweat when winded.
local function emitter(parent, name, props)
	local e = parent:FindFirstChild(name)
	if not e then
		e = Instance.new("ParticleEmitter")
		e.Name = name
		for k, v in props do
			e[k] = v
		end
		e.Parent = parent
	end
	return e
end
task.spawn(function()
	while true do
		task.wait(0.4)
		for _, model in CollectionService:GetTagged("Fighter") do
			local torso = model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso")
			if torso and model:GetAttribute("Fighting") then
				local damage = model:GetAttribute("Damage") or 0
				local smoke = emitter(torso, "MixSmoke", {
					Texture = "rbxasset://textures/particles/smoke_main.dds",
					Color = ColorSequence.new(Color3.fromRGB(70, 70, 75)),
					Size = NumberSequence.new(0.6, 2.2),
					Transparency = NumberSequence.new(0.55, 1),
					Lifetime = NumberRange.new(0.8, 1.3),
					Speed = NumberRange.new(2, 4),
					SpreadAngle = Vector2.new(25, 25),
					Acceleration = Vector3.new(0, 4, 0),
					Rate = 0,
				})
				local fxScale = localPlayer:GetAttribute("LightFX") and 0.4 or 1
				smoke.Rate = damage >= 90 and math.clamp((damage - 80) / 6, 2, 14) * fxScale or 0
				local sparks = emitter(torso, "MixSparks", {
					Texture = "rbxasset://textures/particles/sparkles_main.dds",
					Color = ColorSequence.new(Color3.fromRGB(255, 170, 60)),
					LightEmission = 1,
					Size = NumberSequence.new(0.35, 0),
					Lifetime = NumberRange.new(0.3, 0.6),
					Speed = NumberRange.new(6, 10),
					SpreadAngle = Vector2.new(180, 180),
					Rate = 0,
				})
				sparks.Rate = damage >= 140 and 10 * fxScale or 0
				local sweat = emitter(model:FindFirstChild("Head") or torso, "MixSweat", {
					Texture = "rbxasset://textures/particles/sparkles_main.dds",
					Color = ColorSequence.new(Color3.fromRGB(150, 210, 255)),
					Size = NumberSequence.new(0.25, 0.1),
					Lifetime = NumberRange.new(0.4, 0.7),
					Speed = NumberRange.new(3, 5),
					SpreadAngle = Vector2.new(60, 60),
					Acceleration = Vector3.new(0, -20, 0),
					Rate = 0,
				})
				sweat.Rate = model:GetAttribute("Winded") and 14 or 0
			elseif torso then
				local head = model:FindFirstChild("Head") or torso
				for _, name in { "MixSmoke", "MixSparks", "MixSweat" } do
					local e = (name == "MixSweat" and head or torso):FindFirstChild(name)
					if e then
						e.Rate = 0
					end
				end
			end
		end
	end
end)

-- Keep tagged scenery in place in the hierarchy. Only change visibility on transitions.
local function hideScenery(inst, data, t)
	data.checkAt = t + 0.1
	if data.hidden then return end
	local saved = {}
	data.hidden = saved
	local function hide(item)
		if item:IsA("BasePart") then
			saved[item] = item.LocalTransparencyModifier
			item.LocalTransparencyModifier = 1
		elseif item:IsA("AdGui") or item:IsA("SurfaceGui") or item:IsA("BillboardGui") then
			saved[item] = item.Enabled
			item.Enabled = false
		end
	end
	hide(inst)
	if inst:IsA("Model") then
		for _, item in inst:GetDescendants() do
			hide(item)
		end
	end
end

local function restoreScenery(data)
	if not data or not data.hidden then return end
	for item, value in data.hidden do
		if item:IsA("BasePart") then
			item.LocalTransparencyModifier = value
		else
			item.Enabled = value
		end
	end
	data.hidden = nil
end

-- Game-day blimps drift slowly across the sky (moved here on each screen so they glide smoothly).
local blimps = {}
local function addBlimp(model)
	if model:IsA("Model") and model.PrimaryPart then
		blimps[model] = {
			base = model:GetPivot(), checkAt = 0, span = model:GetAttribute("Span") or 30,
			period = model:GetAttribute("Period") or 50, phase = model:GetAttribute("Phase") or 0,
		}
	end
end
for _, model in CollectionService:GetTagged("AdBlimp") do
	addBlimp(model)
end
CollectionService:GetInstanceAddedSignal("AdBlimp"):Connect(function(model)
	task.defer(addBlimp, model)
end)
CollectionService:GetInstanceRemovedSignal("AdBlimp"):Connect(function(model)
	restoreScenery(blimps[model])
	blimps[model] = nil
end)
RunService.RenderStepped:Connect(function()
	local camera = Workspace.CurrentCamera
	if not camera or not next(blimps) then return end
	local eye = camera.CFrame.Position
	local t = Workspace:GetServerTimeNow()
	for model, data in blimps do
		if t < data.checkAt then continue end
		if model.Parent then
			local base = data.base
			if (base.Position - eye).Magnitude > 151 + data.span then
				hideScenery(model, data, t)
				continue
			end
			local angle = t * 2 * math.pi / data.period + data.phase
			local x = math.sin(angle) * data.span
			local y = math.sin(t * 0.6 + data.phase) * 0.8
			local target = base * CFrame.new(x, y, 0)
			if visible(camera, eye, target.Position) then
				model:PivotTo(target * CFrame.Angles(0, 0, math.cos(angle) * 0.04))
				restoreScenery(data)
			else
				hideScenery(model, data, t)
			end
		else
			restoreScenery(data)
			blimps[model] = nil
		end
	end
end)

-- Futuristic map life (Future.luau tags it): flying traffic and the hover train run along lanes, rings spin,
-- drones bob and searchlights / lasers sweep. Moved here on each screen: smooth, no network cost.
local movers = {}
local function addMover(inst)
	if not inst.Parent or not CollectionService:HasTag(inst, "FutureMover") then return end
	if inst:IsA("Model") and not inst.PrimaryPart then
		return
	end
	-- Future sets these once before tagging. Recheck inactive scenery at 10 Hz.
	movers[inst] = {
		base = inst:IsA("Model") and inst:GetPivot() or inst.CFrame,
		mode = inst:GetAttribute("Mode"), checkAt = 0,
	}
end
for _, inst in CollectionService:GetTagged("FutureMover") do
	addMover(inst)
end
CollectionService:GetInstanceAddedSignal("FutureMover"):Connect(function(inst)
	task.defer(addMover, inst)
end)
CollectionService:GetInstanceRemovedSignal("FutureMover"):Connect(function(inst)
	restoreScenery(movers[inst])
	movers[inst] = nil
end)
local touchDevice = game:GetService("UserInputService").TouchEnabled
local function lighterFX(e)
	if touchDevice and e:IsA("ParticleEmitter") then
		e.Rate *= 0.5 -- phones and iPads: half the ambient particles
	end
end
for _, e in CollectionService:GetTagged("FutureFX") do
	lighterFX(e)
end
CollectionService:GetInstanceAddedSignal("FutureFX"):Connect(lighterFX)
local function place(inst, cf)
	if inst:IsA("Model") then
		inst:PivotTo(cf)
	else
		inst.CFrame = cf
	end
end
RunService.RenderStepped:Connect(function()
	local t = Workspace:GetServerTimeNow()
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local eye = camera.CFrame.Position
	for inst, data in movers do
		if t < data.checkAt then continue end
		local base, mode = data.base, data.mode
		-- Lane traffic can cross the camera even when its starting point is far away.
		if mode ~= "Lane" and not visible(camera, eye, base.Position) then
			data.checkAt = t + 0.1
			continue
		end
		if mode == "Lane" then
			local from, to = inst:GetAttribute("From") or 0, inst:GetAttribute("To") or 0
			local span = to - from
			local speed = inst:GetAttribute("Speed") or 10
			local gap = inst:GetAttribute("Gap") or 0 -- seconds of empty track between passes
			local loop = span / math.max(speed, 0.1) + gap
			local k = ((t + (inst:GetAttribute("Phase") or 0) / math.max(speed, 0.1)) % loop) * speed
			local x = from + math.min(k, span)
			local target = base + Vector3.new(x - base.Position.X, 0, 0)
			if visible(camera, eye, target.Position) then
				place(inst, target)
				restoreScenery(data)
			else
				hideScenery(inst, data, t)
			end
		elseif mode == "Spin" then
			local angle = t * (inst:GetAttribute("Speed") or 0.2) * math.pi * 2
			local axis = inst:GetAttribute("Axis")
			local rot = axis == "Y" and CFrame.Angles(0, angle, 0) or (axis == "X" and CFrame.Angles(angle, 0, 0) or CFrame.Angles(0, 0, angle))
			place(inst, base * rot)
		elseif mode == "Bob" then
			local period = inst:GetAttribute("Period") or 3
			local y = math.sin(t * 2 * math.pi / period + (inst:GetAttribute("Phase") or 0)) * (inst:GetAttribute("Amp") or 1)
			place(inst, base + Vector3.new(0, y, 0))
		elseif mode == "Sweep" then
			local period = inst:GetAttribute("Period") or 6
			local amp = math.rad(inst:GetAttribute("Amp") or 20)
			local a = math.sin(t * 2 * math.pi / period + (inst:GetAttribute("Phase") or 0)) * amp
			local pivotY = inst:GetAttribute("PivotY") or 0 -- swing around a point below/above the middle
			place(inst, base * CFrame.new(0, pivotY, 0) * CFrame.Angles(0, 0, a) * CFrame.new(0, -pivotY, 0))
		end
	end
end)

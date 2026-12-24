-- Controls and camera: attacks, dodge, multi-jumps (from your legs), knockback, the flat
-- side-view arena movement, one-way platforms, the fight camera and mobile action buttons.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local player = Players.LocalPlayer
local F = Config.Fight

local match = nil -- current arena state from the server (nil in the lobby)
local editing = false -- "Move buttons" mode (Menu > Controls)
local startCharge -- hold-to-charge (defined with the input handlers)
local stunUntil = 0
local stunToken = nil
local tumbleFacing = Vector3.new(1, 0, 0)
local tumbleAngle = 0
local launchedAt = 0
local groundBelow -- defined below (forward-declared so the per-frame code can use it)
local tumbleSpeed = 0
local flinchVelocity = Vector3.zero
local flinchStart = 0
local flinchTime = 0
local parked = false
local airJumpsLeft = 0
local lastGroundJump = 0
local lastAirJump = 0
local freshJumpPress = false
local dashUntil = 0
local dashDir = Vector3.zero
local localCool = {} -- [kind] = os.clock() when ready
local shake = 0
local director = nil -- the fight camera's state (set up below)

-- Smash-style movement (arena only). Values from the Smash research, in studs and seconds.
local MOVE = {
	WalkFraction = 0.4, -- light stick tilt walks at 40% of run speed
	DashTime = 0.25, -- initial dash (15 frames); reversing inside it is instant (dash dance)
	DashBoost = 1.15, -- initial dash is a bit faster than the run
	RunAccel = 9, -- x run speed per second (reaches full run in ~0.11s)
	Traction = 95, -- studs/s^2 braking when you let go
	SkidTraction = 120, -- braking during a skid turnaround
	AirSpeed = 0.78, -- max air drift = 78% of run speed
	AirAccel = 3.4, -- x run speed per second
	AirFriction = 10, -- studs/s^2: carried momentum decays slowly in the air
	JumpSquat = 0.05, -- 3 frames of crouch before leaving the ground
	ShortHop = 0.68, -- short hop = 68% of full hop speed (about half the height)
	TerminalFall = 78,
	FastFall = 118,
}
local vx = 0 -- our horizontal velocity
local dashLeft = 0
local skidding = false
local squatUntil = 0
local fastFalling = false
local pendingAttack = nil -- { Kind, At } buffered input
local controllingJumps = false
local touchFrame = nil -- the touch move-button cluster (set below), so the camera can frame around it
local touchJumpHeld = false -- our on-screen Jump button is being held (full hop)
local recoveryUsed = false -- the one off-stage recovery leap (refreshed on landing or when hit)

-- Off the side of the stage and not above it: the moment to recover (Smash-style).
local function offStage(root)
	if not match or not match.Origin then
		return false
	end
	local o = match.Origin
	local half = match.StageHalf or 30
	return math.abs(root.Position.X - o.X) > half - 0.5 and root.Position.Y < o.Y + 8
end

-- "JUMP to get back!" hint while you're off the stage and still have a jump left.
local hintGui = Instance.new("ScreenGui")
hintGui.Name = "MixRecoveryHint"
hintGui.ResetOnSpawn = false
hintGui.Parent = player:WaitForChild("PlayerGui")
local recoveryHint = Instance.new("TextLabel")
recoveryHint.AnchorPoint = Vector2.new(0.5, 0.5)
recoveryHint.Position = UDim2.fromScale(0.5, 0.62)
recoveryHint.Size = UDim2.fromOffset(420, 54)
recoveryHint.BackgroundTransparency = 1
recoveryHint.Font = Enum.Font.GothamBlack
recoveryHint.TextScaled = true
recoveryHint.Text = "⬆ JUMP to get back!"
recoveryHint.TextColor3 = Color3.fromRGB(255, 230, 90)
recoveryHint.TextStrokeTransparency = 0
recoveryHint.Visible = false
recoveryHint.Parent = hintGui

-- Local animation cues for our own character (jump squat, skid, flip) go to Animate.client.
local localAnim = Instance.new("BindableEvent")
localAnim.Name = "MixLocalAnim"
localAnim.Parent = ReplicatedStorage

local function approach(value, target, step)
	if value < target then
		return math.min(value + step, target)
	end
	return math.max(value - step, target)
end

local controls = nil
task.spawn(function()
	local ok, result = pcall(function()
		local module = require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule"))
		return module:GetControls()
	end)
	if ok then
		controls = result
	end
end)

local function parts()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and root then
		return character, humanoid, root
	end
	return nil, nil, nil
end

local function moveVector()
	if controls then
		local ok, mv = pcall(function()
			return controls:GetMoveVector()
		end)
		if ok and mv then
			return mv
		end
	end
	return Vector3.zero
end

local function setReset(enabled)
	task.spawn(function()
		for _ = 1, 10 do
			if pcall(function()
				StarterGui:SetCore("ResetButtonCallback", enabled)
			end) then
				return
			end
			task.wait(0.5)
		end
	end)
end

-- Each real-world map sets its own mood on your screen (time of day, haze, tint); the lobby's
-- lighting comes back when you leave.
local Lighting = game:GetService("Lighting")
local savedLight = nil
local function arenaLight(light)
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	local cc = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	if light and not savedLight then
		savedLight = {
			ClockTime = Lighting.ClockTime,
			Brightness = Lighting.Brightness,
			Ambient = Lighting.Ambient,
			OutdoorAmbient = Lighting.OutdoorAmbient,
			Haze = atmosphere and atmosphere.Color,
			Density = atmosphere and atmosphere.Density,
			Tint = cc and cc.TintColor,
		}
	end
	local values = light
			and { ClockTime = light.ClockTime, Brightness = light.Brightness, Ambient = light.Ambient, OutdoorAmbient = light.Outdoor, Haze = light.Haze, Density = light.Density, Tint = light.Tint }
		or savedLight
	if not values then
		return
	end
	Lighting.ClockTime = values.ClockTime
	Lighting.Brightness = values.Brightness
	Lighting.Ambient = values.Ambient
	Lighting.OutdoorAmbient = values.OutdoorAmbient
	if atmosphere and values.Haze then
		atmosphere.Color = values.Haze
		atmosphere.Density = values.Density
	end
	if cc and values.Tint then
		cc.TintColor = values.Tint
	end
	if not light then
		savedLight = nil
	end
end

-- Server state ------------------------------------------------------------------------------------
Remotes.Match.OnClientEvent:Connect(function(state)
	local wasIn = match ~= nil
	if state.Phase == "None" then
		match = nil
	else
		match = state
	end
	local camera = Workspace.CurrentCamera
	if match and not wasIn then
		arenaLight(match.Light)
		if director then
			director.Focus = nil
			director.DistTarget = nil
			director.AngleIndex = 1
			director.NextAngle = os.clock() + 6.5
		end
		setReset(false)
	elseif not match and wasIn then
		arenaLight(nil)
		camera.CameraType = Enum.CameraType.Custom
		local _, humanoid = parts()
		if humanoid then
			camera.CameraSubject = humanoid
		end
		for _, plat in CollectionService:GetTagged("SoftPlatform") do
			plat.CanCollide = true
		end
		setReset(true)
	end
end)

Remotes.Knockback.OnClientEvent:Connect(function(velocity, stun, flinch)
	local _, humanoid, root = parts()
	if not humanoid then
		return
	end
	local token = {}
	stunToken = token
	stunUntil = os.clock() + stun
	-- Getting hit gives your air jumps and recovery back (like Smash), so you can always try to get home.
	local character = player.Character
	airJumpsLeft = character and character:GetAttribute("AirJumps") or 1
	recoveryUsed = false
	if flinch then
		-- Small hit: stay on your feet and slide back a little.
		flinchVelocity = Vector3.new(velocity.X, 0, velocity.Z)
		flinchStart = os.clock()
		if match and math.abs(velocity.X) > 0.1 then
			-- Turn to face whoever hit you (the hit came from the side you slide away from).
			root.CFrame = CFrame.lookAt(root.Position, root.Position + Vector3.new(velocity.X > 0 and -1 or 1, 0, 0))
		end
		flinchTime = stun
		humanoid.PlatformStand = false -- in case a launch was still running
		tumbleSpeed = 0
		shake = math.max(shake, 0.15)
		return
	end
	flinchTime = 0
	local look = root.CFrame.LookVector
	tumbleFacing = Vector3.new(look.X, 0, look.Z).Magnitude > 0.1 and Vector3.new(look.X, 0, look.Z).Unit or Vector3.new(1, 0, 0)
	tumbleAngle = 0
	-- Spin the way you're flying (a backflip-style cartwheel), only for hits that really launch you.
	tumbleSpeed = velocity.Magnitude > 85 and (velocity.X >= 0 and -1 or 1) * math.clamp(velocity.Magnitude / 16, 5, 9) or 0
	launchedAt = os.clock()
	dashUntil = 0
	humanoid.PlatformStand = true
	root.AssemblyLinearVelocity = velocity
	shake = math.max(shake, math.clamp(velocity.Magnitude / 160, 0.15, 0.6))
	task.delay(stun, function()
		if stunToken == token and humanoid.Parent then
			humanoid.PlatformStand = false
			humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
		end
	end)
end)

Remotes.Notify.OnClientEvent:Connect(function(msg)
	local _, humanoid, root = parts()
	if msg.Type == "Respawned" then
		flinchTime = 0
		stunUntil = 0
		stunToken = nil
		parked = false
		if humanoid then
			humanoid.PlatformStand = false
			root.Anchored = false
			root.AssemblyLinearVelocity = Vector3.zero
		end
		airJumpsLeft = player.Character and player.Character:GetAttribute("AirJumps") or 1
	elseif msg.Type == "Parked" then
		parked = true
		if root then
			root.AssemblyLinearVelocity = Vector3.zero
			root.Anchored = true
		end
	elseif msg.Type == "Cooldown" then
		localCool[msg.Kind] = os.clock() + msg.Seconds
	elseif msg.Type == "Hit" then
		local character = player.Character
		if character and (msg.Attacker == character or msg.Victim == character) then
			shake = math.max(shake, math.clamp(msg.Power / 220, 0.1, 0.45))
		end
	elseif msg.Type == "KO" then
		shake = math.max(shake, 0.5)
	elseif msg.Type == "LookAt" and not match then
		-- Point the camera where we were sent (Roblox keeps the old camera direction after a teleport).
		local camera = Workspace.CurrentCamera
		local dir = (msg.Target - msg.From).Unit
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = CFrame.lookAt(msg.From - dir * 14 + Vector3.new(0, 6, 0), msg.Target)
		task.delay(0.1, function()
			if not match then
				camera.CameraType = Enum.CameraType.Custom -- Roblox's camera keeps this new direction
			end
		end)
	end
end)

-- Attacks + dodge -----------------------------------------------------------------------------------------
-- Client-side prediction for our own attacks: the server still decides every hit, but our swing starts
-- the instant the button is pressed instead of a network round trip later. It mirrors the server's checks
-- (cooldown, busy, stamina) and its click-combo pick; if the server picks differently, its answer wins.
local AnimPack = require(ReplicatedStorage.Shared.AnimPack)
local predictBusyUntil = 0
local predictLastLight = 0
local predictCombo = 0
local function predictAttack(character, kind)
	local now = os.clock()
	if kind == "Super" or now < predictBusyUntil or character:GetAttribute("CanMove") == false or (kind == "Special" and character:GetAttribute("SignatureAnim")) then
		return
	end
	local cost = F.StaminaCost[kind] or 0
	local stamina = character:GetAttribute("Stamina")
	if match and stamina and cost > 0 and stamina < cost then
		return
	end
	local key, move
	local weaponKey = kind == "Light" and character:GetAttribute("Weapon")
	local weapon = weaponKey and Config.Weapons[weaponKey]
	if weapon then
		key, move = weapon.Anim, weapon.Move
	elseif kind == "Light" then
		local style = AnimPack.Styles[character:GetAttribute("Style") or "Boxer"] or AnimPack.Styles.Boxer
		if now - predictLastLight > 1.1 then -- (same reset as Combat.Attack, or the swing shown is the wrong one)
			predictCombo = 0
		end
		predictLastLight = now
		predictCombo = predictCombo % #style.Combo + 1
		key, move = style.Combo[predictCombo], Config.Light
	else
		local partKey = character:GetAttribute(kind == "Heavy" and "Arms" or "Head")
		local part = partKey and Config.Parts[partKey]
		key, move = partKey, part and part.Move
	end
	if key and move then
		predictBusyUntil = now + (move.Windup or 0) + 0.08
		localAnim:Fire(character, "Attack:" .. key)
	end
end

-- Auto-facing (like platform fighters): the nearest opponent in this match, so you always turn to face
-- them when standing still or attacking.
local lastAttackAt = 0
local function nearestFoe(root, within)
	if not match or not match.Fighters then
		return nil
	end
	local best, bestDist = nil, within
	for _, fighter in match.Fighters do
		local model = fighter.Model
		local other = not fighter.Out and model and model ~= player.Character and model:FindFirstChild("HumanoidRootPart")
		if other then
			local d = (other.Position - root.Position).Magnitude
			if d < bestDist then
				best, bestDist = other, d
			end
		end
	end
	return best
end

local function faceFoe(root, within)
	local foe = nearestFoe(root, within)
	if not foe then
		return false
	end
	local dx = foe.Position.X - root.Position.X
	if math.abs(dx) < 0.2 then
		return true
	end
	local dir = Vector3.new(dx > 0 and 1 or -1, 0, 0)
	if root.CFrame.LookVector:Dot(dir) < 0.95 then
		root.CFrame = CFrame.lookAt(root.Position, root.Position + dir)
	end
	return true
end

local function attack(kind, charge)
	local character = player.Character
	if not character or os.clock() < stunUntil or parked then
		return
	end
	local myRoot = character:FindFirstChild("HumanoidRootPart")
	if match and myRoot then
		faceFoe(myRoot, 16) -- aim the hit at whoever is close (the server aims it too)
		lastAttackAt = os.clock()
	end
	if (localCool[kind] or 0) > os.clock() then
		-- Input buffer: pressed a little early? It fires the moment the move is ready.
		pendingAttack = { Kind = kind, At = os.clock(), Charge = charge }
		return
	end
	pendingAttack = nil
	Remotes.Attack:FireServer(kind, charge)
	predictAttack(character, kind)
	-- Heavy attacks lunge you forward a little, so they feel like real punches.
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if kind == "Heavy" and root and humanoid and character:GetAttribute("CanMove") ~= false then
		task.delay(0.18, function()
			if os.clock() < stunUntil or parked or not root.Parent then
				return
			end
			local look = root.CFrame.LookVector
			local dir = match and Vector3.new(look.X >= 0 and 1 or -1, 0, 0) or Vector3.new(look.X, 0, look.Z)
			if dir.Magnitude > 0.01 then
				local v = root.AssemblyLinearVelocity
				root.AssemblyLinearVelocity = Vector3.new(0, v.Y, 0) + dir.Unit * 30
				vx = dir.X * 30
			end
		end)
	end
end

local function dodge()
	local character, humanoid, root = parts()
	if not character or os.clock() < stunUntil or parked or character:GetAttribute("CanMove") == false then
		return -- also skips while frozen or locked (countdown, dialogue)
	end
	if (localCool.Dodge or 0) > os.clock() then
		return
	end
	local legs = Config.Parts[character:GetAttribute("Legs") or "Sneakers"]
	local cooldown = legs and legs.Stats and legs.Stats.DodgeCooldown or F.DodgeCooldown
	localCool.Dodge = os.clock() + cooldown
	Remotes.Dodge:FireServer()
	local dir = humanoid.MoveDirection
	if match then
		local mv = moveVector()
		local x = math.abs(mv.X) > 0.1 and mv.X or root.CFrame.LookVector.X
		dir = Vector3.new(x >= 0 and 1 or -1, 0, 0)
	elseif dir.Magnitude < 0.1 then
		local look = root.CFrame.LookVector
		dir = Vector3.new(look.X, 0, look.Z)
	end
	if dir.Magnitude > 0.01 then
		dashDir = dir.Unit
		dashUntil = os.clock() + 0.16
	end
end

-- Hold-to-charge smash: hold Heavy (E / K / right-click / Y / the touch button) to power it up for up to
-- a second, release to swing. Up to +60% damage and extra launch. A quick tap is a normal heavy.
local chargeStart = nil
local CHARGE_TIME = 1
startCharge = function()
	if not match then
		attack("Heavy")
		return
	end
	chargeStart = os.clock()
end
local function releaseCharge()
	if not chargeStart then
		return
	end
	local held = os.clock() - chargeStart
	chargeStart = nil
	local charge = math.clamp((held - 0.15) / (CHARGE_TIME - 0.15), 0, 1)
	attack("Heavy", charge > 0 and charge or nil)
end
UserInputService.InputEnded:Connect(function(input)
	local key = input.KeyCode
	if key == Enum.KeyCode.E or key == Enum.KeyCode.K or key == Enum.KeyCode.ButtonY or input.UserInputType == Enum.UserInputType.MouseButton2 then
		releaseCharge()
	end
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA then
		freshJumpPress = true
	end
	if processed then
		return
	end
	local key = input.KeyCode
	local t = input.UserInputType
	-- Keys: click / J = jab, E / K = heavy, Q / L = special, F / Shift = dodge, R = Super.
	-- Gamepad: X jab, Y heavy, B special, R1 / L2 dodge, L1 / R2 Super, A jump.
	if t == Enum.UserInputType.MouseButton1 or key == Enum.KeyCode.ButtonX or (key == Enum.KeyCode.J and match) then
		attack("Light")
	elseif key == Enum.KeyCode.E or key == Enum.KeyCode.K or key == Enum.KeyCode.ButtonY or (t == Enum.UserInputType.MouseButton2 and match) then
		startCharge() -- hold to charge a smash, release to swing (a tap is a normal heavy)
	elseif key == Enum.KeyCode.Q or key == Enum.KeyCode.L or key == Enum.KeyCode.ButtonB then
		attack("Special")
	elseif key == Enum.KeyCode.F or key == Enum.KeyCode.LeftShift or key == Enum.KeyCode.ButtonR1 or key == Enum.KeyCode.ButtonL2 then
		dodge()
	elseif (key == Enum.KeyCode.R or key == Enum.KeyCode.ButtonL1 or key == Enum.KeyCode.ButtonR2) and match then
		attack("Super")
	end
end)

-- Extra air jumps from your legs ----------------------------------------------------------------------------
local function onJump(fromButton)
	local character, humanoid, root = parts()
	if not character or os.clock() < stunUntil or parked then
		return
	end
	local now = os.clock()
	local state = humanoid:GetState()
	local inAir = state == Enum.HumanoidStateType.Freefall or state == Enum.HumanoidStateType.Jumping
	if match and not inAir and humanoid.FloorMaterial ~= Enum.Material.Air then
		-- Smash jump: a 3-frame crouch first; letting go before it ends = short hop, holding = full hop.
		-- Holding the key doesn't bunny-hop: each jump needs a new press (touch taps always count).
		if UserInputService:IsKeyDown(Enum.KeyCode.Space) and not freshJumpPress then
			return
		end
		if squatUntil == 0 and character:GetAttribute("CanMove") ~= false then
			squatUntil = now + MOVE.JumpSquat
			freshJumpPress = false
			localAnim:Fire(character, "JumpSquat")
		end
		return
	end
	if not match and not inAir then
		-- Lobby: a normal Roblox jump. Only our own touch button sets Jump; from JumpRequest Roblox already
		-- jumps, and setting Jump there fired JumpRequest again on phones (live error: re-entrancy depth exceeded).
		if fromButton then
			humanoid.Jump = true
		end
		return
	end
	if not inAir then
		return
	end
	-- Holding the key repeats JumpRequest; only a new press spends an air jump (touch taps always count).
	local keyboard = UserInputService:IsKeyDown(Enum.KeyCode.Space)
	if keyboard and not freshJumpPress then
		return
	end
	freshJumpPress = false
	if now - lastGroundJump < 0.18 or now - lastAirJump < 0.2 then
		return
	end
	local recovering = offStage(root)
	local leap = false
	if airJumpsLeft <= 0 then
		-- Out of air jumps but off the stage: one big recovery leap back toward home.
		if not recovering or recoveryUsed then
			return
		end
		recoveryUsed = true
		leap = true
	else
		airJumpsLeft -= 1
	end
	lastAirJump = now
	fastFalling = false
	local move = humanoid.MoveDirection
	if match then
		move = Vector3.new(moveVector().X, 0, 0)
		if move.Magnitude > 1 then
			move = move.Unit
		end
	end
	local runSpeed = character:GetAttribute("RunSpeed") or humanoid.WalkSpeed
	local jumpPower = character:GetAttribute("JumpPow") or humanoid.JumpPower
	-- Each extra jump is a bit lower than the last (like Smash), always from a clean start.
	local used = (character:GetAttribute("AirJumps") or 1) - airJumpsLeft
	local power = jumpPower * math.max(0.75, 1 - (used - 1) * 0.08)
	if recovering then
		-- Off the stage: jumps are stronger and, with no stick input, steer you back toward the stage.
		power *= leap and 1.45 or 1.25
		local home = match.Origin.X - root.Position.X >= 0 and 1 or -1
		if math.abs(move.X) < 0.2 or (move.X > 0) ~= (home > 0) and leap then
			move = Vector3.new(home, 0, 0)
		end
	end
	if leap then
		local newVx = move.X * runSpeed * 1.2
		root.AssemblyLinearVelocity = Vector3.new(newVx, power, 0)
		vx = newVx
	elseif character:GetAttribute("AirDash") then
		local dir = move.Magnitude > 0.1 and move.Unit or Vector3.new(root.CFrame.LookVector.X, 0, match and 0 or root.CFrame.LookVector.Z)
		if dir.Magnitude > 0.01 then
			dir = dir.Unit
		end
		root.AssemblyLinearVelocity = dir * 70 + Vector3.new(0, power * 0.65, 0)
		vx = dir.X * 70
	else
		-- Air jumps let you change direction (that's how Smash recoveries steer).
		local newVx = move.X * runSpeed * MOVE.AirSpeed * 1.1
		root.AssemblyLinearVelocity = Vector3.new(newVx, power, move.Z * runSpeed * 1.15)
		vx = newVx
	end
	humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	localAnim:Fire(character, "Flip")
end
UserInputService.JumpRequest:Connect(function()
	onJump(false)
end)

-- Is there floor just under the feet? (used to end a launch the moment you land)
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.RespectCanCollide = true
groundBelow = function(root, humanoid)
	groundParams.FilterDescendantsInstances = { root.Parent }
	local reach = humanoid.HipHeight + root.Size.Y / 2 + 0.6
	local hit = Workspace:Raycast(root.Position, Vector3.new(0, -reach, 0), groundParams)
	return hit ~= nil and hit.Instance.CanCollide
end

local function hookCharacter(character)
	stunUntil = 0
	stunToken = nil
	parked = false
	dashUntil = 0
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid then
		return
	end
	airJumpsLeft = character:GetAttribute("AirJumps") or 1
	-- Fighters never trip or flop over on their own (a classic Roblox glitch in fighting games).
	humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
	humanoid.StateChanged:Connect(function(_, new)
		if new == Enum.HumanoidStateType.Landed or new == Enum.HumanoidStateType.Running then
			airJumpsLeft = character:GetAttribute("AirJumps") or 1
			recoveryUsed = false
		elseif new == Enum.HumanoidStateType.Jumping then
			lastGroundJump = os.clock()
		end
	end)
	if match then
		Workspace.CurrentCamera.CameraType = Enum.CameraType.Scriptable
	end
end
player.CharacterAdded:Connect(hookCharacter)
if player.Character then
	task.spawn(hookCharacter, player.Character)
end

-- Moving platforms: this client moves them itself every frame, before physics, timed by the server clock
-- (smooth on screen, and your character rides them; the server runs the same math for bots).
local Movers = require(ReplicatedStorage.Shared.Movers)
RunService.PreSimulation:Connect(function()
	if match then
		Movers.Step(Workspace:GetServerTimeNow())
	end
end)

-- Per-frame movement (runs right after Roblox's own controls so it can override them) ---------------------------
local function softPlatforms(root, humanoid, dropping)
	local feet = root.Position.Y - humanoid.HipHeight - root.Size.Y / 2
	local vy = root.AssemblyLinearVelocity.Y
	-- Falling fast covers a lot of ground per frame: look ahead so the platform is solid before the feet
	-- pass its top (otherwise you sink in and slowly crawl back out).
	local margin = math.max(0.9, -vy * (1 / 20))
	for _, plat in CollectionService:GetTagged("SoftPlatform") do
		local top = plat.Position.Y + plat.Size.Y / 2
		-- Jumping up through it = rising faster than the platform itself (a rising platform carries you).
		local rising = vy > plat.AssemblyLinearVelocity.Y + 2
		plat.CanCollide = not dropping and not rising and feet >= top - margin
	end
end

-- Soft landing: if we'd hit the floor this frame, trim the fall speed so the feet touch down exactly
-- (no dipping into the floor and bouncing back up, and no getting stuck inside it after a fast-fall).
local landParams = RaycastParams.new()
landParams.FilterType = Enum.RaycastFilterType.Exclude
landParams.RespectCanCollide = true -- see through platforms we're passing through
local function softLanding(root, humanoid, dt)
	local v = root.AssemblyLinearVelocity
	if v.Y >= -8 then
		return
	end
	landParams.FilterDescendantsInstances = { root.Parent }
	local legs = humanoid.HipHeight + root.Size.Y / 2
	local step = -v.Y * math.max(dt, 1 / 60) * 1.6
	local hit = Workspace:Raycast(root.Position, Vector3.new(0, -(legs + step), 0), landParams)
	if hit and hit.Instance.CanCollide then
		local gap = (root.Position.Y - legs) - hit.Position.Y
		if gap >= 0 and gap < step then
			-- only ever slow the fall down (to touch down exactly), never speed it up
			local touch = gap / math.max(dt, 1 / 60)
			root.AssemblyLinearVelocity = Vector3.new(v.X, -math.clamp(touch, 4, -v.Y), v.Z)
		end
	end
end

-- A stick pushed down on purpose (not a diagonal while running): drop through platforms / fast-fall.
local function holdingDown(mv)
	return mv.Z > 0.7 and mv.Z > math.abs(mv.X) * 1.2
end

-- Ledge grab: a short smooth pull up onto the edge instead of a teleport.
local ledgeClimb = nil -- { From, To, Start }
local LEDGE_TIME = 0.12

RunService:BindToRenderStep("MixControl", Enum.RenderPriority.Input.Value + 1, function(dt)
	local character, humanoid, root = parts()
	if not character then
		return
	end
	local now = os.clock()
	local stunned = now < stunUntil
	local flinching = flinchTime > 0 and now - flinchStart < flinchTime
	if flinching and not parked then
		local k = 1 - (now - flinchStart) / flinchTime
		local v = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(flinchVelocity.X * k, v.Y, flinchVelocity.Z * k)
	elseif stunned and not parked and humanoid.PlatformStand and now - launchedAt > 0.2
		and root.AssemblyLinearVelocity.Y < 1 and groundBelow(root, humanoid) then
		-- Landed while launched: get straight back on your feet (no sliding around on your side).
		stunUntil = now
		stunToken = nil
		humanoid.PlatformStand = false
		root.CFrame = CFrame.lookAt(root.Position, root.Position + tumbleFacing)
		root.AssemblyAngularVelocity = Vector3.zero
		humanoid:ChangeState(Enum.HumanoidStateType.Landed)
		localAnim:Fire(character, "Land")
	elseif stunned and not parked then
		-- Launched: fly upright, or cartwheel through the air (spinning in the screen plane).
		local flat = tumbleFacing
		local upright = CFrame.lookAt(root.Position, root.Position + flat)
		if tumbleSpeed ~= 0 then
			tumbleAngle += tumbleSpeed * dt
			root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, 0, tumbleAngle) * (upright - upright.Position)
		else
			root.CFrame = upright
		end
		root.AssemblyAngularVelocity = Vector3.zero
	end
	-- Standing still (or mid-attack) on the ground: turn to face the nearest opponent.
	if match and not stunned and not flinching and not parked then
		local still = humanoid.MoveDirection.Magnitude < 0.15
		local attacking = now - lastAttackAt < 0.35
		if (still and humanoid.FloorMaterial ~= Enum.Material.Air) or attacking then -- (air attacks aim too)
			humanoid.AutoRotate = not faceFoe(root, 40)
		elseif not humanoid.AutoRotate then
			humanoid.AutoRotate = true
		end
	elseif not match and not humanoid.AutoRotate then
		humanoid.AutoRotate = true
	end
	-- Buffered attack: fire it the moment it's ready (within 0.25s of the press: kids tap early).
	if pendingAttack then
		if now - pendingAttack.At > 0.25 then
			pendingAttack = nil
		elseif (localCool[pendingAttack.Kind] or 0) <= now then
			attack(pendingAttack.Kind, pendingAttack.Charge)
		end
	end
	if match and not controllingJumps then
		controllingJumps = true
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false) -- we do Smash-style jumps
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, false) -- no wall-climbing up the stage sides
	elseif not match and controllingJumps then
		controllingJumps = false
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, true)
		humanoid.WalkSpeed = character:GetAttribute("RunSpeed") or 16
		squatUntil = 0
	end
	if match and not parked then
		local mv = moveVector()
		local canMove = character:GetAttribute("CanMove") ~= false
		local runSpeed = character:GetAttribute("RunSpeed") or 22
		local onFloor = humanoid.FloorMaterial ~= Enum.Material.Air
		local grounded = onFloor and math.abs(root.AssemblyLinearVelocity.Y) < 6
		local actual = root.AssemblyLinearVelocity
		local x = mv.X
		local mag = math.abs(x)
		local dir = x >= 0 and 1 or -1
		if stunned or not canMove or now < dashUntil then
			-- Knockback, dodge dash or locked: physics moves us; remember the speed for afterwards.
			vx = actual.X
			skidding = false
			if not canMove then
				humanoid.WalkSpeed = 0
				humanoid:Move(Vector3.zero, false)
				vx = 0
			end
		else
			if grounded then
				fastFalling = false
				if mag < 0.15 then
					vx = approach(vx, 0, MOVE.Traction * dt)
					dashLeft = 0
					skidding = false
				elseif dashLeft > 0 and vx ~= 0 and (vx > 0) ~= (dir > 0) then
					-- Dash dance: reversing during the initial dash is instant.
					vx = dir * runSpeed * MOVE.DashBoost
					dashLeft = MOVE.DashTime
				elseif vx ~= 0 and (vx > 0) ~= (dir > 0) and math.abs(vx) > runSpeed * 0.45 then
					-- Skid: reversing out of a full run brakes first.
					if not skidding then
						skidding = true
						localAnim:Fire(character, "Skid")
					end
					vx = approach(vx, 0, MOVE.SkidTraction * dt)
				else
					skidding = false
					if mag > 0.5 then
						if math.abs(vx) < runSpeed * 0.3 then
							dashLeft = MOVE.DashTime -- start of an initial dash
						end
						local boost = dashLeft > 0 and MOVE.DashBoost or 1
						dashLeft = math.max(0, dashLeft - dt)
						vx = approach(vx, dir * runSpeed * boost, runSpeed * MOVE.RunAccel * dt)
					else
						vx = approach(vx, x * runSpeed * MOVE.WalkFraction / 0.5, runSpeed * 6 * dt)
					end
				end
			else
				-- Air drift: slower than the ground; carried run speed fades gently.
				local airMax = runSpeed * MOVE.AirSpeed
				if mag > 0.15 then
					local target = dir * airMax * math.min(1, mag / 0.8)
					if math.abs(vx) > airMax and (vx > 0) == (dir > 0) then
						vx = approach(vx, target, MOVE.AirFriction * dt)
					else
						vx = approach(vx, target, runSpeed * MOVE.AirAccel * dt)
					end
				else
					vx = approach(vx, 0, MOVE.AirFriction * dt)
				end
			end
			humanoid.WalkSpeed = math.abs(vx)
			humanoid:Move(math.abs(vx) > 0.05 and Vector3.new(vx > 0 and 1 or -1, 0, 0) or Vector3.zero, false)
		end

		-- Jump squat ends: short hop if the button was released, full hop if still held.
		if squatUntil > 0 and now >= squatUntil then
			squatUntil = 0
			if canMove and not stunned then
				local held = UserInputService:IsKeyDown(Enum.KeyCode.Space) or humanoid.Jump or touchJumpHeld
				local power = (character:GetAttribute("JumpPow") or 52) * (held and 1 or MOVE.ShortHop)
				root.AssemblyLinearVelocity = Vector3.new(vx, power, 0)
				humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
				lastGroundJump = now
				skidding = false
			end
		end

		-- Fall speed: a terminal velocity, and fast-fall by holding down after the peak.
		if onFloor then
			fastFalling = false -- touched down: never keep pushing down into the floor
		end
		if not onFloor and not stunned then
			local v = root.AssemblyLinearVelocity
			if holdingDown(mv) and v.Y <= 2 and not fastFalling then
				fastFalling = true
				localAnim:Fire(character, "FastFall")
			end
			local cap = fastFalling and MOVE.FastFall or MOVE.TerminalFall
			-- Fast-fall snaps straight to the fast speed; a normal fall just can't exceed the cap.
			if (fastFalling and v.Y > -cap) or v.Y < -cap then
				root.AssemblyLinearVelocity = Vector3.new(v.X, -cap, v.Z)
			end
		end
		if not onFloor and not stunned then
			softLanding(root, humanoid, dt)
		end
		local z = match.PlaneZ
		if math.abs(root.Position.Z - z) > 0.05 then
			root.CFrame = root.CFrame + Vector3.new(0, 0, z - root.Position.Z)
		end
		local v = root.AssemblyLinearVelocity
		if math.abs(v.Z) > 0.01 then
			root.AssemblyLinearVelocity = Vector3.new(v.X, v.Y, 0)
		end
		softPlatforms(root, humanoid, holdingDown(mv))
		-- Ledge grab: rising (or barely falling) just under the stage corner pops you up onto the edge,
		-- so a recovery that's a little short still makes it home.
		if not stunned and not grounded and match.Origin then
			local o = match.Origin
			local half = match.StageHalf or 30
			local side = root.Position.X >= o.X and 1 or -1
			local outside = math.abs(root.Position.X - o.X) - half
			local feet = root.Position.Y - humanoid.HipHeight - root.Size.Y / 2
			if not ledgeClimb and outside > -1 and outside < 3.5 and feet < o.Y and feet > o.Y - 5 and root.AssemblyLinearVelocity.Y > -25 then
				local rot = root.CFrame - root.CFrame.Position
				ledgeClimb = {
					From = root.CFrame,
					To = CFrame.new(o.X + side * (half - 1.5), o.Y + humanoid.HipHeight + root.Size.Y / 2 + 0.3, root.Position.Z) * rot,
					Start = now,
				}
				vx = 0
				airJumpsLeft = character:GetAttribute("AirJumps") or 1
				recoveryUsed = false
				localAnim:Fire(character, "Land")
			end
		end
		if ledgeClimb then
			local k = math.clamp((now - ledgeClimb.Start) / LEDGE_TIME, 0, 1)
			local e = 1 - (1 - k) * (1 - k)
			root.CFrame = ledgeClimb.From:Lerp(ledgeClimb.To, e)
			root.AssemblyLinearVelocity = Vector3.zero
			if k >= 1 or stunned then
				ledgeClimb = nil
			end
		end
		recoveryHint.Visible = (not stunned)
			and offStage(root)
			and root.Position.Y > match.Origin.Y - 30 -- not while falling out for a KO
			and (airJumpsLeft > 0 or not recoveryUsed)
	else
		recoveryHint.Visible = false
		ledgeClimb = nil -- never finish an old climb in the next arena
	end
	if now < dashUntil and not stunned and not parked then
		local v = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(dashDir.X * F.DodgeSpeed, math.max(v.Y, -8), dashDir.Z * F.DodgeSpeed)
	end
	if character:GetAttribute("Glide") and not stunned and not parked then
		local held = UserInputService:IsKeyDown(Enum.KeyCode.Space) or humanoid.Jump or touchJumpHeld
		local v = root.AssemblyLinearVelocity
		if held and v.Y < -10 then
			root.AssemblyLinearVelocity = Vector3.new(v.X, -10, v.Z)
		end
	end
end)

-- Director camera (Street Fighter x Smash): frames every fighter with margins, slowly swaps between a
-- flat side view and 3/4 angles, punches in on big hits, holds a close-up on KOs, focuses the attacker
-- during a Super, and sweeps in from a wide shot during the countdown. ------------------------------------
-- One steady side view, like classic platform fighters: the camera only pans and zooms, never swings around.
local ANGLES = { 0 }
local ANGLE_HOLD = math.huge
local cam = {
	Focus = nil,
	Dist = 50,
	Yaw = 0,
	AngleIndex = 1,
	NextAngle = 0,
	Punch = nil, -- { Until, Point, Strength }
	Close = nil, -- { Until, Point, Dist } KO / Super close-ups
	Sweep = nil, -- { Start, Length } countdown intro
}
director = cam

Remotes.Notify.OnClientEvent:Connect(function(msg)
	if not match then
		return
	end
	local now = os.clock()
	-- (No push-ins on hits: the camera moving on every big hit read as jitter. Hitstop + shake sell the impact.)
	if msg.Type == "Super" and msg.Model then
		local root = msg.Model:FindFirstChild("HumanoidRootPart")
		if root then
			cam.Close = { Until = now + (msg.Pause or 0.55), Point = root.Position + Vector3.new(0, 1.5, 0), Dist = 30, Yaw = 0, Follow = root }
		end
	end
end)

RunService:BindToRenderStep("MixCamera", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local camera = Workspace.CurrentCamera
	if not match then
		if cam.Focus then
			cam.Focus = nil
			camera.FieldOfView = 70
		end
		if shake > 0 then
			shake = math.max(0, shake - dt * 3)
		end
		return
	end
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = 50
	local now = os.clock()
	local b = match.Bounds
	local minX, maxX, minY, maxY = math.huge, -math.huge, math.huge, -math.huge
	local count = 0
	-- Frame only the area around the stage: someone launched toward a blast zone (or dropping in on a
	-- respawn) is followed a little, but can't drag the camera way out and then snap it back.
	local stageO = match.Origin
	local reachX = (match.StageHalf or 30) + 34 -- follow launched fighters further (the edge bubbles show anyone past this)
	for _, fighter in match.Fighters do
		local root = not fighter.Out and fighter.Model and fighter.Model:FindFirstChild("HumanoidRootPart")
		if root then
			local p = root.Position
			p = Vector3.new(math.clamp(p.X, stageO.X - reachX, stageO.X + reachX), math.clamp(p.Y, stageO.Y - 14, stageO.Y + 38), p.Z)
			if p.X > b.MinX and p.X < b.MaxX and p.Y > b.MinY and p.Y < b.MaxY then
				minX, maxX = math.min(minX, p.X), math.max(maxX, p.X)
				minY, maxY = math.min(minY, p.Y - 3), math.max(maxY, p.Y + 3)
				count += 1
			end
		end
	end
	local origin = match.Origin
	if count == 0 then
		minX, maxX, minY, maxY = origin.X - 20, origin.X + 20, origin.Y, origin.Y + 10
	end
	-- Distance that fits everyone on screen with margins, for this field of view and screen shape.
	local vfov = math.rad(camera.FieldOfView)
	local view = camera.ViewportSize
	local aspect = view.Y > 0 and view.X / view.Y or 16 / 9
	local hfov = 2 * math.atan(math.tan(vfov / 2) * aspect)
	-- Touch: the move buttons cover the bottom-right corner (on a phone the foe ended up behind them), so
	-- frame the fight in the open space left of the buttons: fit it to that width and slide it over.
	local useW = 1
	local actions = touchFrame and touchFrame.Parent and touchFrame.Parent.Enabled and touchFrame
	if actions and view.X > 0 then
		useW = math.clamp(actions.AbsolutePosition.X / view.X + 0.04, 0.6, 1)
	end
	local halfW = (maxX - minX) / 2 + 9
	local halfH = (maxY - minY) / 2 + 6
	local fit = math.max(halfW / (math.tan(hfov / 2) * useW), halfH / math.tan(vfov / 2))
	local dist = math.clamp(fit, 26, 84)
	-- Zoom only when the framing really needs it (small changes are ignored), so the camera doesn't breathe in
	-- and out with every step.
	if not cam.DistTarget or dist > cam.DistTarget + 1 or dist < cam.DistTarget - 6 then
		cam.DistTarget = dist
	end
	dist = cam.DistTarget
	-- The focus never leaves the stage area, even when someone is flying toward a blast zone.
	local half = (match.StageHalf or 30) + 22
	local focus = Vector3.new(
		math.clamp((minX + maxX) / 2, origin.X - half, origin.X + half),
		math.clamp((minY + maxY) / 2 + 2, origin.Y + 2, origin.Y + 36),
		match.PlaneZ
	)

	-- Angle changes: hold one angle a while, then glide to the next (never cuts mid-fight).
	if now >= cam.NextAngle then
		cam.AngleIndex = cam.AngleIndex % #ANGLES + 1
		cam.NextAngle = now + ANGLE_HOLD
	end
	local yaw = ANGLES[cam.AngleIndex]
	local blend = 1 - math.exp(-dt * 1.8) -- calm follow

	-- Countdown: start wide and high, sweep in to the fight framing.
	if match.Phase == "Countdown" then
		if not cam.Sweep then
			local left = math.max(1, (match.EndsAt or 0) - Workspace:GetServerTimeNow())
			cam.Sweep = { Start = now, Length = left }
			cam.Focus = nil
		end
		local t = math.clamp((now - cam.Sweep.Start) / cam.Sweep.Length, 0, 1)
		local e = 1 - (1 - t) ^ 3
		dist = dist + 22 * (1 - e)
		focus += Vector3.new(0, 4 * (1 - e), 0)
		blend = 1
	else
		cam.Sweep = nil
	end

	-- Close-ups (KO, Super) and punch-ins override the framing for a moment.
	if cam.Close then
		if now < cam.Close.Until then
			local c = cam.Close
			if c.Follow and c.Follow.Parent then
				c.Point = c.Follow.Position + Vector3.new(0, 1.5, 0)
			end
			focus, dist, yaw = c.Point, c.Dist, c.Yaw
			blend = 1 - math.exp(-dt * 3) -- a gentle push toward the Super, not a lunge
		else
			cam.Close = nil
		end
	elseif cam.Punch then
		local p = cam.Punch
		if now < p.Until then
			local k = math.sin(math.clamp((now - p.Start) / (p.Until - p.Start), 0, 1) * math.pi)
			dist *= 1 - p.Strength * k
			focus = focus:Lerp(Vector3.new(p.Point.X, p.Point.Y, match.PlaneZ), 0.4 * k)
			blend = 1 - math.exp(-dt * 4)
		else
			cam.Punch = nil
		end
	end

	if not cam.Focus then
		cam.Focus, cam.Dist, cam.Yaw = focus, dist, yaw
	end
	cam.Focus = cam.Focus:Lerp(focus, blend)
	-- Zoom out a bit faster than in (so nobody leaves the screen), both smooth.
	local zoomRate = dist > cam.Dist and 1.6 or 0.9
	cam.Dist += (dist - cam.Dist) * (cam.Close and blend or (1 - math.exp(-dt * zoomRate)))
	cam.Yaw += (yaw - cam.Yaw) * (1 - math.exp(-dt * 0.5)) -- angle glides very slowly, like a crane
	if cam.Close or match.Phase == "Countdown" then
		cam.Yaw += (yaw - cam.Yaw) * blend
	end
	local turn = CFrame.Angles(0, math.rad(cam.Yaw), 0)
	local offset = turn * Vector3.new(0, 0, cam.Dist)
	-- Slide the view right by half the covered strip, so the fighters sit in the middle of the open space.
	local slide = turn * Vector3.new((1 - useW) * cam.Dist * math.tan(hfov / 2), 0, 0)
	local position = cam.Focus + slide + offset + Vector3.new(0, 3 + cam.Dist * 0.06, 0)
	local cf = CFrame.lookAt(position, cam.Focus + slide)
	if shake > 0 then
		-- Smooth shake (a quick wobble, not random per-frame jitter), short and gentle for kids.
		shake = math.max(0, shake - dt * 4)
		local s = shake * 0.22
		local t = now * 38
		cf = cf * CFrame.new(math.sin(t) * s, math.cos(t * 1.3) * s * 0.7, 0)
	end
	camera.CFrame = cf
end)

-- Action bar: big move buttons with the move's name and a cooldown sweep. Always shown in fights
-- (PC and phone), and in the lobby on phones. Clicking works as well as the keys.
local touch = UserInputService.TouchEnabled
local actionGui = Instance.new("ScreenGui")
actionGui.Name = "MixActions"
actionGui.ResetOnSpawn = false
actionGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets -- clear of the iPad home bar and rounded corners
actionGui.Parent = player:WaitForChild("PlayerGui")
local bar = Instance.new("Frame")
bar.Name = "Bar"
bar.BackgroundTransparency = 1
bar.AnchorPoint = Vector2.new(1, 1)
bar.Size = UDim2.fromOffset(260, 260)
-- Touch: the cluster sits in the bottom-right corner under the right thumb (our own Jump button
-- replaces Roblox's in fights). Mouse and keyboard: above the corner, out of the way.
bar.Position = touch and UDim2.new(1, -18, 1, -22) or UDim2.new(1, -14, 1, -120)
bar.Parent = actionGui
if touch then
	touchFrame = bar
end
local barScale = Instance.new("UIScale")
barScale.Parent = bar

-- Touch layout: an arc around the big Jab button, every button far above the 44pt minimum.
local ACTIONS = touch
		and {
			{ Kind = "Light", Key = "", Color = Color3.fromRGB(235, 235, 250), Pos = UDim2.fromOffset(200, 200), Size = 108 },
			{ Kind = "Heavy", Key = "", Color = Color3.fromRGB(255, 80, 90), Pos = UDim2.fromOffset(82, 212), Size = 86 },
			{ Kind = "Special", Key = "", Color = Color3.fromRGB(255, 205, 50), Pos = UDim2.fromOffset(104, 106), Size = 86 },
			{ Kind = "Jump", Key = "", Color = Color3.fromRGB(120, 230, 140), Pos = UDim2.fromOffset(212, 84), Size = 86 },
			{ Kind = "Dodge", Key = "", Color = Color3.fromRGB(100, 200, 255), Pos = UDim2.fromOffset(-8, 186), Size = 68 },
			{ Kind = "Super", Key = "", Color = Color3.fromRGB(255, 150, 30), Pos = UDim2.fromOffset(18, 112), Size = 72 },
		}
	or {
		{ Kind = "Light", Key = "Click", Color = Color3.fromRGB(235, 235, 250), Pos = UDim2.fromOffset(160, 150), Size = 86 },
		{ Kind = "Heavy", Key = "E", Color = Color3.fromRGB(255, 80, 90), Pos = UDim2.fromOffset(60, 170), Size = 86 },
		{ Kind = "Special", Key = "Q", Color = Color3.fromRGB(255, 205, 50), Pos = UDim2.fromOffset(110, 60), Size = 92 },
		{ Kind = "Dodge", Key = "F", Color = Color3.fromRGB(100, 200, 255), Pos = UDim2.fromOffset(200, 50), Size = 64 },
		{ Kind = "Super", Key = "R", Color = Color3.fromRGB(255, 150, 30), Pos = UDim2.fromOffset(-32, 178), Size = 72 },
	}
local buttons = {}
for _, spec in ACTIONS do
	local b = Instance.new("TextButton")
	b.Name = spec.Kind
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Size = UDim2.fromOffset(spec.Size, spec.Size)
	b.Position = spec.Pos
	b.BackgroundColor3 = spec.Color
	b.BackgroundTransparency = 0.1
	b.Text = ""
	b.AutoButtonColor = true
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = b
	local outline = Instance.new("UIStroke")
	outline.Thickness = 3
	outline.Color = Color3.new(1, 1, 1)
	outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	outline.Parent = b
	local icon = Instance.new("TextLabel")
	icon.BackgroundTransparency = 1
	icon.Size = UDim2.fromScale(1, 0.5)
	icon.Position = UDim2.fromScale(0, 0.08)
	icon.TextScaled = true
	icon.Font = Enum.Font.GothamBlack
	icon.Text = ""
	icon.Parent = b
	local name = Instance.new("TextLabel")
	name.BackgroundTransparency = 1
	name.Size = UDim2.new(1, -8, 0.3, 0)
	name.Position = UDim2.new(0, 4, 0.58, 0)
	name.TextScaled = true
	name.Font = Enum.Font.GothamBlack
	name.TextColor3 = Color3.fromRGB(25, 20, 40)
	name.Text = spec.Kind
	name.Parent = b
	local key = Instance.new("TextLabel")
	key.BackgroundColor3 = Color3.fromRGB(25, 20, 40)
	key.TextColor3 = Color3.new(1, 1, 1)
	key.Size = UDim2.fromOffset(spec.Key == "Click" and 44 or 24, 22)
	key.AnchorPoint = Vector2.new(0.5, 0.5)
	key.Position = UDim2.fromScale(0.5, 0)
	key.Font = Enum.Font.GothamBlack
	key.TextSize = 14
	key.Text = spec.Key
	key.Visible = spec.Key ~= ""
	local keyCorner = Instance.new("UICorner")
	keyCorner.CornerRadius = UDim.new(0, 6)
	keyCorner.Parent = key
	key.Parent = b
	local shade = Instance.new("Frame")
	shade.Name = "Cooldown"
	shade.BackgroundColor3 = Color3.new(0, 0, 0)
	shade.BackgroundTransparency = 0.45
	shade.AnchorPoint = Vector2.new(0, 1)
	shade.Position = UDim2.fromScale(0, 1)
	shade.Size = UDim2.fromScale(1, 0)
	shade.BorderSizePixel = 0
	local shadeCorner = Instance.new("UICorner")
	shadeCorner.CornerRadius = UDim.new(1, 0)
	shadeCorner.Parent = shade
	shade.Parent = b
	b.Parent = bar
	if spec.Kind == "Jump" then
		-- Our own jump button: press = jump (and air jumps), hold = full hop, tap = short hop.
		b.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				touchJumpHeld = true
				freshJumpPress = true
				onJump(true)
			end
		end)
		b.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				touchJumpHeld = false
			end
		end)
	elseif spec.Kind == "Heavy" then
		b.InputBegan:Connect(function(input)
			if (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) and not editing then
				startCharge()
			end
		end)
		b.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				releaseCharge()
			end
		end)
	else
		-- Fire on press, not on release: a tap used to wait for the finger to lift, which felt late in a fight.
		-- Holding JAB keeps jabbing (the input buffer fires each one the moment the last is done), so kids
		-- can hold it instead of tapping as fast as they can.
		b.InputBegan:Connect(function(input)
			if editing or not (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) then
				return
			end
			if spec.Kind == "Dodge" then
				dodge()
			elseif spec.Kind == "Light" then
				attack("Light")
				-- The finger's own input object says when it lifts (even if it slid off the button).
				task.spawn(function()
					local stopAt = os.clock() + 8 -- never jab forever if a touch end is ever missed
					task.wait(0.3) -- a quick tap is one jab
					while input.UserInputState == Enum.UserInputState.Begin or input.UserInputState == Enum.UserInputState.Change do
						if os.clock() > stopAt or editing then
							break
						end
						attack("Light")
						task.wait(0.1)
					end
				end)
			else
				attack(spec.Kind)
			end
		end)
	end
	-- Press feel: the button squishes in under your thumb and springs back when you let go.
	local squish = Instance.new("UIScale")
	squish.Parent = b
	b.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			TweenService:Create(squish, TweenInfo.new(0.05), { Scale = 0.86 }):Play()
		end
	end)
	b.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			TweenService:Create(squish, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end
	end)
	buttons[spec.Kind] = { Button = b, Icon = icon, Name = name, Shade = shade, Total = 1, Home = spec.Pos, Size = spec.Size }
end

-- Your control settings (Menu > Controls), saved to your profile: button size, how see-through they are,
-- and where each button sits (drag them in "Move buttons" mode).
local HttpService = game:GetService("HttpService")
local prefs = { Size = 1, Opacity = 0.1, Offsets = {} }
local function applyPrefs()
	local raw = player:GetAttribute("Controls")
	if type(raw) == "string" then
		local ok, data = pcall(HttpService.JSONDecode, HttpService, raw)
		if ok and type(data) == "table" then
			prefs = data
			prefs.Offsets = prefs.Offsets or {}
		end
	end
	for kind, info in buttons do
		local off = prefs.Offsets[kind]
		local home = info.Home
		info.Button.Position = off and UDim2.fromOffset(home.X.Offset + off[1], home.Y.Offset + off[2]) or home
		info.Button.BackgroundTransparency = math.clamp(prefs.Opacity or 0.1, 0, 0.8)
	end
	barScale:SetAttribute("Pref", math.clamp(prefs.Size or 1, 0.7, 1.5))
end
player:GetAttributeChangedSignal("Controls"):Connect(applyPrefs)
task.defer(applyPrefs)

-- "Move buttons" mode: the bar shows (even in the lobby) and you drag each button where you like.
local dragging = nil -- { Kind, StartInput, StartOffset }
for kind, info in buttons do
	info.Button.InputBegan:Connect(function(input)
		if editing and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) then
			local off = prefs.Offsets[kind] or { 0, 0 }
			dragging = { Kind = kind, Start = Vector2.new(input.Position.X, input.Position.Y), Off = off }
		end
	end)
end
UserInputService.InputChanged:Connect(function(input)
	if dragging and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseMovement) then
		local scale = barScale.Scale > 0 and barScale.Scale or 1
		local delta = (Vector2.new(input.Position.X, input.Position.Y) - dragging.Start) / scale
		local info = buttons[dragging.Kind]
		local off = { math.floor(dragging.Off[1] + delta.X), math.floor(dragging.Off[2] + delta.Y) }
		prefs.Offsets[dragging.Kind] = off
		info.Button.Position = UDim2.fromOffset(info.Home.X.Offset + off[1], info.Home.Y.Offset + off[2])
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if dragging and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) then
		dragging = nil
		player:SetAttribute("ControlsDraft", HttpService:JSONEncode(prefs)) -- the Controls panel saves it
	end
end)

-- Names and icons follow your equipped parts.
local function refreshLabels()
	local character = player.Character
	if not character then
		return
	end
	local head = Config.Parts[character:GetAttribute("Head") or ""]
	local arms = Config.Parts[character:GetAttribute("Arms") or ""]
	local weapon = Config.Weapons[character:GetAttribute("Weapon") or ""]
	if weapon then
		-- Holding a weapon: the Jab button swings it (and shows uses left).
		buttons.Light.Icon.Text = weapon.Icon
		buttons.Light.Name.Text = weapon.Name:match("%S+$") .. " x" .. (character:GetAttribute("WeaponUses") or 0)
	else
		buttons.Light.Icon.Text = "👊"
		buttons.Light.Name.Text = "Jab"
	end
	buttons.Heavy.Icon.Text = arms and arms.Icon or "💪"
	buttons.Heavy.Name.Text = arms and arms.Move.Name or "Heavy"
	buttons.Special.Icon.Text = head and head.Icon or "✨"
	buttons.Special.Name.Text = head and head.Move.Name or "Special"
	buttons.Dodge.Icon.Text = "💨"
	buttons.Dodge.Name.Text = "Dodge"
	buttons.Super.Icon.Text = "🔥"
	buttons.Super.Name.Text = "SUPER"
	if buttons.Jump then
		buttons.Jump.Icon.Text = "⬆"
		buttons.Jump.Name.Text = "Jump"
	end
end

Remotes.Notify.OnClientEvent:Connect(function(msg)
	if msg.Type == "Cooldown" and buttons[msg.Kind] then
		buttons[msg.Kind].Total = msg.Seconds
	end
end)

-- In fights on touch screens, Roblox's own jump button is hidden (ours replaces it, inside the cluster).
local function defaultJumpButton()
	local touchGui = player.PlayerGui:FindFirstChild("TouchGui")
	local frame = touchGui and touchGui:FindFirstChild("TouchControlFrame")
	return frame and frame:FindFirstChild("JumpButton")
end

local function fitBar()
	local camera = Workspace.CurrentCamera
	if camera then
		-- Phones get a slightly smaller cluster; tablets and PCs full size.
		barScale.Scale = math.clamp(camera.ViewportSize.Y / 700, 0.72, 1.1) * (barScale:GetAttribute("Pref") or 1)
	end
end
fitBar()
barScale:GetAttributeChangedSignal("Pref"):Connect(fitBar) -- control size setting
if Workspace.CurrentCamera then
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fitBar)
end

local labelClock = 0
RunService.Heartbeat:Connect(function(dt)
	editing = player:GetAttribute("EditControls") == true
	bar.Visible = editing or (match ~= nil and not player:GetAttribute("PanelOpen") and not player:GetAttribute("WinPopup"))
	-- Charging a smash: the Heavy button swells and glows gold until you let go.
	local heavy = buttons.Heavy and buttons.Heavy.Button
	if bar.Visible and heavy then
		local k = chargeStart and math.clamp((os.clock() - chargeStart) / CHARGE_TIME, 0, 1) or 0
		local st = heavy:FindFirstChildOfClass("UIStroke")
		if st then
			st.Color = k > 0 and Color3.fromRGB(255, 220, 60) or Color3.new(1, 1, 1)
			st.Thickness = 3 + 5 * k
		end
		heavy.Size = UDim2.fromOffset(buttons.Heavy.Size * (1 + 0.25 * k), buttons.Heavy.Size * (1 + 0.25 * k))
	end
	if touch then
		-- In fights our Jump button (in the action bar); in the lobby Roblox's own (our bar is hidden there).
		local jump = defaultJumpButton()
		if jump then
			jump.Visible = not bar.Visible
		end
		if buttons.Jump then
			buttons.Jump.Button.Visible = true
		end
	end
	if not bar.Visible then
		-- A finger still down when the buttons hide may never send its release.
		touchJumpHeld = false
		chargeStart = nil
		return
	end
	labelClock += dt
	if labelClock > 0.5 then
		labelClock = 0
		refreshLabels()
	end
	local now = os.clock()
	for kind, info in buttons do
		if kind == "Super" then
			-- The Super button fills with your meter and pulses when it's ready.
			local character = player.Character
			local meter = character and character:GetAttribute("Super") or 0
			local ready = meter >= F.SuperMax
			info.Button.Visible = match ~= nil
			info.Shade.Size = UDim2.fromScale(1, 1 - math.clamp(meter / F.SuperMax, 0, 1))
			info.Button.Rotation = ready and math.sin(now * 8) * 6 or 0
			info.Button.BackgroundTransparency = ready and 0 or 0.35
		else
			local left = math.max(0, (localCool[kind] or 0) - now)
			local total = kind == "Dodge" and F.DodgeCooldown or info.Total
			info.Shade.Size = UDim2.fromScale(1, math.clamp(left / math.max(total, 0.01), 0, 1))
		end
	end
end)


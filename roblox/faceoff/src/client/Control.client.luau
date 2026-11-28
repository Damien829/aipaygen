-- Controls and camera: attacks, dodge, multi-jumps (from your legs), knockback, the flat
-- side-view arena movement, one-way platforms, the fight camera and mobile action buttons.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local player = Players.LocalPlayer
local F = Config.Fight

local match = nil -- current arena state from the server (nil in the lobby)
local stunUntil = 0
local stunToken = nil
local tumbleFacing = Vector3.new(1, 0, 0)
local tumbleAngle = 0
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
local camPos = nil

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
local wasGrounded = true
local pendingAttack = nil -- { Kind, At } buffered input
local controllingJumps = false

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
		camPos = nil
		setReset(false)
	elseif not match and wasIn then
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
	if flinch then
		-- Small hit: stay on your feet and slide back a little.
		flinchVelocity = Vector3.new(velocity.X, 0, velocity.Z)
		flinchStart = os.clock()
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
	tumbleSpeed = velocity.Magnitude > 65 and (velocity.X >= 0 and -1 or 1) * math.clamp(velocity.Magnitude / 9, 8, 20) or 0
	dashUntil = 0
	humanoid.PlatformStand = true
	root.AssemblyLinearVelocity = velocity
	shake = math.max(shake, math.clamp(velocity.Magnitude / 120, 0.2, 1.2))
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
		camPos = nil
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
			shake = math.max(shake, math.clamp(msg.Power / 160, 0.15, 0.8))
		end
	elseif msg.Type == "KO" then
		shake = math.max(shake, 1)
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
local function attack(kind)
	local character = player.Character
	if not character or os.clock() < stunUntil or parked then
		return
	end
	if (localCool[kind] or 0) > os.clock() then
		-- Input buffer: pressed a little early? It fires the moment the move is ready.
		pendingAttack = { Kind = kind, At = os.clock() }
		return
	end
	pendingAttack = nil
	Remotes.Attack:FireServer(kind)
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

UserInputService.InputBegan:Connect(function(input, processed)
	if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA then
		freshJumpPress = true
	end
	if processed then
		return
	end
	local key = input.KeyCode
	local t = input.UserInputType
	if t == Enum.UserInputType.MouseButton1 or key == Enum.KeyCode.ButtonX then
		attack("Light")
	elseif key == Enum.KeyCode.E or key == Enum.KeyCode.ButtonY or (t == Enum.UserInputType.MouseButton2 and match) then
		attack("Heavy")
	elseif key == Enum.KeyCode.Q or key == Enum.KeyCode.ButtonB then
		attack("Special")
	elseif key == Enum.KeyCode.F or key == Enum.KeyCode.ButtonR1 then
		dodge()
	end
end)

-- Extra air jumps from your legs ----------------------------------------------------------------------------
local function onJump()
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
	if not inAir then
		return
	end
	-- Holding the key repeats JumpRequest; only a new press spends an air jump (touch taps always count).
	local keyboard = UserInputService:IsKeyDown(Enum.KeyCode.Space)
	if keyboard and not freshJumpPress then
		return
	end
	freshJumpPress = false
	if now - lastGroundJump < 0.18 or now - lastAirJump < 0.2 or airJumpsLeft <= 0 then
		return
	end
	airJumpsLeft -= 1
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
	if character:GetAttribute("AirDash") then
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
UserInputService.JumpRequest:Connect(onJump)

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
	humanoid.StateChanged:Connect(function(_, new)
		if new == Enum.HumanoidStateType.Landed or new == Enum.HumanoidStateType.Running then
			airJumpsLeft = character:GetAttribute("AirJumps") or 1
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

-- Per-frame movement (runs right after Roblox's own controls so it can override them) ---------------------------
local function softPlatforms(root, humanoid, dropping)
	local feet = root.Position.Y - humanoid.HipHeight - root.Size.Y / 2
	local rising = root.AssemblyLinearVelocity.Y > 2 -- jumping up through it
	for _, plat in CollectionService:GetTagged("SoftPlatform") do
		local top = plat.Position.Y + plat.Size.Y / 2
		plat.CanCollide = not dropping and not rising and feet >= top - 0.7
	end
end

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
	-- Buffered attack: fire it the moment it's ready (within 0.12s of the press).
	if pendingAttack then
		if now - pendingAttack.At > 0.12 then
			pendingAttack = nil
		elseif (localCool[pendingAttack.Kind] or 0) <= now then
			attack(pendingAttack.Kind)
		end
	end
	if match and not controllingJumps then
		controllingJumps = true
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false) -- we do Smash-style jumps
	elseif not match and controllingJumps then
		controllingJumps = false
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
		humanoid.WalkSpeed = character:GetAttribute("RunSpeed") or 16
		squatUntil = 0
	end
	if match and not parked then
		local mv = moveVector()
		local canMove = character:GetAttribute("CanMove") ~= false
		local runSpeed = character:GetAttribute("RunSpeed") or 22
		local grounded = humanoid.FloorMaterial ~= Enum.Material.Air and math.abs(root.AssemblyLinearVelocity.Y) < 6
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
				local held = UserInputService:IsKeyDown(Enum.KeyCode.Space) or humanoid.Jump
				local power = (character:GetAttribute("JumpPow") or 52) * (held and 1 or MOVE.ShortHop)
				root.AssemblyLinearVelocity = Vector3.new(vx, power, 0)
				humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
				lastGroundJump = now
				skidding = false
			end
		end

		-- Fall speed: a terminal velocity, and fast-fall by holding down after the peak.
		if not grounded and not stunned then
			local v = root.AssemblyLinearVelocity
			if mv.Z > 0.6 and v.Y <= 2 and not fastFalling then
				fastFalling = true
				localAnim:Fire(character, "FastFall")
			end
			local cap = fastFalling and MOVE.FastFall or MOVE.TerminalFall
			-- Fast-fall snaps straight to the fast speed; a normal fall just can't exceed the cap.
			if (fastFalling and v.Y > -cap) or v.Y < -cap then
				root.AssemblyLinearVelocity = Vector3.new(v.X, -cap, v.Z)
			end
		end
		if grounded and not wasGrounded then
			fastFalling = false
		end
		wasGrounded = grounded
		local z = match.PlaneZ
		if math.abs(root.Position.Z - z) > 0.05 then
			root.CFrame = root.CFrame + Vector3.new(0, 0, z - root.Position.Z)
		end
		local v = root.AssemblyLinearVelocity
		if math.abs(v.Z) > 0.01 then
			root.AssemblyLinearVelocity = Vector3.new(v.X, v.Y, 0)
		end
		softPlatforms(root, humanoid, mv.Z > 0.6)
	end
	if now < dashUntil and not stunned and not parked then
		local v = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(dashDir.X * F.DodgeSpeed, math.max(v.Y, -8), dashDir.Z * F.DodgeSpeed)
	end
	if character:GetAttribute("Glide") and not stunned and not parked then
		local held = UserInputService:IsKeyDown(Enum.KeyCode.Space) or humanoid.Jump
		local v = root.AssemblyLinearVelocity
		if held and v.Y < -10 then
			root.AssemblyLinearVelocity = Vector3.new(v.X, -10, v.Z)
		end
	end
end)

-- Fight camera: a side view that follows everyone and zooms with the spread -----------------------------------
RunService:BindToRenderStep("MixCamera", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local camera = Workspace.CurrentCamera
	if not match then
		if shake > 0 then
			shake = math.max(0, shake - dt * 3)
		end
		return
	end
	camera.CameraType = Enum.CameraType.Scriptable
	local b = match.Bounds
	local minX, maxX, minY, maxY = math.huge, -math.huge, math.huge, -math.huge
	local count = 0
	local function add(model)
		local root = model and model:FindFirstChild("HumanoidRootPart")
		if root then
			local p = root.Position
			if p.X > b.MinX and p.X < b.MaxX and p.Y > b.MinY and p.Y < b.MaxY then
				minX, maxX = math.min(minX, p.X), math.max(maxX, p.X)
				minY, maxY = math.min(minY, p.Y), math.max(maxY, p.Y)
				count += 1
			end
		end
	end
	for _, fighter in match.Fighters do
		if not fighter.Out then
			add(fighter.Model)
		end
	end
	local origin = match.Origin
	if count == 0 then
		minX, maxX, minY, maxY = origin.X - 20, origin.X + 20, origin.Y, origin.Y + 10
	end
	local cx = math.clamp((minX + maxX) / 2, b.MinX + 25, b.MaxX - 25)
	local cy = math.clamp((minY + maxY) / 2, b.MinY + 25, b.MaxY - 30)
	local spread = math.max((maxX - minX) * 0.85, (maxY - minY) * 1.5)
	local dist = math.clamp(spread * 0.6 + 20, 26, 85) -- close enough to see every punch
	local target = Vector3.new(cx, cy + 4, match.PlaneZ + dist)
	if not camPos then
		camPos = target
	end
	camPos = camPos:Lerp(target, 1 - math.exp(-dt * 5))
	local cf = CFrame.lookAt(camPos, Vector3.new(camPos.X, camPos.Y - 3, match.PlaneZ))
	if shake > 0 then
		shake = math.max(0, shake - dt * 3)
		local s = shake * 0.6
		cf = cf * CFrame.new((math.random() - 0.5) * s, (math.random() - 0.5) * s, 0)
	end
	camera.CFrame = cf
end)

-- Action bar: big move buttons with the move's name and a cooldown sweep. Always shown in fights
-- (PC and phone), and in the lobby on phones. Clicking works as well as the keys.
local touch = UserInputService.TouchEnabled
local actionGui = Instance.new("ScreenGui")
actionGui.Name = "MixActions"
actionGui.ResetOnSpawn = false
actionGui.Parent = player:WaitForChild("PlayerGui")
local bar = Instance.new("Frame")
bar.Name = "Bar"
bar.BackgroundTransparency = 1
bar.AnchorPoint = Vector2.new(1, 1)
bar.Size = UDim2.fromOffset(250, 250)
bar.Position = UDim2.new(1, -14, 1, -120)
bar.Parent = actionGui

local ACTIONS = {
	{ Kind = "Light", Key = touch and "" or "Click", Color = Color3.fromRGB(235, 235, 250), Pos = UDim2.fromOffset(160, 150), Size = 86 },
	{ Kind = "Heavy", Key = touch and "" or "E", Color = Color3.fromRGB(255, 80, 90), Pos = UDim2.fromOffset(60, 170), Size = 86 },
	{ Kind = "Special", Key = touch and "" or "Q", Color = Color3.fromRGB(255, 205, 50), Pos = UDim2.fromOffset(110, 60), Size = 92 },
	{ Kind = "Dodge", Key = touch and "" or "F", Color = Color3.fromRGB(100, 200, 255), Pos = UDim2.fromOffset(200, 50), Size = 64 },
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
	b.Activated:Connect(function()
		if spec.Kind == "Dodge" then
			dodge()
		else
			attack(spec.Kind)
		end
	end)
	buttons[spec.Kind] = { Button = b, Icon = icon, Name = name, Shade = shade, Total = 1 }
end

-- Names and icons follow your equipped parts.
local function refreshLabels()
	local character = player.Character
	if not character then
		return
	end
	local head = Config.Parts[character:GetAttribute("Head") or ""]
	local arms = Config.Parts[character:GetAttribute("Arms") or ""]
	buttons.Light.Icon.Text = "👊"
	buttons.Light.Name.Text = "Jab"
	buttons.Heavy.Icon.Text = arms and arms.Icon or "💪"
	buttons.Heavy.Name.Text = arms and arms.Move.Name or "Heavy"
	buttons.Special.Icon.Text = head and head.Icon or "✨"
	buttons.Special.Name.Text = head and head.Move.Name or "Special"
	buttons.Dodge.Icon.Text = "💨"
	buttons.Dodge.Name.Text = "Dodge"
end

Remotes.Notify.OnClientEvent:Connect(function(msg)
	if msg.Type == "Cooldown" and buttons[msg.Kind] then
		buttons[msg.Kind].Total = msg.Seconds
	end
end)

local labelClock = 0
RunService.Heartbeat:Connect(function(dt)
	bar.Visible = match ~= nil or touch
	if not bar.Visible then
		return
	end
	labelClock += dt
	if labelClock > 0.5 then
		labelClock = 0
		refreshLabels()
	end
	local now = os.clock()
	for kind, info in buttons do
		local left = math.max(0, (localCool[kind] or 0) - now)
		local total = kind == "Dodge" and F.DodgeCooldown or info.Total
		info.Shade.Size = UDim2.fromScale(1, math.clamp(left / math.max(total, 0.01), 0, 1))
	end
end)


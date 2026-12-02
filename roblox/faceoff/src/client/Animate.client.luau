-- Plays the SMASH Animation Pack (src/shared/AnimPack.luau) on every fighter this client sees.
--
-- In a fight the whole body is posed in layers:
--   base   = guard stance (breathing + boxer's bounce), shuffle-steps when moving,
--            a tucked pose in the air, or a tumble when launched
--   action = the keyframed attack / dodge / reaction on top, with easing curves and
--            overlapping action (forearms whip after the shoulder, the head settles last)
-- Every change of pose is smoothed, so nothing ever snaps. In the lobby only the upper body is
-- posed while an attack plays, over Roblox's own walk animation.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Pack = require(ReplicatedStorage.Shared.AnimPack)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local A, P = Pack.A, Pack.P
local JOINTS, UPPER, LAG = Pack.Joints, Pack.Upper, Pack.Lag
local AIR, TUMBLE, ANIMS = Pack.Air, Pack.Tumble, Pack.Anims

-- Moves that already pose the legs a lot (kicks, knees, sweeps) or are emotes: the whole-body "drive"
-- below is only added to the others (punches, specials), so every punch also uses the legs.
local LEG_HEAVY = {}
for key, frames in ANIMS do
	if string.sub(key, 1, 5) == "Emote" then
		LEG_HEAVY[key] = true
	else
		for _, frame in frames do
			for _, j in { "RH", "LH", "RK", "LK" } do
				local cf = frame[2][j]
				if cf then
					local x = cf:ToEulerAnglesXYZ()
					if math.abs(x) > math.rad(j:sub(2, 2) == "H" and 45 or 60) then
						LEG_HEAVY[key] = true
					end
				end
			end
		end
	end
end
local STYLES = Pack.Styles

local function styleOf(model)
	return STYLES[model:GetAttribute("Style") or "Boxer"] or STYLES.Boxer
end
local IDENTITY = CFrame.new()
local DEFAULT_EASE = { Enum.EasingStyle.Sine, Enum.EasingDirection.InOut }

local state = {} -- [Model] = per-fighter animation state

local function info(model)
	local s = state[model]
	if not s then
		s = { Pose = {}, Vel = {}, Applied = {}, Weight = 0, Phase = math.random() * 10, TumbleUntil = 0, Move = 0, Step = 0 }
		state[model] = s
	end
	return s
end

local function motors(model, s)
	local cached = s.Motors
	if cached and cached.RS and cached.RS:IsDescendantOf(model) then
		return cached
	end
	cached = {}
	for joint, spec in JOINTS do
		local part = model:FindFirstChild(spec[1])
		local motor = part and part:FindFirstChild(spec[2])
		if motor and (motor:IsA("Motor6D") or motor:IsA("AnimationConstraint")) then
			cached[joint] = motor
		end
	end
	if cached.RS and cached.W then
		s.Motors = cached
		s.Pose = {}
		s.Vel = {}
		s.Applied = {}
	end
	return cached
end

-- Glowing streaks behind the hands and feet while an attack plays ---------------------------------
local TRAIL_LIMBS = { "RightHand", "LeftHand", "RightFoot", "LeftFoot" }
local function trails(model, s)
	if s.Trails then
		return s.Trails
	end
	s.Trails = {}
	for _, limbName in TRAIL_LIMBS do
		local limb = model:FindFirstChild(limbName)
		if limb and limb:IsA("BasePart") then
			local a0 = Instance.new("Attachment")
			a0.Position = Vector3.new(0, 0.35, 0)
			a0.Parent = limb
			local a1 = Instance.new("Attachment")
			a1.Position = Vector3.new(0, -0.35, 0)
			a1.Parent = limb
			local trail = Instance.new("Trail")
			trail.Attachment0 = a0
			trail.Attachment1 = a1
			trail.Lifetime = 0.18
			trail.MinLength = 0.05
			trail.FaceCamera = true
			trail.LightEmission = 1
			trail.Transparency = NumberSequence.new(0.2, 1)
			trail.WidthScale = NumberSequence.new(1, 0.1)
			trail.Enabled = false
			trail.Parent = limb
			table.insert(s.Trails, trail)
		end
	end
	return s.Trails
end

local QUIET = { Flinch = true, BodyFlinch = true, Hurt = true, Stagger = true, Winded = true, Dodge = true, Land = true, JumpSquat = true, Skid = true, FastFall = true }
local function streak(model, s, key, seconds)
	if QUIET[key] or game:GetService("Players").LocalPlayer:GetAttribute("LightFX") then
		return
	end
	local part = Config.Parts[key]
	local color = part and part.Move and part.Move.Color or Color3.new(1, 1, 1)
	local token = {}
	s.TrailToken = token
	for _, trail in trails(model, s) do
		trail.Color = ColorSequence.new(color)
		trail.Enabled = true
	end
	task.delay(seconds, function()
		if s.TrailToken == token then
			for _, trail in trails(model, s) do
				trail.Enabled = false
			end
		end
	end)
end

local function play(model, key)
	if not model or not model:IsA("Model") then
		return
	end
	local s = info(model)
	if key == "Light" then
		-- Clicking strings a boxing combination: jab, cross, lead hook, rear hook.
		local now = os.clock()
		if now - (s.LastLight or 0) > 0.9 then
			s.Combo = 0
		end
		s.LastLight = now
		local combo = styleOf(model).Combo
		s.Combo = (s.Combo or 0) % #combo + 1
		key = combo[s.Combo]
	end
	local frames = ANIMS[key]
	if frames then
		s.Anim = { Frames = frames, Start = os.clock(), Key = key }
		streak(model, s, key, frames[#frames][1] * 0.65)
	end
end

-- Sampling ----------------------------------------------------------------------------------------------
local function ease(alpha, spec)
	spec = spec or DEFAULT_EASE
	return TweenService:GetValue(math.clamp(alpha, 0, 1), spec[1], spec[2])
end

-- The keyframed pose of `joint` at time t; joints a keyframe skips come from `base`.
local function sample(frames, t, joint, base)
	if t <= 0 then
		return frames[1][2][joint] or base
	end
	for i = 1, #frames - 1 do
		local a, b = frames[i], frames[i + 1]
		if t < b[1] then
			local alpha = ease((t - a[1]) / (b[1] - a[1]), b[3])
			local pa = a[2][joint] or base
			local pb = b[2][joint] or base
			return pa:Lerp(pb, alpha)
		end
	end
	return base
end

-- Roblox rounds a Transform slightly when it applies it, so compare with a small tolerance.
local function same(a, b)
	return (a.Position - b.Position).Magnitude < 1e-3 and a.LookVector:Dot(b.LookVector) > 0.99999 and a.UpVector:Dot(b.UpVector) > 0.99999
end

-- The pose Roblox's own Animator gave this joint this frame (players in the lobby).
local function animatorPose(s, joint, motor, owned)
	if owned then
		return IDENTITY
	end
	local current = motor.Transform
	local prev = s.Applied[joint]
	if prev and same(current, prev.Result) then
		return prev.Base
	end
	return current
end

-- Joint springs -------------------------------------------------------------------------------------------
-- Every joint chases its target pose like a muscle on a spring instead of snapping to it. A slightly
-- under-damped spring overshoots a little and settles: that is the follow-through that makes a punch
-- carry weight, a landing compress, and a hit visibly rock the body (hits push the springs directly).
local function spring(cur, vel, goal, omega, zeta, dt)
	local delta = cur:ToObjectSpace(goal)
	local axis, angle = delta:ToAxisAngle()
	local rotErr = axis * angle
	local posErr = goal.Position - cur.Position
	local k, c = omega * omega, 2 * zeta * omega
	vel.R += (rotErr * k - vel.R * c) * dt
	vel.T += (posErr * k - vel.T * c) * dt
	local step = vel.R * dt
	local m = step.Magnitude
	local rotation = cur.Rotation
	if m > 1e-7 then
		rotation = rotation * CFrame.fromAxisAngle(step / m, m)
	end
	return CFrame.new(cur.Position + vel.T * dt) * rotation
end

-- Ground check (for the air pose and the shuffle) -----------------------------------------------------------
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local function grounded(model, root, humanoid)
	if math.abs(root.AssemblyLinearVelocity.Y) > 9 then
		return false
	end
	local ignore = { model }
	for _, name in { "FX", "LocalFX" } do
		local folder = Workspace:FindFirstChild(name)
		if folder then
			table.insert(ignore, folder)
		end
	end
	rayParams.FilterDescendantsInstances = ignore
	local reach = (humanoid and humanoid.HipHeight or 2) + root.Size.Y / 2 + 1.2
	return Workspace:Raycast(root.Position, Vector3.new(0, -reach, 0), rayParams) ~= nil
end

-- The base layer for one joint.
local function stancePose(joint, s, now, layer)
	if layer == "Tumble" then
		local p = TUMBLE[joint] or IDENTITY
		if joint == "RS" or joint == "LS" or joint == "RH" or joint == "LH" then
			return p * A(math.sin(now * 18 + s.Phase) * 12)
		end
		return p
	elseif layer == "Air" then
		return AIR[joint] or IDENTITY
	end
	local p = s.Guard[joint] or IDENTITY
	local t = now + s.Phase
	local idle = s.Idle
	if joint == "Root" then
		-- Each style breathes differently: a boxer bounces on the toes, a kickboxer rocks in rhythm,
		-- kung fu sinks and rises slowly, a brawler sways heavily, a ninja barely moves.
		local bob = math.abs(math.sin(t * idle.Rate)) * idle.Bounce * (1 - s.Move) + math.abs(math.cos(s.Step)) * 0.06 * s.Move
		local sway = math.sin(t * idle.Rate * 0.5) * idle.Sway
		return p * P(sway, bob, 0) * A(0, math.sin(t * idle.Rate * 0.5) * idle.Twist)
	elseif joint == "W" then
		-- Breathing: the chest rises and the shoulders roll against the hips.
		return p * A(math.sin(t * 1.7) * idle.Breathe, -math.sin(t * idle.Rate * 0.5) * idle.Twist * 1.4, math.sin(t * idle.Rate * 0.5 + 0.4) * idle.Sway * 30)
	elseif joint == "LS" or joint == "RS" then
		local side = joint == "LS" and 0 or 1.3
		return p * A(math.sin(t * 2.6 + side) * idle.Arms, 0, math.sin(t * 1.3 + side) * idle.Arms * 0.5)
	elseif joint == "LE" or joint == "RE" then
		return p * A(math.sin(t * 2.6 + (joint == "LE" and 0.5 or 1.8)) * idle.Arms * 0.8)
	elseif joint == "N" then
		return p * A(math.sin(t * 2 + 0.6) * 1.5, math.sin(t * 0.9) * idle.Look)
	elseif s.Move > 0.01 then
		-- Shuffle step: short, quick steps that keep the stance.
		local swing = math.sin(s.Step) * s.Move
		if joint == "RH" then
			return p * A(swing * 20)
		elseif joint == "LH" then
			return p * A(-swing * 20)
		elseif joint == "RK" then
			return p * A(-math.max(0, -swing) * 30)
		elseif joint == "LK" then
			return p * A(-math.max(0, swing) * 30)
		end
	end
	return p
end

-- At full speed, blend from the shuffle into a real run cycle.
local function basePose(joint, s, now, layer)
	local p = stancePose(joint, s, now, layer)
	if layer == "Ground" and (s.Run or 0) > 0.01 then
		return p:Lerp(Pack.Run(joint, s.Step), s.Run)
	end
	return p
end

local function animateModel(model, dt, now)
	local s = info(model)
	local set = motors(model, s)
	if not set.RS then
		return
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local fighting = model:GetAttribute("Fighting") == true
	local owned = CollectionService:HasTag(model, "NpcFighter") -- bots: nothing else animates them
	local style = styleOf(model)
	s.Guard = style.Guard
	s.Idle = style.Idle or Pack.Styles.Boxer.Idle

	local anim = s.Anim
	local t = anim and (now - anim.Start) or 0
	if anim and t >= anim.Frames[#anim.Frames][1] then
		s.Anim = nil
		anim = nil
	end

	-- Which base layer?
	local layer = "Ground"
	local v = root.AssemblyLinearVelocity
	local onGround = grounded(model, root, humanoid)
	if fighting then
		if now < s.TumbleUntil then
			layer = "Tumble"
		elseif not onGround then
			layer = "Air"
		end
	end
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude
	s.Move += (math.clamp(speed / 10, 0, 1) - s.Move) * math.min(1, dt * 10)
	s.Run = (s.Run or 0) + (math.clamp((speed - 13) / 8, 0, 1) - (s.Run or 0)) * math.min(1, dt * 8)
	s.Step += dt * (6 + speed * 0.42)
	-- Momentum: lean into speeding up, rock back when braking (felt through the torso springs).
	local forward = root.CFrame.LookVector:Dot(Vector3.new(v.X, 0, v.Z))
	local accel = (forward - (s.LastForward or forward)) / math.max(dt, 1 / 240)
	s.LastForward = forward
	s.Lean = (s.Lean or 0) + (math.clamp(accel * 0.12, -14, 14) - (s.Lean or 0)) * math.min(1, dt * 8)

	-- Movement moments any fighter can show, worked out from how it moves:
	if fighting and layer ~= "Tumble" then
		if not onGround then
			s.AirTime = (s.AirTime or 0) + dt
			-- A sudden upward kick while already airborne = an air jump: do a flip.
			if (s.LastVY or 0) < 8 and v.Y > 28 and (s.AirTime or 0) > 0.08 and now - (s.FlipStart or 0) > 0.3 then
				s.FlipStart = now
			end
		else
			if (s.AirTime or 0) > 0.22 and not s.Anim then
				play(model, "Land") -- landing squash
				anim = s.Anim
				t = 0
			end
			s.AirTime = 0
		end
	end
	s.LastVY = v.Y

	-- How much of our pose to apply: all of it in a fight (and on bots); eased in and out for
	-- attacks in the lobby, over Roblox's own walk animation.
	local target = (fighting or anim or owned) and 1 or 0
	s.Weight += math.clamp(target - s.Weight, -dt * 6, dt * 14)
	local w = s.Weight
	-- Low styles (Kung Fu, Ninja) keep their crouch through every move on the ground.
	local crouch = style.Crouch
	s.CrouchW = (s.CrouchW or 0) + math.clamp(((crouch and fighting and layer == "Ground") and 1 or 0) - (s.CrouchW or 0), -dt * 8, dt * 8)
	-- Spring stiffness: snappy during strikes (with a little overshoot = follow-through), looser between
	-- layers, so arms and head settle after the body like real weight.
	local omega = anim and 34 or 15
	local zeta = anim and 0.6 or 0.78
	local fallArms = layer == "Air" and math.clamp(-v.Y * 0.45, 0, 28) or 0
	local steps = dt > 1 / 50 and 2 or 1
	-- Whole-body drive: as a punch lunges forward (the hips' forward shift in the keyframes), the lead
	-- knee bends to take the weight, the rear heel lifts and the thigh pushes back, the body dips and the
	-- chest follows the fist. Real punches start from the feet; this makes the legs work with the arms.
	local drive = 0
	if fighting and anim and layer == "Ground" and not LEG_HEAVY[anim.Key] then
		local hips = sample(anim.Frames, t, "Root", IDENTITY)
		drive = math.clamp(-hips.Position.Z / 0.3, 0, 1)
		drive = math.max(drive, math.clamp((-hips.Position.Y - 0.1) / 0.3, 0, 1) * 0.6) -- sinking moves load the legs too
	end

	for joint, motor in set do
		local base = animatorPose(s, joint, motor, owned)
		local lobbyLegs = not fighting and not owned and not UPPER[joint] and not anim -- kicks need the legs
		if w <= 0.001 or lobbyLegs then
			-- Leave Roblox's own animation alone.
			s.Applied[joint] = { Result = base, Base = base }
			s.Pose[joint] = nil
		else
			local layerPose
			if fighting then
				layerPose = basePose(joint, s, now, layer)
			elseif owned then
				layerPose = IDENTITY -- lobby dummies stand naturally
			else
				layerPose = base
			end
			if fighting and layer ~= "Tumble" then
				if joint == "W" then
					layerPose = layerPose * A(-(s.Lean or 0), 0, 0)
				elseif joint == "N" then
					layerPose = layerPose * A((s.Lean or 0) * 0.5, 0, 0)
				elseif fallArms > 0 and (joint == "RS" or joint == "LS") then
					-- Falling: arms float up and out for balance.
					layerPose = layerPose * A(fallArms * 0.4, 0, joint == "RS" and fallArms or -fallArms)
				end
			end
			local goal = anim and sample(anim.Frames, t - (LAG[joint] or 0), joint, layerPose) or layerPose
			if drive > 0.01 then
				if joint == "LK" then
					goal = goal * A(-16 * drive)
				elseif joint == "LH" then
					goal = goal * A(9 * drive)
				elseif joint == "RK" then
					goal = goal * A(-24 * drive)
				elseif joint == "RH" then
					goal = goal * A(-12 * drive)
				elseif joint == "Root" then
					goal = goal * P(0, -0.12 * drive, 0)
				elseif joint == "W" then
					goal = goal * A(-6 * drive)
				elseif joint == "N" then
					goal = goal * A(5 * drive)
				end
			end
			local smoothed = s.Pose[joint]
			if not smoothed then
				smoothed = goal
				s.Vel[joint] = { R = Vector3.zero, T = Vector3.zero }
			else
				local vel = s.Vel[joint] or { R = Vector3.zero, T = Vector3.zero }
				s.Vel[joint] = vel
				local jointOmega = (joint == "N" or joint == "RE" or joint == "LE") and omega * 0.85 or omega
				for _ = 1, steps do
					smoothed = spring(smoothed, vel, goal, jointOmega, zeta, math.min(dt, 1 / 30) / steps)
				end
			end
			s.Pose[joint] = smoothed
			local result = (fighting or owned) and smoothed or base:Lerp(smoothed, w)
			if crouch and s.CrouchW > 0.001 then
				local k = s.CrouchW
				if joint == "Root" then
					result = result * P(0, crouch.Y * k, 0)
				elseif joint == "RH" then
					result = result * A(crouch.Hip * k, 0, crouch.Wide * k)
				elseif joint == "LH" then
					result = result * A(crouch.Hip * k, 0, -crouch.Wide * k)
				elseif joint == "RK" or joint == "LK" then
					result = result * A(crouch.Knee * k)
				end
			end
			if joint == "Root" then
				-- Air-jump front flip (a full turn can't be blended, so it's added on top).
				local flip = now - (s.FlipStart or -10)
				if flip < 0.34 then
					local p = TweenService:GetValue(flip / 0.34, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
					result = result * P(0, 0.6, 0) * A(-360 * p) * P(0, -0.6, 0)
				end
				-- Hitlag shake: the fighter who got hit shakes, so you can see who was hit.
				if now < (s.ShakeUntil or 0) then
					local k = (s.ShakeUntil - now) / (s.ShakeTime or 0.1)
					result = result * P((math.random() - 0.5) * 0.35 * k, (math.random() - 0.5) * 0.2 * k, 0)
				end
			end
			motor.Transform = result
			s.Applied[joint] = { Result = result, Base = base }
		end
	end
end

-- Budget for older iPads: fighters near the camera animate every frame; far-off or off-screen
-- ones update a few times a second; very far ones (other arenas, the far side of the lobby) not at all.
local localPlayer = game:GetService("Players").LocalPlayer
RunService.PreSimulation:Connect(function(dt)
	local now = os.clock()
	local camera = Workspace.CurrentCamera
	local camPos = camera and camera.CFrame.Position
	for _, model in CollectionService:GetTagged("Fighter") do
		if model:IsA("Model") and model:IsDescendantOf(Workspace) then
			local rate = 1
			local root = model:FindFirstChild("HumanoidRootPart")
			if camPos and root and model ~= localPlayer.Character then
				local dist = (root.Position - camPos).Magnitude
				if dist > 220 then
					rate = 0
				else
					local _, onScreen = camera:WorldToViewportPoint(root.Position)
					if not onScreen or dist > 90 then
						rate = 4
					end
				end
			end
			if rate == 1 then
				animateModel(model, dt, now)
			elseif rate > 1 then
				local s = info(model)
				s.Skip = (s.Skip or 0) + dt
				s.SkipN = (s.SkipN or 0) + 1
				if s.SkipN >= rate then
					animateModel(model, s.Skip, now)
					s.Skip = 0
					s.SkipN = 0
				end
			end
		end
	end
	for model in state do
		if not model:IsDescendantOf(Workspace) then
			state[model] = nil
		end
	end
end)

Remotes.Notify.OnClientEvent:Connect(function(msg)
	if msg.Type == "Anim" then
		-- Our own swing was already started the moment we pressed the button (see Control.client);
		-- skip the server's echo of the same move so it doesn't restart.
		local s = msg.Model == Players.LocalPlayer.Character and state[msg.Model]
		local p = s and s.Predicted
		if p and p.Key == msg.Anim and os.clock() - p.At < 0.6 then
			s.Predicted = nil
			return
		end
		play(msg.Model, msg.Anim)
	elseif msg.Type == "Hit" then
		-- Hitlag: the attacker's swing freezes on contact, then the victim reacts.
		local hitlag = msg.Hitlag or 0.06
		local attacker = msg.Attacker and state[msg.Attacker]
		if attacker and attacker.Anim then
			attacker.Anim.Start += hitlag
			-- The striker feels the contact too: a small recoil through the torso.
			local vel = attacker.Vel.W
			if vel then
				vel.R += Vector3.new(2.5, 0, 0)
			end
		end
		local victim = msg.Victim
		if victim then
			local s = info(victim)
			s.ShakeTime = hitlag + 0.04
			s.ShakeUntil = os.clock() + s.ShakeTime
			-- Impact: shove the victim's torso, head and arms springs away from the hit so the whole
			-- body rocks (head whips, arms fly), scaled by how hard the hit was.
			local power = msg.Power or 30
			local vroot = victim:FindFirstChild("HumanoidRootPart")
			local aroot = msg.Attacker and msg.Attacker:FindFirstChild("HumanoidRootPart")
			local front = 1
			if vroot and aroot then
				front = vroot.CFrame.LookVector:Dot(aroot.Position - vroot.Position) >= 0 and 1 or -1
			end
			local k = math.clamp(power / 45, 0.5, 3)
			task.delay(hitlag, function()
				local twist = (math.random() - 0.5) * 6 * k
				local kicks = { W = Vector3.new(7 * k * front, twist, 0), N = Vector3.new(11 * k * front, twist * 1.6, 0), RS = Vector3.new(-5 * k, 0, 6 * k), LS = Vector3.new(-5 * k, 0, -6 * k), Root = Vector3.new(3 * k * front, 0, 0) }
				for joint, push in kicks do
					local vel = s.Vel[joint]
					if vel then
						vel.R += push
					end
				end
			end)
			if msg.Tumble then
				local stun = math.clamp(0.12 + (msg.Power or 70) * 0.0042, 0.3, 1.1)
				s.TumbleUntil = os.clock() + hitlag + stun
				task.delay(hitlag * 0.5, function()
					play(victim, "Hurt")
				end)
			else
				task.delay(hitlag * 0.5, function()
					if power >= 55 then
						play(victim, "Stagger") -- a solid hit that didn't launch: stumble back a step
					else
						play(victim, math.random() < 0.5 and "Flinch" or "BodyFlinch")
					end
				end)
			end
		end
	elseif msg.Type == "KO" then
		local s = msg.Model and state[msg.Model]
		if s then
			s.TumbleUntil = 0
		end
	end
end)

-- Our own character's movement cues (jump crouch, skid, flip, fast-fall) from Control.client.
task.spawn(function()
	local cue = ReplicatedStorage:WaitForChild("MixLocalAnim", 20)
	if not cue then
		return
	end
	cue.Event:Connect(function(model, key)
		local s = info(model)
		if string.sub(key, 1, 7) == "Attack:" then
			local anim = string.sub(key, 8)
			s.Predicted = { Key = anim, At = os.clock() }
			play(model, anim)
		elseif key == "Flip" then
			if os.clock() - (s.FlipStart or 0) > 0.3 then
				s.FlipStart = os.clock()
			end
		elseif not s.Anim or s.Anim.Key == "Land" or s.Anim.Key == "JumpSquat" then
			play(model, key) -- never interrupt an attack with a movement pose
		end
	end)
end)

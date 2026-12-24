-- The fighting engine. Every fighter (player, bot, boss, training dummy) is a "rec".
-- Hits add damage %; the more % you have, the farther you fly. Leaving the blast zone = KO.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local AnimPack = require(ReplicatedStorage.Shared.AnimPack)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local HitMath = require(ReplicatedStorage.Shared.HitMath)
local Visuals = require(script.Parent.Visuals)
local Guard = require(script.Parent.Guard)

local F = Config.Fight

local Combat = {}
Combat.LobbyCtx = { Lobby = true, Name = "Lobby" }
Combat.Hooks = {} -- OnDamage(attacker, target, amount), OnSpecial(rec), OnAttack(rec, kind), DropWeapon(rec)

local fighters = {} -- [Model] = rec

local fx = Instance.new("Folder")
fx.Name = "FX"
fx.Parent = Workspace

local function now()
	return os.clock()
end

local function alive(rec)
	return rec.Root ~= nil and rec.Root.Parent ~= nil and rec.Humanoid ~= nil and rec.Humanoid.Health > 0
end
Combat.Alive = alive

local function legsStats(rec)
	local legs = Config.Parts[rec.Loadout.Legs]
	return legs and legs.Stats or Config.Parts.Sneakers.Stats
end
Combat.LegStats = legsStats

-- Sends an effect to everyone who can see this fight.
local function notifyCtx(ctx, payload)
	if ctx.Lobby or ctx.Spectate then -- the lobby and the sparring ring are seen by everyone
		Remotes.Notify:FireAllClients(payload)
		return
	end
	for _, rec in fighters do
		if rec.Player and rec.Ctx == ctx then
			Remotes.Notify:FireClient(rec.Player, payload)
		end
	end
end
Combat.NotifyCtx = notifyCtx

local function flash(position, radius, color, duration)
	local ball = Visuals.Part({
		Name = "Flash",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * radius,
		Color = color,
		Material = Enum.Material.Neon,
		Transparency = 0.35,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		CFrame = CFrame.new(position),
		Parent = fx,
	})
	TweenService:Create(ball, TweenInfo.new(duration or 0.22), { Size = Vector3.one * radius * 2, Transparency = 1 }):Play()
	Debris:AddItem(ball, (duration or 0.22) + 0.05)
end
Combat.Flash = flash

local function highlight(rec, seconds, color)
	local h = Instance.new("Highlight")
	h.Name = "FXHighlight"
	h.FillColor = color
	h.FillTransparency = 0.55
	h.OutlineColor = color
	h.OutlineTransparency = 0
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Parent = rec.Model
	Debris:AddItem(h, seconds)
end

-- Registration -------------------------------------------------------------------------------
function Combat.Register(model, opts)
	local rec = {
		Model = model,
		Player = opts.Player,
		Name = opts.Name or model.Name,
		Humanoid = model:FindFirstChildOfClass("Humanoid"),
		Root = model:FindFirstChild("HumanoidRootPart"),
		Ctx = opts.Ctx or Combat.LobbyCtx,
		Loadout = opts.Loadout,
		Team = opts.Team,
		IsDummy = opts.IsDummy == true,
		IsNpc = opts.IsNpc == true,
		WeightMult = opts.Weight or 1,
		SpeedMult = opts.SpeedMult or 1,
		Scale = opts.Scale or 1,
		HitRadius = HitMath.HitRadius(opts.Scale),
		Damage = 0,
		Cool = {},
		BusyUntil = 0,
		InvulnUntil = 0,
		StunUntil = 0,
		FrozenUntil = 0,
		LastHitAt = 0,
		Locked = false,
		Stamina = F.StaminaMax,
		StaminaAt = 0,
		WindedUntil = 0,
	}
	fighters[model] = rec
	CollectionService:AddTag(model, "Fighter")
	model:SetAttribute("Fighting", not rec.Ctx.Lobby)
	model.AncestryChanged:Connect(function()
		if not model:IsDescendantOf(Workspace) and fighters[model] == rec then
			fighters[model] = nil
		end
	end)
	model:SetAttribute("Damage", 0)
	Combat.ApplyStats(rec)
	return rec
end

function Combat.Get(model)
	return model and fighters[model]
end

function Combat.ForPlayer(player)
	return player.Character and fighters[player.Character]
end

function Combat.All()
	return fighters
end

-- Speed and jump from the legs, or 0 while frozen / locked (countdowns, dialogue).
function Combat.ApplyStats(rec)
	local humanoid = rec.Humanoid
	if not humanoid then
		return
	end
	local stats = legsStats(rec)
	local winded = (rec.WindedUntil or 0) > now() and 0.6 or 1
	humanoid.UseJumpPower = true
	if rec.Locked or rec.FrozenUntil > now() then
		humanoid.WalkSpeed = 0
		humanoid.JumpPower = 0
	else
		humanoid.WalkSpeed = stats.Speed * rec.SpeedMult * winded
		humanoid.JumpPower = stats.JumpPower
	end
	-- The client's Smash-style movement controller reads these (it drives WalkSpeed itself in fights).
	rec.Model:SetAttribute("RunSpeed", stats.Speed * rec.SpeedMult * winded)
	rec.Model:SetAttribute("JumpPow", stats.JumpPower)
	rec.Model:SetAttribute("CanMove", not (rec.Locked or rec.FrozenUntil > now()))
end

function Combat.SetLocked(rec, locked)
	rec.Locked = locked
	Combat.ApplyStats(rec)
end

function Combat.SetCtx(rec, ctx)
	if rec.Weapon and Combat.Hooks.DropWeapon then
		Combat.Hooks.DropWeapon(rec, false)
	end
	rec.Ctx = ctx
	rec.Damage = 0
	rec.KOing = false
	rec.KOGraceUntil = now() + 1.5 -- a teleport takes a moment to reach the server; no instant KO
	rec.Out = false
	rec.Model:SetAttribute("Damage", 0)
	rec.Super = 0
	rec.Model:SetAttribute("Super", 0)
	rec.Stamina = F.StaminaMax
	rec.WindedUntil = 0
	rec.Model:SetAttribute("Stamina", F.StaminaMax)
	rec.Model:SetAttribute("Fighting", not ctx.Lobby) -- clients show a fighting guard stance in arenas
	Visuals.SetDamageTag(rec.Model, 0, not ctx.Lobby and not ctx.Spectate)
end

local function weight(rec)
	local winded = (rec.WindedUntil or 0) > now() and F.WindedKnockback or 1
	return legsStats(rec).Weight * rec.WeightMult * winded
end

local function setDamage(rec, value)
	rec.Damage = math.clamp(value, 0, F.MaxDamage)
	rec.Model:SetAttribute("Damage", rec.Damage)
	Visuals.SetDamageTag(rec.Model, rec.Damage, (not rec.Ctx.Lobby and not rec.Ctx.Spectate) or rec.IsDummy)
end
Combat.SetDamage = setDamage

-- Stamina: spent by attacks and dodges in real fights; refills after a short pause.
local function staminaNow(rec)
	local t = now()
	local since = t - (rec.StaminaAt or 0) - F.StaminaDelay
	if since > 0 and rec.Stamina < F.StaminaMax then
		rec.Stamina = math.min(F.StaminaMax, rec.Stamina + since * F.StaminaRegen)
		rec.StaminaAt = t - F.StaminaDelay
	end
	return rec.Stamina
end

-- Returns false (and tells the player) when they're too tired for this action.
local function spendStamina(rec, kind)
	if rec.Ctx.Lobby or rec.Ctx.Spectate or rec.IsDummy then
		return true
	end
	local cost = F.StaminaCost[kind] or 0
	if cost <= 0 then
		return true
	end
	if staminaNow(rec) < cost * 0.5 then
		if rec.Player then
			Remotes.Notify:FireClient(rec.Player, { Type = "Tired" })
		end
		return false
	end
	rec.Stamina = math.max(0, rec.Stamina - cost)
	rec.StaminaAt = now()
	rec.Model:SetAttribute("Stamina", rec.Stamina)
	if rec.Stamina <= 0 then
		-- Winded: out of breath for a moment (slower, easier to launch).
		rec.WindedUntil = now() + F.WindedSeconds
		rec.Model:SetAttribute("Winded", true)
		notifyCtx(rec.Ctx, { Type = "Anim", Model = rec.Model, Anim = "Winded" })
		Combat.ApplyStats(rec)
		task.delay(F.WindedSeconds, function()
			if rec.WindedUntil <= now() + 0.02 and rec.Model.Parent then
				rec.Model:SetAttribute("Winded", nil)
				Combat.ApplyStats(rec)
			end
		end)
	end
	return true
end
Combat.StaminaNow = staminaNow

-- Super meter (Street Fighter style): fills from damage you deal and take, only in real fights.
local function addSuper(rec, amount)
	if rec.Ctx.Lobby or rec.Ctx.Spectate or rec.IsDummy then
		return
	end
	rec.Super = math.clamp((rec.Super or 0) + amount, 0, F.SuperMax)
	rec.Model:SetAttribute("Super", rec.Super)
end

-- Direction helpers (arenas are flat: everything moves along X) ----------------------------
local function facing(rec)
	local look = rec.Root.CFrame.LookVector
	if rec.Ctx.PlaneZ then
		return Vector3.new(look.X >= 0 and 1 or -1, 0, 0)
	end
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.1 then
		return Vector3.new(0, 0, -1)
	end
	return flat.Unit
end

local function away(rec, fromPos, toPos)
	local d = toPos - fromPos
	if rec.Ctx.PlaneZ then
		if math.abs(d.X) < 0.05 then
			return facing(rec)
		end
		return Vector3.new(d.X >= 0 and 1 or -1, 0, 0)
	end
	local flat = Vector3.new(d.X, 0, d.Z)
	if flat.Magnitude < 0.1 then
		return facing(rec)
	end
	return flat.Unit
end

local function canHit(attacker, target)
	if target == attacker or target.Out or target.KOing or not alive(target) then
		return false
	end
	if target.Ctx ~= attacker.Ctx or attacker.IsDummy then
		return false
	end
	if attacker.Ctx.Lobby and not target.IsDummy then
		return false -- the lobby is safe: you can only hit training dummies
	end
	if attacker.Team and attacker.Team == target.Team then
		return false
	end
	if target.InvulnUntil > now() then
		return false
	end
	if target.Locked and not target.IsDummy then
		return false
	end
	return true
end

-- Lag allowance: the server sees a player's fighter a moment late, so a hit that clearly landed on their
-- screen could miss here. Widen the reach a little by their ping (capped, so it can't be abused).
local function pingSlack(rec)
	if not rec.Player then
		return 0
	end
	local ok, ping = pcall(rec.Player.GetNetworkPing, rec.Player)
	return ok and math.clamp((ping or 0) * 18, 0, 2.5) or 0
end

-- Distance from a point to a fighter's BODY (a capsule as tall as the fighter), not to its centre: a big
-- boss's centre is high up, so measuring to the centre made hits on its legs miss.
local function bodyDistance(target, point)
	return HitMath.BodyDistance(target.Root.Position, target.Scale, point)
end
Combat.BodyDistance = bodyDistance

local function targetsNear(attacker, point, radius)
	local list = {}
	local slack = pingSlack(attacker)
	for _, target in fighters do
		if canHit(attacker, target) and bodyDistance(target, point) <= radius + target.HitRadius + slack + pingSlack(target) * 0.5 then
			table.insert(list, target)
		end
	end
	return list
end

-- Aim assist (like platform fighters): attacks point at the nearest opponent in reach, whichever way the
-- attacker happened to be facing. Returns the direction, or nil if nobody is close.
local function aimAt(rec, reach)
	local best, bestDist = nil, reach
	for _, target in fighters do
		if canHit(rec, target) then
			local d = bodyDistance(target, rec.Root.Position) - target.HitRadius
			if d < bestDist then
				best, bestDist = target, d
			end
		end
	end
	if not best then
		return nil, nil
	end
	return away(rec, rec.Root.Position, best.Root.Position), best
end
Combat.AimAt = aimAt

-- Hits and launches ------------------------------------------------------------------------------
-- flinch = a small hit: the target stays on its feet and slides back (like real fighting games).
-- Otherwise the target is launched into the air and tumbles.
function Combat.Launch(rec, velocity, stun, flinch)
	rec.StunUntil = now() + stun
	if rec.Player then
		Remotes.Knockback:FireClient(rec.Player, velocity, stun, flinch == true)
		return
	end
	local token = {}
	rec.StunToken = token
	if flinch then
		rec.Humanoid.PlatformStand = false -- in case an earlier launch was still running
		-- Turn to face the hit (it came from the opposite way we slide): reads clearly as "ouch".
		local back = Vector3.new(-velocity.X, 0, -velocity.Z)
		if back.Magnitude > 0.1 and rec.Root.Parent then
			rec.Root.CFrame = CFrame.lookAt(rec.Root.Position, rec.Root.Position + back.Unit)
		end
		task.spawn(function()
			local started = now()
			while rec.StunToken == token and rec.Root.Parent and now() - started < stun do
				local k = 1 - (now() - started) / stun
				local v = rec.Root.AssemblyLinearVelocity
				rec.Root.AssemblyLinearVelocity = Vector3.new(velocity.X * k, v.Y, velocity.Z * k)
				RunService.Heartbeat:Wait()
			end
		end)
		return
	end
	rec.Humanoid.PlatformStand = true
	rec.Root.AssemblyLinearVelocity = velocity
	rec.Root.AssemblyAngularVelocity = Vector3.zero -- no physics cartwheel: it made bots roll and fling on landing
	local started = now()
	task.spawn(function()
		-- Stay launched for the stun, but get up the moment we land (no sliding around on the floor).
		while rec.StunToken == token and rec.Humanoid.Parent and now() - started < stun do
			RunService.Heartbeat:Wait()
			if now() - started > 0.2 and rec.Root.AssemblyLinearVelocity.Y < 1 and rec.Humanoid.FloorMaterial ~= Enum.Material.Air then
				rec.StunUntil = now()
				break
			end
		end
		if rec.StunToken == token and rec.Humanoid.Parent then
			rec.Humanoid.PlatformStand = false
			local look = rec.Root.CFrame.LookVector
			local flat = Vector3.new(look.X, 0, look.Z)
			if flat.Magnitude > 0.1 then
				rec.Root.CFrame = CFrame.lookAt(rec.Root.Position, rec.Root.Position + flat)
			end
			rec.Root.AssemblyAngularVelocity = Vector3.zero
		end
	end)
end

function Combat.Freeze(rec, seconds)
	rec.FrozenUntil = now() + seconds
	local old = rec.Model:FindFirstChild("IceBlock")
	if old then
		old:Destroy()
	end
	local ice = Visuals.Part({
		Name = "IceBlock",
		Anchored = false,
		Size = Vector3.new(4, 6, 4) * rec.Scale,
		Color = Color3.fromRGB(170, 230, 255),
		Material = Enum.Material.Ice,
		Transparency = 0.4,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Massless = true,
		CFrame = rec.Root.CFrame,
		Parent = rec.Model,
	})
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = rec.Root
	weld.Part1 = ice
	weld.Parent = ice
	Combat.ApplyStats(rec)
	task.delay(seconds, function()
		if rec.FrozenUntil <= now() + 0.02 then
			if ice.Parent then
				ice:Destroy()
			end
			Combat.ApplyStats(rec)
		end
	end)
end

-- opts: Damage, Speed (fixed launch speed), Angle
function Combat.Hit(attacker, target, move, dir, opts)
	opts = opts or {}
	local charged = HitMath.ChargeMult(attacker, move, now())
	local amount = (opts.Damage or move.Damage) * charged
	setDamage(target, target.Damage + amount)
	if Combat.Hooks.OnDamage then
		Combat.Hooks.OnDamage(attacker, target, amount)
	end
	target.LastHitBy = attacker
	target.LastHitAt = now()
	if not opts.NoMeter then
		addSuper(attacker, amount * F.SuperGainDeal)
		addSuper(target, amount * F.SuperGainTake)
	end

	local speed = (opts.Speed or (move.Base + move.Growth * target.Damage) * weight(target)) * math.sqrt(charged)
	local finisher = move == Config.Light and (attacker.FinisherUntil or 0) > now()
	if finisher then
		speed *= F.FinisherPush or 1.6
	end
	local angle = math.rad(opts.Angle or move.Angle or 30)
	local flat = Vector3.new(dir.X, 0, dir.Z)
	if flat.Magnitude < 0.01 then
		flat = Vector3.new(1, 0, 0)
	end
	flat = flat.Unit
	-- Below the tumble threshold the target only flinches and stays grounded; above it they launch.
	local tumble = speed >= F.TumbleSpeed
	local velocity, stun
	if tumble then
		velocity = flat * math.cos(angle) * speed + Vector3.new(0, math.sin(angle) * speed, 0)
		stun = math.clamp(F.HitstunBase + speed * F.HitstunPerSpeed, F.HitstunBase, F.HitstunMax)
	else
		velocity = flat * speed * 0.7
		stun = math.clamp(0.1 + speed * 0.003, 0.1, 0.3)
	end
	-- Hitlag: both fighters freeze for a few frames on contact before the knockback starts.
	local hitlag = math.clamp(0.035 + amount * 0.005, 0.04, 0.14)
	target.StunUntil = now() + hitlag + stun
	task.delay(hitlag, function()
		if alive(target) and not target.Out and not target.KOing then
			Combat.Launch(target, velocity, stun, not tumble)
		end
	end)
	if move.Freeze then
		Combat.Freeze(target, move.Freeze)
	end
	notifyCtx(attacker.Ctx, {
		Type = "Hit",
		Position = target.Root.Position,
		Amount = amount,
		Power = speed,
		Color = move.Color,
		Hitlag = hitlag,
		Tumble = tumble,
		Victim = target.Model,
		Attacker = attacker.Model,
		Finisher = finisher or nil,
		-- The sound that matches what landed (a jab, a kick, a bat, a zap...).
		Sound = opts.Sound or move.Sound or attacker.SoundKey or "Punch",
	})
end

-- Moves ---------------------------------------------------------------------------------------
local function spawnProjectile(rec, move, dir)
	local scale = rec.Scale
	local start = rec.Root.Position + dir * (2 * scale) + Vector3.new(0, 0.6 * scale, 0)
	local size = move.Radius * scale
	local ball = Visuals.Part({
		Name = "Projectile",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * size,
		Color = move.Color,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		CFrame = CFrame.new(start),
		Parent = fx,
	})
	local light = Instance.new("PointLight")
	light.Color = move.Color
	light.Range = 10
	light.Brightness = 2
	light.Parent = ball
	local elapsed = 0
	local conn
	local function finish()
		if conn then
			conn:Disconnect()
			conn = nil
		end
		if ball.Parent then
			flash(ball.Position, size, move.Color, 0.15)
			ball:Destroy()
		end
	end
	conn = RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed > move.Life or not ball.Parent then
			finish()
			return
		end
		local pos = ball.Position + dir * move.Speed * dt
		ball.CFrame = CFrame.new(pos)
		local hits = targetsNear(rec, pos, size * 0.5)
		if hits[1] then
			Combat.Hit(rec, hits[1], move, dir)
			finish()
		end
	end)
end

local function strike(rec, move)
	local range = move.Range * rec.Scale
	local origin = rec.Root.Position
	local best, bestDist = nil, range
	for _, target in fighters do
		if canHit(rec, target) then
			local d = (target.Root.Position - origin).Magnitude
			if d < bestDist then
				best, bestDist = target, d
			end
		end
	end
	local spot = best and best.Root.Position or (origin + facing(rec) * range * 0.4)
	local marker = Visuals.Part({
		Name = "StrikeMarker",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.3, move.Radius * 2, move.Radius * 2),
		CFrame = CFrame.new(spot - Vector3.new(0, 2.5, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = move.Color,
		Material = Enum.Material.Neon,
		Transparency = 0.45,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Parent = fx,
	})
	Debris:AddItem(marker, move.Delay + 0.1)
	task.wait(move.Delay)
	if not alive(rec) then
		return
	end
	local bolt = Visuals.Part({
		Name = "Bolt",
		Size = Vector3.new(1.4, 40, 1.4),
		CFrame = CFrame.new(spot + Vector3.new(0, 18, 0)),
		Color = move.Color,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Parent = fx,
	})
	Debris:AddItem(bolt, 0.18)
	flash(spot, move.Radius, move.Color, 0.25)
	for _, target in targetsNear(rec, spot, move.Radius) do
		Combat.Hit(rec, target, move, away(rec, rec.Root.Position, target.Root.Position))
	end
end

local function execute(rec, move)
	local started = now()
	if move.Windup > 0 then
		task.wait(move.Windup)
	end
	-- Getting hit during the wind-up cancels the move (like a real fighting game).
	if not alive(rec) or rec.LastHitAt > started or rec.Out or rec.KOing then
		return
	end
	local root = rec.Root
	local scale = rec.Scale
	local kind = move.Type
	local aimed = aimAt(rec, (move.Range or 4) * scale + 6)
	local dir = aimed or facing(rec)
	if aimed and not rec.Player and root.Parent then
		-- bots turn to face who they hit (players turn on their own screen, Control.client)
		root.CFrame = CFrame.lookAt(root.Position, root.Position + aimed)
	end
	if kind == "Melee" or kind == "Throw" then
		local center = root.Position + dir * (move.Range * 0.6 * scale)
		flash(center, move.Radius * scale, move.Color)
		local hitSet = {}
		for _, target in targetsNear(rec, center, move.Radius * scale) do
			hitSet[target] = true
			Combat.Hit(rec, target, move, kind == "Throw" and -dir or dir)
		end
		-- Touching always counts: anyone pressed right up against the attacker's body gets hit too.
		for _, target in targetsNear(rec, root.Position, 1.2 * scale) do
			if not hitSet[target] then
				Combat.Hit(rec, target, move, kind == "Throw" and -dir or away(rec, root.Position, target.Root.Position))
			end
		end
	elseif kind == "Multi" then
		for i = 1, move.Hits do
			if not alive(rec) or rec.StunUntil > now() then
				return
			end
			local center = rec.Root.Position + dir * (move.Range * 0.6 * scale)
			flash(center, move.Radius * scale * 0.8, move.Color, 0.1)
			for _, target in targetsNear(rec, center, move.Radius * scale) do
				if i < move.Hits then
					Combat.Hit(rec, target, move, dir, { Speed = 10, Angle = 10 })
				else
					Combat.Hit(rec, target, move, dir)
				end
			end
			if i < move.Hits then
				task.wait(move.Interval)
			end
		end
	elseif kind == "Burst" then
		flash(root.Position, move.Radius * scale, move.Color, 0.3)
		for _, target in targetsNear(rec, root.Position, move.Radius * scale) do
			Combat.Hit(rec, target, move, away(rec, root.Position, target.Root.Position))
		end
	elseif kind == "Pull" then
		flash(root.Position, move.Radius * scale, move.Color, 0.35)
		for _, target in targetsNear(rec, root.Position, move.Radius * scale) do
			local toward = away(rec, target.Root.Position, root.Position)
			Combat.Hit(rec, target, move, toward, { Speed = move.Pull, Angle = 12 })
		end
	elseif kind == "Projectile" then
		spawnProjectile(rec, move, dir)
	elseif kind == "Strike" then
		strike(rec, move)
	end
end

-- kind: "Light" (jab), "Heavy" (arms), "Special" (head). Returns true if the move started.
function Combat.Attack(rec, kind)
	if not rec or not alive(rec) or rec.Locked or rec.Out or rec.KOing or rec.IsDummy then
		return false
	end
	local t = now()
	if rec.StunUntil > t or rec.FrozenUntil > t or rec.BusyUntil > t then
		return false
	end
	local move
	local super = false
	if kind == "Super" then
		-- A full meter turns your head special into a boosted Super move with a cinematic.
		if (rec.Super or 0) < F.SuperMax or rec.Ctx.Lobby or rec.Ctx.Spectate then
			return false
		end
		local part = Config.Parts[rec.Loadout.Head]
		local sigMove = rec.Signature and rec.Signature.Move
		if not part and not sigMove then
			return false
		end
		super = true
		move = table.clone(sigMove or part.Move) -- heroes power their Super with their signature move
		move.Damage = math.floor(move.Damage * F.SuperDamage + 0.5)
		if move.Base then
			move.Base *= F.SuperKnockback
		end
		move.Cooldown = 0
		move.Windup = (move.Windup or 0) + F.SuperPause
		rec.Super = 0
		rec.Model:SetAttribute("Super", 0)
		rec.InvulnUntil = math.max(rec.InvulnUntil, t + F.SuperPause + 0.15)
		notifyCtx(rec.Ctx, { Type = "Super", Model = rec.Model, Name = rec.Name, Move = move.Name, Color = move.Color, Pause = F.SuperPause })
		if rec.Player and Combat.Hooks.OnSuper then
			Combat.Hooks.OnSuper(rec, move.Name)
		end
		flash(rec.Root.Position, 7 * rec.Scale, move.Color or Color3.new(1, 1, 1), F.SuperPause)
		highlight(rec, F.SuperPause + 0.4, Color3.fromRGB(255, 220, 80))
	elseif kind == "Light" then
		local weapon = rec.Weapon and Config.Weapons[rec.Weapon]
		if weapon then
			move = weapon.Move -- holding a weapon: the jab button swings it
		else
			move = Config.Light
		end
	elseif kind == "Heavy" then
		local part = Config.Parts[rec.Loadout.Arms]
		move = part and part.Move
	elseif kind == "Special" then
		local part = Config.Parts[rec.Loadout.Head]
		move = rec.Signature and rec.Signature.Move or (part and part.Move)
	end
	if not move or (not super and (rec.Cool[kind] or 0) > t) then
		return false
	end
	if not spendStamina(rec, kind) then
		return false
	end
	if not super then
		rec.Cool[kind] = t + move.Cooldown
	end
	rec.BusyUntil = t + move.Windup + 0.08
	if (kind == "Special" or super) and Combat.Hooks.OnSpecial then
		Combat.Hooks.OnSpecial(rec)
	end
	if Combat.Hooks.OnAttack then
		Combat.Hooks.OnAttack(rec, kind) -- the guided first fight watches which buttons new players press
	end
	if rec.Player and not super then
		Remotes.Notify:FireClient(rec.Player, { Type = "Cooldown", Kind = kind, Seconds = move.Cooldown })
	end
	local animKey = kind == "Light" and "Light" or (kind == "Heavy" and rec.Loadout.Arms or rec.Loadout.Head)
	if (kind == "Special" or kind == "Super") and rec.Signature then
		animKey = rec.Signature.Anim
	end
	local weapon = kind == "Light" and rec.Weapon and Config.Weapons[rec.Weapon]
	if weapon then
		animKey = weapon.Anim
		rec.SoundKey = weapon.Move.Sound
		rec.WeaponUses = (rec.WeaponUses or 1) - 1
		rec.Model:SetAttribute("WeaponUses", rec.WeaponUses)
		if rec.WeaponUses <= 0 then
			-- Last use: it breaks right after this swing lands.
			task.delay(move.Windup + 0.1, function()
				if rec.Weapon and (rec.WeaponUses or 0) <= 0 and Combat.Hooks.DropWeapon then
					Combat.Hooks.DropWeapon(rec, true)
				end
			end)
		end
	elseif kind == "Light" then
		-- The style's click combo, picked here so the animation and the hit sound always match.
		local style = AnimPack.Styles[rec.Model:GetAttribute("Style") or "Boxer"] or AnimPack.Styles.Boxer
		if t - (rec.LastLight or 0) > 1.1 then -- (a little longer for small hands)
			rec.ComboIndex = 0
		end
		rec.LastLight = t
		rec.ComboIndex = (rec.ComboIndex or 0) % #style.Combo + 1
		animKey = style.Combo[rec.ComboIndex]
		-- The last hit of the combo is the finisher: it knocks harder, so a full combo ends with a pop.
		rec.FinisherUntil = rec.ComboIndex == #style.Combo and t + move.Windup + 0.3 or 0
		rec.SoundKey = Config.ComboSound[animKey] or "Punch"
	else
		rec.SoundKey = move.Sound
	end
	if super then
		-- The Super pose plays during the cinematic, then the move itself.
		notifyCtx(rec.Ctx, { Type = "Anim", Model = rec.Model, Anim = "SuperPose" })
		task.delay(F.SuperPause, function()
			if alive(rec) then
				notifyCtx(rec.Ctx, { Type = "Anim", Model = rec.Model, Anim = animKey })
			end
		end)
		task.spawn(execute, rec, move)
		return true
	end
	notifyCtx(rec.Ctx, { Type = "Anim", Model = rec.Model, Anim = animKey })
	if not rec.Player and kind == "Heavy" then
		-- Bots step into their heavy attacks (players lunge on their own client).
		task.delay(move.Windup * 0.8, function()
			if alive(rec) and rec.StunUntil < now() and not rec.Locked then
				local v = rec.Root.AssemblyLinearVelocity
				rec.Root.AssemblyLinearVelocity = Vector3.new(0, v.Y, 0) + facing(rec) * 28
			end
		end)
	end
	task.spawn(execute, rec, move)
	return true
end

function Combat.Dodge(rec)
	if not rec or not alive(rec) or rec.Locked or rec.Out or rec.KOing then
		return false
	end
	local t = now()
	if rec.StunUntil > t or rec.FrozenUntil > t then
		return false
	end
	if (rec.Cool.Dodge or 0) > t then
		return false
	end
	if not spendStamina(rec, "Dodge") then
		return false
	end
	rec.Cool.Dodge = t + (legsStats(rec).DodgeCooldown or F.DodgeCooldown)
	rec.InvulnUntil = math.max(rec.InvulnUntil, t + F.DodgeTime)
	highlight(rec, F.DodgeTime, Color3.new(1, 1, 1))
	notifyCtx(rec.Ctx, { Type = "Anim", Model = rec.Model, Anim = "Dodge" })
	return true
end

function Combat.Respawn(rec, cframe, invuln)
	setDamage(rec, 0)
	if rec.Weapon and Combat.Hooks.DropWeapon then
		Combat.Hooks.DropWeapon(rec, false)
	end
	rec.Stamina = F.StaminaMax
	rec.WindedUntil = 0
	rec.Model:SetAttribute("Stamina", F.StaminaMax)
	rec.Model:SetAttribute("Winded", nil)
	rec.StunUntil = 0
	rec.FrozenUntil = 0
	rec.StunToken = nil
	rec.LastHitBy = nil
	rec.KOing = false
	local seconds = invuln or F.RespawnInvuln
	rec.KOGraceUntil = now() + 1.5
	rec.InvulnUntil = now() + seconds
	highlight(rec, seconds, Color3.fromRGB(255, 240, 120))
	local ice = rec.Model:FindFirstChild("IceBlock")
	if ice then
		ice:Destroy()
	end
	if rec.Root then
		rec.Root.Anchored = false -- un-park after a KO
		if not rec.Player then
			-- Anchoring drops manual network ownership; give the NPC back to the server.
			pcall(function()
				rec.Root:SetNetworkOwner(nil)
			end)
		end
		rec.Root.AssemblyLinearVelocity = Vector3.zero
	end
	rec.Model:PivotTo(cframe)
	if rec.Player then
		Remotes.Notify:FireClient(rec.Player, { Type = "Respawned" })
	elseif rec.Humanoid then
		rec.Humanoid.PlatformStand = false
	end
	Combat.ApplyStats(rec)
end

-- Blast zones + keeping NPCs on the fight plane -------------------------------------------------
local staminaClock = 0
RunService.Heartbeat:Connect(function(dt)
	staminaClock += dt
	if staminaClock > 0.1 then
		-- Publish refilling stamina for the HUD bars (10 times a second is plenty).
		staminaClock = 0
		for _, rec in fighters do
			if not rec.Ctx.Lobby and rec.Stamina < F.StaminaMax then
				rec.Model:SetAttribute("Stamina", math.floor(staminaNow(rec) + 0.5))
			end
		end
	end
	for _, rec in fighters do
		local ctx = rec.Ctx
		if ctx.Bounds and not rec.Out and not rec.KOing and rec.Root and rec.Root.Parent and (rec.KOGraceUntil or 0) < now() then
			local p = rec.Root.Position
			local b = ctx.Bounds
			if p.X < b.MinX or p.X > b.MaxX or p.Y < b.MinY or p.Y > b.MaxY then
				rec.KOing = true
				if ctx.OnKO then
					task.spawn(ctx.OnKO, rec, p)
				end
			elseif not rec.Player and ctx.PlaneZ and math.abs(p.Z - ctx.PlaneZ) > 0.3 then
				rec.Root.CFrame = rec.Root.CFrame + Vector3.new(0, 0, ctx.PlaneZ - p.Z)
			end
		end
	end
end)

Remotes.Attack.OnServerEvent:Connect(function(player, kind, charge)
	if not Guard.Allow(player, "Attack") then
		return -- far faster than any real player can click: ignore
	end
	if type(kind) ~= "string" or #kind > 64 then
		return
	end
	if charge ~= nil and (type(charge) ~= "number" or not (math.abs(charge) < math.huge)) then
		return
	end
	if kind == "Heavy" then
		-- Hold-to-charge smash: up to +60% damage and a harder launch (the client can't send more).
		-- Tied to this one heavy, so it never boosts jabs, specials or Supers.
		local rec = Combat.ForPlayer(player)
		if rec and (rec.Cool.Heavy or 0) <= now() then
			local arms = Config.Parts[rec.Loadout.Arms]
			rec.ChargeMove = charge ~= nil and arms and arms.Move or nil
			rec.ChargeMult = 1 + math.clamp(charge or 0, 0, 1) * 0.6
			rec.ChargeUntil = now() + 0.9
		end
	end
	if kind == "Light" or kind == "Heavy" or kind == "Special" or kind == "Super" then
		Combat.Attack(Combat.ForPlayer(player), kind)
	end
end)

Remotes.Dodge.OnServerEvent:Connect(function(player)
	if not Guard.Allow(player, "Dodge") then
		return
	end
	Combat.Dodge(Combat.ForPlayer(player))
end)

Players.PlayerRemoving:Connect(function(player)
	local character = player.Character
	if character then
		fighters[character] = nil
	end
end)

return Combat

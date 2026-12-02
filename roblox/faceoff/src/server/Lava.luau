-- "Floor is Lava!": a stage hazard event in every match (and the lava used by the lobby parkour room).
-- Every 45-60 s: a 3-2-1 warning (banner + the stage edge flashes), then the main stage floor turns to
-- glowing lava for 8 s while the floating platforms stay safe, then it cools down.
-- Kid-friendly, like platform-fighter lava: touching it never KOs you. It adds 12% damage, bounces you
-- up with a fire burst and an "OUCH!" pop, and you can't be burned again for a moment.
local Workspace = game:GetService("Workspace")

local Combat = require(script.Parent.Combat)
local Visuals = require(script.Parent.Visuals)

local Lava = {}

Lava.Damage = 12
Lava.Bounce = 78
Lava.WarnSeconds = 3
Lava.OnSeconds = 8
Lava.Every = { 45, 60 }

local ORANGE = Color3.fromRGB(235, 60, 10) -- deep lava red-orange (bright orange blooms to yellow-white)

-- Burn one fighter (shared by the match event and the lobby room). Returns true if it burned.
function Lava.Burn(rec, position)
	local t = os.clock()
	if not rec or not Combat.Alive(rec) or rec.Out or rec.KOing or (rec.LavaSafeUntil or 0) > t or (rec.InvulnUntil or 0) > t then
		return false
	end
	rec.LavaSafeUntil = t + 0.9
	Combat.SetDamage(rec, (rec.Damage or 0) + Lava.Damage)
	Combat.Launch(rec, Vector3.new(0, Lava.Bounce, 0), 0.3, false)
	Combat.NotifyCtx(rec.Ctx, { Type = "Burn", Model = rec.Model, Position = position or rec.Root.Position, Amount = Lava.Damage })
	return true
end

-- The glowing lava sheet that covers the stage top while the event is on.
local function sheet(ctx)
	local half = ctx.StageHalf
	local part = Visuals.Part({
		Name = "LavaSheet",
		Size = Vector3.new(half * 2 + 0.4, 0.3, 16.2),
		CFrame = CFrame.new(ctx.Origin + Vector3.new(0, 0.16, 0)),
		Color = ORANGE,
		Material = Enum.Material.Neon,
		Transparency = 0.12,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Parent = ctx.Model or Workspace,
	})
	part:SetAttribute("LavaSheet", true)
	local light = Instance.new("PointLight")
	light.Color = ORANGE
	light.Range = 26
	light.Brightness = 2
	light.Parent = part
	local bubbles = Instance.new("ParticleEmitter")
	bubbles.Color = ColorSequence.new(Color3.fromRGB(255, 200, 60), ORANGE)
	bubbles.LightEmission = 1
	bubbles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
	bubbles.Lifetime = NumberRange.new(0.6, 1.1)
	bubbles.Rate = 24
	bubbles.Speed = NumberRange.new(4, 9)
	bubbles.EmissionDirection = Enum.NormalId.Top
	bubbles.SpreadAngle = Vector2.new(20, 20)
	bubbles.Parent = part
	return part
end

local function onStageFloor(ctx, rec)
	local root = rec.Root
	if not root or not root.Parent then
		return false
	end
	local p = root.Position
	return math.abs(p.X - ctx.Origin.X) <= ctx.StageHalf + 0.5 and p.Y - ctx.Origin.Y < 4.6 and p.Y - ctx.Origin.Y > -1
end

-- Starts the event loop for a match (stops by itself when the match ends).
function Lava.Start(ctx)
	task.spawn(function()
		local rng = Random.new()
		while not ctx.Done do
			-- (Studio testing only: a workspace attribute "LavaEvery" makes it come sooner.)
			local test = game:GetService("RunService"):IsStudio() and Workspace:GetAttribute("LavaEvery")
			local range = ctx.LavaEvery or Lava.Every -- Chaos FFA brings the lava more often
			local waitFor = tonumber(test) or rng:NextNumber(range[1], range[2])
			local t0 = os.clock()
			while os.clock() - t0 < waitFor do
				task.wait(0.5)
				if ctx.Done then
					return
				end
			end
			-- Warning: banner + the stage edge flashes (clients), bots head for the platforms.
			ctx.LavaWarnUntil = os.clock() + Lava.WarnSeconds
			Combat.NotifyCtx(ctx, { Type = "LavaWarn", Seconds = Lava.WarnSeconds, Origin = ctx.Origin, Half = ctx.StageHalf })
			task.wait(Lava.WarnSeconds)
			if ctx.Done then
				return
			end
			ctx.LavaUntil = os.clock() + Lava.OnSeconds
			local lava = sheet(ctx)
			Combat.NotifyCtx(ctx, { Type = "LavaOn", Seconds = Lava.OnSeconds })
			while os.clock() < ctx.LavaUntil and not ctx.Done do
				for _, rec in Combat.All() do
					if rec.Ctx == ctx and onStageFloor(ctx, rec) then
						Lava.Burn(rec, Vector3.new(rec.Root.Position.X, ctx.Origin.Y + 0.5, ctx.Origin.Z))
					end
				end
				task.wait(0.1)
			end
			lava:Destroy()
			ctx.LavaUntil = nil
			Combat.NotifyCtx(ctx, { Type = "LavaOff" })
		end
	end)
end

return Lava

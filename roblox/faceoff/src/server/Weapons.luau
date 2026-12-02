-- Weapon pickups (Smash-style items): they drop onto the stage during Quick Match and Free-for-All,
-- and sit on a rack in the lobby's training grounds. Walk over one to grab it; while you hold it,
-- your Jab button swings / fires it. Each weapon has a few uses, then it breaks. Bots grab them too.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Combat = require(script.Parent.Combat)
local Visuals = require(script.Parent.Visuals)
local Analytics = require(script.Parent.Analytics)

local Weapons = {}

local R90 = math.rad(90)
local pickups = {} -- [Model] = { Key, Ctx, OnTaken }

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

-- One piece of a weapon. `anchored` for pickups on display, welded for weapons in a hand.
local function piece(parent, size, cf, color, material, shape, extra)
	local part = Visuals.Part({
		Name = "WeaponPiece",
		Size = size,
		CFrame = cf,
		Color = color,
		Material = material,
		Shape = shape or Enum.PartType.Block,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Massless = true,
		CastShadow = false,
		Parent = parent,
	})
	if extra then
		for k, v in extra do
			part[k] = v
		end
	end
	return part
end

-- Builds a weapon's look around `grip` (the point held in the fist). Pieces point along grip's -Z.
local function build(key, parent, grip)
	local M = Enum.Material
	local cyl = Enum.PartType.Cylinder
	local along = CFrame.Angles(0, R90, 0) -- turn a cylinder (X axis) to point along -Z
	local function at(z, extraCf)
		return grip * CFrame.new(0, 0, -z) * (extraCf or CFrame.new())
	end
	if key == "Bat" then
		piece(parent, Vector3.new(1.4, 0.26, 0.26), at(0.3, along), rgb(40, 40, 45), M.Fabric, cyl) -- taped grip
		piece(parent, Vector3.new(1.4, 0.34, 0.34), at(1.6, along), rgb(196, 150, 96), M.Wood, cyl)
		piece(parent, Vector3.new(1.3, 0.5, 0.5), at(2.9, along), rgb(206, 160, 104), M.Wood, cyl)
		piece(parent, Vector3.new(0.5, 0.5, 0.5), at(3.55), rgb(206, 160, 104), M.Wood, Enum.PartType.Ball)
	elseif key == "BeamSword" then
		piece(parent, Vector3.new(1.0, 0.3, 0.3), at(0.2, along), rgb(70, 72, 80), M.Metal, cyl)
		piece(parent, Vector3.new(0.18, 0.55, 0.55), at(0.75, along), rgb(150, 155, 165), M.Metal, cyl)
		piece(parent, Vector3.new(3.4, 0.24, 0.24), at(2.55, along), rgb(110, 230, 255), M.Neon, cyl, { Transparency = 0.08 })
	elseif key == "Mallet" then
		piece(parent, Vector3.new(2.4, 0.26, 0.26), at(0.9, along), rgb(150, 100, 60), M.Wood, cyl)
		piece(parent, Vector3.new(1.7, 1.2, 1.2), at(2.2), rgb(230, 90, 60), M.SmoothPlastic, cyl)
		piece(parent, Vector3.new(0.2, 1.26, 1.26), at(2.2, CFrame.new(0.75, 0, 0)), rgb(250, 230, 200), M.SmoothPlastic, cyl)
		piece(parent, Vector3.new(0.2, 1.26, 1.26), at(2.2, CFrame.new(-0.75, 0, 0)), rgb(250, 230, 200), M.SmoothPlastic, cyl)
	elseif key == "RayGun" then
		piece(parent, Vector3.new(0.32, 0.7, 0.4), grip * CFrame.new(0, 0.1, 0) * CFrame.Angles(math.rad(-15), 0, 0), rgb(60, 60, 70), M.SmoothPlastic)
		piece(parent, Vector3.new(0.5, 0.55, 1.2), at(0.45, CFrame.new(0, 0.45, 0)), rgb(240, 240, 245), M.SmoothPlastic)
		piece(parent, Vector3.new(0.9, 0.3, 0.3), at(1.3, CFrame.new(0, 0.45, 0) * along), rgb(150, 155, 165), M.Metal, cyl)
		piece(parent, Vector3.new(0.34, 0.34, 0.34), at(1.8, CFrame.new(0, 0.45, 0)), rgb(120, 255, 120), M.Neon, Enum.PartType.Ball)
	elseif key == "Bomb" then
		piece(parent, Vector3.new(1.1, 1.1, 1.1), at(0.3, CFrame.new(0, 0.2, 0)), rgb(30, 30, 36), M.SmoothPlastic, Enum.PartType.Ball)
		piece(parent, Vector3.new(0.3, 0.3, 0.3), at(0.3, CFrame.new(0, 0.8, 0) * CFrame.Angles(0, 0, R90)), rgb(150, 150, 150), M.Metal, cyl)
		piece(parent, Vector3.new(0.22, 0.22, 0.22), at(0.3, CFrame.new(0, 1.02, 0)), rgb(255, 170, 40), M.Neon, Enum.PartType.Ball)
	end
end

-- Holding ------------------------------------------------------------------------------------------
function Weapons.Drop(rec, broke)
	local model = rec.Model
	local old = model and model:FindFirstChild("MixWeapon")
	if old then
		old:Destroy()
	end
	if broke and rec.Root then
		Combat.Flash(rec.Root.Position + Vector3.new(0, 1, 0), 2.5, Color3.fromRGB(255, 255, 255), 0.2)
	end
	rec.Weapon = nil
	rec.WeaponUses = nil
	if model then
		model:SetAttribute("Weapon", nil)
		model:SetAttribute("WeaponUses", nil)
	end
end
Combat.Hooks.DropWeapon = Weapons.Drop

function Weapons.Give(rec, key)
	local def = Config.Weapons[key]
	local hand = rec.Model:FindFirstChild("RightHand") or rec.Model:FindFirstChild("Right Arm")
	if not def or not hand then
		return false
	end
	Weapons.Drop(rec, false)
	rec.Weapon = key
	rec.WeaponUses = def.Uses
	rec.Model:SetAttribute("Weapon", key)
	rec.Model:SetAttribute("WeaponUses", def.Uses)
	local folder = Instance.new("Folder")
	folder.Name = "MixWeapon"
	-- The grip sits in the fist; the weapon points forward out of it.
	local grip = hand.CFrame * CFrame.new(0, -hand.Size.Y * 0.5, 0) * CFrame.Angles(math.rad(-90), 0, 0)
	build(key, folder, grip)
	for _, part in folder:GetChildren() do
		part.Anchored = false
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = hand
		weld.Part1 = part
		weld.Parent = part
	end
	folder.Parent = rec.Model
	if rec.Player then
		Analytics.WeaponPickup(rec.Player, key)
	end
	Combat.NotifyCtx(rec.Ctx, { Type = "WeaponGrab", Model = rec.Model, Key = key, Position = hand.Position })
	return true
end

-- Pickups ------------------------------------------------------------------------------------------
-- A spinning weapon floating over a glowing ring, with its name. `onTaken` runs after a grab.
function Weapons.SpawnPickup(ctx, key, position, parent, onTaken)
	local def = Config.Weapons[key]
	local model = Instance.new("Model")
	model.Name = "WeaponPickup_" .. key
	local core = Visuals.Part({ Name = "Core", Size = Vector3.one * 0.2, Transparency = 1, CanCollide = false, CanQuery = false, CFrame = CFrame.new(position), Parent = model })
	model.PrimaryPart = core
	build(key, model, CFrame.new(position + Vector3.new(0, -0.4, 1.4)) * CFrame.Angles(math.rad(-60), 0, 0))
	for _, part in model:GetChildren() do
		part.Anchored = true
	end
	Visuals.Part({
		Name = "Ring",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.15, 3.4, 3.4),
		CFrame = CFrame.new(position - Vector3.new(0, 1.7, 0)) * CFrame.Angles(0, 0, R90),
		Color = def.Move.Color,
		Material = Enum.Material.Neon,
		Transparency = 0.35,
		CanCollide = false,
		CanQuery = false,
		Parent = model,
	})
	Visuals.Sign(core, def.Icon .. " " .. def.Name, Color3.new(1, 1, 1), UDim2.fromOffset(130, 28), Vector3.new(0, 2.6, 0), 30)
	CollectionService:AddTag(model, "Spin")
	model.Parent = parent
	pickups[model] = { Key = key, Ctx = ctx, OnTaken = onTaken, Position = position }
	return model
end

-- Anyone in the same fight who walks over a pickup (and isn't holding one) grabs it.
local clock = 0
RunService.Heartbeat:Connect(function(dt)
	clock += dt
	if clock < 0.15 then
		return
	end
	clock = 0
	for model, info in pickups do
		if not model.Parent then
			pickups[model] = nil
			continue
		end
		for _, rec in Combat.All() do
			if rec.Ctx == info.Ctx and not rec.Weapon and not rec.Out and not rec.KOing and not rec.IsDummy and Combat.Alive(rec) then
				if (rec.Root.Position - info.Position).Magnitude < 4.5 then
					pickups[model] = nil
					model:Destroy()
					Weapons.Give(rec, info.Key)
					if info.OnTaken then
						task.spawn(info.OnTaken)
					end
					break
				end
			end
		end
	end
end)

-- Drops weapons onto a fight's stage every so often while it lasts (not in Ranked).
function Weapons.StartDrops(ctx)
	local rng = Random.new()
	task.spawn(function()
		local first = true
		while not ctx.Released and ctx.Phase ~= "Over" do
			local every = ctx.DropEvery or Config.WeaponDrops.Every
			-- The first weapon lands soon after FIGHT!, the rest every 9-15 seconds.
			task.wait(first and 5 or rng:NextNumber(every[1], every[2]))
			first = false
			if ctx.Released or ctx.Phase ~= "Fight" or not ctx.Model or not ctx.Model.Parent or Config.WeaponDrops.Enabled == false then
				continue
			end
			local count = 0
			for _, info in pickups do
				if info.Ctx == ctx then
					count += 1
				end
			end
			if count < (ctx.MaxDrops or Config.WeaponDrops.MaxOnStage) then
				local key = Config.WeaponOrder[rng:NextInteger(1, #Config.WeaponOrder)]
				local half = (ctx.StageHalf or 30) * 0.8
				local x = ctx.Origin.X + rng:NextNumber(-half, half)
				local spot = Vector3.new(x, ctx.Origin.Y + 2.2, ctx.PlaneZ)
				Combat.Flash(spot, 4, Config.Weapons[key].Move.Color, 0.4)
				Weapons.SpawnPickup(ctx, key, spot, ctx.Model)
			end
		end
	end)
end

-- The lobby weapon rack: one of each weapon; a taken one comes back a few seconds later.
function Weapons.Rack(origin, facing, parent)
	for i, key in Config.WeaponOrder do
		local spot = origin + facing * ((i - (#Config.WeaponOrder + 1) / 2) * 8) + Vector3.new(0, 2.2, 0)
		local function place()
			Weapons.SpawnPickup(Combat.LobbyCtx, key, spot, parent, function()
				task.wait(4)
				place()
			end)
		end
		place()
	end
end

return Weapons

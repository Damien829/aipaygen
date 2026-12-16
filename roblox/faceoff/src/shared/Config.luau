-- Every number, part, chapter and product in SMASH lives here.
local Config = {}

Config.GameName = "SMASH"
Config.StartCoins = 150
-- Invite rewards (server/Invites.luau): a NEW friend joins from your invite while you are in the game.
Config.InviteRewardCoins = 200 -- to the inviter
Config.InviteWelcomeCoins = 100 -- to the new friend
Config.InviteRewardCap = 10 -- friends that pay out, per player, ever
Config.Gravity = 140 -- heavier, snappier arcs (Smash feels fast because falls are heavy)

-- Fight rules -------------------------------------------------------------------------
Config.Fight = {
	Stocks = 3, -- lives per match
	MatchSeconds = 180,
	CountdownSeconds = 3,
	RespawnDelay = 1.6,
	RespawnInvuln = 2.2,
	MaxDamage = 999,
	-- Super meter: fills from damage dealt and taken; full = one boosted Super (R key / SUPER button).
	SuperMax = 100,
	SuperGainDeal = 1.1, -- meter per 1% damage you deal
	SuperGainTake = 0.7, -- meter per 1% damage you take (comeback help)
	SuperDamage = 1.7, -- the Super version of your head special hits this much harder
	SuperKnockback = 1.35,
	SuperPause = 0.55, -- seconds of cinematic before the Super lands
	-- Stamina: every attack and dodge costs some; it refills when you stop for a moment.
	-- Run dry and you're WINDED: slower for a second and you take extra knockback.
	StaminaMax = 100,
	StaminaCost = { Light = 7, Heavy = 18, Special = 22, Dodge = 24, Super = 0 },
	StaminaRegen = 34, -- per second
	StaminaDelay = 0.55, -- seconds after spending before it refills
	WindedSeconds = 1.2,
	WindedKnockback = 1.15,
	DodgeTime = 0.35, -- invulnerable for this long
	DodgeCooldown = 1.0,
	FinisherPush = 1.6, -- the last hit of a click combo knocks this much harder
	DodgeSpeed = 65,
	InviteWaitSeconds = 30, -- from the first eligible queue invite tap
	BotFillSeconds = 12, -- alone in a queue this long? a bot joins so nobody waits
	FFAWaitSeconds = 10, -- FFA starts this long after the 2nd player joins (or right away at 4)
	FFAMax = 4,
	BlastSide = 60, -- blast walls this far past the stage edge
	BlastBottom = 55,
	BlastTop = 105,
	TumbleSpeed = 70, -- knockback speed needed to launch someone into the air (smaller hits = flinch)
	HitstunBase = 0.12,
	HitstunPerSpeed = 0.0042,
	HitstunMax = 1.1,
	KOCreditSeconds = 6, -- a ring-out counts as your KO if you hit them this recently
}

-- The jab everyone has (click). Knockback speed = Base + Growth x the target's damage %.
Config.Light = {
	Name = "Jab",
	Type = "Melee",
	Damage = 5,
	Base = 12,
	Growth = 0.3,
	Angle = 40,
	Range = 4.5,
	Radius = 3.6,
	Windup = 0.06,
	Cooldown = 0.32,
	Color = Color3.fromRGB(255, 255, 255),
}

Config.Rarities = {
	Common = Color3.fromRGB(190, 200, 210),
	Rare = Color3.fromRGB(70, 160, 255),
	Epic = Color3.fromRGB(180, 90, 255),
	Legendary = Color3.fromRGB(255, 190, 40),
}

Config.Slots = { "Head", "Arms", "Legs" }
Config.SlotInfo = {
	Head = { Title = "HEAD", Role = "Special move (Q)", Icon = "🧠" },
	Arms = { Title = "ARMS", Role = "Heavy attack (E)", Icon = "💪" },
	Legs = { Title = "LEGS", Role = "Movement and weight", Icon = "🦿" },
}
Config.StartParts = { Head = "Bolt", Arms = "Gloves", Legs = "Sneakers" }

local function c(r, g, b)
	return Color3.fromRGB(r, g, b)
end
local R90 = math.rad(90)

-- Parts -----------------------------------------------------------------------------------
-- Look pieces attach to a body part (Head / Hand / Foot). Arms and legs are mirrored to both sides.
-- Price = coins at the Part Forge (nil = can't be bought, earn it from Source).
Config.Parts = {
	-- HEADS (special move)
	Bolt = {
		Slot = "Head",
		Name = "Bolt Head",
		Icon = "⚡",
		Rarity = "Common",
		Source = "Starter part",
		Desc = "Zap Burst: shocks everyone around you.",
		Move = { Name = "Zap Burst", Type = "Burst", Damage = 10, Base = 32, Growth = 0.5, Angle = 55, Radius = 8, Windup = 0.22, Cooldown = 2.2, Color = c(255, 230, 60), Sound = "Zap" },
		Look = {
			{ Shape = "Block", Size = Vector3.new(1.5, 0.45, 1.5), Offset = CFrame.new(0, 0.75, 0), Color = c(255, 205, 40), Material = "Metal" },
			{ Shape = "Ball", Size = Vector3.new(0.55, 0.55, 0.55), Offset = CFrame.new(0, 1.35, 0), Color = c(255, 240, 90), Material = "Neon", Keep = true },
		},
	},
	Blaster = {
		Slot = "Head",
		Name = "Blaster Head",
		Icon = "🔴",
		Rarity = "Rare",
		Price = 500,
		Source = "Part Forge",
		Desc = "Laser: a fast shot straight ahead.",
		Move = { Name = "Laser", Type = "Projectile", Damage = 7, Base = 18, Growth = 0.28, Angle = 20, Speed = 110, Radius = 2, Life = 0.9, Windup = 0.08, Cooldown = 0.9, Color = c(255, 50, 60), Sound = "Laser" },
		Look = {
			{ Shape = "Block", Size = Vector3.new(1.4, 0.4, 0.3), Offset = CFrame.new(0, 0.15, -0.65), Color = c(255, 40, 50), Material = "Neon", Keep = true },
			{ Shape = "Cylinder", Size = Vector3.new(1.1, 0.45, 0.45), Offset = CFrame.new(0.8, 0.35, -0.2) * CFrame.Angles(0, R90, 0), Color = c(70, 75, 90), Material = "Metal" },
		},
	},
	Magnet = {
		Slot = "Head",
		Name = "Magnet Head",
		Icon = "🧲",
		Rarity = "Epic",
		Price = 1200,
		Source = "Part Forge or Star Road tier 10",
		Desc = "Pull: yanks nearby enemies toward you. Follow up with a heavy!",
		Move = { Name = "Magnet Pull", Type = "Pull", Damage = 5, Radius = 20, Pull = 48, Windup = 0.2, Cooldown = 3, Color = c(255, 60, 60), Sound = "Zap" },
		Look = {
			{ Shape = "Block", Size = Vector3.new(0.45, 1.0, 0.45), Offset = CFrame.new(-0.5, 1.05, 0), Color = c(230, 40, 40), Material = "SmoothPlastic" },
			{ Shape = "Block", Size = Vector3.new(0.45, 1.0, 0.45), Offset = CFrame.new(0.5, 1.05, 0), Color = c(230, 40, 40), Material = "SmoothPlastic" },
			{ Shape = "Block", Size = Vector3.new(1.45, 0.4, 0.45), Offset = CFrame.new(0, 0.7, 0), Color = c(200, 200, 210), Material = "Metal" },
		},
	},
	Frost = {
		Slot = "Head",
		Name = "Frost Head",
		Icon = "❄️",
		Rarity = "Epic",
		Source = "Story Chapter 2 boss",
		Desc = "Freeze Ray: a shot that freezes the target for a second.",
		Move = { Name = "Freeze Ray", Type = "Projectile", Damage = 6, Base = 12, Growth = 0.15, Angle = 15, Speed = 70, Radius = 2.4, Life = 1.1, Freeze = 1.0, Windup = 0.12, Cooldown = 2.4, Color = c(120, 230, 255), Sound = "Ice" },
		Look = {
			{ Shape = "Block", Size = Vector3.new(0.35, 0.9, 0.35), Offset = CFrame.new(0, 1.05, 0), Color = c(150, 235, 255), Material = "Neon", Keep = true },
			{ Shape = "Block", Size = Vector3.new(0.3, 0.7, 0.3), Offset = CFrame.new(-0.45, 0.95, 0) * CFrame.Angles(0, 0, math.rad(20)), Color = c(150, 235, 255), Material = "Neon", Keep = true },
			{ Shape = "Block", Size = Vector3.new(0.3, 0.7, 0.3), Offset = CFrame.new(0.45, 0.95, 0) * CFrame.Angles(0, 0, math.rad(-20)), Color = c(150, 235, 255), Material = "Neon", Keep = true },
			{ Shape = "Block", Size = Vector3.new(1.4, 0.3, 1.4), Offset = CFrame.new(0, 0.65, 0), Color = c(200, 240, 255), Material = "Glass" },
		},
	},
	Dragon = {
		Slot = "Head",
		Name = "Dragon Head",
		Icon = "🐲",
		Rarity = "Epic",
		Price = 2500,
		Source = "Part Forge",
		Desc = "Fireball: a slow, heavy blast that launches far.",
		Move = { Name = "Fireball", Type = "Projectile", Damage = 13, Base = 34, Growth = 0.62, Angle = 35, Speed = 55, Radius = 3, Life = 1.4, Windup = 0.25, Cooldown = 2.6, Color = c(255, 110, 20), Sound = "Fire" },
		Look = {
			{ Shape = "Block", Size = Vector3.new(1.0, 0.6, 0.9), Offset = CFrame.new(0, -0.1, -0.9), Color = c(210, 40, 30), Material = "SmoothPlastic" },
			{ Shape = "Block", Size = Vector3.new(0.25, 0.8, 0.25), Offset = CFrame.new(-0.45, 0.85, 0.2) * CFrame.Angles(math.rad(-25), 0, 0), Color = c(255, 210, 120), Material = "SmoothPlastic" },
			{ Shape = "Block", Size = Vector3.new(0.25, 0.8, 0.25), Offset = CFrame.new(0.45, 0.85, 0.2) * CFrame.Angles(math.rad(-25), 0, 0), Color = c(255, 210, 120), Material = "SmoothPlastic" },
			{ Shape = "Ball", Size = Vector3.new(0.3, 0.3, 0.3), Offset = CFrame.new(0.3, 0.25, -0.62), Color = c(255, 220, 40), Material = "Neon", Keep = true },
		},
	},
	Thunder = {
		Slot = "Head",
		Name = "Thunder King Head",
		Icon = "🌩️",
		Rarity = "Legendary",
		Source = "Story Chapter 5 boss",
		Desc = "Thunder Strike: lightning drops on the nearest enemy.",
		Move = { Name = "Thunder Strike", Type = "Strike", Damage = 15, Base = 36, Growth = 0.6, Angle = 75, Range = 48, Radius = 5.5, Windup = 0.15, Delay = 0.55, Cooldown = 3.2, Color = c(255, 250, 120), Sound = "Thunder" },
		Look = {
			{ Shape = "Block", Size = Vector3.new(1.5, 0.35, 1.5), Offset = CFrame.new(0, 0.7, 0), Color = c(255, 200, 40), Material = "Foil" },
			{ Shape = "Block", Size = Vector3.new(0.3, 0.6, 0.3), Offset = CFrame.new(-0.55, 1.1, 0), Color = c(255, 200, 40), Material = "Foil" },
			{ Shape = "Block", Size = Vector3.new(0.3, 0.8, 0.3), Offset = CFrame.new(0, 1.2, 0), Color = c(255, 200, 40), Material = "Foil" },
			{ Shape = "Block", Size = Vector3.new(0.3, 0.6, 0.3), Offset = CFrame.new(0.55, 1.1, 0), Color = c(255, 200, 40), Material = "Foil" },
			{ Shape = "Ball", Size = Vector3.new(0.4, 0.4, 0.4), Offset = CFrame.new(0, 1.7, 0), Color = c(255, 255, 140), Material = "Neon", Keep = true },
		},
	},

	-- ARMS (heavy attack)
	Gloves = {
		Slot = "Arms",
		-- (Key stays "Gloves" so saved loadouts keep working; the look is slim fighter hand wraps now.)
		Name = "Fighter Wraps",
		Icon = "🤜",
		Rarity = "Common",
		Source = "Starter part",
		Desc = "Big Punch: a strong hit straight ahead.",
		Move = { Name = "Big Punch", Type = "Melee", Damage = 13, Base = 38, Growth = 0.85, Angle = 35, Range = 5, Radius = 4, Windup = 0.28, Cooldown = 1.1, Color = c(255, 70, 70), Sound = "HeavyPunch" },
		Look = {
			-- Thin taped wraps: a band at the wrist and one across the knuckles, plus a colored stripe.
			{ Shape = "Cylinder", Size = Vector3.new(0.34, 0.66, 0.66), Offset = CFrame.new(0, -0.35, 0) * CFrame.Angles(0, 0, R90), Color = c(240, 240, 235), Material = "Fabric" },
			{ Shape = "Cylinder", Size = Vector3.new(0.24, 0.62, 0.62), Offset = CFrame.new(0, -0.78, 0) * CFrame.Angles(0, 0, R90), Color = c(240, 240, 235), Material = "Fabric" },
			{ Shape = "Cylinder", Size = Vector3.new(0.08, 0.68, 0.68), Offset = CFrame.new(0, -0.3, 0) * CFrame.Angles(0, 0, R90), Color = c(220, 40, 50), Material = "SmoothPlastic", Keep = true },
		},
	},
	Spring = {
		Slot = "Arms",
		Name = "Spring Arms",
		Icon = "🌀",
		Rarity = "Rare",
		Price = 500,
		Source = "Part Forge",
		Desc = "Boing Punch: hits from really far away.",
		Move = { Name = "Boing Punch", Type = "Melee", Damage = 11, Base = 30, Growth = 0.72, Angle = 30, Range = 10, Radius = 3.6, Windup = 0.3, Cooldown = 1.1, Color = c(90, 255, 120), Sound = "Punch" },
		Look = {
			-- Steel coil (rings) ending in a padded green fist.
			{ Shape = "Cylinder", Size = Vector3.new(0.1, 0.62, 0.62), Offset = CFrame.new(0, -0.15, 0) * CFrame.Angles(0, 0, R90), Color = c(190, 195, 205), Material = "Metal", Keep = true },
			{ Shape = "Cylinder", Size = Vector3.new(0.1, 0.62, 0.62), Offset = CFrame.new(0, -0.33, 0) * CFrame.Angles(0, 0, R90), Color = c(150, 155, 165), Material = "Metal", Keep = true },
			{ Shape = "Cylinder", Size = Vector3.new(0.1, 0.62, 0.62), Offset = CFrame.new(0, -0.51, 0) * CFrame.Angles(0, 0, R90), Color = c(190, 195, 205), Material = "Metal", Keep = true },
			{ Shape = "Cylinder", Size = Vector3.new(0.7, 0.3, 0.3), Offset = CFrame.new(0, -0.35, 0) * CFrame.Angles(0, 0, R90), Color = c(90, 95, 105), Material = "Metal", Keep = true },
			{ Shape = "Egg", Size = Vector3.new(0.9, 0.95, 1.0), Offset = CFrame.new(0, -1.05, -0.05), Color = c(50, 200, 95), Material = "SmoothPlastic" },
		},
	},
	Drill = {
		Slot = "Arms",
		Name = "Drill Arms",
		Icon = "🔩",
		Rarity = "Epic",
		Price = 1200,
		Source = "Part Forge",
		Desc = "Drill Rush: three fast hits, then a launch.",
		Move = { Name = "Drill Rush", Type = "Multi", Damage = 4, Hits = 3, Interval = 0.12, Base = 30, Growth = 0.7, Angle = 40, Range = 5, Radius = 4, Windup = 0.15, Cooldown = 1.4, Color = c(255, 160, 40), Sound = "Metal" },
		Look = {
			-- A tapered drill: three stepped tiers and a glowing tip, on a metal collar.
			{ Shape = "Cylinder", Size = Vector3.new(0.4, 0.9, 0.9), Offset = CFrame.new(0, -0.15, 0) * CFrame.Angles(0, 0, R90), Color = c(70, 70, 80), Material = "Metal", Keep = true },
			{ Shape = "Cylinder", Size = Vector3.new(0.45, 0.78, 0.78), Offset = CFrame.new(0, -0.55, 0) * CFrame.Angles(0, 0, R90), Color = c(255, 150, 30), Material = "Metal" },
			{ Shape = "Cylinder", Size = Vector3.new(0.45, 0.56, 0.56), Offset = CFrame.new(0, -0.98, 0) * CFrame.Angles(0, 0, R90), Color = c(255, 150, 30), Material = "Metal" },
			{ Shape = "Cylinder", Size = Vector3.new(0.4, 0.34, 0.34), Offset = CFrame.new(0, -1.38, 0) * CFrame.Angles(0, 0, R90), Color = c(255, 150, 30), Material = "Metal" },
			{ Shape = "Egg", Size = Vector3.new(0.2, 0.36, 0.2), Offset = CFrame.new(0, -1.68, 0), Color = c(255, 230, 120), Material = "Neon", Keep = true },
		},
	},
	Hammer = {
		Slot = "Arms",
		Name = "Hammer Arms",
		Icon = "🔨",
		Rarity = "Epic",
		Source = "Story Chapter 1 boss",
		Desc = "Ground Pound: slow, wide and launches enemies up high.",
		Move = { Name = "Ground Pound", Type = "Melee", Damage = 16, Base = 40, Growth = 0.95, Angle = 70, Range = 4, Radius = 6.5, Windup = 0.42, Cooldown = 1.6, Color = c(150, 150, 170), Sound = "Slam" },
		Look = {
			-- A sledge head on a short wooden grip, with steel bands.
			{ Shape = "Cylinder", Size = Vector3.new(0.6, 0.32, 0.32), Offset = CFrame.new(0, -0.2, 0) * CFrame.Angles(0, 0, R90), Color = c(150, 95, 50), Material = "Wood", Keep = true },
			{ Shape = "Cylinder", Size = Vector3.new(1.55, 0.95, 0.95), Offset = CFrame.new(0, -0.75, 0), Color = c(85, 85, 100), Material = "Metal" },
			{ Shape = "Cylinder", Size = Vector3.new(0.14, 1.02, 1.02), Offset = CFrame.new(0.62, -0.75, 0), Color = c(40, 40, 48), Material = "Metal", Keep = true },
			{ Shape = "Cylinder", Size = Vector3.new(0.14, 1.02, 1.02), Offset = CFrame.new(-0.62, -0.75, 0), Color = c(40, 40, 48), Material = "Metal", Keep = true },
		},
	},
	Claw = {
		Slot = "Arms",
		Name = "Crab Claws",
		Icon = "🦀",
		Rarity = "Epic",
		Price = 2000,
		Source = "Part Forge or Star Road tier 20",
		Desc = "Grab and Toss: grab the enemy and throw them behind you.",
		Move = { Name = "Grab and Toss", Type = "Throw", Damage = 10, Base = 44, Growth = 0.9, Angle = 40, Range = 4, Radius = 3.4, Windup = 0.2, Cooldown = 1.5, Color = c(255, 100, 60), Sound = "Metal" },
		Look = {
			-- Two curved crab pincers on an armored wrist.
			{ Shape = "Egg", Size = Vector3.new(0.8, 0.6, 0.8), Offset = CFrame.new(0, -0.1, 0), Color = c(220, 80, 45), Material = "SmoothPlastic" },
			{ Shape = "Egg", Size = Vector3.new(0.34, 1.15, 0.62), Offset = CFrame.new(-0.26, -0.75, 0) * CFrame.Angles(0, 0, math.rad(16)), Color = c(240, 95, 55), Material = "SmoothPlastic" },
			{ Shape = "Egg", Size = Vector3.new(0.34, 1.15, 0.62), Offset = CFrame.new(0.26, -0.75, 0) * CFrame.Angles(0, 0, math.rad(-16)), Color = c(240, 95, 55), Material = "SmoothPlastic" },
			{ Shape = "Egg", Size = Vector3.new(0.14, 0.3, 0.3), Offset = CFrame.new(0, -0.6, 0), Color = c(255, 235, 210), Material = "SmoothPlastic", Keep = true },
		},
	},
	Rocket = {
		Slot = "Arms",
		Name = "Rocket Fists",
		Icon = "🚀",
		Rarity = "Legendary",
		Source = "Star Road tier 30",
		Desc = "Rocket Fist: your fist flies across the whole stage.",
		Move = { Name = "Rocket Fist", Type = "Projectile", Damage = 14, Base = 36, Growth = 0.8, Angle = 30, Speed = 85, Radius = 2.6, Life = 1.0, Windup = 0.22, Cooldown = 1.6, Color = c(255, 120, 40), Sound = "Explosion" },
		Look = {
			-- A rocket gauntlet: steel barrel, rounded fist nose, fins and a glowing thruster.
			{ Shape = "Cylinder", Size = Vector3.new(1.1, 0.8, 0.8), Offset = CFrame.new(0, -0.35, 0) * CFrame.Angles(0, 0, R90), Color = c(210, 215, 225), Material = "Metal" },
			{ Shape = "Egg", Size = Vector3.new(0.8, 0.6, 0.8), Offset = CFrame.new(0, -0.95, 0), Color = c(230, 60, 40), Material = "SmoothPlastic", Keep = true },
			{ Shape = "Wedge", Size = Vector3.new(0.08, 0.45, 0.35), Offset = CFrame.new(0.42, 0.05, 0), Color = c(230, 60, 40), Material = "SmoothPlastic", Keep = true },
			{ Shape = "Wedge", Size = Vector3.new(0.08, 0.45, 0.35), Offset = CFrame.new(-0.42, 0.05, 0), Color = c(230, 60, 40), Material = "SmoothPlastic", Keep = true },
			{ Shape = "Cylinder", Size = Vector3.new(0.12, 0.55, 0.55), Offset = CFrame.new(0, 0.25, 0) * CFrame.Angles(0, 0, R90), Color = c(255, 140, 40), Material = "Neon", Keep = true },
		},
	},

	-- LEGS (movement). Weight multiplies knockback taken (below 1 = heavier, harder to launch).
	Sneakers = {
		Slot = "Legs",
		Name = "Sneakers",
		Icon = "👟",
		Rarity = "Common",
		Source = "Starter part",
		Desc = "All-rounder: double jump, normal speed.",
		Stats = { Speed = 22, JumpPower = 52, AirJumps = 1, Weight = 1.0 },
		Look = {
			{ Shape = "Block", Size = Vector3.new(0.85, 0.4, 1.25), Offset = CFrame.new(0, -0.1, -0.1), Color = c(245, 245, 250), Material = "SmoothPlastic" },
			{ Shape = "Block", Size = Vector3.new(0.9, 0.12, 1.3), Offset = CFrame.new(0, -0.05, -0.1), Color = c(60, 140, 255), Material = "Neon", Keep = true },
		},
	},
	Wheels = {
		Slot = "Legs",
		Name = "Turbo Wheels",
		Icon = "🛞",
		Rarity = "Rare",
		Price = 500,
		Source = "Part Forge",
		Desc = "Fastest on the ground, quicker dodge, but a bit lighter.",
		Stats = { Speed = 30, JumpPower = 48, AirJumps = 1, Weight = 1.1, DodgeCooldown = 0.7 },
		Look = {
			{ Shape = "Cylinder", Size = Vector3.new(0.55, 1.1, 1.1), Offset = CFrame.new(0, -0.25, 0), Color = c(30, 30, 35), Material = "SmoothPlastic" },
			{ Shape = "Cylinder", Size = Vector3.new(0.6, 0.5, 0.5), Offset = CFrame.new(0, -0.25, 0), Color = c(255, 220, 50), Material = "Neon", Keep = true },
		},
	},
	SpringLegs = {
		Slot = "Legs",
		Name = "Pogo Legs",
		Icon = "🦘",
		Rarity = "Rare",
		Price = 900,
		Source = "Part Forge or Star Road tier 5",
		Desc = "Triple jump and the highest jumps. Great for recovering.",
		Stats = { Speed = 21, JumpPower = 62, AirJumps = 2, Weight = 1.05 },
		Look = {
			{ Shape = "Cylinder", Size = Vector3.new(0.8, 0.4, 0.4), Offset = CFrame.new(0, -0.45, 0) * CFrame.Angles(0, 0, R90), Color = c(180, 180, 190), Material = "Metal" },
			{ Shape = "Block", Size = Vector3.new(0.9, 0.2, 1.1), Offset = CFrame.new(0, -0.85, 0), Color = c(60, 220, 100), Material = "SmoothPlastic" },
		},
	},
	Treads = {
		Slot = "Legs",
		Name = "Tank Treads",
		Icon = "🛡️",
		Rarity = "Epic",
		Price = 1500,
		Source = "Part Forge",
		Desc = "Heavy: you get launched 25% less, but you're slower.",
		Stats = { Speed = 18, JumpPower = 48, AirJumps = 1, Weight = 0.75 },
		Look = {
			{ Shape = "Block", Size = Vector3.new(1.05, 0.65, 1.7), Offset = CFrame.new(0, -0.15, -0.1), Color = c(60, 90, 50), Material = "DiamondPlate" },
		},
	},
	RocketBoots = {
		Slot = "Legs",
		Name = "Rocket Boots",
		Icon = "🔥",
		Rarity = "Epic",
		Source = "Story Chapter 3 boss",
		Desc = "Air jumps become rocket dashes in the direction you hold.",
		Stats = { Speed = 23, JumpPower = 52, AirJumps = 2, Weight = 1.0, AirDash = true },
		Look = {
			{ Shape = "Block", Size = Vector3.new(0.85, 0.6, 1.15), Offset = CFrame.new(0, -0.05, -0.05), Color = c(200, 205, 215), Material = "Metal" },
			{ Shape = "Ball", Size = Vector3.new(0.55, 0.55, 0.55), Offset = CFrame.new(0, -0.05, 0.65), Color = c(255, 130, 20), Material = "Neon", Keep = true },
		},
	},
	Cloud = {
		Slot = "Legs",
		Name = "Cloud Legs",
		Icon = "☁️",
		Rarity = "Legendary",
		Source = "Story Chapter 4 boss",
		Desc = "Hold jump to float down slowly, plus 3 air jumps.",
		Stats = { Speed = 21, JumpPower = 50, AirJumps = 3, Weight = 1.12, Glide = true },
		Look = {
			{ Shape = "Ball", Size = Vector3.new(1.4, 1.0, 1.4), Offset = CFrame.new(0, -0.3, 0), Color = c(250, 250, 255), Material = "SmoothPlastic" },
			{ Shape = "Ball", Size = Vector3.new(0.9, 0.7, 0.9), Offset = CFrame.new(0.3, -0.45, 0.4), Color = c(225, 235, 255), Material = "SmoothPlastic" },
		},
	},
}

-- Display order in menus and on the Forge pedestals.
Config.PartOrder = {
	Head = { "Bolt", "Blaster", "Magnet", "Frost", "Dragon", "Thunder" },
	Arms = { "Gloves", "Spring", "Drill", "Hammer", "Claw", "Rocket" },
	Legs = { "Sneakers", "Wheels", "SpringLegs", "Treads", "RocketBoots", "Cloud" },
}
Config.TotalParts = 18

-- Free finishes for the three starter parts. No new moves or Forge unlocks.
Config.StarterFinishes = {
	{ Name = "Classic" },
	{ Name = "Mint", Color = c(45, 245, 182) },
	{ Name = "Berry", Color = c(252, 78, 154) },
}

-- Fighting styles (how your fighter moves: stance + click combo; same damage for every style)
Config.StyleOrder = { "Boxer", "Kickboxer", "KungFu", "Brawler", "Ninja" }
Config.StylePrices = { Boxer = 0, Kickboxer = 0, KungFu = 600, Brawler = 600, Ninja = 1200 }

-- Characters: playable fighters with their own body, look and signature style (or play as your
-- own Roblox avatar). Looks only: every character can use every part and style.
Config.CharacterOrder = { "Avatar", "Blaze", "Volt", "Frost", "Titan", "Shade", "Nova", "Rex", "Mecha", "GrappleFox", "Zip", "Snowdrift", "CometKid", "Duskwing", "Tidecaller", "Stoneheart", "GravityGem", "Sparkplug" }
-- Bundle = a Roblox-made body bundle (a full skin: body, head, clothes). Kit/Color are the
-- fallback robot body used if the bundle can't load.
Config.Characters = {
	Avatar = { Name = "You", Icon = "🙂", Desc = "Fight as your own Roblox avatar.", Unlock = "Free" },
	Blaze = { Bundle = 582, Name = "Blaze", Icon = "🔥", Desc = "Hot-headed street brawler. Throws haymakers first, asks later.", Kit = "Brawler", Style = "Brawler", Color = c(220, 70, 40), Second = c(60, 30, 30), Glow = c(255, 170, 40), Unlock = "Free" },
	Volt = { Bundle = 590, Name = "Volt", Icon = "⚡", Desc = "Lightning-fast kickboxer who never stops bouncing.", Kit = "Speedster", Style = "Kickboxer", Color = c(255, 210, 40), Second = c(30, 30, 40), Glow = c(90, 220, 255), Unlock = "Free" },
	Frost = { Bundle = 587, Name = "Frost", Icon = "❄️", Desc = "Calm Kung Fu master from the Frozen Factory.", Kit = "Scout", Style = "KungFu", Color = c(170, 225, 255), Second = c(240, 245, 255), Glow = c(120, 230, 255), Unlock = "Coins", Price = 800 },
	Titan = { Bundle = 237, Name = "Titan", Icon = "🛡️", Desc = "A walking tank with a boxer's heart.", Kit = "Tank", Style = "Boxer", Color = c(130, 135, 150), Second = c(60, 62, 72), Glow = c(255, 120, 60), Unlock = "Coins", Price = 800 },
	Shade = { Bundle = 584, Name = "Shade", Icon = "🌑", Desc = "A silent ninja made of shadows and sharp angles.", Kit = "Speedster", Style = "Ninja", Color = c(45, 40, 60), Second = c(20, 18, 28), Glow = c(170, 90, 255), Unlock = "Coins", Price = 1500 },
	Nova = { Bundle = 594, Name = "Nova", Icon = "🌟", Desc = "Cosmic kickboxer who learned to fight among the stars.", Kit = "Scout", Style = "Kickboxer", Color = c(230, 80, 200), Second = c(40, 30, 80), Glow = c(90, 255, 220), Unlock = "Coins", Price = 1500 },
	Rex = { Bundle = 583, Name = "Rex", Icon = "🦖", Desc = "A dino-bot brawler built from Scrap Alley junk.", Kit = "Gremlin", Style = "Brawler", Color = c(80, 170, 80), Second = c(40, 80, 40), Glow = c(255, 230, 60), Unlock = "Story", Chapter = 2 },
	Mecha = { Bundle = 581, Name = "Mecha", Icon = "👑", Desc = "The golden champion. Only Gold-rank fighters can pilot it.", Kit = "Tank", Style = "Boxer", Color = c(255, 200, 60), Second = c(70, 55, 20), Glow = c(255, 255, 255), Unlock = "Rank", Rank = 400 },
}

-- Original heroes (see LAUNCH.md "Heroes": our own names, looks and emblems; no franchise lookalikes).
-- Each has a Signature special (it replaces the head part's special, and powers their Super).
Config.Characters.GrappleFox = {
	Bundle = 584, Name = "Grapple Fox", Icon = "🦊",
	Desc = "A fox-masked acrobat in orange and cream. Signature: Energy Rope, a teal rope that yanks foes in.",
	Kit = "Scout", Style = "Ninja", Color = c(240, 130, 50), Second = c(245, 235, 215), Glow = c(60, 230, 210),
	Unlock = "Coins", Price = 2500,
	Signature = { Anim = "Magnet", Move = { Name = "Energy Rope", Type = "Pull", Damage = 7, Radius = 24, Pull = 56, Windup = 0.18, Cooldown = 2.6, Color = c(60, 230, 210), Sound = "Zap" } },
}
Config.Characters.Zip = {
	Bundle = 590, Name = "Zip", Icon = "💨",
	Desc = "The fastest kid in Mix City: teal and white, with a bolt-in-a-hexagon badge. Signature: Lightning Dash.",
	Kit = "Speedster", Style = "Kickboxer", Color = c(40, 200, 200), Second = c(245, 248, 252), Glow = c(150, 255, 255),
	Unlock = "Coins", Price = 2500,
	Signature = { Anim = "Drill", Move = { Name = "Lightning Dash", Type = "Multi", Damage = 3, Hits = 5, Interval = 0.07, Base = 30, Growth = 0.65, Angle = 35, Range = 7, Radius = 4.2, Windup = 0.1, Cooldown = 1.8, Color = c(150, 255, 255), Sound = "Zap" } },
}
Config.Characters.Snowdrift = {
	Bundle = 587, Name = "Snowdrift", Icon = "🧊",
	Desc = "A cheerful ice skater in white and lilac. Signature: Ice Spike, a sliding spike that freezes on hit.",
	Kit = "Scout", Style = "KungFu", Color = c(235, 240, 255), Second = c(180, 160, 230), Glow = c(160, 220, 255),
	Unlock = "Coins", Price = 2500,
	Signature = { Anim = "Frost", Move = { Name = "Ice Spike", Type = "Projectile", Damage = 9, Base = 22, Growth = 0.35, Angle = 25, Speed = 80, Radius = 2.6, Life = 1.0, Freeze = 1.1, Windup = 0.14, Cooldown = 2.4, Color = c(160, 220, 255), Sound = "Ice" } },
}

-- Superheroes on the "Hero" build: mask, cape, belt, boots and their own chest emblem (all our own
-- shapes and colors; see LAUNCH.md "Heroes"). No body bundle, so each one has a look nobody else has.
-- Cape = cape color (nil = no cape). Emblem = "Disc" | "Diamond" | "Ring" | "Twin".
Config.Characters.CometKid = {
	Name = "Comet Kid", Icon = "☄️",
	Desc = "Flies faster than a falling star. White suit, teal cape, orange comet badge. Signature: Meteor Punch.",
	Kit = "Hero", Style = "Boxer", Color = c(240, 244, 250), Second = c(30, 150, 160), Glow = c(255, 150, 40), Cape = c(30, 170, 180), Emblem = "Disc", Belt = c(255, 150, 40), Hair = c(90, 60, 40), Skin = c(255, 214, 170),
	Unlock = "Coins", Price = 2500,
	Signature = { Anim = "Rocket", Move = { Name = "Meteor Punch", Type = "Melee", Damage = 15, Base = 40, Growth = 0.9, Angle = 40, Range = 6, Radius = 4.5, Windup = 0.3, Cooldown = 1.6, Color = c(255, 150, 40), Sound = "Explosion" } },
}
Config.Characters.Duskwing = {
	Name = "Duskwing", Icon = "🪽",
	Desc = "A glider-cape night guardian in deep teal and copper. Signature: Smoke Dash, a blur of quick hits.",
	Kit = "Hero", Style = "Ninja", Color = c(30, 70, 80), Second = c(20, 30, 36), Glow = c(240, 150, 80), Cape = c(200, 110, 60), Emblem = "Diamond", Belt = c(200, 110, 60), Skin = c(140, 95, 70),
	Unlock = "Coins", Price = 3000,
	Signature = { Anim = "Drill", Move = { Name = "Smoke Dash", Type = "Multi", Damage = 4, Hits = 4, Interval = 0.08, Base = 30, Growth = 0.65, Angle = 35, Range = 7, Radius = 4.2, Windup = 0.1, Cooldown = 1.8, Color = c(170, 170, 190), Sound = "Punch" } },
}
Config.Characters.Tidecaller = {
	Name = "Tidecaller", Icon = "🌊",
	Desc = "Calls the waves in navy and aqua with a foam-white cape. Signature: Wave Crash knocks everyone back.",
	Kit = "Hero", Style = "KungFu", Color = c(40, 190, 220), Second = c(20, 40, 90), Glow = c(200, 250, 255), Cape = c(235, 250, 255), Emblem = "Ring", Belt = c(20, 40, 90), Skin = c(205, 150, 110),
	Unlock = "Coins", Price = 2500,
	Signature = { Anim = "Frost", Move = { Name = "Wave Crash", Type = "Burst", Damage = 11, Base = 34, Growth = 0.55, Angle = 50, Radius = 9, Windup = 0.24, Cooldown = 2.4, Color = c(80, 200, 255), Sound = "Ice" } },
}
Config.Characters.Stoneheart = {
	Name = "Stoneheart", Icon = "🪨",
	Desc = "A gentle giant of sandstone with a glowing amber core. Signature: Boulder Toss.",
	Kit = "Hero", Style = "Brawler", Color = c(170, 155, 130), Second = c(110, 95, 80), Glow = c(255, 170, 40), Emblem = "Twin", Big = true, Hair = false,
	Unlock = "Coins", Price = 2500,
	Signature = { Anim = "Hammer", Move = { Name = "Boulder Toss", Type = "Projectile", Damage = 14, Base = 36, Growth = 0.8, Angle = 30, Speed = 60, Radius = 3, Life = 1.2, Windup = 0.26, Cooldown = 2.2, Color = c(170, 155, 130), Sound = "Slam" } },
}
Config.Characters.GravityGem = {
	Name = "Gravity Gem", Icon = "💠",
	Desc = "Bends gravity in lilac and silver. Signature: Gravity Well pulls foes straight to her.",
	Kit = "Hero", Style = "Kickboxer", Color = c(190, 160, 240), Second = c(70, 60, 110), Glow = c(220, 200, 255), Cape = c(200, 205, 215), Emblem = "Diamond", Belt = c(200, 205, 215), Hair = c(245, 240, 255), Skin = c(250, 220, 200),
	Unlock = "Coins", Price = 2500,
	Signature = { Anim = "Magnet", Move = { Name = "Gravity Well", Type = "Pull", Damage = 6, Radius = 22, Pull = 60, Windup = 0.2, Cooldown = 2.6, Color = c(200, 160, 255), Sound = "Zap" } },
}
Config.Characters.Sparkplug = {
	Name = "Sparkplug", Icon = "🔋",
	Desc = "An electric kid in lime and charcoal with a battery badge. Signature: Chain Zap from the sky.",
	Kit = "Hero", Style = "Kickboxer", Color = c(150, 230, 60), Second = c(40, 44, 50), Glow = c(255, 245, 120), Emblem = "Twin", Belt = c(255, 245, 120), Hair = c(255, 230, 90), Skin = c(120, 80, 55),
	Unlock = "Coins", Price = 2000,
	Signature = { Anim = "Thunder", Move = { Name = "Chain Zap", Type = "Strike", Damage = 13, Base = 34, Growth = 0.55, Angle = 75, Range = 44, Radius = 5, Windup = 0.15, Delay = 0.5, Cooldown = 3, Color = c(255, 245, 120), Sound = "Thunder" } },
}

-- Paints (cosmetic only: they recolor your parts) -----------------------------------------
Config.Paints = {
	Default = { Name = "Factory", Order = 1, Source = "Free" },
	Chrome = { Name = "Chrome", Order = 2, Color = c(215, 220, 230), Material = "Metal", Price = 400, Source = "Part Forge (Star Road tier 4)" },
	Lava = { Name = "Lava", Order = 3, Color = c(255, 90, 20), Material = "Neon", Price = 800, Source = "Part Forge (Star Road tier 12)" },
	Toxic = { Name = "Toxic", Order = 4, Color = c(120, 255, 60), Material = "Neon", Price = 1200, Source = "Part Forge (Star Road tier 15)" },
	Ocean = { Name = "Ocean", Order = 5, Color = c(40, 140, 255), Material = "Glass", Source = "Star Road tier 22" },
	Shadow = { Name = "Shadow", Order = 6, Color = c(35, 28, 50), Material = "Slate", Source = "Star Road tier 27" },
	Gold = { Name = "24K Gold", Order = 7, Color = c(255, 200, 60), Material = "Foil", Product = "PaintGold", Source = "Robux" },
	Galaxy = { Name = "Galaxy", Order = 8, Color = c(130, 70, 255), Material = "Neon", Product = "PaintGalaxy", Source = "Robux" },
	Rainbow = { Name = "Rainbow", Order = 9, Color = c(255, 80, 160), Material = "Neon", Rainbow = true, Product = "PaintRainbow", Source = "Robux" },
	Royal = { Name = "Royal (VIP)", Order = 10, Color = c(150, 60, 255), Material = "Glass", Pass = "VIP", Source = "VIP pass" },
}

-- Star Road: a free 30-tier track. Star XP from matches, story and quests. No end date. -----
-- Levels 1-10 each give something you can see or use (fast, rewarding first session).
Config.StarRoad = {
	{ Coins = 100 },
	{ Emote = "EmoteDance" },
	{ Title = "Mixer" },
	{ Paint = "Chrome" },
	{ Trail = "Spark" },
	{ Emote = "EmoteFlex", Coins = 150 },
	{ Title = "Combo Kid" },
	{ Part = "SpringLegs" },
	{ Trail = "Comet" },
	{ Emote = "EmoteSpin", Part = "Magnet" },
	{ Coins = 300, Revive = 1 },
	{ Paint = "Lava" },
	{ Emote = "EmoteBow", Coins = 300 },
	{ Title = "Smasher" },
	{ Paint = "Toxic" },
	{ Coins = 400 },
	{ Revive = 1 },
	{ Coins = 400 },
	{ Title = "Sky Breaker" },
	{ Part = "Claw" },
	{ Coins = 500 },
	{ Paint = "Ocean" },
	{ Coins = 500 },
	{ Revive = 1 },
	{ Title = "Legend in the Making" },
	{ Coins = 600 },
	{ Paint = "Shadow" },
	{ Coins = 750 },
	{ Title = "Mix Master" },
	{ Part = "Rocket", Title = "Star Champion" },
}
function Config.StarXPFor(tier) -- XP needed to go from tier-1 to tier
	return 60 + (tier - 1) * 15
end
Config.StarOverflowXP = 300 -- after tier 30, every 300 XP gives a coin bonus
Config.StarOverflowCoins = 100

-- Boss Raid (co-op): 1-4 players against one giant boss with a health bar and 3 phases. ------------
Config.Raid = {
	Arena = "Warehouse", -- Solar Core: wide stage, two platforms to dodge slams on
	Boss = { Kit = "Tank", Style = "Brawler", Name = "Mega Clank", Loadout = { Head = "Thunder", Arms = "Hammer", Legs = "Treads" }, Color = c(200, 70, 60), Scale = 2.6, Weight = 0.3, Stocks = 1, Speed = 0.85, Skill = 0.6, Boss = true },
	Minion = { Name = "Junk Bot", Loadout = { Head = "Bolt", Arms = "Gloves", Legs = "Sneakers" }, Color = c(150, 120, 90), Scale = 0.95, Weight = 1.25, Stocks = 1, Speed = 0.8, Skill = 0.35 },
	BaseHP = 160, -- boss health = BaseHP + HPPerPlayer x players
	HPPerPlayer = 140,
	KOHit = 0.12, -- knocking the boss off the stage takes 12% of its health
	MaxBossDamage = 45, -- the boss never gets light enough to fly far
	Phase2 = 0.66, -- below 66% health: ENRAGED (faster, ground slams)
	Phase3 = 0.33, -- below 33%: LAST STAND (faster slams, two Junk Bots join)
	SlamEvery = { 7, 4.5 }, -- seconds between ground slams in phase 2 and 3
	SlamRadius = 10,
	SlamWarn = 1.1, -- seconds of red warning ring before it lands
	SlamDamage = 10,
	MaxPlayers = 4,
	WaitSeconds = 12, -- the raid starts this long after the first player joins (or when 4 are in)
	TimeLimit = 240,
	WinCoins = 120,
	WinXP = 120,
	LoseCoins = 30,
	LoseXP = 40,
	FirstClearTitle = "Boss Breaker",
	FirstClearTrail = "Inferno",
}

-- Featured mode of the week: a real weekly rotation (the same for everyone, changes Monday 00:00 UTC).
Config.FeaturedModes = { "Raid", "Tag", "Chaos", "FFA", "KotH", "Duo", "Ranked" }

-- Tag Team (2v2 with a friend): one fighter per team on stage, the partner waits behind the stage.
-- TAG swaps you in place (your damage % stays with you). The team shares its lives.
Config.TagTeam = { Stocks = 4, Cooldown = 4, BotTagAt = 85 }

-- Parties: invite players in this server and queue together. +10% Star XP when you share a match.
Config.Party = {
	Max = 4,
	XP = 0.10,
	QuestGoal = 2, -- daily party bonus quest: play 2 matches together
	QuestCoins = 150,
	QuestXP = 80,
}

-- Chaos FFA: up to 6 fighters, weapons rain down, lava comes often.
Config.Chaos = { Max = 6, SoloBots = 3, DropEvery = { 3, 5 }, MaxDrops = 4, LavaEvery = { 18, 24 } }
-- King of the Hill: stand alone in the glowing zone to score. First to Target seconds wins.
-- Nobody is knocked out of the match: a KO just sends you back to the respawn point.
Config.KotH = { Max = 4, SoloBots = 3, Target = 30, ZoneHalf = 6 }
Config.FeaturedXP = 0.25 -- +25% Star XP in the featured mode
-- (Use emoji Roblox can draw: 🪙 shows as an empty box, so coins are 💰 like the coin counter.)
-- Match and raid payouts only. Friday 17:00 through Monday 05:00 UTC (exclusive).
Config.CoinEventRule = {
	name = "Double Coins Weekend",
	everyNWeeks = 2,
	anchorUtc = 1797613200,
	durationHours = 60,
	mult = 2,
}
Config.CoinEvents = {
	{ name = "Double Coins Weekend", startUtc = 1797613200, endUtc = 1797829200, mult = 2 },
}

-- Free events (live-ops). Everyone gets them just by playing; nothing is for sale and nothing is random.
-- The first one on the list that is running wins. Add dated ones like:
--   { Id = "Winter26", Name = "Snow Smash", Icon = "❄️", Start = <unix>, End = <unix>, Coins = 2 },
Config.Events = {
	-- Every weekend, Saturday 00:00 to Monday 00:00 UTC: +50% coins from fights and quests.
	{ Id = "CoinWeekend", Name = "Coin Weekend", Icon = "💰", Weekly = { StartDay = 5, Days = 2 }, Coins = 1.5 },
}
function Config.FeaturedMode(week)
	return Config.FeaturedModes[(week % #Config.FeaturedModes) + 1]
end

-- Ranked (1v1 vs real players only) --------------------------------------------------------
-- Emotes: preset moves anyone can do in the lobby (emote pads in the Social Club, or the 😀 button).
-- No text: players say hi with moves, not messages.
-- Wave and Cheer are free; the others unlock at a Star Road level (Level = tier reached).
Config.Emotes = {
	{ Key = "EmoteWave", Name = "Wave", Icon = "👋" },
	{ Key = "EmoteCheer", Name = "Cheer", Icon = "🙌" },
	{ Key = "EmoteDance", Name = "Dance", Icon = "💃", Level = 2 },
	{ Key = "EmoteFlex", Name = "Flex", Icon = "💪", Level = 6 },
	{ Key = "EmoteBow", Name = "Bow", Icon = "🙇", Level = 13 },
	{ Key = "EmoteSpin", Name = "Spin", Icon = "🌀", Level = 10 },
}
function Config.EmoteUnlocked(key, starTier)
	for _, e in Config.Emotes do
		if e.Key == key then
			return (e.Level or 0) <= (starTier or 0)
		end
	end
	return false
end

-- Trails: a glowing streak behind your fighter. Earned on the Star Road (never sold).
Config.Trails = {
	Spark = { Name = "Spark", Color = c(255, 215, 80), Level = 5, Order = 1 },
	Comet = { Name = "Comet", Color = c(90, 220, 255), Level = 9, Order = 2 },
	Inferno = { Name = "Inferno", Color = c(255, 80, 30), Color2 = c(255, 220, 80), Order = 3, Source = "Beat the Boss Raid" },
	Lucky = { Name = "Lucky", Color = c(90, 230, 120), Color2 = c(255, 220, 80), Order = 4, Source = "Free daily spin (3% chance)" },
}

-- Fighter skins: color variants you earn by winning matches as that fighter (never sold).
Config.SkinVariants = {
	{ Key = "Gold", Name = "Gold", Wins = 5, Color = c(255, 200, 60), Second = c(120, 80, 10), Glow = c(255, 250, 200) },
	{ Key = "Shadow", Name = "Shadow", Wins = 15, Color = c(44, 38, 62), Second = c(16, 12, 24), Glow = c(170, 90, 255) },
}

-- KO effects: what your KOs look like. Earned by level or by beating the Boss Raid.
Config.KOEffects = {
	Confetti = { Name = "Classic", Icon = "🎉", Order = 1 },
	Fireworks = { Name = "Fireworks", Icon = "🎆", Level = 12, Order = 2, Colors = { c(255, 80, 160), c(80, 200, 255), c(255, 230, 80) } },
	Stars = { Name = "Star Burst", Icon = "🌟", Level = 20, Order = 3, Colors = { c(255, 240, 120), c(255, 255, 255) } },
	Flames = { Name = "Boss Flames", Icon = "🔥", BossWins = 1, Order = 4, Colors = { c(255, 90, 20), c(255, 200, 60) } },
}

-- Free daily spin: once a day, free, never sold. The odds are shown on the spin screen.
-- Weights add up to 100, so each weight is the % chance.
Config.Spin = {
	{ Name = "50 coins", Icon = "💰", Coins = 50, Weight = 40 },
	{ Name = "100 coins", Icon = "💰", Coins = 100, Weight = 25 },
	{ Name = "60 Star XP", Icon = "⭐", XP = 60, Weight = 15 },
	{ Name = "250 coins", Icon = "💎", Coins = 250, Weight = 10 },
	{ Name = "150 Star XP", Icon = "🌟", XP = 150, Weight = 7 },
	{ Name = "Lucky trail", Icon = "🍀", Trail = "Lucky", Coins = 300, Weight = 3 }, -- already have it? 300 coins instead
}

-- Playtime gift: play 10 minutes in a day = a small coin gift (once a day, real time played).
Config.PlaytimeGoal = 600
Config.PlaytimeCoins = 100

-- In-game Avatar Shop (UGC): catalog asset IDs of the creator's own published UGC items. Empty = the
-- kiosk stays hidden. Add IDs here once the items are live on the Marketplace; purchases go through
-- Roblox's own prompt (MarketplaceService:PromptPurchase).
Config.UGCItems = {}

-- First-session rewards.
Config.StarterFighter = "Titan"
Config.FirstWinFighter = "Frost" -- your first win unlocks this fighter for free
Config.RookieMatches = 5 -- your first 5 matches give double Star XP
Config.RookieXP = 2
Config.TutorialXP = 60 -- finishing the guided first fight = level 1

-- The three SMASH logos (gold, electric, fire): they take turns on the loading screen and lobby sign.
-- (The loading screen keeps its own copy of these ids: it runs before Shared has loaded.)
Config.Logos = { "rbxassetid://84202687968107", "rbxassetid://129090432620615", "rbxassetid://116880049952536" }

Config.Ranks = {
	{ Name = "Bronze", Min = 0, Icon = "🥉", Color = c(205, 127, 50) },
	{ Name = "Silver", Min = 150, Icon = "🥈", Color = c(200, 205, 215) },
	{ Name = "Gold", Min = 400, Icon = "🥇", Color = c(255, 200, 50) },
	{ Name = "Platinum", Min = 800, Icon = "💠", Color = c(90, 230, 220) },
	{ Name = "Diamond", Min = 1300, Icon = "💎", Color = c(110, 160, 255) },
	{ Name = "Champion", Min = 2000, Icon = "👑", Color = c(255, 90, 200) },
}
function Config.RankFor(trophies)
	local best = Config.Ranks[1]
	for _, rank in Config.Ranks do
		if trophies >= rank.Min then
			best = rank
		end
	end
	return best
end
Config.TrophyWin = 25
Config.TrophyLoss = 12

-- Rewards ----------------------------------------------------------------------------------
Config.Rewards = {
	WinCoins = 50,
	LossCoins = 20,
	SecondCoins = 32, -- 2nd place in free-for-all
	KOCoins = 5,
	WinXP = 80,
	LossXP = 40,
	SecondXP = 60,
	KOXP = 10,
	BotScale = 0.6, -- matches with bots give 60%
	StreakStep = 0.1, -- +10% coins per win in a row
	StreakMax = 0.5,
	VIPCoins = 1.5,
	VIPXP = 1.5,
	BoostXP = 2,
}

-- Daily login streak (7-day cycle). Missing a day restarts at day 1.
Config.Daily = {
	{ Coins = 100 },
	{ Coins = 150 },
	{ Coins = 200, XP = 50 },
	{ Coins = 300 },
	{ Coins = 400, XP = 100 },
	{ Coins = 500 },
	{ Coins = 1000, XP = 200 },
}

-- Daily quests (3 per day, picked from this pool)
Config.QuestPool = {
	{ Id = "Win2", Text = "Win 2 matches", Stat = "Win", Goal = 2, Coins = 150, XP = 80 },
	{ Id = "KO5", Text = "Get 5 KOs", Stat = "KO", Goal = 5, Coins = 120, XP = 70 },
	{ Id = "Play3", Text = "Play 3 matches", Stat = "Play", Goal = 3, Coins = 100, XP = 60 },
	{ Id = "Dmg300", Text = "Deal 300% damage", Stat = "Damage", Goal = 300, Coins = 120, XP = 70 },
	{ Id = "Special10", Text = "Use your special 10 times", Stat = "Special", Goal = 10, Coins = 80, XP = 50 },
	{ Id = "Story1", Text = "Clear a story fight", Stat = "Story", Goal = 1, Coins = 150, XP = 90 },
	{ Id = "Train60", Text = "Deal 60% to training dummies", Stat = "Train", Goal = 60, Coins = 60, XP = 40 },
	{ Id = "Dmg600", Text = "Deal 600% damage", Stat = "Damage", Goal = 600, Coins = 200, XP = 110 },
}
Config.QuestsPerDay = 3
-- Weekly challenges: 3 bigger goals that change every Monday (UTC). A reason to come back all week.
Config.WeeklyPool = {
	{ Id = "W_Win10", Text = "Win 10 matches", Stat = "Win", Goal = 10, Coins = 600, XP = 300 },
	{ Id = "W_KO25", Text = "Get 25 KOs", Stat = "KO", Goal = 25, Coins = 500, XP = 260 },
	{ Id = "W_Play20", Text = "Play 20 matches", Stat = "Play", Goal = 20, Coins = 450, XP = 240 },
	{ Id = "W_Dmg3000", Text = "Deal 3,000% damage", Stat = "Damage", Goal = 3000, Coins = 550, XP = 280 },
	{ Id = "W_Special40", Text = "Use your special 40 times", Stat = "Special", Goal = 40, Coins = 400, XP = 220 },
	{ Id = "W_Story3", Text = "Clear 3 story fights", Stat = "Story", Goal = 3, Coins = 500, XP = 260 },
}
Config.WeeklyCount = 3

-- Sounds ------------------------------------------------------------------------------------
-- Every hit plays the sound that matches what landed: a jab pops, a hook thuds, a kick smacks, a
-- hammer clangs, a zap crackles. Mostly Pro Sound Effects (licensed by Roblox for every game).
Config.Sounds = {
	Jab = { Id = 9113568548, Volume = 0.55, Pitch = 1.15 },
	Punch = { Id = 9113567601, Volume = 0.7, Pitch = 1 },
	HeavyPunch = { Id = 9113570289, Volume = 0.9, Pitch = 0.92 },
	Kick = { Id = 138488212707530, Volume = 0.75, Pitch = 1 },
	HeavyKick = { Id = 124633350149628, Volume = 0.9, Pitch = 1 },
	Palm = { Id = 9113566254, Volume = 0.7, Pitch = 1.2 },
	Chop = { Id = 9113568338, Volume = 0.65, Pitch = 1.3 },
	Headbutt = { Id = 9113569999, Volume = 0.85, Pitch = 0.8 },
	Slam = { Id = 9120396819, Volume = 1, Pitch = 0.9 },
	Metal = { Id = 9119072660, Volume = 0.7, Pitch = 1 },
	Zap = { Id = 9116279560, Volume = 0.6, Pitch = 1.1 },
	Thunder = { Id = 9116279560, Volume = 0.9, Pitch = 0.7 },
	Laser = { Id = 2789459063, Volume = 0.5, Pitch = 1.2 },
	Ice = { Id = 103299884118401, Volume = 0.7, Pitch = 1 },
	Fire = { Id = 138533090376585, Volume = 0.45, Pitch = 1.5 },
	Explosion = { Id = 138533090376585, Volume = 0.8, Pitch = 1 },
	Bat = { Id = 9113321672, Volume = 0.8, Pitch = 1 },
	Saber = { Id = 140228522212884, Volume = 0.6, Pitch = 1 },
	Whoosh = { Id = 9120972444, Volume = 0.35, Pitch = 1.25 },
	Swish = { Id = 5789211405, Volume = 0.35, Pitch = 1 },
}
-- Click-combo moves (each fighting style) and the sound their hit makes.
Config.ComboSound = {
	Jab = "Jab", Cross = "Punch", LeadHook = "Punch", RearHook = "HeavyPunch",
	Teep = "Kick", Roundhouse = "HeavyKick", SideKick = "Kick", BackKick = "HeavyKick",
	PalmStrike = "Palm", RisingPalm = "Palm",
	Haymaker = "HeavyPunch", HaymakerR = "HeavyPunch", Headbutt = "Headbutt", DoubleSmash = "Slam",
	Chop = "Chop", Stab = "Chop", Sweep = "Kick", FlyingKnee = "HeavyKick",
}

-- Music: tracks from Roblox's licensed music library (DistroKid official uploads), checked in Studio.
Config.Music = {
	Lobby = { 109790710345114, 131851738367101 }, -- "Glimmer", "Bed & Breakfast"
	Fight = { 136180892991491, 88966515047324, 72408687157503 }, -- "Persistant", "Urban Utopia", "Danger Common"
	LobbyVolume = 0.22,
	FightVolume = 0.28,
}

-- Weapons ----------------------------------------------------------------------------------------
-- Pick one up by walking over it (they drop onto the stage in Quick Match and Free-for-All, and sit
-- on the weapon rack in the lobby's training grounds). While you hold one, your Jab button uses the
-- weapon instead. Each has a few uses, then it breaks. Ranked never has weapons (fair 1v1s).
Config.Weapons = {
	Bat = {
		Name = "Baseball Bat",
		Icon = "🏏",
		Uses = 8,
		Anim = "WeaponSwing",
		Swing = "Whoosh",
		Move = { Name = "Home Run", Type = "Melee", Damage = 12, Base = 42, Growth = 0.92, Angle = 38, Range = 6, Radius = 4.6, Windup = 0.22, Cooldown = 0.75, Color = c(235, 205, 150), Sound = "Bat" },
	},
	BeamSword = {
		Name = "Beam Sword",
		Icon = "🗡️",
		Uses = 14,
		Anim = "WeaponSlash",
		Swing = "Saber",
		Move = { Name = "Beam Slash", Type = "Melee", Damage = 8, Base = 30, Growth = 0.7, Angle = 30, Range = 6.5, Radius = 4.2, Windup = 0.1, Cooldown = 0.35, Color = c(90, 220, 255), Sound = "Saber" },
	},
	Mallet = {
		Name = "Big Mallet",
		Icon = "🔨",
		Uses = 5,
		Anim = "Hammer",
		Swing = "Whoosh",
		Move = { Name = "Mallet Smash", Type = "Melee", Damage = 18, Base = 50, Growth = 1.0, Angle = 65, Range = 5, Radius = 6, Windup = 0.42, Cooldown = 1.0, Color = c(255, 130, 60), Sound = "Slam" },
	},
	RayGun = {
		Name = "Ray Gun",
		Icon = "🔫",
		Uses = 10,
		Anim = "Blaster",
		Move = { Name = "Ray Shot", Type = "Projectile", Damage = 5, Base = 16, Growth = 0.3, Angle = 15, Speed = 120, Radius = 1.6, Life = 0.8, Windup = 0.06, Cooldown = 0.4, Color = c(120, 255, 120), Sound = "Laser" },
	},
	Bomb = {
		Name = "Bomb",
		Icon = "💣",
		Uses = 1,
		Anim = "WeaponThrow",
		Swing = "Whoosh",
		Move = { Name = "Bomb Toss", Type = "Projectile", Damage = 16, Base = 56, Growth = 1.0, Angle = 55, Speed = 60, Radius = 3, Life = 1.2, Windup = 0.2, Cooldown = 0.5, Color = c(255, 140, 40), Sound = "Explosion" },
	},
}
Config.WeaponOrder = { "Bat", "BeamSword", "Mallet", "RayGun", "Bomb" }
Config.WeaponDrops = { Every = { 9, 15 }, MaxOnStage = 2 } -- seconds between drops, most at once

-- Arenas -----------------------------------------------------------------------------------
-- Soft platforms: you can jump up through them and hold S/down to drop through.
Config.Arenas = {
	Junkyard = {
		Name = "Junkyard Ring",
		Width = 72,
		Floor = c(120, 95, 70),
		FloorMaterial = "CorrodedMetal",
		Accent = c(255, 170, 40),
		Backdrop = c(70, 60, 55),
		Platforms = { { -20, 13, 16 }, { 20, 13, 16 }, { 0, 25, 14 } }, -- { x, height, width }
		Deco = "Junk",
	},
	Rooftop = {
		Name = "Neon Rooftop",
		Width = 66,
		Floor = c(45, 45, 65),
		FloorMaterial = "Concrete",
		Accent = c(255, 60, 200),
		Backdrop = c(25, 20, 50),
		Platforms = { { -18, 12, 14 }, { 18, 12, 14 } },
		Deco = "City",
	},
	Clocktower = {
		Name = "Cog Clocktower",
		Width = 60,
		Floor = c(140, 110, 60),
		FloorMaterial = "Wood",
		Accent = c(255, 220, 120),
		Backdrop = c(90, 70, 45),
		Platforms = { { -22, 11, 12 }, { 0, 19, 16 }, { 22, 11, 12 } },
		Deco = "Gears",
	},
	SkyDocks = {
		Name = "Sky Docks",
		Width = 80,
		Floor = c(160, 120, 80),
		FloorMaterial = "WoodPlanks",
		Accent = c(90, 200, 255),
		Backdrop = c(120, 190, 255),
		Platforms = { { -26, 14, 14 }, { 26, 14, 14 }, { 0, 24, 18 } },
		Deco = "Clouds",
	},
	ScrapAlley = {
		Name = "Scrap Alley",
		Width = 76,
		Floor = c(100, 90, 80),
		FloorMaterial = "Asphalt",
		Accent = c(255, 140, 40),
		Backdrop = c(60, 55, 60),
		Platforms = { { -22, 13, 16 }, { 22, 13, 16 } },
		Deco = "Junk",
	},
	FrozenFactory = {
		Name = "Frozen Factory",
		Width = 72,
		Floor = c(170, 220, 255),
		FloorMaterial = "Ice",
		Accent = c(120, 230, 255),
		Backdrop = c(60, 90, 140),
		Platforms = { { -20, 12, 14 }, { 20, 12, 14 }, { 0, 23, 14 } },
		Deco = "Ice",
	},
	MagmaMill = {
		Name = "Magma Mill",
		Width = 70,
		Floor = c(60, 40, 35),
		FloorMaterial = "Basalt",
		Accent = c(255, 90, 20),
		Backdrop = c(90, 30, 20),
		Platforms = { { -20, 13, 14 }, { 20, 13, 14 } },
		Deco = "Lava",
	},
	JunkTower = {
		Name = "Dr. Junk's Tower",
		Width = 84,
		Floor = c(70, 70, 90),
		FloorMaterial = "DiamondPlate",
		Accent = c(180, 80, 255),
		Backdrop = c(30, 20, 45),
		Platforms = { { -28, 14, 14 }, { 28, 14, 14 }, { 0, 26, 20 } },
		Deco = "Gears",
	},
}
-- Futuristic PvP locations (built by Future.luau). Keys are unchanged so matchmaking, the guided first fight
-- and saved stats keep working. Light = the mood each map sets on your screen.
Config.Arenas.CityRooftop = {
	Name = "Sky City",
	Width = 66,
	Floor = c(148, 156, 174),
	FloorMaterial = "Concrete",
	Accent = c(40, 170, 255),
	PlatformColor = c(196, 202, 216),
	PlatformMaterial = "Metal",
	Platforms = { { -18, 12, 14 }, { 18, 12, 14 } },
	Future = "SkyCity",
	Clean = true, -- clean art style (smooth matte, calm palette)
	Light = { ClockTime = 14.5, Brightness = 2.4, Ambient = c(110, 115, 130), Outdoor = c(140, 150, 170), Haze = c(170, 205, 245), Density = 0.15, Tint = c(250, 252, 255) },
}
Config.Arenas.Dojo = {
	Name = "Sunset Dojo",
	Width = 70,
	Floor = c(196, 160, 120),
	FloorMaterial = "WoodPlanks",
	Accent = c(255, 110, 150),
	PlatformColor = c(170, 120, 86),
	PlatformMaterial = "Metal",
	Platforms = { { -20, 12, 14 }, { 20, 12, 14 }, { 0, 23, 14 } },
	Future = "SunsetDojo",
	Clean = true, -- clean art style (smooth matte, calm palette, own accent colors)
	Light = { ClockTime = 17.3, Brightness = 2.8, Ambient = c(130, 112, 110), Outdoor = c(185, 155, 140), Haze = c(255, 196, 160), Density = 0.26, Tint = c(255, 242, 228) },
}
Config.Arenas.Harbor = {
	Name = "Orbital Station",
	Width = 78,
	Floor = c(190, 195, 205),
	FloorMaterial = "DiamondPlate",
	Accent = c(80, 200, 255),
	PlatformColor = c(170, 176, 188),
	PlatformMaterial = "Metal",
	Platforms = { { -24, 13, 14 }, { 24, 13, 14 }, { 0, 24, 16 } },
	Future = "Orbital",
	Clean = true, -- clean art style (smooth matte, calm palette, own accent colors)
	Light = { ClockTime = 0.5, Brightness = 2.4, Ambient = c(110, 115, 135), Outdoor = c(140, 150, 180), Haze = c(40, 60, 110), Density = 0.12, Tint = c(235, 242, 255) },
}
Config.Arenas.Warehouse = {
	Name = "Solar Core",
	Width = 68,
	Floor = c(146, 156, 162),
	FloorMaterial = "DiamondPlate",
	Accent = c(30, 210, 190),
	PlatformColor = c(196, 204, 210),
	PlatformMaterial = "Metal",
	Platforms = { { -20, 12, 14 }, { 20, 12, 14 } },
	Future = "SolarCore",
	Clean = true, -- clean art style (smooth matte, calm palette, own accent colors)
	Light = { ClockTime = 15, Brightness = 2.4, Ambient = c(110, 120, 120), Outdoor = c(145, 160, 160), Haze = c(180, 215, 230), Density = 0.15, Tint = c(248, 255, 253) },
}
Config.Arenas.Street = {
	Name = "Maglev Line",
	Width = 74,
	Floor = c(150, 154, 170),
	FloorMaterial = "Concrete",
	Accent = c(255, 140, 40),
	PlatformColor = c(198, 202, 214),
	PlatformMaterial = "Metal",
	Platforms = { { -22, 13, 14 }, { 22, 13, 14 } },
	Future = "Maglev",
	Clean = true, -- clean art style (smooth matte, calm palette, own accent colors)
	Light = { ClockTime = 16, Brightness = 2.5, Ambient = c(115, 112, 120), Outdoor = c(160, 152, 156), Haze = c(230, 205, 180), Density = 0.17, Tint = c(255, 250, 244) },
}
Config.Arenas.Canyon = {
	Name = "Sky Island",
	Width = 72,
	Floor = c(150, 150, 160),
	FloorMaterial = "Slate",
	Accent = c(70, 190, 255),
	PlatformColor = c(140, 140, 150),
	PlatformMaterial = "Slate",
	Platforms = { { -20, 13, 14 }, { 20, 13, 14 }, { 0, 25, 14 } },
	Future = "SkyIsland",
	Clean = true, -- clean art style (smooth matte, calm palette, own accent colors)
	Light = { ClockTime = 13, Brightness = 3, Ambient = c(130, 140, 160), Outdoor = c(170, 190, 220), Haze = c(200, 225, 255), Density = 0.28, Tint = c(245, 250, 255) },
}
Config.PvPArenas = { "CityRooftop", "Dojo", "Harbor", "Warehouse", "Street", "Canyon" }

-- Story mode: The Scrapyard Saga ------------------------------------------------------------
Config.Speakers = {
	Bolt = { Name = "Professor Bolt", Icon = "🤖", Color = c(255, 210, 60) },
	Junk = { Name = "Dr. Junk", Icon = "😈", Color = c(180, 80, 255) },
	Clank = { Name = "Clank the Crusher", Icon = "🔨", Color = c(150, 150, 170) },
	Frostbyte = { Name = "Frostbyte", Icon = "❄️", Color = c(120, 230, 255) },
	Blaze = { Name = "Blaze Jaw", Icon = "🐲", Color = c(255, 110, 30) },
	Gale = { Name = "Captain Gale", Icon = "🏴‍☠️", Color = c(90, 200, 255) },
	Mega = { Name = "MEGA JUNK", Icon = "👾", Color = c(255, 60, 90) },
	Sprocket = { Name = "Sensei Sprocket", Icon = "🥋", Color = c(255, 130, 170) },
	Orbit = { Name = "Commander Orbit", Icon = "🛰️", Color = c(150, 160, 255) },
	Titan = { Name = "JUNK TITAN", Icon = "🦾", Color = c(255, 200, 60) },
	You = { Name = "You", Icon = "😎", Color = c(90, 255, 140) },
}

local function minion(name, loadout, color)
	return { Name = name, Loadout = loadout, Color = color, Scale = 0.95, Weight = 1.25, Stocks = 1, Speed = 0.8, Skill = 0.35 }
end

Config.Chapters = {
	{
		Name = "Scrap Alley",
		Arena = "ScrapAlley",
		Boss = "Clank the Crusher",
		Reward = "Hammer",
		Coins = 300,
		XP = 150,
		Intro = {
			{ "Bolt", "Mixer! Wake up! Dr. Junk just stole every spare part in Mix City!" },
			{ "Bolt", "Your fighter is basic right now. But in this city, parts make the champion." },
			{ "Junk", "Ha ha ha! With every part in my tower, I'll build the ULTIMATE fighter!" },
			{ "Junk", "Junk Bots! Scrap that rookie!" },
			{ "Bolt", "Click to jab, E for a heavy hit, Q for your special. Knock them off the stage!" },
		},
		Waves = {
			{ minion("Junk Bot", { Head = "Bolt", Arms = "Gloves", Legs = "Sneakers" }, c(150, 120, 90)), minion("Junk Bot", { Head = "Bolt", Arms = "Gloves", Legs = "Sneakers" }, c(150, 120, 90)) },
		},
		BossIntro = {
			{ "Clank", "CLANK SMASH! You want my Hammer Arms? Come and take them!" },
			{ "Bolt", "He's heavy, so it takes more damage to launch him. Keep hitting!" },
		},
		BossDef = { Kit = "Tank", Style = "Brawler", Name = "Clank the Crusher", Loadout = { Head = "Bolt", Arms = "Hammer", Legs = "Treads" }, Color = c(130, 130, 150), Scale = 1.8, Weight = 0.8, Stocks = 2, Speed = 0.9, Skill = 0.55, Boss = true },
		Outro = {
			{ "Clank", "Clank... tired. Take the hammers..." },
			{ "Bolt", "The Hammer Arms are yours! Equip them in the Build menu and try a Ground Pound." },
			{ "Junk", "A lucky punch! The Frozen Factory will put you on ice, rookie!" },
		},
	},
	{
		Name = "Frozen Factory",
		Arena = "FrozenFactory",
		Boss = "Frostbyte",
		Reward = "Frost",
		Coins = 450,
		XP = 170,
		Intro = {
			{ "Bolt", "Brrr. The Frozen Factory. Careful, the floor is slippery!" },
			{ "Junk", "My Frost Bots never melt. Get them!" },
		},
		Waves = {
			{ minion("Frost Bot", { Head = "Frost", Arms = "Gloves", Legs = "Sneakers" }, c(150, 210, 240)), minion("Frost Bot", { Head = "Blaster", Arms = "Spring", Legs = "Sneakers" }, c(150, 210, 240)) },
			{ minion("Frost Bot", { Head = "Frost", Arms = "Drill", Legs = "Wheels" }, c(150, 210, 240)), minion("Frost Bot", { Head = "Bolt", Arms = "Gloves", Legs = "Wheels" }, c(150, 210, 240)) },
		},
		BossIntro = {
			{ "Frostbyte", "Ssssso cold... ssso lonely... Stay here and FREEZE with me!" },
			{ "Bolt", "Her Freeze Ray stops you in place. Dodge with F!" },
		},
		BossDef = { Kit = "Speedster", Style = "KungFu", Name = "Frostbyte", Loadout = { Head = "Frost", Arms = "Spring", Legs = "SpringLegs" }, Color = c(140, 220, 255), Scale = 1.6, Weight = 0.9, Stocks = 2, Speed = 1.0, Skill = 0.6, Boss = true },
		Outro = {
			{ "Frostbyte", "Warm... for the first time... Take my Frost Head. Freeze him for me." },
			{ "Bolt", "Frost Head unlocked! Freeze someone, then smack them with a heavy." },
			{ "Junk", "Grr! Blaze Jaw will melt you in the Magma Mill!" },
		},
	},
	{
		Name = "Magma Mill",
		Arena = "MagmaMill",
		Boss = "Blaze Jaw",
		Reward = "RocketBoots",
		Coins = 600,
		XP = 190,
		Intro = {
			{ "Bolt", "The Magma Mill. Don't fall in. Seriously, don't." },
			{ "You", "Good tip, Professor." },
			{ "Junk", "Fire Bots, roast this pest!" },
		},
		Waves = {
			{ minion("Fire Bot", { Head = "Dragon", Arms = "Gloves", Legs = "Sneakers" }, c(220, 100, 60)), minion("Fire Bot", { Head = "Blaster", Arms = "Drill", Legs = "Sneakers" }, c(220, 100, 60)) },
			{ minion("Fire Bot", { Head = "Dragon", Arms = "Hammer", Legs = "Treads" }, c(220, 100, 60)), minion("Fire Bot", { Head = "Bolt", Arms = "Spring", Legs = "Wheels" }, c(220, 100, 60)), minion("Fire Bot", { Head = "Blaster", Arms = "Gloves", Legs = "Sneakers" }, c(220, 100, 60)) },
		},
		BossIntro = {
			{ "Blaze", "ROOOAR! My Rocket Boots let me fly over the lava. Can you?" },
		},
		BossDef = { Kit = "Brawler", Style = "Kickboxer", Name = "Blaze Jaw", Loadout = { Head = "Dragon", Arms = "Drill", Legs = "RocketBoots" }, Color = c(255, 100, 40), Scale = 1.9, Weight = 0.85, Stocks = 2, Speed = 1.05, Skill = 0.65, Boss = true },
		Outro = {
			{ "Blaze", "Fine, FINE! The boots are yours. Don't burn your toes." },
			{ "Bolt", "Rocket Boots! Your air jumps now dash wherever you point." },
			{ "Junk", "Enough! Captain Gale guards the Sky Docks. Nobody beats the Captain!" },
		},
	},
	{
		Name = "Sky Docks",
		Arena = "SkyDocks",
		Boss = "Captain Gale",
		Reward = "Cloud",
		Coins = 750,
		XP = 210,
		Intro = {
			{ "Bolt", "The Sky Docks! Dr. Junk's tower is just above the clouds." },
			{ "Junk", "Sky Pirates! Throw this landlubber overboard!" },
		},
		Waves = {
			{ minion("Sky Pirate", { Head = "Blaster", Arms = "Claw", Legs = "SpringLegs" }, c(100, 170, 220)), minion("Sky Pirate", { Head = "Magnet", Arms = "Gloves", Legs = "Sneakers" }, c(100, 170, 220)) },
			{ minion("Sky Pirate", { Head = "Bolt", Arms = "Spring", Legs = "RocketBoots" }, c(100, 170, 220)), minion("Sky Pirate", { Head = "Blaster", Arms = "Drill", Legs = "SpringLegs" }, c(100, 170, 220)), minion("Sky Pirate", { Head = "Magnet", Arms = "Claw", Legs = "Sneakers" }, c(100, 170, 220)) },
		},
		BossIntro = {
			{ "Gale", "Yarr! I float like a cloud and hit like a storm. Ye'll never knock me down!" },
			{ "Bolt", "She floats a long time. Launch her hard, toward the sides!" },
		},
		BossDef = { Kit = "Scout", Style = "Ninja", Name = "Captain Gale", Loadout = { Head = "Magnet", Arms = "Claw", Legs = "Cloud" }, Color = c(90, 190, 255), Scale = 1.7, Weight = 0.9, Stocks = 3, Speed = 1.05, Skill = 0.7, Boss = true },
		Outro = {
			{ "Gale", "Ye fight like a true sky pirate. Take me Cloud Legs, matey." },
			{ "Bolt", "Cloud Legs! Hold jump to float. Now, to the tower!" },
			{ "Junk", "Come up, then. MEGA JUNK is finished. And it has ALL the parts." },
		},
	},
	{
		Name = "Dr. Junk's Tower",
		Arena = "JunkTower",
		Boss = "MEGA JUNK",
		Reward = "Thunder",
		Title = "Saga Hero",
		Coins = 1000,
		XP = 300,
		Intro = {
			{ "Junk", "Welcome to the top, rookie. Meet my bodyguards." },
			{ "Bolt", "This is it, Mixer. Everything we've learned. Mix it up!" },
		},
		Waves = {
			{ minion("Guard Bot", { Head = "Frost", Arms = "Hammer", Legs = "Treads" }, c(120, 90, 160)), minion("Guard Bot", { Head = "Dragon", Arms = "Spring", Legs = "SpringLegs" }, c(120, 90, 160)), minion("Guard Bot", { Head = "Blaster", Arms = "Drill", Legs = "Wheels" }, c(120, 90, 160)) },
		},
		BossIntro = {
			{ "Junk", "Behold! MEGA JUNK! Every stolen part, in one fighter!" },
			{ "Mega", "SYSTEMS ONLINE. TARGET: MIXER. INITIATING SMASH." },
			{ "Bolt", "It's huge and heavy. Freeze it, pull it, pound it. Use everything!" },
		},
		BossDef = { Kit = "Tank", Style = "Boxer", Name = "MEGA JUNK", Loadout = { Head = "Thunder", Arms = "Rocket", Legs = "Treads" }, Color = c(255, 70, 100), Scale = 2.3, Weight = 0.7, Stocks = 3, Speed = 1.0, Skill = 0.8, Boss = true },
		Outro = {
			{ "Mega", "SYSTEM... FAILURE... *clunk*" },
			{ "Junk", "No! I had every part! How did you beat me with those leftovers?" },
			{ "Bolt", "Because it was never about having the most parts, Doctor. It's how you MIX them." },
			{ "Junk", "...Hmph. Fine. Take the Thunder King Head. And give me back my screwdriver." },
			{ "Bolt", "You did it, Mixer! You're a Saga Hero! Now go show the arenas what you can do." },
		},
	},
	-- ACT 2: Dr. Junk escapes with his screwdriver and builds a new army. Same rules: beat each boss for its part.
	{
		Name = "Act 2: Sunset Dojo",
		Arena = "Dojo",
		Boss = "Sensei Sprocket",
		Reward = "Claw",
		Coins = 1100,
		XP = 320,
		Intro = {
			{ "Bolt", "Mixer! Dr. Junk ran off with his screwdriver. He's building something new!" },
			{ "Junk", "You beat MEGA JUNK with leftovers? Then I'll steal your MOVES instead!" },
			{ "Junk", "Dojo Bots! Copy that rookie's every punch!" },
			{ "Bolt", "They block a lot. Use a heavy hit or a grab to break through!" },
		},
		Waves = {
			{ minion("Dojo Bot", { Head = "Bolt", Arms = "Spring", Legs = "SpringLegs" }, c(230, 150, 170)), minion("Dojo Bot", { Head = "Magnet", Arms = "Gloves", Legs = "Sneakers" }, c(230, 150, 170)) },
			{ minion("Dojo Bot", { Head = "Blaster", Arms = "Drill", Legs = "SpringLegs" }, c(230, 150, 170)), minion("Dojo Bot", { Head = "Frost", Arms = "Spring", Legs = "Wheels" }, c(230, 150, 170)), minion("Dojo Bot", { Head = "Bolt", Arms = "Claw", Legs = "Sneakers" }, c(230, 150, 170)) },
		},
		BossIntro = {
			{ "Sprocket", "I am Sensei Sprocket. My Crab Claws have never lost a grip." },
			{ "Bolt", "She's fast. Dodge, then hit back while she recovers!" },
		},
		BossDef = { Kit = "Speedster", Style = "KungFu", Name = "Sensei Sprocket", Loadout = { Head = "Magnet", Arms = "Claw", Legs = "SpringLegs" }, Color = c(255, 130, 170), Scale = 1.7, Weight = 0.95, Stocks = 3, Speed = 1.1, Skill = 0.75, Boss = true },
		Outro = {
			{ "Sprocket", "A true student of the mix. The Crab Claws are yours." },
			{ "Bolt", "Crab Claws! Grab them and throw them off the edge." },
			{ "Junk", "Grr! Commander Orbit will launch you into SPACE!" },
		},
	},
	{
		Name = "Act 2: Orbital Station",
		Arena = "Harbor",
		Boss = "Commander Orbit",
		Reward = "Dragon",
		Coins = 1250,
		XP = 340,
		Intro = {
			{ "Bolt", "An orbital station, high above Mix City! Watch the edges, it's a long way down." },
			{ "Junk", "Space Bots! Send this pest back down to Mix City!" },
		},
		Waves = {
			{ minion("Space Bot", { Head = "Blaster", Arms = "Rocket", Legs = "Cloud" }, c(160, 170, 230)), minion("Space Bot", { Head = "Magnet", Arms = "Drill", Legs = "SpringLegs" }, c(160, 170, 230)) },
			{ minion("Space Bot", { Head = "Frost", Arms = "Hammer", Legs = "Wheels" }, c(160, 170, 230)), minion("Space Bot", { Head = "Bolt", Arms = "Rocket", Legs = "Cloud" }, c(160, 170, 230)), minion("Space Bot", { Head = "Blaster", Arms = "Claw", Legs = "Treads" }, c(160, 170, 230)) },
		},
		BossIntro = {
			{ "Orbit", "Commander Orbit, reporting. My Dragon Head breathes fire in zero-G." },
			{ "Bolt", "Stay away from his fire breath. Hit him from above!" },
		},
		BossDef = { Kit = "Tank", Style = "Kickboxer", Name = "Commander Orbit", Loadout = { Head = "Dragon", Arms = "Rocket", Legs = "Cloud" }, Color = c(150, 160, 255), Scale = 2.0, Weight = 0.8, Stocks = 3, Speed = 1.05, Skill = 0.8, Boss = true },
		Outro = {
			{ "Orbit", "Mission... failed. Take the Dragon Head, rookie." },
			{ "Bolt", "The Dragon Head! Now find Dr. Junk before he finishes his new giant!" },
			{ "Junk", "Too late! JUNK TITAN is ready on Sky Island. Come and see!" },
		},
	},
	{
		Name = "Act 2: Sky Island",
		Arena = "Canyon",
		Boss = "JUNK TITAN",
		Reward = "Rocket",
		Title = "Legend of Mix City",
		Coins = 1600,
		XP = 400,
		Intro = {
			{ "Bolt", "Sky Island. This is Dr. Junk's last stand. Everything you have, Mixer!" },
			{ "Junk", "Elite Bots! Wear the rookie down before my TITAN wakes up!" },
		},
		Waves = {
			{ minion("Elite Bot", { Head = "Dragon", Arms = "Hammer", Legs = "RocketBoots" }, c(200, 160, 60)), minion("Elite Bot", { Head = "Frost", Arms = "Claw", Legs = "Cloud" }, c(200, 160, 60)) },
			{ minion("Elite Bot", { Head = "Thunder", Arms = "Drill", Legs = "Treads" }, c(200, 160, 60)), minion("Elite Bot", { Head = "Magnet", Arms = "Rocket", Legs = "SpringLegs" }, c(200, 160, 60)), minion("Elite Bot", { Head = "Dragon", Arms = "Spring", Legs = "Wheels" }, c(200, 160, 60)) },
		},
		BossIntro = {
			{ "Junk", "Behold JUNK TITAN! Bigger than MEGA JUNK, with Rocket Fists!" },
			{ "Titan", "TITAN ONLINE. ROCKET FISTS: READY." },
			{ "Bolt", "It's slow but it hits hard. Dodge the fists, then launch it!" },
		},
		BossDef = { Kit = "Tank", Style = "Brawler", Name = "JUNK TITAN", Loadout = { Head = "Thunder", Arms = "Rocket", Legs = "RocketBoots" }, Color = c(255, 200, 60), Scale = 2.4, Weight = 0.65, Stocks = 3, Speed = 1.0, Skill = 0.85, Boss = true },
		Outro = {
			{ "Titan", "TITAN... POWERING... DOWN..." },
			{ "Junk", "Again?! Okay, okay. Maybe I should just enter the arenas like everyone else." },
			{ "Bolt", "Rocket Fists are yours! You're the Legend of Mix City now!" },
			{ "Junk", "See you in Ranked, rookie. I'll be practicing." },
		},
	},
}
Config.StoryReplayCoins = 100
Config.StoryReplayXP = 50
Config.ReviveWindow = 30 -- safety net only: the Second Wind pop-up shows no timer and "No thanks" ends it at once
Config.ReviveBuyWindow = 120 -- once the player taps Buy (or Roblox confirms the purchase), wait this long for the receipt

-- Bots for matchmaking fill
Config.BotNames = { "Bot Sparky", "Bot Gizmo", "Bot Rusty", "Bot Nova", "Bot Pixel", "Bot Turbo", "Bot Widget", "Bot Zappy" }

-- Monetization -----------------------------------------------------------------------------
-- Create these on the Creator Dashboard, then paste the Ids here. Id = 0 hides the offer.
-- Kid-friendly prices (Dec 2026). Price here = the price to set on the Creator Dashboard; in game,
-- Shared/Prices always shows the real live Roblox price, so a label can never be wrong.
Config.GamePasses = {
	VIP = { Id = 2104966933, Name = "VIP", Price = 99, Icon = "👑", Desc = "+50% coins and Star XP forever, a gold name, and the Royal paint." },
	StarBoost = { Id = 2108272370, Name = "Star Boost", Price = 75, Icon = "🌟", Desc = "2x Star XP forever, so you climb the Star Road twice as fast." },
}

Config.Products = {
	-- Also the reward for the optional "watch a short ad" button (Roblox requires the reward to be a
	-- product you could also buy). Small on purpose so ads never flood the coin economy.
	CoinsXS = { Id = 3738276005, Name = "Handful of Coins", Price = 15, Icon = "💰", Coins = 150, Desc = "150 coins." },
	CoinsS = { Id = 3738276170, Name = "Pile of Coins", Price = 49, Icon = "💰", Coins = 600, Desc = "600 coins." },
	CoinsM = { Id = 3738276338, Name = "Sack of Coins", Price = 89, Icon = "💰", Coins = 1800, Desc = "1,800 coins." },
	CoinsL = { Id = 3738276467, Name = "Vault of Coins", Price = 199, Icon = "🏦", Coins = 5500, Desc = "5,500 coins." },
	Starter = {
		Id = 3738276571,
		Name = "Starter Bundle",
		Price = 49,
		Icon = "🎁",
		Coins = 1000,
		Parts = { "Blaster", "Wheels" },
		Paint = "Chrome",
		OneTime = true,
		Desc = "Blaster Head + Turbo Wheels + Chrome paint + 1,000 coins. One per account.",
	},
	SecondWind = { Id = 3738276742, Name = "Second Wind", Price = 15, Icon = "💨", Revive = 1, Desc = "Refills your 3 lives in a story fight. If you're not in one, it's saved for next time." },
	PaintGold = { Id = 3738276900, Name = "24K Gold Paint", Price = 49, Icon = "✨", Paint = "Gold", Desc = "Makes all your parts shiny gold." },
	PaintGalaxy = { Id = 3738277024, Name = "Galaxy Paint", Price = 49, Icon = "🌌", Paint = "Galaxy", Desc = "Glowing purple galaxy parts." },
	PaintRainbow = { Id = 3738277133, Name = "Rainbow Paint", Price = 59, Icon = "🌈", Paint = "Rainbow", Desc = "Your parts cycle through every color." },
}
-- Ads: billboards in the lobby and arenas, plus an opt-in rewarded video in the Shop.
Config.Ads = {
	RewardProduct = "CoinsXS", -- what "watch a short ad" gives (a normal product, see above)
	-- Shown on ad billboards to players Roblox doesn't show ads to (kids under 13, some countries).
	Posters = {
		"Try the BEAM SWORD on the weapon rack!",
		"Fill your orange bar, then press SUPER!",
		"Don't spam! Your green bar is your energy.",
		"New daily quests every day!",
		"Walk the free Star Road for prizes!",
	},
}
Config.ShopOrder = { "Starter", "CoinsXS", "CoinsS", "CoinsM", "CoinsL", "PaintGold", "PaintGalaxy", "PaintRainbow", "SecondWind" }

return Config

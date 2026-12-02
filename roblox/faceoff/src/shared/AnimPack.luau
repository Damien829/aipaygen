--[[
	SMASH Animation Pack.

	Every animation is a list of keyframes, the same data an animation made in Roblox's
	Animation Editor holds: a time, a pose for each joint, and an easing curve into that pose.

	Joint directions (R15 rig, character faces -Z), checked in Studio:
	  shoulder / hip  +X = limb swings forward and up
	  elbow           +X = forearm bends up
	  knee            -X = bends (shin goes back)
	  waist / root    +Y = turns so the RIGHT shoulder comes forward
	  waist           -X = leans forward
	  shoulder +Z (right) / -Z (left) = arm out to the side

	Rules from fighting-game animation guides:
	  * jabs snap out with no wind-up and barely disturb the stance
	  * power shots load first (hips turn away), then the hips drive INTO the punch, weight goes
	    onto the front foot and the rear heel lifts
	  * strikes ease out fast (explosive start), retract with a little overshoot, then settle
	  * hips turn the body while the legs counter-turn so the feet stay planted
	  * knees stay soft; no popping up and down
]]

local Pack = {}

local function A(x, y, z)
	return CFrame.Angles(math.rad(x or 0), math.rad(y or 0), math.rad(z or 0))
end
local function P(x, y, z)
	return CFrame.new(x or 0, y or 0, z or 0)
end
Pack.A = A
Pack.P = P

-- Joint short names -> { body part, joint } (R15)
Pack.Joints = {
	RS = { "RightUpperArm", "RightShoulder" },
	LS = { "LeftUpperArm", "LeftShoulder" },
	RE = { "RightLowerArm", "RightElbow" },
	LE = { "LeftLowerArm", "LeftElbow" },
	W = { "UpperTorso", "Waist" },
	N = { "Head", "Neck" },
	RH = { "RightUpperLeg", "RightHip" },
	LH = { "LeftUpperLeg", "LeftHip" },
	RK = { "RightLowerLeg", "RightKnee" },
	LK = { "LeftLowerLeg", "LeftKnee" },
	Root = { "LowerTorso", "Root" },
}
Pack.Upper = { RS = true, LS = true, RE = true, LE = true, W = true, N = true }

-- Overlapping action: these joints trail their parent by a few hundredths of a second,
-- so a punch whips (shoulder leads, forearm follows) and the head settles after the body.
Pack.Lag = { RE = 0.028, LE = 0.028, N = 0.04, RK = 0.02, LK = 0.02 }

-- Hip turn with planted feet: turn the root, counter-turn both hips.
local function pose(hipYaw, joints)
	joints = joints or {}
	local root = A(0, hipYaw)
	if joints.Shift then
		root = root * joints.Shift
		joints.Shift = nil
	end
	joints.Root = root
	joints.RH = (joints.RH or A(14)) * A(0, -hipYaw)
	joints.LH = (joints.LH or A(18)) * A(0, -hipYaw)
	return joints
end
Pack.pose = pose

local function merge(a, b)
	local out = table.clone(a)
	for k, v in b do
		out[k] = v
	end
	return out
end

-- BASE LAYERS -------------------------------------------------------------------------------------
-- The guard: orthodox stance (left side forward), lead fist out, rear fist by the chin.
Pack.Guard = pose(-16, {
	LS = A(62, 0, 10),
	LE = A(96),
	RS = A(46, 0, -14),
	RE = A(114),
	W = A(-6, -6),
	N = A(4, 20),
	RK = A(-24),
	LK = A(-18),
	Shift = P(0, -0.12, 0),
})

-- In the air: knees tucked, guard loosened.
Pack.Air = pose(-8, {
	LS = A(50, 0, 25),
	LE = A(80),
	RS = A(40, 0, -25),
	RE = A(95),
	W = A(-10, -4),
	N = A(-4, 12),
	RH = A(42),
	RK = A(-70),
	LH = A(22),
	LK = A(-38),
})

-- Launched: arms and legs thrown out.
Pack.Tumble = pose(0, {
	LS = A(40, 0, -95),
	LE = A(30),
	RS = A(60, 0, 100),
	RE = A(40),
	W = A(25, 0, 10),
	N = A(30),
	RH = A(-30, 0, 20),
	RK = A(-40),
	LH = A(50, 0, -15),
	LK = A(-70),
})

-- KEYFRAMED ANIMATIONS ------------------------------------------------------------------------------
-- { time, pose, easing } where easing = { Enum.EasingStyle, Enum.EasingDirection } into that pose.
-- A pose lists only the joints that leave the guard.
local Out = { Enum.EasingStyle.Quart, Enum.EasingDirection.Out } -- explosive strike
local Snap = { Enum.EasingStyle.Quint, Enum.EasingDirection.Out } -- fastest strike
local Back = { Enum.EasingStyle.Back, Enum.EasingDirection.Out } -- overshoot then settle
local Smooth = { Enum.EasingStyle.Sine, Enum.EasingDirection.InOut } -- loads and returns
local Load = { Enum.EasingStyle.Quad, Enum.EasingDirection.InOut }

-- Strike poses (reused by several moves)
local JAB = pose(-28, { LS = A(91, 0, 2), LE = A(0), RS = A(48, 0, -14), RE = A(116), W = A(-8, -10), N = A(4, 32), RK = A(-24), LK = A(-15), Shift = P(0, -0.13, -0.08) })
local JAB_BACK = pose(-14, { LS = A(54, 0, 12), LE = A(104) })
local CROSS_LOAD = pose(-24, { W = A(-4, -12), RS = A(42, 0, -16), RE = A(120), Shift = P(0, -0.16, 0.06) })
local CROSS = pose(38, { RS = A(92, 0, -5), RE = A(0), LS = A(58, 0, 16), LE = A(112), W = A(-14, 18), N = A(4, -28), RH = A(-6), RK = A(-40), LH = A(26), LK = A(-20), Shift = P(0, -0.18, -0.4) })
local LHOOK_LOAD = pose(-30, { LS = A(60, 0, -30), LE = A(95), W = A(-6, -14), Shift = P(0, -0.18, 0) })
local LHOOK = pose(26, { LS = A(84, 0, -78), LE = A(92), RS = A(50, 0, -12), RE = A(118), W = A(-10, 20), N = A(4, -10), LK = A(-28), Shift = P(0, -0.18, -0.12) })
local RHOOK_LOAD = pose(-34, { RS = A(58, 0, 30), RE = A(95), W = A(-6, -18), RK = A(-36), Shift = P(0, -0.18, 0.05) })
local RHOOK = pose(48, { RS = A(84, 0, 80), RE = A(92), LS = A(56, 0, 14), LE = A(112), W = A(-12, 26), N = A(4, -30), RH = A(-4), RK = A(-42), LH = A(24), LK = A(-20), Shift = P(0, -0.2, -0.26) })
local UPPER_LOAD = pose(-18, { RS = A(18, 0, -8), RE = A(104), W = A(-14, -10), N = A(-8, 18), RH = A(42), RK = A(-62), LH = A(40), LK = A(-56), Shift = P(0, -0.42, 0.05) })
local UPPER = pose(26, { RS = A(128, 0, -12), RE = A(92), LS = A(52, 0, 18), LE = A(110), W = A(10, 16), N = A(14, -18), RH = A(4), RK = A(-10), LH = A(10), LK = A(-12), Shift = P(0, 0.02, -0.15) })

-- EMOTES (lobby only). Full-body poses from a natural standing pose: every joint is listed, so the
-- fighting guard never shows through. Our own moves, made for SMASH.
local STAND = { RS = A(), LS = A(), RE = A(), LE = A(), W = A(), N = A(), RH = A(), LH = A(), RK = A(), LK = A(), Root = A() }
local function E(joints)
	return merge(STAND, joints)
end
local WAVE_HI = E({ RS = A(0, 0, 165), RE = A(10), N = A(0, -8) })
local WAVE_LO = E({ RS = A(0, 0, 135), RE = A(45), N = A(0, -8) })
local CROUCH = E({ RH = A(32), RK = A(-55), LH = A(32), LK = A(-55), RS = A(20, 0, 30), LS = A(20, 0, -30), Root = P(0, -0.45, 0) })
local CHEER_UP = E({ RS = A(0, 0, 170), LS = A(0, 0, -170), RE = A(15), LE = A(15), N = A(18), W = A(8), Root = P(0, 0.5, 0) })
local GROOVE_A = E({ Root = P(0.35, -0.15, 0) * A(0, 15, 0), RS = A(70, 0, 30), RE = A(90), LS = A(20, 0, -20), LE = A(40), W = A(0, -10, 8), N = A(0, 10, -6), RH = A(10), LH = A(25), LK = A(-35) })
local GROOVE_B = E({ Root = P(-0.35, -0.15, 0) * A(0, -15, 0), LS = A(70, 0, -30), LE = A(90), RS = A(20, 0, 20), RE = A(40), W = A(0, 10, -8), N = A(0, -10, 6), LH = A(10), RH = A(25), RK = A(-35) })
local FLEX = E({ RS = A(90, 0, 60), RE = A(115), LS = A(90, 0, -60), LE = A(115), W = A(10), N = A(10), RH = A(6, 0, 8), LH = A(6, 0, -8), Root = P(0, -0.1, 0) })
local BOW = E({ W = A(-55), N = A(-15), RS = A(40, 0, -30), RE = A(110), LS = A(-8, 0, -6), RH = A(8), LH = A(8) })
local SPIN_ARMS = { RS = A(0, 0, 80), LS = A(0, 0, -80), N = A(10) }

Pack.Anims = {
	-- Basic attacks (click): the jab and cross alternate.
	-- Emotes
	EmoteWave = {
		{ 0.0, STAND },
		{ 0.22, WAVE_HI, Back },
		{ 0.45, WAVE_LO, Smooth },
		{ 0.68, WAVE_HI, Smooth },
		{ 0.91, WAVE_LO, Smooth },
		{ 1.14, WAVE_HI, Smooth },
		{ 1.5, STAND, Smooth },
	},
	EmoteCheer = {
		{ 0.0, STAND },
		{ 0.18, CROUCH, Load },
		{ 0.36, CHEER_UP, Out },
		{ 0.62, merge(CROUCH, { RS = A(0, 0, 165), LS = A(0, 0, -165) }), Load },
		{ 0.82, CHEER_UP, Out },
		{ 1.25, STAND, Smooth },
	},
	EmoteDance = {
		{ 0.0, STAND },
		{ 0.22, GROOVE_A, Smooth },
		{ 0.44, GROOVE_B, Smooth },
		{ 0.66, GROOVE_A, Smooth },
		{ 0.88, GROOVE_B, Smooth },
		{ 1.1, merge(GROOVE_A, { RS = A(0, 0, 160), RE = A(20) }), Smooth },
		{ 1.32, merge(GROOVE_B, { LS = A(0, 0, -160), LE = A(20) }), Smooth },
		{ 1.54, GROOVE_A, Smooth },
		{ 1.76, GROOVE_B, Smooth },
		{ 2.0, CHEER_UP, Back },
		{ 2.4, STAND, Smooth },
	},
	EmoteFlex = {
		{ 0.0, STAND },
		{ 0.25, FLEX, Back },
		{ 0.6, merge(FLEX, { W = A(14, 12), N = A(10, -15) }), Smooth },
		{ 0.95, merge(FLEX, { W = A(14, -12), N = A(10, 15) }), Smooth },
		{ 1.25, FLEX, Smooth },
		{ 1.6, STAND, Smooth },
	},
	EmoteBow = {
		{ 0.0, STAND },
		{ 0.4, BOW, Smooth },
		{ 0.95, BOW },
		{ 1.35, STAND, Smooth },
	},
	EmoteSpin = {
		{ 0.0, STAND },
		{ 0.2, merge(E(SPIN_ARMS), { Root = A(0, 120) }), Smooth },
		{ 0.4, merge(E(SPIN_ARMS), { Root = A(0, 240) }) },
		{ 0.6, merge(E(SPIN_ARMS), { Root = A(0, 0) }) },
		{ 0.75, merge(CHEER_UP, { Root = P(0, 0.2, 0) }), Back },
		{ 1.15, STAND, Smooth },
	},

	Jab = {
		{ 0.0, {} },
		{ 0.045, JAB, Snap },
		{ 0.1, merge(JAB, { LS = A(93, 0, 1) }) },
		{ 0.17, JAB_BACK, Load },
		{ 0.27, {}, Smooth },
	},
	Cross = {
		{ 0.0, {} },
		{ 0.06, CROSS_LOAD, Load },
		{ 0.13, CROSS, Out },
		{ 0.2, merge(CROSS, { RS = A(94, 0, -5) }) },
		{ 0.3, pose(-20, { RS = A(40, 0, -18), RE = A(118), W = A(-4, -10) }), Load },
		{ 0.42, {}, Smooth },
	},

	-- (Kung Fu and Ninja kicks above are authored ON TOP of their style crouch, which Animate adds.)
	LeadHook = {
		{ 0.0, {} },
		{ 0.07, LHOOK_LOAD, Load },
		{ 0.15, LHOOK, Out },
		{ 0.22, merge(LHOOK, { LS = A(84, 0, -82) }) },
		{ 0.33, pose(-20, { LS = A(58, 0, 14), LE = A(100) }), Back },
		{ 0.44, {}, Smooth },
	},
	RearHook = {
		{ 0.0, {} },
		{ 0.08, RHOOK_LOAD, Load },
		{ 0.17, RHOOK, Out },
		{ 0.24, merge(RHOOK, { RS = A(84, 0, 84) }) },
		{ 0.36, pose(-22, { RS = A(42, 0, -16), RE = A(118) }), Back },
		{ 0.48, {}, Smooth },
	},

	-- ARMS (heavy attacks, E)
	Gloves = { -- Big Punch: an overhand haymaker
		{ 0.0, {} },
		{ 0.12, pose(-26, { RS = A(30, 0, 30), RE = A(110), W = A(0, -16), N = A(0, 26), Shift = P(0, -0.15, 0.12) }), Load },
		{ 0.22, pose(-36, { RS = A(70, 0, 50), RE = A(100), LS = A(60, 0, 15), LE = A(95), W = A(6, -24), N = A(2, 30), RK = A(-42), LK = A(-30), Shift = P(0, -0.22, 0.22) }), Smooth },
		{ 0.31, pose(42, { RS = A(100, 0, -14), RE = A(4), LS = A(42, 0, 26), LE = A(112), W = A(-18, 24), N = A(8, -32), RH = A(-12), LH = A(34), RK = A(-14), LK = A(-32), Shift = P(0, -0.2, -0.55) }), Out },
		{ 0.46, pose(42, { RS = A(96, 0, -12), RE = A(2), LS = A(42, 0, 26), LE = A(112), W = A(-16, 22), N = A(8, -30), RH = A(-12), LH = A(34), RK = A(-14), LK = A(-32), Shift = P(0, -0.2, -0.5) }) },
		{ 0.62, pose(-22, { RS = A(40, 0, -18), RE = A(118), W = A(-4, -10) }), Back },
		{ 0.82, {}, Smooth },
	},
	Spring = { -- Boing Punch: coil low, then a long lunging punch
		{ 0.0, {} },
		{ 0.22, pose(-30, { RS = A(25, 0, 25), RE = A(125), W = A(6, -15), RK = A(-55), LK = A(-55), RH = A(35), LH = A(35), Shift = P(0, -0.32, 0.25) }), Load },
		{ 0.31, pose(34, { RS = A(94), RE = A(0), LS = A(25, 0, 25), LE = A(95), W = A(-24, 18), N = A(10, -30), RH = A(-30), LH = A(46), LK = A(-20), RK = A(-6), Shift = P(0, -0.22, -0.9) }), Snap },
		{ 0.56, pose(34, { RS = A(92), RE = A(2), LS = A(25, 0, 25), LE = A(95), W = A(-22, 18), N = A(10, -28), RH = A(-30), LH = A(46), LK = A(-20), RK = A(-6), Shift = P(0, -0.22, -0.85) }) },
		{ 0.7, pose(-18, { RS = A(42, 0, -16), RE = A(118) }), Back },
		{ 0.86, {}, Smooth },
	},
	Drill = { -- Drill Rush: jab, cross, lead hook, then a rising uppercut
		{ 0.0, {} },
		{ 0.05, JAB, Snap },
		{ 0.1, JAB_BACK, Load },
		{ 0.16, CROSS, Out },
		{ 0.21, LHOOK_LOAD, Load },
		{ 0.27, LHOOK, Out },
		{ 0.33, UPPER_LOAD, Load },
		{ 0.4, UPPER, Out },
		{ 0.58, merge(UPPER, { RS = A(132, 0, -12) }) },
		{ 0.85, {}, Smooth },
	},
	Hammer = { -- Ground Pound: double fists high overhead, then smash down with the whole body
		{ 0.0, {} },
		{ 0.18, pose(0, { RS = A(120, 0, -20), RE = A(40), LS = A(120, 0, 20), LE = A(40), W = A(6), N = A(10), Shift = P(0, -0.05, 0.08) }), Load },
		{ 0.33, pose(0, { RS = A(168, 0, -12), RE = A(22), LS = A(168, 0, 12), LE = A(22), W = A(16), N = A(20), RK = A(-8), LK = A(-8), Shift = P(0, 0.04, 0.12) }), Smooth },
		{ 0.43, pose(0, { RS = A(60, 0, -10), RE = A(8), LS = A(60, 0, 10), LE = A(8), W = A(-42), N = A(-14), RH = A(48), RK = A(-64), LH = A(48), LK = A(-64), Shift = P(0, -0.52, -0.2) }), Snap },
		{ 0.72, pose(0, { RS = A(62, 0, -10), RE = A(10), LS = A(62, 0, 10), LE = A(10), W = A(-38), N = A(-10), RH = A(46), RK = A(-60), LH = A(46), LK = A(-60), Shift = P(0, -0.5, -0.2) }) },
		{ 1.0, {}, Smooth },
	},
	Claw = { -- Grab and Toss: reach and grab, then turn the whole body and fling behind
		{ 0.0, {} },
		{ 0.15, pose(0, { RS = A(88, 0, 18), RE = A(22), LS = A(88, 0, -18), LE = A(22), W = A(-16), Shift = P(0, -0.12, -0.35) }), Out },
		{ 0.22, pose(0, { RS = A(84, 0, 10), RE = A(45), LS = A(84, 0, -10), LE = A(45), W = A(-10), Shift = P(0, -0.15, -0.2) }), Load },
		{ 0.34, pose(-70, { RS = A(80, 0, 35), RE = A(30), LS = A(80, 0, 65), LE = A(30), W = A(-4, -40), N = A(0, 20) }), Smooth },
		{ 0.44, pose(-100, { RS = A(55, 0, 65), RE = A(8), LS = A(48, 0, 100), LE = A(8), W = A(6, -60), N = A(0, 45) }), Out },
		{ 0.62, pose(-60, { RS = A(46, 0, -10), RE = A(110), LS = A(58, 0, 12), LE = A(96) }), Back },
		{ 0.82, {}, Smooth },
	},
	Rocket = { -- Rocket Fist: brace, fire, recoil
		{ 0.0, {} },
		{ 0.16, pose(-24, { RS = A(55), RE = A(122), LS = A(60), LE = A(100), W = A(0, -12), RK = A(-38), LK = A(-34), Shift = P(0, -0.22, 0.1) }), Load },
		{ 0.22, pose(26, { RS = A(95), RE = A(0), W = A(-10, 12), N = A(4, -24), Shift = P(0, -0.15, -0.25) }), Snap },
		{ 0.34, pose(20, { RS = A(104), RE = A(0), W = A(12, 10), N = A(12, -20), Shift = P(0, -0.1, 0.32) }), Back },
		{ 0.5, pose(16, { RS = A(96), RE = A(4), W = A(2, 10), Shift = P(0, -0.12, 0.15) }), Smooth },
		{ 0.75, {}, Smooth },
	},

	-- HEADS (special moves, Q)
	Bolt = { -- Zap Burst: gather energy low, then explode into a star
		{ 0.0, {} },
		{ 0.15, pose(0, { RS = A(40, 0, -35), RE = A(122), LS = A(40, 0, 35), LE = A(122), W = A(-18), N = A(-18), RH = A(35), RK = A(-56), LH = A(35), LK = A(-56), Shift = P(0, -0.34, 0) }), Load },
		{ 0.23, pose(0, { RS = A(10, 0, 118), RE = A(0), LS = A(10, 0, -118), LE = A(0), W = A(12), N = A(22), RH = A(4, 0, 18), LH = A(4, 0, -18), RK = A(-6), LK = A(-6), Shift = P(0, 0.02, 0) }), Snap },
		{ 0.46, pose(0, { RS = A(14, 0, 112), RE = A(4), LS = A(14, 0, -112), LE = A(4), W = A(8), N = A(18), RH = A(4, 0, 16), LH = A(4, 0, -16), RK = A(-8), LK = A(-8) }) },
		{ 0.75, {}, Smooth },
	},
	Blaster = { -- Laser: snap into a pointing pose, kick back on the shot
		{ 0.0, {} },
		{ 0.07, pose(24, { RS = A(92), RE = A(0), LS = A(70, 0, -20), LE = A(80), W = A(-6, 8), N = A(0, -22) }), Snap },
		{ 0.13, pose(22, { RS = A(104), RE = A(0), LS = A(70, 0, -20), LE = A(80), W = A(8, 8), N = A(6, -22), Shift = P(0, -0.1, 0.18) }), Out },
		{ 0.4, pose(24, { RS = A(92), RE = A(2), LS = A(70, 0, -20), LE = A(80), W = A(-4, 8), N = A(0, -22) }), Smooth },
		{ 0.6, {}, Smooth },
	},
	Magnet = { -- Magnet Pull: reach out with both hands, then heave back
		{ 0.0, {} },
		{ 0.16, pose(0, { RS = A(92, 0, 8), RE = A(0), LS = A(92, 0, -8), LE = A(0), W = A(-16), Shift = P(0, -0.12, -0.3) }), Out },
		{ 0.36, pose(0, { RS = A(40, 0, 25), RE = A(118), LS = A(40, 0, -25), LE = A(118), W = A(20), N = A(10), RH = A(-15), LH = A(28), LK = A(-25), Shift = P(0, -0.16, 0.42) }), Load },
		{ 0.56, pose(0, { RS = A(42, 0, 22), RE = A(115), LS = A(42, 0, -22), LE = A(115), W = A(16), N = A(8), RH = A(-12), LH = A(26), LK = A(-24), Shift = P(0, -0.15, 0.38) }) },
		{ 0.8, {}, Smooth },
	},
	Frost = { -- Freeze Ray: draw back, then a two-handed cast
		{ 0.0, {} },
		{ 0.1, pose(0, { RS = A(55, -20), RE = A(72), LS = A(55, 20), LE = A(72), W = A(10), Shift = P(0, -0.15, 0.15) }), Load },
		{ 0.17, pose(0, { RS = A(92, -22), RE = A(0), LS = A(92, 22), LE = A(0), W = A(-12), N = A(-6), LH = A(30), LK = A(-25), Shift = P(0, -0.15, -0.25) }), Snap },
		{ 0.45, pose(0, { RS = A(90, -22), RE = A(4), LS = A(90, 22), LE = A(4), W = A(-10), N = A(-4), LH = A(30), LK = A(-25), Shift = P(0, -0.15, -0.22) }) },
		{ 0.7, {}, Smooth },
	},
	Dragon = { -- Fireball: rear back, then breathe fire forward
		{ 0.0, {} },
		{ 0.2, pose(0, { W = A(26), N = A(28), RS = A(10, 0, 40), RE = A(60), LS = A(10, 0, -40), LE = A(60), Shift = P(0, 0, 0.3) }), Load },
		{ 0.3, pose(0, { W = A(-32), N = A(-26), RS = A(-30, 0, 25), RE = A(20), LS = A(-30, 0, -25), LE = A(20), RH = A(-20), LH = A(35), LK = A(-25), Shift = P(0, -0.15, -0.5) }), Snap },
		{ 0.6, pose(0, { W = A(-28), N = A(-22), RS = A(-26, 0, 25), RE = A(22), LS = A(-26, 0, -25), LE = A(22), RH = A(-20), LH = A(35), LK = A(-25), Shift = P(0, -0.15, -0.45) }) },
		{ 0.9, {}, Smooth },
	},
	Thunder = { -- Thunder Strike: fist to the sky, then point the bolt down
		{ 0.0, {} },
		{ 0.15, pose(10, { RS = A(176, 0, -5), RE = A(0), N = A(28), W = A(12), LS = A(20, 0, -30), LE = A(40) }), Out },
		{ 0.6, pose(10, { RS = A(172, 0, -5), RE = A(4), N = A(26), W = A(10), LS = A(20, 0, -30), LE = A(40) }) },
		{ 0.72, pose(26, { RS = A(80), RE = A(0), N = A(-10, -15), W = A(-14, 10), LS = A(30, 0, -20), LE = A(60), Shift = P(0, -0.15, -0.3) }), Snap },
		{ 1.0, {}, Smooth },
	},
	SuperPose = { -- Super flash: sink, fists pulled to the hips, chest out, then power up
		{ 0.0, {} },
		{ 0.12, pose(0, { RS = A(-20, 0, 35), RE = A(95), LS = A(-20, 0, -35), LE = A(95), W = A(-10), N = A(-12), RH = A(30), RK = A(-50), LH = A(30), LK = A(-50), Shift = P(0, -0.45, 0) }), Out },
		{ 0.45, pose(0, { RS = A(-28, 0, 50), RE = A(100), LS = A(-28, 0, -50), LE = A(100), W = A(14), N = A(18), RH = A(24), RK = A(-40), LH = A(24), LK = A(-40), Shift = P(0, -0.3, 0) }), Smooth },
		{ 0.6, {}, Smooth },
	},
	-- WEAPONS (held in the right hand; the jab button uses them)
	WeaponSwing = { -- bat: load the hips and bat back over the shoulder, then a flat full-body swing
		{ 0.0, {} },
		{ 0.16, pose(-50, { RS = A(70, 0, 60), RE = A(100), LS = A(60, 0, 20), LE = A(110), W = A(-6, -30), N = A(0, 40), RK = A(-36), LK = A(-20), Shift = P(0, -0.18, 0.12) }), Load },
		{ 0.27, pose(55, { RS = A(92, 0, -30), RE = A(10), LS = A(70, 0, -20), LE = A(60), W = A(-12, 40), N = A(4, -30), RH = A(-6), RK = A(-14), LH = A(30), LK = A(-30), Shift = P(0, -0.2, -0.3) }), Out },
		{ 0.4, pose(80, { RS = A(70, 0, -70), RE = A(20), LS = A(50, 0, -40), LE = A(70), W = A(-8, 50), N = A(4, -40), Shift = P(0, -0.18, -0.25) }), Smooth },
		{ 0.62, {}, Smooth },
	},
	WeaponSlash = { -- beam sword: a fast diagonal slash from high to low, then back to guard
		{ 0.0, {} },
		{ 0.07, pose(-24, { RS = A(150, 0, 30), RE = A(40), W = A(4, -14), N = A(0, 20) }), Load },
		{ 0.15, pose(34, { RS = A(50, 0, -40), RE = A(10), LS = A(50, 0, 20), LE = A(100), W = A(-16, 22), N = A(4, -20), RK = A(-30), Shift = P(0, -0.18, -0.25) }), Snap },
		{ 0.26, pose(30, { RS = A(46, 0, -44), RE = A(14), W = A(-14, 20), Shift = P(0, -0.16, -0.22) }) },
		{ 0.4, {}, Smooth },
	},
	WeaponThrow = { -- bomb: wind up behind the head, step in and throw overhand
		{ 0.0, {} },
		{ 0.18, pose(-30, { RS = A(150, 0, 20), RE = A(110), LS = A(70, 0, -10), LE = A(40), W = A(10, -20), N = A(6, 24), RK = A(-36), Shift = P(0, -0.12, 0.2) }), Load },
		{ 0.27, pose(30, { RS = A(80, 0, -10), RE = A(10), LS = A(30, 0, 20), LE = A(80), W = A(-20, 20), N = A(0, -20), RH = A(-10), LH = A(34), LK = A(-30), Shift = P(0, -0.2, -0.35) }), Snap },
		{ 0.48, {}, Smooth },
	},
	Winded = { -- out of stamina: bent over, hands on the knees, heaving for breath
		{ 0.0, {} },
		{ 0.18, pose(0, { RS = A(40, 0, 10), RE = A(30), LS = A(40, 0, -10), LE = A(30), W = A(-34), N = A(20), RH = A(40), RK = A(-40), LH = A(40), LK = A(-40), Shift = P(0, -0.5, 0) }), Out },
		{ 0.5, pose(0, { RS = A(36, 0, 10), RE = A(28), LS = A(36, 0, -10), LE = A(28), W = A(-28), N = A(14), RH = A(36), RK = A(-36), LH = A(36), LK = A(-36), Shift = P(0, -0.42, 0) }), Smooth },
		{ 0.8, pose(0, { RS = A(40, 0, 10), RE = A(30), LS = A(40, 0, -10), LE = A(30), W = A(-34), N = A(20), RH = A(40), RK = A(-40), LH = A(40), LK = A(-40), Shift = P(0, -0.5, 0) }), Smooth },
		{ 1.1, pose(0, { RS = A(36, 0, 10), RE = A(28), LS = A(36, 0, -10), LE = A(28), W = A(-28), N = A(14), RH = A(36), RK = A(-36), LH = A(36), LK = A(-36), Shift = P(0, -0.42, 0) }), Smooth },
		{ 1.3, {}, Smooth },
	},

	-- Defense and reactions
	Dodge = { -- slip under and roll the shoulders
		{ 0.0, {} },
		{ 0.07, pose(-30, { RS = A(80, 0, 10), RE = A(140), LS = A(85, 0, -10), LE = A(140), W = A(-32, 0, 14), N = A(-20, 10), RH = A(55), RK = A(-82), LH = A(55), LK = A(-82), Shift = P(0, -0.55, 0) }), Out },
		{ 0.27, pose(20, { RS = A(80, 0, 10), RE = A(140), LS = A(85, 0, -10), LE = A(140), W = A(-26, 0, -12), N = A(-18, -10), RH = A(52), RK = A(-78), LH = A(52), LK = A(-78), Shift = P(0, -0.5, 0) }), Smooth },
		{ 0.42, {}, Smooth },
	},
	Flinch = { -- small hit: head snaps back, guard stays up
		{ 0.0, {} },
		{ 0.04, pose(-10, { W = A(14, 8), N = A(20, 12), LS = A(70, 0, 14), LE = A(110), RS = A(55, 0, -10), RE = A(122), Shift = P(0, -0.12, 0.16) }), Snap },
		{ 0.12, pose(-12, { W = A(8, 4), N = A(10, 6), Shift = P(0, -0.12, 0.08) }), Smooth },
		{ 0.26, {}, Smooth },
	},
	BodyFlinch = { -- small hit to the body: fold forward
		{ 0.0, {} },
		{ 0.04, pose(-14, { W = A(-18, 0), N = A(-14), LS = A(40, 0, -10), LE = A(120), RS = A(40, 0, 10), RE = A(125), RK = A(-34), LK = A(-28), Shift = P(0, -0.22, 0.12) }), Snap },
		{ 0.28, {}, Smooth },
	},
	Stagger = { -- solid hit that didn't launch: rocked back, stumble a step, arms flung out for balance
		{ 0.0, {} },
		{ 0.05, pose(-20, { W = A(26, 14, 6), N = A(30, 18), RS = A(40, 0, 60), RE = A(50), LS = A(30, 0, -40), LE = A(70), RH = A(-18), RK = A(-20), LH = A(46), LK = A(-52), Shift = P(0, -0.08, 0.3) }), Snap },
		{ 0.2, pose(-10, { W = A(14, 6, 4), N = A(12, 8), RS = A(30, 0, 40), RE = A(70), LS = A(40, 0, -25), LE = A(90), RH = A(30), RK = A(-50), LH = A(4), LK = A(-12), Shift = P(0, -0.22, 0.45) }), Smooth },
		{ 0.36, pose(-14, { W = A(-4, -2), N = A(-6, 10), RK = A(-34), LK = A(-24), Shift = P(0, -0.2, 0.4) }), Smooth },
		{ 0.52, {}, Smooth },
	},
	Hurt = { -- big hit: knocked off balance
		{ 0.0, {} },
		{ 0.05, pose(0, { W = A(30, 0, 8), N = A(32), RS = A(30, 0, 65), RE = A(30), LS = A(30, 0, -65), LE = A(30), RH = A(-20), LH = A(30), Shift = P(0, 0, 0.2) }), Snap },
		{ 0.3, pose(0, { W = A(22, 0, 5), N = A(22), RS = A(25, 0, 50), RE = A(40), LS = A(25, 0, -50), LE = A(40) }), Smooth },
		{ 0.5, {}, Smooth },
	},
}

-- MOVEMENT (Smash-style: 3-frame jump crouch, landing squash, skid, fast-fall tuck) -----------------
Pack.Anims.JumpSquat = {
	{ 0.0, {} },
	{ 0.05, pose(-10, { RH = A(48), RK = A(-75), LH = A(44), LK = A(-70), W = A(-18), N = A(-8, 14), LS = A(40, 0, 20), RS = A(30, 0, -25), Shift = P(0, -0.55, 0) }), Snap },
	{ 0.12, Pack.Air, Snap },
	{ 0.3, {}, Smooth },
}
Pack.Anims.Land = {
	{ 0.0, pose(-10, { RH = A(46), RK = A(-72), LH = A(42), LK = A(-66), W = A(-16), N = A(-6, 14), LS = A(45, 0, 30), RS = A(35, 0, -30), Shift = P(0, -0.5, 0) }) },
	{ 0.12, pose(-14, { RH = A(28), RK = A(-44), LH = A(26), LK = A(-38), W = A(-10), Shift = P(0, -0.28, 0) }), Out },
	{ 0.26, {}, Smooth },
}
Pack.Anims.Skid = {
	{ 0.0, {} },
	{ 0.06, pose(0, { W = A(18, 0, 0), N = A(10), RH = A(-30), RK = A(-12), LH = A(42), LK = A(-48), LS = A(30, 0, -40), RS = A(30, 0, 40), LE = A(40), RE = A(40), Shift = P(0, -0.3, 0.3) }), Out },
	{ 0.26, pose(0, { W = A(14, 0, 0), N = A(8), RH = A(-26), RK = A(-12), LH = A(38), LK = A(-44), LS = A(30, 0, -35), RS = A(30, 0, 35), LE = A(40), RE = A(40), Shift = P(0, -0.28, 0.25) }) },
	{ 0.38, {}, Smooth },
}
Pack.Anims.FastFall = {
	{ 0.0, {} },
	{ 0.05, pose(0, { RH = A(60), RK = A(-90), LH = A(60), LK = A(-90), W = A(-22), N = A(-14), LS = A(70, 0, 10), RS = A(70, 0, -10), LE = A(110), RE = A(110) }), Snap },
	{ 0.4, pose(0, { RH = A(55), RK = A(-85), LH = A(55), LK = A(-85), W = A(-18), N = A(-10), LS = A(65, 0, 10), RS = A(65, 0, -10), LE = A(105), RE = A(105) }) },
	{ 0.55, {}, Smooth },
}

-- The run cycle (blended in at full speed): long strides, arms pumping, leaning into the run.
-- `phase` is a running angle; returns the pose for one joint.
function Pack.Run(joint, phase)
	local s = math.sin(phase)
	local c = math.cos(phase)
	if joint == "RH" then
		return A(s * 42 + 8)
	elseif joint == "LH" then
		return A(-s * 42 + 8)
	elseif joint == "RK" then
		return A(-(math.max(0, -s) * 70 + 10))
	elseif joint == "LK" then
		return A(-(math.max(0, s) * 70 + 10))
	elseif joint == "RS" then
		return A(-s * 45 + 20, 0, -8)
	elseif joint == "LS" then
		return A(s * 45 + 20, 0, 8)
	elseif joint == "RE" then
		return A(85)
	elseif joint == "LE" then
		return A(85)
	elseif joint == "W" then
		return A(-16, s * 8)
	elseif joint == "N" then
		return A(8, -s * 5)
	elseif joint == "Root" then
		return P(0, math.abs(c) * 0.16 - 0.08, 0) * A(0, -s * 6)
	end
	return CFrame.identity
end

-- FIGHTING STYLES ----------------------------------------------------------------------------------
-- Each style has its own guard, its own 4-hit click combo, and a "Crouch" that is layered onto
-- EVERY move (so a low Ninja or Kung Fu stance stays low through heavies and specials too,
-- instead of popping up). Styles only change how you fight, not how hard you hit.
local KB_GUARD = pose(-12, { LS = A(72, 0, 8), LE = A(122), RS = A(64, 0, -10), RE = A(126), W = A(-2, -4), N = A(2, 14), RK = A(-18), LK = A(-14), Shift = P(0, -0.06, 0) })
local KF_GUARD = pose(-30, { LS = A(84, 0, 18), LE = A(24), RS = A(38, 0, -30), RE = A(120), W = A(-4, -4), N = A(0, 30) })
local BR_GUARD = pose(-8, { LS = A(38, 0, 30), LE = A(88), RS = A(32, 0, -30), RE = A(92), W = A(-10, -4), N = A(-4, 10), RK = A(-20), LK = A(-16) })
local NJ_GUARD = pose(-24, { LS = A(82, 0, 10), LE = A(18), RS = A(-24, 0, -22), RE = A(36), W = A(-14, -8), N = A(-6, 24) })

-- Kicks (legs do the work; arms stay as a guard or counterbalance)
local TEEP_LOAD = pose(-14, { LH = A(70), LK = A(-95), W = A(8, -6), RK = A(-20), LS = A(70, 0, 10), LE = A(118), RS = A(64, 0, -10), RE = A(124) })
local TEEP = pose(-14, { LH = A(88), LK = A(-4), W = A(16, -6), N = A(-6, 14), RK = A(-14), LS = A(64, 0, 14), LE = A(112), RS = A(60, 0, -10), RE = A(124), Shift = P(0, 0.02, 0.2) })
local ROUND_LOAD = pose(20, { RH = A(60, 0, 30), RK = A(-100), W = A(6, 10), LS = A(70, 0, 10), LE = A(118), RS = A(40, 0, -20), RE = A(110) })
local ROUND = pose(70, { RH = A(78, 0, 62), RK = A(-6), LK = A(-12), W = A(14, 18), N = A(-4, -40), LS = A(76, 0, 14), LE = A(116), RS = A(8, 0, -40), RE = A(30), Shift = P(0, 0.04, -0.1) })
local SIDE_LOAD = pose(-60, { LH = A(57), LK = A(-78), W = A(10, -10), N = A(0, 50), LS = A(70, 0, 25), LE = A(100), RS = A(40, 0, -30), RE = A(120) })
local SIDE = pose(-80, { LH = A(68, 0, 4), LK = A(30), W = A(22, -12), N = A(-6, 62), LS = A(40, 0, 60), LE = A(40), RS = A(30, 0, -40), RE = A(100), RK = A(-16), Shift = P(0, 0.02, 0.1) })
local BACK_TURN = pose(-120, { W = A(-10, -20), N = A(0, 70), RH = A(30), RK = A(-60), LS = A(50, 0, 30), LE = A(90), RS = A(50, 0, -30), RE = A(100) })
local BACK_KICK = pose(-170, { RH = A(-88), RK = A(28), W = A(-34, -10), N = A(-10, 80), LK = A(-24), LS = A(30, 0, 40), LE = A(60), RS = A(30, 0, -40), RE = A(60), Shift = P(0, 0, -0.2) })
local SWEEP = pose(-60, { RH = A(6, 0, 69), RK = A(38), LH = A(36), LK = A(-66), W = A(-26, -20), N = A(-10, 40), LS = A(30, 0, 40), LE = A(30), RS = A(40, 0, -60), RE = A(20), Shift = P(0, -0.25, 0) })
local KNEE_LOAD = pose(-10, { LH = A(16), LK = A(-16), RK = A(-6), RH = A(6), W = A(-10), Shift = P(0, 0.15, 0.1) })
local KNEE = pose(-10, { LH = A(81), LK = A(-81), RK = A(36), RH = A(-34), W = A(6), N = A(-8, 14), LS = A(70, 0, 30), LE = A(100), RS = A(70, 0, -30), RE = A(100), Shift = P(0, 0.8, -0.3) })

Pack.Anims.Teep = { { 0.0, {} }, { 0.08, TEEP_LOAD, Load }, { 0.16, TEEP, Snap }, { 0.24, merge(TEEP, { LH = A(90) }) }, { 0.34, TEEP_LOAD, Load }, { 0.46, {}, Smooth } }
Pack.Anims.Roundhouse = { { 0.0, {} }, { 0.1, ROUND_LOAD, Load }, { 0.2, ROUND, Out }, { 0.28, merge(ROUND, { RH = A(80, 0, 66) }) }, { 0.4, ROUND_LOAD, Back }, { 0.55, {}, Smooth } }
Pack.Anims.SideKick = { { 0.0, {} }, { 0.1, SIDE_LOAD, Load }, { 0.19, SIDE, Snap }, { 0.28, merge(SIDE, { LH = A(88, 0, -8) }) }, { 0.38, SIDE_LOAD, Load }, { 0.52, {}, Smooth } }
Pack.Anims.BackKick = { { 0.0, {} }, { 0.12, BACK_TURN, Load }, { 0.21, BACK_KICK, Snap }, { 0.32, merge(BACK_KICK, { RH = A(-74) }) }, { 0.44, BACK_TURN, Smooth }, { 0.6, {}, Smooth } }
Pack.Anims.PalmStrike = {
	{ 0.0, {} },
	{ 0.06, pose(-34, { RS = A(40, 0, -30), RE = A(125), W = A(-4, -10), Shift = P(0, 0, 0.05) }), Load },
	{ 0.13, pose(26, { RS = A(90, 0, -2), RE = A(2), LS = A(50, 0, 30), LE = A(110), W = A(-10, 16), N = A(0, -10), Shift = P(0, 0, -0.35) }), Snap },
	{ 0.22, pose(26, { RS = A(92, 0, -2), RE = A(0), LS = A(50, 0, 30), LE = A(110), W = A(-10, 16), N = A(0, -10), Shift = P(0, 0, -0.35) }) },
	{ 0.36, {}, Smooth },
}
Pack.Anims.RisingPalm = {
	{ 0.0, {} },
	{ 0.07, pose(-20, { LS = A(20, 0, 20), LE = A(40), W = A(-18), Shift = P(0, -0.25, 0) }), Load },
	{ 0.15, pose(-10, { LS = A(150, 0, 10), LE = A(10), W = A(10, -10), N = A(16, 20), Shift = P(0, 0.12, -0.1) }), Out },
	{ 0.24, pose(-10, { LS = A(152, 0, 10), LE = A(8), W = A(10, -10), N = A(16, 20), Shift = P(0, 0.12, -0.1) }) },
	{ 0.38, {}, Smooth },
}
Pack.Anims.Haymaker = {
	{ 0.0, {} },
	{ 0.1, pose(-30, { LS = A(50, 0, -60), LE = A(70), W = A(-4, -24), N = A(0, 30), Shift = P(0, -0.12, 0.1) }), Load },
	{ 0.2, pose(30, { LS = A(86, 0, -90), LE = A(60), RS = A(30, 0, -30), RE = A(95), W = A(-12, 30), N = A(4, -10), LK = A(-30), Shift = P(0, -0.15, -0.2) }), Out },
	{ 0.28, pose(36, { LS = A(80, 0, -96), LE = A(55), W = A(-12, 34), Shift = P(0, -0.15, -0.2) }) },
	{ 0.42, {}, Smooth },
}
Pack.Anims.HaymakerR = {
	{ 0.0, {} },
	{ 0.11, pose(-36, { RS = A(50, 0, 60), RE = A(70), W = A(-4, -28), N = A(0, 30), RK = A(-36), Shift = P(0, -0.12, 0.12) }), Load },
	{ 0.21, pose(44, { RS = A(86, 0, 90), RE = A(60), LS = A(30, 0, 30), LE = A(95), W = A(-14, 34), N = A(4, -30), RK = A(-36), Shift = P(0, -0.15, -0.25) }), Out },
	{ 0.3, pose(48, { RS = A(80, 0, 96), RE = A(55), W = A(-14, 38), Shift = P(0, -0.15, -0.25) }) },
	{ 0.46, {}, Smooth },
}
Pack.Anims.Headbutt = {
	{ 0.0, {} },
	{ 0.1, pose(0, { W = A(16), N = A(20), LS = A(60, 0, 40), LE = A(90), RS = A(60, 0, -40), RE = A(90), Shift = P(0, 0, 0.2) }), Load },
	{ 0.18, pose(0, { W = A(-36), N = A(-34), LS = A(40, 0, 50), LE = A(80), RS = A(40, 0, -50), RE = A(80), LH = A(30), LK = A(-30), Shift = P(0, -0.15, -0.45) }), Snap },
	{ 0.28, pose(0, { W = A(-32), N = A(-30), Shift = P(0, -0.15, -0.4) }) },
	{ 0.44, {}, Smooth },
}
Pack.Anims.DoubleSmash = {
	{ 0.0, {} },
	{ 0.12, pose(0, { RS = A(150, 0, -15), RE = A(30), LS = A(150, 0, 15), LE = A(30), W = A(12), N = A(12) }), Load },
	{ 0.2, pose(0, { RS = A(70, 0, -8), RE = A(10), LS = A(70, 0, 8), LE = A(10), W = A(-34), N = A(-12), RK = A(-40), LK = A(-40), RH = A(30), LH = A(30), Shift = P(0, -0.3, -0.2) }), Snap },
	{ 0.32, pose(0, { RS = A(70, 0, -8), RE = A(10), LS = A(70, 0, 8), LE = A(10), W = A(-30), Shift = P(0, -0.3, -0.2) }) },
	{ 0.5, {}, Smooth },
}
Pack.Anims.Chop = {
	{ 0.0, {} },
	{ 0.06, pose(-24, { LS = A(155, 0, 10), LE = A(20), W = A(6, -8) }), Load },
	{ 0.12, pose(-28, { LS = A(62, 0, 6), LE = A(0), W = A(-18, -10), N = A(-8, 26) }), Snap },
	{ 0.2, pose(-28, { LS = A(60, 0, 6), LE = A(0), W = A(-16, -10) }) },
	{ 0.32, {}, Smooth },
}
Pack.Anims.Stab = {
	{ 0.0, {} },
	{ 0.05, pose(-30, { RS = A(-30, 0, -20), RE = A(60), W = A(-6, -14) }), Load },
	{ 0.11, pose(26, { RS = A(90, 0, -4), RE = A(0), LS = A(40, 0, 30), LE = A(40), W = A(-16, 16), N = A(-4, -16), Shift = P(0, 0, -0.4) }), Snap },
	{ 0.19, pose(26, { RS = A(92, 0, -4), RE = A(0), W = A(-16, 16), Shift = P(0, 0, -0.4) }) },
	{ 0.32, {}, Smooth },
}
Pack.Anims.Sweep = { { 0.0, {} }, { 0.09, pose(-30, { RK = A(-90), LK = A(-90), W = A(-20), Shift = P(0, -0.6, 0) }), Load }, { 0.19, SWEEP, Out }, { 0.3, SWEEP }, { 0.46, {}, Smooth } }
Pack.Anims.FlyingKnee = { { 0.0, {} }, { 0.08, KNEE_LOAD, Load }, { 0.17, KNEE, Snap }, { 0.28, KNEE }, { 0.46, {}, Smooth } }

Pack.Styles = {
	Boxer = {
		Name = "Boxer",
		Icon = "🥊",
		Desc = "Tight guard, quick hands and a snapping knee: jab, cross, lead hook, rear hook, knee.",
		Guard = Pack.Guard,
		Combo = { "Jab", "Cross", "LeadHook", "RearHook", "FlyingKnee" },
		Idle = { Rate = 4.4, Bounce = 0.06, Sway = 0.035, Twist = 3, Breathe = 1.5, Arms = 3, Look = 2 },
	},
	Kickboxer = {
		Name = "Kickboxer",
		Icon = "🦵",
		Desc = "High guard, long legs: jab, cross, front kick, roundhouse.",
		Guard = KB_GUARD,
		Combo = { "Jab", "Cross", "Teep", "Roundhouse" },
		Idle = { Rate = 3.2, Bounce = 0.09, Sway = 0.06, Twist = 5, Breathe = 1.5, Arms = 2.5, Look = 2 },
	},
	KungFu = {
		Name = "Kung Fu",
		Icon = "🐉",
		Desc = "Low horse stance, open palms: palm strike, side kick, rising palm, spinning back kick.",
		Guard = KF_GUARD,
		Combo = { "PalmStrike", "SideKick", "RisingPalm", "BackKick" },
		Idle = { Rate = 1.6, Bounce = 0.02, Sway = 0.02, Twist = 6, Breathe = 3, Arms = 7, Look = 4 },
		Crouch = { Y = -0.32, Hip = 18, Knee = -32, Wide = 12 },
	},
	Brawler = {
		Name = "Brawler",
		Icon = "💥",
		Desc = "Wild and wide: two haymakers, a big front kick, a headbutt and a double-fist smash.",
		Guard = BR_GUARD,
		Combo = { "Haymaker", "HaymakerR", "Teep", "Headbutt", "DoubleSmash" },
		Idle = { Rate = 2.4, Bounce = 0.035, Sway = 0.1, Twist = 8, Breathe = 2.5, Arms = 6, Look = 6 },
	},
	Ninja = {
		Name = "Ninja",
		Icon = "🥷",
		Desc = "Deep crouch, knife hands: chop, stab, sweep kick, flying knee.",
		Guard = NJ_GUARD,
		Combo = { "Chop", "Stab", "Sweep", "FlyingKnee" },
		Idle = { Rate = 1.2, Bounce = 0.012, Sway = 0.012, Twist = 1.5, Breathe = 1, Arms = 1.5, Look = 8 },
		Crouch = { Y = -0.45, Hip = 24, Knee = -44, Wide = 6 },
	},
}

-- Which animation each attack plays (heavy = arm part, special = head part).
function Pack.For(kind, loadout)
	if kind == "Heavy" then
		return loadout.Arms
	elseif kind == "Special" then
		return loadout.Head
	end
	return nil
end

return Pack

-- Button Buddies: every tunable number and every piece of content lives here.
-- Core idea: one buddy holds a glowing button so the glass bridge turns solid, the other crosses.
-- Then you swap. Helping pays MORE than going alone.
local Config = {}

local function c(r, g, b)
	return Color3.fromRGB(r, g, b)
end
Config.c = c

Config.GameName = "Button Buddies"

-- Buttons --------------------------------------------------------------------------------------------
Config.Buttons = {
	LingerCoop = 1.2, -- a hold-button bridge stays this long after you step off (with buddies around)
	LingerSolo = 7, -- playing alone in a tower: generous, so solo is still fun
	TimedCoop = 6, -- a timed button keeps the bridge for this long
	TimedSolo = 9,
	DuoSeconds = 8, -- a two-player button keeps the bridge for this long once both stand on it
	PlateRadius = 3.6, -- how close to the middle of a button you must stand
	DuoRadius = 6,
	LiftSpeed = 9, -- elevator studs per second
	HelpWindow = 6, -- held a button this recently when a buddy crossed = Helper stars
}

-- Rewards (Stars are the currency; every Star you earn is also level XP) ---------------------------------
Config.Rewards = {
	Checkpoint = 1,
	Help = 2, -- helping is worth MORE than going alone
	Win = 15,
	TowerFirstWin = 50, -- first time you beat each tower
	TutorialDone = 30,
	DuoWinBonus = 5, -- finishing a tower with your buddy
}

-- Levels: XP needed for the next level, and a reward at every level.
function Config.XPFor(level)
	return 40 + (level - 1) * 20
end
function Config.LevelReward(level)
	return 10 + level * 5 -- Stars
end

-- Towers --------------------------------------------------------------------------------------------
-- Each stage: Type = "Hold" | "Timed" | "Duo" | "Moving" | "Elevator"; Holes = gaps in the bridge (jump!).
-- Hint = the short line shown when you reach it the first time (simple words for kids).
Config.ButtonHelp = {
	Hold = "Stand on the button. The bridge stays while you hold it!",
	Timed = "Step on the clock button. The bridge stays for a few seconds. Run!",
	Duo = "Two buddies stand on the BIG button together!",
	Moving = "The button slides! Stay on it while your buddy crosses.",
	Elevator = "Hold the button to lift the elevator up!",
}

-- Picture hints: the same idea with no words (most players are too young to read).
Config.ButtonPictures = {
	Hold = "🧍🔴 ➡️ 🌉",
	Timed = "👟🔴 ➡️ ⏱️🌉",
	Duo = "🧍🧍🔴 ➡️ 🌉",
	Moving = "🧍↔️🔴 ➡️ 🌉",
	Elevator = "🧍🔴 ➡️ ⬆️",
}
-- The big icon floating over each kind of button.
Config.ButtonIcons = { Hold = "⬇️", Timed = "⏱️", Duo = "👥", Moving = "↔️", Elevator = "⬆️" }
-- An icon for every quest (so the quest list can be "read" by pictures).
Config.StatIcons = { Help = "💖", Checkpoint = "✅", Win = "🏆", Press = "🔴", DuoWin = "👥", Emote = "👋" }

local function stages(list)
	local out = {}
	for _, s in list do
		local t, holes = string.match(s, "^(%a+)(%+?)$")
		table.insert(out, { Type = t, Holes = holes == "+" })
	end
	return out
end

Config.TowerOrder = { "Candy", "Space", "Jungle" }
Config.Towers = {
	Training = {
		Name = "Training Hill",
		Icon = "🎓",
		Origin = Vector3.new(-500, 30, 0),
		Wins = 0,
		Floor = c(235, 240, 250),
		Accent = c(90, 200, 120),
		Goo = c(120, 220, 140),
		Colors = { c(120, 220, 140), c(90, 200, 230), c(255, 200, 80) },
		Stages = stages({ "Timed", "Hold", "Timed+" }),
		Training = true,
		Hints = {
			"Step on the glowing button. The bridge appears!",
			"Hold this button. The bridge stays a few seconds after you step off.",
			"Watch out for holes. Jump!",
		},
		Pictures = { "👟🔴 ➡️ 🌉 ➡️ 🏃", "🧍🔴 ➡️ 🌉", "🕳️ ➡️ 🦘" },
	},
	Candy = {
		Name = "Candy Tower",
		Icon = "🍭",
		Origin = Vector3.new(700, 40, 0),
		Wins = 0,
		Floor = c(255, 240, 248),
		Accent = c(255, 120, 190),
		Goo = c(255, 150, 210),
		Colors = { c(255, 140, 190), c(255, 200, 120), c(170, 230, 255), c(200, 160, 255), c(150, 230, 170) },
		Stages = stages({ "Hold", "Timed", "Hold", "Moving", "Timed+", "Duo", "Hold+", "Elevator", "Moving", "Timed+", "Duo", "Hold+" }),
	},
	Space = {
		Name = "Space Tower",
		Icon = "🚀",
		Origin = Vector3.new(1500, 60, 0),
		Wins = 3,
		Floor = c(220, 225, 240),
		Accent = c(90, 170, 255),
		Goo = c(120, 90, 255),
		Colors = { c(110, 140, 255), c(170, 120, 255), c(90, 220, 255), c(255, 120, 200), c(255, 220, 90) },
		Stages = stages({ "Hold", "Moving", "Timed+", "Elevator", "Duo", "Hold+", "Moving", "Timed+", "Elevator", "Duo", "Moving+", "Timed+", "Hold+" }),
	},
	Jungle = {
		Name = "Jungle Tower",
		Icon = "🌴",
		Origin = Vector3.new(2300, 60, 0),
		Wins = 8,
		Floor = c(225, 215, 180),
		Accent = c(80, 190, 90),
		Goo = c(110, 200, 60),
		Colors = { c(110, 200, 90), c(240, 200, 80), c(90, 190, 170), c(230, 140, 70), c(170, 220, 90) },
		Stages = stages({ "Hold", "Timed", "Moving", "Duo", "Hold+", "Elevator", "Timed+", "Moving", "Duo", "Hold+", "Elevator", "Moving+", "Timed+", "Duo", "Hold+" }),
	},
}

-- Tower layout (studs).
Config.Layout = {
	StageLength = 52, -- from one platform's centre to the next (forward)
	Rise = 6, -- each platform is this much higher
	ElevatorRise = 18, -- an elevator stage climbs this much instead
	Zig = 12, -- platforms zig-zag left/right a little so the tower looks like a staircase
	Platform = Vector3.new(26, 2, 18),
	TileLength = 4,
	TileWidth = 14, -- wide enough that stepping straight off a button lands on the bridge
	GooDepth = 30, -- the goo sea is this far below the tower start
}

-- Daily reward (forgiving streak: a missed day pauses it, never resets it).
Config.Daily = { 30, 40, 50, 60, 80, 100, 200 }

-- Quests (3 a day) and weekly challenges (3 a week). Stat names match Profile.Quest calls.
Config.QuestPool = {
	{ Id = "Help3", Text = "Help a buddy cross 3 times", Stat = "Help", Goal = 3, Stars = 40 },
	{ Id = "Check10", Text = "Reach 10 checkpoints", Stat = "Checkpoint", Goal = 10, Stars = 30 },
	{ Id = "Win1", Text = "Climb to the top of a tower", Stat = "Win", Goal = 1, Stars = 50 },
	{ Id = "Press20", Text = "Press buttons 20 times", Stat = "Press", Goal = 20, Stars = 25 },
	{ Id = "Duo1", Text = "Finish a tower with a buddy", Stat = "DuoWin", Goal = 1, Stars = 60 },
	{ Id = "Emote3", Text = "Cheer or wave 3 times", Stat = "Emote", Goal = 3, Stars = 20 },
}
Config.QuestsPerDay = 3
Config.WeeklyPool = {
	{ Id = "W_Win5", Text = "Climb 5 towers", Stat = "Win", Goal = 5, Stars = 200 },
	{ Id = "W_Help25", Text = "Help buddies cross 25 times", Stat = "Help", Goal = 25, Stars = 220 },
	{ Id = "W_Duo3", Text = "Finish 3 towers with a buddy", Stat = "DuoWin", Goal = 3, Stars = 250 },
	{ Id = "W_Check60", Text = "Reach 60 checkpoints", Stat = "Checkpoint", Goal = 60, Stars = 180 },
}
Config.WeeklyCount = 3

Config.PlaytimeGoal = 600 -- seconds: play 10 minutes in a day...
Config.PlaytimeStars = 50 -- ...for this gift

-- Shop: cosmetics bought with Stars (never sold for Robux as random items; nothing gives an advantage).
Config.Trails = {
	Sparkle = { Name = "Sparkle", Price = 100, Color = c(255, 240, 150), Color2 = c(255, 255, 255), Order = 1 },
	Bubble = { Name = "Bubble", Price = 150, Color = c(150, 220, 255), Color2 = c(220, 245, 255), Order = 2 },
	Candy = { Name = "Candy", Price = 200, Color = c(255, 130, 190), Color2 = c(255, 230, 120), Order = 3 },
	Leaf = { Name = "Jungle Leaf", Price = 250, Color = c(90, 200, 90), Color2 = c(200, 240, 120), Order = 4 },
	Comet = { Name = "Comet", Price = 350, Color = c(120, 160, 255), Color2 = c(255, 255, 255), Order = 5 },
	Aurora = { Name = "Aurora", Pass = "AuroraTrail", Color = c(90, 255, 200), Color2 = c(170, 120, 255), Order = 6 },
}
-- Button skin: the color and sparkle your buttons light up with when YOU press them.
Config.ButtonSkins = {
	Classic = { Name = "Classic Green", Price = 0, Color = c(80, 255, 120), Order = 1 },
	Ocean = { Name = "Ocean", Price = 120, Color = c(60, 180, 255), Order = 2 },
	Sunny = { Name = "Sunny", Price = 150, Color = c(255, 220, 60), Order = 3 },
	Bubblegum = { Name = "Bubblegum", Price = 200, Color = c(255, 120, 200), Order = 4 },
	Galaxy = { Name = "Galaxy", Price = 300, Color = c(150, 90, 255), Order = 5 },
}
-- Victory dance: what you do when you reach the top.
Config.Dances = {
	Hop = { Name = "Happy Hops", Price = 0, Order = 1 },
	Spin = { Name = "Spin", Price = 100, Order = 2 },
	Flip = { Name = "Backflip", Price = 250, Order = 3 },
	Twirl = { Name = "Twirl Jump", Price = 180, Order = 4 },
}

-- Game passes (cosmetic or thank-you only, 49-99 Robux). Id = 0 until created on the Creator Dashboard.
Config.GamePasses = {
	AuroraTrail = { Id = 0, Name = "Aurora Trail", Price = 49, Icon = "🌌", Desc = "A glowing green-and-purple trail. Just for looks." },
	GoldTag = { Id = 0, Name = "Gold Name Tag", Price = 49, Icon = "🏷️", Desc = "Your name shines gold over your head." },
	Supporter = { Id = 0, Name = "Supporter", Price = 99, Icon = "💖", Desc = "A thank-you! A Supporter tag and extra fireworks when you reach the top." },
}
Config.Products = {} -- none yet (no coin packs, no skips)

-- Emotes (Roblox's standard R15 emote animations) and quick chat (preset phrases only: no typing).
Config.Emotes = {
	{ Key = "Wave", Name = "Wave", Icon = "👋", Anim = 507770239 },
	{ Key = "Cheer", Name = "Cheer", Icon = "🙌", Anim = 507770677 },
	{ Key = "Dance", Name = "Dance", Icon = "💃", Anim = 507771019 },
	{ Key = "Point", Name = "Point", Icon = "👉", Anim = 507770453 },
}
Config.QuickChat = { "✋ HOLD IT!", "🏃 GO GO GO!", "🛑 WAIT!", "💖 THANKS!", "👍 NICE!", "🙋 MY TURN!" }

Config.PartyMax = 4

-- Music from Roblox's licensed library (same tracks SMASH uses).
Config.Music = { Lobby = { 109790710345114, 131851738367101 }, Volume = 0.2 }

-- The lobby.
Config.Lobby = {
	Center = Vector3.new(0, 0, 0),
	Spawn = Vector3.new(0, 4, 30),
	PairPad = Vector3.new(0, 0.6, -6),
}

function Config.TowerUnlocked(key, wins)
	local t = Config.Towers[key]
	return t ~= nil and (wins or 0) >= (t.Wins or 0)
end

return Config

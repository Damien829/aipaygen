-- The "next goal" card always shows exactly one honest goal.
return function(t)
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local Goals = require(ReplicatedStorage.Shared.Goals)
	local expect = t.expect
	local StarterGoal = require(game:GetService("ServerScriptService").Server.StarterGoal)
	local Config = require(ReplicatedStorage.Shared.Config)

	t.test("a public bot loss advances the starter goal even with a claim ready", function()
		local s = { StarterMatches = 0, Characters = {}, Quests = { { Progress = 1, Goal = 1 } } }
		expect.equal(Goals.Pick(s).Kind, "Starter")
		StarterGoal.Record(s, { Private = true, Won = true })
		expect.equal(s.StarterMatches, 0)
		expect.equal(StarterGoal.Record(s, { Won = false, Bots = true }), nil)
		local goal = Goals.Pick(s)
		expect.equal(goal.Kind, "Starter")
		expect.equal(goal.Progress, 1)
		expect.equal(goal.Max, 2)
		expect.truthy(string.find(goal.Text, "1/2 matches", 1, true))
	end)

	t.test("a second loss unlocks once and hides the starter goal across rejoin", function()
		local s = { StarterMatches = 1, Characters = {}, Wins = 0 }
		expect.equal(StarterGoal.Record(s, { Won = false }), Config.Characters[Config.StarterFighter])
		expect.equal(s.Characters[Config.StarterFighter], true)
		expect.equal(s.StarterMatches, 2)
		expect.equal(Goals.Pick(s).Kind, "FirstWin")
		local saved = table.clone(s)
		expect.equal(StarterGoal.Record(saved, { Won = true }), nil)
		expect.equal(saved.StarterMatches, 2)
	end)

	local function base()
		return {
			Coins = 100,
			Wins = 3,
			StarterMatches = 2,
			StarTier = 2,
			StarXP = 10,
			StarNeed = 100,
			Characters = {},
			Quests = { { Text = "Win 2 matches", Progress = 0, Goal = 2, Claimed = false } },
			Weekly = {},
		}
	end

	t.test("a quest ready to claim comes first", function()
		local s = base()
		s.Quests[1].Progress = 2
		expect.equal(Goals.Pick(s).Kind, "Claim")
	end)

	t.test("after two losses the first win goal is available", function()
		local s = base()
		s.Wins = 0
		expect.equal(Goals.Pick(s).Kind, "FirstWin")
	end)

	t.test("a nearby time gift takes over from starter after the second loss", function()
		local s = base()
		s.StarterMatches, s.Wins = 0, 0
		s.PlayMinutes, s.PlayPaid = 9, false
		StarterGoal.Record(s, { Won = false })
		expect.equal(Goals.Pick(s).Kind, "Starter")
		StarterGoal.Record(s, { Won = false })
		local goal = Goals.Pick(s)
		expect.equal(goal.Kind, "Playtime")
		expect.equal(goal.Progress, 9)
		expect.equal(goal.Max, 10)
		s.PlayPaid = true
		expect.equal(Goals.Pick(s).Kind, "FirstWin")
	end)

	t.test("a closer level and a ready claim still beat a nearby gift", function()
		local s = base()
		s.Wins, s.PlayMinutes, s.PlayPaid = 0, 9, false
		s.StarXP = 95
		expect.equal(Goals.Pick(s).Kind, "Level")
		s.Quests[1].Progress = 2
		expect.equal(Goals.Pick(s).Kind, "Claim")
	end)

	t.test("the closest goal wins: level almost done beats an empty quest", function()
		local s = base()
		s.StarXP = 90
		local g = Goals.Pick(s)
		expect.equal(g.Kind, "Level")
		expect.equal(g.Max, 100)
	end)

	t.test("a half-done quest beats a barely-started level", function()
		local s = base()
		s.Quests[1].Progress = 1
		expect.equal(Goals.Pick(s).Kind, "Quest")
	end)

	t.test("nil state gives no goal", function()
		expect.equal(Goals.Pick(nil), nil)
	end)

	t.test("every Star Road reward has readable text", function()
		local Config = require(ReplicatedStorage.Shared.Config)
		for tier, reward in Config.StarRoad do
			local text = Goals.RewardText(reward)
			expect.truthy(type(text) == "string" and text ~= "a reward", "tier " .. tier)
		end
	end)
end

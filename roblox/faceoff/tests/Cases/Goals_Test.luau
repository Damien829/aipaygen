-- The "next goal" card always shows exactly one honest goal.
return function(t)
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local Goals = require(ReplicatedStorage.Shared.Goals)
	local expect = t.expect

	local function base()
		return {
			Coins = 100,
			Wins = 3,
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

	t.test("a brand-new player is asked for the first win", function()
		local s = base()
		s.Wins = 0
		expect.equal(Goals.Pick(s).Kind, "FirstWin")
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

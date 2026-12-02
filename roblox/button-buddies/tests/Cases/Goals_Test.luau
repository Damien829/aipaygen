-- The next-goal card always shows one honest goal.
return function(t)
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local Goals = require(ReplicatedStorage.Shared.Goals)
	local expect = t.expect

	local function base()
		return { Wins = 2, TrainingDone = true, Level = 3, XP = 5, XPNeed = 80, PlayPaid = true, Quests = { { Text = "Help a buddy cross 3 times", Progress = 0, Goal = 3, Claimed = false } }, Weekly = {} }
	end

	t.test("a quest ready to claim comes first", function()
		local s = base()
		s.Quests[1].Progress = 3
		expect.equal(Goals.Pick(s).Kind, "Claim")
	end)
	t.test("new players are asked to finish training", function()
		local s = base()
		s.TrainingDone = false
		expect.equal(Goals.Pick(s).Kind, "Training")
	end)
	t.test("then the first win", function()
		local s = base()
		s.Wins = 0
		expect.equal(Goals.Pick(s).Kind, "FirstWin")
	end)
	t.test("the next tower to unlock is a goal", function()
		local s = base()
		expect.equal(Goals.Pick(s).Kind, "Tower") -- 2 of 3 wins beats an empty quest and a fresh level
	end)
	t.test("nil state gives no goal", function()
		expect.equal(Goals.Pick(nil), nil)
	end)
end

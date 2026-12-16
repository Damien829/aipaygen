return function(t)
	local shared = game:GetService("ReplicatedStorage").Shared
	local config = require(shared.Config)
	local build = require(shared.QuickBuild)
	local rewards = require(game:GetService("ServerScriptService").Server.TutorialRewards)

	t.test("repeated accepted taps, Done and Move share one claim across rejoin", function()
		local data = { Coins = config.StartCoins }
		t.expect.equal(rewards.payStep(data, "QuickBuild"), 50)
		t.expect.equal(rewards.payStep(data, "QuickBuild"), nil)
		local restored = table.clone(data)
		t.expect.equal(rewards.payStep(restored, "QuickBuild"), nil)
		t.expect.equal(rewards.payStep(restored, "Move"), nil)
		t.expect.equal(restored.Coins, 200)
	end)

	t.test("skipping Quick Build leaves the installment for Move", function()
		local data = { Coins = config.StartCoins }
		t.expect.equal(rewards.payStep(data, "Move"), 50)
		t.expect.equal(rewards.payStep(data, "Move"), nil)
		t.expect.equal(rewards.payStep(data, "QuickBuild"), nil)
		t.expect.equal(data.Coins, 200)
	end)

	t.test("both routes finish with exactly 400 coins", function()
		for _, built in { true, false } do
			local data = { Coins = config.StartCoins }
			if built then rewards.payStep(data, "QuickBuild") end
			rewards.payStep(data, "Move")
			rewards.payStep(data, "Punch")
			rewards.payStep(data, "KO")
			t.expect.equal(data.Coins + rewards.Completion, 400)
		end
	end)

	t.test("no tap pays once at seven seconds while editing continues", function()
		local data = { Coins = config.StartCoins }
		t.expect.equal(build.rewardAt(105, 100), 107)
		t.expect.equal(build.deadline(105), 113)
		t.expect.equal(rewards.payStep(data, "QuickBuild"), 50)
		t.expect.equal(rewards.payStep(data, "QuickBuild"), nil) -- Done
		t.expect.equal(rewards.payStep(data, "Move"), nil)
		t.expect.equal(data.Coins, 200)
	end)

	t.test("late load pays immediately and keeps eight seconds to edit", function()
		local data = { Coins = config.StartCoins }
		t.expect.equal(build.rewardAt(111, 100), 111)
		t.expect.equal(build.deadline(111), 119)
		t.expect.equal(rewards.payStep(data, "QuickBuild"), 50)
		t.expect.equal(rewards.payStep(data, "Move"), nil)
	end)

	t.test("Quick Build allows eight seconds and accounts for load time", function()
		t.expect.equal(build.deadline(101, 100), 109)
		t.expect.equal(build.deadline(105, 100), 113) -- slow load still gets the full 8 s
		t.expect.equal(build.deadline(100, nil), 108)
	end)
end

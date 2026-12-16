-- Tests for ServerScriptService.Server.Analytics: the onboarding funnel's step numbers and names stay in line
-- (the dashboard keeps history per step number, so a gap or a missing name would split or hide data).
return function(t)
	local Analytics = require(game:GetService("ServerScriptService").Server.Analytics)
	local expect = t.expect

	t.test("onboarding steps run 1 to N with no gaps or repeats", function()
		local seen = {}
		local count = 0
		for _, step in Analytics.Steps do
			expect.equal(seen[step], nil)
			seen[step] = true
			count += 1
		end
		for step = 1, count do
			expect.equal(seen[step], true)
		end
	end)

	t.test("every onboarding step has a name Roblox accepts", function()
		for _, step in Analytics.Steps do
			local name = Analytics.StepNames[step]
			expect.equal(type(name), "string")
			expect.equal(string.find(name, "[,\"]"), nil) -- no commas or quotes
		end
		expect.equal(#Analytics.StepNames, 15)
	end)

	t.test("Quick Build follows Joined and precedes the first fight", function()
		local steps = Analytics.Steps
		expect.equal(steps.QuickBuildShown, steps.Joined + 1)
		expect.equal(steps.QuickBuildDone, steps.QuickBuildShown + 1)
		expect.equal(steps.FirstFight, steps.QuickBuildDone + 1)
		expect.equal(Analytics.StepNames[steps.QuickBuildShown], "QuickBuildShown")
		expect.equal(Analytics.StepNames[steps.QuickBuildDone], "QuickBuildDone")
	end)

	t.test("leaving mid-card saves only Shown and neither step repeats on rejoin", function()
		local steps = Analytics.Steps
		local saved = {}
		expect.equal(Analytics.ClaimStep(saved, steps.QuickBuildShown), true)
		expect.equal(saved.QuickBuildDone, nil)
		local reloaded = table.clone(saved)
		expect.equal(Analytics.ClaimStep(reloaded, steps.QuickBuildShown), false)
		expect.equal(Analytics.ClaimStep(reloaded, steps.QuickBuildDone), true)
		expect.equal(Analytics.ClaimStep(table.clone(reloaded), steps.QuickBuildDone), false)
	end)

	t.test("legacy fight and retention keys stay claimed without claiming Quick Build", function()
		local saved = { ["2"] = true, ["3"] = true, ["13"] = true }
		local steps = Analytics.Steps
		expect.equal(Analytics.ClaimStep(saved, steps.FirstFight), false)
		expect.equal(Analytics.ClaimStep(saved, steps.FirstHit), false)
		expect.equal(Analytics.ClaimStep(saved, steps.CameBackNextDay), false)
		expect.equal(Analytics.ClaimStep(saved, steps.QuickBuildShown), true)
		expect.equal(Analytics.ClaimStep(saved, steps.QuickBuildDone), true)
	end)

	t.test("a second match comes after the first", function()
		expect.equal(Analytics.Steps.SecondMatchDone, Analytics.Steps.FirstMatchDone + 1)
	end)
end

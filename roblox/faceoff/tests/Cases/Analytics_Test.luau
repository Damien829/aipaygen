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
		expect.equal(#Analytics.StepNames, 13)
	end)

	t.test("FirstSession keeps its own stable order", function()
		local names = {
			"Joined", "Loading done", "Tutorial started", "Tutorial complete",
			"Public queue joined", "Public match started", "Public match finished",
			"Public win", "Returned next UTC day",
		}
		expect.equal(#Analytics.FirstSessionNames, #names)
		for step, name in names do
			expect.equal(Analytics.FirstSessionNames[step], name)
		end
	end)

	t.test("a second match comes after the first", function()
		expect.equal(Analytics.Steps.SecondMatchDone, Analytics.Steps.FirstMatchDone + 1)
	end)
end

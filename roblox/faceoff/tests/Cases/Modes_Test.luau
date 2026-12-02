-- Featured mode of the week is a real rotation: always a valid mode, and it changes week to week.
-- Boss Raid numbers stay sane.
return function(t)
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local Config = require(ReplicatedStorage.Shared.Config)
	local expect = t.expect

	t.test("every week has a featured mode from the list", function()
		for week = 0, 20 do
			expect.truthy(table.find(Config.FeaturedModes, Config.FeaturedMode(week)) ~= nil)
		end
	end)

	t.test("the featured mode changes from one week to the next", function()
		for week = 0, 20 do
			expect.truthy(Config.FeaturedMode(week) ~= Config.FeaturedMode(week + 1))
		end
	end)

	t.test("boss raid phases go down in order and health grows with players", function()
		local R = Config.Raid
		expect.truthy(R.Phase2 > R.Phase3 and R.Phase3 > 0)
		expect.truthy(R.BaseHP + R.HPPerPlayer * 4 > R.BaseHP + R.HPPerPlayer)
		expect.truthy(Config.Characters ~= nil and Config.Trails[R.FirstClearTrail] ~= nil)
	end)

	t.test("free daily spin odds add up to 100% and nothing is paid", function()
		local total = 0
		for _, prize in Config.Spin do
			total += prize.Weight
			expect.truthy(prize.Product == nil and prize.Pass == nil)
		end
		expect.equal(total, 100)
	end)
end

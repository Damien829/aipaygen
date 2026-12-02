-- The Collection book counts honestly: a brand-new player owns a few things, never everything,
-- and every locked item says how to earn it.
return function(t)
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local Collection = require(ReplicatedStorage.Shared.Collection)
	local expect = t.expect

	local fresh = { Characters = { Avatar = true, Blaze = true }, StarTier = 0, Titles = { "Rookie" }, Trails = {}, FighterWins = {}, Skin = {}, KOEffect = "Confetti", BossWins = 0 }

	t.test("a new player owns some items but not all", function()
		local book = Collection.Build(fresh)
		expect.truthy(book.Total >= 40)
		expect.truthy(book.Owned >= 3 and book.Owned < book.Total)
	end)

	t.test("every locked item explains how to earn it", function()
		for _, section in Collection.Build(fresh).Sections do
			for _, item in section.Items do
				if not item.Owned then
					expect.truthy(type(item.How) == "string" and #item.How > 0)
				end
			end
		end
	end)

	t.test("winning 5 matches as a fighter unlocks the Gold skin", function()
		local state = table.clone(fresh)
		state.FighterWins = { Blaze = 5 }
		local found = false
		for _, section in Collection.Build(state).Sections do
			for _, item in section.Items do
				if item.Kind == "Skin" and item.Key == "Blaze" and item.Variant == "Gold" then
					found = item.Owned
				end
			end
		end
		expect.truthy(found)
	end)

	t.test("nil state does not crash", function()
		expect.truthy(Collection.Build(nil).Total > 0)
	end)
end

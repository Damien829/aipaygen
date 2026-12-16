return function(t)
	local shared = game:GetService("ReplicatedStorage").Shared
	local config = require(shared.Config)
	local defaults = require(shared.QuickBuildDefaults)
	local build = require(shared.QuickBuild)

	t.test("slow profiles never default to the tour", function()
		t.expect.truthy(build.route(nil, false) == nil and build.route(false, nil) == nil)
		t.expect.truthy(build.route(true, false) == "Build")
		t.expect.truthy(build.route(false, false) == "Tour")
		t.expect.truthy(build.route(false, true) == "Skip")
	end)

	t.test("only free fighters appear in roster order", function()
		local fighters = build.fighters(config)
		t.expect.truthy(fighters[1].Key == "Avatar")
		local keys = {}
		for _, fighter in fighters do keys[fighter.Key] = true end
		for key, def in config.Characters do
			t.expect.truthy((keys[key] == true) == (def.Unlock == "Free"))
		end
	end)

	t.test("each color covers the starter outfit and leaves other gear alone", function()
		local data = { Loadout = table.clone(config.StartParts), StarterFinishes = {} }
		t.expect.truthy(#config.StarterFinishes == 3)
		for i in config.StarterFinishes do
			build.applyFinish(config, data, i)
			for _, slot in config.Slots do t.expect.truthy(data.StarterFinishes[slot] == i) end
		end
		data.Loadout.Arms = "Drill"
		data.StarterFinishes.Arms = nil
		build.applyFinish(config, data, 1)
		t.expect.truthy(data.StarterFinishes.Arms == nil and data.StarterFinishes.Head == 1)
		-- Regression: a color pick never swaps out a non-starter part.
		data.Loadout.Head = "NotStarterHead"
		build.applyFinish(config, data, 2)
		t.expect.truthy(data.Loadout.Head == "NotStarterHead" and data.Loadout.Arms == "Drill")
	end)

	t.test("Quick Build starts with the free Mixer loadout", function()
		local picks = defaults(config)
		for _, slot in config.Slots do
			local part = config.Parts[picks[slot]]
			t.expect.truthy(picks[slot] == config.StartParts[slot])
			t.expect.truthy(part.Slot == slot and part.Source == "Starter part")
		end
	end)

	t.test("missing, locked and wrong-slot defaults fall back without changing Config", function()
		local copy = table.clone(config)
		copy.StartParts = { Head = "Gloves", Arms = "Drill", Legs = "Missing" }
		local picks = defaults(copy)
		t.expect.truthy(picks.Head == "Bolt" and picks.Arms == "Gloves" and picks.Legs == "Sneakers")
		t.expect.truthy(copy.StartParts.Head == "Gloves")
		copy.PartOrder = { Head = { "Gloves", "Blaster" }, Arms = {}, Legs = {} }
		t.expect.truthy(next(defaults(copy)) == nil)
	end)
end

return function(t)
	local shared = game:GetService("ReplicatedStorage").Shared
	local config = require(shared.Config)
	local defaults = require(shared.QuickBuildDefaults)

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

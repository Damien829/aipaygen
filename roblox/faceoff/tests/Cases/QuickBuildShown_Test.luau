return function(t)
	local milestones = require(game:GetService("ServerScriptService").Server.Milestones)

	local function fixture(eligible)
		local player = { GetAttribute = function(_, key) return key == "QuickBuildEligible" and eligible end }
		local data = { FirstSession = { Enrolled = true } }
		local analytics = { calls = 0 }
		function analytics:LogCustomEvent(subject, name, value)
			self.calls = self.calls + 1
			self.subject, self.name, self.value = subject, name, value
			if self.fail then error("simulated analytics failure") end
		end
		return function() milestones.QuickBuildShown(player, data, analytics) end, analytics, data.FirstSession, player
	end

	t.test("Quick Build logs once per eligible player", function()
		local show, service, flags, player = fixture(true)
		local other, second = fixture(true)
		show()
		show()
		other()
		t.expect.equal(service.calls, 1)
		t.expect.equal(second.calls, 1)
		t.expect.equal(service.subject, player)
		t.expect.equal(service.name, "QuickBuildShown")
		t.expect.equal(service.value, 1)
		t.expect.truthy(flags.QuickBuildShown)
	end)

	t.test("ineligible players cannot report a shown card", function()
		local show, service, flags = fixture(false)
		show()
		t.expect.equal(service.calls, 0)
		t.expect.falsy(flags.QuickBuildShown)
	end)

	t.test("a failed log leaves the card eligible for retry", function()
		local show, service, flags = fixture(true)
		service.fail = true
		show()
		t.expect.falsy(flags.QuickBuildShown)
		service.fail = false
		show()
		show()
		t.expect.equal(service.calls, 2)
		t.expect.truthy(flags.QuickBuildShown)
	end)
end

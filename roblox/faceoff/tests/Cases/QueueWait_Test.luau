return function(t)
	local Shared = game:GetService("ReplicatedStorage").Shared
	local QueueWait = require(Shared.QueueWait)
	local fight = require(Shared.Config).Fight

	local function remaining(invitedAt, elapsed, skip)
		return QueueWait.remaining(fight.BotFillSeconds, fight.InviteWaitSeconds, invitedAt, elapsed, skip)
	end

	t.test("solo bot fill takes 12 seconds", function()
		t.expect.equal(remaining(nil, 0), 12)
		t.expect.equal(remaining(nil, 12), 0)
	end)

	t.test("invite gives 30 seconds from the tap", function()
		t.expect.equal(remaining(8, 8), 30)
		t.expect.equal(remaining(8, 37), 1)
		t.expect.equal(remaining(8, 38), 0)
	end)

	t.test("skip ends only an invited wait immediately", function()
		t.expect.equal(remaining(8, 9, true), 0)
		t.expect.equal(remaining(nil, 9, true), 3)
	end)

	t.test("invite at or after expiry cannot restart the wait", function()
		t.expect.equal(remaining(12, 12), 0)
		t.expect.equal(remaining(13, 13), 0)
	end)
end

-- Inviter selection from custom and native Roblox invites.
return function(t)
	local Invites = require(game:GetService("ServerScriptService").Server.Invites)
	local expect = t.expect

	t.test("a good invite gives the inviter's id", function()
		expect.equal(Invites.ParseInviter('{"inv":12345}', 99), 12345)
	end)

	t.test("native referrals fill in only when inv is absent", function()
		expect.equal(Invites.ParseInviter(nil, 99, 42), 42)
		expect.equal(Invites.ParseInviter('{}', 99, 42), 42)
		expect.equal(Invites.ParseInviter('{"inv":7}', 99, 42), 7)
		expect.equal(Invites.ParseInviter('{"inv":99}', 99, 42), nil)
		expect.equal(Invites.ParseInviter('{"inv":0}', 99, 42), nil)
	end)

	t.test("native referrals require a valid numeric id other than yourself", function()
		for _, id in { 0, -1, 1.5, 99, "42", false, math.huge, 0/0 } do
			expect.equal(Invites.ParseInviter("", 99, id), nil)
		end
	end)

	t.test("bad or missing data gives nil", function()
		expect.equal(Invites.ParseInviter(nil, 99), nil)
		expect.equal(Invites.ParseInviter("", 99), nil)
		expect.equal(Invites.ParseInviter("not json", 99), nil)
		expect.equal(Invites.ParseInviter('{"inv":"abc"}', 99), nil)
		expect.equal(Invites.ParseInviter('{"inv":-5}', 99), nil)
		expect.equal(Invites.ParseInviter('{"inv":1.5}', 99), nil)
	end)

	t.test("you can't invite yourself", function()
		expect.equal(Invites.ParseInviter('{"inv":99}', 99), nil)
	end)

	t.test("rewards are set and capped", function()
		local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
		expect.equal(Config.InviteRewardCoins > 0, true)
		expect.equal(Config.InviteWelcomeCoins > 0, true)
		expect.equal(Config.InviteRewardCap >= 1, true)
	end)
end

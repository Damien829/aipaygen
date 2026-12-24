-- Tag Team: when a fighter leaves the game, their partner must never be stuck on the bench.
return function(t)
	local ServerScriptService = game:GetService("ServerScriptService")
	local TagRoster = require(ServerScriptService.Server.TagRoster)
	local expect = t.expect

	local function team()
		local a, b = { Name = "A" }, { Name = "B" }
		return { Members = { a, b }, Active = a }, a, b
	end

	t.test("the active fighter leaves: the partner comes on stage", function()
		local red, a, b = team()
		expect.equal(TagRoster.Leave(red, a), b)
		expect.equal(red.Active, b)
		expect.equal(#red.Members, 1)
	end)

	t.test("the resting fighter leaves: the active one keeps fighting", function()
		local red, a, b = team()
		expect.equal(TagRoster.Leave(red, b), nil)
		expect.equal(red.Active, a)
		expect.equal(#red.Members, 1)
	end)

	t.test("the last fighter leaves: nobody is left to bring in", function()
		local red, a, b = team()
		TagRoster.Leave(red, a)
		expect.equal(TagRoster.Leave(red, b), nil)
		expect.equal(red.Active, nil)
		expect.equal(#red.Members, 0)
	end)

	t.test("someone from another team changes nothing", function()
		local red, a = team()
		expect.equal(TagRoster.Leave(red, {}), nil)
		expect.equal(red.Active, a)
		expect.equal(#red.Members, 2)
	end)
end

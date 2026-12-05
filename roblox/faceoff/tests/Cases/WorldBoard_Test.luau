-- Tests for ServerScriptService.Server.WorldBoard: the world board text (no DataStore calls).
return function(t)
	local WorldBoard = require(game:GetService("ServerScriptService").Server.WorldBoard)
	local expect = t.expect
	local function rankFor()
		return { Icon = "X" }
	end

	t.test("an empty list shows only the title", function()
		expect.equal(#WorldBoard.Lines({}, rankFor), 1)
	end)

	t.test("the board shows the top 8 only", function()
		local list = {}
		for i = 1, 12 do
			table.insert(list, { Name = "P" .. i, Trophies = 100 - i })
		end
		expect.equal(#WorldBoard.Lines(list, rankFor), 9)
	end)

	t.test("names are escaped for rich text", function()
		local lines = WorldBoard.Lines({ { Name = "<b>A&B</b>", Trophies = 5 } }, rankFor)
		expect.equal(string.find(lines[2], "&lt;b&gt;A&amp;B&lt;/b&gt;", 1, true) ~= nil, true)
	end)

	t.test("each line shows place and rank icon", function()
		local lines = WorldBoard.Lines({ { Name = "Sam", Trophies = 5 } }, rankFor)
		expect.equal(string.sub(lines[2], 1, 5), "1. X ")
	end)
end

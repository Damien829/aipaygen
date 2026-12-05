-- Tests for Config.Chapters: every story chapter can be built, talks with known speakers and pays a real part.
return function(t)
	local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
	local expect = t.expect

	t.test("there are 8 chapters (Act 1 and Act 2)", function()
		expect.equal(#Config.Chapters, 8)
	end)

	t.test("every chapter has a real arena, part reward and boss", function()
		for _, chapter in Config.Chapters do
			expect.equal(Config.Arenas[chapter.Arena] ~= nil, true)
			expect.equal(Config.Parts[chapter.Reward] ~= nil, true)
			expect.equal(chapter.BossDef.Name, chapter.Boss)
			expect.equal(#chapter.Waves >= 1, true)
		end
	end)

	t.test("every line is spoken by a known speaker", function()
		for _, chapter in Config.Chapters do
			for _, key in { "Intro", "BossIntro", "Outro" } do
				for _, line in chapter[key] do
					expect.equal(Config.Speakers[line[1]] ~= nil, true)
				end
			end
		end
	end)

	t.test("rewards grow chapter by chapter", function()
		for i = 2, #Config.Chapters do
			expect.equal(Config.Chapters[i].Coins > Config.Chapters[i - 1].Coins, true)
		end
	end)
end

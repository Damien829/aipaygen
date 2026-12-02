-- Tower layout and content stay sane: every stage has a known button type, towers don't overlap,
-- platforms climb, and the unlock order makes sense.
return function(t)
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local Config = require(ReplicatedStorage.Shared.Config)
	local TowerSpec = require(ReplicatedStorage.Shared.TowerSpec)
	local expect = t.expect

	t.test("every stage uses a known button type", function()
		for key, tower in Config.Towers do
			expect.truthy(#tower.Stages >= 3, key)
			for _, s in tower.Stages do
				expect.truthy(Config.ButtonHelp[s.Type] ~= nil, key .. ":" .. tostring(s.Type))
			end
		end
	end)

	t.test("the three main towers have 10-15 stages", function()
		for _, key in Config.TowerOrder do
			local n = #Config.Towers[key].Stages
			expect.truthy(n >= 10 and n <= 15, key)
		end
	end)

	t.test("platforms climb as you go", function()
		for key, tower in Config.Towers do
			for i = 1, #tower.Stages do
				expect.truthy(TowerSpec.PlatformTop(key, i).Y > TowerSpec.PlatformTop(key, i - 1).Y, key .. " " .. i)
			end
		end
	end)

	t.test("towers don't overlap each other or the lobby", function()
		for a in Config.Towers do
			expect.falsy(TowerSpec.Contains(a, Vector3.new(0, 5, 0)))
			for b in Config.Towers do
				if a ~= b then
					expect.falsy(TowerSpec.Contains(b, TowerSpec.PlatformTop(a, 0)))
				end
			end
		end
	end)

	t.test("standing on a platform counts, the gap doesn't", function()
		local top = TowerSpec.PlatformTop("Candy", 2)
		expect.truthy(TowerSpec.OnPlatform("Candy", 2, top + Vector3.new(0, 3, 0)))
		expect.falsy(TowerSpec.OnPlatform("Candy", 2, top + Vector3.new(0, 3, 20)))
	end)

	t.test("unlocks go up with wins", function()
		expect.truthy(Config.TowerUnlocked("Candy", 0))
		expect.falsy(Config.TowerUnlocked("Space", 2))
		expect.truthy(Config.TowerUnlocked("Space", 3))
		expect.falsy(Config.TowerUnlocked("Jungle", 7))
	end)

	t.test("shop is honest: passes cost 49-99 Robux, no products sold", function()
		for _, info in Config.GamePasses do
			expect.truthy(info.Price >= 49 and info.Price <= 99)
		end
		expect.equal(next(Config.Products), nil)
	end)
end

-- Data checks for ReplicatedStorage.Shared.Config: everything one table points to must exist in
-- the table it points into (a typo here would silently break a sound, a shop card or a combo).
return function(t)
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local Config = require(ReplicatedStorage.Shared.Config)
	local AnimPack = require(ReplicatedStorage.Shared.AnimPack)
	local expect = t.expect

	-- Every part move names a sound that exists.
	t.test("every part move has a known sound", function()
		for key, part in Config.Parts do
			if part.Move then
				expect.truthy(Config.Sounds[part.Move.Sound or ""] ~= nil or error(key .. " has no valid Sound"))
			end
		end
	end)

	-- Every weapon has a known hit sound, swing sound and animation.
	t.test("every weapon has sounds and an animation", function()
		for key, w in Config.Weapons do
			if not Config.Sounds[w.Move.Sound] then
				error(key .. " hit sound missing")
			end
			if w.Swing and not Config.Sounds[w.Swing] then
				error(key .. " swing sound missing")
			end
			if not AnimPack.Anims[w.Anim] then
				error(key .. " animation missing: " .. tostring(w.Anim))
			end
		end
	end)

	-- Every fighting style's combo moves exist as animations and have a hit sound.
	t.test("every combo move has an animation and a sound", function()
		for styleName, style in AnimPack.Styles do
			for _, anim in style.Combo do
				if not AnimPack.Anims[anim] then
					error(styleName .. " combo move missing animation: " .. anim)
				end
				if not Config.Sounds[Config.ComboSound[anim] or ""] then
					error(styleName .. " combo move missing sound: " .. anim)
				end
			end
		end
	end)

	-- Every shop entry is a real product.
	t.test("shop order lists real products", function()
		for _, key in Config.ShopOrder do
			if not Config.Products[key] then
				error("ShopOrder has unknown product " .. key)
			end
		end
	end)

	-- The ad reward must be a product that is also sold in the shop (Roblox's rewarded video rule).
	t.test("ad reward is a purchasable shop product", function()
		local key = Config.Ads.RewardProduct
		expect.truthy(Config.Products[key])
		expect.truthy(table.find(Config.ShopOrder, key))
	end)

	-- Every action that costs stamina has a cost.
	t.test("stamina costs cover every action", function()
		for _, kind in { "Light", "Heavy", "Special", "Dodge" } do
			expect.equal(type(Config.Fight.StaminaCost[kind]), "number")
		end
	end)

	-- Every PvP map exists and has a scenery set (futuristic or real-world).
	t.test("pvp maps exist", function()
		for _, key in Config.PvPArenas do
			local arena = Config.Arenas[key]
			expect.truthy(arena)
			expect.truthy(arena.Future or arena.Set)
		end
	end)

	-- Both music playlists have tracks and quiet, valid volumes.
	t.test("music playlists are set up", function()
		expect.truthy(#Config.Music.Lobby > 0)
		expect.truthy(#Config.Music.Fight > 0)
		expect.truthy(Config.Music.LobbyVolume > 0 and Config.Music.LobbyVolume <= 0.5)
		expect.truthy(Config.Music.FightVolume > 0 and Config.Music.FightVolume <= 0.5)
	end)

	-- Weapon drop timing is a sane range.
	t.test("weapon drop range is ordered", function()
		local every = Config.WeaponDrops.Every
		expect.truthy(every[1] > 0 and every[1] <= every[2])
	end)
end

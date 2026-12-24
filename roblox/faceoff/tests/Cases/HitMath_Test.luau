-- Hit reach on fighters of every size: anything touching a fighter's body must count as in reach,
-- big bosses included (a Scale 1.8 boss used to shrug off hits aimed at its legs).
return function(t)
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local HitMath = require(ReplicatedStorage.Shared.HitMath)
	local AnimPack = require(ReplicatedStorage.Shared.AnimPack)
	local Config = require(ReplicatedStorage.Shared.Config)
	local expect = t.expect

	-- A normal punch: centre 0.6 x range in front, radius ~2.5 (Config.Light-like numbers).
	local function lands(attackerRoot, targetRoot, targetScale)
		local dir = Vector3.new(targetRoot.X >= attackerRoot.X and 1 or -1, 0, 0)
		local center = attackerRoot + dir * 2.4
		return HitMath.BodyDistance(targetRoot, targetScale, center) <= 2.5 + HitMath.HitRadius(targetScale)
	end

	t.test("a punch at touching distance lands on a normal fighter", function()
		expect.truthy(lands(Vector3.new(0, 3, 0), Vector3.new(3.5, 3, 0), 1))
	end)

	t.test("a punch at touching distance lands on a big boss (scale 1.8)", function()
		-- the boss's root is higher up (it's taller), and its body is wider
		expect.truthy(lands(Vector3.new(0, 3, 0), Vector3.new(4.6, 5.4, 0), 1.8))
	end)

	t.test("a punch at the boss's feet from the other side lands", function()
		expect.truthy(lands(Vector3.new(10, 3, 0), Vector3.new(5.4, 5.4, 0), 1.8))
	end)

	t.test("a fighter far away is out of reach", function()
		expect.falsy(lands(Vector3.new(0, 3, 0), Vector3.new(14, 3, 0), 1))
		expect.falsy(lands(Vector3.new(0, 3, 0), Vector3.new(16, 5.4, 0), 1.8))
	end)

	t.test("body distance is zero inside the capsule", function()
		expect.truthy(HitMath.BodyDistance(Vector3.new(0, 5, 0), 1.8, Vector3.new(0, 2, 0)) == 0)
	end)

	t.test("charge boosts only the charged heavy, and only while it lasts", function()
		local heavy, jab = {}, {}
		local rec = { ChargeMult = 1.6, ChargeMove = heavy, ChargeUntil = 10 }
		expect.equal(HitMath.ChargeMult(rec, heavy, 9), 1.6)
		expect.equal(HitMath.ChargeMult(rec, jab, 9), 1)
		expect.equal(HitMath.ChargeMult(rec, heavy, 10), 1)
		expect.equal(HitMath.ChargeMult({}, heavy, 9), 1)
	end)

	t.test("every hero signature move has an animation and a known sound", function()
		for key, hero in Config.Characters do
			if hero.Signature then
				if not AnimPack.Anims[hero.Signature.Anim] then
					error(key .. " signature animation " .. tostring(hero.Signature.Anim) .. " missing")
				end
				if not Config.Sounds[hero.Signature.Move.Sound or ""] then
					error(key .. " signature sound missing")
				end
			end
		end
	end)

	t.test("every style combo move has an animation and a hit sound", function()
		for name, style in AnimPack.Styles do
			for _, key in style.Combo do
				if not AnimPack.Anims[key] then
					error(name .. " combo move " .. key .. " has no animation")
				end
				if not Config.ComboSound[key] then
					error(name .. " combo move " .. key .. " has no sound")
				end
			end
		end
	end)
end

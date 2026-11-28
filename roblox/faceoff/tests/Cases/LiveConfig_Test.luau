-- Tests for ServerScriptService.Server.LiveConfig.Apply (live tuning from Creator Hub Configs).
-- Contract: a value is applied only if the key is known and the value has the default's type;
-- negative or NaN numbers are refused. Every case restores the value it changed.
return function(t)
	local LiveConfig = require(game:GetService("ServerScriptService").Server.LiveConfig)
	local expect = t.expect

	local function withRestore(key, fn)
		local entry = LiveConfig.Keys[key]
		local original = entry.Get()
		local ok, err = pcall(fn, entry)
		entry.Set(original)
		if not ok then
			error(err, 0)
		end
	end

	-- A valid number of the right type is applied.
	t.test("applies a valid number", function()
		withRestore("staminaRegen", function(entry)
			expect.truthy(LiveConfig.Apply("staminaRegen", 50))
			expect.equal(entry.Get(), 50)
		end)
	end)

	-- A boolean feature switch can be turned off.
	t.test("applies a boolean switch", function()
		withRestore("weaponsEnabled", function(entry)
			expect.truthy(LiveConfig.Apply("weaponsEnabled", false))
			expect.equal(entry.Get(), false)
		end)
	end)

	-- A value of the wrong type is ignored and the old value stays.
	t.test("ignores the wrong type", function()
		withRestore("superDamage", function(entry)
			local before = entry.Get()
			expect.falsy(LiveConfig.Apply("superDamage", "very strong"))
			expect.equal(entry.Get(), before)
		end)
	end)

	-- Negative balance numbers are refused.
	t.test("refuses negative numbers", function()
		withRestore("staminaCostLight", function(entry)
			local before = entry.Get()
			expect.falsy(LiveConfig.Apply("staminaCostLight", -5))
			expect.equal(entry.Get(), before)
		end)
	end)

	-- NaN is refused.
	t.test("refuses NaN", function()
		withRestore("coinMultiplier", function(entry)
			local before = entry.Get()
			expect.falsy(LiveConfig.Apply("coinMultiplier", 0 / 0))
			expect.equal(entry.Get(), before)
		end)
	end)

	-- Unknown keys do nothing.
	t.test("ignores unknown keys", function()
		expect.falsy(LiveConfig.Apply("notARealKey", 5))
	end)

	-- The coin multiplier defaults to 1 (no event running).
	t.test("coin multiplier defaults to 1", function()
		expect.equal(LiveConfig.Keys.coinMultiplier.Get(), 1)
	end)
end

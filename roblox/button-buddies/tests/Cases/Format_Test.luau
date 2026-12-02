-- Tests for ReplicatedStorage.Shared.Format (numbers and times shown in the UI).
return function(t)
	local Format = require(game:GetService("ReplicatedStorage").Shared.Format)
	local expect = t.expect

	-- Small numbers are shown as-is.
	t.test("small numbers are unchanged", function()
		expect.equal(Format.Number(0), "0")
		expect.equal(Format.Number(999), "999")
	end)

	-- Thousands get a K with no trailing zeros.
	t.test("thousands use K", function()
		expect.equal(Format.Number(1000), "1K")
		expect.equal(Format.Number(1500), "1.5K")
		expect.equal(Format.Number(10000), "10K")
	end)

	-- 999,999 rounds up to 1M rather than showing "1000K".
	t.test("rounds up into the next suffix", function()
		expect.equal(Format.Number(999999), "1M")
	end)

	-- Millions keep two decimals at most.
	t.test("millions use M", function()
		expect.equal(Format.Number(1234567), "1.23M")
	end)

	-- Fractions are floored first.
	t.test("floors fractions", function()
		expect.equal(Format.Number(12.9), "12")
	end)

	-- Times are minutes:seconds with two-digit seconds.
	t.test("formats a time", function()
		expect.equal(Format.Time(65), "1:05")
		expect.equal(Format.Time(180), "3:00")
	end)

	-- Negative times show as 0:00.
	t.test("negative time is zero", function()
		expect.equal(Format.Time(-5), "0:00")
	end)
end

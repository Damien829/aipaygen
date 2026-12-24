-- Hit reach math, shared and pure (unit tested in tests/Cases/HitMath_Test.luau).
local HitMath = {}

-- Distance from a point to a fighter's BODY: a capsule as tall as the fighter (scaled), not its centre.
-- A big boss's centre sits high up, so measuring to the centre made hits on its legs miss.
function HitMath.BodyDistance(rootPosition, scale, point)
	local halfHeight = 2.4 * (scale or 1)
	local dy = math.max(0, math.abs(point.Y - rootPosition.Y) - halfHeight)
	local flat = Vector3.new(point.X - rootPosition.X, 0, point.Z - rootPosition.Z).Magnitude
	return math.sqrt(flat * flat + dy * dy)
end

-- The body's sideways size, scaled with the fighter.
function HitMath.HitRadius(scale)
	return 1.6 * (scale or 1)
end

-- Damage multiplier of a hit. Only the charged heavy itself is boosted: a jab, special or Super
-- thrown right after a charged heavy hits as normal.
function HitMath.ChargeMult(rec, move, t)
	if rec.ChargeMult and rec.ChargeMove == move and (rec.ChargeUntil or 0) > t then
		return rec.ChargeMult
	end
	return 1
end

return HitMath

-- Tower layout math (pure, unit tested): where each platform of a tower sits.
-- Platform 0 is the start, platform N (N = number of stages) holds the golden finish pad.
-- Stage i is the challenge between platform i-1 and platform i.
local Config = require(script.Parent.Config)

local TowerSpec = {}

local L = Config.Layout

-- Centre of the top surface of platform i of a tower.
function TowerSpec.PlatformTop(towerKey, i)
	local tower = Config.Towers[towerKey]
	local y = 0
	for s = 1, i do
		local stage = tower.Stages[s]
		y += (stage and stage.Type == "Elevator") and L.ElevatorRise or L.Rise
	end
	local x = (i % 2 == 0) and 0 or L.Zig
	return tower.Origin + Vector3.new(x, y, i * L.StageLength)
end

-- Where a player stands when sent to checkpoint i.
function TowerSpec.SpawnAt(towerKey, i)
	return TowerSpec.PlatformTop(towerKey, i) + Vector3.new(0, 3.5, -2)
end

-- Is a position on (or just above) platform i? (used for checkpoints, no Touched needed)
function TowerSpec.OnPlatform(towerKey, i, position)
	local top = TowerSpec.PlatformTop(towerKey, i)
	local d = position - top
	return math.abs(d.X) <= L.Platform.X / 2 + 0.5 and math.abs(d.Z) <= L.Platform.Z / 2 + 0.5 and d.Y > -1 and d.Y < 7
end

-- The lowest point of the tower: below this you're in the goo.
function TowerSpec.GooY(towerKey)
	return Config.Towers[towerKey].Origin.Y - L.GooDepth
end

-- Rough bounds of the tower (a box around all platforms), so we know who is "in" which tower.
function TowerSpec.Bounds(towerKey)
	local tower = Config.Towers[towerKey]
	local n = #tower.Stages
	local first = TowerSpec.PlatformTop(towerKey, 0)
	local last = TowerSpec.PlatformTop(towerKey, n)
	local min = Vector3.new(first.X - 40, TowerSpec.GooY(towerKey) - 20, first.Z - 30)
	local max = Vector3.new(first.X + L.Zig + 40, last.Y + 60, last.Z + 30)
	return min, max
end

function TowerSpec.Contains(towerKey, position)
	local min, max = TowerSpec.Bounds(towerKey)
	return position.X >= min.X and position.X <= max.X and position.Y >= min.Y and position.Y <= max.Y and position.Z >= min.Z and position.Z <= max.Z
end

-- Which tower (key) a position is in, or nil (the lobby).
function TowerSpec.TowerAt(position)
	for key in Config.Towers do
		if TowerSpec.Contains(key, position) then
			return key
		end
	end
	return nil
end

return TowerSpec

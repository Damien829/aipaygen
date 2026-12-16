local QuickBuild = { Seconds = 8 }

-- Always give the full window from when the card opens. A slow load must never skip the choice.
-- (The first reward lands on the first tap, so it doesn't wait for this timer.)
function QuickBuild.deadline(now, _joined)
	return now + QuickBuild.Seconds
end

function QuickBuild.route(eligible, seen)
	if eligible == nil or seen == nil then return nil end
	if seen then return "Skip" end
	return if eligible then "Build" else "Tour"
end

function QuickBuild.fighters(config)
	local fighters = {}
	for _, key in config.CharacterOrder do
		local def = config.Characters[key]
		if def and def.Unlock == "Free" then
			table.insert(fighters, { Key = key, Name = def.Name })
		end
	end
	return fighters
end

function QuickBuild.applyFinish(config, data, index)
	for slot, key in config.StartParts do
		if data.Loadout[slot] == key then
			data.StarterFinishes[slot] = index
		end
	end
end

return QuickBuild
-- Keep locked Forge parts out even if a configured default is missing or mis-slotted.
return function(config)
	local picks = {}
	for _, slot in config.Slots do
		local function valid(key)
			local part = config.Parts[key]
			return part and part.Slot == slot and part.Source == "Starter part"
		end
		local key = config.StartParts[slot]
		if valid(key) then
			picks[slot] = key
		else
			for _, candidate in config.PartOrder[slot] do
				if valid(candidate) then
					picks[slot] = candidate
					break
				end
			end
		end
	end
	return picks
end

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

local StarterGoal = {}

-- Only server-settled results enter here. The capped count doubles as the paid flag.
function StarterGoal.Record(data, result)
	if result.Private or data.StarterMatches >= 2 then
		return nil
	end
	data.StarterMatches += 1
	if data.StarterMatches == 2 then
		local key = Config.StarterFighter
		if data.Characters[key] then
			return nil -- already owned (bought earlier): no fake "unlocked" pop
		end
		data.Characters[key] = true
		return Config.Characters[key]
	end
	return nil
end

return StarterGoal

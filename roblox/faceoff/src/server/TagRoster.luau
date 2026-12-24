-- Tag Team roster rules (pure, unit tested in tests/Cases/TagRoster_Test.luau).
local TagRoster = {}

-- Takes a fighter who left the game off their team. Returns the partner who must come on stage now,
-- or nil when nobody has to (the leaver was resting, or was the last one).
function TagRoster.Leave(team, entry)
	local index = table.find(team.Members, entry)
	if not index then
		return nil
	end
	table.remove(team.Members, index)
	if team.Active ~= entry then
		return nil
	end
	team.Active = team.Members[1]
	return team.Active
end

return TagRoster

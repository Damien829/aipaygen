local DailyPreview = {}

function DailyPreview.Line(claimedToday, nextAmount)
	if claimedToday then
		return "🎁 Come back tomorrow for +" .. nextAmount .. "!"
	end
	return "🎁 Claim today's chest in the lobby. Tomorrow: +" .. nextAmount .. "!"
end

return DailyPreview

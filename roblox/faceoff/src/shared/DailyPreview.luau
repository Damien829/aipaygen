local DailyPreview = {}

function DailyPreview.Line(claimedToday, nextAmount)
	if claimedToday then
		return "🎁 Come back tomorrow for +" .. nextAmount .. "!"
	end
	return "🎁 Daily chest waiting. Tomorrow: +" .. nextAmount .. "!"
end

return DailyPreview

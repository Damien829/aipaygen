local QueueWait = {}

-- Times are measured in seconds since joining this queue.
function QueueWait.remaining(baseSeconds, inviteSeconds, invitedAt, elapsed, skip)
	if invitedAt and invitedAt < baseSeconds then
		if skip then
			return 0
		end
		return math.max(0, invitedAt + inviteSeconds - elapsed)
	end
	return math.max(0, baseSeconds - elapsed)
end

return QueueWait

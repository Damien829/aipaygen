-- One deadline per join. Publish readiness for the client's first automatic panel too.
local Presence = {}
local readyAt = setmetatable({}, { __mode = "k" })

function Presence.Begin(player, timeout)
	if readyAt[player] ~= nil or not player.Parent then
		return
	end
	readyAt[player] = false
	local connection
	local function finish()
		if readyAt[player] then
			return
		end
		if connection then
			connection:Disconnect()
		end
		readyAt[player] = os.clock()
		if player.Parent then
			player:SetAttribute("JoinReady", true)
		end
	end
	if player.Presence == Enum.PlayerPresence.Connected then
		finish()
	else
		connection = player:GetPropertyChangedSignal("Presence"):Connect(function()
			if player.Presence == Enum.PlayerPresence.Connected then
				finish()
			end
		end)
		task.delay(timeout or 20, finish)
	end
end

function Presence.Wait(player)
	Presence.Begin(player)
	while player.Parent and not readyAt[player] do
		task.wait(0.1)
	end
	return player.Parent and readyAt[player]
end

function Presence.Delay(player, seconds, callback)
	local scheduled = os.clock()
	task.spawn(function()
		local ready = Presence.Wait(player)
		if ready then
			task.delay(math.max(0, math.max(scheduled, ready) + seconds - os.clock()), callback)
		end
	end)
end

return Presence

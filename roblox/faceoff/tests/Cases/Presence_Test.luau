return function(t)
	local Presence = require(game:GetService("ServerScriptService").Server.Presence)
	local connected = Enum.PlayerPresence.Connected
	local function fakePlayer(initial)
		local player = { Parent = {}, Presence = initial, writes = 0 }
		function player:SetAttribute(name, value)
			self[name] = value
			self.writes += 1
		end
		function player:GetPropertyChangedSignal(name)
			t.expect.equal(name, "Presence")
			return {
				Connect = function(_, callback)
					player.changed = callback
					return { Disconnect = function()
						player.changed = nil
					end }
				end,
			}
		end
		return player
	end

	t.test("Connected is ready synchronously and Begin is idempotent", function()
		local player = fakePlayer(connected)
		Presence.Begin(player)
		t.expect.equal(player.JoinReady, true)
		local ready = Presence.Wait(player)
		t.expect.equal(type(ready), "number")
		t.expect.equal(Presence.Wait(player), ready)
		t.expect.equal(player.writes, 1)
	end)

	t.test("Wait and Delay share readiness when Connected arrives later", function()
		local player = fakePlayer()
		local called
		Presence.Delay(player, 0.05, function()
			called = os.clock()
		end)
		task.wait(0.12)
		t.expect.falsy(called)
		t.expect.falsy(player.JoinReady)
		task.defer(function()
			player.Presence = connected
			player.changed()
		end)
		local ready = Presence.Wait(player)
		t.expect.equal(player.JoinReady, true)
		t.expect.falsy(player.changed)
		local deadline = os.clock() + 2
		while not called and os.clock() < deadline do
			task.wait()
		end
		t.expect.truthy(called and called - ready >= 0.049)
	end)

	t.test("fallback releases Wait without a Presence change", function()
		local player = fakePlayer()
		local start = os.clock()
		Presence.Begin(player, 0.05)
		t.expect.falsy(player.JoinReady)
		t.expect.truthy(Presence.Wait(player) - start >= 0.049)
		t.expect.equal(player.JoinReady, true)
		t.expect.falsy(player.changed)
	end)

	t.test("leaving during Wait suppresses JoinReady and Delay", function()
		local player = fakePlayer()
		local called = false
		Presence.Begin(player, 0.05)
		Presence.Delay(player, 0, function()
			called = true
		end)
		task.defer(function()
			player.Parent = nil
		end)
		t.expect.falsy(Presence.Wait(player))
		task.wait()
		t.expect.equal(player.writes, 0)
		t.expect.falsy(called)
	end)
end

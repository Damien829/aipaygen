-- Tests for ReplicatedStorage.Shared.Movers.Pose (moving platform position and velocity over time).
return function(t)
	local Movers = require(game:GetService("ReplicatedStorage").Shared.Movers)
	local expect = t.expect
	local base = CFrame.new(10, 20, 0)
	local axis = Vector3.new(1, 0, 0)

	-- At time 0 with no phase, a platform sits at its starting spot.
	t.test("starts at its base", function()
		local cf = Movers.Pose(base, axis, 8, 4, 0, 0)
		expect.near((cf.Position - base.Position).Magnitude, 0, 1e-6)
	end)

	-- A quarter period later it's at the far end of its swing.
	t.test("reaches full amplitude after a quarter period", function()
		local cf = Movers.Pose(base, axis, 8, 4, 0, 1)
		expect.near(cf.Position.X, 18, 1e-6)
	end)

	-- At the far end it's momentarily stopped (so riders don't get flung).
	t.test("stops at the ends of its swing", function()
		local _, velocity = Movers.Pose(base, axis, 8, 4, 0, 1)
		expect.near(velocity.Magnitude, 0, 1e-6)
	end)

	-- It returns to the same place every period.
	t.test("repeats every period", function()
		local a = Movers.Pose(base, axis, 8, 4, 0.5, 0.7)
		local b = Movers.Pose(base, axis, 8, 4, 0.5, 4.7)
		expect.near((a.Position - b.Position).Magnitude, 0, 1e-6)
	end)

	-- Velocity matches how fast the position is actually changing.
	t.test("velocity matches the motion", function()
		local dt = 1e-4
		local a, velocity = Movers.Pose(base, axis, 8, 4, 0, 0.3)
		local b = Movers.Pose(base, axis, 8, 4, 0, 0.3 + dt)
		expect.near((b.Position.X - a.Position.X) / dt, velocity.X, 1e-2)
	end)
end

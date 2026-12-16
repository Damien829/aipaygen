return function(t)
	local visible = require(game:GetService("ReplicatedStorage").Shared.CosmeticVisible)
	local eye = Vector3.new(10, 0, 0)
	local camera = { ViewportSize = Vector2.new(800, 600) }
	function camera:WorldToViewportPoint(position)
		return Vector3.new(400, 300, 1)
	end

	t.test("on-screen cosmetics remain visible at 150 studs from the eye", function()
		t.expect.truthy(visible(camera, eye, eye + Vector3.new(90, 120, 0)))
	end)

	t.test("on-screen cosmetics beyond 150 studs are culled", function()
		t.expect.falsy(visible(camera, eye, eye + Vector3.new(-150.1, 0, 0)))
	end)
end

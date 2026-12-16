-- Client animation only. Allow a screen border for objects partly in view.
return function(camera, eye, position)
	if (position - eye).Magnitude > 150 then
		return false
	end
	local point = camera:WorldToViewportPoint(position)
	local size = camera.ViewportSize
	return point.Z > 0 and point.X >= -80 and point.X <= size.X + 80
		and point.Y >= -80 and point.Y <= size.Y + 80
end

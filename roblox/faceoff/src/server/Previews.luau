local Previews = {}

function Previews.new(characters, build, destination)
	local previews = {}
	local building = {}
	local function preparePreview(key, player)
		local def = characters[key]
		if not def or not def.Kit then
			return
		end
		if not previews[key] then
			if building[key] then
				if player then
					building[key][player] = true
				end
				return
			end
			local waiting = {}
			building[key] = waiting
			local ok, model = pcall(build, def)
			building[key] = nil
			if not ok or not model then
				return
			end
			model.Name = key
			previews[key] = model
			for other in waiting do
				task.defer(preparePreview, key, other)
			end
		end
		if not player then
			return
		end
		local folder = destination(player)
		if folder and not folder:FindFirstChild(key) then
			-- Count the copy, not the template: non-Archivable parts don't clone, and the client waits for this many.
			local copy = previews[key]:Clone()
			copy:SetAttribute("PreviewSize", #copy:GetDescendants())
			copy.Parent = folder
		end
	end
	return preparePreview
end

return Previews

-- Keep iPads and phones smooth. Each part and label is changed once, on this device only:
--   * Small parts (under 3 studs: lamps, stars, trim, pickups) stop casting shadows. Shadows were about
--     half of everything drawn in the lobby, and you can't see a 1-stud shadow anyway. Fighters keep theirs.
--   * Floating labels with no distance limit stop drawing past 220 studs (too small to read there anyway).
local Workspace = game:GetService("Workspace")

local SMALL = 3
local FAR = 220

local function tidy(d)
	if d:IsA("BasePart") then
		if d.CastShadow and d.Size.Magnitude < SMALL * 1.7 then
			local model = d:FindFirstAncestorWhichIsA("Model")
			if not (model and model:FindFirstChildOfClass("Humanoid")) then
				d.CastShadow = false
			end
		end
	elseif d:IsA("BillboardGui") then
		if d.MaxDistance > 1e6 and not d:FindFirstAncestorWhichIsA("PlayerGui") then
			d.MaxDistance = FAR
		end
	end
end

-- Fighters (Models with a Humanoid) are skipped above. New things are tidied as they appear.
for _, d in Workspace:GetDescendants() do
	tidy(d)
end
Workspace.DescendantAdded:Connect(tidy)

-- Moving platforms. Each one swings along an axis on a smooth sine wave timed by the shared server
-- clock (Workspace:GetServerTimeNow()), so the server (for bots) and every player's screen (for smooth
-- motion and their own physics) agree exactly where it is without sending positions every frame.
-- The platform's velocity is set too, so anyone standing on it rides along instead of sliding off.
local CollectionService = game:GetService("CollectionService")

local Movers = {}
Movers.Tag = "MovingPlatform"

-- Adds motion to an anchored part: `axis` (unit Vector3), `amplitude` (studs), `period` (seconds).
function Movers.Setup(part, axis, amplitude, period, phase)
	part:SetAttribute("MoveBase", part.CFrame)
	part:SetAttribute("MoveAxis", axis)
	part:SetAttribute("MoveAmp", amplitude)
	part:SetAttribute("MovePeriod", period)
	part:SetAttribute("MovePhase", phase or 0)
	CollectionService:AddTag(part, Movers.Tag)
end

-- Where a mover is at time `t`: returns its CFrame and velocity. Pure math, unit tested.
function Movers.Pose(base, axis, amplitude, period, phase, t)
	local w = 2 * math.pi / period
	local angle = w * t + phase
	local offset = axis * (amplitude * math.sin(angle))
	local velocity = axis * (amplitude * w * math.cos(angle))
	return base + offset, velocity
end

-- Moves every tagged platform to its pose for time `t`.
function Movers.Step(t)
	for _, part in CollectionService:GetTagged(Movers.Tag) do
		local base = part:GetAttribute("MoveBase")
		local axis = part:GetAttribute("MoveAxis")
		if base and axis and part:IsA("BasePart") then
			local cf, velocity = Movers.Pose(base, axis, part:GetAttribute("MoveAmp") or 0, part:GetAttribute("MovePeriod") or 6, part:GetAttribute("MovePhase") or 0, t)
			part.CFrame = cf
			part.AssemblyLinearVelocity = velocity
		end
	end
end

return Movers

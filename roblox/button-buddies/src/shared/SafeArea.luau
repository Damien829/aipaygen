-- Use the whole screen, Roblox's top bar row included, without hiding anything under Roblox's own
-- buttons (menu, chat, backpack) or the iPad / phone notch.
--   SafeArea.Hud(screen, scale?) -> the screen fills edge to edge (clear of the notch); returns a frame that
--                                   starts just under Roblox's top bar. Put buttons and text in that frame.
--                                   Pass the screen's UIScale if it has one, so the gap stays right.
--   SafeArea.Topbar(screen, bar) -> moves a small bar (coins, stars) up INTO Roblox's top bar row, in the
--                                   free gap between Roblox's left and right buttons. It shrinks to fit.
--   SafeArea.Fill(screen)        -> backgrounds, dims and flashes cover the whole screen.
local GuiService = game:GetService("GuiService")

local SafeArea = {}

-- How tall Roblox's top bar row is (58 on the current top bar; 36 on the old one).
local function topbarHeight()
	local height = GuiService.TopbarInset.Max.Y
	if height <= 0 then
		height = GuiService:GetGuiInset().Y
	end
	return height
end

function SafeArea.Fill(screen: ScreenGui)
	screen.ScreenInsets = Enum.ScreenInsets.None
	return screen
end

function SafeArea.Hud(screen: ScreenGui, scale: UIScale?): Frame
	screen.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	local safe = Instance.new("Frame")
	safe.Name = "Safe"
	safe.BackgroundTransparency = 1
	safe.BorderSizePixel = 0
	local function fit()
		local top = topbarHeight() / (scale and math.max(scale.Scale, 0.01) or 1)
		safe.Position = UDim2.fromOffset(0, top)
		safe.Size = UDim2.new(1, 0, 1, -top)
	end
	fit()
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(fit)
	if scale then
		scale:GetPropertyChangedSignal("Scale"):Connect(fit)
	end
	safe.Parent = screen
	return safe
end

function SafeArea.Topbar(screen: ScreenGui, bar: GuiObject)
	local row = Instance.new("ScreenGui")
	row.Name = screen.Name .. "Top"
	row.ResetOnSpawn = false
	row.ScreenInsets = Enum.ScreenInsets.None -- screen coordinates, same as GuiService.TopbarInset
	row.DisplayOrder = screen.DisplayOrder
	row.ZIndexBehavior = screen.ZIndexBehavior
	row.Enabled = screen.Enabled
	screen:GetPropertyChangedSignal("Enabled"):Connect(function()
		row.Enabled = screen.Enabled -- hidden whenever the main screen is (intro, photos...)
	end)
	local scale = Instance.new("UIScale")
	scale.Parent = bar
	bar.AnchorPoint = Vector2.new(0.5, 0.5)
	bar.Parent = row
	-- Center the bar in the free gap between Roblox's left and right buttons, shrinking (never growing)
	-- so it always fits with a little air around it.
	local function fit()
		local gap = GuiService.TopbarInset
		local height = topbarHeight()
		local size = bar.AbsoluteSize / math.max(scale.Scale, 0.01)
		if size.X < 1 or height < 1 then
			return
		end
		local fitWidth = math.huge
		if gap.Width > 60 then
			bar.Position = UDim2.fromOffset((gap.Min.X + gap.Max.X) / 2, height / 2)
			fitWidth = (gap.Width - 12) / size.X
		else
			-- (Older top bar, or not ready yet: its buttons sit in the corners, so the middle is free.)
			bar.Position = UDim2.new(0.5, 0, 0, height / 2)
		end
		scale.Scale = math.clamp(math.min(fitWidth, (height - 8) / size.Y), 0.5, 1)
	end
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(fit)
	bar:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	row.Parent = screen.Parent
	task.defer(fit)
	return row
end

return SafeArea

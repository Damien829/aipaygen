-- Readable 3D labels in the lobby: big station signs never pile on top of each other. When two would
-- overlap on screen, only the nearer one shows; far-away signs fade out. Your own name tag is hidden in
-- the lobby (you know who you are) so it never blocks the view.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local FAR = 160 -- studs: station signs farther than this are hidden

local signs = {}
local function collect()
	table.clear(signs)
	local lobby = Workspace:FindFirstChild("Lobby")
	if not lobby then
		return
	end
	for _, gui in lobby:GetDescendants() do
		if gui:IsA("BillboardGui") and (gui.Name == "Sign" or gui.Name == "Logo") and not gui:GetAttribute("PopRange") then
			table.insert(signs, gui)
		end
	end
end

local function anchorPosition(gui)
	local adornee = gui.Adornee or gui.Parent
	if adornee and adornee:IsA("BasePart") then
		return adornee.Position + gui.StudsOffset
	elseif adornee and adornee:IsA("Attachment") then
		return adornee.WorldPosition + gui.StudsOffset
	end
	return nil
end

task.spawn(function()
	Workspace:WaitForChild("Lobby", 60)
	task.wait(2)
	collect()
	local lastCollect = os.clock()
	while true do
		task.wait(0.2)
		if os.clock() - lastCollect > 10 then
			collect()
			lastCollect = os.clock()
		end
		local camera = Workspace.CurrentCamera
		if camera then
			local camPos = camera.CFrame.Position
			local view = camera.ViewportSize
			local pxPerStudAt1 = view.Y / (2 * math.tan(math.rad(camera.FieldOfView) / 2))
			local list = {}
			for _, gui in signs do
				local pos = gui.Parent and anchorPosition(gui)
				if pos then
					local dist = (pos - camPos).Magnitude
					table.insert(list, { Gui = gui, Pos = pos, Dist = dist })
				end
			end
			table.sort(list, function(a, b)
				return a.Dist < b.Dist
			end)
			local taken = {}
			for _, e in list do
				-- During the intro tour the tour's own big title names each stop, so world signs hide.
				local show = (e.Dist < FAR or e.Gui.Name == "Logo") and not player:GetAttribute("IntroPlaying")
				if show then
					local screen, onScreen = camera:WorldToViewportPoint(e.Pos)
					if onScreen then
						local k = pxPerStudAt1 / math.max(e.Dist, 1)
						local w = e.Gui.Size.X.Scale * k + e.Gui.Size.X.Offset
						local h = e.Gui.Size.Y.Scale * k + e.Gui.Size.Y.Offset
						local rect = { screen.X - w / 2, screen.Y - h / 2, screen.X + w / 2, screen.Y + h / 2 }
						for _, r in taken do
							if rect[1] < r[3] and rect[3] > r[1] and rect[2] < r[4] and rect[4] > r[2] then
								show = false
								break
							end
						end
						if show then
							table.insert(taken, rect)
						end
					end
				end
				if e.Gui.Enabled ~= show then
					e.Gui.Enabled = show
				end
			end
		end
	end
end)

-- The SMASH logo over the plaza: a drawn copy sits behind the image and shows whenever the image
-- can't load for this player (otherwise the sign would be empty).
task.spawn(function()
	local lobby = Workspace:WaitForChild("Lobby", 60)
	local board = lobby and lobby:FindFirstChild("Logo", true)
	if not board then
		return
	end
	local LogoArt = require(game:GetService("ReplicatedFirst"):WaitForChild("LogoArt"))
	local image = board:FindFirstChildOfClass("ImageLabel")
	local art, setTheme = LogoArt.Build(board, 1)
	local function check()
		-- Always the drawn logo: the same for every player, never a broken image.
		art.Visible = true
		if image then
			image.Visible = false
		end
	end
	check()
	local i = 1
	while board.Parent do
		task.wait(12)
		i = i % 3 + 1
		setTheme(i) -- the three colors take turns, like the images
		check()
	end
end)

-- Your own name tag: hidden in the lobby, shown in fights (where it helps to see the % and who's who).
RunService.Heartbeat:Connect(function()
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	local tag = head and head:FindFirstChild("FighterTag")
	if tag then
		local want = character:GetAttribute("Fighting") == true
		if tag.Enabled ~= want then
			tag.Enabled = want
		end
	end
end)

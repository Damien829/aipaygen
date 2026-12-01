-- Store-page shots (Studio only, never in the real game): while playing in Studio,
--   Ctrl+1  lobby hero shot (title, battle pads, hills)
--   Ctrl+2  fight shot (start a match first): low 3/4 angle on the action
--   Ctrl+3  close-up on you (great for the game icon: pick a cool character first)
--   Ctrl+4  wide shot of the training grounds and live sparring ring
--   Ctrl+0  hide / show all the UI (for clean screenshots)
-- Then capture with Studio's screenshot tool (or the Windows Snipping Tool) and upload in the Creator Dashboard.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

if not RunService:IsStudio() then
	return
end

local player = Players.LocalPlayer
local holding = nil -- the CFrame to hold the camera on, or nil
local hidden = {}

local function fighterNear(position, radius)
	for _, model in game:GetService("CollectionService"):GetTagged("Fighter") do
		local root = model:FindFirstChild("HumanoidRootPart")
		if root and model ~= player.Character and (root.Position - position).Magnitude < radius then
			return root
		end
	end
	return nil
end

local SHOTS = {
	[Enum.KeyCode.One] = function()
		return CFrame.lookAt(Vector3.new(-28, 16, 34), Vector3.new(0, 14, -40))
	end,
	[Enum.KeyCode.Two] = function()
		local me = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not me then
			return nil
		end
		local other = fighterNear(me.Position, 60)
		local mid = other and (me.Position + other.Position) / 2 or me.Position
		return CFrame.lookAt(mid + Vector3.new(-9, 3, 17), mid + Vector3.new(0, 1.5, 0))
	end,
	[Enum.KeyCode.Three] = function()
		local me = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not me then
			return nil
		end
		local front = me.CFrame.LookVector
		return CFrame.lookAt(me.Position + front * 7 + Vector3.new(0, 1.8, 0), me.Position + Vector3.new(0, 1.2, 0))
	end,
	[Enum.KeyCode.Four] = function()
		return CFrame.lookAt(Vector3.new(-40, 18, 44), Vector3.new(-72, 4, 8))
	end,
}

UserInputService.InputBegan:Connect(function(input)
	if not (UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl)) then
		return
	end
	if input.KeyCode == Enum.KeyCode.Zero then
		local gui = player:FindFirstChild("PlayerGui")
		if next(hidden) then
			for screen in hidden do
				screen.Enabled = true
			end
			hidden = {}
		elseif gui then
			for _, screen in gui:GetChildren() do
				if screen:IsA("ScreenGui") and screen.Enabled then
					screen.Enabled = false
					hidden[screen] = true
				end
			end
		end
		return
	end
	local shot = SHOTS[input.KeyCode]
	if shot then
		local cf = shot()
		if holding and cf == nil then
			holding = nil
		else
			holding = cf
		end
	elseif input.KeyCode == Enum.KeyCode.Nine then
		holding = nil -- Ctrl+9: give the camera back
		Workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
	end
end)

RunService:BindToRenderStep("MixStoreShot", Enum.RenderPriority.Last.Value, function()
	if holding then
		local camera = Workspace.CurrentCamera
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = 55
		camera.CFrame = holding
	end
end)

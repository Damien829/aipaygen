-- Player bases: assignment, crystals on pads, the coin vault, the base lock and intruder push-out.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)
local Economy = require(script.Parent.Economy)
local Visuals = require(script.Parent.Visuals)
local World = require(script.Parent.World)

local Plots = {}

local plots = {} -- array from World.Build
local plotOf = {} -- [Player] = plot
local lastCollect = {} -- [Player] = os.clock()

-- Set by Heist: called when someone triggers the prompt on a crystal in a base.
Plots.OnCrystalPrompt = nil :: ((Player, any, number) -> ())?
-- Set by Heist: called just before a lock pushes an intruder out of a base.
Plots.OnIntruderPushed = nil :: ((Player) -> ())?

local EMPTY_PAD = Color3.fromRGB(60, 60, 75)

local function now()
	return Workspace:GetServerTimeNow()
end

function Plots.Get(player)
	return plotOf[player]
end

function Plots.All()
	return plots
end

-- Pads currently held by a thief ([index] = true); their crystals are hidden and earn nothing.
local function carried(plot)
	plot.Carried = plot.Carried or {}
	return plot.Carried
end

function Plots.IsLocked(plot)
	return plot.LockUntil ~= nil and now() < plot.LockUntil
end

-- Rendering ------------------------------------------------------------------
function Plots.RenderPad(owner, index)
	local plot = plotOf[owner]
	local data = DataService.Get(owner)
	if not plot or not data then
		return
	end
	plot.Models = plot.Models or {}
	local old = plot.Models[index]
	if old then
		old:Destroy()
		plot.Models[index] = nil
	end
	local pad = plot.Pads[index]
	if not pad then
		return
	end
	local maxSlots = Economy.GetMaxSlots(owner)
	pad.Color = index <= maxSlots and plot.Accent or EMPTY_PAD
	pad.Transparency = index <= maxSlots and 0 or 0.6
	pad.Material = index <= maxSlots and Enum.Material.Neon or Enum.Material.SmoothPlastic

	local crystal = data.Crystals[tostring(index)]
	if not crystal or carried(plot)[index] then
		return
	end
	local part = Visuals.Crystal(crystal.T, crystal.M, { Spin = true })
	local height = part.Size.Y / 2 + 1.4
	part.CFrame = CFrame.new(pad.Position + Vector3.new(0, height, 0))
	local prompt = Visuals.Prompt(part, "Steal", Config.CrystalTitle(crystal.T, crystal.M), Config.StealHold, 9)
	prompt:SetAttribute("OwnerId", owner.UserId)
	prompt:SetAttribute("Refund", math.floor(Config.CrystalPrice(crystal.T, crystal.M) * Config.SellRefund))
	prompt.Triggered:Connect(function(player)
		if Plots.OnCrystalPrompt then
			Plots.OnCrystalPrompt(player, plot, index)
		end
	end)
	part.Parent = plot.Model
	plot.Models[index] = part
end

function Plots.Refresh(owner)
	local plot = plotOf[owner]
	if not plot then
		return
	end
	for i in plot.Pads do
		Plots.RenderPad(owner, i)
	end
end

function Plots.SetCarried(owner, index, isCarried)
	local plot = plotOf[owner]
	if not plot then
		return
	end
	carried(plot)[index] = isCarried or nil
	Plots.RenderPad(owner, index)
end

-- Base themes (cosmetic) ---------------------------------------------------------
function Plots.ApplyTheme(plot, themeKey)
	local theme = Config.Styles.Theme.Items[themeKey or "Default"] or Config.Styles.Theme.Items.Default
	local floorColor = theme.Floor or plot.DefaultFloor[1]
	local floorMaterial = theme.FloorMaterial or plot.DefaultFloor[2]
	local wallColor = theme.Wall or plot.DefaultWall[1]
	local wallMaterial = theme.WallMaterial or plot.DefaultWall[2]
	plot.Accent = theme.Accent or plot.Color
	plot.Floor.Color = floorColor
	plot.Floor.Material = floorMaterial
	for _, wall in plot.Walls do
		wall.Color = wallColor
		wall.Material = wallMaterial
	end
	plot.Beam.Color = plot.Accent
	plot.Home.Color = plot.Accent
	if plot.Owner then
		Plots.Refresh(plot.Owner)
	end
end

-- Assignment -----------------------------------------------------------------
function Plots.Assign(player)
	if not player.Parent then
		return nil -- left while loading; never hold a base for someone who is gone
	end
	for _, plot in plots do
		if not plot.Owner then
			plot.Owner = player
			plot.Carried = {}
			plot.Models = {}
			plot.LockUntil = nil
			plot.LockReadyAt = nil
			plotOf[player] = plot
			player:SetAttribute("PlotIndex", plot.Index)
			player:SetAttribute("LockUntil", 0)
			player:SetAttribute("LockReadyAt", 0)
			plot.SignLabels[1].Text = player.DisplayName .. "'s Base"
			plot.SignLabels[1].TextColor3 = plot.Color:Lerp(Color3.new(1, 1, 1), 0.5)
			Plots.Refresh(player)

			-- Offline earnings.
			local data = DataService.Get(player)
			if data and data.LastSave > 0 then
				local away = math.clamp(os.time() - data.LastSave, 0, Config.OfflineHours * 3600)
				local earned = math.floor(Economy.BaseIncome(player) * Economy.GetMultiplier(player) * away * Config.OfflineRate)
				if earned > 0 then
					data.Vault += earned
					task.delay(3, function()
						if player.Parent then
							Economy.Toast(player, "While you were away your crystals made " .. Format.Number(earned) .. " coins! Collect them in your base.")
						end
					end)
				end
			end
			return plot
		end
	end
	return nil
end

function Plots.Release(player)
	local plot = plotOf[player]
	plotOf[player] = nil
	lastCollect[player] = nil
	if not plot then
		return
	end
	for _, model in plot.Models or {} do
		model:Destroy()
	end
	plot.Models = {}
	plot.Carried = {}
	plot.Owner = nil
	plot.LockUntil = nil
	plot.LockReadyAt = nil
	plot.Laser.Transparency = 1
	plot.LockLabels[1].Text = ""
	plot.SignLabels[1].Text = "Empty base"
	plot.SignLabels[1].TextColor3 = Color3.new(1, 1, 1)
	plot.SignLabels[2].Text = ""
	plot.VaultLabels[2].Text = "0"
	Plots.ApplyTheme(plot, "Default")
	for _, pad in plot.Pads do
		pad.Color = EMPTY_PAD
		pad.Transparency = 0
		pad.Material = Enum.Material.SmoothPlastic
	end
end

function Plots.SendHome(player)
	local plot = plotOf[player]
	local character = player.Character
	if plot and character and character.Parent then
		character:PivotTo(plot.SpawnCFrame)
	end
end

-- Lock -------------------------------------------------------------------------
function Plots.Lock(player, force)
	local plot = plotOf[player]
	if not plot then
		return false
	end
	local t = now()
	if Plots.IsLocked(plot) then
		if not force then
			Economy.Toast(player, "Your base is already locked.")
			return false
		end
	elseif not force and plot.LockReadyAt and t < plot.LockReadyAt then
		Economy.Toast(player, "Lock recharging: " .. math.ceil(plot.LockReadyAt - t) .. "s")
		Economy.Offer(player, "InstantLock", "Need it NOW? Instant Lock skips the cooldown.", 45)
		return false
	end
	local duration = Config.LockDuration
	if Economy.HasPass(player, "LongLock") then
		duration *= Config.LongLockMultiplier
	end
	plot.LockUntil = math.max(t, plot.LockUntil or 0) + duration
	plot.LockReadyAt = plot.LockUntil + Config.LockCooldown
	player:SetAttribute("LockUntil", plot.LockUntil)
	player:SetAttribute("LockReadyAt", plot.LockReadyAt)
	Economy.Toast(player, "Base locked for " .. duration .. " seconds!")
	return true
end

-- Collect plate ------------------------------------------------------------------
local function collect(player, plot)
	local data = DataService.Get(player)
	if not data or (lastCollect[player] and os.clock() - lastCollect[player] < 0.5) then
		return
	end
	lastCollect[player] = os.clock()
	local amount = math.floor(data.Vault)
	if amount < 1 then
		return
	end
	data.Vault -= amount
	Economy.AddCoins(player, amount)
	plot.VaultLabels[2].Text = "0"
	Remotes.Notify:FireClient(player, { Type = "Collect", Amount = amount, Position = plot.Collect.Position })
end

-- Main loops -----------------------------------------------------------------------
function Plots.Init(worldPlots)
	plots = worldPlots
	-- Lets the HUD's income ignore crystals a thief is carrying (Economy can't require Plots).
	Economy.GetCarried = function(player)
		local plot = plotOf[player]
		return plot and plot.Carried
	end
	for _, plot in plots do
		plot.Collect.Touched:Connect(function(hit)
			local character = hit.Parent
			local player = character and Players:GetPlayerFromCharacter(character)
			if player and plot.Owner == player then
				collect(player, plot)
			end
		end)
	end

	-- Income: every second each crystal adds to its owner's vault.
	task.spawn(function()
		while true do
			task.wait(1)
			for _, plot in plots do
				local owner = plot.Owner
				local data = owner and DataService.Get(owner)
				if data then
					local base = Economy.BaseIncome(owner, plot.Carried)
					local income = base * Economy.GetMultiplier(owner)
					data.Vault += income
					plot.VaultLabels[2].Text = Format.Number(data.Vault)
					plot.SignLabels[2].Text = "+" .. Format.Number(income) .. "/s"
					Economy.Push(owner)
				end
			end
		end
	end)

	-- Lock visuals + push intruders out of locked bases.
	task.spawn(function()
		while true do
			task.wait(0.25)
			local t = now()
			for _, plot in plots do
				local locked = plot.Owner ~= nil and Plots.IsLocked(plot)
				plot.Laser.Transparency = locked and 0.35 or 1
				plot.LockLabels[1].Text = locked and ("LOCKED " .. math.ceil(plot.LockUntil - t) .. "s") or ""
				if locked then
					for _, other in Players:GetPlayers() do
						local character = other.Character
						local root = character and character:FindFirstChild("HumanoidRootPart")
						if other ~= plot.Owner and root and World.InPlot(plot, root.Position) then
							if Plots.OnIntruderPushed then
								Plots.OnIntruderPushed(other)
							end
							character:PivotTo(plot.GateCFrame)
							Economy.Toast(other, "That base is locked!")
						end
					end
				end
			end
		end
	end)
end

return Plots

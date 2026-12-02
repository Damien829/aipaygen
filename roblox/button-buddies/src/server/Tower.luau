-- The towers: platforms, glass bridges and five kinds of buttons, plus checkpoints, helper stars,
-- the goo, the finish and run timers.
--   Hold     - the bridge is solid while someone stands on a button (either side)
--   Timed    - step on it once: the bridge stays for a few seconds (a countdown shows)
--   Duo      - a BIG button: two buddies stand on it together (alone in the tower? one is enough)
--   Moving   - like Hold, but the near button slides left and right
--   Elevator - the next platform is high up; holding a button lifts the elevator plank
-- Playing alone in a tower makes every button more generous, so solo is always possible.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local TowerSpec = require(ReplicatedStorage.Shared.TowerSpec)
local Analytics = require(script.Parent.Analytics)
local Build = require(script.Parent.Build)
local DataService = require(script.Parent.DataService)
local Profile = require(script.Parent.Profile)

local B = Config.Buttons
local L = Config.Layout
local RED = Color3.fromRGB(255, 80, 80)

local Tower = {}

local towers = {} -- [key] = { Key, Def, Folder, Stages = { stage } }
local runs = {} -- [Player] = { Tower, Checkpoint, Start, Hinted = {}, Finished }
Tower.Runs = runs
Tower.GetBuddies = function(_player)
	return {}
end -- set by Teams

local function colorFor(def, i)
	return def.Colors[(i - 1) % #def.Colors + 1]
end

-- Building ------------------------------------------------------------------------------------------------
local function buildBridge(folder, from, to, color, holes)
	local tiles = {}
	local startZ = from.Z + L.Platform.Z / 2
	local endZ = to.Z - L.Platform.Z / 2
	-- Tiles exactly fill the gap (no sliver before the next platform); holes never at either end.
	local count = math.max(1, math.ceil((endZ - startZ) / L.TileLength))
	local length = (endZ - startZ) / count
	for t = 0, count - 1 do
		if holes and t % 3 == 1 and t < count - 1 then
			continue
		end
		local a = (t + 0.5) / count
		local pos = Vector3.new(from.X + (to.X - from.X) * a, from.Y + (to.Y - from.Y) * a - L.Platform.Y / 2, startZ + (t + 0.5) * length)
		local tile = Build.Part({
			Name = "BridgeTile",
			Size = Vector3.new(L.TileWidth, 1, length - 0.1),
			CFrame = CFrame.new(pos),
			Color = color,
			Material = Enum.Material.Glass,
			Transparency = 0.85,
			CanCollide = false,
			Parent = folder,
		})
		CollectionService:AddTag(tile, "BBBridge") -- clients add the shimmer
		table.insert(tiles, tile)
	end
	return tiles
end

local function plate(folder, position, diameter, label)
	local p = Build.Disc(folder, position + Vector3.new(0, 0.3, 0), diameter, RED, "Button")
	Build.Part({ Name = "ButtonRim", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, diameter + 1, diameter + 1), CFrame = CFrame.new(position + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(40, 40, 50), CanCollide = false, Parent = folder })
	local text = Build.Sign(p, label, Color3.new(1, 1, 1), UDim2.fromScale(4, 2), 4.5, 120) -- a big icon, sized in studs
	text.Parent.Name = "ButtonSign" -- (Labels.client: only the nearest one shows, on a pill)
	return { Part = p, Label = text, Home = position, Radius = diameter / 2, LastBy = {} }
end

local function buildTower(key)
	local def = Config.Towers[key]
	local folder = Instance.new("Model")
	folder.Name = "Tower_" .. key
	local tower = { Key = key, Def = def, Folder = folder, Stages = {} }
	local n = #def.Stages
	-- Platforms.
	for i = 0, n do
		local top = TowerSpec.PlatformTop(key, i)
		local p = Build.Part({
			Name = "Platform" .. i,
			Size = L.Platform,
			CFrame = CFrame.new(top - Vector3.new(0, L.Platform.Y / 2, 0)),
			Color = i == 0 and def.Floor or colorFor(def, i),
			Parent = folder,
		})
		if i > 0 and i < n then
			Build.Sign(p, (i == n - 1 and "⭐ " or "") .. "Stage " .. i, Color3.new(1, 1, 1), UDim2.fromScale(7, 1.8), 9, 100) -- sized in studs
		end
		if i == 0 then
			Build.Sign(p, def.Icon .. " " .. def.Name, def.Accent, UDim2.fromScale(16, 3.4), 14, 200) -- sized in studs, high above the start
		end
		if i == n then
			local pad = Build.Disc(folder, top + Vector3.new(0, 0.3, 0), 12, Color3.fromRGB(255, 210, 60), "FinishPad")
			Build.Sign(pad, "🏆 FINISH!", Color3.fromRGB(255, 220, 90), UDim2.fromScale(10, 2.6), 8, 160)
			local light = Instance.new("PointLight")
			light.Color = Color3.fromRGB(255, 220, 120)
			light.Range = 20
			light.Parent = pad
		end
	end
	-- Stages.
	for i = 1, n do
		local s = def.Stages[i]
		local from = TowerSpec.PlatformTop(key, i - 1)
		local to = TowerSpec.PlatformTop(key, i)
		local color = colorFor(def, i)
		local stage = { Index = i, Type = s.Type, Plates = {}, Tiles = {}, SolidUntil = 0, Solid = false }
		local nearZ = from.Z + L.Platform.Z / 2 - 4
		local farZ = to.Z - L.Platform.Z / 2 + 4
		if s.Type == "Elevator" then
			-- A long plank in the gap that rises from the lower platform to the higher one.
			local midX = (from.X + to.X) / 2
			local gap = (to.Z - L.Platform.Z / 2) - (from.Z + L.Platform.Z / 2)
			local lift = Build.Part({
				Name = "Elevator",
				Size = Vector3.new(L.Zig + L.TileWidth + 2, 1.2, gap - 0.4),
				CFrame = CFrame.new(midX, from.Y - 0.6, (from.Z + to.Z) / 2),
				Color = color,
				Material = Enum.Material.Glass,
				Transparency = 0.2,
				Parent = folder,
			})
			stage.Lift = lift
			stage.LiftLow = from.Y - 0.6
			stage.LiftHigh = to.Y - 0.6
			Build.Sign(lift, "⬆ ELEVATOR", Color3.new(1, 1, 1), UDim2.fromScale(7, 1.8), 3, 80)
			table.insert(stage.Plates, plate(folder, Vector3.new(from.X - 7, from.Y, nearZ - 3), 6, "⬆️"))
			table.insert(stage.Plates, plate(folder, Vector3.new(to.X - 7, to.Y, farZ + 3), 6, "⬆️"))
		else
			stage.Tiles = buildBridge(folder, from, to, color, s.Holes)
			if s.Type == "Duo" then
				local p = plate(folder, Vector3.new(from.X, from.Y, nearZ - 2), B.DuoRadius * 2, "🧍🧍")
				p.Duo = true
				table.insert(stage.Plates, p)
				table.insert(stage.Plates, plate(folder, Vector3.new(to.X + 4, to.Y, farZ), 6, "⬇️"))
			else
				local label = Config.ButtonIcons[s.Type] or "⬇️"
				local a = plate(folder, Vector3.new(from.X + 4, from.Y, nearZ), 6, label)
				a.Moving = s.Type == "Moving"
				table.insert(stage.Plates, a)
				table.insert(stage.Plates, plate(folder, Vector3.new(to.X - 4, to.Y, farZ), 6, s.Type == "Timed" and "⏱️" or "⬇️"))
			end
		end
		tower.Stages[i] = stage
	end
	-- The goo sea under the tower.
	local first = TowerSpec.PlatformTop(key, 0)
	local last = TowerSpec.PlatformTop(key, n)
	local goo = Build.Part({
		Name = "Goo",
		Size = Vector3.new(160, 2, last.Z - first.Z + 140),
		CFrame = CFrame.new(first.X + L.Zig / 2, TowerSpec.GooY(key) + 8, (first.Z + last.Z) / 2),
		Color = def.Goo,
		Material = Enum.Material.Neon,
		Transparency = 0.25,
		CanCollide = false,
		Parent = folder,
	})
	local bubbles = Instance.new("ParticleEmitter")
	bubbles.Color = ColorSequence.new(def.Goo, Color3.new(1, 1, 1))
	bubbles.Size = NumberSequence.new(1.2, 0)
	bubbles.Lifetime = NumberRange.new(1, 2)
	bubbles.Rate = 25
	bubbles.Speed = NumberRange.new(2, 5)
	bubbles.EmissionDirection = Enum.NormalId.Top
	bubbles.Parent = goo
	folder.Parent = workspace
	return tower
end

-- Who is pressing --------------------------------------------------------------------------------------------
local function pressers()
	local list = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if root and humanoid and humanoid.Health > 0 then
			table.insert(list, { Root = root, Player = player })
		end
	end
	for _, model in CollectionService:GetTagged("BuddyBot") do -- (Studio test helper and future buddy bots)
		local root = model:FindFirstChild("HumanoidRootPart")
		if root then
			table.insert(list, { Root = root })
		end
	end
	return list
end

local function on(platePart, radius, root)
	local d = root.Position - platePart.Position
	return Vector3.new(d.X, 0, d.Z).Magnitude <= radius and d.Y > -1 and d.Y < 6
end

local function playersIn(key)
	local count = 0
	for _, run in runs do
		if run.Tower == key then
			count += 1
		end
	end
	return count
end

local function setBridge(stage, solid, fading)
	if stage.Solid ~= solid or stage.Fading ~= fading then
		for _, tile in stage.Tiles do
			tile.CanCollide = solid
			tile.Transparency = not solid and 0.85 or (fading and 0.45 or 0.05)
			tile:SetAttribute("Fading", fading)
		end
		stage.Solid = solid
		stage.Fading = fading
	end
end

local function lightPlate(p, pressedBy)
	if pressedBy then
		local data = pressedBy.Player and DataService.Get(pressedBy.Player)
		local skin = data and Config.ButtonSkins[data.Skin] or Config.ButtonSkins.Classic
		p.Part.Color = skin.Color
	else
		p.Part.Color = RED
	end
end

-- The button / bridge loop (10x a second; elevators move every frame).
local function tick(now)
	local all = pressers()
	for key, tower in towers do
		local solo = playersIn(key) <= 1
		for _, stage in tower.Stages do
			local pressedAny, timedPress = false, false
			for _, p in stage.Plates do
				if p.Moving then
					p.Part.CFrame = CFrame.new(p.Home + Vector3.new(math.sin(now * 0.8) * 6, 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90))
				end
				local count, first = 0, nil
				for _, who in all do
					if on(p.Part, p.Radius, who.Root) then
						count += 1
						first = first or who
						if who.Player then
							if not p.LastBy[who.Player] or now - p.LastBy[who.Player] > 1 then
								Profile.Quest(who.Player, "Press", 1)
								Remotes.Notify:FireClient(who.Player, { Type = "Press", Position = p.Part.Position })
							end
							p.LastBy[who.Player] = now
							stage.LastPress = stage.LastPress or {}
							stage.LastPress[who.Player] = now
						end
					end
				end
				local active = count >= 1
				if p.Duo then
					active = count >= 2 or (solo and count >= 1)
					p.Label.Text = active and "✅🏃" or (count == 1 and "🧍➕❓" or "🧍🧍")
				end
				lightPlate(p, active and first or nil)
				if active then
					pressedAny = true
					if stage.Type == "Timed" or p.Duo then
						timedPress = true
					end
				end
			end
			if stage.Type == "Timed" or stage.Type == "Duo" then
				if timedPress then
					local seconds = stage.Type == "Duo" and B.DuoSeconds or (solo and B.TimedSolo or B.TimedCoop)
					stage.SolidUntil = now + seconds
				elseif pressedAny then
					stage.SolidUntil = math.max(stage.SolidUntil, now + (solo and B.LingerSolo or B.LingerCoop))
				end
				local left = stage.SolidUntil - now
				for _, p in stage.Plates do
					if (stage.Type == "Timed" or p.Duo) and left > 0 then
						p.Label.Text = "⏱️ " .. math.ceil(left)
					elseif stage.Type == "Timed" then
						p.Label.Text = "⏱️"
					end
				end
			elseif pressedAny then
				stage.SolidUntil = now + (solo and B.LingerSolo or B.LingerCoop)
			end
			-- Elevator solo help: standing on the plank alone in the tower lifts it.
			if stage.Lift and solo then
				for _, who in all do
					local d = who.Root.Position - stage.Lift.Position
					if math.abs(d.X) < stage.Lift.Size.X / 2 and math.abs(d.Z) < stage.Lift.Size.Z / 2 and d.Y > 0 and d.Y < 6 then
						stage.SolidUntil = math.max(stage.SolidUntil, now + 1.5)
					end
				end
			end
			if stage.Lift then
				stage.LiftUp = now < stage.SolidUntil
			else
				local solid = now < stage.SolidUntil
				setBridge(stage, solid, solid and not pressedAny and stage.SolidUntil - now < 2.5)
			end
		end
	end
end

local function moveLifts(dt)
	for _, tower in towers do
		for _, stage in tower.Stages do
			local lift = stage.Lift
			if lift then
				local target = stage.LiftUp and stage.LiftHigh or stage.LiftLow
				local y = lift.Position.Y
				local step = math.clamp(target - y, -B.LiftSpeed * dt, B.LiftSpeed * dt)
				if math.abs(step) > 0.001 then
					lift.CFrame = lift.CFrame + Vector3.new(0, step, 0)
					lift.AssemblyLinearVelocity = Vector3.new(0, step / math.max(dt, 1e-3), 0)
				else
					lift.AssemblyLinearVelocity = Vector3.zero
				end
			end
		end
	end
end

-- Runs: travel, checkpoints, goo, finish -----------------------------------------------------------------------
local function notifyRun(player, run)
	Remotes.Notify:FireClient(player, {
		Type = "Run",
		Tower = run and run.Tower,
		Checkpoint = run and run.Checkpoint or 0,
		Stages = run and #Config.Towers[run.Tower].Stages or 0,
		Start = run and run.ServerStart,
	})
end

function Tower.Travel(player, key)
	local def = Config.Towers[key]
	local data = DataService.Get(player)
	local character = player.Character
	if not def or not data or not character then
		return false
	end
	local testAll = RunService:IsStudio() and workspace:GetAttribute("UnlockAll") == true -- (Studio test switch)
	if not def.Training and not testAll and not Config.TowerUnlocked(key, data.Wins) then
		Profile.Toast(player, "🔒 " .. def.Name .. " unlocks at " .. def.Wins .. " wins. You have " .. data.Wins .. ".")
		return false
	end
	local run = { Tower = key, Checkpoint = 0, Start = os.clock(), ServerStart = workspace:GetServerTimeNow(), Hinted = {} }
	runs[player] = run
	character:PivotTo(CFrame.lookAt(TowerSpec.SpawnAt(key, 0), TowerSpec.SpawnAt(key, 1)))
	notifyRun(player, run)
	local first = def.Stages[1]
	Remotes.Notify:FireClient(player, { Type = "Hint", Text = (def.Hints and def.Hints[1]) or Config.ButtonHelp[first.Type], Picture = (def.Pictures and def.Pictures[1]) or Config.ButtonPictures[first.Type] })
	run.Hinted[1] = true
	return true
end

function Tower.LeaveRun(player)
	runs[player] = nil
	notifyRun(player, nil)
end

local function reachCheckpoint(player, run, i)
	run.Checkpoint = i
	local def = Config.Towers[run.Tower]
	local data = DataService.Get(player)
	if data then
		data.BestStage[run.Tower] = math.max(data.BestStage[run.Tower] or 0, i)
	end
	if i < #def.Stages then
		Profile.AddStars(player, Config.Rewards.Checkpoint, "Checkpoint")
		Profile.Quest(player, "Checkpoint", 1)
		Analytics.Onboarding(player, Analytics.Steps.FirstCheckpoint)
		Remotes.Notify:FireClient(player, { Type = "Checkpoint", Index = i, Stages = #def.Stages })
	end
	-- Helper stars: anyone who held this stage's buttons in the last few seconds helped you cross.
	local stage = towers[run.Tower].Stages[i]
	local now = os.clock()
	for helper, at in stage.LastPress or {} do
		if helper ~= player and helper.Parent and now - at <= B.HelpWindow then
			Profile.AddStars(helper, Config.Rewards.Help, "Help")
			Profile.Quest(helper, "Help", 1)
			Analytics.Onboarding(helper, Analytics.Steps.FirstHelp)
			local hd = DataService.Get(helper)
			if hd then
				hd.Helps += 1
			end
			Profile.Toast(helper, "💖 You helped " .. player.DisplayName .. " cross! +⭐ " .. Config.Rewards.Help, Color3.fromRGB(255, 150, 200))
			Remotes.Notify:FireClient(player, { Type = "Thanks", Name = helper.DisplayName })
		end
	end
	-- First time at the start of the next stage: a one-line hint.
	local nextStage = def.Stages[i + 1]
	if nextStage and not run.Hinted[i + 1] then
		run.Hinted[i + 1] = true
		Remotes.Notify:FireClient(player, { Type = "Hint", Text = (def.Hints and def.Hints[i + 1]) or Config.ButtonHelp[nextStage.Type], Picture = (def.Pictures and def.Pictures[i + 1]) or Config.ButtonPictures[nextStage.Type] })
	end
	notifyRun(player, run)
end

local function finish(player, run)
	run.Finished = true
	local key = run.Tower
	local def = Config.Towers[key]
	local data = DataService.Get(player)
	local seconds = os.clock() - run.Start
	if not data then
		return
	end
	local stars = 0
	if def.Training then
		local first = not data.TrainingDone
		data.TrainingDone = true
		Analytics.Onboarding(player, Analytics.Steps.TrainingDone)
		if first then
			stars += Config.Rewards.TutorialDone
		end
		Profile.Celebrate(player, "YOU'RE READY!", "Now climb Candy Tower. It's best with a buddy: one holds, one crosses!", "🎓")
	else
		Profile.AddWin(player)
		Analytics.Onboarding(player, Analytics.Steps.FirstWin)
		stars += Config.Rewards.Win
		local firstHere = (data.TowerWins[key] or 0) == 0
		data.TowerWins[key] = (data.TowerWins[key] or 0) + 1
		if firstHere then
			stars += Config.Rewards.TowerFirstWin
		end
		Profile.Quest(player, "Win", 1)
	end
	-- Finished with a buddy (a teammate also reached the top in this run, or is up there now)?
	local duoWith = nil
	for _, buddy in Tower.GetBuddies(player) do
		local br = runs[buddy]
		if br and br.Tower == key and (br.Finished or br.Checkpoint >= #def.Stages - 1) then
			duoWith = buddy
		end
	end
	if duoWith and not def.Training then
		stars += Config.Rewards.DuoWinBonus
		Profile.Quest(player, "DuoWin", 1)
		if Tower.OnDuoFinish then
			Tower.OnDuoFinish(key, player, duoWith, seconds)
		end
	end
	Analytics.TowerDone(player, key, duoWith ~= nil, seconds)
	Profile.AddStars(player, stars, def.Training and "Training" or "Win")
	Remotes.Notify:FireClient(player, {
		Type = "Finish",
		Tower = def.Name,
		TowerKey = key,
		Seconds = seconds,
		Stars = stars,
		Buddy = duoWith and duoWith.DisplayName or nil,
		Dance = data.Dance,
		Training = def.Training == true,
		Fireworks = Profile.HasPass(player, "Supporter"),
	})
	Remotes.Notify:FireAllClients({ Type = "Confetti", Position = TowerSpec.PlatformTop(key, #def.Stages) })
	if not def.Training then
		Profile.Feed("🏆 " .. player.DisplayName .. " climbed " .. def.Name .. "!" .. (duoWith and (" (with " .. duoWith.DisplayName .. ")") or ""))
	end
	task.delay(6, function()
		if runs[player] == run and player.Parent and Tower.SendHome then
			Tower.SendHome(player)
		end
	end)
end

local function watchRuns()
	for player, run in runs do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and not run.Finished then
			local pos = root.Position
			local key = run.Tower
			local n = #Config.Towers[key].Stages
			if pos.Y < TowerSpec.GooY(key) + 10 then
				-- In the goo: pop back to your checkpoint (no death screen, no waiting).
				character:PivotTo(CFrame.lookAt(TowerSpec.SpawnAt(key, run.Checkpoint), TowerSpec.SpawnAt(key, math.min(run.Checkpoint + 1, n))))
				root.AssemblyLinearVelocity = Vector3.zero
				Remotes.Notify:FireClient(player, { Type = "Splash" })
			else
				-- Checkpoints only count in order (you can't skip ahead by falling onto a platform).
				local nextI = run.Checkpoint + 1
				if nextI <= n and TowerSpec.OnPlatform(key, nextI, pos) then
					reachCheckpoint(player, run, nextI)
					if nextI == n then
						finish(player, run)
					end
				end
			end
		end
	end
end

function Tower.Build()
	for key in Config.Towers do
		towers[key] = buildTower(key)
	end
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		moveLifts(dt)
		acc += dt
		if acc >= 0.1 then
			acc = 0
			local now = os.clock()
			tick(now)
			watchRuns()
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		runs[player] = nil
	end)
end

-- Respawned (reset): back to your checkpoint if you're in a tower.
function Tower.OnCharacter(player, character)
	local run = runs[player]
	if run and not run.Finished then
		task.wait()
		character:PivotTo(CFrame.new(TowerSpec.SpawnAt(run.Tower, run.Checkpoint)))
		return true
	end
	return false
end

return Tower

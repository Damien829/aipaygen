-- The guided first fight: a brand-new player lands in a Dojo arena with a friendly Training Robot
-- right after the intro, and learns one thing at a time (move, double jump, punch, heavy, special,
-- knock it off). Every step is checked on the server. Skippable any time; returning players never
-- see it. Finishing gives a small coin gift.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Analytics = require(script.Parent.Analytics)
local Arena = require(script.Parent.Arena)
local Combat = require(script.Parent.Combat)
local DataService = require(script.Parent.DataService)
local Match = require(script.Parent.Match)
local Npc = require(script.Parent.Npc)
local Profile = require(script.Parent.Profile)

local Tutorial = {}
Tutorial.Reward = 100
-- Every step done pays a few coins on the spot (the first one lands about 10 seconds in), so a new player
-- feels rewarded right away. 6 steps x 25 + 100 at the end + the 150 start coins = 400: exactly enough
-- for the first paint (Chrome) the moment the tutorial ends.
Tutorial.StepCoins = 25

-- Picture first, then 3-4 short words (many players can't read well yet). Pc = keyboard wording,
-- Touch = phone/tablet wording.
local STEPS = {
	{ Id = "Move", Title = "🏃 Walk to the robot!", Pc = "Use A and D to move.", Touch = "Use the stick on the left to move." },
	{ Id = "Jump", Title = "⬆️ Jump two times!", Pc = "Press Space, then Space again in the air.", Touch = "Tap JUMP, then tap it again in the air." },
	{ Id = "Punch", Title = "👊 Punch it 3 times!", Pc = "Click to punch.", Touch = "Tap JAB to punch.", Goal = 3 },
	{ Id = "Heavy", Title = "💥 Big hit!", Pc = "Press E for your heavy attack.", Touch = "Tap the red button for your heavy attack." },
	{ Id = "Special", Title = "⚡ Special move!", Pc = "Press Q for your special.", Touch = "Tap the yellow button for your special." },
	{ Id = "KO", Title = "🚀 Knock it off!", Pc = "Its damage is high now. Hit it hard (E) and it flies!", Touch = "Its damage is high now. Hit it hard and it flies!" },
}

local runs = {} -- [Player] = run

local function send(run, coins)
	local step = STEPS[run.Step]
	if not step or not run.Player.Parent then
		return
	end
	Remotes.Notify:FireClient(run.Player, {
		Type = "Tutorial",
		Step = run.Step,
		Total = #STEPS,
		Title = step.Title,
		Pc = step.Pc,
		Touch = step.Touch,
		Count = step.Goal and run.Count or nil,
		Goal = step.Goal,
		Coins = coins,
	})
end

local function finish(run, completed)
	if run.Finished then
		return
	end
	run.Finished = true
	local player = run.Player
	runs[player] = nil
	local data = DataService.Get(player)
	if data then
		data.TutorialDone = true
		data.SeenHelp = true -- the tutorial taught it; no need to pop the help panel too
		if completed then
			data.Coins += Tutorial.Reward
			Analytics.CoinsEarned(player, Tutorial.Reward, data.Coins, "Onboarding", "Tutorial")
			Profile.AddXP(player, Config.TutorialXP) -- level 1 right away
		end
	end
	if player.Parent then
		Remotes.Notify:FireClient(player, { Type = "TutorialDone", Completed = completed })
		if completed then
			Profile.Celebrate(player, "YOU'RE READY TO SMASH!", "+" .. Tutorial.Reward .. " coins.\nPress PLAY to fight for real!", "🏆")
		end
		Profile.Push(player)
	end
	task.delay(completed and 2.5 or 0.2, function()
		if player.Parent and Match.EntryOf(player) == run.Entry then
			Match.SendHome(player)
		end
		run.Ctx.Done = true
		Arena.Release(run.Ctx)
	end)
end

local function advance(run)
	local data = DataService.Get(run.Player)
	if data then
		data.Coins += Tutorial.StepCoins
		Analytics.CoinsEarned(run.Player, Tutorial.StepCoins, data.Coins, "Onboarding", "TutorialStep")
		Profile.Push(run.Player)
	end
	run.Step += 1
	run.Count = 0
	if run.Step > #STEPS then
		finish(run, true)
		return
	end
	if STEPS[run.Step].Id == "KO" and run.Dummy and Combat.Alive(run.Dummy) then
		Combat.SetDamage(run.Dummy, 130) -- one good hit sends it flying
	end
	send(run, data and Tutorial.StepCoins or nil)
end

-- Damage / attack events from Combat (wired up in Main and below).
function Tutorial.OnDamage(attacker, target)
	local run = attacker.Player and runs[attacker.Player]
	if not run or target ~= run.Dummy then
		return
	end
	local id = STEPS[run.Step] and STEPS[run.Step].Id
	if id == "Punch" and run.LastKind == "Light" then
		run.Count += 1
		if run.Count >= STEPS[run.Step].Goal then
			advance(run)
		else
			send(run)
		end
	elseif id == "Heavy" and run.LastKind == "Heavy" then
		advance(run)
	end
end

Combat.Hooks.OnAttack = function(rec, kind)
	local run = rec.Player and runs[rec.Player]
	if not run then
		return
	end
	run.LastKind = kind
	if STEPS[run.Step] and STEPS[run.Step].Id == "Special" and (kind == "Special" or kind == "Super") then
		task.delay(0.6, function()
			if runs[rec.Player] == run and STEPS[run.Step] and STEPS[run.Step].Id == "Special" then
				advance(run)
			end
		end)
	end
end

-- Watches movement steps and keeps the robot near its spot.
local function watch(run)
	while not run.Finished and run.Player.Parent do
		task.wait(0.15)
		local rec = Combat.ForPlayer(run.Player)
		local root = rec and rec.Root
		local id = STEPS[run.Step] and STEPS[run.Step].Id
		if root and root.Parent then
			if id == "Move" then
				local dummyRoot = run.Dummy and run.Dummy.Root
				local near = dummyRoot and (dummyRoot.Position - root.Position).Magnitude < 9
				if near or math.abs(root.Position.X - run.StartX) > 14 then
					advance(run)
				end
			elseif id == "Jump" then
				run.MaxY = math.max(run.MaxY or root.Position.Y, root.Position.Y)
				run.GroundY = run.GroundY or root.Position.Y
				if run.MaxY - run.GroundY > 11 then -- higher than one jump can reach: that was a double jump
					advance(run)
				end
			end
		end
		-- Put the robot back if it wandered off (not during the knock-off step).
		local d = run.Dummy
		if d and d.Root and d.Root.Parent and id ~= "KO" then
			local idle = os.clock() - d.LastHitAt
			if idle > 3 and (d.Root.Position - run.DummySpot).Magnitude > 6 then
				Combat.Respawn(d, CFrame.lookAt(run.DummySpot, run.DummySpot - Vector3.new(1, 0, 0)), 0)
			end
		end
	end
end

local function onKO(run, rec)
	if run.Finished then
		return
	end
	if rec == run.Dummy then
		if STEPS[run.Step] and STEPS[run.Step].Id == "KO" then
			Combat.NotifyCtx(run.Ctx, { Type = "KO", Position = rec.Root.Position, Name = rec.Name, Model = rec.Model, Left = 0 })
			advance(run)
		else
			Combat.Respawn(rec, CFrame.lookAt(run.DummySpot, run.DummySpot - Vector3.new(1, 0, 0)), 0)
		end
	else
		-- The player fell off: no lives to lose here, just come back.
		task.delay(0.6, function()
			if not run.Finished and Combat.Alive(rec) then
				Combat.Respawn(rec, Arena.Facing(run.Ctx, run.Ctx.Spawns[1]), 1)
			end
		end)
	end
end

-- Starts the tutorial for a player who hasn't done it (called after their intro ends).
local starting = {} -- players whose Dojo is being built right now (Arena.Build yields)
function Tutorial.MaybeStart(player)
	local data = DataService.Get(player)
	if not data or data.TutorialDone or runs[player] or starting[player] or Profile.GetActivity(player) then
		return false
	end
	local rec = Combat.ForPlayer(player)
	if not rec or not Combat.Alive(rec) then
		return false
	end
	local slot = Arena.Acquire()
	if not slot then
		return false -- every arena is busy; they can still play normally
	end
	starting[player] = true
	local ok, ctx = pcall(Arena.Build, slot, "Dojo")
	starting[player] = nil
	if not ok or not player.Parent or Profile.GetActivity(player) then
		if ok then
			Arena.Release(ctx)
		else
			Arena.FreeSlot(slot)
		end
		return false
	end
	ctx.Kind = "Tutorial"
	ctx.Mode = "Tutorial"
	ctx.Phase = "Fight"
	ctx.Banner = "TRAINING · learn the moves"
	Profile.SetActivity(player, "Tutorial")
	local run = { Player = player, Ctx = ctx, Step = 1, Count = 0 }
	runs[player] = run
	ctx.OnKO = function(koRec)
		onKO(run, koRec)
	end

	local entry = { Player = player, Name = player.DisplayName, Stocks = 1, MaxStocks = 1, KOs = 0, Ctx = ctx }
	run.Entry = entry
	ctx.Entries = { entry }
	Match.Track(player, entry)
	Match.Place(entry, ctx, ctx.Spawns[1])
	Combat.SetLocked(rec, false)
	run.StartX = ctx.Spawns[1].X

	-- The robot: a training dummy (it never fights back).
	run.DummySpot = ctx.Spawns[2]
	local dummy = Npc.Spawn(ctx, {
		Name = "Training Robot",
		Loadout = { Head = "Bolt", Arms = "Gloves", Legs = "Treads" },
		Color = Color3.fromRGB(255, 200, 120),
		Weight = 1,
		Speed = 0,
		IsDummy = true,
	}, run.DummySpot)
	run.Dummy = dummy
	local dummyEntry = { Name = "Training Robot", Stocks = 1, MaxStocks = 1, KOs = 0, Ctx = ctx, Rec = dummy }
	dummy.Entry = dummyEntry
	table.insert(ctx.Entries, dummyEntry)

	Match.Broadcast(ctx)
	send(run)
	task.spawn(watch, run)
	return true
end

function Tutorial.Skip(player)
	local run = runs[player]
	if run then
		finish(run, false)
	end
end

function Tutorial.ClearPlayer(player)
	local run = runs[player]
	if run then
		run.Finished = true
		runs[player] = nil
		run.Ctx.Done = true
		Arena.Release(run.Ctx)
	end
end

Tutorial.Steps = STEPS
return Tutorial

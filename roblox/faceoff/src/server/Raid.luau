-- Boss Raid (co-op): 1-4 players team up against one giant boss with a health bar and three phases.
--   Phase 1: the boss brawls.
--   Phase 2 (below 66%): ENRAGED. It moves faster and slams the ground (a red ring warns first).
--   Phase 3 (below 33%): LAST STAND. Slams come faster and two Junk Bots join.
-- Every hit on the boss takes health off the bar; knocking it off the stage takes a big chunk.
-- Players have 3 lives each. Everyone out (or time up) = the boss wins. Kid-friendly rewards:
-- coins and Star XP for trying, more for winning, and a title + trail the first time you beat it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Analytics = require(script.Parent.Analytics)
local Milestones = require(script.Parent.Milestones)
local Arena = require(script.Parent.Arena)
local Combat = require(script.Parent.Combat)
local Match = require(script.Parent.Match)
local Npc = require(script.Parent.Npc)
local Profile = require(script.Parent.Profile)

local F = Config.Fight
local R = Config.Raid

local Raid = {}

local raids = {} -- [ctx] = raid

local function now()
	return os.clock()
end

local function sendHP(raid, force)
	local t = now()
	if not force and t - (raid.LastHPSent or 0) < 0.15 then
		raid.HPDirty = true
		return
	end
	raid.LastHPSent = t
	raid.HPDirty = false
	Combat.NotifyCtx(raid.Ctx, { Type = "BossHP", Name = R.Boss.Name, HP = math.max(0, math.ceil(raid.HP)), Max = raid.Max, Phase = raid.Phase })
end

local function heroesAlive(raid)
	local list = {}
	for _, entry in raid.Ctx.Entries do
		if entry.Player and not entry.Out and not entry.Left and entry.Rec and Combat.Alive(entry.Rec) then
			table.insert(list, entry)
		end
	end
	return list
end

local function anyHeroIn(raid)
	for _, entry in raid.Ctx.Entries do
		if entry.Player and not entry.Out and not entry.Left then
			return true
		end
	end
	return false
end

local function setBanner(raid, text)
	raid.Ctx.Banner = text
	Match.Broadcast(raid.Ctx)
end

local function spawnMinion(raid, position)
	local ctx = raid.Ctx
	local def = R.Minion
	local entry = { Name = def.Name, Stocks = 1, MaxStocks = 1, KOs = 0, Ctx = ctx, Team = "Boss" }
	local rec = Npc.Spawn(ctx, def, position, "Boss")
	rec.Entry = entry
	entry.Rec = rec
	table.insert(ctx.Entries, entry)
	return entry
end

local function hurtBoss(raid, amount)
	if raid.Over or amount <= 0 then
		return
	end
	raid.HP -= amount
	local k = raid.HP / raid.Max
	if raid.Phase == 1 and k <= R.Phase2 then
		raid.Phase = 2
		local boss = raid.BossRec
		if boss then
			boss.SpeedMult = (boss.SpeedMult or 1) * 1.25
			Combat.ApplyStats(boss)
		end
		setBanner(raid, "👹 " .. R.Boss.Name .. " is ENRAGED!")
		Combat.NotifyCtx(raid.Ctx, { Type = "BossPhase", Phase = 2, Text = "ENRAGED!" })
	elseif raid.Phase == 2 and k <= R.Phase3 then
		raid.Phase = 3
		setBanner(raid, "👹 LAST STAND! Finish it!")
		Combat.NotifyCtx(raid.Ctx, { Type = "BossPhase", Phase = 3, Text = "LAST STAND!" })
		local spawns = raid.Ctx.Spawns
		spawnMinion(raid, spawns[3] or spawns[1])
		spawnMinion(raid, spawns[4] or spawns[2])
		Match.Broadcast(raid.Ctx)
	end
	sendHP(raid)
end

-- Damage hook (from Main): hits on the boss come off its health bar.
function Raid.OnDamage(attacker, target, amount)
	local raid = target and target.Ctx and raids[target.Ctx]
	if not raid or target ~= raid.BossRec then
		return
	end
	if attacker and attacker.Entry then
		attacker.Entry.BossDamage = (attacker.Entry.BossDamage or 0) + amount
	end
	-- Keep the boss heavy: its knockback % never climbs high, so the fight is about the health bar.
	if target.Damage > R.MaxBossDamage then
		Combat.SetDamage(target, R.MaxBossDamage)
	end
	hurtBoss(raid, amount)
end

-- Ground slam: a red ring warns where it will land, then everyone inside it gets launched.
local function slam(raid)
	local heroes = heroesAlive(raid)
	if #heroes == 0 then
		return
	end
	local ctx = raid.Ctx
	local target = heroes[math.random(1, #heroes)].Rec
	local x = math.clamp(target.Root.Position.X, ctx.Origin.X - ctx.StageHalf, ctx.Origin.X + ctx.StageHalf)
	local spot = Vector3.new(x, ctx.Origin.Y, ctx.PlaneZ or ctx.Origin.Z)
	Combat.NotifyCtx(ctx, { Type = "BossSlam", Position = spot, Radius = R.SlamRadius, Warn = R.SlamWarn })
	task.wait(R.SlamWarn)
	if raid.Over then
		return
	end
	Combat.NotifyCtx(ctx, { Type = "BossSlamHit", Position = spot, Radius = R.SlamRadius })
	local t = now()
	for _, entry in heroesAlive(raid) do
		local rec = entry.Rec
		local p = rec.Root.Position
		if math.abs(p.X - spot.X) <= R.SlamRadius and p.Y - spot.Y < 7 and (rec.InvulnUntil or 0) < t then
			Combat.SetDamage(rec, rec.Damage + R.SlamDamage)
			local dir = p.X >= spot.X and 1 or -1
			Combat.Launch(rec, Vector3.new(dir * (28 + rec.Damage * 0.25), 62, 0), 0.4, true)
		end
	end
end

local function onKO(raid, rec, position)
	local ctx = raid.Ctx
	local entry = rec.Entry
	if not entry or entry.Out or raid.Over then
		return
	end
	-- The boss: knocked off the stage = a big chunk of health, then it climbs back on.
	if rec == raid.BossRec then
		Match.Park(rec)
		Combat.NotifyCtx(ctx, { Type = "KO", Position = position, Name = entry.Name, Model = rec.Model, Left = 1 })
		hurtBoss(raid, raid.Max * R.KOHit)
		if rec.LastHitBy and rec.LastHitBy.Entry and rec.LastHitBy.Entry.Player then
			rec.LastHitBy.Entry.KOs += 1
		end
		task.wait(1.4)
		if raid.Over or Combat.Get(rec.Model) ~= rec then
			return
		end
		Combat.SetDamage(rec, 0)
		Arena.Halo(ctx, ctx.RespawnPoint)
		Combat.Respawn(rec, Arena.Facing(ctx, ctx.RespawnPoint + Vector3.new(0, 3 * (rec.Scale - 1), 0)))
		return
	end
	Match.Park(rec)
	entry.Stocks -= 1
	local b = ctx.Bounds
	local spot = Vector3.new(math.clamp(position.X, b.MinX, b.MaxX), math.clamp(position.Y, b.MinY, b.MaxY), ctx.PlaneZ)
	Combat.NotifyCtx(ctx, { Type = "KO", Position = spot, Name = entry.Name, Model = rec.Model, Left = entry.Stocks })
	if entry.Stocks <= 0 then
		entry.Out = true
		rec.Out = true
		if not entry.Player then
			task.delay(0.3, function()
				if rec.Model.Parent then
					rec.Model:Destroy()
				end
			end)
		end
		Match.Broadcast(ctx)
		return
	end
	Match.Broadcast(ctx)
	task.wait(F.RespawnDelay)
	if raid.Over or entry.Out or Combat.Get(rec.Model) ~= rec then
		return
	end
	Arena.Halo(ctx, ctx.RespawnPoint)
	Combat.Respawn(rec, Arena.Facing(ctx, ctx.RespawnPoint))
end

local function finish(raid, won)
	if raid.Over then
		return
	end
	raid.Over = true
	local ctx = raid.Ctx
	ctx.Phase = "Over"
	ctx.Banner = won and "BOSS DEFEATED!" or (R.Boss.Name .. " wins this time...")
	sendHP(raid, true)
	Match.Broadcast(ctx)
	local heroes = 0
	for _, entry in ctx.Entries do
		if entry.Player then
			heroes += 1
		end
	end
	for _, entry in ctx.Entries do
		local player = entry.Player
		if player and player.Parent and not entry.Left and Match.EntryOf(player) == entry then
			Analytics.MatchOutcome(player, "Raid", ctx.Name, won, won and 1 or 2)
			Milestones.Result(player, won)
			local summary = Profile.RaidResult(player, { Won = won, Players = heroes, KOs = entry.KOs, Damage = entry.BossDamage or 0, Party = Match.PartyMates(player, ctx) > 0 })
			if summary then
				Remotes.Notify:FireClient(player, {
					Type = "Results",
					Raid = true,
					Mode = "Raid",
					Won = won,
					Place = won and 1 or 2,
					Of = heroes,
					KOs = entry.KOs,
					BossDamage = math.floor(entry.BossDamage or 0),
					Boss = R.Boss.Name,
					Coins = summary.Coins,
					CoinEventMult = summary.CoinEventMult,
					XP = summary.XP,
					Trophies = 0,
					Streak = 0,
					BossWins = summary.BossWins,
					FirstClear = summary.FirstClear,
					Featured = summary.Featured,
					Rookie = summary.Rookie,
					PartyBonus = summary.PartyBonus,
					PartyQuest = summary.PartyQuest,
					Before = summary.Before,
					After = summary.After,
					Ticks = summary.Ticks,
				})
			end
		end
	end
	task.wait(4.5)
	for _, entry in ctx.Entries do
		local player = entry.Player
		if player and player.Parent and Match.EntryOf(player) == entry then
			Match.SendHome(player)
		end
	end
	ctx.Done = true
	raids[ctx] = nil
	Arena.Release(ctx)
end

local function run(raid)
	local ctx = raid.Ctx
	local nextSlam = now() + R.SlamEvery[1]
	while not raid.Over do
		task.wait(0.2)
		if raid.HPDirty then
			sendHP(raid)
		end
		if raid.HP <= 0 then
			finish(raid, true)
			return
		end
		if not anyHeroIn(raid) then
			finish(raid, false)
			return
		end
		if ctx.EndsAt and workspace:GetServerTimeNow() >= ctx.EndsAt then
			finish(raid, false)
			return
		end
		if raid.Phase >= 2 and now() >= nextSlam then
			nextSlam = now() + R.SlamEvery[raid.Phase == 2 and 1 or 2]
			task.spawn(slam, raid)
		end
	end
end

-- Starts a raid for these players (called by Match when the Raid pad's countdown ends).
function Raid.Start(players)
	local slot = Arena.Acquire()
	if not slot then
		for _, player in players do
			Profile.Toast(player, "All arenas are busy. The raid starts in a moment!")
		end
		return false
	end
	local ok, ctx = pcall(Arena.Build, slot, R.Arena)
	if not ok then
		Arena.FreeSlot(slot)
		warn("[Raid] build failed:", ctx)
		return false
	end
	ctx.Kind = "Raid"
	ctx.Mode = "Raid"
	ctx.Phase = "Fight"
	ctx.Entries = {}
	ctx.EndsAt = workspace:GetServerTimeNow() + R.TimeLimit
	local raid = { Ctx = ctx, Phase = 1, Max = R.BaseHP + R.HPPerPlayer * #players }
	-- (Studio testing only: a workspace attribute "RaidHP" sets the boss health.)
	local testHP = game:GetService("RunService"):IsStudio() and tonumber(workspace:GetAttribute("RaidHP"))
	if testHP then
		raid.Max = testHP
	end
	raid.HP = raid.Max
	raids[ctx] = raid
	ctx.OnKO = function(rec, position)
		onKO(raid, rec, position)
	end
	for i, player in players do
		Profile.SetActivity(player, "Raid")
		local entry = { Player = player, Name = player.DisplayName, Stocks = F.Stocks, MaxStocks = F.Stocks, KOs = 0, Ctx = ctx, Team = "Hero" }
		table.insert(ctx.Entries, entry)
		Match.Track(player, entry)
		local spots = { 1, 3, 5, 6 }
		Match.Place(entry, ctx, ctx.Spawns[spots[i]] or ctx.Spawns[1], 2)
	end
	local bossEntry = { Name = R.Boss.Name, Stocks = 1, MaxStocks = 1, KOs = 0, Ctx = ctx, Team = "Boss", Boss = true }
	local okBoss, boss = pcall(Npc.Spawn, ctx, R.Boss, ctx.Spawns[2], "Boss")
	if not okBoss then
		-- Never leave the team stuck in an arena with no boss.
		warn("[Raid] boss spawn failed:", boss)
		raid.Over = true
		for _, player in players do
			if player.Parent and Match.EntryOf(player) and Match.EntryOf(player).Ctx == ctx then
				Match.SendHome(player)
				Profile.Toast(player, "The boss didn't show up. Try the raid again!")
			end
		end
		ctx.Done = true
		raids[ctx] = nil
		Arena.Release(ctx)
		return false
	end
	boss.Entry = bossEntry
	bossEntry.Rec = boss
	table.insert(ctx.Entries, bossEntry)
	raid.BossRec = boss
	ctx.Banner = "👹 BOSS RAID: beat " .. R.Boss.Name .. " together!"
	Match.Broadcast(ctx)
	sendHP(raid, true)
	for _, player in players do
		Milestones.Record(player, "FirstMatchStart")
	end
	task.spawn(function()
		local okRun, err = pcall(run, raid)
		if not okRun then
			warn("[Raid] error:", err)
			if not raid.Over then
				pcall(finish, raid, false)
			end
		end
	end)
	return true
end

function Raid.Init()
	Match.StartRaid = Raid.Start
	Players.PlayerRemoving:Connect(function(player)
		for _, raid in raids do
			for _, entry in raid.Ctx.Entries do
				if entry.Player == player then
					entry.Left = true
				end
			end
		end
	end)
end

return Raid

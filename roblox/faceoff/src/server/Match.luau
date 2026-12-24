-- Lobby queue pads -> 1v1 Ranked or Free-for-All rounds. A bot fills in if you wait alone,
-- so nobody ever sits in an empty queue. 3 lives each; last one standing wins.
local Players = game:GetService("Players")
local TextChatService = game:GetService("TextChatService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local QueueWait = require(ReplicatedStorage.Shared.QueueWait)
local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Arena = require(script.Parent.Arena)
local Combat = require(script.Parent.Combat)
local DataService = require(script.Parent.DataService)
local Npc = require(script.Parent.Npc)
local Profile = require(script.Parent.Profile)
local Weapons = require(script.Parent.Weapons)
local Analytics = require(script.Parent.Analytics)
local Milestones = require(script.Parent.Milestones)
local Guard = require(script.Parent.Guard)
local Lava = require(script.Parent.Lava)
local TagRoster = require(script.Parent.TagRoster)

local F = Config.Fight

local Match = {}

local MODES = {
	Ranked = { Max = 2, Title = "1v1 RANKED" },
	FFA = { Max = F.FFAMax, Title = "FREE-FOR-ALL" },
	Raid = { Max = Config.Raid.MaxPlayers, Title = "👹 BOSS RAID (co-op)" },
	Chaos = { Max = Config.Chaos.Max, Title = "🌪️ CHAOS FFA" },
	KotH = { Max = Config.KotH.Max, Title = "👑 KING OF THE HILL" },
	Duo = { Max = 4, Title = "👥 2v2 TEAMS" },
	Tag = { Max = 4, Title = "🤝 TAG TEAM" },
}
-- Free-for-all style queues: start WaitSeconds after the 2nd player joins (or when full);
-- alone for BotFillSeconds? bots fill in.
local GROUP_MODES = {
	FFA = { Max = F.FFAMax, SoloBots = 2 },
	Chaos = { Max = Config.Chaos.Max, SoloBots = Config.Chaos.SoloBots },
	KotH = { Max = Config.KotH.Max, SoloBots = Config.KotH.SoloBots },
	Duo = { Max = 4, SoloBots = 3, Teams = true }, -- bots always fill both teams up to 2 each
	Tag = { Max = 4, SoloBots = 3, Teams = true },
}
local readyAt = {} -- [mode] = when the queue reached 2 players
local CHALLENGE_SECONDS = 20 -- how long a challenge waits for an answer
local challenges = {} -- [target Player] = { From = Player, At = os.clock() }
local challengeWait = {} -- [sender Player] = { [target Player] = os.clock() before which they can't challenge again }
local CHALLENGE_COOLDOWN = 15 -- per pair, so nobody can flood someone with popups
local DECLINE_COOLDOWN = 90 -- after a "No thanks", that sender waits longer before asking the same player again
local SENDER_WINDOW, SENDER_MAX = 60, 5 -- nobody sends more than 5 challenges a minute, to anyone
local TARGET_GAP = 10 -- a player gets at most one new challenge popup every 10 seconds
local sentLog = {} -- [sender Player] = { os.clock() of each recent send }
local lastPopup = {} -- [target Player] = os.clock() of their last challenge popup
local blocked = {} -- [Player] = { [userId] = true }: players whose challenges they never see

-- Block list: Roblox's own block list (sent by the client) plus in-game blocks. Either way round
-- counts: if one player blocked the other, no challenge passes between them.
local function isBlocked(a, b)
	local la, lb = blocked[a], blocked[b]
	return (la and la[b.UserId]) or (lb and lb[a.UserId]) or false
end

-- Roblox's privacy settings: if these two can't chat with each other (age or parental settings),
-- they can't send each other challenges either.
local function canInteract(a, b)
	local ok, allowed = pcall(TextChatService.CanUsersChatAsync, TextChatService, a.UserId, b.UserId)
	return ok and allowed == true
end


local function bothReady(a, b)
	local ra, rb = Combat.ForPlayer(a), Combat.ForPlayer(b)
	return ra ~= nil and rb ~= nil and Combat.Alive(ra) and Combat.Alive(rb)
end

local queues = { Ranked = {}, FFA = {}, Raid = {}, Chaos = {}, KotH = {}, Duo = {}, Tag = {} }
local queueEntries = {} -- [Player] = { JoinedAt, InvitedAt?, Skip? }
local queueOf = {} -- [Player] = mode
local entryOf = {} -- [Player] = entry while in a match
local pads = {} -- [mode] = { Part = BasePart, Label = TextLabel }
local lobbySpawn = CFrame.new(0, 5, 0)
local rng = Random.new()
local busyToastAt = {} -- [Player] = os.clock() of the last "arenas busy" toast

-- Every live match: who is fighting, the mode and the arena (for the Social Club's screens).
function Match.LiveFights()
	local seen, list = {}, {}
	for _, entry in entryOf do
		local ctx = entry.Ctx
		if ctx and not seen[ctx] and ctx.Kind == "Match" then
			seen[ctx] = true
			local names = {}
			for _, e in ctx.Entries do
				table.insert(names, e.Name)
			end
			local mode = ctx.Mode == "Private" and "Friendly 1v1" or (MODES[ctx.Mode] and MODES[ctx.Mode].Title or tostring(ctx.Mode))
			table.insert(list, { Names = names, Mode = mode, Arena = ctx.Name or "Arena" })
		end
	end
	return list
end

local function serverNow()
	return Workspace:GetServerTimeNow()
end

function Match.LobbyCFrame()
	local angle = rng:NextNumber(0, math.pi * 2)
	return lobbySpawn * CFrame.new(math.cos(angle) * 6, 0, math.sin(angle) * 6)
end

-- Queues ------------------------------------------------------------------------------------------
local function leaveQueue(player, quiet)
	local mode = queueOf[player]
	if not mode then
		return
	end
	local index = table.find(queues[mode], player)
	if index then
		table.remove(queues[mode], index)
	end
	queueOf[player] = nil
	queueEntries[player] = nil
	if not quiet and player.Parent then
		Remotes.Notify:FireClient(player, { Type = "Queue", Mode = nil })
	end
end

local function joinQueue(player, mode)
	Analytics.MatchQueued(player, mode)
	table.insert(queues[mode], player)
	queueOf[player] = mode
	queueEntries[player] = { JoinedAt = os.clock() }
	Milestones.Record(player, "FirstQueue")
	Remotes.Notify:FireClient(player, { Type = "Queue", Mode = mode, Since = serverNow() })
end

local function botWait(player, now)
	local entry = queueEntries[player]
	return QueueWait.remaining(F.BotFillSeconds, F.InviteWaitSeconds, entry.InvitedAt, now - entry.JoinedAt, entry.Skip)
end

function Match.QueueInviteTap(player)
	local mode = queueOf[player]
	if (mode ~= "FFA" and mode ~= "Ranked") or #queues[mode] ~= 1 then
		return
	end
	local entry = queueEntries[player]
	local now = os.clock()
	if not entry.InvitedAt and botWait(player, now) > 0 then
		entry.InvitedAt = now - entry.JoinedAt
		Remotes.Notify:FireClient(player, { Type = "QueueWait", Until = serverNow() + botWait(player, now) })
	end
end

local function onPad(position, pad)
	local part = pad.Part
	local offset = position - part.Position
	return Vector3.new(offset.X, 0, offset.Z).Magnitude < math.min(part.Size.Y, part.Size.Z) / 2 and offset.Y > -2 and offset.Y < 9
end

-- Sends the current arena / match state to every player still in it.
function Match.Broadcast(ctx)
	local fighters = {}
	for _, entry in ctx.Entries do
		table.insert(fighters, {
			Name = entry.Name,
			Model = entry.Rec and entry.Rec.Model,
			Stocks = entry.Stocks,
			MaxStocks = entry.MaxStocks,
			Out = entry.Out,
			Bot = entry.Player == nil,
			Boss = entry.Boss,
			Hero = entry.Player ~= nil,
			Team = entry.Team ~= "Hero" and entry.Team ~= "Boss" and entry.Team or nil, -- 2v2 Red / Blue
		})
	end
	local payload = {
		Phase = ctx.Phase,
		Kind = ctx.Kind,
		Mode = ctx.Mode,
		Ranked = ctx.Ranked,
		Arena = ctx.Name,
		Light = ctx.Light,
		Origin = ctx.Origin,
		PlaneZ = ctx.PlaneZ,
		StageHalf = ctx.StageHalf,
		Bounds = ctx.Bounds,
		EndsAt = ctx.EndsAt,
		Banner = ctx.Banner,
		Fighters = fighters,
	}
	for _, entry in ctx.Entries do
		local player = entry.Player
		if player and player.Parent and entryOf[player] == entry and not entry.Left then
			Remotes.Match:FireClient(player, payload)
		end
	end
end

-- Puts a player's current character into the arena at `position`.
function Match.Place(entry, ctx, position, invuln)
	local rec = Combat.ForPlayer(entry.Player)
	if not rec then
		return nil
	end
	Combat.SetCtx(rec, ctx)
	rec.Entry = entry
	rec.Team = entry.Team
	entry.Rec = rec
	Combat.Respawn(rec, Arena.Facing(ctx, position), invuln or 0.5)
	Combat.SetLocked(rec, ctx.Phase ~= "Fight")
	return rec
end

function Match.SendHome(player)
	entryOf[player] = nil
	Profile.SetActivity(player, nil)
	if not player.Parent then
		return
	end
	local rec = Combat.ForPlayer(player)
	if rec then
		Combat.SetCtx(rec, Combat.LobbyCtx)
		rec.Entry = nil
		rec.Team = nil
		rec.Locked = false
		Combat.Respawn(rec, Match.LobbyCFrame(), 1)
	end
	Remotes.Match:FireClient(player, { Phase = "None" })
end

function Match.Track(player, entry)
	entryOf[player] = entry
end

function Match.EntryOf(player)
	return entryOf[player]
end

-- Stops a KO'd fighter where they are until they respawn (so they don't fall forever).
function Match.Park(rec)
	if rec.Root and rec.Root.Parent then
		rec.Root.AssemblyLinearVelocity = Vector3.zero
		rec.Root.Anchored = true
	end
	if rec.Player then
		Remotes.Notify:FireClient(rec.Player, { Type = "Parked" })
	end
end

local function unpark(rec)
	if rec.Root and rec.Root.Parent then
		rec.Root.Anchored = false
	end
end
Match.Unpark = unpark

-- Results ------------------------------------------------------------------------------------------
-- Parties ----------------------------------------------------------------------------------------------
-- Invite anyone in this server (same safety as challenges: their chat settings, rate limits, block list).
-- The leader picks a mode and the party follows onto the same pad. Sharing a match = +10% Star XP.
local partyOf = {} -- [Player] = { Members = { Player, ... } } (Members[1] is the leader)
local partyInvites = {} -- [target Player] = { From = Player, At = os.clock() }

local function partySend(party)
	local names = {}
	for _, member in party.Members do
		table.insert(names, member.DisplayName)
	end
	for _, member in party.Members do
		if member.Parent then
			Remotes.Notify:FireClient(member, { Type = "Party", Members = names, Leader = party.Members[1].DisplayName })
		end
	end
end

local function leaveParty(player)
	local party = partyOf[player]
	if not party then
		return
	end
	partyOf[player] = nil
	local index = table.find(party.Members, player)
	if index then
		table.remove(party.Members, index)
	end
	if player.Parent then
		Remotes.Notify:FireClient(player, { Type = "Party", Members = {} })
	end
	if #party.Members == 1 then
		local last = party.Members[1]
		partyOf[last] = nil
		if last.Parent then
			Remotes.Notify:FireClient(last, { Type = "Party", Members = {} })
			Profile.Toast(last, "Your party ended.")
		end
	elseif #party.Members > 1 then
		partySend(party)
	end
end

-- How many of your party share this match with you.
function Match.PartyMates(player, ctx)
	local party = partyOf[player]
	if not party or not ctx or not ctx.Entries then
		return 0
	end
	local count = 0
	for _, entry in ctx.Entries do
		if entry.Player and entry.Player ~= player and partyOf[entry.Player] == party then
			count += 1
		end
	end
	return count
end

local function award(ctx, entry)
	if entry.Rewarded or not entry.Player then
		return
	end
	entry.Rewarded = true
	local player = entry.Player
	if not player.Parent then
		return
	end
	local won = entry.Place == 1
	Analytics.MatchOutcome(player, ctx.Mode, ctx.Name, won, entry.Place)
	if queues[ctx.Mode] then
		Milestones.Result(player, won)
	end
	Analytics.Onboarding(player, Analytics.Steps.FirstMatchDone)
	if won then
		Analytics.Onboarding(player, Analytics.Steps.FirstWin)
	end
	local summary = Profile.MatchResult(player, {
		Won = won,
		Placement = entry.Place,
		Players = #ctx.Entries,
		KOs = entry.KOs,
		Ranked = ctx.Ranked,
		RankedBot = ctx.RankedBot,
		Bots = ctx.HasBots,
		Private = ctx.Mode == "Private",
		Friend = entry.WithFriend == true,
		Mode = ctx.Mode,
		Party = Match.PartyMates(player, ctx) > 0,
	})
	if Match.PartyMates(player, ctx) > 0 then
		Analytics.PartyStep(player, 4)
	end
	local data = DataService.Get(player)
	if data and (data.Wins or 0) + (data.Losses or 0) >= 2 then
		Analytics.Onboarding(player, Analytics.Steps.SecondMatchDone) -- came back for more after the first fight
	end
	if summary then
		Remotes.Notify:FireClient(player, {
			Type = "Results",
			Won = won,
			Place = entry.Place,
			Of = #ctx.Entries,
			KOs = entry.KOs,
			Coins = summary.Coins,
			CoinEventMult = summary.CoinEventMult,
			XP = summary.XP,
			Trophies = summary.Trophies,
			Streak = summary.Streak,
			StreakBonus = summary.StreakBonus,
			Rank = summary.Rank,
			Ranked = ctx.Ranked or ctx.RankedBot,
			RankedBot = ctx.RankedBot,
			Bots = ctx.HasBots,
			Mode = ctx.Mode,
			Private = ctx.Mode == "Private",
			FriendBonus = summary.FriendBonus,
			Rookie = summary.Rookie,
			Featured = summary.Featured,
			Hill = ctx.Mode == "KotH" and math.floor(entry.Hill or 0) or nil,
			PartyBonus = summary.PartyBonus,
			PartyQuest = summary.PartyQuest,
			Team = entry.Team,
			Before = summary.Before,
			After = summary.After,
			Ticks = summary.Ticks,
		})
	end
	if entry.Rec then
		entry.Rec.Out = true
		Combat.SetLocked(entry.Rec, true)
	end
	task.delay(4.5, function()
		if entryOf[player] == entry then
			if entry.Rec then
				unpark(entry.Rec)
			end
			Match.SendHome(player)
		end
	end)
end

local function aliveEntries(ctx)
	local list = {}
	for _, entry in ctx.Entries do
		if not entry.Out then
			table.insert(list, entry)
		end
	end
	return list
end

local function eliminate(ctx, entry)
	if entry.Out then
		return
	end
	entry.Out = true
	if entry.Rec then
		entry.Rec.Out = true
	end
	local remaining = #aliveEntries(ctx)
	entry.Place = remaining + 1
	if entry.Player and remaining > 1 and ctx.Mode ~= "Duo" and ctx.Mode ~= "Tag" then
		award(ctx, entry) -- free-for-all: you get your results now and can queue again
	end
	if not entry.Player and entry.Rec and entry.Rec.Model.Parent then
		entry.Rec.Model:Destroy()
	end
end

local tagKO, startTagTeam -- (Tag Team, defined further down)
local function onKO(ctx, rec, position)
	local entry = rec.Entry
	if not entry or entry.Out or ctx.Done then
		return
	end
	if ctx.Mode == "Tag" and ctx.TagTeams then
		tagKO(ctx, entry, rec, position)
		return
	end
	Match.Park(rec)
	if ctx.Mode ~= "KotH" then -- King of the Hill: a KO just sends you back to the respawn point
		entry.Stocks -= 1
	end
	local killer = rec.LastHitBy
	if killer and killer ~= rec and killer.Entry and os.clock() - rec.LastHitAt <= F.KOCreditSeconds then
		killer.Entry.KOs += 1
	end
	local b = ctx.Bounds
	local spot = Vector3.new(math.clamp(position.X, b.MinX, b.MaxX), math.clamp(position.Y, b.MinY, b.MaxY), ctx.PlaneZ)
	local effect = killer and killer.Entry and killer.Entry.Player and Profile.KOEffect(killer.Entry.Player) or nil
	Combat.NotifyCtx(ctx, { Type = "KO", Position = spot, Name = entry.Name, Model = rec.Model, Left = entry.Stocks, Effect = effect })
	if entry.Stocks <= 0 then
		eliminate(ctx, entry)
		Match.Broadcast(ctx)
		return
	end
	Match.Broadcast(ctx)
	task.wait(F.RespawnDelay)
	if ctx.Done or entry.Out or Combat.Get(rec.Model) ~= rec then
		return
	end
	unpark(rec)
	Arena.Halo(ctx, ctx.RespawnPoint)
	Combat.Respawn(rec, Arena.Facing(ctx, ctx.RespawnPoint + Vector3.new(0, 3 * (rec.Scale - 1), 0)))
end
Match.HandleKO = onKO

local function finish(ctx)
	ctx.Done = true
	ctx.Phase = "Over"
	local alive = aliveEntries(ctx)
	table.sort(alive, function(a, b)
		if ctx.Mode == "KotH" and (a.Hill or 0) ~= (b.Hill or 0) then
			return (a.Hill or 0) > (b.Hill or 0)
		end
		if a.Stocks ~= b.Stocks then
			return a.Stocks > b.Stocks
		end
		local da = a.Rec and a.Rec.Damage or 999
		local db = b.Rec and b.Rec.Damage or 999
		return da < db
	end)
	for i, entry in alive do
		entry.Place = i
	end
	if (ctx.Mode == "Duo" or ctx.Mode == "Tag") and alive[1] then
		-- 2v2: the team of the best fighter still standing wins; everyone on it gets the win.
		local winTeam = alive[1].Team
		for _, entry in ctx.Entries do
			entry.Place = entry.Team == winTeam and 1 or 2
		end
	end
	for _, entry in ctx.Entries do
		if entry.Player and not entry.Left then
			award(ctx, entry)
		end
	end
	local winner = alive[1]
	if winner then
		Combat.NotifyCtx(ctx, { Type = "Winner", Name = winner.Name })
	end
	Match.Broadcast(ctx)
	task.delay(5, function()
		for _, entry in ctx.Entries do
			if entry.Player and entryOf[entry.Player] == entry then
				Match.SendHome(entry.Player)
			end
		end
		Arena.Release(ctx)
	end)
end

-- King of the Hill: a glowing zone in the middle of the stage. Only one fighter inside? They score.
local function startHill(ctx)
	local K = Config.KotH
	local zone = Instance.new("Part")
	zone.Name = "HillZone"
	zone.Anchored = true
	zone.CanCollide = false
	zone.CanQuery = false
	zone.CanTouch = false
	zone.CastShadow = false
	zone.Material = Enum.Material.Neon
	zone.Color = Color3.fromRGB(255, 205, 70)
	zone.Transparency = 0.6
	zone.Size = Vector3.new(K.ZoneHalf * 2, 0.3, 15)
	zone.CFrame = CFrame.new(ctx.Origin + Vector3.new(0, 0.2, 0))
	zone.Parent = ctx.Model or Workspace
	task.spawn(function()
		local lastSent = 0
		while not ctx.Done and zone.Parent do
			task.wait(0.25)
			if ctx.Phase ~= "Fight" then
				continue
			end
			local inside = {}
			for _, entry in ctx.Entries do
				local rec = entry.Rec
				local root = rec and rec.Root
				if root and root.Parent and not entry.Out and Combat.Alive(rec) then
					local p = root.Position
					if math.abs(p.X - ctx.Origin.X) <= K.ZoneHalf and p.Y - ctx.Origin.Y > -1 and p.Y - ctx.Origin.Y < 9 then
						table.insert(inside, entry)
					end
				end
			end
			local holder = #inside == 1 and inside[1] or nil
			if holder then
				holder.Hill = (holder.Hill or 0) + 0.25
				if holder.Hill >= K.Target then
					ctx.HillWon = true
				end
			end
			zone.Color = holder and Color3.fromRGB(90, 230, 120) or (#inside > 1 and Color3.fromRGB(255, 80, 80) or Color3.fromRGB(255, 205, 70))
			if os.clock() - lastSent > 0.5 or ctx.HillWon then
				lastSent = os.clock()
				local scores = {}
				for _, entry in ctx.Entries do
					table.insert(scores, { Name = entry.Name, Score = math.floor(entry.Hill or 0), Me = entry.Player and entry.Player.UserId or nil })
				end
				Combat.NotifyCtx(ctx, { Type = "Hill", Scores = scores, Holder = holder and holder.Name or nil, Contested = #inside > 1, Target = K.Target })
			end
		end
	end)
end

-- Tag Team ------------------------------------------------------------------------------------------
-- Each team: one fighter on the stage, the partner waits behind the stage (out of reach, locked).
-- TAG swaps them in place; a KO costs the team one shared life and brings the partner in.
local function benchSpot(ctx, team)
	local side = team == "Red" and -1 or 1
	return ctx.Origin + Vector3.new(side * 10, 2, -24)
end

local function bench(ctx, entry)
	local rec = entry.Rec
	if not rec then
		return
	end
	rec.Out = true -- untargetable and can't act while benched
	Combat.SetLocked(rec, true)
	if rec.Root and rec.Root.Parent then
		rec.Model:PivotTo(CFrame.lookAt(benchSpot(ctx, entry.Team), ctx.Origin + Vector3.new(0, 2, 0)))
	end
	Match.Park(rec)
end

local function tagIn(ctx, entry, position)
	local rec = entry.Rec
	if not rec then
		return
	end
	local keep = rec.Damage
	rec.Out = false
	unpark(rec)
	Combat.Respawn(rec, Arena.Facing(ctx, position), 0.6)
	Combat.SetDamage(rec, keep) -- your damage % stays with you while you rest
	Combat.SetLocked(rec, ctx.Phase ~= "Fight")
end

local function tagSend(ctx)
	for team, t in ctx.TagTeams do
		for _, entry in t.Members do
			if entry.Player and entry.Player.Parent then
				Remotes.Notify:FireClient(entry.Player, {
					Type = "TagState",
					Team = team,
					Active = t.Active and t.Active.Name,
					Benched = t.Active ~= entry,
					CanTag = #t.Members > 1,
					ReadyAt = workspace:GetServerTimeNow() + math.max(0, t.ReadyAt - os.clock()),
					Lives = t.Lives,
				})
			end
		end
	end
end

local function tagSwap(ctx, t, force)
	if ctx.Done or ctx.Phase ~= "Fight" or #t.Members < 2 then
		return false
	end
	if not force and os.clock() < t.ReadyAt then
		return false
	end
	local active = t.Active
	local partner = t.Members[1] == active and t.Members[2] or t.Members[1]
	if not partner or partner.Out or not partner.Rec then
		return false
	end
	local position = ctx.RespawnPoint
	local rec = active and active.Rec
	if rec and rec.Root and rec.Root.Parent and not rec.KOing and not rec.Out then
		local p = rec.Root.Position
		position = Vector3.new(p.X, math.max(p.Y, ctx.Origin.Y + 3.5), ctx.PlaneZ or p.Z)
	end
	if active and active.Rec and not active.Out then
		bench(ctx, active)
	end
	tagIn(ctx, partner, position)
	t.Active = partner
	t.ReadyAt = os.clock() + Config.TagTeam.Cooldown
	Combat.NotifyCtx(ctx, { Type = "TagSwap", Model = partner.Rec and partner.Rec.Model, Name = partner.Name })
	tagSend(ctx)
	return true
end

function tagKO(ctx, entry, rec, position)
	local t = ctx.TagTeams[entry.Team]
	Match.Park(rec)
	t.Lives -= 1
	local killer = rec.LastHitBy
	if killer and killer ~= rec and killer.Entry and os.clock() - rec.LastHitAt <= F.KOCreditSeconds then
		killer.Entry.KOs += 1
	end
	for _, member in t.Members do
		member.Stocks = math.max(t.Lives, 0) -- the cards show the team's shared lives
	end
	local b = ctx.Bounds
	local spot = Vector3.new(math.clamp(position.X, b.MinX, b.MaxX), math.clamp(position.Y, b.MinY, b.MaxY), ctx.PlaneZ)
	Combat.NotifyCtx(ctx, { Type = "KO", Position = spot, Name = entry.Name, Model = rec.Model, Left = math.max(t.Lives, 0) })
	if t.Lives <= 0 then
		for _, member in t.Members do
			eliminate(ctx, member)
		end
		Match.Broadcast(ctx)
		return
	end
	Combat.SetDamage(rec, 0) -- a fresh start next time they tag in
	Match.Broadcast(ctx)
	task.wait(F.RespawnDelay)
	-- Left the game, or the partner already tagged in during the wait: nothing more to do.
	if ctx.Done or entry.Out or t.Active ~= entry then
		return
	end
	if #t.Members > 1 then
		bench(ctx, entry)
		tagSwap(ctx, t, true) -- the partner jumps in
	else
		unpark(rec)
		Arena.Halo(ctx, ctx.RespawnPoint)
		Combat.Respawn(rec, Arena.Facing(ctx, ctx.RespawnPoint))
		tagSend(ctx)
	end
end

-- A fighter left the game: their partner takes the stage alone (never stuck on the bench).
local function tagLeave(ctx, entry)
	local t = ctx.TagTeams and ctx.TagTeams[entry.Team]
	if not t or ctx.Done then
		return
	end
	local partner = TagRoster.Leave(t, entry)
	if partner and not partner.Out then
		tagIn(ctx, partner, ctx.RespawnPoint)
		Combat.NotifyCtx(ctx, { Type = "TagSwap", Model = partner.Rec and partner.Rec.Model, Name = partner.Name })
	end
	tagSend(ctx)
end

function startTagTeam(ctx)
	ctx.TagTeams = {}
	for _, entry in ctx.Entries do
		if entry.Team and not entry.Out then -- (Out: left during the countdown)
			local t = ctx.TagTeams[entry.Team]
			if not t then
				t = { Members = {}, Lives = Config.TagTeam.Stocks, ReadyAt = 0 }
				ctx.TagTeams[entry.Team] = t
			end
			table.insert(t.Members, entry)
		end
	end
	for _, t in ctx.TagTeams do
		-- A human starts on stage when there is one; the other member waits behind the stage.
		table.sort(t.Members, function(a, b)
			return (a.Player ~= nil) and not (b.Player ~= nil)
		end)
		t.Active = t.Members[1]
		for i, entry in t.Members do
			entry.Stocks = t.Lives
			entry.MaxStocks = t.Lives
			if i > 1 then
				bench(ctx, entry)
			end
		end
	end
	tagSend(ctx)
	-- Bots tag out when they're hurt (or after a while, so a benched human friend gets turns).
	task.spawn(function()
		while not ctx.Done do
			task.wait(0.5)
			for _, t in ctx.TagTeams do
				local active = t.Active
				local rec = active and active.Rec
				if rec and not active.Player and not rec.Out and os.clock() >= t.ReadyAt then
					local partner = t.Members[1] == active and t.Members[2] or t.Members[1]
					local hurt = rec.Damage >= Config.TagTeam.BotTagAt
					if partner and (hurt or (partner.Player and os.clock() - (t.SwapAt or 0) > 25)) then
						if tagSwap(ctx, t) then
							t.SwapAt = os.clock()
						end
					end
				end
			end
		end
	end)
end

-- A player asks to tag (from the stage or from the bench).
function Match.RequestTag(player)
	local entry = entryOf[player]
	local ctx = entry and entry.Ctx
	if not ctx or ctx.Mode ~= "Tag" or not ctx.TagTeams or not entry.Team then
		return
	end
	local t = ctx.TagTeams[entry.Team]
	if t and tagSwap(ctx, t) then
		t.SwapAt = os.clock()
	end
end

local function runMatch(slot, mode, players, botCount, holder)
	local ctx = Arena.Build(slot, Config.PvPArenas[rng:NextInteger(1, #Config.PvPArenas)])
	holder.Ctx = ctx
	ctx.Kind = "Match"
	ctx.Mode = mode
	ctx.HasBots = botCount > 0
	ctx.Ranked = mode == "Ranked" and botCount == 0
	-- No human opponent? A ranked bot matched to your trophies still counts (half trophies).
	ctx.RankedBot = mode == "Ranked" and botCount > 0
	ctx.Phase = "Countdown"
	ctx.Entries = {}
	ctx.OnKO = function(rec, position)
		onKO(ctx, rec, position)
	end

	-- 2v2: party mates go on the same team (fighters 1-2 = Red, 3-4 = Blue).
	local function teamFor(index)
		if mode ~= "Duo" and mode ~= "Tag" then
			return nil
		end
		return index <= 2 and "Red" or "Blue"
	end
	if mode == "Duo" or mode == "Tag" then
		table.sort(players, function(a, b)
			local pa, pb = partyOf[a], partyOf[b]
			if pa ~= pb then
				return tostring(pa) < tostring(pb)
			end
			return a.UserId < b.UserId
		end)
		ctx.Banner = mode == "Tag" and "🤝 TAG TEAM: tag your partner in with T / TAG" or "👥 2v2 TEAMS: RED vs BLUE"
	end
	for i, player in players do
		local entry = { Player = player, Name = player.DisplayName, Stocks = F.Stocks, MaxStocks = F.Stocks, KOs = 0, Ctx = ctx, SpawnIndex = i, Team = teamFor(i) }
		table.insert(ctx.Entries, entry)
		entryOf[player] = entry
		Match.Place(entry, ctx, ctx.Spawns[i])
		if entry.Team then
			Profile.Toast(player, (entry.Team == "Red" and "🔴 You're on the RED team" or "🔵 You're on the BLUE team") .. ". Don't hit your teammate, they're safe!")
		end
	end
	-- Playing with a Roblox friend gives a small coin bonus (co-play is what keeps games alive).
	local friendEntries = {}
	for _, entry in ctx.Entries do
		if entry.Player then
			table.insert(friendEntries, entry)
		end
	end
	if #friendEntries > 1 then
		for _, entry in friendEntries do
			task.spawn(function()
				for _, other in friendEntries do
					if other ~= entry and not entry.WithFriend and entry.Player.Parent and other.Player.Parent then
						local ok, friends = pcall(entry.Player.IsFriendsWith, entry.Player, other.Player.UserId)
						entry.WithFriend = ok and friends == true
					end
				end
			end)
		end
	end
	-- Brand-new players (fewer than 3 wins) get gentler bots in casual matches.
	local newcomers = true
	for _, player in players do
		local data = DataService.Get(player)
		if data and data.Wins >= 3 then
			newcomers = false
		end
	end
	for b = 1, botCount do
		local def = Npc.RandomBot(rng)
		if newcomers and not ctx.RankedBot then
			def.Skill = 0.32
		end
		if ctx.RankedBot then
			local data = DataService.Get(players[1])
			local trophies = data and data.Trophies or 0
			def.Skill = 0.4 + math.clamp(trophies / 2000, 0, 1) * 0.45
		end
		local team = teamFor(#players + b)
		local entry = { Name = def.Name, Stocks = F.Stocks, MaxStocks = F.Stocks, KOs = 0, Ctx = ctx, Team = team }
		local rec = Npc.Spawn(ctx, def, ctx.Spawns[#players + b], team)
		rec.Entry = entry
		entry.Rec = rec
		Combat.SetLocked(rec, true)
		table.insert(ctx.Entries, entry)
	end

	ctx.EndsAt = serverNow() + F.CountdownSeconds
	Match.Broadcast(ctx)
	task.wait(F.CountdownSeconds)

	ctx.Phase = "Fight"
	ctx.EndsAt = serverNow() + F.MatchSeconds
	if mode == "Chaos" then
		ctx.DropEvery = Config.Chaos.DropEvery
		ctx.MaxDrops = Config.Chaos.MaxDrops
		ctx.LavaEvery = Config.Chaos.LavaEvery
		ctx.Banner = "🌪️ CHAOS! Weapons rain down, lava comes often"
	elseif mode == "KotH" then
		ctx.Banner = "👑 Stand alone in the glowing zone to score!"
		startHill(ctx)
	elseif mode == "Tag" then
		startTagTeam(ctx)
	end
	if mode ~= "Ranked" then
		Weapons.StartDrops(ctx) -- weapons drop onto the stage (Ranked stays weapon-free)
	end
	if mode ~= "KotH" then
		Lava.Start(ctx) -- "Floor is Lava!" every 45-60 s (King of the Hill keeps the floor for the hill)
	end
	for _, entry in ctx.Entries do
		if entry.Player then
			Analytics.MatchStep(entry.Player, 2)
			if queues[mode] then
				Milestones.Record(entry.Player, "FirstMatchStart")
			end
			Analytics.Onboarding(entry.Player, Analytics.Steps.FirstFight)
		end
	end
	for _, entry in ctx.Entries do
		if entry.Rec then
			Combat.SetLocked(entry.Rec, false)
		end
	end
	Match.Broadcast(ctx)

	while true do
		task.wait(0.2)
		local alive = aliveEntries(ctx)
		local humans = 0
		for _, entry in alive do
			if entry.Player and entry.Player.Parent and not entry.Left then
				humans += 1
			end
		end
		local teams = {}
		local teamCount = 0
		for _, entry in alive do
			if entry.Team and not teams[entry.Team] then
				teams[entry.Team] = true
				teamCount += 1
			end
		end
		if #alive <= 1 or humans == 0 or serverNow() >= ctx.EndsAt or ctx.HillWon or ((ctx.Mode == "Duo" or ctx.Mode == "Tag") and teamCount <= 1) then
			break
		end
	end
	finish(ctx)
end

local function toastBusy(players)
	for _, player in players do
		-- tick() retries 4x a second; only remind every 10 seconds.
		if not busyToastAt[player] or os.clock() - busyToastAt[player] > 10 then
			busyToastAt[player] = os.clock()
			Profile.Toast(player, "All arenas are busy. Your match starts in a moment!")
		end
	end
end

local function start(mode, players, botCount)
	local slot = Arena.Acquire()
	if not slot then
		toastBusy(players)
		return false
	end
	for _, player in players do
		leaveQueue(player, true)
		Profile.SetActivity(player, "Match")
		Remotes.Notify:FireClient(player, { Type = "Queue", Mode = nil })
	end
	task.spawn(function()
		local holder = {}
		local ok, err = pcall(runMatch, slot, mode, players, botCount, holder)
		if ok then
			return
		end
		-- Never leave anyone stuck in a broken match: send everyone home and free the arena.
		warn("[Match] match error:", err)
		for _, player in players do
			if player.Parent and (entryOf[player] or Profile.GetActivity(player) == "Match") then
				Match.SendHome(player)
			end
		end
		if holder.Ctx then
			holder.Ctx.Done = true
			Arena.Release(holder.Ctx)
		else
			Arena.FreeSlot(slot)
		end
	end)
	return true
end

local function tick()
	-- Pads -> queues
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local mode = nil
		if root and not Profile.GetActivity(player) and DataService.Get(player) then
			for key, pad in pads do
				if onPad(root.Position, pad) then
					mode = key
				end
			end
		end
		if mode ~= queueOf[player] then
			leaveQueue(player)
			if mode then
				joinQueue(player, mode)
			end
		end
	end

	local t = os.clock()
	local ranked = queues.Ranked
	while #ranked >= 2 do
		if not start("Ranked", { ranked[1], ranked[2] }, 0) then
			break
		end
	end
	if #ranked == 1 and botWait(ranked[1], t) <= 0 then
		start("Ranked", { ranked[1] }, 1)
	end

	for mode, rules in GROUP_MODES do
		local q = queues[mode]
		if #q >= 2 then
			readyAt[mode] = readyAt[mode] or t
		else
			readyAt[mode] = nil
		end
		if #q >= rules.Max or (readyAt[mode] and t - readyAt[mode] >= F.FFAWaitSeconds) then
			local group = {}
			for i = 1, math.min(#q, rules.Max) do
				group[i] = q[i]
			end
			if start(mode, group, rules.Teams and (rules.Max - #group) or 0) then
				readyAt[mode] = nil
			end
		elseif #q == 1 and botWait(q[1], t) <= 0 then
			-- (Studio testing only: a workspace attribute "FFABots" sets how many bots fill in.)
			local testBots = game:GetService("RunService"):IsStudio() and tonumber(Workspace:GetAttribute("FFABots"))
			start(mode, { q[1] }, testBots and math.clamp(testBots, 1, rules.Max - 1) or rules.SoloBots)
		end
	end

	-- Boss Raid: co-op, no bots. Starts when 4 are in, or WaitSeconds after the first one joined.
	local raid = queues.Raid
	if #raid >= 1 and Match.StartRaid then
		if #raid >= Config.Raid.MaxPlayers or t - queueEntries[raid[1]].JoinedAt >= Config.Raid.WaitSeconds then
			local group = {}
			for i = 1, math.min(#raid, Config.Raid.MaxPlayers) do
				group[i] = raid[i]
			end
			if not Arena.HasFree() then
				toastBusy(group) -- keep their place: the raid starts as soon as an arena frees up
			else
				for _, player in group do
					leaveQueue(player) -- (tells the client the queue is over)
				end
				if not Match.StartRaid(group) then
					for _, player in group do
						Profile.SetActivity(player, nil)
					end
				end
			end
		end
	end

	-- Pad signs
	for key, pad in pads do
		local q = queues[key]
		local text = MODES[key].Title .. "\n" .. #q .. "/" .. MODES[key].Max .. " waiting"
		if key == "Raid" and #q >= 1 then
			text ..= "\nStarts in " .. math.max(0, math.ceil(Config.Raid.WaitSeconds - (t - queueEntries[q[1]].JoinedAt))) .. "s"
		elseif #q == 1 then
			local left = math.ceil(botWait(q[1], t))
			text ..= "\nBot joins in " .. left .. "s"
		elseif readyAt[key] then
			text ..= "\nStarts in " .. math.max(0, math.ceil(F.FFAWaitSeconds - (t - readyAt[key]))) .. "s"
		elseif #q == 0 then
			text ..= "\nStand here to join!"
		end
		pad.Label.Text = text
	end
end

-- Character respawned (fell out of the world, reset, etc.) while in a match.
function Match.OnCharacter(player)
	local entry = entryOf[player]
	if not entry then
		return false
	end
	local ctx = entry.Ctx
	if entry.Out or ctx.Done then
		Match.SendHome(player)
		return true
	end
	Match.Place(entry, ctx, ctx.RespawnPoint, F.RespawnInvuln)
	Match.Broadcast(ctx)
	return true
end

function Match.ClearPlayer(player)
	leaveQueue(player, true)
	leaveParty(player)
	partyInvites[player] = nil
	challenges[player] = nil
	challengeWait[player] = nil
	for _, waits in challengeWait do
		waits[player] = nil
	end
	busyToastAt[player] = nil
	local entry = entryOf[player]
	entryOf[player] = nil
	if entry then
		entry.Left = true
		entry.Rewarded = true -- leaving early gives no rewards
		if entry.Ctx.Kind == "Match" then
			eliminate(entry.Ctx, entry)
			tagLeave(entry.Ctx, entry)
			if not entry.Ctx.Done then
				Match.Broadcast(entry.Ctx)
			end
		end
	end
end

local function validUserId(id)
	return type(id) == "number" and math.abs(id) < 2 ^ 53 and id % 1 == 0
end

function Match.Init(info)
	pads = info.Pads
	lobbySpawn = info.Spawn
	Remotes.Queue.OnServerEvent:Connect(function(player, mode)
		if not Guard.Allow(player, "Queue") or Profile.GetActivity(player) then
			return
		end
		local character = player.Character
		if not character then
			return
		end
		if mode ~= nil and (type(mode) ~= "string" or #mode > 64) then
			return
		end
		if mode == "SkipInviteWait" then
			local entry = queueEntries[player]
			if entry and entry.InvitedAt and #queues[queueOf[player]] == 1 then
				entry.Skip = true
			end
			return
		end
		if MODES[mode] and pads[mode] then
			local pad = pads[mode].Part
			character:PivotTo(CFrame.new(pad.Position + Vector3.new(rng:NextNumber(-3, 3), 4, rng:NextNumber(-3, 3))))
			-- Party leader picked a mode: everyone in the party who is free comes along.
			local party = partyOf[player]
			if party and party.Members[1] == player then
				for _, member in party.Members do
					local c = member.Character
					if member ~= player and c and not Profile.GetActivity(member) then
						c:PivotTo(CFrame.new(pad.Position + Vector3.new(rng:NextNumber(-3, 3), 4, rng:NextNumber(-3, 3))))
						Profile.Toast(member, "👥 Following your party leader to " .. MODES[mode].Title .. "!")
					end
				end
			end
		elseif mode == "Training" then
			leaveQueue(player)
			character:PivotTo(CFrame.lookAt(Vector3.new(-84, 4, -2), Vector3.new(-66, 4, 16))) -- facing the sparring ring
			Remotes.Notify:FireClient(player, { Type = "LookAt", From = Vector3.new(-84, 4, -2), Target = Vector3.new(-66, 4, 16) })
		elseif mode == nil and queueOf[player] then
			local pad = pads[queueOf[player]].Part
			character:PivotTo(CFrame.new(pad.Position + Vector3.new(0, 4, 16)))
		end
	end)
	-- Challenges: pick anyone in the server for a private 1v1 (no bots, no trophies).
	Remotes.Challenge.OnServerEvent:Connect(function(player, action, userId)
		if not Guard.Allow(player, "Challenge") or type(action) ~= "string" or #action > 64 then
			return
		end
		if action == "PartyLeave" then
			leaveParty(player)
			return
		end
		if not validUserId(userId) then
			return
		end
		local other = Players:GetPlayerByUserId(userId)
		if not other or other == player then
			return
		end
		if action == "Party" then
			local mine = partyOf[player]
			if mine and #mine.Members >= Config.Party.Max then
				Profile.Toast(player, "Your party is full (" .. Config.Party.Max .. " players).")
				return
			end
			if partyOf[other] then
				Profile.Toast(player, other.DisplayName .. " is already in a party.")
				return
			end
			local log = sentLog[player] or {}
			sentLog[player] = log
			while log[1] and os.clock() - log[1] > SENDER_WINDOW do
				table.remove(log, 1)
			end
			if #log >= SENDER_MAX then
				Profile.Toast(player, "That's a lot of invites! Take a short break and try again.")
				return
			end
			if (lastPopup[other] and os.clock() - lastPopup[other] < TARGET_GAP) or (partyInvites[other] and os.clock() - partyInvites[other].At < CHALLENGE_SECONDS) then
				Profile.Toast(player, other.DisplayName .. " just got an invite. Try again in a moment!")
				return
			end
			if not canInteract(player, other) then
				Profile.Toast(player, "You can't invite " .. other.DisplayName .. " because of their settings.")
				return
			end
			table.insert(log, os.clock())
			if isBlocked(player, other) then
				Profile.Toast(player, "Party invite sent to " .. other.DisplayName .. "!")
				return
			end
			lastPopup[other] = os.clock()
			partyInvites[other] = { From = player, At = os.clock() }
			Analytics.PartyStep(player, 2)
			Remotes.Notify:FireClient(other, { Type = "PartyInvite", FromName = player.DisplayName, FromId = player.UserId, Seconds = CHALLENGE_SECONDS })
			Profile.Toast(player, "Party invite sent to " .. other.DisplayName .. "!")
		elseif action == "PartyAccept" or action == "PartyDecline" then
			local invite = partyInvites[player]
			if not invite or invite.From ~= other or os.clock() - invite.At > CHALLENGE_SECONDS then
				return
			end
			partyInvites[player] = nil
			if action == "PartyDecline" then
				Profile.Toast(other, player.DisplayName .. " said no thanks this time.")
				return
			end
			local party = partyOf[other]
			if party and party == partyOf[player] then
				return -- they invited each other: already together
			end
			if not party then
				party = { Members = { other } }
				partyOf[other] = party
			end
			if #party.Members >= Config.Party.Max then
				Profile.Toast(player, "That party is full.")
				return
			end
			leaveParty(player)
			table.insert(party.Members, player)
			partyOf[player] = party
			partySend(party)
			Analytics.Onboarding(player, Analytics.Steps.PartyFormed)
			Analytics.Onboarding(other, Analytics.Steps.PartyFormed)
			Analytics.PartyStep(player, 3)
			Analytics.PartyStep(other, 3)
			for _, member in party.Members do
				Profile.Toast(member, "👥 " .. player.DisplayName .. " joined the party! +10% Star XP when you play together.")
			end
		elseif action == "Send" then
			local waits = challengeWait[player]
			if waits and waits[other] and os.clock() < waits[other] then
				Profile.Toast(player, "You just asked " .. other.DisplayName .. ". Give them a moment!")
				return
			end
			if Profile.GetActivity(player) or Profile.GetActivity(other) or entryOf[other] or not bothReady(player, other) then
				Profile.Toast(player, other.DisplayName .. " is busy right now. Try again soon!")
				return
			end
			local log = sentLog[player] or {}
			sentLog[player] = log
			while log[1] and os.clock() - log[1] > SENDER_WINDOW do
				table.remove(log, 1)
			end
			if #log >= SENDER_MAX then
				Profile.Toast(player, "That's a lot of challenges! Take a short break and try again.")
				return
			end
			if (lastPopup[other] and os.clock() - lastPopup[other] < TARGET_GAP) or challenges[other] and os.clock() - challenges[other].At < CHALLENGE_SECONDS then
				Profile.Toast(player, other.DisplayName .. " just got a challenge. Try again in a moment!")
				return
			end
			if not canInteract(player, other) then
				Profile.Toast(player, "You can't challenge " .. other.DisplayName .. " because of their settings.")
				return
			end
			waits = waits or {}
			challengeWait[player] = waits
			waits[other] = os.clock() + CHALLENGE_COOLDOWN
			table.insert(log, os.clock())
			if isBlocked(player, other) then
				-- Blocked: the sender sees the normal message, but nothing reaches the other player.
				Profile.Toast(player, "Challenge sent to " .. other.DisplayName .. "!")
				return
			end
			lastPopup[other] = os.clock()
			challenges[other] = { From = player, At = os.clock() }
			Remotes.Notify:FireClient(other, { Type = "Challenge", FromName = player.DisplayName, FromId = player.UserId, Seconds = CHALLENGE_SECONDS })
			Profile.Toast(player, "Challenge sent to " .. other.DisplayName .. "!")
		elseif action == "Accept" or action == "Decline" then
			local c = challenges[player]
			if not c or c.From ~= other or os.clock() - c.At > CHALLENGE_SECONDS then
				return
			end
			challenges[player] = nil
			if action == "Decline" then
				local waits = challengeWait[other]
				if waits then
					waits[player] = os.clock() + DECLINE_COOLDOWN
				end
				Profile.Toast(other, player.DisplayName .. " said no thanks this time.")
				return
			end
			if Profile.GetActivity(player) or Profile.GetActivity(other) or not bothReady(player, other) then
				Profile.Toast(player, "One of you is already in a fight.")
				return
			end
			leaveQueue(player, true)
			leaveQueue(other, true)
			if not start("Private", { other, player }, 0) then
				Profile.Toast(player, "All arenas are busy. Try again in a moment!")
				Profile.Toast(other, "All arenas are busy. Try again in a moment!")
			end
		end
	end)
	Remotes.Block.OnServerEvent:Connect(function(player, action, value)
		if not Guard.Allow(player, "Block") or type(action) ~= "string" or #action > 64 then
			return
		end
		local list = blocked[player] or {}
		blocked[player] = list
		local stored = 0
		for _ in list do
			stored += 1
		end
		if action == "Sync" and type(value) == "table" then
			local count = 0
			for _, id in value do
				if count >= 500 or stored >= 500 then
					break
				end
				count += 1
				if validUserId(id) and not list[id] then
					list[id] = true
					stored += 1
				end
			end
		elseif action == "Add" and validUserId(value) then
			if stored >= 500 and not list[value] then
				return
			end
			list[value] = true
			local c = challenges[player]
			if c and c.From.UserId == value then
				challenges[player] = nil
			end
		elseif action == "Remove" and validUserId(value) then
			list[value] = nil
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		blocked[player] = nil
		sentLog[player] = nil
		lastPopup[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(0.25)
			local ok, err = pcall(tick)
			if not ok then
				warn("[Match] tick error:", err)
			end
		end
	end)
end

return Match

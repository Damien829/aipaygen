local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Calendar = require(ReplicatedStorage.Shared.Calendar)
local Remotes = require(ReplicatedStorage.Shared.Remotes) -- creates the remotes first
local DataService = require(script.Parent.DataService)
local Combat = require(script.Parent.Combat)
local Npc = require(script.Parent.Npc)
local Presence = require(script.Parent.Presence)
local Profile = require(script.Parent.Profile)
local Monetization = require(script.Parent.Monetization)
local Lobby = require(script.Parent.Lobby)
local Match = require(script.Parent.Match)
local Story = require(script.Parent.Story)
local Analytics = require(script.Parent.Analytics)
local Milestones = require(script.Parent.Milestones)
local Guard = require(script.Parent.Guard)
local Tutorial = require(script.Parent.Tutorial)
local Invites = require(script.Parent.Invites)
require(script.Parent.Weapons) -- weapon pickups (hooks into Combat)

Workspace.Gravity = Config.Gravity

-- Moving platforms on the server (bots stand on these); every client moves its own copy in step.
local Movers = require(ReplicatedStorage.Shared.Movers)
RunService.Heartbeat:Connect(function()
	Movers.Step(Workspace:GetServerTimeNow())
end)
Players.CharacterAutoLoads = true

Monetization.Init()
require(game:GetService("ReplicatedStorage").Shared.Prices).Publish() -- live Roblox prices for every shop label
require(script.Parent.LiveConfig).Init() -- live balance + feature switches from Creator Hub Configs
Npc.PreloadBundles()
local lobbyInfo = Lobby.Build()
Match.Init(lobbyInfo)
require(script.Parent.Club).Build(workspace:FindFirstChild("Lobby"), Match.LiveFights) -- the Social Club hangout
require(script.Parent.LavaRoom).Build(workspace:FindFirstChild("Lobby")) -- "Floor is Lava" parkour mini-game
require(script.Parent.Playground).Build(workspace:FindFirstChild("Lobby")) -- trampolines, slide, sky climb, beach balls, star hunt
require(script.Parent.AvatarShop).Build(workspace:FindFirstChild("Lobby"), Vector3.new(60, 2.1, -40)) -- hidden until Config.UGCItems has IDs
require(script.Parent.Visuals).TrimShadows(workspace:FindFirstChild("Lobby")) -- fewer shadow draw calls (iPad)
Story.Init()
local Raid = require(script.Parent.Raid)
Raid.Init()

-- Keep templates off the replication tree. Only the requesting player's
-- PlayerGui receives a copy, even when joining a server with a warm cache.
local previews = {}
local building = {}
local function preparePreview(key, player)
	local def = Config.Characters[key]
	if not def or not def.Kit then
		return
	end
	if not previews[key] then
		if building[key] then
			if player then
				building[key][player] = true
			end
			return
		end
		local waiting = {}
		building[key] = waiting
		local ok, model = pcall(Npc.BuildPreview, def)
		building[key] = nil
		if not ok or not model then
			return
		end
		model.Name = key
		previews[key] = model
		for other in waiting do
			task.defer(preparePreview, key, other)
		end
	end
	if not player or player.Parent ~= Players then
		return
	end
	local gui = player:FindFirstChildOfClass("PlayerGui")
	if not gui then
		return
	end
	local folder = gui:FindFirstChild("CharacterPreviews")
	if not folder then
		folder = Instance.new("ScreenGui")
		folder.Name = "CharacterPreviews"
		folder.ResetOnSpawn = false
		folder.Enabled = false
		folder.Parent = gui
	end
	if not folder:FindFirstChild(key) then
		-- Count the copy, not the template: non-Archivable parts don't clone, and the client waits for this many.
		local copy = previews[key]:Clone()
		copy:SetAttribute("PreviewSize", #copy:GetDescendants())
		copy.Parent = folder
	end
end

Remotes.RequestPreview.OnServerEvent:Connect(function(player, key)
	if Guard.Allow(player, "RequestPreview") and type(key) == "string" and #key <= 64 then
		preparePreview(key, player)
	end
end)
for key, def in Config.Characters do
	if def.Kit and def.Unlock == "Free" then
		task.spawn(preparePreview, key)
	end
end

-- Quest hooks from combat
Combat.Hooks.OnDamage = function(attacker, target, amount)
	if attacker.Player then
		Profile.Quest(attacker.Player, target.IsDummy and "Train" or "Damage", amount)
		if not attacker.Ctx.Lobby and not attacker.Ctx.Spectate then
			Analytics.MatchStep(attacker.Player, 3)
			Analytics.Onboarding(attacker.Player, Analytics.Steps.FirstHit)
		end
		Tutorial.OnDamage(attacker, target)
	end
	Raid.OnDamage(attacker, target, amount)
end
Combat.Hooks.OnSuper = function(rec, moveName)
	Analytics.SuperUsed(rec.Player, moveName)
end
Combat.Hooks.OnSpecial = function(rec)
	if rec.Player and not rec.Ctx.Lobby then
		Profile.Quest(rec.Player, "Special", 1)
	end
end
Profile.OnLoadoutChanged = function(player)
	local rec = Combat.ForPlayer(player)
	if rec then
		Combat.ApplyStats(rec)
	end
end

-- Remotes ---------------------------------------------------------------------------------------
-- Every menu request is rate limited (Guard) so spamming them can't slow the server down.
local function guarded(fn)
	return function(player, ...)
		if not Guard.Allow(player, "Shop") then
			return false
		end
		return fn(player, ...)
	end
end
local function shortString(value)
	return type(value) == "string" and #value <= 64
end
local function finite(value)
	return type(value) == "number" and math.abs(value) < math.huge
end
local function claimArg(fn)
	return guarded(function(player, index)
		if not finite(index) or index < 1 or index % 1 ~= 0 then
			return false
		end
		return fn(player, index)
	end)
end
local function stringArg(fn)
	return guarded(function(player, key)
		if not shortString(key) then
			return false
		end
		return fn(player, key)
	end)
end
Remotes.Equip.OnServerInvoke = guarded(function(player, slot, key, finish)
	if not shortString(slot) or not shortString(key) then
		return false
	end
	return Profile.Equip(player, slot, key, finish)
end)
Remotes.BuyPart.OnServerInvoke = stringArg(Profile.BuyPart)
Remotes.BuyPaint.OnServerInvoke = stringArg(Profile.BuyPaint)
Remotes.SetPaint.OnServerInvoke = stringArg(Profile.SetPaint)
Remotes.ClaimDaily.OnServerInvoke = guarded(Profile.ClaimDaily)
Remotes.ClaimQuest.OnServerInvoke = claimArg(Profile.ClaimQuest)
Remotes.ClaimWeekly.OnServerInvoke = claimArg(Profile.ClaimWeekly)
Remotes.SetTitle.OnServerInvoke = stringArg(Profile.SetTitle)
Remotes.SetStyle.OnServerInvoke = stringArg(Profile.SetStyle)
Remotes.SetCharacter.OnServerInvoke = stringArg(Profile.SetCharacter)
Remotes.SetCosmetic.OnServerInvoke = guarded(function(player, kind, key, variant)
	if not shortString(kind) or not shortString(key) or (variant ~= nil and not shortString(variant)) then
		return false
	end
	return Profile.SetCosmetic(player, kind, key, variant)
end)
Remotes.Spin.OnServerInvoke = guarded(Profile.Spin)
-- Analytics steps from the UI (whitelisted).
Remotes.Track.OnServerEvent:Connect(function(player, kind, detail)
	if not Guard.Allow(player, "Track") or not shortString(kind) then
		return
	end
	detail = type(detail) == "string" and string.sub(detail, 1, 40) or ""
	if kind == "LoadDone" and detail == "" then
		Milestones.Record(player, "LoadDone")
	elseif kind == "QuickBuildDone" and player:GetAttribute("QuickBuildEligible")
		and (detail == "0" or detail == "1" or detail == "2" or detail == "3+") then
		Milestones.Record(player, kind, detail)
	elseif kind == "PlayView" then
		Analytics.PlayView(player, detail)
	elseif kind == "PlayClick" then
		Analytics.PlayClick(player, detail)
	elseif kind == "FriendsOpen" then
		Analytics.PartyStep(player, 1)
	elseif kind == "InviteResultsTap" and detail == "win" then
		Analytics.Share(player, kind, detail)
	elseif (kind == "FavShown" or kind == "FavTap") and detail == "win2" then
		Analytics.Share(player, kind, detail)
	elseif kind == "ShareShown" or kind == "ShareTap" or kind == "ShareAccepted" then
		if detail == "KO" or detail == "win" then
			Analytics.Share(player, kind, detail)
		end
	end
end)
-- Play time: once a minute (10-minute gift, session-length funnel).
Players.PlayerAdded:Connect(function(player)
	Analytics.SessionStep(player, 1)
	task.spawn(function()
		local minutes = 0
		while player.Parent do
			task.wait(60)
			if not player.Parent then
				break
			end
			minutes += 1
			Profile.TickPlaytime(player, minutes)
		end
	end)
end)
Remotes.Tag.OnServerEvent:Connect(function(player)
	if Guard.Allow(player, "Emote") then
		Match.RequestTag(player)
	end
end)
-- Control settings: only known buttons, small numbers; saved with the profile.
local CONTROL_KINDS = { Light = true, Heavy = true, Special = true, Jump = true, Dodge = true, Super = true }
Remotes.SetControls.OnServerInvoke = guarded(function(player, prefs)
	local data = DataService.Get(player)
	if not data or type(prefs) ~= "table" then
		return false
	end
	if (prefs.Size ~= nil and not finite(prefs.Size)) or (prefs.Opacity ~= nil and not finite(prefs.Opacity)) then
		return false
	end
	local clean = { Size = math.clamp(prefs.Size or 1, 0.7, 1.5), Opacity = math.clamp(prefs.Opacity or 0.1, 0, 0.8), Offsets = {} }
	if type(prefs.Offsets) == "table" then
		for kind in CONTROL_KINDS do
			local off = prefs.Offsets[kind]
			if type(off) == "table" and finite(off[1]) and finite(off[2]) then
				clean.Offsets[kind] = { math.clamp(math.floor(off[1]), -600, 600), math.clamp(math.floor(off[2]), -600, 600) }
			end
		end
	end
	data.Controls = clean
	player:SetAttribute("Controls", game:GetService("HttpService"):JSONEncode(clean))
	return true
end)
-- The client asks for its state once its UI is ready (the join-time push can arrive too early).
Remotes.RequestState.OnServerEvent:Connect(function(player, what)
	if not Guard.Allow(player, "RequestState") or (what ~= nil and not shortString(what)) then
		return
	end
	if what == "HelpSeen" then
		Profile.MarkHelpSeen(player)
	elseif what == "IntroDone" then
		player:SetAttribute("QuickBuildEligible", false)
		-- Brand-new players go straight into the guided first fight. If their data or character is not
		-- ready yet (slow save load), try again for a few seconds instead of leaving them standing idle.
		task.spawn(function()
			if not Presence.Wait(player) then
				return
			end
			for _ = 1, 8 do
				local data = DataService.Get(player)
				if not player.Parent or (data and data.TutorialDone) or Tutorial.MaybeStart(player) then
					return
				end
				task.wait(1)
			end
		end)
	elseif what == "SkipTutorial" then
		Tutorial.Skip(player)
	elseif what == "TourSeen" then
		local data = DataService.Get(player)
		if data then
			data.TourSeen = true
			player:SetAttribute("TourSeen", true)
		end
	end
	Profile.Push(player)
end)

-- Characters ---------------------------------------------------------------------------------------
local function onCharacter(player, character)
	local humanoid = character:WaitForChild("Humanoid", 10)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not humanoid or not root or not player.Parent then
		return
	end
	-- Nothing in this game deals health damage: KOs come from the blast zones.
	humanoid.BreakJointsOnDeath = false
	humanoid.MaxHealth = 1e6
	humanoid.Health = 1e6
	local function setGroup(part)
		if part:IsA("BasePart") then
			part.CollisionGroup = "Fighters"
		end
	end
	for _, part in character:GetDescendants() do
		setGroup(part)
	end
	character.DescendantAdded:Connect(setGroup)
	local data = DataService.Get(player)
	if not data then
		return
	end
	local rec = Combat.Register(character, { Player = player, Name = player.DisplayName, Loadout = data.Loadout })
	-- Playing as a character (not your own avatar): respawn once in that character's body.
	local look = Config.Characters[data.Character]
	if rec and look and look.Signature then
		rec.Signature = look.Signature -- heroes bring their own signature special
		character:SetAttribute("SignatureAnim", look.Signature.Anim)
	end
	if look and look.Kit then
		if player:GetAttribute("LookPending") ~= data.Character then
			-- This body is the player's own avatar: respawn in the character's body instead.
			player:SetAttribute("LookPending", data.Character)
			task.defer(function()
				if player.Parent then
					player:LoadCharacterWithHumanoidDescription(Npc.DescFor(look))
				end
			end)
			return
		end
		player:SetAttribute("LookPending", nil) -- used up: the next respawn swaps again
	end
	Profile.DressCharacter(player)
	Profile.RefreshTag(player)
	-- Roblox swaps body parts while the avatar finishes loading, which drops parts welded to the
	-- old ones. Dress again whenever a body part or the head is replaced, and check a few times.
	local pending = false
	local function redressSoon()
		if pending then
			return
		end
		pending = true
		task.delay(0.4, function()
			pending = false
			if player.Character == character and character.Parent then
				Profile.DressCharacter(player)
				Profile.RefreshTag(player)
			end
		end)
	end
	character.ChildAdded:Connect(function(child)
		if child:IsA("BasePart") then
			redressSoon()
		end
	end)
	task.spawn(function()
		for _, delay in { 1, 2, 4, 8 } do
			task.wait(delay)
			if player.Character ~= character or not character.Parent then
				return
			end
			local folder = character:FindFirstChild("MixParts")
			if not folder or #folder:GetChildren() == 0 or not character:FindFirstChild("FighterTag", true) then
				redressSoon()
			end
		end
	end)
	if not Match.OnCharacter(player) then
		character:PivotTo(Match.LobbyCFrame())
	end
end

local function onPlayerAdded(player)
	Presence.Begin(player)
	local data = DataService.Load(player)
	if not data then
		player:Kick("Could not load your data. Please rejoin in a minute.")
		return
	end
	if not player.Parent then
		DataService.Release(player) -- left while loading
		return
	end
	for key, def in Config.Characters do
		if def.Kit and (def.Unlock == "Free" or key == data.Character) then
			task.spawn(preparePreview, key, player)
		end
	end
	local isNew = data.FirstSeen == 0 -- read before SetupPlayer stamps the first visit
	player:SetAttribute("QuickBuildEligible", isNew and not data.TutorialDone)
	if isNew then
		Milestones.Enroll(player, data)
	end
	if not isNew and next(data.Onboarded) == nil then
		data.Onboarded["1"] = true -- joined before steps were saved: don't count them as new again
	end
	Profile.SetupPlayer(player)
	Analytics.Onboarding(player, Analytics.Steps.Joined)
	Invites.OnJoin(player, isNew)
	Profile.LoadPasses(player) -- yields (one web call per pass)
	if not player.Parent then
		DataService.Release(player)
		return
	end
	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end
	Profile.Push(player)

	-- Safety net: if the intro never reports back, start the guided first fight anyway.
	Presence.Delay(player, 25, function()
		if player:GetAttribute("QuickBuildEligible") then
			-- Allow a slow loading screen plus the full card timer if IntroDone never arrives.
			task.wait(35)
			player:SetAttribute("QuickBuildEligible", false)
		end
		if player.Parent then
			Tutorial.MaybeStart(player)
		end
	end)

	-- One honest, skippable VIP suggestion for players who stay a while (never mid-fight).
	task.delay(420, function()
		if player.Parent and not Profile.GetActivity(player) then
			Profile.Offer(player, "Pass", "VIP", "Enjoying SMASH? VIP gives +50% coins and Star XP forever, a gold name and the Royal paint.")
		end
	end)
end

local function onPlayerRemoving(player)
	Tutorial.ClearPlayer(player)
	Match.ClearPlayer(player)
	Story.ClearPlayer(player)
	DataService.Release(player)
	Profile.ClearPlayer(player)
end

Players.PlayerAdded:Connect(function(player)
	task.spawn(onPlayerAdded, player)
end)
Players.PlayerRemoving:Connect(onPlayerRemoving)

-- Refresh idle lobbies on schedule changes, including ConfigService replacements.
task.spawn(function()
	local previous
	while true do
		local now = os.time()
		local current = Calendar.CoinEvent(Calendar.CoinSchedule(Config, now), now)
		-- Recurring windows are rebuilt each tick. Compare their contents.
		if (current == nil) ~= (previous == nil) or (current and previous and (
			current.startUtc ~= previous.startUtc or current.endUtc ~= previous.endUtc
			or current.name ~= previous.name or current.mult ~= previous.mult
		)) then
			previous = current
			for _, player in Players:GetPlayers() do
				Profile.Push(player)
			end
		end
		task.wait(1)
	end
end)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

-- Autosave every minute.
task.spawn(function()
	while true do
		task.wait(60)
		for _, player in Players:GetPlayers() do
			task.spawn(DataService.Save, player)
		end
	end
end)

game:BindToClose(function()
	local pending = 0
	for _, player in Players:GetPlayers() do
		pending += 1
		task.spawn(function()
			DataService.Save(player, true)
			pending -= 1
		end)
	end
	local deadline = os.clock() + 25
	while pending > 0 and os.clock() < deadline do
		task.wait()
	end
	if RunService:IsStudio() then
		task.wait(0.5)
	end
end)

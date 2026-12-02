-- The Collection book: every earnable cosmetic in one list ("23/63 collected"). Locked items show how
-- to earn them. Pure function of Config + the player's state snapshot, so it is unit tested.
-- Nothing here is sold: fighters cost coins earned by playing, everything else is earned in play.
local Config = require(script.Parent.Config)

local Collection = {}

local function sorted(map)
	local keys = {}
	for key in map do
		table.insert(keys, key)
	end
	table.sort(keys, function(a, b)
		local oa, ob = map[a].Order or 99, map[b].Order or 99
		if oa ~= ob then
			return oa < ob
		end
		return a < b
	end)
	return keys
end

-- Every title in the game, with how to get it.
function Collection.Titles()
	local list = { { Name = "Rookie", How = "Everyone starts here" } }
	for tier, reward in Config.StarRoad do
		if reward.Title then
			table.insert(list, { Name = reward.Title, How = "Reach Star Road level " .. tier })
		end
	end
	for i, chapter in Config.Chapters or {} do
		if chapter.Title then
			table.insert(list, { Name = chapter.Title, How = "Beat Story chapter " .. i })
		end
	end
	if Config.Raid and Config.Raid.FirstClearTitle then
		table.insert(list, { Name = Config.Raid.FirstClearTitle, How = "Win a Boss Raid" })
	end
	return list
end

local function fighterHow(def)
	if def.Unlock == "Coins" then
		return "Unlock for 💰 " .. def.Price .. " coins"
	elseif def.Unlock == "Story" then
		return "Beat Story chapter " .. (def.Chapter or "?")
	elseif def.Unlock == "Rank" then
		return "Reach " .. (def.Rank or "?") .. " trophies"
	end
	return "Free"
end

-- Returns { Sections = { { Title, Items = { {Kind, Key, Name, Icon, Owned, Equipped, How, Color} } } }, Owned, Total }
function Collection.Build(state)
	state = state or {}
	local sections = {}
	local owned, total = 0, 0
	local function add(section, item)
		table.insert(section.Items, item)
		total += 1
		if item.Owned then
			owned += 1
		end
	end

	local fighters = { Title = "🧑 Fighters", Items = {} }
	local skins = { Title = "🎨 Fighter skins (win matches as that fighter)", Items = {} }
	for _, key in Config.CharacterOrder or sorted(Config.Characters) do
		local def = Config.Characters[key]
		if def then
			add(fighters, {
				Kind = "Fighter",
				Key = key,
				Name = def.Name,
				Icon = def.Icon or "🧑",
				Owned = key == "Avatar" or (state.Characters ~= nil and state.Characters[key] == true),
				Equipped = state.Character == key,
				How = fighterHow(def),
			})
			if def.Kit then
				local wins = state.FighterWins and state.FighterWins[key] or 0
				for _, v in Config.SkinVariants do
					add(skins, {
						Kind = "Skin",
						Key = key,
						Variant = v.Key,
						Name = v.Name .. " " .. def.Name,
						Icon = def.Icon or "🧑",
						Color = v.Color,
						Owned = wins >= v.Wins,
						Equipped = state.Skin ~= nil and state.Skin[key] == v.Key,
						How = "Win " .. v.Wins .. " matches as " .. def.Name .. " (" .. math.min(wins, v.Wins) .. "/" .. v.Wins .. ")",
					})
				end
			end
		end
	end

	local trails = { Title = "✨ Trails", Items = {} }
	for _, key in sorted(Config.Trails) do
		local def = Config.Trails[key]
		add(trails, {
			Kind = "Trail",
			Key = key,
			Name = def.Name,
			Icon = "✨",
			Color = def.Color,
			Owned = state.Trails ~= nil and state.Trails[key] == true,
			Equipped = state.Trail == key,
			How = def.Level and ("Reach Star Road level " .. def.Level) or (def.Source or "Earn it in play"),
		})
	end

	local effects = { Title = "💥 KO effects (what your KOs look like)", Items = {} }
	for _, key in sorted(Config.KOEffects) do
		local def = Config.KOEffects[key]
		local have = (def.Level == nil and def.BossWins == nil)
			or (def.Level ~= nil and (state.StarTier or 0) >= def.Level)
			or (def.BossWins ~= nil and (state.BossWins or 0) >= def.BossWins)
		add(effects, {
			Kind = "KOEffect",
			Key = key,
			Name = def.Name,
			Icon = def.Icon,
			Owned = have,
			Equipped = (state.KOEffect or "Confetti") == key,
			How = def.Level and ("Reach Star Road level " .. def.Level) or (def.BossWins and "Win a Boss Raid" or "Free"),
		})
	end

	local emotes = { Title = "💃 Emotes", Items = {} }
	for _, e in Config.Emotes do
		add(emotes, {
			Kind = "Emote",
			Key = e.Key,
			Name = e.Name,
			Icon = e.Icon,
			Owned = Config.EmoteUnlocked(e.Key, state.StarTier or 0),
			How = e.Level and ("Reach Star Road level " .. e.Level) or "Free",
		})
	end

	local titles = { Title = "🏷️ Titles", Items = {} }
	local have = {}
	for _, t in state.Titles or { "Rookie" } do
		have[t] = true
	end
	for _, t in Collection.Titles() do
		add(titles, { Kind = "Title", Key = t.Name, Name = "\"" .. t.Name .. "\"", Icon = "🏷️", Owned = have[t.Name] == true, Equipped = state.Title == t.Name, How = t.How })
	end

	for _, section in { fighters, skins, trails, effects, emotes, titles } do
		table.insert(sections, section)
	end
	return { Sections = sections, Owned = owned, Total = total }
end

return Collection

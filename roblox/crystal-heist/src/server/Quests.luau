-- Daily quests: three goals a day, picked from Config.QuestPool, with cash rewards.
-- Other modules call Quests.Progress(player, kind, amount) when something happens.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local DataService = require(script.Parent.DataService)
local Economy = require(script.Parent.Economy)

local Quests = {}

local function today()
	return math.floor(os.time() / 86400) -- UTC day number
end

-- Same three quests for everyone on a given day (deterministic), so friends can do them together.
local function pickFor(day)
	local rng = Random.new(day * 7919)
	local pool = table.clone(Config.QuestOrder)
	local list = {}
	for _ = 1, math.min(Config.QuestsPerDay, #pool) do
		local index = rng:NextInteger(1, #pool)
		table.insert(list, { Id = table.remove(pool, index), Progress = 0, Claimed = false })
	end
	return list
end

-- Makes sure the player has today's quests (resets at 00:00 UTC).
function Quests.Ensure(player)
	local data = DataService.Get(player)
	if not data then
		return nil
	end
	local day = today()
	if type(data.Quests) ~= "table" or data.Quests.Day ~= day or type(data.Quests.List) ~= "table" then
		data.Quests = { Day = day, List = pickFor(day) }
	end
	return data.Quests
end

function Quests.Reward(player, questId)
	local data = DataService.Get(player)
	local quest = Config.Quests[questId]
	return math.floor(quest.Reward * (1 + (data and data.Rebirths or 0)))
end

function Quests.Progress(player, kind, amount)
	local quests = Quests.Ensure(player)
	if not quests then
		return
	end
	for _, entry in quests.List do
		local quest = Config.Quests[entry.Id]
		if quest and quest.Kind == kind and not entry.Claimed and entry.Progress < quest.Goal then
			entry.Progress = math.min(quest.Goal, entry.Progress + (amount or 1))
			if entry.Progress >= quest.Goal then
				Economy.Toast(player, "✅ Quest complete: " .. quest.Name .. "! Claim it in Quests.")
			end
			Economy.Push(player)
		end
	end
end

-- Remote: ClaimQuest:InvokeServer(index)
function Quests.Claim(player, index)
	local quests = Quests.Ensure(player)
	local entry = quests and type(index) == "number" and quests.List[index]
	local quest = entry and Config.Quests[entry.Id]
	if not quest or entry.Claimed or entry.Progress < quest.Goal then
		return false
	end
	entry.Claimed = true
	local reward = Quests.Reward(player, entry.Id)
	Economy.AddCoins(player, reward)
	Economy.Toast(player, "Quest reward: +" .. Format.Number(reward) .. " cash!")
	local allDone = true
	for _, e in quests.List do
		if not e.Claimed then
			allDone = false
		end
	end
	if allDone then
		local bonus = math.floor(Config.QuestAllBonus * (1 + (DataService.Get(player).Rebirths or 0)))
		Economy.AddCoins(player, bonus)
		Economy.Toast(player, "All quests done! Bonus +" .. Format.Number(bonus) .. " cash. New quests tomorrow!")
		Economy.Feed(player.DisplayName .. " finished all of today's quests!", Color3.fromRGB(120, 255, 160))
	end
	return true
end

-- What the client needs to show the Quests panel.
function Quests.State(player)
	local quests = Quests.Ensure(player)
	if not quests then
		return {}
	end
	local out = {}
	for i, entry in quests.List do
		local quest = Config.Quests[entry.Id]
		if not quest then
			-- A quest removed from Config: reset today's list instead of breaking the state sync.
			local data = DataService.Get(player)
			if data then
				data.Quests = { Day = quests.Day, List = pickFor(quests.Day) }
			end
			return Quests.State(player)
		end
		out[i] = {
			Name = quest.Name,
			Goal = quest.Goal,
			Progress = entry.Progress,
			Claimed = entry.Claimed,
			Reward = Quests.Reward(player, entry.Id),
		}
	end
	return out
end

return Quests

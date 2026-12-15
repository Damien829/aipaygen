-- Live tuning with Roblox ConfigService (what live-ops teams use instead of republishing):
-- change balance numbers or switch features on/off from Creator Hub > Configs while servers run,
-- and A/B test them with Experiments. Every key has a safe default from Config.luau, so the game
-- plays exactly the same when no config is published (or the service is unreachable).
--
-- To use one: Creator Hub > your experience > Configs > add a key with the exact name below
-- (same type as the default), then Publish. Running servers pick it up within a few minutes.
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Calendar = require(ReplicatedStorage.Shared.Calendar)
local defaultEvents = Config.CoinEvents
local defaultRule = Config.CoinEventRule
local F = Config.Fight
local LiveConfig = {}

-- key = { get = current value, set = apply a new value }. Only server-side numbers live here;
-- anything the client also reads would need to be sent to clients as well.
-- A live key that reads/writes `tbl[field]` (with a default used when the field is unset).
local function field(tbl, name, default)
	return {
		Get = function()
			local v = tbl[name]
			if v == nil then
				return default
			end
			return v
		end,
		Set = function(v)
			tbl[name] = v
		end,
	}
end

local KEYS = {
	-- Fighting balance
	superDamage = field(F, "SuperDamage"),
	superGainDeal = field(F, "SuperGainDeal"),
	superGainTake = field(F, "SuperGainTake"),
	staminaRegen = field(F, "StaminaRegen"),
	staminaCostLight = field(F.StaminaCost, "Light"),
	staminaCostHeavy = field(F.StaminaCost, "Heavy"),
	staminaCostSpecial = field(F.StaminaCost, "Special"),
	staminaCostDodge = field(F.StaminaCost, "Dodge"),
	-- Weapons
	weaponsEnabled = field(Config.WeaponDrops, "Enabled", true),
	weaponDropMinSeconds = field(Config.WeaponDrops.Every, 1),
	weaponDropMaxSeconds = field(Config.WeaponDrops.Every, 2),
	weaponMaxOnStage = field(Config.WeaponDrops, "MaxOnStage"),
	-- Economy and features
	rewardedVideoEnabled = field(Config.Ads, "RewardedVideo", true),
	coinMultiplier = field(Config.Rewards, "LiveMultiplier", 1), -- 2 = a double-coins weekend
}
LiveConfig.Keys = KEYS

-- Applies `value` to `key` if it has the same type as the default; anything else is ignored.
function LiveConfig.Apply(key, value)
	local entry = KEYS[key]
	if not entry or value == nil then
		return false
	end
	if type(value) ~= type(entry.Get()) then
		warn("[LiveConfig] Ignored", key, "- expected a", type(entry.Get()), "got", type(value))
		return false
	end
	if type(value) == "number" and (value ~= value or value < 0) then
		return false -- never apply NaN or negative balance numbers
	end
	entry.Set(value)
	return true
end

-- Creator Hub key coinEvent is one JSON object with the fields in Config.CoinEvents.
-- Replace the entire window atomically. Deleting the key restores the shipped schedule.
function LiveConfig.ApplyCoinEvent(value)
	if type(value) == "string" then
		local ok, decoded = pcall(HttpService.JSONDecode, HttpService, value)
		value = ok and decoded or nil
	end
	if Calendar.ValidCoinEvent(value) then
		Config.CoinEvents = { value }
		Config.CoinEventRule = nil
	else
		Config.CoinEvents = defaultEvents
		Config.CoinEventRule = defaultRule
	end
end

local function applyAll(snapshot)
	local read, window = pcall(snapshot.GetValue, snapshot, "coinEvent")
	LiveConfig.ApplyCoinEvent(read and window or nil)
	for key in KEYS do
		local ok, value = pcall(snapshot.GetValue, snapshot, key)
		if ok and value ~= nil then
			LiveConfig.Apply(key, value)
		end
	end
end

function LiveConfig.Init()
	task.spawn(function()
		local ok, snapshot = pcall(function()
			return game:GetService("ConfigService"):GetConfigAsync()
		end)
		if not ok or not snapshot then
			return -- no configs published yet (or offline): defaults from Config.luau stay in place
		end
		applyAll(snapshot)
		snapshot.UpdateAvailable:Connect(function()
			pcall(function()
				snapshot:Refresh()
			end)
			applyAll(snapshot)
		end)
	end)
end

return LiveConfig

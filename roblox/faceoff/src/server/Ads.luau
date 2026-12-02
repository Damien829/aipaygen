-- Ad space (Roblox immersive ads + an opt-in rewarded video).
--
-- Billboards: block parts with an AdGui (8x4.5 to 32x18 studs, nothing in front of them). Roblox
-- fills them with ads only for players allowed to see ads; everyone else (including under-13s)
-- gets our own SMASH poster instead (done on each player's screen by Effects.client).
-- Rewarded video: the player chooses to press "Watch a short ad" in the Shop (lobby only, never in
-- a fight) and gets the reward product right after the video. Nothing is ever forced.
local AdService = game:GetService("AdService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Profile = require(script.Parent.Profile)
local Visuals = require(script.Parent.Visuals)
local Guard = require(script.Parent.Guard)

local Ads = {}

-- One ad billboard facing `facing` (a flat direction), with a dark frame around it.
-- `name` shows in the Creator Dashboard's per-ad-unit metrics, so keep it unique and readable.
function Ads.Billboard(name, position, facing, width, parent, video)
	width = math.clamp(width, 8, 32)
	local height = width * 9 / 16
	local cf = CFrame.lookAt(position, position + facing)
	local model = Instance.new("Model")
	model.Name = name
	Visuals.Part({
		Name = "Frame",
		Size = Vector3.new(width + 1, height + 1, 0.6),
		CFrame = cf * CFrame.new(0, 0, 0.45),
		Color = Color3.fromRGB(28, 28, 34),
		Material = Enum.Material.Metal,
		CanCollide = false,
		CanQuery = false,
		Parent = model,
	})
	local screen = Visuals.Part({
		Name = name,
		Size = Vector3.new(width, height, 0.4),
		CFrame = cf,
		Color = Color3.fromRGB(10, 10, 14),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		CanQuery = false,
		Parent = model,
	})
	local ad = Instance.new("AdGui")
	ad.Face = Enum.NormalId.Front
	ad.EnableVideoAds = video == true
	ad.Parent = screen
	CollectionService:AddTag(screen, "AdSpot")
	model.Parent = parent
	return model
end

-- The lobby's ad spots: a big jumbotron high above the battle zone (clear of the Story portal), and a
-- sign at each other zone, raised so no props cover their lower edge.
function Ads.Lobby(parent)
	Ads.Billboard("Ad_Lobby_Jumbotron", Vector3.new(0, 37, -114), Vector3.new(0, 0, 1), 32, parent, true)
	Ads.Billboard("Ad_Lobby_Forge", Vector3.new(134, 12, 8), Vector3.new(-1, 0, 0), 16, parent)
	Ads.Billboard("Ad_Lobby_StarRoad", Vector3.new(0, 12, 122), Vector3.new(0, 0, -1), 16, parent)
	Ads.Billboard("Ad_Lobby_Training", Vector3.new(-126, 12, 0), Vector3.new(1, 0, 0), 16, parent)
end

-- One billboard behind each real-world fight stage, where the scenery never covers it.
local ARENA_SPOT = {
	Rooftop = Vector3.new(0, 40, -48),
	Dojo = Vector3.new(0, 40, -48),
	Harbor = Vector3.new(-40, 30, -50),
	Warehouse = Vector3.new(0, 34, -27.9),
	Street = Vector3.new(0, 36, -18.6),
	Canyon = Vector3.new(0, 40, -48),
}
-- Switched off: a board hanging in the sky over a fight read as a glitch (a black box) and pulled eyes off
-- the action. Fights stay clean; ads live in the lobby. Set ARENA_ADS = true to bring them back.
local ARENA_ADS = false
function Ads.Arena(theme, origin, parent)
	local offset = ARENA_ADS and theme.Set and ARENA_SPOT[theme.Set]
	if offset then
		Ads.Billboard("Ad_Arena_" .. theme.Set, origin + offset, Vector3.new(0, 0, 1), 24, parent)
	end
end

-- Rewarded video ----------------------------------------------------------------------------------
local busy = {}
Remotes.WatchAd.OnServerEvent:Connect(function(player)
	local info = Config.Products[Config.Ads.RewardProduct]
	if busy[player] or not info or info.Id == 0 or not Guard.Allow(player, "WatchAd") then
		return
	end
	if Config.Ads.RewardedVideo == false then -- switched off live (LiveConfig "rewardedVideoEnabled")
		Profile.Toast(player, "Videos are taking a break right now. Try again later!")
		return
	end
	if Profile.GetActivity(player) then
		Profile.Toast(player, "Videos are only in the lobby, not during a fight.")
		return
	end
	busy[player] = true
	local ok, result = pcall(function()
		local reward = AdService:CreateAdRewardFromDevProductId(info.Id)
		return AdService:ShowRewardedVideoAdAsync(player, reward)
	end)
	busy[player] = nil
	-- The reward itself arrives as a normal product receipt (Monetization grants it, exactly once).
	if player.Parent then
		Remotes.WatchAd:FireClient(player, ok, ok and tostring(result) or nil)
	end
end)

return Ads

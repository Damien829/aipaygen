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

-- Game-day blimp: a big colorful airship that drifts slowly back and forth high in the sky, with an
-- ad banner on its side facing the camera (16x9 studs, inside Roblox's valid 8x4.5 to 32x18 range).
-- The server builds it standing still; each player's screen does the drifting (smooth, no network traffic).
local BLIMP_COLORS = {
	{ Color3.fromRGB(255, 80, 120), Color3.fromRGB(255, 220, 60) },
	{ Color3.fromRGB(60, 170, 255), Color3.fromRGB(255, 255, 255) },
	{ Color3.fromRGB(120, 220, 90), Color3.fromRGB(255, 160, 40) },
}
local blimpCount = 0
function Ads.Blimp(name, center, span, parent, scale)
	blimpCount += 1
	local colors = BLIMP_COLORS[(blimpCount - 1) % #BLIMP_COLORS + 1]
	local model = Instance.new("Model")
	model.Name = name
	local function part(props)
		props.Anchored = true
		props.CanCollide = false
		props.CanQuery = false
		props.CanTouch = false
		props.CastShadow = false
		props.Parent = model
		return Visuals.Part(props)
	end
	local body = part({ Name = "Envelope", Size = Vector3.new(30, 11, 11), CFrame = CFrame.new(center), Color = colors[1], Material = Enum.Material.SmoothPlastic })
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = body
	-- a stripe around the middle and tail fins
	local stripe = part({ Name = "Stripe", Size = Vector3.new(3, 11.2, 11.2), CFrame = CFrame.new(center + Vector3.new(-6, 0, 0)), Color = colors[2], Material = Enum.Material.SmoothPlastic })
	local sm = Instance.new("SpecialMesh")
	sm.MeshType = Enum.MeshType.Sphere
	sm.Scale = Vector3.new(1, 1, 1)
	sm.Parent = stripe
	for _, fin in { { 0, 4.5, 0 }, { 0, -4.5, 0 }, { 0, 0, 4.5 }, { 0, 0, -4.5 } } do
		part({ Name = "Fin", Size = Vector3.new(4, fin[2] ~= 0 and 5 or 0.4, fin[3] ~= 0 and 5 or 0.4), CFrame = CFrame.new(center + Vector3.new(14, fin[2] * 0.6, fin[3] * 0.6)), Color = colors[2], Material = Enum.Material.SmoothPlastic })
	end
	part({ Name = "Gondola", Size = Vector3.new(7, 2, 3), CFrame = CFrame.new(center + Vector3.new(0, -6.4, 0)), Color = Color3.fromRGB(40, 40, 50), Material = Enum.Material.Metal })
	-- the ad banner hangs on the camera side of the envelope
	part({ Name = "BannerFrame", Size = Vector3.new(17, 10, 0.3), CFrame = CFrame.new(center + Vector3.new(0, 0, 5.9)), Color = Color3.fromRGB(25, 25, 32), Material = Enum.Material.SmoothPlastic })
	local screen = part({ Name = name, Size = Vector3.new(16, 9, 0.3), CFrame = CFrame.new(center + Vector3.new(0, 0, 6.15)), Color = Color3.fromRGB(10, 10, 14), Material = Enum.Material.SmoothPlastic })
	local ad = Instance.new("AdGui")
	ad.Face = Enum.NormalId.Front
	ad.Parent = screen
	-- Front of a CFrame.new part faces -Z; turn the screen so its front faces the camera (+Z).
	screen.CFrame = CFrame.lookAt(screen.Position, screen.Position + Vector3.new(0, 0, 1))
	CollectionService:AddTag(screen, "AdSpot")
	model.PrimaryPart = body
	if scale and scale ~= 1 then
		model:ScaleTo(scale) -- (banner stays valid down to 0.5: 8x4.5 studs)
	end
	model:SetAttribute("Span", span)
	model:SetAttribute("Period", 46 + blimpCount * 7)
	model:SetAttribute("Phase", blimpCount * 1.7)
	CollectionService:AddTag(model, "AdBlimp")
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
	Ads.Blimp("Ad_Lobby_Blimp", Vector3.new(0, 62, -60), 50, parent)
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
-- Fights get a game-day blimp drifting high behind the stage instead of a fixed board (a board hanging in
-- the sky read as a glitch and sat in the middle of the action). It stays above the fighters' heads.
local _ = ARENA_SPOT -- (old fixed-board spots, kept for reference)
function Ads.Arena(theme, origin, parent)
	local setName = theme.Future or theme.Set
	if setName then
		Ads.Blimp("Ad_Arena_" .. setName, origin + Vector3.new(0, 30, -34), 40, parent, 0.75) -- in front of the stage scenery, high behind the fighters (the band the fight camera shows)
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

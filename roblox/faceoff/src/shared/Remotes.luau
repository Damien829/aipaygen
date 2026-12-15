-- Server creates the remotes; client waits for them. Same API on both sides.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local EVENTS = {
	"State", -- server -> client: profile snapshot
	"Notify", -- server -> client: toasts, feed, hit/KO effects, open panel, offers
	"Match", -- server -> client: arena / match / story state
	"Attack", -- client -> server: "Light" | "Heavy" | "Special"
	"Dodge", -- client -> server
	"Knockback", -- server -> client: velocity, stun seconds
	"Dialogue", -- server -> client: story lines
	"DialogueDone", -- client -> server
	"Queue", -- client -> server: "Ranked" | "FFA" | nil (leave)
	"RequestPreview", -- client -> server: fighter key
	"RequestState", -- client -> server
	"WatchAd", -- client -> server: the player chose to watch a rewarded video; server -> client: result
	"Challenge", -- client -> server: ("Send", userId) | ("Accept", userId) | ("Decline", userId)
	"Emote", -- client -> server: emote key from Config.Emotes (played on everyone's screen)
	"Tag", -- client -> server: Tag Team swap request
	"Track", -- client -> server: a UI step for the analytics funnels (whitelisted names only)
	"Block", -- client -> server: ("Sync", {userIds}) | ("Add", userId) | ("Remove", userId): challenges from them are ignored
}
local FUNCTIONS = { "Equip", "BuyPart", "BuyPaint", "SetPaint", "ClaimDaily", "StartStory", "ClaimQuest", "ClaimWeekly", "SetTitle", "SetStyle", "SetCharacter", "SetControls", "SetCosmetic", "Spin" }

local Remotes = {}

if RunService:IsServer() then
	local folder = Instance.new("Folder")
	folder.Name = "Remotes"
	for _, name in EVENTS do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
		Remotes[name] = remote
	end
	for _, name in FUNCTIONS do
		local remote = Instance.new("RemoteFunction")
		remote.Name = name
		remote.Parent = folder
		Remotes[name] = remote
	end
	folder.Parent = ReplicatedStorage
else
	local folder = ReplicatedStorage:WaitForChild("Remotes")
	for _, name in EVENTS do
		Remotes[name] = folder:WaitForChild(name)
	end
	for _, name in FUNCTIONS do
		Remotes[name] = folder:WaitForChild(name)
	end
end

return Remotes

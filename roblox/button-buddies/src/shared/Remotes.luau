-- Server creates the remotes; client waits for them. Same API on both sides.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local EVENTS = {
	"State", -- server -> client: profile snapshot
	"Notify", -- server -> client: toasts, celebrations, effects, hints
	"RequestState", -- client -> server: ("Skip") skips the training hill
	"Travel", -- client -> server: tower key or "Lobby"
	"Party", -- client -> server: ("Invite", userId) | ("Accept", userId) | ("Decline", userId) | ("Leave")
	"Emote", -- client -> server: emote key (plays for everyone)
	"Chat", -- client -> server: index into Config.QuickChat (preset phrases only)
	"Block", -- client -> server: ("Sync", {userIds}) | ("Add", userId): invites from them are ignored
}
local FUNCTIONS = { "Buy", "Equip", "ClaimDaily", "ClaimQuest", "ClaimWeekly" }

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

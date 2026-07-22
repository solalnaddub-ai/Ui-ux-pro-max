--[[
	Net.lua
	Tiny helper so server and client can refer to remotes by name without
	worrying about creation order. The server creates every remote up front
	(see Main.server.lua calling Net.init()); the client just waits for them.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = {}

local REMOTE_EVENTS = {
	"MoneyUpdated", -- server -> client: (money)
	"StatsUpdated", -- server -> client: (statsTable)
	"BrainrotSpawned", -- server -> client: (spawnId, rarityName, mutationName, cframe)
	"BrainrotCollected", -- server -> client: (spawnId)
	"BrainrotPlaced", -- server -> client: (slotIndex, brainrotData)
	"Notify", -- server -> client: (message, kind)
	"RebirthCompleted", -- server -> client: (newRebirthCount, newMultiplier)
}

local REMOTE_FUNCTIONS = {
	"CollectBrainrot", -- client -> server: (spawnId) -> success, reason
	"PlaceBrainrotInSlot", -- client -> server: (heldBrainrotId, slotIndex) -> success, reason
	"PurchaseUpgrade", -- client -> server: (upgradeKey) -> success, reason, newLevel
	"PurchaseBaseFloor", -- client -> server: () -> success, reason
	"PurchaseRebirth", -- client -> server: () -> success, reason
	"GetFullState", -- client -> server: () -> stateTable
	"PurchaseGamepass", -- client -> server: (gamepassKey) -> promptedBoolean
}

local folder

local function getRemotesFolder()
	if folder then
		return folder
	end
	if RunService:IsServer() then
		folder = ReplicatedStorage:FindFirstChild("RemotesFolder")
		if not folder then
			folder = Instance.new("Folder")
			folder.Name = "RemotesFolder"
			folder.Parent = ReplicatedStorage
		end
	else
		folder = ReplicatedStorage:WaitForChild("RemotesFolder")
	end
	return folder
end

-- Must be called once on the server before anything else uses Net.
function Net.init()
	local remotesFolder = getRemotesFolder()
	for _, name in ipairs(REMOTE_EVENTS) do
		if not remotesFolder:FindFirstChild(name) then
			local e = Instance.new("RemoteEvent")
			e.Name = name
			e.Parent = remotesFolder
		end
	end
	for _, name in ipairs(REMOTE_FUNCTIONS) do
		if not remotesFolder:FindFirstChild(name) then
			local f = Instance.new("RemoteFunction")
			f.Name = name
			f.Parent = remotesFolder
		end
	end
end

function Net.getEvent(name)
	local remotesFolder = getRemotesFolder()
	return remotesFolder:WaitForChild(name)
end

function Net.getFunction(name)
	local remotesFolder = getRemotesFolder()
	return remotesFolder:WaitForChild(name)
end

return Net

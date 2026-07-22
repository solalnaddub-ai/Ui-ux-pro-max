--[[
	PlayerDataStore.lua (server-only)
	Thin, retrying wrapper around DataStoreService. Keeps all pcall/backoff
	noise out of PlayerDataService so that module can focus on game logic.
]]

local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Modules.Config)

local PlayerDataStore = {}

local store
local function getStore()
	if not store then
		store = DataStoreService:GetDataStore(Config.DATASTORE_NAME)
	end
	return store
end

local MAX_ATTEMPTS = 5

local function withRetry(fn)
	if not RunService:IsServer() then
		return false, "client cannot access DataStores"
	end
	local attempt = 0
	local lastErr
	while attempt < MAX_ATTEMPTS do
		attempt += 1
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		lastErr = result
		task.wait(2 ^ attempt * 0.25) -- 0.5s, 1s, 2s, 4s...
	end
	return false, lastErr
end

function PlayerDataStore.load(userId)
	local key = "Player_" .. tostring(userId)
	return withRetry(function()
		return getStore():GetAsync(key)
	end)
end

function PlayerDataStore.save(userId, data)
	local key = "Player_" .. tostring(userId)
	return withRetry(function()
		getStore():SetAsync(key, data)
		return true
	end)
end

return PlayerDataStore

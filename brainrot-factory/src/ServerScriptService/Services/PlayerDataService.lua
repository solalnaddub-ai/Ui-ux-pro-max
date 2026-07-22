--[[
	PlayerDataService.lua (server-only)
	Owns the in-memory "profile" for every connected player: money, upgrade
	levels, rebirths, base floor, placed Brainrots, and gamepass cache.
	Every other server service reads/writes profiles exclusively through
	this module so there is one consistent in-memory source of truth, with
	periodic + on-leave + BindToClose persistence to DataStores.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Modules.Config)
local PlayerDataStore = require(script.Parent.Parent.Modules.PlayerDataStore)

local PlayerDataService = {}

local profiles = {} -- [userId] = profile table
local dirty = {} -- [userId] = true if profile changed since last save

local function defaultProfile()
	return {
		money = Config.STARTING_MONEY,
		rebirths = 0,
		upgrades = {
			spawnSpeed = 1,
			luck = 1,
			mutationChance = 1,
			slots = 1,
			run = 1,
		},
		baseFloor = 1,
		-- Sparse array: [slotIndex] = { name, rarity, mutation, baseIncome }
		placedBrainrots = {},
		gamepasses = {}, -- populated by GamepassService, not persisted (source of truth is Roblox)
	}
end

-- Shallow-merges saved data onto a fresh default profile so new fields added
-- in later updates always exist even for old save files.
local function hydrate(saved)
	local profile = defaultProfile()
	if type(saved) ~= "table" then
		return profile
	end
	profile.money = type(saved.money) == "number" and saved.money or profile.money
	profile.rebirths = type(saved.rebirths) == "number" and saved.rebirths or profile.rebirths
	profile.baseFloor = type(saved.baseFloor) == "number" and saved.baseFloor or profile.baseFloor
	if type(saved.upgrades) == "table" then
		for key, value in pairs(saved.upgrades) do
			if type(value) == "number" then
				profile.upgrades[key] = value
			end
		end
	end
	if type(saved.placedBrainrots) == "table" then
		profile.placedBrainrots = saved.placedBrainrots
	end
	return profile
end

function PlayerDataService.load(player)
	local ok, saved = PlayerDataStore.load(player.UserId)
	local profile = hydrate(ok and saved or nil)
	profiles[player.UserId] = profile
	dirty[player.UserId] = false
	return profile
end

function PlayerDataService.get(player)
	return profiles[player.UserId]
end

function PlayerDataService.markDirty(player)
	dirty[player.UserId] = true
end

local function toSavable(profile)
	return {
		money = profile.money,
		rebirths = profile.rebirths,
		baseFloor = profile.baseFloor,
		upgrades = profile.upgrades,
		placedBrainrots = profile.placedBrainrots,
	}
end

function PlayerDataService.save(player)
	local profile = profiles[player.UserId]
	if not profile then
		return
	end
	local ok = PlayerDataStore.save(player.UserId, toSavable(profile))
	if ok then
		dirty[player.UserId] = false
	end
	return ok
end

function PlayerDataService.saveIfDirty(player)
	if dirty[player.UserId] then
		PlayerDataService.save(player)
	end
end

function PlayerDataService.release(player)
	PlayerDataService.save(player)
	profiles[player.UserId] = nil
	dirty[player.UserId] = nil
end

-- Total base slots available: floor allowance + gamepass Extra Floor bonus.
function PlayerDataService.totalSlots(player)
	local profile = profiles[player.UserId]
	if not profile then
		return 0
	end
	local total = Config.STARTING_BASE_SLOTS
	for _, floor in ipairs(Config.BaseFloors) do
		if floor.level > 1 and profile.baseFloor >= floor.level then
			total += floor.extraSlots
		end
	end
	if profile.gamepasses.ExtraFloor then
		local topFloor = Config.BaseFloors[Config.MAX_BASE_FLOOR]
		if profile.baseFloor < Config.MAX_BASE_FLOOR then
			total += topFloor.extraSlots
		end
	end
	return total
end

function PlayerDataService.autosaveLoop()
	while true do
		task.wait(Config.AUTOSAVE_INTERVAL)
		for _, player in ipairs(Players:GetPlayers()) do
			PlayerDataService.saveIfDirty(player)
		end
	end
end

game:BindToClose(function()
	for _, player in ipairs(Players:GetPlayers()) do
		PlayerDataService.save(player)
	end
end)

return PlayerDataService

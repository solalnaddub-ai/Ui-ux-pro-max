--[[
	Config.lua
	Single source of truth for every tunable number in Brainrot Factory.
	Shared by server (authoritative calculations) and client (UI previews).
]]

local Config = {}

Config.DATASTORE_NAME = "BrainrotFactory_PlayerData_v1"
Config.AUTOSAVE_INTERVAL = 60 -- seconds
Config.INCOME_TICK = 1 -- seconds between passive income payouts

Config.STARTING_MONEY = 0
Config.STARTING_BASE_SLOTS = 10

--============================================================
-- CONVEYOR: SPAWN SPEED
--============================================================
-- Interval (seconds) between Brainrot spawns, keyed by Spawn Speed level.
Config.SpawnSpeed = {
	maxLevel = 100,
	intervalKeypoints = {
		{ level = 1, value = 30 },
		{ level = 10, value = 10 },
		{ level = 25, value = 3 },
		{ level = 50, value = 1.5 },
		{ level = 100, value = 0.5 },
	},
	-- Cost to go FROM (level-1) TO level.
	costKeypoints = {
		{ level = 1, value = 50 },
		{ level = 10, value = 50000 },
		{ level = 50, value = 1e30 },
	},
	-- Starting at this level, multiple Brainrots can spawn on the belt at once.
	simultaneousSpawnStartLevel = 50,
	simultaneousSpawnEvery = 25, -- +1 concurrent spawn every N levels past the start
}

--============================================================
-- CONVEYOR: LUCK
--============================================================
Config.Luck = {
	maxLevel = 1000,
	-- "Bonus %" reweights the rarity table toward rarer tiers (see RNG module).
	bonusPercentKeypoints = {
		{ level = 1, value = 0 },
		{ level = 10, value = 100 },
		{ level = 100, value = 1000 },
		{ level = 1000, value = 20000 }, -- "huge chance of Secret" territory
	},
	costKeypoints = {
		{ level = 1, value = 100 },
		{ level = 10, value = 25000 },
		{ level = 100, value = 5e12 },
		{ level = 1000, value = 5e31 }, -- Nonillion/Decillion range
	},
}

--============================================================
-- CONVEYOR: MUTATION CHANCE
--============================================================
Config.MutationChance = {
	maxLevel = 100,
	-- % chance ANY mutation triggers on a spawned Brainrot.
	chancePercentKeypoints = {
		{ level = 1, value = 1 },
		{ level = 100, value = 50 },
	},
	costKeypoints = {
		{ level = 1, value = 200 },
		{ level = 10, value = 15000 },
		{ level = 100, value = 2.5e14 },
	},
}

--============================================================
-- RARITIES
--============================================================
-- weight = chance out of 100. income = {min, max} $/second at mutation x1.
Config.Rarities = {
	{ name = "Common", weight = 70, income = { 1, 10 }, color = Color3.fromRGB(200, 200, 200) },
	{ name = "Rare", weight = 20, income = { 90, 500 }, color = Color3.fromRGB(85, 170, 255) },
	{ name = "Epic", weight = 7, income = { 1000, 10000 }, color = Color3.fromRGB(170, 85, 255) },
	{ name = "Legendary", weight = 2, income = { 20000, 100000 }, color = Color3.fromRGB(255, 170, 0) },
	{ name = "Mythic", weight = 0.8, income = { 500000, 5000000 }, color = Color3.fromRGB(255, 60, 60) },
	{ name = "Secret", weight = 0.15, income = { 1e7, 5e8 }, color = Color3.fromRGB(30, 30, 30) },
	{ name = "Divine", weight = 0.04, income = { 1e9, 1e11 }, color = Color3.fromRGB(255, 240, 150) },
	{ name = "Celestial", weight = 0.01, income = { 1e11, 1e13 }, color = Color3.fromRGB(120, 200, 255) },
	{ name = "OG", weight = 0.001, income = { 1e13, 1e15 }, color = Color3.fromRGB(255, 215, 0) },
	-- Exclusive tiers: not part of the base 100%, unlocked by rebirth milestones.
	-- Each unlock siphons a sliver of weight off the OG tier so totals still
	-- sum to (very close to) 100.
	{
		name = "Exclusive",
		weight = 0.0004,
		income = { 1e15, 1e18 },
		color = Color3.fromRGB(255, 0, 128),
		unlockRebirth = 3,
	},
	{
		name = "Ultra Exclusive",
		weight = 0.00005,
		income = { 1e18, 1e21 },
		color = Color3.fromRGB(0, 255, 200),
		unlockRebirth = 6,
	},
	{
		name = "Ultimate",
		weight = 0.000005,
		income = { 1e21, 1e24 },
		color = Color3.fromRGB(255, 255, 255),
		unlockRebirth = 10,
	},
}

--============================================================
-- MUTATIONS
--============================================================
-- weight is relative, only used AMONG mutation tiers once a mutation has
-- already been decided to trigger (see MutationChance above).
Config.Mutations = {
	{ name = "Normal", multiplier = 1, weight = 0 }, -- applied when the mutation roll fails
	{ name = "Golden", multiplier = 2, weight = 40 },
	{ name = "Diamond", multiplier = 5, weight = 25 },
	{ name = "Rainbow", multiplier = 10, weight = 15 },
	{ name = "Void", multiplier = 25, weight = 10 },
	{ name = "Glitch", multiplier = 75, weight = 6 },
	{ name = "Corrupted", multiplier = 200, weight = 3 },
	{ name = "Galaxy", multiplier = 1000, weight = 1 },
}

--============================================================
-- BASE / FLOORS / SLOTS
--============================================================
Config.BaseFloors = {
	{ level = 1, name = "Ground Floor", extraSlots = 0, cost = 0 },
	{ level = 2, name = "First Floor", extraSlots = 10, cost = 100000 },
	{ level = 3, name = "Second Floor", extraSlots = 20, cost = 1e7 },
	{ level = 4, name = "Third Floor", extraSlots = 50, cost = 1e10 },
}
Config.MAX_BASE_FLOOR = 4

Config.SlotUpgrade = {
	maxLevel = 50,
	costBase = 500,
	costRatio = 1.25, -- exponential: cost(level) = costBase * costRatio^(level-1)
	bonusPercentKeypoints = {
		{ level = 1, value = 0 },
		{ level = 10, value = 100 }, -- +100% revenue
		{ level = 50, value = 1000 }, -- +1000% revenue
	},
}

--============================================================
-- RUN / TERRAIN UPGRADE (global multiplier + visual tier)
--============================================================
Config.Run = {
	maxLevel = 100,
	multiplierKeypoints = {
		{ level = 1, value = 1 },
		{ level = 2, value = 1.25 },
		{ level = 5, value = 2 },
		{ level = 10, value = 5 },
		{ level = 25, value = 20 },
		{ level = 50, value = 100 },
		{ level = 100, value = 1000 },
	},
	costKeypoints = {
		{ level = 1, value = 0 },
		{ level = 2, value = 1000 },
		{ level = 10, value = 500000 },
		{ level = 25, value = 5e9 },
		{ level = 50, value = 5e15 },
		{ level = 100, value = 5e25 },
	},
	-- Visual tiers unlocked as the terrain evolves.
	visualTiers = {
		{ level = 1, name = "Small Factory" },
		{ level = 10, name = "Medium Factory" },
		{ level = 25, name = "Laboratory" },
		{ level = 50, name = "Futuristic Factory" },
		{ level = 75, name = "Cosmic Factory" },
	},
}

--============================================================
-- REBIRTHS
--============================================================
-- cost(n) = 10^(3n+3), bonus(n) = 2^n. Hits every anchor from the design doc
-- exactly (R1: 1M/x2 ... R5: 1Qi/x32) and reaches the x1024 floor at R10.
Config.Rebirth = {
	minGuaranteedLevel = 10, -- x1024
	getCost = function(n)
		return 10 ^ (3 * n + 3)
	end,
	getMultiplier = function(n)
		return 2 ^ n
	end,
}

--============================================================
-- GAMEPASSES (Robux) - placeholder product IDs, replace with real ones
-- from the Roblox Creator Dashboard once this experience is published.
--============================================================
Config.Gamepasses = {
	VIP = { id = 0, price = 399, moneyBonusPercent = 25 },
	UltraLuck = { id = 0, price = 799, luckBonusPercent = 150 },
	DoubleMoney = { id = 0, price = 499, moneyMultiplier = 2 },
	AutoCollect = { id = 0, price = 299 },
	ExtraFloor = { id = 0, price = 999 },
	ExclusiveBrainrotPack = { id = 0, price = 1499 },
}

return Config

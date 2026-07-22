--[[
	CostFormulas.lua
	Pure functions turning an upgrade's current level into its cost / effect.
	Shared by client (to preview "next level" in the shop UI) and server
	(authoritative validation before spending money). Keep this module free
	of any Roblox service calls so both sides always agree on the numbers.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Modules.Config)
local Interpolate = require(ReplicatedStorage.Modules.Interpolate)

local CostFormulas = {}

-- Spawn Speed --------------------------------------------------------------

function CostFormulas.spawnSpeedInterval(level)
	return Interpolate.eval(Config.SpawnSpeed.intervalKeypoints, level)
end

function CostFormulas.spawnSpeedCost(level)
	return Interpolate.eval(Config.SpawnSpeed.costKeypoints, level)
end

function CostFormulas.spawnSpeedConcurrentSpawns(level)
	local cfg = Config.SpawnSpeed
	if level < cfg.simultaneousSpawnStartLevel then
		return 1
	end
	return 1 + math.floor((level - cfg.simultaneousSpawnStartLevel) / cfg.simultaneousSpawnEvery)
end

-- Luck -----------------------------------------------------------------

function CostFormulas.luckBoost(level)
	local percent = Interpolate.evalLinear(Config.Luck.bonusPercentKeypoints, level)
	return 1 + percent / 100
end

function CostFormulas.luckCost(level)
	return Interpolate.eval(Config.Luck.costKeypoints, level)
end

-- Mutation Chance --------------------------------------------------------

function CostFormulas.mutationChancePercent(level)
	return Interpolate.evalLinear(Config.MutationChance.chancePercentKeypoints, level)
end

function CostFormulas.mutationChanceCost(level)
	return Interpolate.eval(Config.MutationChance.costKeypoints, level)
end

-- Slots -------------------------------------------------------------------

function CostFormulas.slotUpgradeBonusMultiplier(level)
	local percent = Interpolate.evalLinear(Config.SlotUpgrade.bonusPercentKeypoints, level)
	return 1 + percent / 100
end

function CostFormulas.slotUpgradeCost(level)
	local cfg = Config.SlotUpgrade
	return cfg.costBase * cfg.costRatio ^ (level - 1)
end

-- Run / Terrain -------------------------------------------------------------

function CostFormulas.runMultiplier(level)
	return Interpolate.eval(Config.Run.multiplierKeypoints, level)
end

function CostFormulas.runCost(level)
	return Interpolate.eval(Config.Run.costKeypoints, level)
end

function CostFormulas.runVisualTier(level)
	local tiers = Config.Run.visualTiers
	local current = tiers[1]
	for _, tier in ipairs(tiers) do
		if level >= tier.level then
			current = tier
		end
	end
	return current.name
end

-- Rebirth -------------------------------------------------------------------

function CostFormulas.rebirthCost(nextRebirthNumber)
	return Config.Rebirth.getCost(nextRebirthNumber)
end

function CostFormulas.rebirthMultiplier(rebirthCount)
	if rebirthCount <= 0 then
		return 1
	end
	return Config.Rebirth.getMultiplier(rebirthCount)
end

return CostFormulas

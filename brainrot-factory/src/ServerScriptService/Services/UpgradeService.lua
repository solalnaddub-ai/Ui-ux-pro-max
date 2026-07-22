--[[
	UpgradeService.lua (server-only)
	Validates and applies every purchasable upgrade: Spawn Speed, Luck,
	Mutation Chance, Slot bonus, Base Floors, and Run/Terrain. All cost
	checks happen here, server-side, using the same CostFormulas the client
	uses only to *preview* prices.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Modules.Config)
local CostFormulas = require(ReplicatedStorage.Modules.CostFormulas)
local Net = require(ReplicatedStorage.Remotes.Net)

local PlayerDataService = require(script.Parent.PlayerDataService)
local PlotService = require(script.Parent.PlotService)

local UpgradeService = {}

local UPGRADE_DEFS = {
	spawnSpeed = { costFn = CostFormulas.spawnSpeedCost, maxLevel = Config.SpawnSpeed.maxLevel },
	luck = { costFn = CostFormulas.luckCost, maxLevel = Config.Luck.maxLevel },
	mutationChance = { costFn = CostFormulas.mutationChanceCost, maxLevel = Config.MutationChance.maxLevel },
	slots = { costFn = CostFormulas.slotUpgradeCost, maxLevel = Config.SlotUpgrade.maxLevel },
	run = { costFn = CostFormulas.runCost, maxLevel = Config.Run.maxLevel },
}

local function purchaseUpgrade(player, upgradeKey)
	local def = UPGRADE_DEFS[upgradeKey]
	if not def then
		return false, "unknown upgrade"
	end

	local profile = PlayerDataService.get(player)
	if not profile then
		return false, "no profile"
	end

	local currentLevel = profile.upgrades[upgradeKey]
	if currentLevel >= def.maxLevel then
		return false, "max level reached", currentLevel
	end

	local cost = def.costFn(currentLevel)
	if profile.money < cost then
		return false, "not enough money", currentLevel
	end

	profile.money -= cost
	profile.upgrades[upgradeKey] = currentLevel + 1
	PlayerDataService.markDirty(player)

	if upgradeKey == "run" then
		local tierName = CostFormulas.runVisualTier(profile.upgrades.run)
		PlotService.setRunVisualTier(player, tierName)
	end

	return true, nil, profile.upgrades[upgradeKey]
end

local function purchaseBaseFloor(player)
	local profile = PlayerDataService.get(player)
	if not profile then
		return false, "no profile"
	end

	local nextFloorLevel = profile.baseFloor + 1
	if nextFloorLevel > Config.MAX_BASE_FLOOR then
		return false, "max floor reached"
	end

	local floorDef = Config.BaseFloors[nextFloorLevel]
	if profile.money < floorDef.cost then
		return false, "not enough money"
	end

	profile.money -= floorDef.cost
	profile.baseFloor = nextFloorLevel
	PlayerDataService.markDirty(player)
	PlotService.unlockFloor(player, nextFloorLevel)

	return true, nil, nextFloorLevel
end

UpgradeService.purchaseUpgrade = purchaseUpgrade
UpgradeService.purchaseBaseFloor = purchaseBaseFloor
UpgradeService.defs = UPGRADE_DEFS

function UpgradeService.init()
	local purchaseUpgradeFn = Net.getFunction("PurchaseUpgrade")
	purchaseUpgradeFn.OnServerInvoke = function(player, upgradeKey)
		return purchaseUpgrade(player, upgradeKey)
	end

	local purchaseFloorFn = Net.getFunction("PurchaseBaseFloor")
	purchaseFloorFn.OnServerInvoke = function(player)
		return purchaseBaseFloor(player)
	end
end

return UpgradeService

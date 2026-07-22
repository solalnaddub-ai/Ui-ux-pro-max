--[[
	RebirthService.lua (server-only)
	Prestige loop: spend money once you're rich enough to wipe your progress
	back to Rebirth-0 defaults in exchange for a permanent, stacking global
	income multiplier (x2 per rebirth, cost 10^(3n+3) - see CostFormulas).
	Higher rebirth counts also unlock the Exclusive/Ultra Exclusive/Ultimate
	rarity tiers via Config.Rarities[*].unlockRebirth, checked by RNG.lua.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CostFormulas = require(ReplicatedStorage.Modules.CostFormulas)
local Net = require(ReplicatedStorage.Remotes.Net)

local PlayerDataService = require(script.Parent.PlayerDataService)
local PlotService = require(script.Parent.PlotService)

local RebirthService = {}

local rebirthCompletedEvent = Net.getEvent("RebirthCompleted")

local function purchaseRebirth(player)
	local profile = PlayerDataService.get(player)
	if not profile then
		return false, "no profile"
	end

	local nextRebirthNumber = profile.rebirths + 1
	local cost = CostFormulas.rebirthCost(nextRebirthNumber)
	if profile.money < cost then
		return false, "not enough money"
	end

	profile.money = 0
	profile.rebirths = nextRebirthNumber
	profile.upgrades.spawnSpeed = 1
	profile.upgrades.luck = 1
	profile.upgrades.mutationChance = 1
	profile.upgrades.slots = 1
	profile.upgrades.run = 1
	profile.baseFloor = 1
	profile.placedBrainrots = {}
	PlayerDataService.markDirty(player)

	-- Wipe the base back to its starting state without losing plot ownership.
	PlotService.resetForRebirth(player)

	local newMultiplier = CostFormulas.rebirthMultiplier(profile.rebirths)
	rebirthCompletedEvent:FireClient(player, profile.rebirths, newMultiplier)

	return true, nil, profile.rebirths, newMultiplier
end

RebirthService.purchaseRebirth = purchaseRebirth

function RebirthService.init()
	local purchaseRebirthFn = Net.getFunction("PurchaseRebirth")
	purchaseRebirthFn.OnServerInvoke = function(player)
		return purchaseRebirth(player)
	end
end

return RebirthService

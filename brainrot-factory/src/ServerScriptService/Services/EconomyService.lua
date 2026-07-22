--[[
	EconomyService.lua (server-only)
	The heartbeat of the idle game: once per Config.INCOME_TICK, sums every
	placed Brainrot's income for each online player, applies every
	multiplier layer (slot upgrade, run/terrain, rebirth, gamepasses), and
	credits their money.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Modules.Config)
local CostFormulas = require(ReplicatedStorage.Modules.CostFormulas)
local NumberFormat = require(ReplicatedStorage.Modules.NumberFormat)
local Net = require(ReplicatedStorage.Remotes.Net)

local PlayerDataService = require(script.Parent.PlayerDataService)

local EconomyService = {}

local moneyUpdatedEvent = Net.getEvent("MoneyUpdated")
local statsUpdatedEvent = Net.getEvent("StatsUpdated")

-- Sums the raw $/s from every placed Brainrot before global multipliers.
local function baseIncomePerSecond(profile)
	local total = 0
	for _, brainrot in pairs(profile.placedBrainrots) do
		total += brainrot.baseIncome
	end
	return total
end

function EconomyService.incomePerSecond(player)
	local profile = PlayerDataService.get(player)
	if not profile then
		return 0
	end

	local base = baseIncomePerSecond(profile)
	local slotMultiplier = CostFormulas.slotUpgradeBonusMultiplier(profile.upgrades.slots)
	local runMultiplier = CostFormulas.runMultiplier(profile.upgrades.run)
	local rebirthMultiplier = CostFormulas.rebirthMultiplier(profile.rebirths)

	local gamepassMultiplier = 1
	if profile.gamepasses.VIP then
		gamepassMultiplier *= 1 + Config.Gamepasses.VIP.moneyBonusPercent / 100
	end
	if profile.gamepasses.DoubleMoney then
		gamepassMultiplier *= Config.Gamepasses.DoubleMoney.moneyMultiplier
	end

	return base * slotMultiplier * runMultiplier * rebirthMultiplier * gamepassMultiplier
end

function EconomyService.tick()
	for _, player in ipairs(Players:GetPlayers()) do
		local profile = PlayerDataService.get(player)
		if profile then
			local perSecond = EconomyService.incomePerSecond(player)
			if perSecond > 0 then
				profile.money += perSecond * Config.INCOME_TICK
				PlayerDataService.markDirty(player)
			end
			moneyUpdatedEvent:FireClient(player, profile.money)
			statsUpdatedEvent:FireClient(player, {
				money = profile.money,
				incomePerSecond = perSecond,
				moneyFormatted = NumberFormat.format(profile.money),
				incomeFormatted = NumberFormat.formatPerSecond(perSecond),
				rebirths = profile.rebirths,
				upgrades = profile.upgrades,
				baseFloor = profile.baseFloor,
			})
		end
	end
end

function EconomyService.start()
	task.spawn(function()
		while true do
			task.wait(Config.INCOME_TICK)
			EconomyService.tick()
		end
	end)
end

return EconomyService

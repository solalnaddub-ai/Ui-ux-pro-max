--[[
	Main.server.lua
	Boot sequence for Brainrot Factory. Order matters: Net must exist before
	any service touches remotes, plots must exist before players get
	assigned one, and player data must load before the conveyor/economy
	loops start reading it.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Modules.Config)
local CostFormulas = require(ReplicatedStorage.Modules.CostFormulas)
local NumberFormat = require(ReplicatedStorage.Modules.NumberFormat)
local Net = require(ReplicatedStorage.Remotes.Net)

Net.init()

local Services = script.Parent:WaitForChild("Services")
local PlayerDataService = require(Services.PlayerDataService)
local PlotService = require(Services.PlotService)
local ConveyorService = require(Services.ConveyorService)
local EconomyService = require(Services.EconomyService)
local UpgradeService = require(Services.UpgradeService)
local RebirthService = require(Services.RebirthService)
local GamepassService = require(Services.GamepassService)

PlotService.init()
UpgradeService.init()
RebirthService.init()
GamepassService.init()

local function buildStateSnapshot(player)
	local profile = PlayerDataService.get(player)
	if not profile then
		return nil
	end

	local upgradesInfo = {}
	for key, def in pairs(UpgradeService.defs) do
		local level = profile.upgrades[key]
		upgradesInfo[key] = {
			level = level,
			maxLevel = def.maxLevel,
			nextCost = level < def.maxLevel and def.costFn(level) or nil,
			nextCostFormatted = level < def.maxLevel and NumberFormat.format(def.costFn(level)) or nil,
		}
	end

	local nextFloor = Config.BaseFloors[profile.baseFloor + 1]
	local nextRebirthCost = CostFormulas.rebirthCost(profile.rebirths + 1)

	return {
		money = profile.money,
		moneyFormatted = NumberFormat.format(profile.money),
		incomePerSecond = EconomyService.incomePerSecond(player),
		rebirths = profile.rebirths,
		rebirthMultiplier = CostFormulas.rebirthMultiplier(profile.rebirths),
		nextRebirthCost = nextRebirthCost,
		nextRebirthCostFormatted = NumberFormat.format(nextRebirthCost),
		nextRebirthMultiplier = CostFormulas.rebirthMultiplier(profile.rebirths + 1),
		baseFloor = profile.baseFloor,
		maxBaseFloor = Config.MAX_BASE_FLOOR,
		nextFloorCost = nextFloor and nextFloor.cost or nil,
		nextFloorCostFormatted = nextFloor and NumberFormat.format(nextFloor.cost) or nil,
		totalSlots = PlayerDataService.totalSlots(player),
		usedSlots = (function()
			local n = 0
			for _ in pairs(profile.placedBrainrots) do
				n += 1
			end
			return n
		end)(),
		upgrades = upgradesInfo,
		gamepasses = profile.gamepasses,
		placedBrainrots = profile.placedBrainrots,
		runVisualTier = CostFormulas.runVisualTier(profile.upgrades.run),
	}
end

Net.getFunction("GetFullState").OnServerInvoke = function(player)
	return buildStateSnapshot(player)
end

local function onPlayerAdded(player)
	PlayerDataService.load(player)

	local plotModel, plotOrigin = PlotService.assignPlot(player)

	local function spawnCharacterAtPlot(character)
		if not plotOrigin then
			return
		end
		local humanoidRootPart = character:WaitForChild("HumanoidRootPart", 5)
		if humanoidRootPart then
			humanoidRootPart.CFrame = plotOrigin * CFrame.new(0, 5, 40)
		end
	end

	player.CharacterAdded:Connect(spawnCharacterAtPlot)
	if player.Character then
		spawnCharacterAtPlot(player.Character)
	end

	GamepassService.refreshOwnership(player)
	ConveyorService.startForPlayer(player)
end

local function onPlayerRemoving(player)
	ConveyorService.stopForPlayer(player)
	PlotService.releasePlot(player)
	PlayerDataService.release(player)
end

for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
end
Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)

EconomyService.start()
task.spawn(PlayerDataService.autosaveLoop)

print("[Brainrot Factory] Server started.")

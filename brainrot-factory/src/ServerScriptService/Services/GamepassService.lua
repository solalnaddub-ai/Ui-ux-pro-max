--[[
	GamepassService.lua (server-only)
	Checks/caches gamepass ownership per player and lets the client prompt a
	purchase. Product IDs live in Config.Gamepasses and are placeholders
	(0) - replace them with real IDs from the Creator Dashboard once this
	experience is published, otherwise UserOwnsGamePassAsync will error for
	every pass (handled gracefully below, it just treats it as "not owned").

	Effects:
	  VIP (399R$)                +25% money            (EconomyService)
	  Ultra Luck (799R$)         +150% rarity chance    (RNG via ConveyorService)
	  2x Money (499R$)           doubles all income      (EconomyService)
	  Auto Collect (299R$)       auto-collects Brainrots (ConveyorService)
	  Extra Floor (999R$)        +1 floor worth of slots (PlayerDataService.totalSlots)
	  Exclusive Brainrot Pack    grants exclusive-tier Brainrots directly
]]

local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Modules.Config)
local Net = require(ReplicatedStorage.Remotes.Net)

local PlayerDataService = require(script.Parent.PlayerDataService)
local PlotService = require(script.Parent.PlotService)
local BrainrotCatalog = require(ReplicatedStorage.Modules.BrainrotCatalog)

local GamepassService = {}

local notifyEvent = Net.getEvent("Notify")
local brainrotPlacedEvent = Net.getEvent("BrainrotPlaced")

local EXCLUSIVE_GRANT_RARITIES = { "Exclusive", "Ultra Exclusive" }

local function findRarity(name)
	for _, rarity in ipairs(Config.Rarities) do
		if rarity.name == name then
			return rarity
		end
	end
	return nil
end

local function grantExclusiveBrainrots(player)
	local profile = PlayerDataService.get(player)
	if not profile then
		return
	end
	local totalSlots = PlayerDataService.totalSlots(player)

	for _, rarityName in ipairs(EXCLUSIVE_GRANT_RARITIES) do
		local rarity = findRarity(rarityName)
		if rarity then
			local freeSlotIndex
			for i = 1, totalSlots do
				if not profile.placedBrainrots[i] then
					freeSlotIndex = i
					break
				end
			end
			if not freeSlotIndex then
				notifyEvent:FireClient(player, "Base full - free up a slot to receive your Exclusive Brainrots!", "warning")
				break
			end

			local income = math.random() * (rarity.income[2] - rarity.income[1]) + rarity.income[1]
			local displayName = BrainrotCatalog.randomName(rarity.name)
			profile.placedBrainrots[freeSlotIndex] = {
				name = displayName,
				rarity = rarity.name,
				mutation = "Normal",
				baseIncome = income,
			}
			local pedestal = PlotService.getSlotPart(player, freeSlotIndex)
			if pedestal then
				pedestal:SetAttribute("Occupied", true)
			end
			brainrotPlacedEvent:FireClient(player, freeSlotIndex, profile.placedBrainrots[freeSlotIndex])
		end
	end
	PlayerDataService.markDirty(player)
end

local function checkOwnership(player, passKey)
	local passDef = Config.Gamepasses[passKey]
	if not passDef or passDef.id == 0 then
		return false
	end
	local ok, owns = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passDef.id)
	end)
	return ok and owns or false
end

function GamepassService.refreshOwnership(player)
	local profile = PlayerDataService.get(player)
	if not profile then
		return
	end
	for passKey in pairs(Config.Gamepasses) do
		profile.gamepasses[passKey] = checkOwnership(player, passKey)
	end
end

local function promptPurchase(player, passKey)
	local passDef = Config.Gamepasses[passKey]
	if not passDef then
		return false
	end
	if passDef.id == 0 then
		notifyEvent:FireClient(player, "This gamepass isn't configured yet.", "warning")
		return false
	end
	MarketplaceService:PromptGamePassPurchase(player, passDef.id)
	return true
end

function GamepassService.init()
	local purchaseGamepassFn = Net.getFunction("PurchaseGamepass")
	purchaseGamepassFn.OnServerInvoke = function(player, passKey)
		return promptPurchase(player, passKey)
	end

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, gamePassId, wasPurchased)
		if not wasPurchased then
			return
		end
		local profile = PlayerDataService.get(player)
		if not profile then
			return
		end
		for passKey, passDef in pairs(Config.Gamepasses) do
			if passDef.id == gamePassId then
				profile.gamepasses[passKey] = true
				notifyEvent:FireClient(player, passKey .. " purchased! Thank you!", "success")
				if passKey == "ExclusiveBrainrotPack" then
					grantExclusiveBrainrots(player)
				end
			end
		end
	end)
	-- Note: Main.server.lua calls GamepassService.refreshOwnership(player)
	-- itself, right after PlayerDataService.load, so ownership is always
	-- checked once a profile actually exists to store it in.
end

return GamepassService

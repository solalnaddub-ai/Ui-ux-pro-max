--[[
	ConveyorService.lua (server-only)
	Owns the per-player spawn loop: rolls a Brainrot (rarity + mutation),
	drops a placeholder Part at the belt's spawn point, tweens it to the end
	point, and lets the player collect it (touch, click, or Auto Collect
	gamepass) into a free base slot.
]]

local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Modules.Config)
local CostFormulas = require(ReplicatedStorage.Modules.CostFormulas)
local BrainrotCatalog = require(ReplicatedStorage.Modules.BrainrotCatalog)
local Net = require(ReplicatedStorage.Remotes.Net)

local PlotService = require(script.Parent.PlotService)
local PlayerDataService = require(script.Parent.PlayerDataService)
local RNG = require(script.Parent.Parent.Modules.RNG)

local ConveyorService = {}

local BELT_TRAVEL_TIME = 8 -- seconds for a Brainrot to cross the whole belt

local activeSpawns = {} -- [spawnId] = { model, userId, rarity, mutation, baseIncome, collected }
local runningLoops = {} -- [userId] = true while that player's spawn loop should keep going
local nextSpawnId = 0

local brainrotSpawnedEvent = Net.getEvent("BrainrotSpawned")
local brainrotCollectedEvent = Net.getEvent("BrainrotCollected")
local brainrotPlacedEvent = Net.getEvent("BrainrotPlaced")
local notifyEvent = Net.getEvent("Notify")

local function createBrainrotModel(rarity, mutation, displayName)
	local part = Instance.new("Part")
	part.Name = displayName
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.new(3, 3, 3)
	part.Material = mutation.name == "Normal" and Enum.Material.SmoothPlastic or Enum.Material.Neon
	part.Color = rarity.color
	part.Anchored = true
	part.CanCollide = false

	if mutation.name ~= "Normal" then
		local mutationColors = {
			Golden = Color3.fromRGB(255, 215, 0),
			Diamond = Color3.fromRGB(180, 255, 255),
			Rainbow = Color3.fromRGB(255, 100, 255),
			Void = Color3.fromRGB(40, 0, 60),
			Glitch = Color3.fromRGB(0, 255, 100),
			Corrupted = Color3.fromRGB(255, 0, 0),
			Galaxy = Color3.fromRGB(100, 0, 200),
		}
		part.Color = mutationColors[mutation.name] or rarity.color
	end

	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.new(0, 160, 0, 40)
	billboard.StudsOffset = Vector3.new(0, 2.5, 0)
	billboard.AlwaysOnTop = true
	billboard.Parent = part

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	label.TextColor3 = rarity.color
	label.TextStrokeTransparency = 0
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	local mutationTag = mutation.name ~= "Normal" and (" [" .. mutation.name .. "]") or ""
	label.Text = displayName .. mutationTag
	label.Parent = billboard

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Collect"
	prompt.ObjectText = displayName
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.Parent = part

	return part, prompt
end

local function collectSpawn(spawnId, player)
	local spawnData = activeSpawns[spawnId]
	if not spawnData or spawnData.collected then
		return false, "already collected"
	end
	if spawnData.userId ~= player.UserId then
		return false, "not your Brainrot"
	end

	local profile = PlayerDataService.get(player)
	if not profile then
		return false, "no profile"
	end

	local totalSlots = PlayerDataService.totalSlots(player)
	local usedSlots = 0
	for _ in pairs(profile.placedBrainrots) do
		usedSlots += 1
	end
	if usedSlots >= totalSlots then
		notifyEvent:FireClient(player, "Your base is full! Upgrade floors for more slots.", "warning")
		return false, "base full"
	end

	local freeSlotIndex
	for i = 1, totalSlots do
		if not profile.placedBrainrots[i] then
			freeSlotIndex = i
			break
		end
	end
	if not freeSlotIndex then
		return false, "no free slot"
	end

	spawnData.collected = true
	activeSpawns[spawnId] = nil

	profile.placedBrainrots[freeSlotIndex] = {
		name = spawnData.displayName,
		rarity = spawnData.rarity.name,
		mutation = spawnData.mutation.name,
		baseIncome = spawnData.baseIncome,
	}
	PlayerDataService.markDirty(player)

	local pedestal = PlotService.getSlotPart(player, freeSlotIndex)
	if pedestal and spawnData.model and spawnData.model.Parent then
		spawnData.model.CFrame = pedestal.CFrame * CFrame.new(0, 2, 0)
		spawnData.model.Anchored = true
		spawnData.model.Name = "PlacedBrainrot"
		spawnData.model.Parent = pedestal
		pedestal:SetAttribute("Occupied", true)
	elseif spawnData.model then
		spawnData.model:Destroy()
	end

	brainrotCollectedEvent:FireClient(player, spawnId)
	brainrotPlacedEvent:FireClient(player, freeSlotIndex, profile.placedBrainrots[freeSlotIndex])

	return true
end

ConveyorService.collectSpawn = collectSpawn

local function spawnOne(player)
	local profile = PlayerDataService.get(player)
	if not profile then
		return
	end
	local spawnPoint, endPoint = PlotService.getConveyorPoints(player)
	if not spawnPoint or not endPoint then
		return
	end

	local extraLuckMultiplier = 1
	if profile.gamepasses.UltraLuck then
		extraLuckMultiplier = 1 + Config.Gamepasses.UltraLuck.luckBonusPercent / 100
	end
	local rarity = RNG.rollRarity(profile.upgrades.luck, profile.rebirths, extraLuckMultiplier)
	local mutation = RNG.rollMutation(profile.upgrades.mutationChance)
	local income = RNG.rollIncome(rarity) * mutation.multiplier
	local displayName = BrainrotCatalog.randomName(rarity.name)

	nextSpawnId += 1
	local spawnId = nextSpawnId

	local model, prompt = createBrainrotModel(rarity, mutation, displayName)
	model.CFrame = spawnPoint.CFrame
	model.Parent = workspace

	activeSpawns[spawnId] = {
		model = model,
		userId = player.UserId,
		rarity = rarity,
		mutation = mutation,
		baseIncome = income,
		displayName = displayName,
		collected = false,
	}

	prompt.Triggered:Connect(function(triggeringPlayer)
		collectSpawn(spawnId, triggeringPlayer)
	end)

	brainrotSpawnedEvent:FireClient(player, spawnId, rarity.name, mutation.name, income)

	local tween = TweenService:Create(model, TweenInfo.new(BELT_TRAVEL_TIME, Enum.EasingStyle.Linear), {
		CFrame = endPoint.CFrame,
	})
	tween:Play()
	tween.Completed:Connect(function()
		local spawnData = activeSpawns[spawnId]
		if not spawnData or spawnData.collected then
			return
		end
		if profile.gamepasses.AutoCollect then
			collectSpawn(spawnId, player)
			return
		end
		-- Left uncollected: despawn after a grace period so the belt doesn't clog.
		task.delay(15, function()
			local stillActive = activeSpawns[spawnId]
			if stillActive and not stillActive.collected then
				activeSpawns[spawnId] = nil
				if stillActive.model and stillActive.model.Parent then
					stillActive.model:Destroy()
				end
			end
		end)
	end)
end

function ConveyorService.startForPlayer(player)
	if runningLoops[player.UserId] then
		return
	end
	runningLoops[player.UserId] = true
	task.spawn(function()
		while runningLoops[player.UserId] and player.Parent do
			local profile = PlayerDataService.get(player)
			if profile then
				local level = profile.upgrades.spawnSpeed
				local interval = CostFormulas.spawnSpeedInterval(level)
				local concurrent = CostFormulas.spawnSpeedConcurrentSpawns(level)
				for _ = 1, concurrent do
					if runningLoops[player.UserId] then
						spawnOne(player)
					end
				end
				task.wait(interval)
			else
				task.wait(1)
			end
		end
	end)
end

function ConveyorService.stopForPlayer(player)
	runningLoops[player.UserId] = nil
	for spawnId, spawnData in pairs(activeSpawns) do
		if spawnData.userId == player.UserId then
			if spawnData.model and spawnData.model.Parent then
				spawnData.model:Destroy()
			end
			activeSpawns[spawnId] = nil
		end
	end
end

return ConveyorService

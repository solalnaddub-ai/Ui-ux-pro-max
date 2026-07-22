--[[
	PlotService.lua (server-only)
	Procedurally builds every player's factory plot - there are no
	pre-made Studio models in this project, so the conveyor belt, base
	floors, and slot pedestals are all generated from primitive Parts at
	server start. Everything for all 4 floors is built up front but kept
	locked/invisible-ish until the player actually buys that floor, which
	avoids expensive runtime remodeling on every purchase.
]]

local Workspace = game:GetService("Workspace")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Modules.Config)

local PlotService = {}

local POOL_SIZE = 50
local PLOT_SPACING = 150
local BELT_LENGTH = 60
local FLOOR_HEIGHT = 14

local plotsFolder
local playerToPlotIndex = {} -- [userId] = index
local plotIndexToPlayer = {} -- [index] = userId
local plotModels = {} -- [index] = Model

local LOCKED_TRANSPARENCY = 0.75

local function createBaseplate(index)
	local part = Instance.new("Part")
	part.Name = "Baseplate"
	part.Anchored = true
	part.Size = Vector3.new(80, 2, 100)
	part.Position = Vector3.new(index * PLOT_SPACING, 0, 0)
	part.Material = Enum.Material.Grass
	part.Color = Color3.fromRGB(80, 130, 80)
	return part
end

local function createConveyor(plotModel, origin)
	local belt = Instance.new("Part")
	belt.Name = "ConveyorBelt"
	belt.Anchored = true
	belt.Size = Vector3.new(8, 1, BELT_LENGTH)
	belt.Material = Enum.Material.Metal
	belt.Color = Color3.fromRGB(60, 60, 65)
	belt.CFrame = origin * CFrame.new(0, 1.5, -20)
	belt.Parent = plotModel

	local spawnPoint = Instance.new("Part")
	spawnPoint.Name = "ConveyorSpawnPoint"
	spawnPoint.Anchored = true
	spawnPoint.CanCollide = false
	spawnPoint.Transparency = 1
	spawnPoint.Size = Vector3.new(1, 1, 1)
	spawnPoint.CFrame = belt.CFrame * CFrame.new(0, 2, -BELT_LENGTH / 2 + 2)
	spawnPoint.Parent = plotModel

	local endPoint = Instance.new("Part")
	endPoint.Name = "ConveyorEndPoint"
	endPoint.Anchored = true
	endPoint.CanCollide = false
	endPoint.Transparency = 1
	endPoint.Size = Vector3.new(1, 1, 1)
	endPoint.CFrame = belt.CFrame * CFrame.new(0, 2, BELT_LENGTH / 2 - 2)
	endPoint.Parent = plotModel

	return belt
end

local function createSlotGrid(plotModel, floorLevel, count, columns, centerCFrame)
	local grid = Instance.new("Folder")
	grid.Name = "Floor" .. floorLevel .. "Slots"
	grid.Parent = plotModel

	local rows = math.ceil(count / columns)
	local spacing = 6
	local startX = -((columns - 1) * spacing) / 2
	local startZ = -((rows - 1) * spacing) / 2

	local slots = {}
	for i = 1, count do
		local col = (i - 1) % columns
		local row = math.floor((i - 1) / columns)
		local pedestal = Instance.new("Part")
		pedestal.Name = "Slot"
		pedestal.Anchored = true
		pedestal.Size = Vector3.new(4, 1, 4)
		pedestal.Material = Enum.Material.Concrete
		pedestal.Color = Color3.fromRGB(150, 150, 150)
		pedestal.CFrame = centerCFrame * CFrame.new(startX + col * spacing, 0, startZ + row * spacing)
		pedestal:SetAttribute("SlotIndex", 0) -- assigned by caller after all floors built
		pedestal:SetAttribute("FloorLevel", floorLevel)
		pedestal:SetAttribute("Occupied", false)
		pedestal.Parent = grid
		table.insert(slots, pedestal)
	end
	return slots
end

local function assignGlobalSlotIndices(plotModel)
	local index = 0
	for floorLevel = 1, Config.MAX_BASE_FLOOR do
		local grid = plotModel:FindFirstChild("Floor" .. floorLevel .. "Slots")
		if grid then
			for _, pedestal in ipairs(grid:GetChildren()) do
				index += 1
				pedestal:SetAttribute("SlotIndex", index)
			end
		end
	end
end

local function setFloorLocked(plotModel, floorLevel, locked)
	local grid = plotModel:FindFirstChild("Floor" .. floorLevel .. "Slots")
	if not grid then
		return
	end
	for _, pedestal in ipairs(grid:GetChildren()) do
		pedestal.Transparency = locked and LOCKED_TRANSPARENCY or 0
		pedestal.CanCollide = not locked
	end
	local platform = plotModel:FindFirstChild("FloorPlatform" .. floorLevel)
	if platform then
		platform.Transparency = locked and LOCKED_TRANSPARENCY or 0
	end
end

local function createFloorPlatform(plotModel, floorLevel, baseCFrame)
	if floorLevel == 1 then
		return baseCFrame
	end
	local platform = Instance.new("Part")
	platform.Name = "FloorPlatform" .. floorLevel
	platform.Anchored = true
	platform.Size = Vector3.new(70, 1, 70)
	platform.Material = Enum.Material.Concrete
	platform.Color = Color3.fromRGB(120, 120, 130)
	local yOffset = (floorLevel - 1) * FLOOR_HEIGHT
	platform.CFrame = baseCFrame * CFrame.new(0, yOffset, 30)
	platform.Parent = plotModel
	return platform.CFrame
end

local function buildPlot(index)
	local plotModel = Instance.new("Model")
	plotModel.Name = "Plot_" .. index

	local baseplate = createBaseplate(index)
	baseplate.Parent = plotModel
	plotModel.PrimaryPart = baseplate

	local origin = baseplate.CFrame
	createConveyor(plotModel, origin)

	local floorSlotCounts = { 10, 10, 20, 50 } -- Config.BaseFloors extraSlots, floor1 uses starting slots
	local columnsPerFloor = { 5, 5, 5, 10 }

	for floorLevel = 1, Config.MAX_BASE_FLOOR do
		local floorCFrame = createFloorPlatform(plotModel, floorLevel, origin)
		createSlotGrid(plotModel, floorLevel, floorSlotCounts[floorLevel], columnsPerFloor[floorLevel], floorCFrame)
	end

	assignGlobalSlotIndices(plotModel)

	-- Floor 1 always unlocked; 2-4 start locked until purchased.
	setFloorLocked(plotModel, 1, false)
	for floorLevel = 2, Config.MAX_BASE_FLOOR do
		setFloorLocked(plotModel, floorLevel, true)
	end

	local ownerLabel = Instance.new("Part")
	ownerLabel.Name = "OwnerSign"
	ownerLabel.Anchored = true
	ownerLabel.CanCollide = false
	ownerLabel.Transparency = 1
	ownerLabel.Size = Vector3.new(1, 1, 1)
	ownerLabel.CFrame = origin * CFrame.new(0, 12, -35)
	ownerLabel.Parent = plotModel

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "OwnerBillboard"
	billboard.Size = UDim2.new(0, 200, 0, 50)
	billboard.StudsOffset = Vector3.new(0, 0, 0)
	billboard.AlwaysOnTop = true
	billboard.Parent = ownerLabel

	local text = Instance.new("TextLabel")
	text.Name = "OwnerText"
	text.Size = UDim2.new(1, 0, 1, 0)
	text.BackgroundTransparency = 1
	text.TextColor3 = Color3.fromRGB(255, 255, 255)
	text.TextStrokeTransparency = 0
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.Text = "Empty Plot"
	text.Parent = billboard

	plotModel.Parent = plotsFolder
	return plotModel
end

function PlotService.init()
	plotsFolder = Workspace:FindFirstChild("Plots")
	if not plotsFolder then
		plotsFolder = Instance.new("Folder")
		plotsFolder.Name = "Plots"
		plotsFolder.Parent = Workspace
	end
	for i = 1, POOL_SIZE do
		plotModels[i] = buildPlot(i)
	end
end

function PlotService.assignPlot(player)
	for i = 1, POOL_SIZE do
		if not plotIndexToPlayer[i] then
			plotIndexToPlayer[i] = player.UserId
			playerToPlotIndex[player.UserId] = i
			local plotModel = plotModels[i]
			local ownerText = plotModel.OwnerSign.OwnerBillboard.OwnerText
			ownerText.Text = player.Name .. "'s Factory"
			return plotModel, plotModel.PrimaryPart.CFrame
		end
	end
	warn("PlotService: no free plots left for " .. player.Name)
	return nil
end

function PlotService.getPlot(player)
	local index = playerToPlotIndex[player.UserId]
	return index and plotModels[index]
end

-- Clears placed Brainrots and re-locks floors 2-4 WITHOUT touching plot
-- ownership. Used both when a player leaves and on rebirth (where the
-- player keeps the same plot but their base gets wiped).
local function resetPlotContents(plotModel)
	for floorLevel = 2, Config.MAX_BASE_FLOOR do
		setFloorLocked(plotModel, floorLevel, true)
	end
	for _, grid in ipairs(plotModel:GetChildren()) do
		if grid:IsA("Folder") then
			for _, pedestal in ipairs(grid:GetChildren()) do
				pedestal:SetAttribute("Occupied", false)
				local held = pedestal:FindFirstChild("PlacedBrainrot")
				if held then
					held:Destroy()
				end
			end
		end
	end
end
PlotService.resetPlotContents = resetPlotContents

-- Resets the current plot's base (used by RebirthService) while the player
-- keeps ownership of the same plot - no reassignment, no teleporting away.
function PlotService.resetForRebirth(player)
	local plotModel = PlotService.getPlot(player)
	if plotModel then
		resetPlotContents(plotModel)
		PlotService.setRunVisualTier(player, "Small Factory")
	end
end

function PlotService.releasePlot(player)
	local index = playerToPlotIndex[player.UserId]
	if not index then
		return
	end
	local plotModel = plotModels[index]
	resetPlotContents(plotModel)
	plotModel.OwnerSign.OwnerBillboard.OwnerText.Text = "Empty Plot"
	plotIndexToPlayer[index] = nil
	playerToPlotIndex[player.UserId] = nil
end

function PlotService.unlockFloor(player, floorLevel)
	local plotModel = PlotService.getPlot(player)
	if plotModel then
		setFloorLocked(plotModel, floorLevel, false)
	end
end

function PlotService.getSlotPart(player, slotIndex)
	local plotModel = PlotService.getPlot(player)
	if not plotModel then
		return nil
	end
	for _, grid in ipairs(plotModel:GetChildren()) do
		if grid:IsA("Folder") then
			for _, pedestal in ipairs(grid:GetChildren()) do
				if pedestal:GetAttribute("SlotIndex") == slotIndex then
					return pedestal
				end
			end
		end
	end
	return nil
end

function PlotService.getConveyorPoints(player)
	local plotModel = PlotService.getPlot(player)
	if not plotModel then
		return nil, nil
	end
	return plotModel:FindFirstChild("ConveyorSpawnPoint"), plotModel:FindFirstChild("ConveyorEndPoint")
end

local VISUAL_TIER_COLORS = {
	["Small Factory"] = Color3.fromRGB(80, 130, 80),
	["Medium Factory"] = Color3.fromRGB(90, 110, 140),
	["Laboratory"] = Color3.fromRGB(150, 90, 160),
	["Futuristic Factory"] = Color3.fromRGB(180, 190, 200),
	["Cosmic Factory"] = Color3.fromRGB(30, 20, 60),
}

function PlotService.setRunVisualTier(player, tierName)
	local plotModel = PlotService.getPlot(player)
	if not plotModel then
		return
	end
	local color = VISUAL_TIER_COLORS[tierName]
	if color and plotModel.PrimaryPart then
		plotModel.PrimaryPart.Color = color
	end
end

return PlotService

--[[
	UIController.client.lua
	The entire HUD is built here in code (no pre-made Studio GUI assets
	exist in this project). Covers: money/income HUD, the upgrade shop
	(Spawn Speed, Luck, Mutation Chance, Slots, Run/Terrain, Base Floors),
	Rebirth panel, Gamepass shop, and toast notifications.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local NumberFormat = require(ReplicatedStorage.Modules.NumberFormat)
local Config = require(ReplicatedStorage.Modules.Config)
local Net = require(ReplicatedStorage.Remotes.Net)

local player = Players.LocalPlayer

-- Forward-declared so button handlers defined earlier in this file can
-- close over it; assigned its real implementation near the bottom.
local refreshState

local getFullStateFn = Net.getFunction("GetFullState")
local purchaseUpgradeFn = Net.getFunction("PurchaseUpgrade")
local purchaseFloorFn = Net.getFunction("PurchaseBaseFloor")
local purchaseRebirthFn = Net.getFunction("PurchaseRebirth")
local purchaseGamepassFn = Net.getFunction("PurchaseGamepass")

--============================================================
-- ROOT GUI
--============================================================
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "BrainrotFactoryUI"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = player:WaitForChild("PlayerGui")

local function corner(parent, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 8)
	c.Parent = parent
	return c
end

local function stroke(parent, color, thickness)
	local s = Instance.new("UIStroke")
	s.Color = color or Color3.fromRGB(0, 0, 0)
	s.Thickness = thickness or 1.5
	s.Parent = parent
	return s
end

--============================================================
-- HUD (top-left): Money / Income / Rebirth multiplier
--============================================================
local hud = Instance.new("Frame")
hud.Name = "HUD"
hud.Size = UDim2.new(0, 260, 0, 90)
hud.Position = UDim2.new(0, 16, 0, 16)
hud.BackgroundColor3 = Color3.fromRGB(20, 20, 25)
hud.BackgroundTransparency = 0.15
hud.Parent = screenGui
corner(hud, 12)
stroke(hud, Color3.fromRGB(255, 215, 0), 2)

local moneyLabel = Instance.new("TextLabel")
moneyLabel.Name = "MoneyLabel"
moneyLabel.Size = UDim2.new(1, -16, 0, 36)
moneyLabel.Position = UDim2.new(0, 8, 0, 6)
moneyLabel.BackgroundTransparency = 1
moneyLabel.Font = Enum.Font.FredokaOne
moneyLabel.TextColor3 = Color3.fromRGB(120, 255, 120)
moneyLabel.TextScaled = true
moneyLabel.TextXAlignment = Enum.TextXAlignment.Left
moneyLabel.Text = "$0"
moneyLabel.Parent = hud

local incomeLabel = Instance.new("TextLabel")
incomeLabel.Name = "IncomeLabel"
incomeLabel.Size = UDim2.new(1, -16, 0, 22)
incomeLabel.Position = UDim2.new(0, 8, 0, 42)
incomeLabel.BackgroundTransparency = 1
incomeLabel.Font = Enum.Font.GothamMedium
incomeLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
incomeLabel.TextScaled = true
incomeLabel.TextXAlignment = Enum.TextXAlignment.Left
incomeLabel.Text = "$0/s"
incomeLabel.Parent = hud

local rebirthLabel = Instance.new("TextLabel")
rebirthLabel.Name = "RebirthLabel"
rebirthLabel.Size = UDim2.new(1, -16, 0, 20)
rebirthLabel.Position = UDim2.new(0, 8, 0, 64)
rebirthLabel.BackgroundTransparency = 1
rebirthLabel.Font = Enum.Font.GothamMedium
rebirthLabel.TextColor3 = Color3.fromRGB(255, 170, 255)
rebirthLabel.TextScaled = true
rebirthLabel.TextXAlignment = Enum.TextXAlignment.Left
rebirthLabel.Text = "Rebirths: 0 (x1)"
rebirthLabel.Parent = hud

--============================================================
-- TOAST NOTIFICATIONS
--============================================================
local toastHolder = Instance.new("Frame")
toastHolder.Name = "Toasts"
toastHolder.Size = UDim2.new(0, 320, 1, 0)
toastHolder.Position = UDim2.new(0.5, -160, 0, 16)
toastHolder.BackgroundTransparency = 1
toastHolder.Parent = screenGui

local uiListLayout = Instance.new("UIListLayout")
uiListLayout.Padding = UDim.new(0, 6)
uiListLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
uiListLayout.Parent = toastHolder

local NOTIFY_COLORS = {
	info = Color3.fromRGB(60, 120, 220),
	success = Color3.fromRGB(60, 180, 90),
	warning = Color3.fromRGB(220, 140, 40),
}

local function showToast(message, kind)
	local toast = Instance.new("TextLabel")
	toast.Size = UDim2.new(1, 0, 0, 36)
	toast.BackgroundColor3 = NOTIFY_COLORS[kind] or NOTIFY_COLORS.info
	toast.Font = Enum.Font.GothamMedium
	toast.TextColor3 = Color3.fromRGB(255, 255, 255)
	toast.TextScaled = true
	toast.Text = message
	toast.Parent = toastHolder
	corner(toast, 8)

	task.delay(3.5, function()
		local tween = TweenService:Create(toast, TweenInfo.new(0.4), { BackgroundTransparency = 1, TextTransparency = 1 })
		tween:Play()
		tween.Completed:Wait()
		toast:Destroy()
	end)
end

Net.getEvent("Notify").OnClientEvent:Connect(showToast)

--============================================================
-- BOTTOM BUTTON BAR (opens shop / rebirth / gamepass panels)
--============================================================
local buttonBar = Instance.new("Frame")
buttonBar.Name = "ButtonBar"
buttonBar.Size = UDim2.new(0, 420, 0, 50)
buttonBar.Position = UDim2.new(0.5, -210, 1, -66)
buttonBar.BackgroundTransparency = 1
buttonBar.Parent = screenGui

local buttonBarLayout = Instance.new("UIListLayout")
buttonBarLayout.FillDirection = Enum.FillDirection.Horizontal
buttonBarLayout.Padding = UDim.new(0, 10)
buttonBarLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
buttonBarLayout.Parent = buttonBar

local function makeBarButton(name, text, color)
	local button = Instance.new("TextButton")
	button.Name = name
	button.Size = UDim2.new(0, 130, 1, 0)
	button.BackgroundColor3 = color
	button.Font = Enum.Font.FredokaOne
	button.TextColor3 = Color3.fromRGB(255, 255, 255)
	button.TextScaled = true
	button.Text = text
	button.Parent = buttonBar
	corner(button, 10)
	stroke(button, Color3.fromRGB(0, 0, 0), 1.5)
	return button
end

local shopButton = makeBarButton("ShopButton", "Upgrades", Color3.fromRGB(60, 140, 220))
local rebirthButton = makeBarButton("RebirthButton", "Rebirth", Color3.fromRGB(180, 60, 220))
local gamepassButton = makeBarButton("GamepassButton", "Shop (R$)", Color3.fromRGB(220, 180, 40))

--============================================================
-- GENERIC PANEL FRAME
--============================================================
local function makePanel(name, title)
	local panel = Instance.new("Frame")
	panel.Name = name
	panel.Size = UDim2.new(0, 420, 0, 460)
	panel.Position = UDim2.new(0.5, -210, 0.5, -230)
	panel.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
	panel.Visible = false
	panel.Parent = screenGui
	corner(panel, 14)
	stroke(panel, Color3.fromRGB(255, 215, 0), 2)

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Size = UDim2.new(1, -50, 0, 40)
	titleLabel.Position = UDim2.new(0, 12, 0, 8)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Font = Enum.Font.FredokaOne
	titleLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	titleLabel.TextScaled = true
	titleLabel.TextXAlignment = Enum.TextXAlignment.Left
	titleLabel.Text = title
	titleLabel.Parent = panel

	local closeButton = Instance.new("TextButton")
	closeButton.Size = UDim2.new(0, 34, 0, 34)
	closeButton.Position = UDim2.new(1, -42, 0, 8)
	closeButton.BackgroundColor3 = Color3.fromRGB(200, 60, 60)
	closeButton.Font = Enum.Font.FredokaOne
	closeButton.TextColor3 = Color3.fromRGB(255, 255, 255)
	closeButton.TextScaled = true
	closeButton.Text = "X"
	closeButton.Parent = panel
	corner(closeButton, 8)
	closeButton.MouseButton1Click:Connect(function()
		panel.Visible = false
	end)

	local scroller = Instance.new("ScrollingFrame")
	scroller.Name = "Scroller"
	scroller.Size = UDim2.new(1, -16, 1, -60)
	scroller.Position = UDim2.new(0, 8, 0, 52)
	scroller.BackgroundTransparency = 1
	scroller.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroller.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroller.ScrollBarThickness = 6
	scroller.Parent = panel

	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 8)
	listLayout.Parent = scroller

	return panel, scroller
end

local shopPanel, shopScroller = makePanel("ShopPanel", "Factory Upgrades")
local rebirthPanel, rebirthScroller = makePanel("RebirthPanel", "Rebirth")
local gamepassPanel, gamepassScroller = makePanel("GamepassPanel", "Gamepass Shop")

local function togglePanel(panel)
	local wasVisible = panel.Visible
	shopPanel.Visible = false
	rebirthPanel.Visible = false
	gamepassPanel.Visible = false
	panel.Visible = not wasVisible
end

shopButton.MouseButton1Click:Connect(function()
	togglePanel(shopPanel)
end)
rebirthButton.MouseButton1Click:Connect(function()
	togglePanel(rebirthPanel)
end)
gamepassButton.MouseButton1Click:Connect(function()
	togglePanel(gamepassPanel)
end)

--============================================================
-- UPGRADE ROW BUILDER
--============================================================
local UPGRADE_LABELS = {
	spawnSpeed = "Spawn Speed",
	luck = "Luck",
	mutationChance = "Mutation Chance",
	slots = "Slot Boost",
	run = "Run / Terrain",
}

local rowRefs = {} -- [rowKey] = { levelLabel, buyButton, costLabel }

local function makeShopRow(parent, key, label)
	local row = Instance.new("Frame")
	row.Name = key
	row.Size = UDim2.new(1, -8, 0, 64)
	row.BackgroundColor3 = Color3.fromRGB(40, 40, 48)
	row.Parent = parent
	corner(row, 8)

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Size = UDim2.new(0.55, 0, 0.5, 0)
	nameLabel.Position = UDim2.new(0, 10, 0, 4)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	nameLabel.TextScaled = true
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.Text = label
	nameLabel.Parent = row

	local levelLabel = Instance.new("TextLabel")
	levelLabel.Size = UDim2.new(0.55, 0, 0.4, 0)
	levelLabel.Position = UDim2.new(0, 10, 0.5, 0)
	levelLabel.BackgroundTransparency = 1
	levelLabel.Font = Enum.Font.Gotham
	levelLabel.TextColor3 = Color3.fromRGB(180, 180, 180)
	levelLabel.TextScaled = true
	levelLabel.TextXAlignment = Enum.TextXAlignment.Left
	levelLabel.Text = "Level 1"
	levelLabel.Parent = row

	local buyButton = Instance.new("TextButton")
	buyButton.Size = UDim2.new(0.4, -14, 0.8, 0)
	buyButton.Position = UDim2.new(0.6, 0, 0.1, 0)
	buyButton.BackgroundColor3 = Color3.fromRGB(60, 160, 90)
	buyButton.Font = Enum.Font.FredokaOne
	buyButton.TextColor3 = Color3.fromRGB(255, 255, 255)
	buyButton.TextScaled = true
	buyButton.Text = "$50"
	buyButton.Parent = row
	corner(buyButton, 8)

	rowRefs[key] = { levelLabel = levelLabel, buyButton = buyButton }

	buyButton.MouseButton1Click:Connect(function()
		local success, reason = purchaseUpgradeFn:InvokeServer(key)
		if not success then
			showToast(reason or "Purchase failed", "warning")
		end
		refreshState()
	end)

	return row
end

for _, key in ipairs({ "spawnSpeed", "luck", "mutationChance", "slots", "run" }) do
	makeShopRow(shopScroller, key, UPGRADE_LABELS[key])
end

-- Base Floor row (separate purchase endpoint, not a leveled upgrade).
local floorRow = Instance.new("Frame")
floorRow.Name = "BaseFloor"
floorRow.Size = UDim2.new(1, -8, 0, 64)
floorRow.BackgroundColor3 = Color3.fromRGB(40, 40, 48)
floorRow.Parent = shopScroller
corner(floorRow, 8)

local floorNameLabel = Instance.new("TextLabel")
floorNameLabel.Size = UDim2.new(0.55, 0, 0.5, 0)
floorNameLabel.Position = UDim2.new(0, 10, 0, 4)
floorNameLabel.BackgroundTransparency = 1
floorNameLabel.Font = Enum.Font.GothamBold
floorNameLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
floorNameLabel.TextScaled = true
floorNameLabel.TextXAlignment = Enum.TextXAlignment.Left
floorNameLabel.Text = "Base Floor"
floorNameLabel.Parent = floorRow

local floorLevelLabel = Instance.new("TextLabel")
floorLevelLabel.Size = UDim2.new(0.55, 0, 0.4, 0)
floorLevelLabel.Position = UDim2.new(0, 10, 0.5, 0)
floorLevelLabel.BackgroundTransparency = 1
floorLevelLabel.Font = Enum.Font.Gotham
floorLevelLabel.TextColor3 = Color3.fromRGB(180, 180, 180)
floorLevelLabel.TextScaled = true
floorLevelLabel.TextXAlignment = Enum.TextXAlignment.Left
floorLevelLabel.Text = "Floor 1 / 4"
floorLevelLabel.Parent = floorRow

local floorBuyButton = Instance.new("TextButton")
floorBuyButton.Size = UDim2.new(0.4, -14, 0.8, 0)
floorBuyButton.Position = UDim2.new(0.6, 0, 0.1, 0)
floorBuyButton.BackgroundColor3 = Color3.fromRGB(60, 160, 90)
floorBuyButton.Font = Enum.Font.FredokaOne
floorBuyButton.TextColor3 = Color3.fromRGB(255, 255, 255)
floorBuyButton.TextScaled = true
floorBuyButton.Text = "$100K"
floorBuyButton.Parent = floorRow
corner(floorBuyButton, 8)

floorBuyButton.MouseButton1Click:Connect(function()
	local success, reason = purchaseFloorFn:InvokeServer()
	if not success then
		showToast(reason or "Purchase failed", "warning")
	end
	refreshState()
end)

--============================================================
-- REBIRTH PANEL CONTENT
--============================================================
local rebirthInfoLabel = Instance.new("TextLabel")
rebirthInfoLabel.Size = UDim2.new(1, -16, 0, 160)
rebirthInfoLabel.BackgroundTransparency = 1
rebirthInfoLabel.Font = Enum.Font.Gotham
rebirthInfoLabel.TextColor3 = Color3.fromRGB(220, 220, 220)
rebirthInfoLabel.TextWrapped = true
rebirthInfoLabel.TextYAlignment = Enum.TextYAlignment.Top
rebirthInfoLabel.TextScaled = false
rebirthInfoLabel.TextSize = 18
rebirthInfoLabel.Text = "Rebirthing resets your money, upgrades, and base back to the start "
	.. "in exchange for a PERMANENT global income multiplier that stacks forever."
rebirthInfoLabel.Parent = rebirthScroller

local rebirthBuyButton = Instance.new("TextButton")
rebirthBuyButton.Size = UDim2.new(1, -16, 0, 60)
rebirthBuyButton.BackgroundColor3 = Color3.fromRGB(180, 60, 220)
rebirthBuyButton.Font = Enum.Font.FredokaOne
rebirthBuyButton.TextColor3 = Color3.fromRGB(255, 255, 255)
rebirthBuyButton.TextScaled = true
rebirthBuyButton.Text = "Rebirth for $1M -> x2"
rebirthBuyButton.Parent = rebirthScroller
corner(rebirthBuyButton, 10)

rebirthBuyButton.MouseButton1Click:Connect(function()
	local success, reason = purchaseRebirthFn:InvokeServer()
	if not success then
		showToast(reason or "Rebirth failed", "warning")
	end
	refreshState()
end)

--============================================================
-- GAMEPASS PANEL CONTENT
--============================================================
local GAMEPASS_LABELS = {
	VIP = "VIP Factory (+25% money)",
	UltraLuck = "Ultra Luck (+150% rarity)",
	DoubleMoney = "2x Money (double income)",
	AutoCollect = "Auto Collect",
	ExtraFloor = "Extra Floor (+1 floor of slots)",
	ExclusiveBrainrotPack = "Exclusive Brainrot Pack",
}

for passKey, passDef in pairs(Config.Gamepasses) do
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, -8, 0, 60)
	row.BackgroundColor3 = Color3.fromRGB(40, 40, 48)
	row.Parent = gamepassScroller
	corner(row, 8)

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(0.65, 0, 1, 0)
	label.Position = UDim2.new(0, 10, 0, 0)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextScaled = true
	label.TextWrapped = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Text = GAMEPASS_LABELS[passKey] or passKey
	label.Parent = row

	local buyButton = Instance.new("TextButton")
	buyButton.Size = UDim2.new(0.3, -14, 0.8, 0)
	buyButton.Position = UDim2.new(0.7, 0, 0.1, 0)
	buyButton.BackgroundColor3 = Color3.fromRGB(220, 180, 40)
	buyButton.Font = Enum.Font.FredokaOne
	buyButton.TextColor3 = Color3.fromRGB(40, 30, 0)
	buyButton.TextScaled = true
	buyButton.Text = passDef.price .. " R$"
	buyButton.Parent = row
	corner(buyButton, 8)

	buyButton.MouseButton1Click:Connect(function()
		purchaseGamepassFn:InvokeServer(passKey)
	end)
end

--============================================================
-- STATE REFRESH
--============================================================
refreshState = function()
	local state = getFullStateFn:InvokeServer()
	if not state then
		return
	end

	moneyLabel.Text = "$" .. state.moneyFormatted
	incomeLabel.Text = NumberFormat.formatPerSecond(state.incomePerSecond)
	rebirthLabel.Text = string.format("Rebirths: %d (x%s)", state.rebirths, tostring(state.rebirthMultiplier))

	for key, info in pairs(state.upgrades) do
		local refs = rowRefs[key]
		if refs then
			refs.levelLabel.Text = string.format("Level %d / %d", info.level, info.maxLevel)
			if info.nextCostFormatted then
				refs.buyButton.Text = "$" .. info.nextCostFormatted
				refs.buyButton.Active = true
			else
				refs.buyButton.Text = "MAX"
				refs.buyButton.Active = false
			end
		end
	end

	floorLevelLabel.Text = string.format("Floor %d / %d (%d slots)", state.baseFloor, state.maxBaseFloor, state.totalSlots)
	if state.nextFloorCostFormatted then
		floorBuyButton.Text = "$" .. state.nextFloorCostFormatted
		floorBuyButton.Active = true
	else
		floorBuyButton.Text = "MAX"
		floorBuyButton.Active = false
	end

	rebirthBuyButton.Text = string.format(
		"Rebirth for $%s -> x%s",
		state.nextRebirthCostFormatted,
		tostring(state.nextRebirthMultiplier)
	)
end

Net.getEvent("StatsUpdated").OnClientEvent:Connect(function(stats)
	moneyLabel.Text = "$" .. stats.moneyFormatted
	incomeLabel.Text = stats.incomeFormatted
	rebirthLabel.Text = string.format("Rebirths: %d", stats.rebirths)
end)

Net.getEvent("RebirthCompleted").OnClientEvent:Connect(function(newRebirthCount, newMultiplier)
	showToast(string.format("Rebirthed! Now Rebirth %d (x%s money)", newRebirthCount, tostring(newMultiplier)), "success")
	refreshState()
end)

Net.getEvent("BrainrotPlaced").OnClientEvent:Connect(function()
	refreshState()
end)

task.wait(1) -- give the server a moment to load this player's profile
refreshState()

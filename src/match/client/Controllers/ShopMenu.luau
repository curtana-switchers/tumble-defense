--!strict
-- The shop menu, centered on screen, opened from a shop stall's prompt (Components/ShopStall). Top: this build
-- phase's offers (ShopRules.readOffers); clicking one buys it (RequestBuyOffer). Below: the loadout's trap slots
-- (a bought trap goes into the first empty one; with all full, click the slot to replace first), the weapon (a
-- bought one replaces it) and the reroll button (RequestRerollShop; after the gold reroll, a Robux one through
-- RequestRobuxReroll where ShopRules.ATTR.PaidRandom allows it) with the reroll's odds under it. It frees the cursor
-- (CameraController.setMenuOpen) and closes on its Close button, when the build phase ends, the player walks
-- Config.SHOP_RANGE studs from the stall or dies, the loadout menu (B) opens or a defense is picked for placing.
-- The server checks everything again. Listeners (onEvent) hear what happens at the menu, for the stall's shopkeeper.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BuildController = require(script.Parent.BuildController)
local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local CameraController = require(script.Parent.CameraController)
local Config = require(ReplicatedStorage.Shared.Config)
local LoadoutMenu = require(ReplicatedStorage.Shared.LoadoutMenu)
local LoadoutRules = require(ReplicatedStorage.Shared.LoadoutRules)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local ShopRules = require(ReplicatedStorage.Shared.ShopRules)
local Sounds = require(script.Parent.Parent.Sounds)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)

local FONT = Enum.Font.FredokaOne
local WIDTH = 560
local GAP = 6
local IDLE_COLOR = Color3.fromRGB(60, 60, 80)
local DONE_COLOR = Color3.fromRGB(45, 45, 55)
local PANEL_COLOR = Color3.fromRGB(30, 30, 45)
local COIN_COLOR = Color3.fromRGB(255, 220, 90)
local REROLL_COLOR = Color3.fromRGB(90, 110, 170)
local ROBUX_COLOR = Color3.fromRGB(60, 150, 90)
local WARN_COLOR = Color3.fromRGB(255, 140, 110)
-- Seconds the slot hint stays red after a buy that needed a slot picked.
local WARN_TIME = 1.5

local ShopMenu = {}

-- Opened; a buy or reroll sent; a buy or reroll refused for lack of coins.
export type ShopEvent = "Open" | "Buy" | "Reroll" | "Refused"
type Listener = (at: BasePart, event: ShopEvent) -> ()

local gui: ScreenGui? = nil
-- The stall marker the menu was opened at.
local stall: BasePart? = nil
local listeners: { Listener } = {}

local function emit(event: ShopEvent)
	local at = stall
	if at then
		for _, listener in listeners do
			listener(at, event)
		end
	end
end

local function makeLabel(parent: Instance, text: string, y: number, height: number): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromOffset(8, y)
	label.Size = UDim2.new(1, -16, 0, height)
	label.Font = FONT
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.5
	label.Text = text
	label.Parent = parent
	return label
end

-- A button in a row of `count` across the panel, at `column` (1-based).
local function makeButton(parent: Instance, column: number, count: number, y: number, height: number): TextButton
	local width = (WIDTH - 16 - (count - 1) * GAP) / count
	local button = Instance.new("TextButton")
	button.Position = UDim2.fromOffset(8 + (column - 1) * (width + GAP), y)
	button.Size = UDim2.fromOffset(width, height)
	button.Font = FONT
	button.TextScaled = true
	button.TextColor3 = Color3.new(1, 1, 1)
	button.BackgroundColor3 = IDLE_COLOR
	button.Parent = parent
	Instance.new("UICorner").Parent = button
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 6)
	padding.PaddingRight = UDim.new(0, 6)
	padding.PaddingTop = UDim.new(0, 4)
	padding.PaddingBottom = UDim.new(0, 4)
	padding.Parent = button
	return button
end

-- What an offer card says about `id`.
local function describe(id: string): string
	local defense = Config.DEFENSES[id]
	if defense then
		local pool = if defense.starter then "" else " · Shop only"
		return `{defense.displayName}\nTrap · {defense.surface}{pool}\nPlace {defense.cost} · Buy {defense.price}`
	end
	local weapon = Config.WEAPONS[id]
	local pool = if weapon.starter then "" else " · Shop only"
	return `{weapon.displayName}\nWeapon · {weapon.kind}{pool}\nBuy {weapon.price}`
end

-- Calls `listener` with the stall marker and each ShopEvent there; returns a function that stops it.
function ShopMenu.onEvent(listener: Listener): () -> ()
	table.insert(listeners, listener)
	return function()
		local index = table.find(listeners, listener)
		if index then
			table.remove(listeners, index)
		end
	end
end

function ShopMenu.isOpen(): boolean
	return gui ~= nil and gui.Enabled
end

function ShopMenu.close()
	if gui then
		gui.Enabled = false
	end
	stall = nil
	CameraController.setMenuOpen("Shop", false)
end

-- Opens the menu at stall marker `at`, closing the loadout menu.
function ShopMenu.open(at: BasePart)
	if not gui then
		return
	end
	stall = at
	LoadoutMenu.setOpen(false)
	gui.Enabled = true
	CameraController.setMenuOpen("Shop", true)
	emit("Open")
end

-- Builds the menu, closed. Call once, after BuildController.start has begun.
function ShopMenu.start()
	local player = Players.LocalPlayer
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
	local buyOffer = Remotes.get("RequestBuyOffer")
	local reroll = Remotes.get("RequestRerollShop")
	local robuxReroll = Remotes.get("RequestRobuxReroll")

	local screen = Instance.new("ScreenGui")
	screen.Name = "ShopMenu"
	screen.ResetOnSpawn = false
	screen.Enabled = false
	screen.DisplayOrder = 5

	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(WIDTH, 372)
	panel.BackgroundColor3 = PANEL_COLOR
	panel.BackgroundTransparency = 0.15
	panel.Parent = screen
	Instance.new("UICorner").Parent = panel

	makeLabel(panel, "SHOP", 8, 30)
	local coinsLabel = makeLabel(panel, "", 40, 18)
	coinsLabel.TextColor3 = COIN_COLOR
	local slotsLabel = makeLabel(panel, "", 186, 20)
	local weaponLabel = makeLabel(panel, "", 258, 18)
	local oddsLabel = makeLabel(panel, "", 330, 34)
	oddsLabel.TextScaled = false
	oddsLabel.TextSize = 14
	oddsLabel.TextWrapped = true

	local close = Instance.new("TextButton")
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -8, 0, 8)
	close.Size = UDim2.fromOffset(110, 30)
	close.Font = FONT
	close.TextScaled = true
	close.TextColor3 = Color3.new(1, 1, 1)
	close.BackgroundColor3 = Color3.fromRGB(150, 70, 70)
	close.Text = "Close"
	close.Parent = panel
	Instance.new("UICorner").Parent = close
	close.Activated:Connect(ShopMenu.close)

	-- The full slot a bought trap replaces, picked by clicking it while every slot is full.
	local picked: number? = nil
	local warnUntil = 0

	local offerButtons: { TextButton } = {}
	for index = 1, Config.SHOP_OFFERS do
		local button = makeButton(panel, index, Config.SHOP_OFFERS, 66, 110)
		button.Name = `Offer{index}`
		button.Activated:Connect(function()
			local attributes = player:GetAttributes()
			local id = ShopRules.readOffers(attributes)[index]
			local slots = LoadoutRules.readSlots(attributes)
			local slot = ShopRules.emptySlot(slots) or picked
			if id and not slot and not ShopRules.isWeapon(id) then
				warnUntil = os.clock() + WARN_TIME
				Sounds.play("PlaceDenied")
				return
			end
			local weapon = WeaponRules.toWeapon(attributes[WeaponRules.ATTR.Weapon])
			local coins = attributes[BuildRules.ATTR.Coins] :: number? or 0
			local problem = ShopRules.buyProblem(id, slots, weapon, slot or 1, coins)
			if problem then
				Sounds.play("PlaceDenied")
				if problem == "TooPoor" then
					emit("Refused")
				end
				return
			end
			buyOffer:FireServer(index, slot or 1)
			Sounds.play("ShopBuy")
			emit("Buy")
			picked = nil
		end)
		offerButtons[index] = button
	end

	local slotButtons: { TextButton } = {}
	for index = 1, Config.LOADOUT_SLOTS do
		local button = makeButton(panel, index, Config.LOADOUT_SLOTS, 210, 40)
		button.Name = `Slot{index}`
		local stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Color = Color3.new(1, 1, 1)
		stroke.Thickness = 3
		stroke.Parent = button
		button.Activated:Connect(function()
			if not ShopRules.emptySlot(LoadoutRules.readSlots(player:GetAttributes())) then
				picked = if picked == index then nil else index
			end
		end)
		slotButtons[index] = button
	end

	local rerollButton = makeButton(panel, 1, 1, 284, 40)
	rerollButton.Name = "Reroll"
	rerollButton.Activated:Connect(function()
		local rerolls = player:GetAttribute(ShopRules.ATTR.Rerolls) :: number? or 0
		local cost = ShopRules.rerollCost(rerolls)
		local coins = player:GetAttribute(BuildRules.ATTR.Coins) :: number? or 0
		if not cost and player:GetAttribute(ShopRules.ATTR.PaidRandom) == true then
			robuxReroll:FireServer()
			return
		end
		if not cost or coins < cost then
			Sounds.play("PlaceDenied")
			if cost then
				emit("Refused")
			end
			return
		end
		reroll:FireServer()
		emit("Reroll")
	end)

	screen.Parent = player:WaitForChild("PlayerGui")
	gui = screen

	RunService.Heartbeat:Connect(function()
		if not screen.Enabled then
			picked = nil
			return
		end
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local near = stall ~= nil
			and root ~= nil
			and root:IsA("BasePart")
			and (root.Position - stall.Position).Magnitude <= Config.SHOP_RANGE
		local alive = humanoid ~= nil and humanoid.Health > 0
		local building = state:GetAttribute(MatchRules.ATTR.Phase) == "Build"
			and player:GetAttribute(MatchRules.ATTR.InMatch) == true
		if not near or not alive or not building or LoadoutMenu.isOpen() or BuildController.isPlacing() then
			ShopMenu.close()
			return
		end

		local attributes = player:GetAttributes()
		local coins = attributes[BuildRules.ATTR.Coins] :: number? or 0
		local weapon = WeaponRules.toWeapon(attributes[WeaponRules.ATTR.Weapon])
		local slots = LoadoutRules.readSlots(attributes)
		local offers = ShopRules.readOffers(attributes)
		local empty = ShopRules.emptySlot(slots)
		if empty then
			picked = nil
		end
		coinsLabel.Text = `You have {coins} coins`

		for index, button in offerButtons do
			local id = offers[index]
			if not id then
				button.Text = "Sold"
				button.BackgroundColor3 = DONE_COLOR
				button.TextTransparency = 0.5
				continue
			end
			local problem = ShopRules.buyProblem(id, slots, weapon, empty or picked or 1, coins)
			local stats = Config.DEFENSES[id] or Config.WEAPONS[id]
			button.Text = if problem == "Owned" then `{stats.displayName}\nOwned` else describe(id)
			button.BackgroundColor3 = if problem == "Owned" or problem == "TooPoor" then DONE_COLOR else stats.color
			button.TextTransparency = if problem == "Owned" or problem == "TooPoor" then 0.5 else 0
		end

		local warning = os.clock() < warnUntil
		slotsLabel.Text = if empty
			then "YOUR TRAPS · a bought trap goes in the first empty slot"
			elseif picked then `YOUR TRAPS · a bought trap replaces slot {picked}`
			else "YOUR TRAPS · all full: click one to replace"
		slotsLabel.TextColor3 = if warning and not picked then WARN_COLOR else Color3.new(1, 1, 1)
		for index, button in slotButtons do
			local id = slots[index]
			button.Text = if id then `[{index}] {Config.DEFENSES[id].displayName}` else `[{index}] Empty`
			button.BackgroundColor3 = if id then Config.DEFENSES[id].color else IDLE_COLOR
			local stroke = button:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Enabled = index == picked or (index == empty)
			end
		end
		weaponLabel.Text = if weapon
			then `WEAPON · {Config.WEAPONS[weapon].displayName} (a bought weapon replaces it)`
			else "WEAPON · none"

		local cost = ShopRules.rerollCost(attributes[ShopRules.ATTR.Rerolls] :: number? or 0)
		local robux = cost == nil and attributes[ShopRules.ATTR.PaidRandom] == true
		rerollButton.Text = if cost
			then `Reroll offers · {cost}`
			elseif robux then `Reroll offers · R$ {Config.PRODUCTS.ShopReroll.robux}`
			else "No rerolls left this wave"
		local canReroll = robux or (cost ~= nil and coins >= cost)
		rerollButton.BackgroundColor3 = if robux then ROBUX_COLOR elseif canReroll then REROLL_COLOR else DONE_COLOR
		rerollButton.TextTransparency = if canReroll then 0 else 0.5

		-- The odds of what a reroll brings, shown before buying one (required for the Robux reroll).
		local odds = {}
		if cost or robux then
			local current = {}
			for _, id in offers do
				table.insert(current, id)
			end
			for _, entry in ShopRules.rerollOdds(ShopRules.owned(slots, weapon), current, Config.SHOP_OFFERS) do
				if entry.chance > 0 then
					table.insert(odds, `{ShopRules.displayName(entry.id)} {math.floor(entry.chance * 100 + 0.5)}%`)
				end
			end
		end
		oddsLabel.Text = if not (cost or robux)
			then ""
			elseif #odds > 0 then `Reroll odds, each item: {table.concat(odds, " · ")}`
			else "Reroll odds: nothing left to offer"
	end)
end

return ShopMenu

--!strict
-- The shop menu, centered on screen, opened from a shop stall's prompt (Components/ShopStall). Top: this build
-- phase's offers (ShopRules.readOffers); clicking one buys it (RequestBuyOffer). Below: the loadout's trap slots
-- (a bought trap goes into the first empty one; with all full, click the slot to replace first), the weapon (a
-- bought one replaces it) and the reroll button (RequestRerollShop; after the gold reroll, a Robux one through
-- RequestRobuxReroll where ShopRules.ATTR.PaidRandom allows it) with the reroll's odds under it. It frees the cursor
-- (CameraController.setMenuOpen) and closes on its Close button, when the build phase ends, the player walks
-- Config.SHOP_RANGE studs from the stall or dies, the loadout menu (B) opens or a defense is picked for placing.
-- On touch screens it's wider, with fingertip-tall buttons and a round X to close.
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
local Ui = require(ReplicatedStorage.Shared.Ui)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)

local COLOR = Ui.COLOR
local WIDTH = 560
local TOUCH_WIDTH = 640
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

	local screen = Ui.screen("ShopMenu", 5)
	screen.Enabled = false

	local panel = Ui.menu(screen, "Shop", "SHOP")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	Ui.scaled(panel)

	local coinsLabel = Ui.line(panel, "Coins", 40, 18)
	coinsLabel.TextColor3 = COLOR.Coin
	local slotsLabel = Ui.line(panel, "Slots", 186, 20)
	local weaponLabel = Ui.line(panel, "Weapon", 0, 18)
	local oddsLabel = Ui.line(panel, "Odds", 0, 34)
	oddsLabel.TextScaled = false
	oddsLabel.TextSize = 14
	oddsLabel.TextWrapped = true

	local close = Ui.closeButton(panel)
	close.Activated:Connect(ShopMenu.close)

	-- The full slot a bought trap replaces, picked by clicking it while every slot is full.
	local picked: number? = nil
	local warnUntil = 0

	local offerButtons: { TextButton } = {}
	for index = 1, Config.SHOP_OFFERS do
		local button = Ui.button(panel, `Offer{index}`)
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
		local button = Ui.button(panel, `Slot{index}`)
		button.Activated:Connect(function()
			if not ShopRules.emptySlot(LoadoutRules.readSlots(player:GetAttributes())) then
				picked = if picked == index then nil else index
			end
		end)
		slotButtons[index] = button
	end

	local rerollButton = Ui.button(panel, "Reroll")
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

	Ui.onLayout(function(touch)
		local width = if touch then TOUCH_WIDTH else WIDTH
		local height = Ui.tap(40)
		for index, button in offerButtons do
			Ui.placeInRow(button, width, index, Config.SHOP_OFFERS, 66, 110)
		end
		for index, button in slotButtons do
			Ui.placeInRow(button, width, index, Config.LOADOUT_SLOTS, 210, height)
		end
		local weaponY = 210 + height + 8
		weaponLabel.Position = UDim2.fromOffset(Ui.PAD, weaponY)
		Ui.placeInRow(rerollButton, width, 1, 1, weaponY + 26, height)
		local oddsY = weaponY + 26 + height + 6
		oddsLabel.Position = UDim2.fromOffset(Ui.PAD, oddsY)
		panel.Size = UDim2.fromOffset(width, oddsY + 34 + Ui.PAD)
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
				Ui.paint(button, COLOR.Off, false)
				continue
			end
			local problem = ShopRules.buyProblem(id, slots, weapon, empty or picked or 1, coins)
			local stats = Config.DEFENSES[id] or Config.WEAPONS[id]
			button.Text = if problem == "Owned" then `{stats.displayName}\nOwned` else describe(id)
			local usable = problem ~= "Owned" and problem ~= "TooPoor"
			Ui.paint(button, if usable then stats.color else COLOR.Off, usable)
		end

		local warning = os.clock() < warnUntil
		slotsLabel.Text = if empty
			then "YOUR TRAPS · a bought trap goes in the first empty slot"
			elseif picked then `YOUR TRAPS · a bought trap replaces slot {picked}`
			else "YOUR TRAPS · all full: click one to replace"
		slotsLabel.TextColor3 = if warning and not picked then COLOR.Warn else COLOR.Cream
		for index, button in slotButtons do
			local id = slots[index]
			button.Text = `{index} · {if id then Config.DEFENSES[id].displayName else "Empty"}`
			Ui.paint(button, if id then Config.DEFENSES[id].color else nil)
			Ui.highlight(button, index == picked or index == empty)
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
		Ui.paint(rerollButton, if robux then COLOR.Robux elseif canReroll then COLOR.Blue else COLOR.Off, canReroll)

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

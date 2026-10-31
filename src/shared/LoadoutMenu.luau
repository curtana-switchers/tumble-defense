--!strict
-- Client only, used by both places: the loadout menu, centered on screen. Top: the starter weapons; clicking one
-- equips it (RequestEquipWeapon). Below: the starter trap slots (click one to pick it) over a grid of the starter
-- pool; clicking a trap puts it in the picked slot (RequestSetStarterTrap; one already in another starter slot
-- trades places). Highlights follow the server's attributes. The place opens and closes it (`setOpen`) and says
-- what a change costs (`Options.swapCost`); the server checks everything again. On touch screens it's wider,
-- with fingertip-tall buttons and a round X to close.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local BuildRules = require(script.Parent.BuildRules)
local Config = require(script.Parent.Config)
local LoadoutRules = require(script.Parent.LoadoutRules)
local Remotes = require(script.Parent.Remotes)
local Types = require(script.Parent.Types)
local Ui = require(script.Parent.Ui)
local WeaponRules = require(script.Parent.WeaponRules)

export type Options = {
	-- Coins each change costs right now (0 = free).
	swapCost: () -> number,
	-- The line under the title while changes are free.
	freeHint: string,
	-- The key that also closes it, shown on the Close button with a keyboard; nil for none.
	closeKey: string?,
	-- The Close button was clicked.
	onClose: () -> (),
}

local COLOR = Ui.COLOR
local WIDTH = 560
local TOUCH_WIDTH = 640
local TRAP_COLUMNS = 3
local TRAP_HEIGHT = 56

local LoadoutMenu = {}

local gui: ScreenGui? = nil

-- Builds the menu, closed. Call once.
function LoadoutMenu.start(options: Options)
	local player = Players.LocalPlayer
	local equip = Remotes.get("RequestEquipWeapon")
	local setTrap = Remotes.get("RequestSetStarterTrap")

	local screen = Ui.screen("LoadoutMenu", 5)
	screen.Enabled = false

	local trapRows = math.ceil(#LoadoutRules.STARTER_TRAPS / TRAP_COLUMNS)
	local panel = Ui.menu(screen, "Loadout", "LOADOUT")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	Ui.scaled(panel)

	local costLabel = Ui.line(panel, "Cost", 40, 18)
	Ui.line(panel, "WeaponTitle", 66, 20, "WEAPON")
	local trapsTitle = Ui.line(panel, "TrapsTitle", 0, 20, "STARTER TRAPS · pick a slot, then a trap")

	local close = Ui.closeButton(panel, options.closeKey)
	close.Activated:Connect(options.onClose)

	local weaponButtons: { [Types.WeaponId]: TextButton } = {}
	for _, id in LoadoutRules.STARTER_WEAPONS do
		local stats = Config.WEAPONS[id]
		local button = Ui.button(panel, id)
		button.Text = `{stats.displayName}\n{stats.kind}`
		button.Activated:Connect(function()
			equip:FireServer(id)
		end)
		weaponButtons[id] = button
	end

	local picked = 1
	local slotButtons: { TextButton } = {}
	for index = 1, Config.STARTER_TRAPS do
		local button = Ui.button(panel, `Slot{index}`)
		button.Activated:Connect(function()
			picked = index
		end)
		slotButtons[index] = button
	end

	local trapButtons: { [Types.DefenseId]: TextButton } = {}
	for _, id in LoadoutRules.STARTER_TRAPS do
		local button = Ui.button(panel, id)
		button.Activated:Connect(function()
			setTrap:FireServer(picked, id)
		end)
		trapButtons[id] = button
	end

	Ui.onLayout(function(touch)
		local width = if touch then TOUCH_WIDTH else WIDTH
		local weaponHeight, slotHeight, trapHeight = Ui.tap(44), Ui.tap(40), Ui.tap(TRAP_HEIGHT)
		for i, id in LoadoutRules.STARTER_WEAPONS do
			Ui.placeInRow(weaponButtons[id], width, i, #LoadoutRules.STARTER_WEAPONS, 90, weaponHeight)
		end
		local trapsY = 90 + weaponHeight + 12
		trapsTitle.Position = UDim2.fromOffset(Ui.PAD, trapsY)
		local slotY = trapsY + 24
		for index, button in slotButtons do
			Ui.placeInRow(button, width, index, Config.STARTER_TRAPS, slotY, slotHeight)
		end
		local gridY = slotY + slotHeight + 12
		for i, id in LoadoutRules.STARTER_TRAPS do
			local column, row = (i - 1) % TRAP_COLUMNS + 1, (i - 1) // TRAP_COLUMNS
			local y = gridY + row * (trapHeight + Ui.GAP)
			Ui.placeInRow(trapButtons[id], width, column, TRAP_COLUMNS, y, trapHeight)
		end
		panel.Size = UDim2.fromOffset(width, gridY + trapRows * (trapHeight + Ui.GAP) + Ui.PAD)
	end)

	screen.Parent = player:WaitForChild("PlayerGui")
	gui = screen

	RunService.Heartbeat:Connect(function()
		if not screen.Enabled then
			return
		end
		local cost = options.swapCost()
		local coins = player:GetAttribute(BuildRules.ATTR.Coins) :: number? or 0
		local affordable = cost <= coins
		costLabel.Text = if cost == 0 then options.freeHint else `Each swap costs {cost} coins (you have {coins})`
		costLabel.TextColor3 = if cost == 0 then COLOR.Cream else COLOR.Coin

		local weapon = player:GetAttribute(WeaponRules.ATTR.Weapon)
		for id, button in weaponButtons do
			local held = id == weapon
			Ui.paint(button, if held then Config.WEAPONS[id].color else nil, held or affordable)
		end

		local slots = LoadoutRules.readSlots(player:GetAttributes())
		for index, button in slotButtons do
			local id = slots[index]
			button.Text = `{index} · {if id then Config.DEFENSES[id].displayName else "Empty"}`
			Ui.paint(button, if id then Config.DEFENSES[id].color else nil)
			Ui.highlight(button, index == picked)
		end
		for id, button in trapButtons do
			local stats = Config.DEFENSES[id]
			local slot = LoadoutRules.slotOf(slots, id)
			local starter = slot ~= nil and slot <= Config.STARTER_TRAPS
			-- In a slot past the starter ones, so it can't be picked again.
			local taken = slot ~= nil and not starter
			button.Text = if slot
				then `{stats.displayName}\nIn slot {slot}`
				else `{stats.displayName}\n{stats.surface} · {stats.cost}`
			local color = if starter then stats.color elseif taken then COLOR.Off else nil
			Ui.paint(button, color, starter or (affordable and not taken))
		end
	end)
end

function LoadoutMenu.setOpen(open: boolean)
	if gui then
		gui.Enabled = open
	end
end

function LoadoutMenu.isOpen(): boolean
	return gui ~= nil and gui.Enabled
end

return LoadoutMenu

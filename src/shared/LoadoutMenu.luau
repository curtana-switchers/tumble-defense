--!strict
-- Client only, used by both places: the loadout menu, centered on screen. Top: the starter weapons; clicking one
-- equips it (RequestEquipWeapon). Below: the starter trap slots (click one to pick it) over a grid of the starter
-- pool; clicking a trap puts it in the picked slot (RequestSetStarterTrap; one already in another starter slot
-- trades places). Highlights follow the server's attributes. The place opens and closes it (`setOpen`) and says
-- what a change costs (`Options.swapCost`); the server checks everything again.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local BuildRules = require(script.Parent.BuildRules)
local Config = require(script.Parent.Config)
local LoadoutRules = require(script.Parent.LoadoutRules)
local Remotes = require(script.Parent.Remotes)
local Types = require(script.Parent.Types)
local WeaponRules = require(script.Parent.WeaponRules)

export type Options = {
	-- Coins each change costs right now (0 = free).
	swapCost: () -> number,
	-- The line under the title while changes are free.
	freeHint: string,
	closeText: string,
	-- The Close button was clicked.
	onClose: () -> (),
}

local FONT = Enum.Font.FredokaOne
local WIDTH = 560
local GAP = 6
local TRAP_COLUMNS = 3
local IDLE_COLOR = Color3.fromRGB(60, 60, 80)
local TAKEN_COLOR = Color3.fromRGB(45, 45, 55)
local PANEL_COLOR = Color3.fromRGB(30, 30, 45)
local COIN_COLOR = Color3.fromRGB(255, 220, 90)

local LoadoutMenu = {}

local gui: ScreenGui? = nil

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

-- Builds the menu, closed. Call once.
function LoadoutMenu.start(options: Options)
	local player = Players.LocalPlayer
	local equip = Remotes.get("RequestEquipWeapon")
	local setTrap = Remotes.get("RequestSetStarterTrap")

	local screen = Instance.new("ScreenGui")
	screen.Name = "LoadoutMenu"
	screen.ResetOnSpawn = false
	screen.Enabled = false
	screen.DisplayOrder = 5

	local trapRows = math.ceil(#LoadoutRules.STARTER_TRAPS / TRAP_COLUMNS)
	local gridY = 222
	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(WIDTH, gridY + trapRows * (56 + GAP) + 8)
	panel.BackgroundColor3 = PANEL_COLOR
	panel.BackgroundTransparency = 0.15
	panel.Parent = screen
	Instance.new("UICorner").Parent = panel

	makeLabel(panel, "LOADOUT", 8, 30)
	local costLabel = makeLabel(panel, "", 40, 18)
	makeLabel(panel, "WEAPON", 66, 20)
	makeLabel(panel, "STARTER TRAPS · pick a slot, then a trap", 146, 20)

	local close = Instance.new("TextButton")
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -8, 0, 8)
	close.Size = UDim2.fromOffset(110, 30)
	close.Font = FONT
	close.TextScaled = true
	close.TextColor3 = Color3.new(1, 1, 1)
	close.BackgroundColor3 = Color3.fromRGB(150, 70, 70)
	close.Text = options.closeText
	close.Parent = panel
	Instance.new("UICorner").Parent = close
	close.Activated:Connect(options.onClose)

	local weaponButtons: { [Types.WeaponId]: TextButton } = {}
	for i, id in LoadoutRules.STARTER_WEAPONS do
		local stats = Config.WEAPONS[id]
		local button = makeButton(panel, i, #LoadoutRules.STARTER_WEAPONS, 90, 44)
		button.Name = id
		button.Text = `{stats.displayName}\n{stats.kind}`
		button.Activated:Connect(function()
			equip:FireServer(id)
		end)
		weaponButtons[id] = button
	end

	local picked = 1
	local slotButtons: { TextButton } = {}
	for index = 1, Config.STARTER_TRAPS do
		local button = makeButton(panel, index, Config.STARTER_TRAPS, 170, 40)
		button.Name = `Slot{index}`
		local stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Color = Color3.new(1, 1, 1)
		stroke.Thickness = 3
		stroke.Parent = button
		button.Activated:Connect(function()
			picked = index
		end)
		slotButtons[index] = button
	end

	local trapButtons: { [Types.DefenseId]: TextButton } = {}
	for i, id in LoadoutRules.STARTER_TRAPS do
		local column, row = (i - 1) % TRAP_COLUMNS + 1, (i - 1) // TRAP_COLUMNS
		local button = makeButton(panel, column, TRAP_COLUMNS, gridY + row * (56 + GAP), 56)
		button.Name = id
		button.Activated:Connect(function()
			setTrap:FireServer(picked, id)
		end)
		trapButtons[id] = button
	end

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
		costLabel.TextColor3 = if cost == 0 then Color3.new(1, 1, 1) else COIN_COLOR

		local weapon = player:GetAttribute(WeaponRules.ATTR.Weapon)
		for id, button in weaponButtons do
			local held = id == weapon
			button.BackgroundColor3 = if held then Config.WEAPONS[id].color else IDLE_COLOR
			button.TextTransparency = if held or affordable then 0 else 0.5
		end

		local slots = LoadoutRules.readSlots(player:GetAttributes())
		for index, button in slotButtons do
			local id = slots[index]
			button.Text = if id then `[{index}] {Config.DEFENSES[id].displayName}` else `[{index}] Empty`
			button.BackgroundColor3 = if id then Config.DEFENSES[id].color else IDLE_COLOR
			local stroke = button:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Enabled = index == picked
			end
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
			button.BackgroundColor3 = if starter then stats.color elseif taken then TAKEN_COLOR else IDLE_COLOR
			button.TextTransparency = if starter or (affordable and not taken) then 0 else 0.5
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

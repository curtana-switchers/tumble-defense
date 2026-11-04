--!strict
-- Lobby: the unlock viewer (phone-first), a menu of every locked weapon and trap (UnlockRules.LOCKED) in two
-- columns with its Cog price, the ones already unlocked ticked; the header says what unlocking does and the Cogs
-- you have. Tapping a locked one picks it; the button under the list unlocks it (RequestUnlockForm), and a toast
-- says when it joined the starter picks. Reads the player attributes UnlockRules.ATTR.Unlocks and
-- AccountRules.ATTR.Cogs. LobbyHud opens and closes it (`new`).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AccountRules = require(ReplicatedStorage.Shared.AccountRules)
local Config = require(ReplicatedStorage.Shared.Config)
local Icons = require(ReplicatedStorage.Shared.Icons)
local LoadoutBar = require(ReplicatedStorage.Shared.LoadoutBar)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Ui = require(ReplicatedStorage.Shared.Ui)
local UnlockRules = require(ReplicatedStorage.Shared.UnlockRules)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)

local COLOR = Ui.COLOR
local WIDTH = 620
local MAX_HEIGHT = 480
local COLUMNS = 2
local ITEM_HEIGHT = 60
-- The header's two lines, left of the X: the info line, then the Cogs.
local INFO_HEIGHT = 20
local COGS_Y = Ui.PAD + 28

export type Menu = {
	menu: Frame,
	close: TextButton,
	-- Call when it opens: clears the pick and scrolls to the top.
	opened: () -> (),
}

local UnlockMenu = {}

local function nameOf(id: string): string
	local stats = Config.WEAPONS[id] or Config.DEFENSES[id]
	return stats.displayName
end

-- What a form is: a weapon's framework in a word, a trap's family icon (its name when it has none; the form's
-- icon edge shows a trap's surface).
local function kindOf(id: string): (string, Icons.Kind?)
	local weapon = Config.WEAPONS[id]
	if weapon then
		return WeaponRules.framework(weapon).displayName, nil
	end
	local family = Config.DEFENSES[id].family
	local icon: Icons.Kind? = Icons.family(family)
	return if icon then "" else family, icon
end

-- Builds the menu (hidden) in `gui`.
function UnlockMenu.new(gui: ScreenGui): Menu
	local player = Players.LocalPlayer
	local request = Remotes.get("RequestUnlockForm")

	local menu = Ui.menu(gui, "Unlocks", "UNLOCKS")
	menu.Visible = false
	Ui.belowTop(menu)
	Ui.scaled(menu)
	local close = Ui.closeButton(menu)
	local info = Ui.label(menu, "Info", "Unlocked forms join your starter picks for good", "Small")
	info.Position = UDim2.fromOffset(Ui.PAD + 4, Ui.PAD + 4)
	info.Size = UDim2.fromOffset(WIDTH - 2 * Ui.PAD - Ui.TOUCH - 2 * Ui.GAP, INFO_HEIGHT)
	info.TextXAlignment = Enum.TextXAlignment.Left
	local cogs = Icons.tag(menu, "Cogs", "Body")
	cogs.frame.Position = UDim2.fromOffset(Ui.PAD + 4, COGS_Y)
	cogs.label.TextColor3 = COLOR.Brass
	local list = Ui.scroller(menu, "List")
	local unlockButton = Ui.button(menu, "Unlock")

	local function title(name: string, text: string): TextLabel
		local label = Ui.line(list, name, 0, 16, text, "Small")
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextColor3 = COLOR.Brass
		return label
	end
	local weaponTitle = title("WeaponTitle", "WEAPONS")
	local trapTitle = title("TrapTitle", "TRAPS")

	local picked: string? = nil
	local items: { [string]: LoadoutBar.Item } = {}
	local weapons: { string }, traps: { string } = {}, {}
	for _, id in UnlockRules.LOCKED do
		table.insert(if Config.WEAPONS[id] then weapons else traps, id)
	end

	-- The player's unlocks, Cogs and Cog unlocks so far.
	local function state(): ({ string }, number, number)
		local owned = player:GetAttribute(AccountRules.ATTR.Cogs)
		local bought = player:GetAttribute(UnlockRules.ATTR.Bought)
		return UnlockRules.decode(player:GetAttribute(UnlockRules.ATTR.Unlocks)),
			if type(owned) == "number" then owned else 0,
			if type(bought) == "number" then bought else 0
	end

	local function refresh()
		local unlocks, owned, bought = state()
		cogs.set("Cog", `You have {owned}`)
		for id, item in items do
			local price = UnlockRules.price(id, bought)
			if table.find(unlocks, id) then
				item.set(id, "Unlocked ✓", nil, true, false)
			else
				local kind: string, kindIcon: Icons.Kind? = kindOf(id)
				item.set(id, kind, tostring(price), owned >= price, picked == id, "Cog", kindIcon)
			end
		end
		local problem = if picked then UnlockRules.problem(picked, unlocks, owned, bought) else nil
		if picked and problem ~= "Owned" then
			local price = UnlockRules.price(picked, bought)
			unlockButton.Text = if problem == "TooPoor"
				then `Need {price - owned} more Cogs for {nameOf(picked)}`
				else `Unlock {nameOf(picked)} · {price} Cogs`
			Ui.paint(unlockButton, if problem then COLOR.Off else COLOR.Good, problem == nil)
		else
			picked = nil
			unlockButton.Text = "Tap a locked form to pick it"
			Ui.paint(unlockButton, COLOR.Off, false)
		end
	end

	for _, id in UnlockRules.LOCKED do
		local item = LoadoutBar.item(list, id)
		item.button.Activated:Connect(function()
			local unlocks = state()
			if table.find(unlocks, id) then
				Ui.toast(`{nameOf(id)} is unlocked · pick it at the loadout stall`)
				return
			end
			picked = if picked == id then nil else id
			refresh()
		end)
		items[id] = item
	end

	unlockButton.Activated:Connect(function()
		local id = picked
		if not id then
			return
		end
		local unlocks, owned, bought = state()
		local problem = UnlockRules.problem(id, unlocks, owned, bought)
		if problem == "TooPoor" then
			Ui.toast(`Not enough Cogs · need {UnlockRules.price(id, bought)}`)
		elseif problem == nil then
			request:FireServer(id)
		end
	end)

	local known = state()
	player:GetAttributeChangedSignal(UnlockRules.ATTR.Unlocks):Connect(function()
		local unlocks = state()
		for _, id in unlocks do
			if not table.find(known, id) then
				Ui.toast(`{nameOf(id)} is yours! Pick it at the loadout stall`)
			end
		end
		known = unlocks
		refresh()
	end)
	player:GetAttributeChangedSignal(AccountRules.ATTR.Cogs):Connect(refresh)
	player:GetAttributeChangedSignal(UnlockRules.ATTR.Bought):Connect(refresh)

	local y = 0
	for _, section in { { label = weaponTitle, ids = weapons }, { label = trapTitle, ids = traps } } do
		section.label.Position = UDim2.fromOffset(Ui.PAD, y)
		y += 18
		for i, id in section.ids do
			local column, row = (i - 1) % COLUMNS + 1, (i - 1) // COLUMNS
			Ui.placeInRow(items[id].button, WIDTH, column, COLUMNS, y + row * (ITEM_HEIGHT + Ui.GAP), ITEM_HEIGHT)
		end
		y += math.ceil(#section.ids / COLUMNS) * (ITEM_HEIGHT + Ui.GAP) + 8
	end
	list.Position = UDim2.fromOffset(0, Ui.HEADER)
	list.CanvasSize = UDim2.fromOffset(0, y)

	local function fit()
		local height = math.min(MAX_HEIGHT, Ui.fitHeight())
		menu.Size = UDim2.fromOffset(WIDTH, height)
		local buttonY = height - Ui.PAD - Ui.TOUCH
		list.Size = UDim2.fromOffset(WIDTH, buttonY - Ui.GAP - Ui.HEADER)
		unlockButton.Position = UDim2.fromOffset(Ui.PAD, buttonY)
		unlockButton.Size = UDim2.fromOffset(WIDTH - 2 * Ui.PAD, Ui.TOUCH)
	end
	fit()
	Ui.onScale(fit)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	refresh()

	return {
		menu = menu,
		close = close,
		opened = function()
			picked = nil
			list.CanvasPosition = Vector2.zero
			fit()
			refresh()
		end,
	}
end

return UnlockMenu

--!strict
-- Lobby: the unlock viewer (phone-first), a grid of every locked weapon and trap (UnlockRules.LOCKED) as square
-- pictures (FormTile) over their names, weapons then traps, each with its Cog price in a corner (faded while you
-- can't afford it), the ones already unlocked ticked; the header says what unlocking does and the Cogs you have.
-- Tapping a locked one picks it (`pick` too: the loadout menu's locked forms); the button under the grid unlocks it
-- (RequestUnlockForm), and a toast says when it joined your picks. Reads the player attributes
-- UnlockRules.ATTR.Unlocks and AccountRules.ATTR.Cogs. LobbyHud opens and closes it (`new`).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AccountRules = require(ReplicatedStorage.Shared.AccountRules)
local Config = require(ReplicatedStorage.Shared.Config)
local FormTile = require(ReplicatedStorage.Shared.FormTile)
local Icons = require(ReplicatedStorage.Shared.Icons)
local LoadoutBar = require(ReplicatedStorage.Shared.LoadoutBar)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local Ui = require(ReplicatedStorage.Shared.Ui)
local UnlockRules = require(ReplicatedStorage.Shared.UnlockRules)

local COLOR = Ui.COLOR
local WIDTH = 620
local MAX_HEIGHT = Ui.MENU_HEIGHT
-- A tile's picture at most and at least (as many columns as fit), the name line under it, room for its badges.
local TILE_MAX = 76
local TILE_MIN = 60
local NAME_HEIGHT = 18
local INSET = 4
-- The header's two lines, left of the X: the info line, then the Cogs.
local INFO_HEIGHT = 20
local COGS_Y = Ui.PAD + 28

export type Menu = {
	menu: Frame,
	close: TextButton,
	-- Call when it opens: clears the pick and scrolls to the top.
	opened: () -> (),
	-- Picks form `id` and scrolls it into view (call after opening).
	pick: (id: string) -> (),
}

local UnlockMenu = {}

local function nameOf(id: string): string
	local stats = Config.WEAPONS[id] or Config.DEFENSES[id]
	return stats.displayName
end

-- What a form is: a weapon's framework in a word, a trap's family icon (its name when it has none; the form's
-- icon edge shows a trap's surface).
-- Builds the menu (hidden) in `gui`.
function UnlockMenu.new(gui: ScreenGui): Menu
	local player = Players.LocalPlayer
	local request = Remotes.get("RequestUnlockForm")

	local menu = Ui.menu(gui, "Unlocks", "UNLOCKS")
	menu.Visible = false
	Ui.belowTop(menu)
	Ui.scaled(menu)
	local close = Ui.closeButton(menu)
	local info = Ui.label(menu, "Info", "Unlocked forms join your loadout picks for good", "Small")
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
	local items: { [string]: { tile: FormTile.Tile, name: TextLabel } } = {}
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
			local price = UnlockRules.price(id, bought, unlocks)
			if table.find(unlocks, id) then
				item.tile.set(id, { mark = "✓" })
				item.name.TextTransparency = 0
			else
				local affordable = owned >= price
				item.tile.set(id, {
					price = { icon = "Cog", text = tostring(price) },
					mark = if UnlockRules.isFirstBuy(id, unlocks) then UnlockRules.TAG else nil,
					faded = not affordable and picked ~= id,
					rimmed = picked == id,
				})
				item.name.TextTransparency = if affordable or picked == id then 0 else 0.45
			end
			item.name.TextColor3 = if picked == id then COLOR.Coin else COLOR.Cream
		end
		local problem = if picked then UnlockRules.problem(picked, unlocks, owned, bought) else nil
		if picked and problem ~= "Owned" then
			local price = UnlockRules.price(picked, bought, unlocks)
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
		local tile = FormTile.new(list, id)
		local name = LoadoutBar.caption(list, `{id}Name`)
		name.Text = nameOf(id)
		local item = { tile = tile, name = name }
		tile.button.Activated:Connect(function()
			local unlocks = state()
			if table.find(unlocks, id) then
				Ui.toast(`{nameOf(id)} is unlocked · pick it in your loadout`)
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
			Ui.toast(`Not enough Cogs · need {UnlockRules.price(id, bought, unlocks)}`)
		elseif problem == nil then
			request:FireServer(id)
		end
	end)

	local known = state()
	player:GetAttributeChangedSignal(UnlockRules.ATTR.Unlocks):Connect(function()
		local unlocks = state()
		for _, id in unlocks do
			if not table.find(known, id) then
				Ui.toast(`{nameOf(id)} is yours! Pick it in your loadout`, COLOR.Good)
				Sounds.play("Unlock")
			end
		end
		known = unlocks
		refresh()
	end)
	player:GetAttributeChangedSignal(AccountRules.ATTR.Cogs):Connect(refresh)
	player:GetAttributeChangedSignal(UnlockRules.ATTR.Bought):Connect(refresh)

	-- Each tile's top in the grid, for `pick`.
	local tops: { [string]: number } = {}
	local laidWidth = 0
	local function layoutGrid()
		laidWidth = WIDTH
		local inner = WIDTH - 2 * Ui.PAD
		local columns = math.max(1, math.floor((inner + Ui.GAP) / (TILE_MIN + 2 * INSET + Ui.GAP)))
		local each = (inner - (columns - 1) * Ui.GAP) / columns
		local tileSize = math.floor(math.min(TILE_MAX, each - 2 * INSET))
		local row = INSET + tileSize + 2 + NAME_HEIGHT + Ui.GAP
		local y = 0
		for _, section in { { label = weaponTitle, ids = weapons }, { label = trapTitle, ids = traps } } do
			section.label.Position = UDim2.fromOffset(Ui.PAD, y)
			y += 18 + INSET
			for i, id in section.ids do
				local column, at = (i - 1) % columns, (i - 1) // columns
				local middle = Ui.PAD + column * (each + Ui.GAP) + each / 2
				local top = y + at * row
				local item = items[id]
				item.tile.button.AnchorPoint = Vector2.new(0.5, 0)
				item.tile.button.Position = UDim2.fromOffset(middle, top)
				item.tile.button.Size = UDim2.fromOffset(tileSize, tileSize)
				item.name.AnchorPoint = Vector2.new(0.5, 0)
				item.name.Position = UDim2.fromOffset(middle, top + tileSize + 2)
				item.name.Size = UDim2.fromOffset(each, NAME_HEIGHT)
				tops[id] = top
			end
			y += math.ceil(#section.ids / columns) * row + 8
		end
		list.CanvasSize = UDim2.fromOffset(0, y)
	end
	layoutGrid()
	list.Position = UDim2.fromOffset(0, Ui.HEADER)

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
		pick = function(id: string)
			if not items[id] then
				return
			end
			picked = id
			refresh()
			if laidWidth > 0 and list.AbsoluteWindowSize.Y > 0 then
				local scale = list.AbsoluteWindowSize.Y / list.Size.Y.Offset
				list.CanvasPosition = Vector2.new(0, math.max(0, (tops[id] or 0) - 20) * scale)
			end
		end,
	}
end

return UnlockMenu

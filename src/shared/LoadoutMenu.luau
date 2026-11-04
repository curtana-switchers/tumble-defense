--!strict
-- Client only, used by both places: the loadout menu, centered on screen. The starter weapons, then the starter
-- traps (the player's starter pool: starter forms plus their unlocks, UnlockRules.ATTR.Unlocks, laid out again when
-- it changes), over the loadout bar (LoadoutBar). Tapping a weapon equips it (RequestEquipWeapon); tapping a trap puts
-- it in the first empty starter slot (RequestSetStarterTrap), and with none empty the starter slots wiggle until
-- one is tapped to replace. Tapping a starter slot first picks where the next trap goes (one already in another
-- starter slot trades places). Each item flies into its slot and shows its form level (LevelRules) once past 0. Refusals show a toast (Ui.toast) with the reason.
-- The place opens and closes it (`setOpen`) and says what a change costs (`Options.swapCost`); the server checks
-- everything again. On touch screens it's wider, with fingertip-tall buttons and a round X to close. In the Studio
-- sandbox (`Options.sandbox`) it's wider still and offers every weapon and trap for every slot (LoadoutRules.pool).
-- On a screen too short for it (a phone) the weapon and trap lists scroll between the cost line and the bar
-- (Ui.legacyFitHeight), with a scroll bar and a "more" hint; the first time it opens like that the list nudges down and
-- back, and tapping a starter slot scrolls the traps into view.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local BuildRules = require(script.Parent.BuildRules)
local Config = require(script.Parent.Config)
local LoadoutBar = require(script.Parent.LoadoutBar)
local LevelRules = require(script.Parent.LevelRules)
local LoadoutRules = require(script.Parent.LoadoutRules)
local Remotes = require(script.Parent.Remotes)
local Types = require(script.Parent.Types)
local Ui = require(script.Parent.Ui)
local UnlockRules = require(script.Parent.UnlockRules)
local WeaponRules = require(script.Parent.WeaponRules)

export type Options = {
	-- Coins each change costs right now (0 = free).
	swapCost: () -> number,
	-- The line under the title while changes are free.
	freeHint: string,
	-- The Studio sandbox (MatchRules.ATTR.Sandbox): every weapon and trap, every slot.
	sandbox: boolean?,
	-- The key that also closes it, shown on the Close button with a keyboard; nil for none.
	closeKey: string?,
	-- The Close button was clicked.
	onClose: () -> (),
	-- A tap was refused (a toast says why), for a sound.
	onDenied: (() -> ())?,
	-- A change was refused for coins.
	onTooPoor: (() -> ())?,
}

local COLOR = Ui.COLOR
-- Wide enough for the longest item name on one line.
local WIDTH = 620
local TOUCH_WIDTH = 680
local COLUMNS = 3
-- The sandbox's wider panel and item grid.
local SANDBOX_WIDTH = 840
local SANDBOX_TOUCH_WIDTH = 880
local SANDBOX_COLUMNS = 4
local ITEM_HEIGHT = 58
-- The shortest the scrolling list gets, in item rows, and how far the first-open nudge scrolls it.
local MIN_LIST_ROWS = 1.5
local NUDGE = 60
local NUDGE_TWEEN = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut, 0, true, 0.3)
local SCROLL_TWEEN = TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
-- Room kept below the list before the bar.
local LIST_GAP = 4
local MORE_HEIGHT = 22

local LoadoutMenu = {}

local gui: ScreenGui? = nil
-- Called when the menu opens (`setOpen`).
local onOpened: (() -> ())? = nil

-- Builds the menu, closed. Call once.
function LoadoutMenu.start(options: Options)
	local player = Players.LocalPlayer
	local equip = Remotes.get("RequestEquipWeapon")
	local setTrap = Remotes.get("RequestSetStarterTrap")

	local screen = Ui.screen("LoadoutMenu", 5)
	screen.Enabled = false

	local function unlocks(): { string }
		return UnlockRules.decode(player:GetAttribute(UnlockRules.ATTR.Unlocks))
	end
	-- The pool shown (laid out by `layout`); an item for every form is made up front.
	local weapons, traps, limit = LoadoutRules.pool(options.sandbox, unlocks())
	local columns = if options.sandbox then SANDBOX_COLUMNS else COLUMNS
	local panel = Ui.menu(screen, "Loadout", "LOADOUT")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	Ui.legacyScaled(panel)

	local costLabel = Ui.line(panel, "Cost", 40, 18)
	-- The weapon and trap lists, scrolling on short screens.
	local list = Ui.scroller(panel, "List")
	local more = Ui.label(panel, "More", "▼ scroll for more ▼", "Small")
	more.TextColor3 = COLOR.Brass
	more.ZIndex = 5
	local weaponTitle = Ui.line(list, "WeaponTitle", 0, 16, "WEAPON", "Small")
	local trapsTitle = Ui.line(
		list,
		"TrapsTitle",
		0,
		16,
		if options.sandbox then "ALL TRAPS · Studio sandbox, any slot" else `STARTER TRAPS · for slots 1-{limit}`,
		"Small"
	)
	for _, title in { weaponTitle, trapsTitle } do
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.TextColor3 = COLOR.Brass
	end

	local close = Ui.closeButton(panel, options.closeKey)
	close.Activated:Connect(options.onClose)

	-- A trap waiting for a starter slot to be tapped (all were full), and a starter slot tapped first.
	local pending: Types.DefenseId? = nil
	local picked: number? = nil

	local function deny(text: string)
		Ui.toast(text)
		if options.onDenied then
			options.onDenied()
		end
	end
	local function coins(): number
		return player:GetAttribute(BuildRules.ATTR.Coins) :: number? or 0
	end
	local function tooPoor(cost: number): boolean
		if cost > coins() then
			deny(`Not enough coins · need {cost}`)
			if options.onTooPoor then
				options.onTooPoor()
			end
			return true
		end
		return false
	end

	local trapItems: { [Types.DefenseId]: LoadoutBar.Item } = {}
	local bar: LoadoutBar.Bar
	-- The layout (`fit`): panel width, where the list starts, its content height, how much of it shows and the
	-- bar's height.
	local shape = { width = WIDTH, top = 0, content = 0, rows = 0, visible = -1, bar = 0 }
	local nudged = false

	-- How far the list can scroll and where it is, in panel pixels (CanvasPosition is in screen pixels).
	local function screenScale(): number
		return if shape.visible > 0 then list.AbsoluteWindowSize.Y / shape.visible else 1
	end
	local function scrollTo(y: number, tween: TweenInfo)
		local target = math.clamp(y, 0, math.max(0, shape.content - shape.visible)) * screenScale()
		TweenService:Create(list, tween, { CanvasPosition = Vector2.new(0, target) }):Play()
	end

	-- Scrolls the list so the trap list starts at its top, if it isn't in view.
	local function showTraps()
		local top = trapsTitle.Position.Y.Offset
		local at = list.CanvasPosition.Y / screenScale()
		if top < at or top > at + shape.visible - shape.rows then
			scrollTo(top, SCROLL_TWEEN)
		end
	end

	-- Puts trap `id` in starter slot `index`, flying in from `from`.
	local function put(index: number, id: Types.DefenseId, from: GuiObject)
		pending, picked = nil, nil
		local new, changed = LoadoutRules.setStarterTrap(
			LoadoutRules.readSlots(player:GetAttributes()),
			index,
			id,
			options.sandbox,
			unlocks()
		)
		if not new or (changed and tooPoor(options.swapCost())) then
			return
		end
		setTrap:FireServer(index, id)
		bar.fly(from, id, index)
	end

	bar = LoadoutBar.new(panel, function(slot)
		if slot == LoadoutBar.WEAPON then
			deny("Tap a weapon above to swap it")
		elseif slot > limit then
			deny(`Slots {Config.STARTER_TRAPS + 1}-{Config.LOADOUT_SLOTS} fill at the shop`)
		elseif pending then
			put(slot, pending, trapItems[pending].button)
		else
			picked = if picked == slot then nil else slot
			if picked then
				showTraps()
			end
		end
	end)

	local weaponItems: { [Types.WeaponId]: LoadoutBar.Item } = {}
	for _, id in LoadoutRules.SANDBOX_WEAPONS do
		local item = LoadoutBar.item(list, id)
		item.button.Activated:Connect(function()
			pending, picked = nil, nil
			if player:GetAttribute(WeaponRules.ATTR.Weapon) == id then
				deny("Already your weapon")
			elseif not tooPoor(options.swapCost()) then
				equip:FireServer(id)
				bar.fly(item.button, id, LoadoutBar.WEAPON)
			end
		end)
		weaponItems[id] = item
	end

	for _, id in LoadoutRules.SANDBOX_TRAPS do
		local item = LoadoutBar.item(list, id)
		item.button.Activated:Connect(function()
			local slots = LoadoutRules.readSlots(player:GetAttributes())
			local slot = LoadoutRules.slotOf(slots, id)
			local name = Config.DEFENSES[id].displayName
			if slot and slot > limit then
				pending, picked = nil, nil
				deny(`{name} is in shop slot {slot}`)
			elseif picked then
				put(picked, id, item.button)
			elseif pending == id then
				pending = nil
			elseif slot then
				deny(`{name} is in slot {slot} · tap a slot first to move it`)
			elseif not tooPoor(options.swapCost()) then
				local empty = nil
				for index = 1, limit do
					if not slots[index] then
						empty = index
						break
					end
				end
				if empty then
					put(empty, id, item.button)
				else
					pending = id
				end
			end
		end)
		trapItems[id] = item
	end

	-- Shows as much of the list as the screen has room for (Ui.legacyFitHeight), the bar under it.
	local function fit()
		local barHeight = shape.bar
		local room = Ui.legacyFitHeight() - shape.top - LIST_GAP - barHeight - Ui.PAD
		local visible = math.min(shape.content, math.max(math.floor(shape.rows * MIN_LIST_ROWS), room))
		if visible == shape.visible then
			return
		end
		shape.visible = visible
		list.Position = UDim2.fromOffset(0, shape.top)
		list.Size = UDim2.fromOffset(shape.width, visible)
		list.CanvasSize = UDim2.fromOffset(0, shape.content)
		more.Position = UDim2.fromOffset(Ui.PAD, shape.top + visible - MORE_HEIGHT)
		more.Size = UDim2.fromOffset(shape.width - 2 * Ui.PAD, MORE_HEIGHT)
		local y = shape.top + visible + LIST_GAP
		bar.layout(shape.width, y)
		panel.Size = UDim2.fromOffset(shape.width, y + barHeight + Ui.PAD)
	end

	local lastTouch = false
	local function layout(touch: boolean)
		lastTouch = touch
		weapons, traps = LoadoutRules.pool(options.sandbox, unlocks())
		local trapRows = math.ceil(#traps / columns)
		-- Weapons in the traps' columns, so every name fits.
		local weaponColumns = math.min(#weapons, columns)
		local weaponRows = math.ceil(#weapons / weaponColumns)
		for id, item in weaponItems do
			item.button.Visible = table.find(weapons, id) ~= nil
		end
		for id, item in trapItems do
			item.button.Visible = table.find(traps, id) ~= nil
		end
		local width = if options.sandbox
			then (if touch then SANDBOX_TOUCH_WIDTH else SANDBOX_WIDTH)
			elseif touch then TOUCH_WIDTH
			else WIDTH
		local height = Ui.tap(ITEM_HEIGHT)
		-- The round X sits over the corner on touch screens, so the lines start higher.
		local y = if touch then 30 else 40
		costLabel.Position = UDim2.fromOffset(Ui.PAD, y)
		shape.width, shape.top, shape.rows = width, y + 22, height + Ui.GAP
		y = 0
		weaponTitle.Position = UDim2.fromOffset(Ui.PAD, y)
		y += 18
		for i, id in weapons do
			local column, row = (i - 1) % weaponColumns + 1, (i - 1) // weaponColumns
			Ui.placeInRow(weaponItems[id].button, width, column, weaponColumns, y + row * (height + Ui.GAP), height)
		end
		y += weaponRows * (height + Ui.GAP) - Ui.GAP + 8
		trapsTitle.Position = UDim2.fromOffset(Ui.PAD, y)
		y += 18
		for i, id in traps do
			local column, row = (i - 1) % columns + 1, (i - 1) // columns
			Ui.placeInRow(trapItems[id].button, width, column, columns, y + row * (height + Ui.GAP), height)
		end
		shape.content = y + trapRows * (height + Ui.GAP) - Ui.GAP
		-- Measured here, where `fit` places it next.
		shape.bar = bar.layout(width, 0)
		shape.visible = -1
		fit()
	end
	Ui.onLayout(layout)
	player:GetAttributeChangedSignal(UnlockRules.ATTR.Unlocks):Connect(function()
		layout(lastTouch)
	end)

	onOpened = function()
		list.CanvasPosition = Vector2.zero
		fit()
		if not nudged and shape.content > shape.visible then
			nudged = true
			scrollTo(NUDGE, NUDGE_TWEEN)
		end
	end

	screen.Parent = player:WaitForChild("PlayerGui")
	gui = screen

	RunService.Heartbeat:Connect(function()
		if not screen.Enabled then
			pending, picked = nil, nil
			return
		end
		fit()
		more.Visible = list.CanvasPosition.Y < list.AbsoluteCanvasSize.Y - list.AbsoluteWindowSize.Y - 2
		local cost = options.swapCost()
		local have = coins()
		local affordable = cost <= have
		costLabel.Text = if cost == 0 then options.freeHint else `Each swap costs {cost} coins (you have {have})`
		costLabel.TextColor3 = if cost == 0 then COLOR.Cream else COLOR.Coin

		local attributes = player:GetAttributes()
		local levels = LevelRules.decode(attributes[LevelRules.ATTR.Levels])
		-- "Lv 3 · " before a levelled form's line.
		local function lv(id: string): string
			return if levels[id] then `Lv {levels[id]} · ` else ""
		end
		local weapon = WeaponRules.toWeapon(attributes[WeaponRules.ATTR.Weapon])
		for id, item in weaponItems do
			local held = id == weapon
			item.set(
				id,
				lv(id) .. if held then "Your weapon" else WeaponRules.framework(Config.WEAPONS[id]).displayName,
				nil,
				held or affordable,
				held
			)
		end

		local slots = LoadoutRules.readSlots(attributes)
		for id, item in trapItems do
			local stats = Config.DEFENSES[id]
			local slot = LoadoutRules.slotOf(slots, id)
			local starter = slot ~= nil and slot <= limit
			-- In a slot past the starter ones, so it can't be picked again.
			local taken = slot ~= nil and not starter
			local sub = lv(id)
				.. if slot then `In slot {slot}` else `{stats.family} · {table.concat(stats.surfaces, "/")}`
			item.set(id, sub, nil, starter or (affordable and not taken), starter or pending == id)
		end

		local wiggle: { [number]: boolean } = {}
		local locked: { [number]: boolean } = {}
		for index = 1, Config.LOADOUT_SLOTS do
			wiggle[index] = pending ~= nil and index <= limit
			locked[index] = index > limit
		end
		local range = `1-{limit}`
		bar.update({
			weapon = weapon,
			slots = slots,
			status = if pending
				then `Pick a slot ({range}) for {Config.DEFENSES[pending].displayName}`
				elseif picked then `Now tap a trap for slot {picked}`
				else "Tap an item to add it · tap a slot first to choose where",
			warn = pending ~= nil,
			starterNote = if cost == 0 then "starter · free picks" else `starter · swap {cost}`,
			shopNote = if options.sandbox then "sandbox · free picks" else "filled at the shop",
			wiggle = wiggle,
			picked = picked,
			locked = locked,
		})
	end)
end

function LoadoutMenu.setOpen(open: boolean)
	if gui then
		local opening = open and not gui.Enabled
		gui.Enabled = open
		if opening and onOpened then
			onOpened()
		end
	end
end

function LoadoutMenu.isOpen(): boolean
	return gui ~= nil and gui.Enabled
end

return LoadoutMenu

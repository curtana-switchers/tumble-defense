--!strict
-- Client only, used by both places: the weapon and starter trap lists that swap a loadout (phone-first), shown by
-- the lobby's Loadout menu (LoadoutMenu) and the shop's Loadout tab (match ShopMenu), over their loadout bar
-- (LoadoutBar). The starter weapons, then the starter traps (the player's starter pool: starter forms plus their
-- unlocks, UnlockRules.ATTR.Unlocks, laid out again when it changes) in a list that scrolls, with a "more" hint
-- while there is more below; the first time it opens with more below it nudges down and back. Tapping a weapon
-- equips it (RequestEquipWeapon); tapping a trap puts it in the first empty starter slot (RequestSetStarterTrap),
-- and with none empty the starter slots wiggle until one is tapped to replace. Tapping a starter slot first picks
-- where the next trap goes (one already in another starter slot trades places) and scrolls the traps into view.
-- Each item flies into its slot and shows its form level (LevelRules) once past 0. Refusals show a toast
-- (Ui.toast) with the reason. In the Studio sandbox (`Options.sandbox`) it offers every weapon and trap for every
-- slot (LoadoutRules.pool). Slots the account level hasn't opened (LoadoutRules.openSlots) show locked. The server
-- checks everything again.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local BuildRules = require(script.Parent.BuildRules)
local Config = require(script.Parent.Config)
local Icons = require(script.Parent.Icons)
local LevelRules = require(script.Parent.LevelRules)
local LoadoutBar = require(script.Parent.LoadoutBar)
local LoadoutRules = require(script.Parent.LoadoutRules)
local Remotes = require(script.Parent.Remotes)
local Types = require(script.Parent.Types)
local Ui = require(script.Parent.Ui)
local UnlockRules = require(script.Parent.UnlockRules)
local WeaponRules = require(script.Parent.WeaponRules)

export type Options = {
	-- Coins each change costs right now (0 = free).
	swapCost: () -> number,
	-- The Studio sandbox (MatchRules.ATTR.Sandbox): every weapon and trap, every slot.
	sandbox: boolean?,
	-- A tap was refused (a toast says why), for a sound.
	onDenied: (() -> ())?,
	-- A change was refused for coins.
	onTooPoor: (() -> ())?,
}

export type Swap = {
	-- Places the lists at `x`, `y` in the owner, `width` by `height` panel pixels.
	place: (x: number, y: number, width: number, height: number) -> (),
	-- Hears a tap on trap slot `slot`.
	onSlot: (slot: number) -> (),
	-- Paints the items for this frame; returns the bar's state.
	update: () -> LoadoutBar.State,
	-- Forgets a pick or a trap waiting for a slot and hides the "more" hint (the lists were put away).
	reset: () -> (),
	-- The lists were just shown: back to the top, the first time with a nudge if there is more below.
	opened: () -> (),
}

local COLOR = Ui.COLOR
-- An item's height and the narrowest it gets (as many columns as fit).
local ITEM_HEIGHT = 58
local ITEM_MIN_WIDTH = 220
local TITLE_HEIGHT = 20
local MORE_HEIGHT = 20
local NUDGE = 60
local NUDGE_TWEEN = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut, 0, true, 0.3)
local SCROLL_TWEEN = TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local LoadoutSwap = {}

-- The lists inside `owner` (a scaled menu), flying picks into `bar`.
function LoadoutSwap.new(owner: Frame, bar: LoadoutBar.Bar, options: Options): Swap
	local player = Players.LocalPlayer
	local equip = Remotes.get("RequestEquipWeapon")
	local setTrap = Remotes.get("RequestSetStarterTrap")

	local function unlocks(): { string }
		return UnlockRules.decode(player:GetAttribute(UnlockRules.ATTR.Unlocks))
	end
	-- The pool shown (laid out by `layout`); an item for every form is made up front.
	local weapons, traps, maxLimit = LoadoutRules.pool(options.sandbox, unlocks())
	-- The open slots (LoadoutRules.openSlots) and the starter ones among them (`sync` reads both).
	local open, limit = Config.LOADOUT_SLOTS, maxLimit
	local function sync()
		open = LoadoutRules.openSlots(player:GetAttributes(), options.sandbox)
		limit = math.min(maxLimit, open)
	end
	sync()

	local list = Ui.scroller(owner, "Swaps")
	local more = Ui.label(owner, "More", "▼ more ▼", "Small")
	more.TextColor3 = COLOR.Brass
	more.ZIndex = 5
	local weaponTitle = Ui.label(list, "WeaponTitle", "WEAPON", "Small")
	local trapsTitle = Ui.label(
		list,
		"TrapsTitle",
		if options.sandbox then "ALL TRAPS · sandbox, any slot" else "STARTER TRAPS",
		"Small"
	)
	for _, title in { weaponTitle, trapsTitle } do
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.TextColor3 = COLOR.Brass
	end

	-- A trap waiting for a starter slot to be tapped (all were full), and a starter slot tapped first.
	local pending: Types.DefenseId? = nil
	local picked: number? = nil
	local width, height, content = 0, 0, 0
	local nudged = false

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

	-- How far the list scrolls, in panel pixels (CanvasPosition is in screen pixels).
	local function screenScale(): number
		return if height > 0 then list.AbsoluteWindowSize.Y / height else 1
	end
	local function scrollTo(y: number, tween: TweenInfo)
		local target = math.clamp(y, 0, math.max(0, content - height)) * screenScale()
		TweenService:Create(list, tween, { CanvasPosition = Vector2.new(0, target) }):Play()
	end
	-- Scrolls the trap list to the top, if it isn't in view.
	local function showTraps()
		local top = trapsTitle.Position.Y.Offset
		local at = list.CanvasPosition.Y / screenScale()
		if top < at or top > at + height - ITEM_HEIGHT then
			scrollTo(top, SCROLL_TWEEN)
		end
	end

	local trapItems: { [Types.DefenseId]: LoadoutBar.Item } = {}

	-- Puts trap `id` in starter slot `index`, flying in from `from`.
	local function put(index: number, id: Types.DefenseId, from: GuiObject)
		pending, picked = nil, nil
		local new, changed = LoadoutRules.setStarterTrap(
			LoadoutRules.readSlots(player:GetAttributes()),
			index,
			id,
			options.sandbox,
			unlocks(),
			open
		)
		if not new or (changed and tooPoor(options.swapCost())) then
			return
		end
		setTrap:FireServer(index, id)
		bar.fly(from, id, index)
	end

	local function onSlot(slot: number)
		sync()
		if slot > open then
			pending, picked = nil, nil
			deny(LoadoutRules.closedText(slot))
		elseif slot > limit then
			deny(
				if open == limit + 1
					then `Slot {open} fills from offers`
					else `Slots {limit + 1}-{open} fill from offers`
			)
		elseif pending then
			put(slot, pending, trapItems[pending].button)
		else
			picked = if picked == slot then nil else slot
			if picked then
				showTraps()
			end
		end
	end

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
			sync()
			local slots = LoadoutRules.readSlots(player:GetAttributes())
			local slot = LoadoutRules.slotOf(slots, id)
			local name = Config.DEFENSES[id].displayName
			if slot and slot > limit then
				pending, picked = nil, nil
				deny(`{name} is in slot {slot}`)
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

	-- Lays the items out in as many columns as fit `width`.
	local function layout()
		weapons, traps = LoadoutRules.pool(options.sandbox, unlocks())
		local columns = math.max(2, math.floor((width - 2 * Ui.PAD) / ITEM_MIN_WIDTH))
		-- Weapons in the traps' columns, so every name fits.
		local weaponColumns = math.min(#weapons, columns)
		for id, item in weaponItems do
			item.button.Visible = table.find(weapons, id) ~= nil
		end
		for id, item in trapItems do
			item.button.Visible = table.find(traps, id) ~= nil
		end
		local row = ITEM_HEIGHT + Ui.GAP
		local y = 0
		weaponTitle.Position = UDim2.fromOffset(Ui.PAD, y)
		weaponTitle.Size = UDim2.fromOffset(width - 2 * Ui.PAD, TITLE_HEIGHT)
		y += TITLE_HEIGHT
		for i, id in weapons do
			local column, at = (i - 1) % weaponColumns + 1, (i - 1) // weaponColumns
			Ui.placeInRow(weaponItems[id].button, width, column, weaponColumns, y + at * row, ITEM_HEIGHT)
		end
		y += math.ceil(#weapons / weaponColumns) * row + 4
		trapsTitle.Position = UDim2.fromOffset(Ui.PAD, y)
		trapsTitle.Size = UDim2.fromOffset(width - 2 * Ui.PAD, TITLE_HEIGHT)
		y += TITLE_HEIGHT
		for i, id in traps do
			local column, at = (i - 1) % columns + 1, (i - 1) // columns
			Ui.placeInRow(trapItems[id].button, width, column, columns, y + at * row, ITEM_HEIGHT)
		end
		content = y + math.ceil(#traps / columns) * row - Ui.GAP
		list.CanvasSize = UDim2.fromOffset(0, content)
	end
	player:GetAttributeChangedSignal(UnlockRules.ATTR.Unlocks):Connect(function()
		if width > 0 then
			layout()
		end
	end)

	local function place(x: number, y: number, w: number, h: number)
		list.Position = UDim2.fromOffset(x, y)
		list.Size = UDim2.fromOffset(w, h)
		more.Position = UDim2.fromOffset(x + Ui.PAD, y + h - MORE_HEIGHT)
		more.Size = UDim2.fromOffset(w - 2 * Ui.PAD, MORE_HEIGHT)
		height = h
		if w ~= width then
			width = w
			layout()
		end
	end

	local function update(): LoadoutBar.State
		sync()
		if not options.sandbox then
			trapsTitle.Text = if limit == 1 then "STARTER TRAPS · slot 1" else `STARTER TRAPS · slots 1-{limit}`
		end
		local shown = list.Visible and list.AbsoluteWindowSize.Y > 0
		more.Visible = shown and list.CanvasPosition.Y < list.AbsoluteCanvasSize.Y - list.AbsoluteWindowSize.Y - 2
		local cost = options.swapCost()
		local affordable = cost <= coins()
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
			-- Its family's icon before its surfaces (the name when it has no icon).
			local familyIcon: Icons.Kind? = Icons.family(stats.family)
			local surfaces = table.concat(stats.surfaces, "/")
			local sub = lv(id)
				.. if slot then `In slot {slot}` elseif familyIcon then surfaces else `{stats.family} · {surfaces}`
			local usable = starter or (affordable and not taken)
			item.set(id, sub, nil, usable, starter or pending == id, nil, if slot then nil else familyIcon)
		end

		local wiggle: { [number]: boolean } = {}
		local locked: { [number]: boolean } = {}
		local closed: { [number]: boolean } = {}
		for index = 1, Config.LOADOUT_SLOTS do
			wiggle[index] = pending ~= nil and index <= limit
			locked[index] = index > limit
			closed[index] = index > open
		end
		return {
			weapon = weapon,
			slots = slots,
			status = if pending
				then (if limit == 1
					then `Tap slot 1 for {Config.DEFENSES[pending].displayName}`
					else `Pick a slot (1-{limit}) for {Config.DEFENSES[pending].displayName}`)
				elseif picked then `Now tap a trap for slot {picked}`
				else "Tap a trap to add it, or a slot first",
			warn = pending ~= nil,
			starterNote = if cost == 0 then "starter · free" else `starter · swap {cost}`,
			shopNote = if options.sandbox then "sandbox · free" elseif open > limit then "from offers" else "",
			wiggle = wiggle,
			picked = picked,
			locked = locked,
			closed = closed,
		}
	end

	local function reset()
		pending, picked = nil, nil
		more.Visible = false
	end

	local function opened()
		list.CanvasPosition = Vector2.zero
		if not nudged and content > height then
			nudged = true
			scrollTo(NUDGE, NUDGE_TWEEN)
		end
	end

	return { place = place, onSlot = onSlot, update = update, reset = reset, opened = opened }
end

return LoadoutSwap

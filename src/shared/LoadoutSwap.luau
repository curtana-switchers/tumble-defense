--!strict
-- Client only, used by both places: the grid that swaps a loadout (phone-first), shown by the lobby's Loadout menu
-- (LoadoutMenu) and the shop's Loadout tab (match ShopMenu), over their loadout bar (LoadoutBar). One slot is
-- picked at a time (rimmed in the bar; tap another to pick it): the grid shows every form that fits it, weapons for
-- the weapon slot and traps for a trap slot, as square pictures (FormTile) over their names in a list that scrolls,
-- with a "more" hint while there is more below. The player's pool (starter forms plus their unlocks,
-- UnlockRules.ATTR.Unlocks) comes first, a form already in a slot badged with that slot's number; then the locked
-- forms, greyed out under a lock with their Cog price (UnlockRules.price), cheapest first. Tapping a pool form
-- equips the weapon (RequestEquipWeapon) or puts the trap in the picked slot (RequestSetTrap; one already in another
-- slot trades places, free), and it flies there; the pick then moves on to the next empty open slot. Tapping a locked
-- one calls `Options.onLocked` (the lobby opens Unlocks on it), or says where to unlock it. Refusals show a toast
-- (Ui.toast) with the reason. In the Studio sandbox (`Options.sandbox`) every form is in the pool
-- (LoadoutRules.pool). Slots the account level hasn't opened (LoadoutRules.openSlots) can't be picked. The server
-- checks everything again.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local BuildRules = require(script.Parent.BuildRules)
local Config = require(script.Parent.Config)
local FormTile = require(script.Parent.FormTile)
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
	-- A locked form was tapped (nil: a toast says to unlock it in the lobby).
	onLocked: ((id: string) -> ())?,
	-- A tap was refused (a toast says why), for a sound.
	onDenied: (() -> ())?,
	-- A change was refused for coins.
	onTooPoor: (() -> ())?,
}

export type Swap = {
	-- Places the grid at `x`, `y` in the owner, `width` by `height` panel pixels.
	place: (x: number, y: number, width: number, height: number) -> (),
	-- Hears a tap on slot `slot` (LoadoutBar.WEAPON for the weapon).
	onSlot: (slot: number) -> (),
	-- Paints the grid for this frame; returns the bar's state.
	update: () -> LoadoutBar.State,
	-- Hides the "more" hint (the grid was put away).
	reset: () -> (),
	-- The grid was just shown: the first empty open slot picked (else the last pick), back to the top, the first
	-- time with a nudge if there is more below.
	opened: () -> (),
}

local COLOR = Ui.COLOR
local WEAPON = LoadoutBar.WEAPON
-- A grid tile's picture at most and at least (as many columns as fit; smaller still so a whole row shows in a short
-- grid), the name line under it.
local TILE_MAX = 76
local TILE_MIN = 60
local TILE_SHORT = 40
local NAME_HEIGHT = 18
local TITLE_HEIGHT = 20
local MORE_HEIGHT = 20
-- Room for the badges hanging over a tile's edges.
local INSET = 4
local NUDGE = 60
local NUDGE_TWEEN = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut, 0, true, 0.3)

local LoadoutSwap = {}

local function nameOf(id: string): string
	local stats = Config.DEFENSES[id] or Config.WEAPONS[id]
	return stats.displayName
end

-- The grid inside `owner` (a scaled menu), flying picks into `bar`.
function LoadoutSwap.new(owner: Frame, bar: LoadoutBar.Bar, options: Options): Swap
	local player = Players.LocalPlayer
	local equip = Remotes.get("RequestEquipWeapon")
	local setTrap = Remotes.get("RequestSetTrap")

	local function unlocks(): { string }
		return UnlockRules.decode(player:GetAttribute(UnlockRules.ATTR.Unlocks))
	end
	local function bought(): number
		local count = player:GetAttribute(UnlockRules.ATTR.Bought)
		return if type(count) == "number" then count else 0
	end
	local function openSlots(): number
		return LoadoutRules.openSlots(player:GetAttributes(), options.sandbox)
	end

	local list = Ui.scroller(owner, "Swaps")
	local more = Ui.label(owner, "More", "▼ more ▼", "Small")
	more.TextColor3 = COLOR.Brass
	more.ZIndex = 5
	local title = Ui.label(list, "GridTitle", nil, "Small")
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextColor3 = COLOR.Brass

	-- The slot the grid fills.
	local picked = 1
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

	-- The first empty open trap slot, or nil.
	local function firstEmpty(): number?
		local slots = LoadoutRules.readSlots(player:GetAttributes())
		for index = 1, openSlots() do
			if not slots[index] then
				return index
			end
		end
		return nil
	end

	type Entry = { tile: FormTile.Tile, name: TextLabel }
	local entries: { [string]: Entry } = {}
	local layout: () -> ()

	local function onLocked(id: string)
		if options.onLocked then
			options.onLocked(id)
		else
			deny(`Unlock {nameOf(id)} in the lobby · {UnlockRules.price(id, bought())} Cogs`)
		end
	end

	local function tapWeapon(id: Types.WeaponId, from: GuiObject)
		if player:GetAttribute(WeaponRules.ATTR.Weapon) == id then
			deny("Already your weapon")
		elseif not tooPoor(options.swapCost()) then
			equip:FireServer(id)
			bar.fly(from, id, WEAPON)
		end
	end

	local function tapTrap(id: Types.DefenseId, from: GuiObject)
		local slots = LoadoutRules.readSlots(player:GetAttributes())
		local held = slots[picked]
		local new, changed = LoadoutRules.setTrap(slots, picked, id, options.sandbox, unlocks(), openSlots())
		if not new then
			if slots[picked] == id then
				deny(`{nameOf(id)} is in slot {picked}`)
			elseif held then
				deny(`{nameOf(held)} was bought this run · it stays in slot {picked}`)
			else
				deny(`Slot {picked} can't take {nameOf(id)}`)
			end
			return
		end
		if changed and tooPoor(options.swapCost()) then
			return
		end
		setTrap:FireServer(picked, id)
		bar.fly(from, id, picked)
		-- On to the next empty slot (this one counts as filled now).
		for index = 1, openSlots() do
			if not new[index] then
				picked = index
				layout()
				return
			end
		end
	end

	local function make(id: string)
		local tile = FormTile.new(list, id)
		local name = LoadoutBar.caption(list, `{id}Name`)
		name.Text = nameOf(id)
		tile.button.Activated:Connect(function()
			local weapons, traps = LoadoutRules.pool(options.sandbox, unlocks())
			local weapon = WeaponRules.toWeapon(id)
			if weapon then
				if table.find(weapons, weapon) then
					tapWeapon(weapon, tile.button)
				else
					onLocked(id)
				end
			elseif table.find(traps, id) then
				tapTrap(id, tile.button)
			else
				onLocked(id)
			end
		end)
		entries[id] = { tile = tile, name = name }
	end
	for _, id in LoadoutRules.SANDBOX_WEAPONS do
		make(id)
	end
	for _, id in LoadoutRules.SANDBOX_TRAPS do
		make(id)
	end

	-- The forms the picked slot shows, in order: the pool, then the locked ones (cheapest first; none in the
	-- sandbox), and which are locked.
	local function shownForms(): ({ string }, { [string]: boolean })
		local weapons, traps = LoadoutRules.pool(options.sandbox, unlocks())
		local pool: { string } = if picked == WEAPON then weapons else traps
		local all: { string } = if picked == WEAPON then LoadoutRules.SANDBOX_WEAPONS else LoadoutRules.SANDBOX_TRAPS
		local shown = table.clone(pool)
		local locked: { [string]: boolean } = {}
		local rest = {}
		for _, id in all do
			if not table.find(pool, id) and table.find(UnlockRules.LOCKED, id) then
				table.insert(rest, id)
				locked[id] = true
			end
		end
		local count = bought()
		table.sort(rest, function(a, b)
			local priceA, priceB = UnlockRules.price(a, count), UnlockRules.price(b, count)
			if priceA ~= priceB then
				return priceA < priceB
			end
			return nameOf(a) < nameOf(b)
		end)
		table.move(rest, 1, #rest, #shown + 1, shown)
		return shown, locked
	end

	-- Lays the picked slot's forms out in as many columns as fit `width`.
	function layout()
		if width <= 0 then
			return
		end
		local shown = shownForms()
		for id, entry in entries do
			local visible = table.find(shown, id) ~= nil
			entry.tile.button.Visible = visible
			entry.name.Visible = visible
		end
		local inner = width - 2 * Ui.PAD
		local columns = math.max(1, math.floor((inner + Ui.GAP) / (TILE_MIN + 2 * INSET + Ui.GAP)))
		local each = (inner - (columns - 1) * Ui.GAP) / columns
		local fitsHeight = height - TITLE_HEIGHT - INSET - 2 - NAME_HEIGHT
		local tileSize = math.floor(math.max(TILE_SHORT, math.min(TILE_MAX, each - 2 * INSET, fitsHeight)))
		local row = INSET + tileSize + 2 + NAME_HEIGHT + Ui.GAP
		title.Position = UDim2.fromOffset(Ui.PAD, 0)
		title.Size = UDim2.fromOffset(inner, TITLE_HEIGHT)
		local top = TITLE_HEIGHT + INSET
		for i, id in shown do
			local column, at = (i - 1) % columns, (i - 1) // columns
			local middle = Ui.PAD + column * (each + Ui.GAP) + each / 2
			local y = top + at * row
			local entry = entries[id]
			entry.tile.button.AnchorPoint = Vector2.new(0.5, 0)
			entry.tile.button.Position = UDim2.fromOffset(middle, y)
			entry.tile.button.Size = UDim2.fromOffset(tileSize, tileSize)
			entry.name.AnchorPoint = Vector2.new(0.5, 0)
			entry.name.Position = UDim2.fromOffset(middle, y + tileSize + 2)
			entry.name.Size = UDim2.fromOffset(each, NAME_HEIGHT)
		end
		content = top + math.ceil(#shown / columns) * row - Ui.GAP
		list.CanvasSize = UDim2.fromOffset(0, content)
	end
	player:GetAttributeChangedSignal(UnlockRules.ATTR.Unlocks):Connect(layout)
	player:GetAttributeChangedSignal(UnlockRules.ATTR.Bought):Connect(layout)

	local function pick(slot: number)
		if slot ~= picked then
			picked = slot
			layout()
		end
		list.CanvasPosition = Vector2.zero
	end

	local function onSlot(slot: number)
		if slot ~= WEAPON and slot > openSlots() then
			deny(LoadoutRules.closedText(slot))
		else
			pick(slot)
		end
	end

	local function place(x: number, y: number, w: number, h: number)
		list.Position = UDim2.fromOffset(x, y)
		list.Size = UDim2.fromOffset(w, h)
		more.Position = UDim2.fromOffset(x + Ui.PAD, y + h - MORE_HEIGHT)
		more.Size = UDim2.fromOffset(w - 2 * Ui.PAD, MORE_HEIGHT)
		if w ~= width or h ~= height then
			width, height = w, h
			layout()
		end
	end

	local function update(): LoadoutBar.State
		local open = openSlots()
		if picked ~= WEAPON and picked > open then
			pick(1)
		end
		local shownList = list.Visible and list.AbsoluteWindowSize.Y > 0
		more.Visible = shownList and list.CanvasPosition.Y < list.AbsoluteCanvasSize.Y - list.AbsoluteWindowSize.Y - 2
		local cost = options.swapCost()
		local affordable = cost <= coins()
		local attributes = player:GetAttributes()
		local weapon = WeaponRules.toWeapon(attributes[WeaponRules.ATTR.Weapon])
		local slots = LoadoutRules.readSlots(attributes)
		local shown, locked = shownForms()
		local count = bought()
		for _, id in shown do
			local entry = entries[id]
			if locked[id] then
				entry.tile.set(id, {
					locked = true,
					level = false,
					price = { icon = "Cog", text = tostring(UnlockRules.price(id, count)) },
				})
				entry.name.TextTransparency = 0.45
				continue
			end
			local slot: number? = if picked == WEAPON
				then (if id == weapon then WEAPON else nil)
				else LoadoutRules.slotOf(slots, id :: Types.DefenseId)
			local here = slot == picked
			-- A trade between two slots is free; anything else pays the swap cost.
			local free = here or (slot ~= nil and picked ~= WEAPON)
			entry.tile.set(id, {
				key = if slot == WEAPON then "W" elseif slot then tostring(slot) else nil,
				rimmed = here,
				faded = not free and not affordable,
			})
			entry.name.TextTransparency = 0
			entry.name.TextColor3 = if here then COLOR.Coin else COLOR.Cream
		end

		local closed: { [number]: boolean } = {}
		for index = 1, Config.LOADOUT_SLOTS do
			closed[index] = index > open
		end
		title.Text = if picked == WEAPON then "WEAPONS · for your weapon slot" else `TRAPS · for slot {picked}`
		local held = if picked == WEAPON then weapon else slots[picked]
		return {
			weapon = weapon,
			slots = slots,
			status = if picked == WEAPON
				then "Tap a weapon to equip it · or tap a slot"
				elseif held then `Tap a trap to swap it into slot {picked}`
				else `Tap a trap to put it in slot {picked}`,
			warn = false,
			picked = picked,
			closed = closed,
		}
	end

	local function reset()
		more.Visible = false
	end

	local function opened()
		pick(firstEmpty() or picked)
		if not nudged and content > height then
			nudged = true
			local scale = if height > 0 then list.AbsoluteWindowSize.Y / height else 1
			local nudge = TweenService:Create(list, NUDGE_TWEEN, { CanvasPosition = Vector2.new(0, NUDGE * scale) })
			nudge:Play()
		end
	end

	return { place = place, onSlot = onSlot, update = update, reset = reset, opened = opened }
end

return LoadoutSwap

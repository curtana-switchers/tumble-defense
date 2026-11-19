--!strict
-- Client only, used by both places: the grid that swaps a loadout (phone-first), shown by the lobby's Loadout menu
-- (LoadoutMenu) and the shop's Loadout tab (match ShopMenu), over their loadout bar (LoadoutBar). Its top row holds
-- the subtabs, TRAPS, WEAPONS and, where forms can be unlocked (`Options.onLocked`, `sellsUnlocks`), DEALS (a clock: today's deals,
-- UnlockRules.deals, gold while one is still to buy; its line counts down to the next ones), and a line saying what
-- to do; the match shop moves the subtabs into its header as icons (`placeKinds`: a jaw trap, a sword, the clock with
-- a dot while a deal is still to buy) and shows the line itself (`hint`). Under them the subtab's forms as square
-- pictures
-- (FormTile) over their names in a list that scrolls, with a "more" hint while there is more below. The player's
-- pool (starter forms plus their unlocks, UnlockRules.ATTR.Unlocks) comes first, a form already in a slot badged
-- with that slot's number; then the locked forms, greyed out under a lock with their Cog price (UnlockRules.price),
-- cheapest first, tagged with their best discount (UnlockRules.discount: a first buy or today's deal). Where forms
-- can be unlocked, until the Starter Pack is bought (user 2026-11-14), a banner on its own row between the pool and
-- the locked forms (WEAPONS and TRAPS) offers it and opens its pick screen (StarterPick).
-- A form's details (IconTips: what it does, where it is or what it costs) show while the mouse rests on it, while a
-- finger holds it, and on a tap; a tap never assigns by itself. Assigning: drag a form onto a slot of the bar (a
-- mouse drags at once, a finger after holding it still), or tap a slot (it is picked: rimmed, the subtab follows its
-- kind; tap it again to let go) and then a form. The weapon equips with RequestEquipWeapon, a trap goes in its slot
-- with RequestSetTrap (one already in another slot trades places, free), and it flies there; the pick then lets go.
-- Tapping a locked form calls `Options.onLocked` (the lobby opens Unlocks on it), else shows its details. Refusals
-- show a toast (Ui.toast) with the reason. In the Studio sandbox (`Options.sandbox`) every form is in the pool
-- (LoadoutRules.pool). Slots the account level hasn't opened (LoadoutRules.openSlots) can't be picked or dropped
-- on. The server checks everything again. A form just unlocked spins with a gold glow and bursts confetti (UiJuice).
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local BuildRules = require(script.Parent.BuildRules)
local Config = require(script.Parent.Config)
local FormTile = require(script.Parent.FormTile)
local IconTips = require(script.Parent.IconTips)
local Icons = require(script.Parent.Icons)
local LoadoutBar = require(script.Parent.LoadoutBar)
local LoadoutRules = require(script.Parent.LoadoutRules)
local Products = require(script.Parent.Products)
local Remotes = require(script.Parent.Remotes)
local StarterPackRules = require(script.Parent.StarterPackRules)
local StarterPick = require(script.Parent.StarterPick)
local TestRules = require(script.Parent.TestRules)
local Types = require(script.Parent.Types)
local Ui = require(script.Parent.Ui)
local UiJuice = require(script.Parent.UiJuice)
local TutorialRules = require(script.Parent.TutorialRules)
local UnlockRules = require(script.Parent.UnlockRules)
local WeaponRules = require(script.Parent.WeaponRules)

export type Options = {
	-- Coins each change costs right now (0 = free).
	swapCost: () -> number,
	-- The Studio sandbox (MatchRules.ATTR.Sandbox): every weapon and trap, every slot.
	sandbox: boolean?,
	-- A locked form was tapped (nil: its details show, saying to unlock it in the lobby).
	onLocked: ((id: string) -> ())?,
	-- Whether forms can be unlocked here now, so DEALS shows (nil: wherever `onLocked` is given).
	sellsUnlocks: (() -> boolean)?,
	-- Whether Robux sells here (nil: yes); false hides the Starter Pack banner (a Competitive run).
	sellsRobux: (() -> boolean)?,
	-- A tap was refused (a toast says why), for a sound.
	onDenied: (() -> ())?,
	-- A change was refused for coins.
	onTooPoor: (() -> ())?,
}

export type Kind = "Traps" | "Weapons" | "Deals"

export type Swap = {
	-- Places the subtab row and grid at `x`, `y` in the owner, `width` by `height` panel pixels (the grid alone once
	-- the subtabs are in the header).
	place: (x: number, y: number, width: number, height: number) -> (),
	-- Moves the subtabs into the owner's header for good, as icon buttons Ui.TOUCH square in a row from `x`, `y`;
	-- the owner then shows `hint` itself.
	placeKinds: (x: number, y: number) -> (),
	-- What to do now (a drag, a picked slot, the deals' countdown).
	hint: () -> string,
	-- The subtab shown.
	shown: () -> Kind,
	-- Shows subtab `kind` (the trap bar's weapon slot opens Weapons).
	showKind: (kind: Kind) -> (),
	-- Hears a tap on slot `slot` (LoadoutBar.WEAPON for the weapon).
	onSlot: (slot: number) -> (),
	-- Paints the grid for this frame; returns the bar's state (its status: what a swap costs).
	update: () -> LoadoutBar.State,
	-- Hides the "more" hint and drops a drag (the grid was put away).
	reset: () -> (),
	-- The grid was just shown: no slot picked, back to the top, the first time with a nudge if there is more below.
	opened: () -> (),
	-- Shows or hides the subtab row and grid.
	setVisible: (visible: boolean) -> (),
}

local COLOR = Ui.COLOR
local WEAPON = LoadoutBar.WEAPON
-- A grid tile's picture at most and at least (as many columns as fit; smaller still so a whole row shows in a short
-- grid), the name line under it.
local TILE_MAX = 76
local TILE_MIN = 60
local TILE_SHORT = 40
local NAME_HEIGHT = 18
-- The subtab row (its buttons TAB_WIDTH wide at most, the hint beside them).
local ROW_HEIGHT = 34
local TAB_WIDTH = 112
local MORE_HEIGHT = 20
-- Fewer rows than this in view: tiles are sized to show whole rows.
local WHOLE_ROWS = 3
-- Room for the badges hanging over a tile's edges.
local INSET = 4
local NUDGE = 60
local NUDGE_TWEEN = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut, 0, true, 0.3)
-- A press that moves further than SLOP pixels drags (a mouse); a finger that moves further than TOUCH_SLOP before
-- HOLD seconds scrolls. A finger held that long (IconTips shows the details, the tile pops up by HOLD_POP) drags
-- once it moves HOLD_SLOP (user 2026-11-07: the hold felt too long).
local SLOP = 12
local TOUCH_SLOP = 20
local HOLD = 0.3
local HOLD_SLOP = 6
local HOLD_POP = 1.12

local KINDS: { Kind } = { "Traps" :: Kind, "Weapons" :: Kind, "Deals" :: Kind }
-- The subtabs' icons: alone in the header (`placeKinds`, KIND_ICON big); in the row of words, only DEALS's clock,
-- DEAL_ICON big, left of the word.
local KIND_ICONS: { [string]: Icons.Kind } = { Traps = "Trap", Weapons = "Weapon", Deals = "Clock" }
local KIND_TIPS: { [string]: { string } } = {
	Traps = { "Traps", "Your traps and the ones to unlock" },
	Weapons = { "Weapons", "Your weapons and the ones to unlock" },
	Deals = { "Deals", "Today's discounts on unlocks" },
}
local KIND_ICON = 34
local DEAL_ICON = 22
-- Ui.button's own left padding.
local BUTTON_INSET = 6
-- The Starter Pack banner's height and its gift icon.
local BANNER_HEIGHT = Ui.TOUCH
local BANNER_ICON = 30
local BANNER_PRICE = 64

local LoadoutSwap = {}

local function nameOf(id: string): string
	local stats = Config.DEFENSES[id] or Config.WEAPONS[id]
	return stats.displayName
end

local function kindOf(slot: number): Kind
	return if slot == WEAPON then "Weapons" else "Traps"
end

-- The grid inside `owner` (a scaled menu), flying picks into `bar`.
function LoadoutSwap.new(owner: Frame, bar: LoadoutBar.Bar, options: Options): Swap
	local player = Players.LocalPlayer
	local equip = Remotes.get("RequestEquipWeapon")
	local setTrap = Remotes.get("RequestSetTrap")

	-- What the grid is worked out from (the unlocks, today's deals, prices, the sorted forms), kept until a player
	-- attribute, the day or where forms unlock changes (`update`): working it out every frame cost about 7 ms on a
	-- PC, sorting by price finding the deals again per comparison (user 2026-11-15: menus lagged on phones).
	local memo: { [string]: any } = {}
	local memoFor = ""
	-- Counts the memo's clearings: the grid's tiles repaint only when it or what else they show changes.
	local version = 0
	-- The key the grid was last painted for (`update`).
	local painted = ""
	local function forget()
		table.clear(memo)
		version += 1
	end
	local function remember<T>(key: string, compute: () -> T): T
		local value = memo[key]
		if value == nil then
			value = compute()
			memo[key] = value
		end
		return value
	end
	player.AttributeChanged:Connect(function()
		forget()
	end)
	local function unlocks(): { string }
		return remember("unlocks", function()
			return UnlockRules.decode(player:GetAttribute(UnlockRules.ATTR.Unlocks))
		end)
	end
	local function bought(): number
		local count = player:GetAttribute(UnlockRules.ATTR.Bought)
		return if type(count) == "number" then count else 0
	end
	-- Every form in the pool: the sandbox, or cheat mode's every-form switch (TestRules.cheat), which can flip any time.
	local function every(): boolean
		return options.sandbox == true or TestRules.cheat(player, "Pool")
	end
	local function openSlots(): number
		return remember("open", function()
			return LoadoutRules.openSlots(
				player:GetAttributes(),
				options.sandbox == true or TestRules.cheat(player, "Slots")
			)
		end)
	end

	local list = Ui.scroller(owner, "Swaps")
	local more = Ui.label(owner, "More", "▼ more ▼", "Small")
	more.TextColor3 = COLOR.Brass
	more.ZIndex = 5
	local hint = Ui.label(owner, "SwapHint", nil, "Small")
	hint.TextXAlignment = Enum.TextXAlignment.Left
	hint.TextColor3 = COLOR.Brass
	local kindButtons: { [string]: TextButton } = {}
	local kindIcons: { [string]: Frame } = {}
	-- Whether the subtabs are icons in the owner's header (`placeKinds`) rather than a row of words over the grid.
	local inHeader = false

	-- The subtab shown, the slot picked by a tap (nil: none) and how far the grid's laid out.
	local kind: Kind = "Traps"
	local picked: number? = nil
	-- The day the grid's deals are laid out for.
	local dealDay = -1
	local width, height, content = 0, 0, 0
	local nudged = false
	local layout: () -> ()
	-- Cheat mode and its switches (open slots, free swaps, every form) change what the grid shows.
	for _, attr in { TestRules.CHEATS, TestRules.flagId("Slots"), TestRules.flagId("Swaps"), TestRules.flagId("Pool") } do
		player:GetAttributeChangedSignal(attr):Connect(function()
			forget()
			layout()
		end)
	end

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
	-- True when form `id` is in the player's pool.
	-- The tutorial's shop lesson: forms shown locked until unlocked there, with their Cog prices.
	local function staged(): { [string]: number }
		return remember("staged", function()
			return TutorialRules.staged(player:GetAttributes())
		end)
	end
	local function kept(): { string }
		return remember("kept", function()
			return UnlockRules.keptOf(player:GetAttributes())
		end)
	end
	-- Today's deals (none where nothing can be unlocked, in the sandbox or with cheat mode's every-form pool, or in the tutorial's lesson).
	local function deals(): { string }
		local sells = options.sellsUnlocks
		if not options.onLocked or (sells and not sells()) or every() or next(staged()) ~= nil then
			return {}
		end
		return remember("deals", function()
			return UnlockRules.dealsOf(player.UserId, player:GetAttributes(), workspace:GetServerTimeNow())
		end)
	end
	local function priceOf(id: string): number
		return staged()[id]
			or remember(`price {id}`, function()
				return UnlockRules.price(id, bought(), unlocks(), deals(), kept())
			end)
	end
	-- The pool's weapons and traps.
	local function pool(): { { string } }
		return remember("pool", function()
			local weapons, traps = LoadoutRules.pool(every(), unlocks())
			return { weapons :: { string }, traps :: { string } }
		end)
	end
	local function owned(id: string): boolean
		local both = pool()
		local weapons, traps = both[1], both[2]
		return (table.find(weapons :: { string }, id) ~= nil or table.find(traps :: { string }, id) ~= nil)
			and staged()[id] == nil
	end

	local function showKind(which: Kind)
		if which ~= kind then
			kind = which
			layout()
		end
		list.CanvasPosition = Vector2.zero
	end

	-- Puts form `id` (in the pool) into slot `slot`, flying it from `from`.
	local function assign(id: string, slot: number, from: GuiObject)
		local weapon = WeaponRules.toWeapon(id)
		if weapon then
			if slot ~= WEAPON then
				deny("Weapons go in the W slot")
			elseif player:GetAttribute(WeaponRules.ATTR.Weapon) == weapon then
				deny("Already your weapon")
			elseif not tooPoor(options.swapCost()) then
				equip:FireServer(weapon)
				bar.fly(from, weapon, WEAPON)
				picked = nil
			end
			return
		end
		if slot == WEAPON then
			deny(`Traps go in slots 1-{Config.LOADOUT_SLOTS}`)
			return
		end
		if slot > openSlots() then
			deny(LoadoutRules.closedText(slot))
			return
		end
		local trap = id :: Types.DefenseId
		local slots = LoadoutRules.readSlots(player:GetAttributes())
		local held = slots[slot]
		local new, changed = LoadoutRules.setTrap(slots, slot, trap, every(), unlocks(), openSlots())
		if not new then
			if held == trap then
				deny(`{nameOf(trap)} is in slot {slot}`)
			elseif held then
				deny(`{nameOf(held)} is rented this run · it stays in slot {slot}`)
			else
				deny(`Slot {slot} can't take {nameOf(trap)}`)
			end
			return
		end
		if changed and tooPoor(options.swapCost()) then
			return
		end
		setTrap:FireServer(slot, trap)
		bar.fly(from, trap, slot)
		picked = nil
	end

	-- Form `id`'s details: what it does (IconTips.formTip), then where it is, what unlocks it or how to use it.
	local function tipFor(id: string): IconTips.Tip?
		local tip = IconTips.formTip(id)
		if not tip then
			return nil
		end
		local lines = table.clone(tip.lines)
		local attributes = player:GetAttributes()
		local weapon = WeaponRules.toWeapon(id)
		if not owned(id) then
			local price = priceOf(id)
			local where = if options.onLocked then "tap to unlock it" else "unlock it in the lobby"
			table.insert(lines, { text = `Locked · {price} Cogs · {where}`, color = COLOR.Brass })
		elseif weapon and attributes[WeaponRules.ATTR.Weapon] == weapon then
			table.insert(lines, { text = "Your weapon", color = COLOR.Coin })
		else
			local slot = if weapon then nil else LoadoutRules.slotOf(LoadoutRules.readSlots(attributes), id :: any)
			table.insert(lines, {
				text = if slot
					then `In slot {slot}`
					elseif Ui.touchOnly() then "Hold and drag it onto a slot"
					else "Drag it onto a slot",
				color = COLOR.Coin,
			})
		end
		return { icon = tip.icon, title = tip.title, lines = lines }
	end

	-- Dragging: the press on a tile now (its form and tile, where and when it began), whether a finger has held it
	-- long enough to drag (and where), the ghost following the pointer and the slot under it.
	local press: InputObject? = nil
	local pressId = ""
	local pressFrom: GuiObject? = nil
	local pressStart = Vector2.zero
	local pressAt = 0
	local holdReady = false
	local holdPoint = Vector2.zero
	local ghost: FormTile.Tile? = nil
	local dropSlot: number? = nil
	-- The last press became a drag (its tile's Activated is skipped).
	local dragged = false

	local function pointOf(input: InputObject): Vector2
		if input.UserInputType == Enum.UserInputType.Touch then
			return Vector2.new(input.Position.X, input.Position.Y)
		end
		return UserInputService:GetMouseLocation() - GuiService:GetGuiInset()
	end
	-- `point` (screen pixels) in the owner's panel pixels.
	local function inOwner(point: Vector2): Vector2
		local scale = if owner.Size.X.Offset > 0 then owner.AbsoluteSize.X / owner.Size.X.Offset else 1
		return (point - owner.AbsolutePosition) / scale
	end
	local pop: UIScale? = nil
	local function unpop()
		if pop then
			pop:Destroy()
			pop = nil
		end
	end
	local function endPress()
		unpop()
		press, pressFrom = nil, nil
		holdReady = false
		dropSlot = nil
		list.ScrollingEnabled = true
		if ghost then
			ghost.button:Destroy()
			ghost = nil
		end
	end
	local function startDrag(point: Vector2)
		local from = pressFrom
		if not from then
			return
		end
		IconTips.hide()
		unpop()
		dragged = true
		list.ScrollingEnabled = false
		local side = from.Size.X.Offset
		local made = FormTile.new(owner, "DragIcon")
		made.set(pressId, { level = false, rimmed = true })
		made.button.Active = false
		made.button.AnchorPoint = Vector2.new(0.5, 0.5)
		made.button.Size = UDim2.fromOffset(side, side)
		made.button.ZIndex = 10
		local at = inOwner(point)
		made.button.Position = UDim2.fromOffset(at.X, at.Y)
		ghost = made
	end
	RunService.Heartbeat:Connect(function()
		local input = press
		if not input then
			return
		end
		local screen = owner:FindFirstAncestorOfClass("ScreenGui")
		if not list.Visible or not screen or not screen.Enabled then
			endPress()
			return
		end
		local point = pointOf(input)
		if not ghost then
			if input.UserInputType == Enum.UserInputType.Touch then
				if not holdReady then
					if (point - pressStart).Magnitude > TOUCH_SLOP then
						-- A scroll, not a drag.
						press = nil
					elseif os.clock() - pressAt >= HOLD then
						holdReady, holdPoint = true, point
						list.ScrollingEnabled = false
						local from = pressFrom
						if from then
							unpop()
							local made = Instance.new("UIScale")
							made.Name = "HoldPop"
							made.Scale = HOLD_POP
							made.Parent = from
							pop = made
						end
					end
				elseif (point - holdPoint).Magnitude > HOLD_SLOP then
					startDrag(point)
				end
			elseif (point - pressStart).Magnitude > SLOP then
				startDrag(point)
			end
		end
		local shown = ghost
		if shown then
			local at = inOwner(point)
			shown.button.Position = UDim2.fromOffset(at.X, at.Y)
			dropSlot = bar.slotAt(point)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		local current = press
		if not current then
			return
		end
		local mouse = Enum.UserInputType.MouseButton1
		if input ~= current and not (input.UserInputType == mouse and current.UserInputType == mouse) then
			return
		end
		local shown = ghost
		if shown then
			local slot = bar.slotAt(pointOf(current))
			if slot then
				assign(pressId, slot, shown.button)
			end
		end
		endPress()
	end)

	type Entry = { tile: FormTile.Tile, name: TextLabel }
	local entries: { [string]: Entry } = {}

	local function make(id: string)
		local tile = FormTile.new(list, id)
		local name = LoadoutBar.caption(list, `{id}Name`)
		name.Text = nameOf(id)
		-- Hovered or held: the details.
		IconTips.hold(tile.button, function()
			return tipFor(id)
		end, true)
		tile.button.InputBegan:Connect(function(input)
			local type = input.UserInputType
			if type ~= Enum.UserInputType.MouseButton1 and type ~= Enum.UserInputType.Touch then
				return
			end
			-- A new press on any tile: the last one's drag is over (else a locked tile's tap after a drag was
			-- skipped until an owned tile was pressed: no unlock box after dragging a new trap onto a slot).
			dragged = false
			if owned(id) then
				endPress()
				press, pressId, pressFrom = input, id, tile.button
				pressStart, pressAt = pointOf(input), os.clock()
			end
		end)
		tile.button.Activated:Connect(function()
			if dragged or IconTips.wasHold() then
				return
			end
			if not owned(id) then
				if options.onLocked then
					options.onLocked(id)
				else
					local tip = tipFor(id)
					if tip then
						IconTips.pin(tile.button, tip)
					end
				end
			elseif picked ~= nil then
				assign(id, picked, tile.button)
			else
				local tip = tipFor(id)
				if tip then
					IconTips.pin(tile.button, tip)
				end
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

	for _, which in KINDS do
		local button = Ui.button(owner, `{which}Kind`, string.upper(which))
		local this: string = which
		local icon = Icons.make(button, KIND_ICONS[this], KIND_ICON)
		icon.Visible = false
		kindIcons[which] = icon
		-- Held or hovered: which forms it shows (its icon alone in the header).
		local tip: IconTips.Tip = {
			icon = KIND_ICONS[this],
			title = KIND_TIPS[this][1],
			lines = { { text = KIND_TIPS[this][2] } },
		}
		IconTips.hold(button, function()
			return tip
		end, true)
		button.Activated:Connect(function()
			if picked ~= nil and kindOf(picked) ~= which then
				picked = nil
			end
			showKind(which :: Kind)
		end)
		kindButtons[which] = button
	end
	-- In the header, a dot on DEALS while one is still to buy (the word turns gold in the row).
	local dealDot = Ui.dot(kindButtons.Deals)
	-- Words in a row, or icons alone in the header.
	local function styleKinds()
		for which, button in kindButtons do
			local icon = kindIcons[which]
			local padding = button:FindFirstChildOfClass("UIPadding") :: UIPadding
			local clock = which == "Deals" and not inHeader
			button.Text = if inHeader then "" else string.upper(which)
			icon.Visible = inHeader or clock
			-- The clock left of the word: the padding shifts the word, the clock sits back in the gap.
			padding.PaddingLeft = UDim.new(0, if clock then BUTTON_INSET + DEAL_ICON + 4 else BUTTON_INSET)
			icon.Size = UDim2.fromOffset(if clock then DEAL_ICON else KIND_ICON, if clock then DEAL_ICON else KIND_ICON)
			icon.AnchorPoint = if clock then Vector2.new(0, 0.5) else Vector2.new(0.5, 0.5)
			icon.Position = if clock then UDim2.new(0, -DEAL_ICON - 2, 0.5, 0) else UDim2.fromScale(0.5, 0.5)
		end
	end
	styleKinds()

	-- The Starter Pack banner (in the list, laid out by `layout`), its words and price.
	local banner = Ui.button(list, "StarterBanner", "", "Small")
	Ui.paint(banner, COLOR.Robux)
	banner.Visible = false
	banner.TextXAlignment = Enum.TextXAlignment.Left
	local bannerPadding = banner:FindFirstChildOfClass("UIPadding") :: UIPadding
	bannerPadding.PaddingLeft = UDim.new(0, BANNER_ICON + 10)
	bannerPadding.PaddingRight = UDim.new(0, BANNER_PRICE + 6)
	banner.TextWrapped = true
	local gift = Icons.make(banner, "Gift", BANNER_ICON)
	gift.AnchorPoint = Vector2.new(0, 0.5)
	gift.Position = UDim2.new(0, -BANNER_ICON - 6, 0.5, 0)
	local bannerPrice = Ui.label(banner, "Price", "", "Heading")
	bannerPrice.AnchorPoint = Vector2.new(1, 0.5)
	bannerPrice.Position = UDim2.new(1, BANNER_PRICE + 2, 0.5, 0)
	bannerPrice.Size = UDim2.new(0, BANNER_PRICE, 1, 0)
	bannerPrice.TextXAlignment = Enum.TextXAlignment.Right
	banner.Text = `STARTER PACK · keep a weapon + a trap · +{Config.STARTER_PACK.cogs} Cogs`
	banner.Activated:Connect(function()
		StarterPick.open()
	end)
	-- Whether the banner shows on this subtab: where forms unlock (not the sandbox, cheats or the tutorial's lesson)
	-- and the pack is still offered.
	local function bannerShown(): boolean
		local sells = options.sellsUnlocks
		return kind ~= "Deals"
			and options.onLocked ~= nil
			and (sells == nil or sells())
			and (options.sellsRobux == nil or (options.sellsRobux :: () -> boolean)())
			and not every()
			and next(staged()) == nil
			and StarterPick.offered()
	end

	-- The forms the subtab shows, in order: the pool, then the locked ones (cheapest first; none in the sandbox),
	-- and which are locked.
	local function workOutForms(): ({ string }, { [string]: boolean })
		if kind == "Deals" then
			-- Today's deals, weapon first; a bought one stays, owned, until tomorrow.
			local shown = deals()
			local locked: { [string]: boolean } = {}
			for _, id in shown do
				locked[id] = not owned(id)
			end
			return shown, locked
		end
		local both = pool()
		local owns: { string } = if kind == "Weapons" then both[1] else both[2]
		local all: { string } = if kind == "Weapons" then LoadoutRules.SANDBOX_WEAPONS else LoadoutRules.SANDBOX_TRAPS
		local lesson = staged()
		local shown = {}
		for _, id in owns do
			if not lesson[id] then
				table.insert(shown, id)
			end
		end
		local locked: { [string]: boolean } = {}
		local rest = {}
		for _, id in all do
			if lesson[id] or (not table.find(owns, id) and table.find(UnlockRules.LOCKED, id)) then
				table.insert(rest, id)
				locked[id] = true
			end
		end
		table.sort(rest, function(a, b)
			-- The tutorial's lesson forms first.
			if (lesson[a] ~= nil) ~= (lesson[b] ~= nil) then
				return lesson[a] ~= nil
			end
			local priceA, priceB = priceOf(a), priceOf(b)
			if priceA ~= priceB then
				return priceA < priceB
			end
			return nameOf(a) < nameOf(b)
		end)
		table.move(rest, 1, #rest, #shown + 1, shown)
		return shown, locked
	end
	local function shownForms(): ({ string }, { [string]: boolean })
		local found = remember(`shown {kind}`, function()
			local shown, locked = workOutForms()
			return { shown = shown, locked = locked }
		end)
		return found.shown, found.locked
	end

	-- Lays the subtab's forms out in as many columns as fit `width`.
	function layout()
		if width <= 0 then
			return
		end
		local shown, locked = shownForms()
		local withBanner = bannerShown()
		banner.Visible = withBanner
		for id, entry in entries do
			local visible = table.find(shown, id) ~= nil
			entry.tile.button.Visible = visible
			entry.name.Visible = visible
		end
		local inner = width - 2 * Ui.PAD
		local columns = math.max(1, math.floor((inner + Ui.GAP) / (TILE_MIN + 2 * INSET + Ui.GAP)))
		local each = (inner - (columns - 1) * Ui.GAP) / columns
		-- Where only a few rows show, tiles shrink a little so whole rows fit (a phone: two rows, not one and a
		-- sliver).
		local listHeight = height - (if inHeader then 0 else ROW_HEIGHT + Ui.GAP)
		local around = INSET + 2 + NAME_HEIGHT + Ui.GAP
		local natural = math.min(TILE_MAX, each - 2 * INSET)
		local rowsShown = (listHeight + Ui.GAP) / (natural + around)
		local fitsHeight = if rowsShown < WHOLE_ROWS
			then (listHeight + Ui.GAP) / math.max(1, math.floor(rowsShown + 0.5)) - around
			else natural
		local tileSize = math.floor(math.max(TILE_SHORT, math.min(natural, fitsHeight)))
		local row = INSET + tileSize + 2 + NAME_HEIGHT + Ui.GAP
		local top = INSET
		-- With the banner: the pool's rows, the banner's, then the locked forms from a new row.
		local first = 1
		if withBanner then
			local poolCount = 0
			for _, id in shown do
				poolCount += if locked[id] then 0 else 1
			end
			local bannerY = top + math.ceil(poolCount / columns) * row
			banner.Position = UDim2.fromOffset(Ui.PAD, bannerY)
			banner.Size = UDim2.fromOffset(inner, BANNER_HEIGHT)
			first = poolCount + 1
			top = bannerY + BANNER_HEIGHT + Ui.GAP + INSET
		end
		for i, id in shown do
			local index = if i >= first then i - first + 1 else i
			local column, at = (index - 1) % columns, (index - 1) // columns
			local middle = Ui.PAD + column * (each + Ui.GAP) + each / 2
			local y = (if i >= first then top else INSET) + at * row
			local entry = entries[id]
			entry.tile.button.AnchorPoint = Vector2.new(0.5, 0)
			entry.tile.button.Position = UDim2.fromOffset(middle, y)
			entry.tile.button.Size = UDim2.fromOffset(tileSize, tileSize)
			entry.name.AnchorPoint = Vector2.new(0.5, 0)
			entry.name.Position = UDim2.fromOffset(middle, y + tileSize + 2)
			entry.name.Size = UDim2.fromOffset(each, NAME_HEIGHT)
		end
		content = top + math.ceil((#shown - first + 1) / columns) * row - Ui.GAP
		list.CanvasSize = UDim2.fromOffset(0, content)
	end
	-- Lays out again for a changed attribute, from fresh lists (the memo's own clearing may not have run yet).
	local function refresh()
		forget()
		layout()
	end
	-- Juice: a form newly unlocked spins with a gold glow and bursts confetti, once its tile is laid out (UiJuice).
	-- The profile's first mirror is what they had, not new.
	local knownUnlocks: { string }? = if player:GetAttribute(UnlockRules.ATTR.Unlocks) ~= nil
		then UnlockRules.decode(player:GetAttribute(UnlockRules.ATTR.Unlocks))
		else nil
	player:GetAttributeChangedSignal(UnlockRules.ATTR.Unlocks):Connect(function()
		refresh()
		local now = UnlockRules.decode(player:GetAttribute(UnlockRules.ATTR.Unlocks))
		local before = knownUnlocks
		knownUnlocks = now
		if not before then
			return
		end
		for _, id in now do
			local entry = entries[id]
			if not table.find(before, id) and entry and UiJuice.shown(entry.tile.button) then
				UiJuice.spin(entry.tile.button)
				UiJuice.confetti(entry.tile.button)
			end
		end
	end)
	player:GetAttributeChangedSignal(UnlockRules.ATTR.Bought):Connect(refresh)
	player:GetAttributeChangedSignal(UnlockRules.ATTR.Deals):Connect(refresh)
	player:GetAttributeChangedSignal(TutorialRules.ATTR.Locked):Connect(refresh)
	player:GetAttributeChangedSignal(StarterPackRules.ATTR.Bought):Connect(refresh)
	-- Whether the banner showed at the last layout (where forms unlock can change without an attribute).
	local bannerWas = false

	local function dealsShown(): boolean
		return #deals() > 0
	end

	local function onSlot(slot: number)
		if slot ~= WEAPON and slot > openSlots() then
			deny(LoadoutRules.closedText(slot))
		elseif picked == slot then
			picked = nil
		else
			picked = slot
			showKind(kindOf(slot))
		end
	end

	local function placeKinds(x: number, y: number)
		if not inHeader then
			inHeader = true
			styleKinds()
		end
		for index, which in KINDS do
			local button = kindButtons[which]
			button.Position = UDim2.fromOffset(x + (index - 1) * (Ui.TOUCH + Ui.GAP), y)
			button.Size = UDim2.fromOffset(Ui.TOUCH, Ui.TOUCH)
		end
	end

	local function place(x: number, y: number, w: number, h: number)
		-- With the subtabs in the header, the grid takes it all (the owner shows the hint).
		local row = if inHeader then 0 else ROW_HEIGHT + Ui.GAP
		if not inHeader then
			local tabWidth = math.min(TAB_WIDTH, (w - 2 * Ui.PAD - 2 * Ui.GAP) / 4)
			for index, which in KINDS do
				local button = kindButtons[which]
				button.Position = UDim2.fromOffset(x + Ui.PAD + (index - 1) * (tabWidth + Ui.GAP), y)
				button.Size = UDim2.fromOffset(tabWidth, ROW_HEIGHT)
			end
			local hintX = Ui.PAD + #KINDS * (tabWidth + Ui.GAP) + Ui.GAP
			hint.Position = UDim2.fromOffset(x + hintX, y)
			hint.Size = UDim2.fromOffset(w - hintX - Ui.PAD, ROW_HEIGHT)
		end
		local listY = y + row
		local listHeight = h - row
		list.Position = UDim2.fromOffset(x, listY)
		list.Size = UDim2.fromOffset(w, listHeight)
		more.Position = UDim2.fromOffset(x + Ui.PAD, listY + listHeight - MORE_HEIGHT)
		more.Size = UDim2.fromOffset(w - 2 * Ui.PAD, MORE_HEIGHT)
		if w ~= width or h ~= height then
			width, height = w, h
			layout()
		end
	end

	-- What to do now, by the pick, a drag and the input.
	local function hintText(): string
		local noun = if kind == "Weapons" then "weapon" else "trap"
		if kind == "Deals" and not ghost and picked == nil then
			local left = UnlockRules.dealSecondsLeft(workspace:GetServerTimeNow())
			return `New deals in {left // 3600}h {left % 3600 // 60}m`
		end
		if ghost then
			return if WeaponRules.toWeapon(pressId) then "Drop it on the W slot" else "Drop it on a slot"
		elseif picked == WEAPON then
			return "Tap a weapon to equip it"
		elseif picked then
			return `Tap a trap for slot {picked}`
		elseif Ui.touchOnly() then
			return `Hold and drag a {noun} onto a slot, or tap a slot first`
		end
		return `Drag a {noun} onto a slot, or click a slot first`
	end

	-- Paints the grid's tiles and the subtabs (`update`, when its key changes).
	local function paintGrid(weapon: string?, slots: { [number]: string }, affordable: boolean, hasDealsShown: boolean)
		local shown, locked = shownForms()
		for _, id in shown do
			local entry = entries[id]
			if locked[id] then
				entry.tile.set(id, {
					locked = true,
					level = false,
					price = { icon = "Cog", text = tostring(priceOf(id)) },
					mark = if staged()[id]
						then nil
						else select(2, UnlockRules.discount(id, unlocks(), deals(), kept())),
				})
				entry.name.TextTransparency = 0.45
				continue
			end
			local slot: number? = if WeaponRules.toWeapon(id)
				then (if id == weapon then WEAPON else nil)
				else LoadoutRules.slotOf(slots, id :: Types.DefenseId)
			local here = slot ~= nil and slot == picked
			-- A trade between two slots is free; anything else pays the swap cost.
			local free = here or (slot ~= nil and slot ~= WEAPON)
			entry.tile.set(id, {
				key = if slot == WEAPON then "W" elseif slot then tostring(slot) else nil,
				rimmed = here or (ghost ~= nil and pressId == id),
				faded = not free and not affordable,
			})
			entry.name.TextTransparency = 0
			entry.name.TextColor3 = if here then COLOR.Coin else COLOR.Cream
		end
		-- DEALS shows only where there are any; gold while one is still to buy.
		local toBuy = false
		for _, id in deals() do
			toBuy = toBuy or not owned(id)
		end
		for which, button in kindButtons do
			Ui.select(button, which == kind)
			if which == "Deals" then
				button.Visible = hasDealsShown
				button.TextColor3 = if kind == "Deals" then COLOR.Ink elseif toBuy then COLOR.Coin else COLOR.Cream
				dealDot.Visible = inHeader and toBuy and kind ~= "Deals"
			end
		end
	end

	local function update(): LoadoutBar.State
		local open = openSlots()
		if picked ~= nil and picked ~= WEAPON and picked > open then
			picked = nil
		end
		-- A new day's deals, or none here any more.
		local today = UnlockRules.day(workspace:GetServerTimeNow())
		local sells = options.sellsUnlocks
		local inputs = `{today} {every()} {sells == nil or sells()}`
		if inputs ~= memoFor then
			memoFor = inputs
			forget()
		end
		if today ~= dealDay then
			dealDay = today
			layout()
		end
		if bannerShown() ~= bannerWas then
			bannerWas = not bannerWas
			layout()
		end
		if banner.Visible then
			local price = Products.priceText("Product", "StarterPack")
			if bannerPrice.Text ~= price then
				bannerPrice.Text = price
			end
		end
		local hasDeals = dealsShown()
		if kind == "Deals" and not hasDeals then
			showKind("Traps")
		end
		local shownList = list.Visible and list.AbsoluteWindowSize.Y > 0
		more.Visible = shownList and list.CanvasPosition.Y < list.AbsoluteCanvasSize.Y - list.AbsoluteWindowSize.Y - 2
		local cost = options.swapCost()
		local affordable = cost <= coins()
		local worn = remember("worn", function()
			local attributes = player:GetAttributes()
			return {
				weapon = WeaponRules.toWeapon(attributes[WeaponRules.ATTR.Weapon]) :: string?,
				slots = LoadoutRules.readSlots(attributes),
			}
		end)
		local weapon, slots = worn.weapon, worn.slots
		-- The tiles and subtabs show only what's in this key (the player's attributes through `version`): repaint
		-- them only when it changes, not every frame.
		local hasDealsShown = list.Visible and hasDeals
		local key = `{version} {kind} {picked} {ghost ~= nil} {pressId} {affordable} {hasDealsShown} {inHeader}`
		if key ~= painted then
			painted = key
			paintGrid(weapon, slots, affordable, hasDealsShown)
		end
		hint.Text = hintText()

		local closed: { [number]: boolean } = {}
		for index = 1, Config.LOADOUT_SLOTS do
			closed[index] = index > open
		end
		-- While dragging, the slots the form can go in wiggle and the one under it is rimmed.
		local wiggle: { [number]: boolean }? = nil
		if ghost then
			local slotsFor: { [number]: boolean } = {}
			if WeaponRules.toWeapon(pressId) then
				slotsFor[WEAPON] = true
			else
				for index = 1, open do
					slotsFor[index] = true
				end
			end
			wiggle = slotsFor
		end
		return {
			weapon = weapon,
			slots = slots,
			status = if cost == 0 then "Swaps are free here" else `Each swap costs {cost} coins`,
			warn = false,
			picked = if ghost then dropSlot else picked,
			wiggle = wiggle,
			closed = closed,
		}
	end

	local function reset()
		more.Visible = false
		endPress()
	end

	local function opened()
		picked = nil
		list.CanvasPosition = Vector2.zero
		if not nudged and content > height then
			nudged = true
			local scale = if height > 0 then list.AbsoluteWindowSize.Y / height else 1
			local nudge = TweenService:Create(list, NUDGE_TWEEN, { CanvasPosition = Vector2.new(0, NUDGE * scale) })
			nudge:Play()
		end
	end

	local function setVisible(visible: boolean)
		list.Visible = visible
		hint.Visible = visible and not inHeader
		for which, button in kindButtons do
			button.Visible = visible and (which ~= "Deals" or dealsShown())
		end
		if not visible then
			reset()
		end
	end

	return {
		place = place,
		placeKinds = placeKinds,
		hint = hintText,
		shown = function()
			return kind
		end,
		showKind = showKind,
		onSlot = onSlot,
		update = update,
		reset = reset,
		opened = opened,
		setVisible = setVisible,
	}
end

return LoadoutSwap

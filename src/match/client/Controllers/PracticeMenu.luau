--!strict
-- The Practice Yard's lane menu (PracticeRules; phone-first), opened from the prompt this client puts on its own
-- lane's post (its PracticeReset button; no one else sees it), as the shop stall's prompt is made (ShopStall).
-- Wide and short, to fit a phone sideways (2026-11-16: it ran off the screen). Three tabs (user 2026-11-13: test
-- counters to warded, armored and other packs; THREADS user 2026-11-17), with the check box and Reset lane right of
-- them. THREADS: a chip for each thing threads go on (the weapon, each loadout trap, Boons; its picture and how many
-- it holds), Clear all (RequestClearPerks), and under them that thing's threads in a binder (ThreadBinder): found
-- ones first, Commons then Rares, a tap adds one, raises its step or at its last step takes it off (RequestRangePerk,
-- PerkRules.toggle, as the run's perk path); threads the Codex hasn't found are card backs (???). PRESETS:
-- Config.PRACTICE.presets, one tap each (a name and what it sends). BUILD: a row of enemies (None first, user
-- 2026-11-15: nothing walks the lane and your traps stay), then how many at once (with an Elite toggle) beside the
-- armor set, then the aura. Every tap sends the whole lane spec (RequestPracticeEnemies) and the lane starts
-- over with it; what the lane sends now is lit. Pack sizes and presets that would put the server over
-- Config.PRACTICE.maxEnemies are greyed out. Enemies your Codex hasn't found show as ??? (and presets of them), and
-- can't be picked (the first kind always can). Under both tabs: an "Only you hit it" check box (off: anyone may hit
-- the lane's enemies; RequestPracticePrivate; user 2026-11-13) and Reset lane, which clears what you built and starts its
-- enemies over (RequestPracticeReset, after a confirm). Closes on X, or once you walk away from the post.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CameraController = require(ReplicatedStorage.Shared.CameraController)
local CodexRules = require(ReplicatedStorage.Shared.CodexRules)
local Config = require(ReplicatedStorage.Shared.Config)
local ConfirmBox = require(ReplicatedStorage.Shared.ConfirmBox)
local EnemyLook = require(ReplicatedStorage.Shared.EnemyLook)
local IconTips = require(ReplicatedStorage.Shared.IconTips)
local Icons = require(ReplicatedStorage.Shared.Icons)
local Keys = require(ReplicatedStorage.Shared.Keys)
local LoadoutRules = require(ReplicatedStorage.Shared.LoadoutRules)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local PerkRules = require(ReplicatedStorage.Shared.PerkRules)
local PracticeRules = require(ReplicatedStorage.Shared.PracticeRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local ThreadBinder = require(ReplicatedStorage.Shared.ThreadBinder)
local Thumbnail = require(ReplicatedStorage.Shared.Thumbnail)
local Types = require(ReplicatedStorage.Shared.Types)
local Ui = require(ReplicatedStorage.Shared.Ui)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)

local COLOR = Ui.COLOR
local MENU = "PracticeMenu"
local PRACTICE = Config.PRACTICE
local WIDTH = 720
local TAB_WIDTH = 92
local COLUMNS = 3
-- The header row right of the tabs: the check box, then Reset lane, clear of the close button.
local CHECK_WIDTH = 196
local RESET_WIDTH = 150
local RESET_X = WIDTH - Ui.PAD - Ui.TOUCH - Ui.GAP - RESET_WIDTH
local CHECK_X = RESET_X - Ui.GAP - CHECK_WIDTH
-- Build: the None tile and the enemy tiles in a row, then the pack (and Elite) beside the armor, then the aura, each
-- after a lead cell.
local KINDS: { string } = { PracticeRules.NONE }
table.move(PRACTICE.kinds, 1, #PRACTICE.kinds, 2, KINDS)
local TILE = 80
local NAME = 22
local NONE_ICON = 40
local LEAD = 40
local ROWS_Y = Ui.TAB_HEADER + TILE + Ui.GAP
-- Where the pack's chips end and the armor's begin (armor names are longer: Helmet).
local PACK_END = Ui.PAD + 300
local BUILD_END = ROWS_Y + 2 * (Ui.TOUCH + Ui.GAP)
-- Presets: a grid of buttons, each a name over what it sends.
local PRESET = 64
local PRESET_ROWS = math.ceil(#PRACTICE.presets / COLUMNS)
local PRESETS_END = Ui.TAB_HEADER + PRESET_ROWS * (PRESET + Ui.GAP)
local HEIGHT = math.max(BUILD_END, PRESETS_END) - Ui.GAP + Ui.PAD
-- Threads: a chip per thing they go on (its picture and count), Clear all at the row's end, the binder under them.
local ITEM_CHIP = 64
local ITEM_PICTURE = 40
local CLEAR_WIDTH = 120
local BOONS = "Boons"
local BINDER_Y = Ui.TAB_HEADER + Ui.TOUCH + Ui.GAP
-- The prompt's reach, and the menu closes once you are REACH from the post.
local PROMPT_DISTANCE = 10
local REACH = 16
-- The way enemy pictures look at their model (as the Testing Range's menu).
local LOOK = Vector3.new(0.45, 0.3, -1).Unit

local PracticeMenu = {}

local function nameOf(kind: string): string
	local entry = CodexRules.ENEMIES[kind]
	return if entry then entry.name else kind
end

-- What a spec sends, in a few words: "6 Orcs · Shield · Warding · Elite".
local function describe(spec: PracticeRules.Spec): string
	if spec.kind == PracticeRules.NONE then
		return "No enemies"
	end
	local parts = { `{spec.pack} x {nameOf(spec.kind)}` }
	if spec.armor > 1 then
		table.insert(parts, PRACTICE.armor[spec.armor].label)
	end
	if spec.aura ~= "" then
		table.insert(parts, spec.aura)
	end
	if spec.elite then
		table.insert(parts, "Elite")
	end
	return table.concat(parts, " · ")
end

function PracticeMenu.start()
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
	if state:GetAttribute(PracticeRules.ATTR.Practice) ~= true then
		return
	end
	local player = Players.LocalPlayer
	local setEnemies = Remotes.get("RequestPracticeEnemies")
	local reset = Remotes.get("RequestPracticeReset")
	local setPrivate = Remotes.get("RequestPracticePrivate")

	local gui = Ui.screen(MENU, 20)
	local menu = Ui.menu(gui, MENU, "MY LANE")
	Icons.menuIcon(menu, "Map")
	menu.Visible = false
	menu.Size = UDim2.fromOffset(WIDTH, HEIGHT)
	Ui.belowTop(menu)
	Ui.scaled(menu)
	local title = menu:FindFirstChild("Title") :: TextLabel
	local close = Ui.closeButton(menu)

	-- The two tabs, each a page filling the menu.
	local pages: { [string]: Frame } = {}
	local tabButtons: { [string]: TextButton } = {}
	for i, name in { "PRESETS", "BUILD", "THREADS" } do
		local button = Ui.button(menu, `Tab{name}`, name, "Body")
		button.Position = UDim2.fromOffset(Ui.PAD + (i - 1) * (TAB_WIDTH + Ui.GAP), Ui.TAB_Y)
		button.Size = UDim2.fromOffset(TAB_WIDTH, Ui.TOUCH)
		tabButtons[name] = button
		local page = Instance.new("Frame")
		page.Name = name
		page.BackgroundTransparency = 1
		page.Size = UDim2.fromScale(1, 1)
		page.Parent = menu
		pages[name] = page
	end
	local shownTab = "PRESETS"

	-- PRESETS: each a button with its name over what it sends.
	type Preset = { button: TextButton, name: TextLabel, detail: TextLabel }
	local presets: { Preset } = {}
	for i, preset in PRACTICE.presets do
		local button = Ui.button(pages.PRESETS, `Preset{i}`, "")
		Ui.placeInRow(
			button,
			WIDTH,
			(i - 1) % COLUMNS + 1,
			COLUMNS,
			Ui.TAB_HEADER + math.floor((i - 1) / COLUMNS) * (PRESET + Ui.GAP),
			PRESET
		)
		local name = Ui.label(button, "Name", preset.name, "Body")
		name.Position = UDim2.fromOffset(4, 4)
		name.Size = UDim2.new(1, -8, 0.5, -4)
		local detail = Ui.label(button, "Detail", describe(PracticeRules.preset(i)), "Small")
		detail.Position = UDim2.new(0, 4, 0.5, 0)
		detail.Size = UDim2.new(1, -8, 0.5, -4)
		detail.TextTransparency = 0.15
		presets[i] = { button = button, name = name, detail = detail }
	end

	-- BUILD: the None tile (its sign), then the enemy tiles (a picture and name, or ??? and a lock until the Codex has
	-- it).
	type Tile = { button: TextButton, name: TextLabel, lock: Frame, view: GuiObject }
	local tiles: { [string]: Tile } = {}
	for i, kind in KINDS do
		local none = kind == PracticeRules.NONE
		local button = Ui.button(pages.BUILD, if none then "None" else kind, "")
		Ui.placeInRow(button, WIDTH, i, #KINDS, Ui.TAB_HEADER, TILE)
		local view: GuiObject
		if none then
			view = Icons.make(button, "None", NONE_ICON)
			view.Position = UDim2.new(0.5, 0, 0.5, -NAME / 2)
		else
			local thumbnail = Thumbnail.new(button)
			thumbnail.Position = UDim2.fromOffset(4, 4)
			thumbnail.Size = UDim2.new(1, -8, 1, -NAME - 4)
			local stats = Config.ENEMIES[kind :: Types.EnemyKind]
			local spell = stats.spells and (Config.SPELLS :: any)[stats.spells[1]] :: Types.SpellStats?
			Thumbnail.showModel(
				thumbnail,
				EnemyLook.build(kind, kind :: Types.EnemyKind, stats, spell and spell.color).model,
				LOOK
			)
			view = thumbnail
		end
		local name = Ui.label(button, "Name", if none then "None" else nameOf(kind), "Small")
		name.AnchorPoint = Vector2.new(0, 1)
		name.Position = UDim2.new(0, 4, 1, -2)
		name.Size = UDim2.new(1, -8, 0, NAME)
		local lock = Icons.make(button, "Lock", 32)
		lock.Position = UDim2.new(0.5, 0, 0.5, -NAME / 2)
		tiles[kind] = { button = button, name = name, lock = lock, view = view }
	end
	-- A row of chips at `y` from `from` to `to` after a lead cell (an icon, or a word where there is none).
	local function row(
		y: number,
		lead: string,
		icon: Icons.Kind?,
		count: number,
		from: number,
		to: number
	): (number) -> TextButton
		if icon then
			local frame = Icons.make(pages.BUILD, icon, 32)
			frame.Position = UDim2.fromOffset(from + LEAD / 2, y + Ui.TOUCH / 2)
		else
			local word = Ui.label(pages.BUILD, `Lead{lead}`, lead, "Small")
			word.Position = UDim2.fromOffset(from, y)
			word.Size = UDim2.fromOffset(LEAD, Ui.TOUCH)
		end
		local left = from + LEAD + Ui.GAP
		local width = (to - left - (count - 1) * Ui.GAP) / count
		return function(at: number): TextButton
			local chip = Ui.button(pages.BUILD, `{lead}{at}`, "", "Small")
			chip.Position = UDim2.fromOffset(left + (at - 1) * (width + Ui.GAP), y)
			chip.Size = UDim2.fromOffset(width, Ui.TOUCH)
			return chip
		end
	end
	local packChip = row(ROWS_Y, "Pack", nil, #PRACTICE.packs + 1, Ui.PAD, PACK_END)
	local packButtons: { [number]: TextButton } = {}
	for i, size in PRACTICE.packs do
		local chip = packChip(i)
		chip.Text = `x{size}`
		packButtons[size] = chip
	end
	local eliteButton = packChip(#PRACTICE.packs + 1)
	eliteButton.Text = ""
	local eliteIcon = Icons.make(eliteButton, "Elite", 28)
	eliteIcon.Position = UDim2.fromScale(0.5, 0.5)
	local armorChip = row(ROWS_Y, "Armor", "Armor", #PRACTICE.armor, PACK_END + Ui.GAP, WIDTH - Ui.PAD)
	local armorButtons: { TextButton } = {}
	for i, set in PRACTICE.armor do
		local chip = armorChip(i)
		chip.Text = set.label
		armorButtons[i] = chip
	end
	local auraChip = row(ROWS_Y + Ui.TOUCH + Ui.GAP, "Aura", "Aura", #PRACTICE.auras, Ui.PAD, WIDTH - Ui.PAD)
	local auraButtons: { [string]: TextButton } = {}
	for i, aura in PRACTICE.auras do
		local chip = auraChip(i)
		chip.Text = if aura == "" then "None" else aura
		auraButtons[aura] = chip
	end

	-- THREADS: the item chips (built as the loadout changes), Clear all, and the binder.
	local clearButton = Ui.button(pages.THREADS, "ClearAll", "Clear all", "Body")
	clearButton.Position = UDim2.fromOffset(WIDTH - Ui.PAD - CLEAR_WIDTH, Ui.TAB_HEADER)
	clearButton.Size = UDim2.fromOffset(CLEAR_WIDTH, Ui.TOUCH)
	local binder = ThreadBinder.new(pages.THREADS, "Binder", "Find it in the Codex: get it on a perk card in a run")
	binder.frame.Position = UDim2.fromOffset(Ui.PAD, BINDER_Y)
	binder.layout(Vector2.new(WIDTH - 2 * Ui.PAD, HEIGHT - BINDER_Y - Ui.PAD))
	type ItemChip = { button: TextButton, count: TextLabel }
	local itemChips: { [string]: ItemChip } = {}
	local itemOrder: { string } = {}
	local threadsFor = ""

	-- Right of the tabs, every tab: a check box for whether only you may hit the lane's enemies (user 2026-11-13),
	-- and Reset lane.
	local privateCheck = Ui.check(menu, "Private", "Only you hit it", "Body")
	local privateButton = privateCheck.button
	privateButton.Position = UDim2.fromOffset(CHECK_X, Ui.TAB_Y)
	privateButton.Size = UDim2.fromOffset(CHECK_WIDTH, Ui.TOUCH)
	local resetButton = Ui.button(menu, "Reset", "Reset lane", "Body")
	resetButton.Position = UDim2.fromOffset(RESET_X, Ui.TAB_Y)
	resetButton.Size = UDim2.fromOffset(RESET_WIDTH, Ui.TOUCH)
	Ui.paint(resetButton, COLOR.Bad)
	gui.Parent = player:WaitForChild("PlayerGui")

	local post: BasePart? = nil
	local function myLane(): number?
		local lane = player:GetAttribute(PracticeRules.ATTR.Lane)
		return if typeof(lane) == "number" then lane else nil
	end
	local function current(): PracticeRules.Spec?
		local lane = myLane()
		return if lane then PracticeRules.read(state, lane) else nil
	end
	local function found(kind: string): boolean
		if kind == PracticeRules.NONE or kind == PRACTICE.kinds[1] then
			return true
		end
		local key = CodexRules.enemyKey(kind)
		return key ~= nil and table.find(CodexRules.decode(player:GetAttribute(CodexRules.ATTR.Found)), key) ~= nil
	end
	-- Whether `spec` keeps the server within its cap, swapped for the lane's current one.
	local function fits(spec: PracticeRules.Spec): boolean
		local now = current()
		local planned = state:GetAttribute(PracticeRules.ATTR.Planned)
		return PracticeRules.fits(
			if typeof(planned) == "number" then planned else 0,
			if now then PracticeRules.walking(now) else 0,
			PracticeRules.walking(spec)
		)
	end
	local function send(spec: PracticeRules.Spec)
		if not found(spec.kind) then
			return
		end
		if not fits(spec) then
			Ui.toast(`At most {PRACTICE.maxEnemies} enemies in the yard`)
			return
		end
		setEnemies:FireServer(spec.kind, spec.pack, spec.armor, spec.aura, spec.elite)
	end
	-- The lane's spec with `change` applied (nothing when the lane has none yet).
	local function changed(change: (spec: PracticeRules.Spec) -> ()): PracticeRules.Spec?
		local spec = current()
		if not spec then
			return nil
		end
		local copy = table.clone(spec)
		change(copy)
		return copy
	end
	-- What threads can go on now: the weapon, each loadout trap, then Boons.
	local function threadItems(): (Types.WeaponId?, { string })
		local attributes = player:GetAttributes()
		local weapon = WeaponRules.toWeapon(attributes[WeaponRules.ATTR.Weapon])
		local slots = LoadoutRules.readSlots(attributes)
		local list: { string } = {}
		if weapon then
			table.insert(list, weapon)
		end
		for index = 1, Config.LOADOUT_SLOTS do
			local form = slots[index]
			if form and not table.find(list, form) then
				table.insert(list, form)
			end
		end
		table.insert(list, BOONS)
		return weapon, list
	end
	local refreshThreads: () -> ()
	-- Rebuilds the item chips when what threads go on changed.
	local function buildChips(list: { string })
		for _, chip in itemChips do
			chip.button:Destroy()
		end
		itemChips = {}
		itemOrder = list
		for at, key in list do
			local button = Ui.button(pages.THREADS, `For{key}`, "", "Small")
			button.Position = UDim2.fromOffset(Ui.PAD + (at - 1) * (ITEM_CHIP + Ui.GAP), Ui.TAB_HEADER)
			button.Size = UDim2.fromOffset(ITEM_CHIP, Ui.TOUCH)
			if key == BOONS then
				local icon = Icons.make(button, "Boon", 32)
				icon.Position = UDim2.fromScale(0.5, 0.5)
			else
				local picture = Thumbnail.new(button)
				picture.AnchorPoint = Vector2.new(0.5, 0.5)
				picture.Position = UDim2.fromScale(0.5, 0.5)
				picture.Size = UDim2.fromOffset(ITEM_PICTURE, ITEM_PICTURE)
				Thumbnail.show(picture, key)
			end
			local count = Ui.label(button, "Count", "", "Small")
			count.AnchorPoint = Vector2.new(1, 1)
			count.Position = UDim2.new(1, -2, 1, 0)
			count.Size = UDim2.fromOffset(30, 16)
			count.TextXAlignment = Enum.TextXAlignment.Right
			count.ZIndex = 3
			local name = if key == BOONS
				then "Boons"
				elseif (Config.WEAPONS :: any)[key] then (Config.WEAPONS :: any)[key].displayName
				else (Config.DEFENSES :: any)[key].displayName
			IconTips.hold(button, function()
				return {
					icon = if key == BOONS then "Boon" else nil,
					title = name,
					lines = { { text = `Its threads: {count.Text}` } },
				}
			end)
			button.Activated:Connect(function()
				if IconTips.wasHold() then
					return
				end
				threadsFor = key
				binder.first()
				refreshThreads()
			end)
			itemChips[key] = { button = button, count = count }
		end
	end
	local threadsShown = ""
	refreshThreads = function()
		local weapon, list = threadItems()
		local listed = table.concat(list, ",")
		if listed ~= table.concat(itemOrder, ",") then
			buildChips(list)
		end
		if not table.find(list, threadsFor) then
			threadsFor = list[1]
		end
		local perks = player:GetAttribute(PerkRules.ATTR.Perks)
		local foundValue = player:GetAttribute(CodexRules.ATTR.Found)
		local now = `{listed}|{threadsFor}|{perks}|{foundValue}`
		if now == threadsShown then
			return
		end
		threadsShown = now
		local set = PerkRules.decodeSet(perks)
		local finds = CodexRules.decode(foundValue)
		-- Each chip: how many threads it holds (of Config.THREAD_SLOTS; Boons have no cap).
		local function held(key: string): number
			if key == BOONS then
				return #PerkRules.collapse(set.boons)
			elseif weapon and key == weapon then
				local count = 0
				for _, entry in PerkRules.collapse(set.threads) do
					count += if PerkRules.fitsWeapon(entry.perk, weapon) then 1 else 0
				end
				return count
			end
			return PerkRules.slotsUsed(set.specs[key])
		end
		local any = false
		for key, chip in itemChips do
			local count = held(key)
			any = any or count > 0
			chip.count.Text = if key == BOONS then `{count}` else `{count}/{Config.THREAD_SLOTS}`
			Ui.select(chip.button, key == threadsFor)
			chip.count.TextColor3 = if key == threadsFor then COLOR.Ink else COLOR.Cream
		end
		Ui.paint(clearButton, if any then COLOR.Bad else nil, any)
		-- The shown thing's threads: found first, Commons then Rares (PerkRules.IDS' order).
		local open: { ThreadBinder.Item } = {}
		local locked: { ThreadBinder.Item } = {}
		local form: Types.DefenseId? = if threadsFor ~= BOONS and threadsFor ~= weapon
			then threadsFor :: Types.DefenseId
			else nil
		local owned = if form then set.specs[form] or {} elseif threadsFor == BOONS then set.boons else set.threads
		for _, perk in PerkRules.IDS do
			local fitsIt = if threadsFor == BOONS
				then PerkRules.isBoon(perk)
				elseif form then PerkRules.fitsForm(perk, form)
				else weapon ~= nil and PerkRules.fitsWeapon(perk, weapon)
			if not fitsIt then
				continue
			end
			local isFound = table.find(finds, CodexRules.key("Threads", perk)) ~= nil
			local card: Types.PerkCard = { perk = perk, form = form }
			local code = PerkRules.encodeCard(card)
			table.insert(if isFound then open else locked, {
				card = card,
				found = isFound,
				held = PerkRules.stepIn(owned, perk),
				onTap = function()
					Remotes.get("RequestRangePerk"):FireServer(code)
				end,
			})
		end
		table.move(locked, 1, #locked, #open + 1, open)
		binder.set(open, { set = set, weapon = weapon, dares = {} })
	end

	local function refresh()
		local lane = myLane()
		title.Text = if lane then `LANE {lane}` else "MY LANE"
		for name, page in pages do
			page.Visible = name == shownTab
			Ui.select(tabButtons[name], name == shownTab)
		end
		if shownTab == "THREADS" then
			refreshThreads()
		end
		local spec = current()
		if not spec then
			return
		end
		for i, preset in presets do
			local wanted = PracticeRules.preset(i)
			local open = found(wanted.kind)
			preset.name.Text = if open then PRACTICE.presets[i].name else "???"
			preset.detail.Text = if open then describe(wanted) else "Not found yet"
			local usable = open and fits(wanted)
			Ui.paint(
				preset.button,
				if PracticeRules.same(spec, wanted) then COLOR.Good elseif usable then nil else COLOR.Off,
				usable
			)
		end
		for id, tile in tiles do
			local open = found(id)
			tile.view.Visible = open
			tile.lock.Visible = not open
			tile.name.Text = if id == PracticeRules.NONE then "None" elseif open then nameOf(id) else "???"
			Ui.paint(tile.button, if id == spec.kind then COLOR.Good elseif open then nil else COLOR.Off, open)
		end
		for size, button in packButtons do
			local ok = fits({ kind = spec.kind, pack = size, armor = spec.armor, aura = spec.aura, elite = spec.elite })
			Ui.select(button, size == spec.pack)
			if not ok and size ~= spec.pack then
				Ui.paint(button, COLOR.Off, false)
			end
		end
		Ui.paint(eliteButton, if spec.elite then COLOR.Good else nil)
		for i, button in armorButtons do
			Ui.select(button, i == spec.armor)
		end
		for aura, button in auraButtons do
			Ui.select(button, aura == spec.aura)
		end
		local private = lane ~= nil and state:GetAttribute(PracticeRules.laneAttr(lane, "Private")) == true
		privateCheck.set(private)
	end
	local function setOpen(open: boolean)
		menu.Visible = open
		CameraController.setMenuOpen(MENU, open)
		if open then
			refresh()
		else
			post = nil
		end
	end

	for name, button in tabButtons do
		button.Activated:Connect(function()
			shownTab = name
			refresh()
		end)
	end
	for i, preset in presets do
		preset.button.Activated:Connect(function()
			send(PracticeRules.preset(i))
		end)
	end
	for id, tile in tiles do
		tile.button.Activated:Connect(function()
			local spec = changed(function(edit)
				edit.kind = id
			end)
			if spec then
				send(spec)
			end
		end)
	end
	for size, button in packButtons do
		button.Activated:Connect(function()
			local spec = changed(function(edit)
				edit.pack = size
			end)
			if spec then
				send(spec)
			end
		end)
	end
	eliteButton.Activated:Connect(function()
		local spec = changed(function(edit)
			edit.elite = not edit.elite
		end)
		if spec then
			send(spec)
		end
	end)
	for i, button in armorButtons do
		button.Activated:Connect(function()
			local spec = changed(function(edit)
				edit.armor = i
			end)
			if spec then
				send(spec)
			end
		end)
	end
	for aura, button in auraButtons do
		button.Activated:Connect(function()
			local spec = changed(function(edit)
				edit.aura = aura
			end)
			if spec then
				send(spec)
			end
		end)
	end
	clearButton.Activated:Connect(function()
		Remotes.get("RequestClearPerks"):FireServer()
	end)
	player.AttributeChanged:Connect(function()
		if menu.Visible and shownTab == "THREADS" then
			refreshThreads()
		end
	end)
	privateButton.Activated:Connect(function()
		local lane = myLane()
		if lane then
			setPrivate:FireServer(state:GetAttribute(PracticeRules.laneAttr(lane, "Private")) ~= true)
		end
	end)
	resetButton.Activated:Connect(function()
		CameraController.setMenuOpen("Confirm", true)
		ConfirmBox.ask({
			icon = "Trap",
			title = "Reset your lane?",
			text = "Everything you built here goes, and its enemies start over.",
			action = "Reset",
			color = COLOR.Bad,
			onConfirm = function()
				CameraController.setMenuOpen("Confirm", false)
				reset:FireServer()
			end,
			onCancel = function()
				CameraController.setMenuOpen("Confirm", false)
			end,
		})
	end)
	close.Activated:Connect(function()
		setOpen(false)
	end)
	-- The prompt on your lane's post opens it; it moves if your lane changes.
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "LanePrompt"
	prompt.ActionText = "Lane menu"
	prompt.KeyboardKeyCode = Keys.code("Interact")
	prompt.HoldDuration = 0
	prompt.RequiresLineOfSight = false
	prompt.MaxActivationDistance = PROMPT_DISTANCE
	local promptLane: number? = nil
	local function placePrompt()
		local lane = myLane()
		if lane == promptLane then
			return
		end
		promptLane = lane
		prompt.Parent = nil
		for _, button in CollectionService:GetTagged("PracticeReset") do
			if button:IsA("BasePart") and button:GetAttribute("Lane") == lane then
				prompt.ObjectText = `Lane {lane}`
				prompt.Parent = button
			end
		end
	end
	prompt.Triggered:Connect(function()
		local button = prompt.Parent
		if button and button:IsA("BasePart") then
			post = button
			setOpen(true)
		end
	end)
	state.AttributeChanged:Connect(function()
		if menu.Visible then
			refresh()
		end
	end)
	player:GetAttributeChangedSignal(CodexRules.ATTR.Found):Connect(function()
		if menu.Visible then
			refresh()
		end
	end)
	RunService.Heartbeat:Connect(function()
		placePrompt()
		prompt.Enabled = not menu.Visible
		if not menu.Visible or not post then
			return
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") or (root.Position - post.Position).Magnitude > REACH then
			setOpen(false)
		end
	end)
end

return PracticeMenu

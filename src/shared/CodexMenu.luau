--!strict
-- Client only, used by both places (the match opens it from its menu): the Codex, what every icon means (names
-- and lines from IconInfo, as the tooltips). Eight tabs in the header row left of the X, each as wide as its name
-- needs plus a share of the rest: Icons (money, families, stats, perk conditions, shop, match, progress, match stats,
-- perks, menus), Statuses (all 17, by what they do), Combos (surfaces, reactions and surface combos, each with its
-- recipe row: what makes it, or the statuses a surface gives; and how they stack), Enemies (the bestiary, traits and
-- kinds), Forms (every weapon and trap), Threads (every Common, Boon and Rare, user 2026-11-18: a trading-card binder,
-- ThreadBinder, under four index tabs, each with its finds: Commons, Boons, weapon Rares, trap Rares) and Strategies (how to beat each kind of enemy), then Odds (the daily box's odds for the local player,
-- BoxOddsList, user 2026-11-18); each but Odds a scrolling list of groups of entries in two columns, each an
-- icon, its name and a line. The bestiary, statuses, combos, forms and threads are found by playing (CodexRules, the
-- local player's CodexRules.ATTR.Found): until then an entry reads "???" with a hint and its Cogs, an enemy or form as
-- a dark silhouette, a status, combo or thread as a lock (a combo keeps its recipe row, so it hints what to try);
-- each such group's title counts its finds. Enemies and forms show their models (EnemyLook, Thumbnail), built the
-- first time their tab shows; holding a found form reads it in words (IconTips). The shop's size (Ui.fullScreen,
-- LoadoutMenu.SIZE) over a backdrop, the X inside its corner.
local Players = game:GetService("Players")
local TextService = game:GetService("TextService")

local BoxOddsList = require(script.Parent.BoxOddsList)
local BuildRules = require(script.Parent.BuildRules)
local CodexRules = require(script.Parent.CodexRules)
local Config = require(script.Parent.Config)
local EnemyLook = require(script.Parent.EnemyLook)
local IconInfo = require(script.Parent.IconInfo)
local Icons = require(script.Parent.Icons)
local LoadoutMenu = require(script.Parent.LoadoutMenu)
local Sounds = require(script.Parent.Sounds)
local ThreadBinder = require(script.Parent.ThreadBinder)
local Thumbnail = require(script.Parent.Thumbnail)
local Types = require(script.Parent.Types)
local Ui = require(script.Parent.Ui)
local WeaponRules = require(script.Parent.WeaponRules)

export type Options = {
	-- The Codex opened or closed (the match frees the cursor while it's open).
	onOpen: ((open: boolean) -> ())?,
}

-- `icon`: an Icons kind.
type Entry = { icon: string, name: string, text: string }
-- `icons` take their names and lines from IconInfo; a strategy's `entries` carry their own; a `codex` group's
-- entries are found by playing.
type Group = { title: string, icons: { string }, entries: { Entry }?, codex: CodexRules.Group? }

local COLOR = Ui.COLOR
-- Over the match menu (7), under the confirm box.
local ORDER = 9
local GROUP_HEIGHT = 22
local ENTRY_HEIGHT = 58
-- A Combos entry, with its recipe row between its name and line.
local COMBO_HEIGHT = 84
local RECIPE_Y = 26
local RECIPE_ICON = 22
local ICON = 36
-- An enemy's or form's picture.
local PICTURE = 50
-- The tabs' names (in Small) at least this far from their edges.
local TAB_MARGIN = 2
-- How a not yet found entry asks to be found, by tab.
local HINTS: { [string]: string } = {
	Enemies = "Meet it in a run",
	Statuses = "Cause it in a run",
	Forms = "Use it in a run",
	Combos = "Make it in a run",
	Threads = "Get it on a perk card in a run",
}
-- The way an enemy's picture looks at it (as the range's spawner).
local ENEMY_LOOK = Vector3.new(0.45, 0.3, -1).Unit

-- Each group's icons, their names and lines from IconInfo.
local ICONS: { Group } = {
	{ title = "MONEY", icons = { "Coin", "Cog" } },
	{
		title = "TRAP FAMILIES",
		icons = {
			"Kinetic",
			"Elemental",
			"Rune",
			"Sentry",
			"Ricochet",
			"Barricade",
			"Mechanical",
			"Support",
			"Summoning",
		},
	},
	{
		title = "STATS",
		icons = {
			"Damage",
			"Clock",
			"Range",
			"Knockback",
			"Launch",
			"Heart",
			"Swing",
			"Pierce",
			"Bounces",
			"Area",
			"Chain",
			"Stacks",
			"Volley",
		},
	},
	{ title = "PERK CONDITIONS", icons = { "Crit", "Trap", "Speed", "Shield", "AimFirst", "Stop" } },
	{ title = "SHOP", icons = { "Place", "Swap", "Preview", "Dice", "Weapon" } },
	{
		title = "MATCH",
		icons = { "Core", "Wave", "Trophy", "Upgrade", "Repair", "Sell", "Tier", "Broken", "Dazed", "Player", "None" },
	},
	{
		title = "PROGRESS",
		icons = { "Xp", "Level", "Star", "EmblemBronze", "EmblemSilver", "EmblemGold", "EmblemLaurel", "EmblemCrown" },
	},
	{
		title = "MATCH STATS",
		icons = { "Slam", "Juggle", "Pit", "Combo", "Status", "Control", "Assist", "Down", "Hurt" },
	},
	{ title = "PERKS", icons = { "Common", "Rare", "Dare", "Boon", "Synergy" } },
	{
		title = "MENUS",
		icons = {
			"Chest",
			"Odds",
			"Gift",
			"Lock",
			"Medal",
			"Palette",
			"Calendar",
			"Pass",
			"Map",
			"Chart",
			"Loadout",
			"Menu",
			"Gear",
			"Codex",
		},
	},
}

-- `tab`'s groups found by playing (CodexRules.GROUPS).
local function codexGroups(tab: CodexRules.Tab): { Group }
	local list: { Group } = {}
	for _, group in CodexRules.GROUPS do
		if group.tab == tab then
			table.insert(list, { title = group.title, icons = {}, codex = group })
		end
	end
	return list
end

local STATUSES = codexGroups("Statuses")

local ENEMIES = codexGroups("Enemies")
table.insert(ENEMIES, { title = "TRAITS", icons = { "Elite", "Boss", "Armor", "Aura", "Marked", "Bounty" } })
table.insert(
	ENEMIES,
	{ title = "KINDS", icons = { "Skull", "Caster", "Ranged", "Flying", "Big", "Airborne", "LowHp" } }
)

local FORMS = codexGroups("Forms")

-- The Threads binder's index tabs: CodexRules' thread groups in order, each its icon and word.
local THREAD_SECTIONS: { { icon: string, word: string } } = {
	{ icon = "Common", word = "Commons" },
	{ icon = "Boon", word = "Boons" },
	{ icon = "Weapon", word = "Weapons" },
	{ icon = "Trap", word = "Traps" },
}
local THREAD_GROUPS = codexGroups("Threads")
assert(#THREAD_GROUPS == #THREAD_SECTIONS, "the Codex's thread sections and CodexRules' thread groups differ")

local COMBOS = codexGroups("Combos")
table.insert(COMBOS, {
	title = "HOW THEY STACK",
	icons = { "Heavy" },
	entries = {
		{
			icon = "Combo",
			name = "Trap on a surface",
			text = "Both apply: Bramble Bed on Lava roots and burns",
		},
		{
			icon = "Puddle",
			name = "One surface per cell",
			text = "A new surface replaces the old one, or combos with it",
		},
	},
})

-- What beats each kind of enemy: its icon, what it is, and a two-line answer.
local STRATEGIES: { Group } = {
	{
		title = "TOUGH ONES",
		icons = {},
		entries = {
			{
				icon = "Armor",
				name = "Armored",
				text = "Pieces soak hits. Rusted and Heavy hits (Arbalest, Maul) strip them fast",
			},
			{
				icon = "Elite",
				name = "Elite",
				text = "Resists holds and knocks. Focus damage and stack statuses, don't rely on pits",
			},
			{
				icon = "Boss",
				name = "Boss",
				text = "Walks the lane like the rest; knocks only Stagger it. Line its route with traps, repair after",
			},
			{
				icon = "Big",
				name = "Ogres and big ones",
				text = "Barely knocked, and Daze defenses. Floor traps are safe from Ogres",
			},
		},
	},
	{
		title = "AURAS",
		icons = {},
		entries = {
			{
				icon = "Aura",
				name = "Any aura",
				text = "Kill the carrier first. Hushed turns its aura off: Jinx Sigil, Jinx Book",
			},
			{
				icon = "Dazed",
				name = "Jamming",
				text = "Slows your defenses nearby and hits them. Keep repairs handy, burst it down",
			},
			{
				icon = "Heart",
				name = "Mending",
				text = "Heals the pack. Big single hits beat it better than chip damage",
			},
			{
				icon = "Shield",
				name = "Warding",
				text = "Shields the enemies around it. Pull them apart, or Hush the carrier",
			},
			{
				icon = "Speed",
				name = "Swift",
				text = "The pack runs faster. Slow them early and place traps deeper in the lane",
			},
			{
				icon = "Hurt",
				name = "Gloom",
				text = "Weakens players close to it. Fight the carrier from range with towers",
			},
		},
	},
	{
		title = "ON THE MOVE",
		icons = {},
		entries = {
			{
				icon = "Flying",
				name = "Flying",
				text = "Floats over floor traps. Hit one to ground it; walls, ceilings and towers reach them",
			},
			{
				icon = "Ranged",
				name = "Ranged",
				text = "Shoots from afar. Put a Decoy Dummy in front of them, or use towers",
			},
			{
				icon = "Caster",
				name = "Casters",
				text = "They ignore Decoys. Hit them first with towers; Hushed stops their auras",
			},
			{
				icon = "Skull",
				name = "Swarms",
				text = "Many small enemies. Area traps, wide swings and knocks into pits clear them cheaply",
			},
		},
	},
}

-- `height`: its entries' (ENTRY_HEIGHT when nil).
-- `odds`: the daily box's odds (BoxOddsList) instead of groups.
-- `binder`: the threads' binder (ThreadBinder) instead of groups.
local TABS: { { name: string, groups: { Group }, height: number?, odds: boolean?, binder: boolean? } } = {
	{ name = "Icons", groups = ICONS },
	{ name = "Statuses", groups = STATUSES },
	{ name = "Combos", groups = COMBOS, height = COMBO_HEIGHT },
	{ name = "Enemies", groups = ENEMIES },
	{ name = "Forms", groups = FORMS },
	{ name = "Threads", groups = {}, binder = true },
	{ name = "Strategies", groups = STRATEGIES },
	{ name = "Odds", groups = {}, odds = true },
}

local CodexMenu = {}

local gui: ScreenGui? = nil
local opened: ((boolean) -> ())? = nil
local showTab: (index: number) -> () = function() end

-- Icon `kind` as an entry: its name and line (IconInfo).
local function entryOf(kind: string): Entry
	local info = IconInfo.get(kind)
	return { icon = kind, name = IconInfo.name(kind), text = if info then info.text else "" }
end

-- Every icon entry the Codex lists, statuses included (tests: each icon has a drawing and a meaning).
function CodexMenu.entries(): { Entry }
	local all = {}
	for _, tab in TABS do
		for _, group in tab.groups do
			for _, kind in group.icons do
				table.insert(all, entryOf(kind))
			end
			local codex = group.codex
			if codex and codex.tab == "Statuses" then
				for _, id in codex.ids do
					table.insert(all, entryOf(id))
				end
			elseif codex and codex.tab == "Combos" then
				for _, id in codex.ids do
					local recipe = CodexRules.recipe(id)
					for _, kind in { recipe.icon, table.unpack(recipe.inputs) } do
						table.insert(all, entryOf(kind))
					end
				end
			end
			local own: { Entry } = group.entries or {}
			for _, entry in own do
				table.insert(all, entry)
			end
		end
	end
	return all
end

-- An entry's glass tile, named `name`.
local function makeTile(list: Instance, name: string): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	Ui.fill(frame, COLOR.WoodLight)
	frame.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = frame
	frame.Parent = list
	return frame
end

-- An entry's name and line labels, their left edge at `textX`, the line at `textY` (24 when nil) down to its tile's
-- bottom (`height`, ENTRY_HEIGHT when nil).
local function makeText(frame: Frame, textX: number, textY: number?, height: number?): (TextLabel, TextLabel)
	local name = Ui.label(frame, "Name", "", "Body")
	name.Position = UDim2.fromOffset(textX, 4)
	name.Size = UDim2.new(1, -textX - Ui.PAD, 0, 20)
	name.TextXAlignment = Enum.TextXAlignment.Left
	local y = textY or 24
	local text = Ui.label(frame, "Text", "", "Small")
	text.Position = UDim2.fromOffset(textX, y)
	text.Size = UDim2.new(1, -textX - Ui.PAD, 0, (height or ENTRY_HEIGHT) - y - 4)
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.TextYAlignment = Enum.TextYAlignment.Top
	return name, text
end

-- One entry: its icon, name and line, on a glass tile.
local function makeEntry(list: Instance, entry: Entry): Frame
	local frame = makeTile(list, entry.name)
	local icon = Icons.make(frame, entry.icon :: any, ICON)
	icon.Position = UDim2.new(0, Ui.PAD + ICON / 2, 0.5, 0)
	local name, text = makeText(frame, ICON + 2 * Ui.PAD)
	name.Text = entry.name
	text.Text = entry.text
	return frame
end

-- A found form's line: a trap's family and surfaces, or a weapon's kind.
local function formLine(id: string): string
	local defense = (Config.DEFENSES :: any)[id] :: Types.DefenseStats?
	if defense then
		return `{IconInfo.name(defense.family)} trap, on the {BuildRules.surfaceText(defense)}. Hold for more`
	end
	return `{if WeaponRules.isMelee(id) then "Melee" else "Ranged"} weapon. Hold for more`
end

-- A combo's recipe row at (`x`, RECIPE_Y) in `frame`: its inputs joined by "+", then "=" and the statuses a
-- surface gives.
local function makeRecipe(frame: Frame, recipe: CodexRules.Recipe, x: number)
	local row = Instance.new("Frame")
	row.Name = "Recipe"
	row.BackgroundTransparency = 1
	row.Position = UDim2.fromOffset(x, RECIPE_Y)
	row.Size = UDim2.new(1, -x - Ui.PAD, 0, RECIPE_ICON)
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 4)
	list.Parent = row
	local order = 0
	local function add(item: GuiObject)
		order += 1
		item.LayoutOrder = order
		item.Parent = row
	end
	local function icon(kind: string)
		local made = Instance.new("Frame")
		made.Name = `{kind}Icon`
		made.BackgroundTransparency = 1
		made.Size = UDim2.fromOffset(RECIPE_ICON, RECIPE_ICON)
		Icons.paint(made, kind :: any)
		add(made)
	end
	local function sign(text: string)
		local label = Ui.label(row, "Sign", text, "Body")
		label.Size = UDim2.fromOffset(12, RECIPE_ICON)
		label.TextColor3 = COLOR.Brass
		add(label)
	end
	for at, kind in recipe.inputs do
		if at > 1 then
			sign("+")
		end
		icon(kind)
	end
	if #recipe.gives > 0 then
		sign("=")
		for _, kind in recipe.gives do
			icon(kind)
		end
	end
	row.Parent = frame
end

-- A Codex entry found by playing: `paint` shows it found or as "???", building its picture the first time.
type CodexEntry = { frame: Frame, key: string, paint: (found: boolean) -> () }

local function makeCodexEntry(list: Instance, tab: CodexRules.Tab, id: string): CodexEntry
	local key = CodexRules.key(tab, id)
	local frame = makeTile(list, key)
	local drawn = tab == "Statuses" or tab == "Combos" or tab == "Threads"
	local size = if drawn then ICON else PICTURE
	local holder = Instance.new("Frame")
	holder.Name = "Picture"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0, 0.5)
	holder.Position = UDim2.new(0, Ui.PAD, 0.5, 0)
	holder.Size = UDim2.fromOffset(size, size)
	holder.Parent = frame
	local recipe = if tab == "Combos" then CodexRules.recipe(id) else nil
	local textY = if recipe then RECIPE_Y + RECIPE_ICON + 2 else nil
	local name, text = makeText(frame, size + 2 * Ui.PAD, textY, if recipe then COMBO_HEIGHT else nil)
	if recipe then
		makeRecipe(frame, recipe, size + 2 * Ui.PAD)
	end
	local reward = Icons.tag(frame, "Reward", "Small")
	reward.frame.AnchorPoint = Vector2.new(1, 0)
	reward.frame.Position = UDim2.new(1, -Ui.PAD, 0, 4)
	reward.set("Cog", `+{CodexRules.cogs(key)}`)
	reward.label.TextColor3 = COLOR.Brass
	-- A found Setup form's tag, where the reward was.
	local defense = if tab == "Forms" then (Config.DEFENSES :: any)[id] :: Types.DefenseStats? else nil
	local setup = if defense and defense.setup then Icons.tag(frame, "Setup", "Small") else nil
	if setup then
		setup.frame.AnchorPoint = Vector2.new(1, 0)
		setup.frame.Position = UDim2.new(1, -Ui.PAD, 0, 4)
		setup.set("Setup", IconInfo.name("Setup"))
		setup.frame.Visible = false
	end
	local view: ViewportFrame? = nil
	local icon: Frame? = nil
	local shown: boolean? = nil
	local function paint(found: boolean)
		if not drawn and not view then
			local made = Thumbnail.new(holder)
			made.Size = UDim2.fromScale(1, 1)
			if tab == "Enemies" then
				local kind: Types.EnemyKind = CodexRules.ENEMY_KINDS[id] :: any
				local stats = Config.ENEMIES[kind]
				local spell = stats.spells and (Config.SPELLS :: any)[stats.spells[1]] :: Types.SpellStats?
				Thumbnail.showModel(made, EnemyLook.build(kind, kind, stats, spell and spell.color).model, ENEMY_LOOK)
			else
				Thumbnail.show(made, id)
			end
			view = made
		end
		if found == shown then
			return
		end
		shown = found
		if drawn then
			if icon then
				icon:Destroy()
			end
			local thread = if tab == "Threads" then (Config.PERKS :: any)[id] :: Types.PerkStats else nil
			local own = if recipe
				then recipe.icon
				elseif thread then (if thread.applies == "You" then "Boon" else thread.kind)
				else id
			local made = Icons.make(holder, (if found then own else "Lock") :: any, ICON)
			made.Position = UDim2.fromScale(0.5, 0.5)
			icon = made
		elseif view then
			view.ImageColor3 = if found then Color3.new(1, 1, 1) else Color3.new(0, 0, 0)
			view.ImageTransparency = if found then 0 else 0.35
		end
		if found then
			name.Text = CodexRules.name(key)
			text.Text = if tab == "Enemies"
				then CodexRules.ENEMIES[id].text
				elseif tab == "Forms" then formLine(id)
				elseif tab == "Combos" then CodexRules.comboText(id)
				elseif tab == "Threads" then (Config.PERKS :: any)[id].line
				else entryOf(id).text
		else
			name.Text = "???"
			text.Text = HINTS[tab]
		end
		name.TextColor3 = if found then COLOR.Cream else COLOR.Brass
		reward.frame.Visible = not found
		if setup then
			setup.frame.Visible = found
		end
		frame:SetAttribute("Form", if found and tab == "Forms" then id else nil)
	end
	return { frame = frame, key = key, paint = paint }
end

-- What a thread goes on, in a few words.
local function threadTarget(stats: Types.PerkStats): string
	local names = {}
	local weapons: { Types.WeaponId } = stats.weapons or {}
	local forms: { Types.DefenseId } = stats.forms or {}
	for _, weapon in weapons do
		table.insert(names, Config.WEAPONS[weapon].displayName)
	end
	for _, form in forms do
		table.insert(names, Config.DEFENSES[form].displayName)
	end
	if #names > 0 then
		return table.concat(names, ", ")
	end
	return if stats.applies == "You"
		then "For you"
		elseif stats.applies == "Trap" then "Traps"
		elseif stats.applies == "Weapon" then "Weapons"
		else "Traps and weapons"
end

-- Thread `id` as a binder item, `found` or not.
local function threadItem(id: string, found: boolean): ThreadBinder.Item
	local stats = (Config.PERKS :: any)[id] :: Types.PerkStats
	return {
		card = { perk = id, form = if stats.forms then stats.forms[1] else nil },
		found = found,
		target = threadTarget(stats),
		slot = "",
		weapon = if stats.weapons then stats.weapons[1] else nil,
	}
end

-- Builds the Codex, closed. Call once.
function CodexMenu.start(options: Options?)
	opened = options and options.onOpen
	local screen = Ui.screen("Codex", ORDER)
	screen.Enabled = false
	local panel = Ui.menu(screen, "Codex", "CODEX")
	Icons.menuIcon(panel, "Codex")
	Ui.scaled(panel)
	local close = Ui.closeButton(panel)
	close.Activated:Connect(function()
		CodexMenu.setOpen(false)
	end)

	-- Per tab: its button, list, group titles and entries, and its groups found by playing (by group index) with
	-- their entries.
	type TabView = {
		button: TextButton,
		list: ScrollingFrame,
		titles: { TextLabel },
		entries: { { Frame } },
		codex: { [number]: { group: CodexRules.Group, entries: { CodexEntry } } },
		height: number,
		odds: BoxOddsList.List?,
		-- The Threads tab: its binder and its index tabs.
		binder: ThreadBinder.Binder?,
		sections: { TextButton }?,
	}
	local views: { TabView } = {}
	local current = 1
	-- The Threads binder's index tab shown, and what repaints it (set once the tabs are built).
	local threadSection = 1
	local refreshThreads: () -> () = function() end
	local player = Players.LocalPlayer
	-- The tab row runs from PAD to the X (TOUCH wide, PAD in from the right): each tab its name's width, plus an
	-- equal share of what's left.
	local names: { number } = {}
	local spare = LoadoutMenu.SIZE.X - 2 * Ui.PAD - Ui.TOUCH - #TABS * Ui.GAP
	for at, tab in TABS do
		names[at] = TextService:GetTextSize(tab.name, Ui.TEXT.Small, Ui.FONT, Vector2.new(1000, 100)).X + 2 * TAB_MARGIN
		spare -= names[at]
	end
	local tabX = Ui.PAD
	for at, tab in TABS do
		local width = math.floor(names[at] + math.max(spare, 0) / #TABS)
		local button = Ui.button(panel, tab.name, tab.name, "Small")
		button.Position = UDim2.fromOffset(tabX, Ui.TAB_Y)
		button.Size = UDim2.fromOffset(width, Ui.TOUCH)
		tabX += width + Ui.GAP
		local padding = button:FindFirstChildOfClass("UIPadding") :: UIPadding
		padding.PaddingLeft = UDim.new(0, TAB_MARGIN)
		padding.PaddingRight = UDim.new(0, TAB_MARGIN)
		local odds = if tab.odds then BoxOddsList.new(panel, `{tab.name}List`) else nil
		local list = if odds then odds.list else Ui.scroller(panel, `{tab.name}List`)
		list.Position = UDim2.fromOffset(if odds then Ui.PAD else 0, Ui.TAB_HEADER)
		local view: TabView = {
			button = button,
			list = list,
			titles = {},
			entries = {},
			codex = {},
			height = tab.height or ENTRY_HEIGHT,
			odds = odds,
		}
		if tab.binder then
			list.ScrollingEnabled = false
			local binder =
				ThreadBinder.new(list, "Binder", `Get it on a perk card in a run. +{Config.CODEX.threadCogs} Cogs`)
			view.binder = binder
			local sections: { TextButton } = {}
			for index, section in THREAD_SECTIONS do
				local chip = Ui.button(list, `Section{index}`, "", "Small")
				local icon = Icons.make(chip, section.icon :: any, 26)
				icon.Position = UDim2.new(0, 17, 0.5, 0)
				local word = Ui.label(chip, "Word", section.word, "Small")
				word.Position = UDim2.fromOffset(34, 0)
				word.Size = UDim2.new(1, -38, 1, 0)
				word.TextXAlignment = Enum.TextXAlignment.Left
				chip.Activated:Connect(function()
					threadSection = index
					binder.first()
					refreshThreads()
				end)
				table.insert(sections, chip)
			end
			view.sections = sections
		end
		for index, group in tab.groups do
			local title = Ui.label(list, `Group{index}`, group.title, "Small")
			title.TextXAlignment = Enum.TextXAlignment.Left
			title.TextColor3 = COLOR.Brass
			view.titles[index] = title
			view.entries[index] = {}
			for _, kind in group.icons do
				table.insert(view.entries[index], makeEntry(list, entryOf(kind)))
			end
			local own: { Entry } = group.entries or {}
			for _, entry in own do
				table.insert(view.entries[index], makeEntry(list, entry))
			end
			local codex = group.codex
			if codex then
				local found = { group = codex, entries = {} }
				for _, id in codex.ids do
					local entry = makeCodexEntry(list, codex.tab, id)
					table.insert(found.entries, entry)
					table.insert(view.entries[index], entry.frame)
				end
				view.codex[index] = found
			end
		end
		button.Activated:Connect(function()
			showTab(at)
		end)
		views[at] = view
	end

	-- The Threads tab: each index tab's finds, the shown one's threads in the binder.
	refreshThreads = function()
		for _, view in views do
			local binder = view.binder
			if not binder then
				continue
			end
			local found = CodexRules.decode(player:GetAttribute(CodexRules.ATTR.Found))
			local items: { ThreadBinder.Item } = {}
			local sections: { TextButton } = view.sections or {}
			for index, chip in sections do
				local group = THREAD_GROUPS[index].codex :: CodexRules.Group
				local have = 0
				for _, id in group.ids do
					local isFound = table.find(found, CodexRules.key("Threads", id)) ~= nil
					have += if isFound then 1 else 0
					if index == threadSection then
						table.insert(items, threadItem(id, isFound))
					end
				end
				local word = chip:FindFirstChild("Word") :: TextLabel
				word.Text = `{THREAD_SECTIONS[index].word} {have}/{#group.ids}`
				Ui.select(chip, index == threadSection)
				word.TextColor3 = if index == threadSection then COLOR.Ink else COLOR.Cream
			end
			binder.set(items, { set = { threads = {}, specs = {}, boons = {} }, dares = {} })
		end
	end

	-- Paints the shown tab's found-by-playing entries and their groups' counts (only the shown tab's, so its
	-- models are built the first time it shows).
	local function refresh()
		local view = views[current]
		if view and view.binder then
			refreshThreads()
			return
		end
		if not view or next(view.codex) == nil then
			return
		end
		local found = CodexRules.decode(player:GetAttribute(CodexRules.ATTR.Found))
		for index, codex in view.codex do
			local have = 0
			for _, entry in codex.entries do
				local isFound = table.find(found, entry.key) ~= nil
				have += if isFound then 1 else 0
				entry.paint(isFound)
			end
			view.titles[index].Text = `{codex.group.title}   {have}/{#codex.entries}`
		end
	end
	player:GetAttributeChangedSignal(CodexRules.ATTR.Found):Connect(function()
		if screen.Enabled then
			refresh()
		end
	end)

	showTab = function(index: number)
		current = index
		for at, view in views do
			view.list.Visible = at == index
			view.list.CanvasPosition = Vector2.zero
			Ui.select(view.button, at == index)
		end
		if screen.Enabled then
			refresh()
		end
	end
	showTab(1)

	-- Lays it out `size` panel pixels big: two columns of entries under each group's title.
	local function layout(size: Vector2)
		local each = (size.X - 3 * Ui.PAD - Ui.GAP) / 2
		for _, view in views do
			local odds = view.odds
			if odds then
				view.list.Size = UDim2.fromOffset(size.X - Ui.PAD, size.Y - Ui.TAB_HEADER - Ui.PAD)
				odds.refresh(size.X - Ui.PAD)
				continue
			end
			local binder = view.binder
			if binder then
				local height = size.Y - Ui.TAB_HEADER - Ui.PAD
				view.list.Size = UDim2.fromOffset(size.X, height)
				view.list.CanvasSize = UDim2.fromOffset(0, 0)
				local sections: { TextButton } = view.sections or {}
				for index, chip in sections do
					Ui.placeInRow(chip, size.X, index, #sections, 0, Ui.TOUCH)
				end
				binder.frame.Position = UDim2.fromOffset(Ui.PAD, Ui.TOUCH + Ui.GAP)
				binder.layout(Vector2.new(size.X - 2 * Ui.PAD, height - Ui.TOUCH - Ui.GAP))
				continue
			end
			view.list.Size = UDim2.fromOffset(size.X, size.Y - Ui.TAB_HEADER - Ui.PAD)
			local y = 0
			for index, title in view.titles do
				title.Position = UDim2.fromOffset(Ui.PAD, y)
				title.Size = UDim2.fromOffset(size.X - 3 * Ui.PAD, GROUP_HEIGHT)
				y += GROUP_HEIGHT
				for at, frame in view.entries[index] do
					local column, row = (at - 1) % 2, (at - 1) // 2
					frame.Position =
						UDim2.fromOffset(Ui.PAD + column * (each + Ui.GAP), y + row * (view.height + Ui.GAP))
					frame.Size = UDim2.fromOffset(each, view.height)
				end
				y += math.ceil(#view.entries[index] / 2) * (view.height + Ui.GAP) + Ui.GAP
			end
			view.list.CanvasSize = UDim2.fromOffset(0, y)
		end
	end
	layout(LoadoutMenu.SIZE)
	Ui.fullScreen(panel, layout, LoadoutMenu.SIZE)

	screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = screen
end

function CodexMenu.setOpen(open: boolean)
	local screen = gui
	if not screen or screen.Enabled == open then
		return
	end
	screen.Enabled = open
	Sounds.menu(open)
	if open then
		showTab(1)
	end
	if opened then
		opened(open)
	end
end

function CodexMenu.isOpen(): boolean
	return gui ~= nil and gui.Enabled
end

return CodexMenu

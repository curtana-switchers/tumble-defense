--!strict
-- Client only, used by both places (the match opens it from its menu): the Codex, what every icon means (names
-- and lines from IconInfo, as the tooltips). Three tabs in the header row left of the X: Icons (money, families,
-- stats, perk conditions, shop, match, progress, match stats, perks, menus), Statuses (all 17, by what they do)
-- and Enemies (traits and kinds); each a scrolling list of groups of entries in two columns, each an icon, its
-- name and a line. The shop's size (Ui.fullScreen, LoadoutMenu.SIZE) over a backdrop, the X inside its corner.
local Players = game:GetService("Players")

local IconInfo = require(script.Parent.IconInfo)
local Icons = require(script.Parent.Icons)
local LoadoutMenu = require(script.Parent.LoadoutMenu)
local Sounds = require(script.Parent.Sounds)
local Ui = require(script.Parent.Ui)

export type Options = {
	-- The Codex opened or closed (the match frees the cursor while it's open).
	onOpen: ((open: boolean) -> ())?,
}

type Entry = { icon: Icons.Kind, name: string, text: string }
type Group = { title: string, icons: { string } }

local COLOR = Ui.COLOR
-- Over the match menu (7), under the confirm box.
local ORDER = 9
local GROUP_HEIGHT = 22
local ENTRY_HEIGHT = 58
local ICON = 36
local TAB_WIDTH = 116

-- Each group's icons, their names and lines from IconInfo.
local ICONS: { Group } = {
	{ title = "MONEY", icons = { "Coin", "Cog" } },
	{
		title = "TRAP FAMILIES",
		icons = { "Kinetic", "Elemental", "Rune", "Sentry", "Ricochet", "Barricade", "Mechanical" },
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
	{ title = "SHOP", icons = { "Place", "Swap", "Preview", "Dice" } },
	{
		title = "MATCH",
		icons = { "Core", "Wave", "Trophy", "Upgrade", "Repair", "Sell", "Tier", "Broken", "Dazed", "Player" },
	},
	{
		title = "PROGRESS",
		icons = { "Xp", "Level", "Star", "EmblemBronze", "EmblemSilver", "EmblemGold", "EmblemCrown" },
	},
	{
		title = "MATCH STATS",
		icons = { "Slam", "Juggle", "Pit", "Combo", "Status", "Control", "Assist", "Down", "Hurt" },
	},
	{ title = "PERKS", icons = { "Technique", "Infusion", "Synergy", "Specialization", "Boon", "Dare" } },
	{
		title = "MENUS",
		icons = {
			"Chest",
			"Gift",
			"Lock",
			"Medal",
			"Palette",
			"Calendar",
			"Season",
			"Map",
			"Chart",
			"Loadout",
			"Menu",
			"Gear",
		},
	},
}

local STATUSES: { Group } = {
	{ title = "HELD", icons = { "Frozen", "Electrocuted", "Shocked", "Rooted", "Staggered" } },
	{ title = "HURT OVER TIME", icons = { "Burning", "Bruised", "Scalded" } },
	{ title = "SLOWED", icons = { "Chilled", "Slowed", "Tarred" } },
	{ title = "WEAKENED", icons = { "Rusted", "Exposed", "Weakened", "Hushed", "Wet", "Slippery" } },
}

local ENEMIES: { Group } = {
	{ title = "TRAITS", icons = { "Elite", "Boss", "Armor", "Aura", "Marked", "Bounty" } },
	{ title = "KINDS", icons = { "Skull", "Caster", "Ranged", "Flying", "Big", "Airborne", "LowHp" } },
}

local TABS: { { name: string, groups: { Group } } } = {
	{ name = "Icons", groups = ICONS },
	{ name = "Statuses", groups = STATUSES },
	{ name = "Enemies", groups = ENEMIES },
}

local CodexMenu = {}

local gui: ScreenGui? = nil
local opened: ((boolean) -> ())? = nil
local showTab: (index: number) -> () = function() end

-- Icon `kind` as an entry: its name and line (IconInfo).
local function entryOf(kind: string): Entry
	local info = IconInfo.get(kind)
	return { icon = kind :: any, name = IconInfo.name(kind), text = if info then info.text else "" }
end

-- Every entry the Codex lists (tests: each icon has a drawing and a meaning).
function CodexMenu.entries(): { Entry }
	local all = {}
	for _, tab in TABS do
		for _, group in tab.groups do
			for _, kind in group.icons do
				table.insert(all, entryOf(kind))
			end
		end
	end
	return all
end

-- One entry: its icon, name and line, on a light wood tile.
local function makeEntry(list: Instance, entry: Entry): Frame
	local frame = Instance.new("Frame")
	frame.Name = entry.name
	frame.BackgroundColor3 = COLOR.WoodLight
	frame.BackgroundTransparency = 0.3
	frame.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = frame
	local icon = Icons.make(frame, entry.icon, ICON)
	icon.Position = UDim2.new(0, Ui.PAD + ICON / 2, 0.5, 0)
	local textX = ICON + 2 * Ui.PAD
	local name = Ui.label(frame, "Name", entry.name, "Body")
	name.Position = UDim2.fromOffset(textX, 4)
	name.Size = UDim2.new(1, -textX - Ui.PAD, 0, 20)
	name.TextXAlignment = Enum.TextXAlignment.Left
	local text = Ui.label(frame, "Text", entry.text, "Small")
	text.Position = UDim2.fromOffset(textX, 24)
	text.Size = UDim2.new(1, -textX - Ui.PAD, 0, ENTRY_HEIGHT - 28)
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.TextYAlignment = Enum.TextYAlignment.Top
	frame.Parent = list
	return frame
end

-- Builds the Codex, closed. Call once.
function CodexMenu.start(options: Options?)
	opened = options and options.onOpen
	local screen = Ui.screen("Codex", ORDER)
	screen.Enabled = false
	local panel = Ui.menu(screen, "Codex", "CODEX")
	Ui.scaled(panel)
	local close = Ui.closeButton(panel)
	close.Activated:Connect(function()
		CodexMenu.setOpen(false)
	end)

	-- Per tab: its button, list, group titles and entries.
	type TabView = { button: TextButton, list: ScrollingFrame, titles: { TextLabel }, entries: { { Frame } } }
	local views: { TabView } = {}
	for at, tab in TABS do
		local button = Ui.button(panel, tab.name, tab.name)
		button.Position = UDim2.fromOffset(Ui.PAD + (at - 1) * (TAB_WIDTH + Ui.GAP), Ui.TAB_Y)
		button.Size = UDim2.fromOffset(TAB_WIDTH, Ui.TOUCH)
		local list = Ui.scroller(panel, `{tab.name}List`)
		list.Position = UDim2.fromOffset(0, Ui.TAB_HEADER)
		local view: TabView = { button = button, list = list, titles = {}, entries = {} }
		for index, group in tab.groups do
			local title = Ui.label(list, `Group{index}`, group.title, "Small")
			title.TextXAlignment = Enum.TextXAlignment.Left
			title.TextColor3 = COLOR.Brass
			view.titles[index] = title
			view.entries[index] = {}
			for _, kind in group.icons do
				table.insert(view.entries[index], makeEntry(list, entryOf(kind)))
			end
		end
		button.Activated:Connect(function()
			showTab(at)
		end)
		views[at] = view
	end
	showTab = function(index: number)
		for at, view in views do
			view.list.Visible = at == index
			view.list.CanvasPosition = Vector2.zero
			Ui.highlight(view.button, at == index)
		end
	end
	showTab(1)

	-- Lays it out `size` panel pixels big: two columns of entries under each group's title.
	local function layout(size: Vector2)
		local each = (size.X - 3 * Ui.PAD - Ui.GAP) / 2
		for _, view in views do
			view.list.Size = UDim2.fromOffset(size.X, size.Y - Ui.TAB_HEADER - Ui.PAD)
			local y = 0
			for index, title in view.titles do
				title.Position = UDim2.fromOffset(Ui.PAD, y)
				title.Size = UDim2.fromOffset(size.X - 3 * Ui.PAD, GROUP_HEIGHT)
				y += GROUP_HEIGHT
				for at, frame in view.entries[index] do
					local column, row = (at - 1) % 2, (at - 1) // 2
					frame.Position =
						UDim2.fromOffset(Ui.PAD + column * (each + Ui.GAP), y + row * (ENTRY_HEIGHT + Ui.GAP))
					frame.Size = UDim2.fromOffset(each, ENTRY_HEIGHT)
				end
				y += math.ceil(#view.entries[index] / 2) * (ENTRY_HEIGHT + Ui.GAP) + Ui.GAP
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

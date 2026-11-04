--!strict
-- Client only, used by both places (the match opens it from its menu): the Codex, what every icon means. Groups of
-- entries in two columns, each an icon, its name and a line; the shop's size (Ui.fullScreen, LoadoutMenu.SIZE)
-- over a backdrop, the X inside its corner. More tabs (enemies, weapons ...) may come later.
local Players = game:GetService("Players")

local Icons = require(script.Parent.Icons)
local LoadoutMenu = require(script.Parent.LoadoutMenu)
local Ui = require(script.Parent.Ui)

export type Options = {
	-- The Codex opened or closed (the match frees the cursor while it's open).
	onOpen: ((open: boolean) -> ())?,
}

type Entry = { icon: Icons.Kind, name: string, text: string }

local COLOR = Ui.COLOR
-- Over the match menu (7), under the confirm box.
local ORDER = 9
local GROUP_HEIGHT = 22
local ENTRY_HEIGHT = 58
local ICON = 36

local GROUPS: { { title: string, entries: { Entry } } } = {
	{
		title = "MONEY",
		entries = {
			{ icon = "Coin", name = "Coins", text = "Spent this match on traps, upgrades and the shop" },
			{ icon = "Cog", name = "Cogs", text = "Kept between matches; unlock forms in the lobby" },
		},
	},
	{
		title = "TRAP FAMILIES",
		entries = {
			{ icon = "Kinetic", name = "Kinetic", text = "Moves enemies: launches, swings and knocks" },
			{ icon = "Elemental", name = "Elemental", text = "Fire, frost and storms that burn, chill or soak" },
			{ icon = "Rune", name = "Rune", text = "Glyphs on the floor that trigger under enemies" },
			{ icon = "Sentry", name = "Sentry", text = "Towers that shoot enemies in range" },
			{ icon = "Barricade", name = "Barricade", text = "Blocks the way; enemies walk around it" },
			{ icon = "Mechanical", name = "Mechanical", text = "Contraptions: wheels, crushers and machines" },
		},
	},
	{
		title = "STATS",
		entries = {
			{ icon = "Damage", name = "Damage", text = "Damage per hit" },
			{ icon = "Clock", name = "Cooldown", text = "Time between attacks or hits; less is faster" },
			{ icon = "Range", name = "Range", text = "How far it reaches or shoots" },
			{ icon = "Knockback", name = "Knockback", text = "How far a hit shoves enemies" },
			{ icon = "Launch", name = "Launch", text = "How high a hit throws enemies" },
			{ icon = "Heart", name = "Health", text = "How much a defense can take" },
			{ icon = "Swing", name = "Swing width", text = "How wide a swing reaches" },
			{ icon = "Pierce", name = "Pierce", text = "Enemies one shot goes through" },
			{ icon = "Bounces", name = "Bounces", text = "Enemies a throw bounces on to" },
			{ icon = "Area", name = "Area", text = "Blast or puddle size" },
			{ icon = "Chain", name = "Chain", text = "How far lightning or a hit jumps on" },
			{ icon = "Stacks", name = "Stacks", text = "Status stacks each hit adds" },
			{ icon = "Volley", name = "Volley", text = "Arrows per volley" },
		},
	},
	{
		title = "SHOP",
		entries = {
			{ icon = "Place", name = "Place cost", text = "What a trap costs each time you place it" },
			{ icon = "Swap", name = "Swap", text = "A bought weapon replaces the one you hold" },
			{ icon = "Preview", name = "Preview", text = "Not unlocked yet: yours for this run only" },
			{ icon = "Dice", name = "Reroll", text = "New offers in the shop" },
		},
	},
	{
		title = "MATCH",
		entries = {
			{ icon = "Core", name = "Core", text = "Defend it: the run is lost when it breaks" },
			{ icon = "Heart", name = "HP", text = "Your health" },
			{ icon = "Wave", name = "Wave", text = "The wave you're on" },
			{ icon = "Skull", name = "Enemies", text = "Enemies left, or defeated" },
			{ icon = "Clock", name = "Time", text = "Build time left, or how long the run took" },
			{ icon = "Trophy", name = "Score", text = "The team's score" },
			{ icon = "Upgrade", name = "Upgrade", text = "Raise a defense to its next tier" },
			{ icon = "Repair", name = "Repair", text = "Fix a damaged or broken defense" },
			{ icon = "Sell", name = "Sell", text = "Sell a defense for some coins back" },
		},
	},
	{
		title = "PERKS",
		entries = {
			{ icon = "Technique", name = "Technique", text = "Weapon: changes how you attack" },
			{ icon = "Infusion", name = "Infusion", text = "Weapon: your attacks add fire, ice and more" },
			{ icon = "Synergy", name = "Synergy", text = "Weapon: stronger against wet, chilled or burning foes" },
			{ icon = "Specialization", name = "Specialization", text = "A trap you placed works differently" },
			{ icon = "Boon", name = "Boon", text = "For you this run: speed, toughness or coins" },
			{ icon = "Dare", name = "Dare", text = "Harder waves for the whole team, for a reward" },
		},
	},
	{
		title = "MENUS",
		entries = {
			{ icon = "Gift", name = "Reward track", text = "What each account level pays" },
			{ icon = "Lock", name = "Unlocks", text = "Unlock weapons and traps for good" },
			{ icon = "Medal", name = "Awards", text = "Achievements and titles" },
			{ icon = "Calendar", name = "Daily", text = "Today's goals and your login streak" },
			{ icon = "Chart", name = "Stats", text = "Your runs and your last match" },
			{ icon = "Loadout", name = "Loadout", text = "Your weapon and starter traps" },
			{ icon = "Menu", name = "Menu", text = "Perks, stats, the Codex and surrender" },
			{ icon = "Gear", name = "Settings", text = "Sound, UI size and more" },
		},
	},
}

local CodexMenu = {}

local gui: ScreenGui? = nil
local opened: ((boolean) -> ())? = nil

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
	local intro = Ui.label(panel, "Intro", "What each icon means", "Heading")
	intro.Position = UDim2.fromOffset(Ui.PAD + 4, Ui.PAD)
	intro.TextXAlignment = Enum.TextXAlignment.Left
	local list = Ui.scroller(panel, "List")
	list.Position = UDim2.fromOffset(0, Ui.HEADER)

	local titles: { TextLabel } = {}
	local entries: { { Frame } } = {}
	for index, group in GROUPS do
		local title = Ui.label(list, `Group{index}`, group.title, "Small")
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.TextColor3 = COLOR.Brass
		titles[index] = title
		entries[index] = {}
		for _, entry in group.entries do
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
			table.insert(entries[index], frame)
		end
	end

	-- Lays it out `size` panel pixels big: two columns of entries under each group's title.
	local function layout(size: Vector2)
		intro.Size = UDim2.fromOffset(size.X - 2 * Ui.PAD - Ui.TOUCH - 2 * Ui.GAP, Ui.TOUCH)
		list.Size = UDim2.fromOffset(size.X, size.Y - Ui.HEADER - Ui.PAD)
		local each = (size.X - 3 * Ui.PAD - Ui.GAP) / 2
		local y = 0
		for index, title in titles do
			title.Position = UDim2.fromOffset(Ui.PAD, y)
			title.Size = UDim2.fromOffset(size.X - 3 * Ui.PAD, GROUP_HEIGHT)
			y += GROUP_HEIGHT
			for at, frame in entries[index] do
				local column, row = (at - 1) % 2, (at - 1) // 2
				frame.Position = UDim2.fromOffset(Ui.PAD + column * (each + Ui.GAP), y + row * (ENTRY_HEIGHT + Ui.GAP))
				frame.Size = UDim2.fromOffset(each, ENTRY_HEIGHT)
			end
			y += math.ceil(#entries[index] / 2) * (ENTRY_HEIGHT + Ui.GAP) + Ui.GAP
		end
		list.CanvasSize = UDim2.fromOffset(0, y)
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
	local list = screen:FindFirstChild("List", true) :: ScrollingFrame?
	if open and list then
		list.CanvasPosition = Vector2.zero
	end
	if opened then
		opened(open)
	end
end

function CodexMenu.isOpen(): boolean
	return gui ~= nil and gui.Enabled
end

return CodexMenu

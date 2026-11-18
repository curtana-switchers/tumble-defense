--!strict
-- In the build phase, the build menu and placement (the coin counter is MatchHud's). Aiming always uses the
-- crosshair at screen center. C opens the shop's Loadout tab, anywhere (ShopMenu:
-- weapon and starter traps, LoadoutRules.swapCost); in the Studio sandbox they open the loadout menu instead
-- (LoadoutMenu, every weapon and trap) and free the cursor (CameraController.setMenuOpen); C again, its Close
-- button, leaving the build phase or another menu closing it (ShopMenu) closes it. While it or the shop is open,
-- number keys and slot buttons don't pick a defense: a toast (Ui.toast) says to close it first. Opening the shop
-- puts away the defense being placed.
-- The menu lists the loadout's trap slots (LoadoutRules.slotAttr), then the defenses always in it (the Barricade, key
-- G; its tile also holds the mounts `under` it, Stone Wall and Canopy: G or a tap again steps to the next, and after the
-- last puts it away). Grids follow the server's as mounts add, shut and drop theirs; wall and ceiling traps aim at
-- mounts' faces, and a mount holding traps sells with them after a confirm (each trap's coins to its owner). Pick a defense (button or key) and a
-- see-through preview (with an arrow over it for a defense that pushes the way it faces) snaps to the grid
-- under the crosshair: green
-- where it fits, yellow where its reach misses every enemy lane (still placeable), red with the reason where
-- not; the cells enemies walk over are tinted meanwhile, and the defense's zone (DefenseRules.zone) shows in the
-- same color. A wall trap whose zone stays above the enemies counts as missing too. Left mouse places (RequestPlaceDefense), R turns it
-- (Shift+R back), Q or the same key again puts it away. A `line` defense (Barricade) can be dragged: hold left mouse
-- and aim along a row, column or diagonal (BuildRules.line), release to place them all (RequestPlaceLine). While a
-- blocking defense is picked, the routes enemies would take with it placed show as white lines over the floor
-- (FlowField over the server's walk grid, FlowField.decode), red cubes mark Barricades they would smash through,
-- and spots that would seal every route are refused. With nothing picked, aiming at a defense highlights it, shows
-- its zone and its card at the bottom (tier, HP and state, kills, what the next tier changes and costs): T or the card's
-- button upgrades it (RequestUpgradeDefense; not while Broken; it also fully repairs it for free), R or the card's button repairs it when damaged
-- (RequestRepairDefense, BuildRules.repairCost), X or the card's button sells it (RequestSellDefense, less its
-- repair cost; in full while Fresh). A teammate's defense (owner still here) can be upgraded and repaired, not sold;
-- its Sell button shows the share you'd get back. Holding T or R (or a card's button; BuildRules.ATTR.HoldManage,
-- Config.HOLD_MANAGE) keeps upgrading or repairing whatever the aim sweeps over, quietly. The camera stays
-- still while the menu is open, so the card keeps its defense while the cursor moves to it. The card works in
-- combat too, where placing doesn't: only for defenses in reach (BuildRules.inReach), not while aiming or for
-- Config.MANAGE_ATTACK_PAUSE after an attack (WeaponController calls `noteAttack`). Sounds: a click picking a defense and
-- another putting it away, a faint tick as the preview moves onto another tile, a clunk when one of this player's defenses appears, coins on
-- selling, a buzz and a toast with the reason on clicking where it won't fit or upgrading what can't be. The server
-- checks everything again (BuildRules.canPlace).
-- On touch screens (TouchControls) a tap on the world aims instead of the crosshair until it's cleared: the
-- preview moves to the tapped cell (Place, Turn and Cancel buttons; Line starts a line at it for a `line` defense,
-- then taps pick its end), or a tapped defense gets its card (tapping
-- off it closes it; only a tap shows a card, never the crosshair, and in combat an attack clears it).
-- With a keyboard and the cursor free (Ctrl) it works the same way, at the cursor: the preview follows it, a click
-- places, and a click on a defense in reach toggles its card and doesn't swing the weapon (`isCursorOnDefense`),
-- in combat too (playtest 2026-11-11); a click anywhere else attacks and closes it. The crosshair always attacks.
-- Layout (keyboards): the trap bar along the bottom: the equipped weapon (a tap opens the loadout on its Weapons subtab),
-- then a fingertip-sized square picture per trap (FormTile) and, set apart, the always-there defenses (each
-- with its place cost and, with a keyboard, its key in corners), then set apart the loadout button (the Loadout icon
-- and C; user 2026-11-15: C alone was too hidden), which C or a tap works the same way and which pulses in build
-- phases until the player first opens the loadout (saved: BadgeRules LoadoutButton; not while the tutorial keeps
-- it shut), with the hint over it, centred. A slot holding a trap rented at the shop (LoadoutRules.readRented) shows
-- an eye; free Barricades left (a Barricade Bundle, ShopRules.ATTR.FreeBarricades) show as a count and a 0 price. The
-- tray (ShopRules.readTray, user 2026-11-14) folds behind a satchel toggle beside the bar, its count in the corner: a
-- tap or B deploys its Config.TRAY_SLOTS slots over it and folds them again; it deploys by itself when a good
-- arrives. 7-0 (folded too) or a tap uses one (RequestUseGood), in combat too. Touch screens (user 2026-11-16): no
-- weapon tile and nothing folds; a grid of two rows, the trap slots over the always-there defenses and, set apart, the
-- tray's slots, the loadout button right of both rows, centred (or as near as fits left of the touch controls); it
-- tucks away while placing (but for a picked always-there tile, to step through its pieces). It all hides while a
-- menu is open (the shop, the loadout ...). Placing a defense puts the pick away; a
-- quick right-click cancels, holding it (to aim) doesn't. The card takes the bar's place on short screens and sits
-- over it on tall ones. Roblox's player list is off (Tab shows the match stats).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local BadgeRules = require(ReplicatedStorage.Shared.BadgeRules)
local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local CameraController = require(ReplicatedStorage.Shared.CameraController)
local ConfirmBox = require(ReplicatedStorage.Shared.ConfirmBox)
local Config = require(ReplicatedStorage.Shared.Config)
local FlowField = require(ReplicatedStorage.Shared.FlowField)
local DefenseModel = require(ReplicatedStorage.Shared.DefenseModel)
local DefenseRules = require(ReplicatedStorage.Shared.DefenseRules)
local EnemyRules = require(ReplicatedStorage.Shared.EnemyRules)
local FormTile = require(ReplicatedStorage.Shared.FormTile)
local Icons = require(ReplicatedStorage.Shared.Icons)
local Keys = require(ReplicatedStorage.Shared.Keys)
local LoadoutMenu = require(ReplicatedStorage.Shared.LoadoutMenu)
local LoadoutSwap = require(ReplicatedStorage.Shared.LoadoutSwap)
local LevelRules = require(ReplicatedStorage.Shared.LevelRules)
local LoadoutRules = require(ReplicatedStorage.Shared.LoadoutRules)
local MatchClock = require(ReplicatedStorage.Shared.MatchClock)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local ModifierRules = require(ReplicatedStorage.Shared.ModifierRules)
local OfferRules = require(ReplicatedStorage.Shared.OfferRules)
local TestRules = require(ReplicatedStorage.Shared.TestRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local ShopRules = require(ReplicatedStorage.Shared.ShopRules)
local OfferBadge = require(script.Parent.OfferBadge)
local ShopMenu = require(script.Parent.ShopMenu)
local PerkRules = require(ReplicatedStorage.Shared.PerkRules)
local PracticeRules = require(ReplicatedStorage.Shared.PracticeRules)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local StatsRules = require(ReplicatedStorage.Shared.StatsRules)
local TouchControls = require(ReplicatedStorage.Shared.TouchControls)
local TutorialBeats = require(ReplicatedStorage.Shared.TutorialBeats)
local TutorialRules = require(ReplicatedStorage.Shared.TutorialRules)
local Types = require(ReplicatedStorage.Shared.Types)
local Ui = require(ReplicatedStorage.Shared.Ui)
local UiJuice = require(ReplicatedStorage.Shared.UiJuice)
local UpgradeRules = require(ReplicatedStorage.Shared.UpgradeRules)
local ViewGhost = require(ReplicatedStorage.Shared.ViewGhost)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)

local ATTR = BuildRules.ATTR
local COLOR = Ui.COLOR
-- In panel pixels: a trap bar slot (and the KIT button), its model, the bar, the hint over it, the card, the
-- card's title width and buttons, and the room the card needs to sit over the bar (else it takes its place).
local SLOT = 54
-- Between slots, and between the weapon, the trap slots and the always-there defenses (with a brass divider).
local SLOT_GAP = 4
local GROUP_GAP = 14
local BAR_HEIGHT = SLOT + 2 * Ui.PAD
local HINT_HEIGHT = 24
-- Room for the next tier's gains on two lines (Icons.tagList) over the buttons.
local CARD_HEIGHT = 168
local CARD_TITLE_WIDTH = 260
local CARD_BUTTON = 56
local STACK_ROOM = BAR_HEIGHT + CARD_HEIGHT + HINT_HEIGHT + 150
local FITS_COLOR = Color3.fromRGB(90, 230, 110)
local MISSES_COLOR = Color3.fromRGB(250, 200, 60)
local LANE_COLOR = Color3.fromRGB(255, 240, 150)
local LANE_TRANSPARENCY = 0.75
local BLOCKED_COLOR = Color3.fromRGB(240, 70, 70)
local ROUTE_COLOR = Color3.fromRGB(255, 255, 255)
local ROUTE_WIDTH = 0.35
-- How long a preview must rest on a spot before its routes are worked out, in seconds.
local ROUTE_PREVIEW_REST = 0.12
local BREAK_COLOR = Color3.fromRGB(255, 60, 60)
local PREVIEW_TRANSPARENCY = 0.45
local HOVER_ZONE_COLOR = COLOR.Coin
-- How far the aim ray looks for a grid, in studs.
local RAY_LENGTH = 300
-- Seconds between preview tile ticks at the least, so a fast sweep doesn't buzz.
local TICK_GAP = 0.05
-- Seconds a placed defense's parts may take to arrive before its place sound is skipped.
local PLACE_SOUND_WAIT = 1
-- Keys (Keys.luau): the build menu, turn (Shift turns back), drop, sell, upgrade.
local MENU_KEY = Keys.code("Build")
local ROTATE_KEY = Keys.code("Turn")
local CANCEL_KEY = Keys.code("Cancel")
local SELL_KEY = Keys.code("Sell")
local UPGRADE_KEY = Keys.code("Upgrade")
-- The same key: it turns while a defense is picked and repairs otherwise.
local REPAIR_KEY = Keys.code("Repair")
-- One per defense that is always in the loadout, in menu order.
local ALWAYS_KEYS = { Keys.code("Barricade") }
local NUMBER_KEYS = Keys.SLOTS
assert(#NUMBER_KEYS >= Config.LOADOUT_SLOTS, "BuildController needs a number key per loadout slot")
-- One per tray slot (ShopRules.trayAttr), after the trap slots' keys.
local TRAY_KEYS = Keys.TRAY
assert(#TRAY_KEYS >= Config.TRAY_SLOTS, "BuildController needs a key per tray slot")
-- Deploys and folds the tray.
local TRAY_TOGGLE_KEY = Keys.code("Tray")
local TRAY_WIDTH = 2 * Ui.PAD + Config.TRAY_SLOTS * SLOT + (Config.TRAY_SLOTS - 1) * SLOT_GAP
local TOGGLE_WIDTH = 2 * Ui.PAD + SLOT
-- The least the bar shrinks to on a phone too small for it beside the touch controls (its tiles stay over 44 points).
local MIN_BAR_SHRINK = 0.9
-- Touch screens: the grid's columns (a trap slot each over the always-there defenses and the tray's slots), and its
-- size with the loadout button's column.
local GRID_COLUMNS = Config.LOADOUT_SLOTS
local GRID_WIDTH = 2 * Ui.PAD + (GRID_COLUMNS + 1) * SLOT + (GRID_COLUMNS - 1) * SLOT_GAP + GROUP_GAP
local GRID_HEIGHT = 2 * Ui.PAD + 2 * SLOT + SLOT_GAP
-- The satchel on the toggle, as a share of its tile.
local SATCHEL_SHARE = 0.72
local ALWAYS: { Types.DefenseId } = {}
-- Each always-there tile's pieces, its own first, then the ones `under` it (the mounts), in menu order.
local CYCLE: { [Types.DefenseId]: { Types.DefenseId } } = {}
for _, id in BuildRules.IDS do
	local stats = Config.DEFENSES[id]
	if stats.always and not stats.under then
		table.insert(ALWAYS, id)
		CYCLE[id] = { id }
	end
end
for _, id in BuildRules.IDS do
	local under = Config.DEFENSES[id].under
	if under then
		table.insert(CYCLE[under], id)
	end
end
assert(#ALWAYS <= #ALWAYS_KEYS, "BuildController needs a key per defense that is always in the loadout")
assert(#ALWAYS + Config.TRAY_SLOTS < GRID_COLUMNS, "BuildController's touch grid needs a gap before the tray")
-- The weapon, a slot per defense and the loadout button, in four groups.
local TILES = Config.LOADOUT_SLOTS + #ALWAYS
local BAR_WIDTH = 2 * Ui.PAD + (2 + TILES) * SLOT + (TILES - 2) * SLOT_GAP + 3 * GROUP_GAP
-- The loadout button's Loadout icon (a share of its tile), and its pulse until first used (BadgeRules
-- LoadoutButton): a gold ring PULSE_START panel pixels out from its edge growing by PULSE_GROW more and fading,
-- every PULSE_PERIOD seconds.
local LOADOUT_ICON_SHARE = 0.72
local PULSE_START = 2
local PULSE_GROW = 6
local PULSE_PERIOD = 1.2
-- A right-click shorter than this cancels placing; a longer one is aiming.
local CANCEL_CLICK = 0.25
-- Most time per frame spent working out the lane tiles after a route change, in seconds.
local LANE_BUDGET = 0.004

local PROBLEM_TEXT: { [string]: string } = {
	WrongSurface = "Goes on a %s",
	Blocked = "Space taken",
	TooFar = "Too far away",
	TooPoor = "Not enough coins",
	Seals = "Would block every path",
	PlayerInside = "A player is in the way",
	NotYourLane = "Build in your own lane",
	MapInWay = "No room here",
	OffTop = "Only towers go on a wall's top",
	-- The tutorial's one valid tile is elsewhere (TutorialRules.onTile).
	NotTheTile = TutorialRules.TILE_TEXT,
	-- A piece on the way to the tutorial step's form (TutorialRules.mayCycle).
	NotTheForm = TutorialRules.CYCLE_TEXT,
}

local BuildController = {}

-- The map parts mounts keep out of (BuildRules.hitsMap), indexed when a mount first needs them and again after the
-- server tags more (a new arena).
local mapSolids: Types.SolidIndex? = nil
local MAP_TAGS = { BuildRules.MAP_SOLID_TAG, BuildRules.MAP_DRESSING_TAG }
for _, tag in MAP_TAGS do
	CollectionService:GetInstanceAddedSignal(tag):Connect(function()
		mapSolids = nil
	end)
end
local function solidIndex(): Types.SolidIndex
	if not mapSolids then
		local parts: { BasePart } = {}
		for _, tag in MAP_TAGS do
			for _, part in CollectionService:GetTagged(tag) do
				if part:IsA("BasePart") then
					table.insert(parts, part)
				end
			end
		end
		mapSolids = BuildRules.mapSolids(parts)
	end
	return mapSolids :: Types.SolidIndex
end

local selected: Types.DefenseId? = nil
local managing = false
local attackedAt = -math.huge
local cursorOnDefense = false

-- True while a defense is picked for placing (left mouse places instead of attacking).
-- The top of the loadout bar's stack on screen (the bar, a defense card, the hint) and its centre's X, or nil
-- while none shows.
local bottomFrame: Frame? = nil
function BuildController.barTop(): (number?, number)
	local frame = bottomFrame
	if not frame then
		return nil, 0
	end
	for _, child in frame:GetChildren() do
		if child:IsA("GuiObject") and child.Visible then
			return frame.AbsolutePosition.Y, frame.AbsolutePosition.X + frame.AbsoluteSize.X / 2
		end
	end
	return nil, 0
end

function BuildController.isPlacing(): boolean
	return selected ~= nil
end

-- Whether the piece being placed is one the tutorial won't take (a piece on the way to the step's form): its hint
-- points at the step's input again.
function BuildController.onTheWay(): boolean
	return selected ~= nil and not TutorialRules.mayPlace(Players.LocalPlayer:GetAttributes(), selected)
end

-- Whether placing would place right now: the preview is on a spot where it fits (the tutorial's hand moves to
-- the place input then).
local fitsNow = false
function BuildController.placeFits(): boolean
	return selected ~= nil and fitsNow
end

-- True while the card of a defense shows.
function BuildController.isManaging(): boolean
	return managing
end

-- True while a free cursor is over a defense a click would open the card of (the click doesn't attack).
function BuildController.isCursorOnDefense(): boolean
	return cursorOnDefense
end

-- This player just attacked: the card stays away for a moment in combat.
function BuildController.noteAttack()
	attackedAt = os.clock()
end

-- Grid `index` as DefenseService published it, its cells inside `boxes` (NoBuild) blocked, or nil when there is none.
local function readGrid(state: Instance, index: number, boxes: { Types.Box }): Types.Grid?
	local cframe = state:GetAttribute(BuildRules.gridAttr(index))
	local size = state:GetAttribute(BuildRules.gridSizeAttr(index))
	if typeof(cframe) ~= "CFrame" or typeof(size) ~= "Vector3" then
		return nil
	end
	local grid = BuildRules.newGrid(cframe, size)
	grid.top = if state:GetAttribute(BuildRules.gridTopAttr(index)) == true then true else nil
	BuildRules.block({ grid }, boxes)
	-- Decoration's cells and merged grids' holes too (a shut mount's whole face): worked out by the server.
	BuildRules.decodeBlocked(grid, state:GetAttribute(BuildRules.gridBlockedAttr(index)))
	BuildRules.decodeBlocked(grid, state:GetAttribute(BuildRules.gridHolesAttr(index)), true)
	return grid
end

-- The grids DefenseService published, with their NoBuild cells blocked, kept up to date as mounts add, shut and
-- drop theirs (so the table may have gaps).
local function watchGrids(state: Instance): { Types.Grid }
	local boxes: { Types.Box } = {}
	while true do
		local index = #boxes + 1
		local cframe = state:GetAttribute(BuildRules.noBuildAttr(index))
		local size = state:GetAttribute(BuildRules.noBuildSizeAttr(index))
		if typeof(cframe) ~= "CFrame" or typeof(size) ~= "Vector3" then
			break
		end
		table.insert(boxes, { cframe = cframe, size = size })
	end
	local grids: { Types.Grid } = {}
	for name in state:GetAttributes() do
		local index = tonumber(string.match(name, "^Grid(%d+)$"))
		if index then
			grids[index] = readGrid(state, index, boxes) :: Types.Grid
		end
	end
	-- Grid12, GridSize12, GridBlocked12, GridHoles12; nil (a dropped mount's) leaves a gap.
	state.AttributeChanged:Connect(function(name)
		local index = tonumber(string.match(name, "^Grid%a*(%d+)$"))
		if index then
			grids[index] = readGrid(state, index, boxes) :: Types.Grid
		end
	end)
	return grids
end

-- The build grids (set as BuildController starts).
local publishedGrids: { Types.Grid } = {}

-- The face middle of a `size` footprint at (x, z) on grid `index` (+Y off the surface; BuildRules.footprintCFrame),
-- or nil while that grid isn't known (the tutorial's valid cells).
function BuildController.footprintAt(index: number, x: number, z: number, size: number): CFrame?
	local grid = publishedGrids[index]
	return if grid then BuildRules.footprintCFrame(grid, x, z, size, 0) else nil
end

function BuildController.start()
	local player = Players.LocalPlayer
	-- The tutorial's coins lesson is up (TutorialRules.Step `short`): a placement refused for coins is its task.
	local function shortStep(): boolean
		local step = TutorialBeats.step(player:GetAttribute(TutorialRules.ATTR.Step))
		return step ~= nil and step.short == true
	end
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
	local grids = watchGrids(ReplicatedStorage:WaitForChild(BuildRules.FOLDER))
	publishedGrids = grids
	local defenses = workspace:WaitForChild(BuildRules.DEFENSES_FOLDER)
	local enemyFolder = ReplicatedStorage:WaitForChild(EnemyRules.FOLDER)
	local field = EnemyRules.readField(enemyFolder:GetAttributes())
	local routes = field.routes
	local zonePart = DefenseModel.zonePart()
	local walkGrid, walkSpawns, walkGoals =
		FlowField.decode(ReplicatedStorage:WaitForChild(FlowField.FOLDER):GetAttributes())
	-- The floor top at or under a point (FlowField.groundBelow), what a defense there stands over.
	local function groundAt(point: Vector3): number
		return if walkGrid then FlowField.groundBelow(walkGrid, point) else EnemyRules.groundY(field)
	end

	-- One flat tile per lane cell, shown while placing; rebuilt when the routes change.
	local laneTiles = Instance.new("Folder")
	laneTiles.Name = "LaneTiles"
	-- Lays the lane tiles, moving the ones already there before making more. Working out the cells checks every floor
	-- cell against every route, so it runs a few grids per frame (LANE_BUDGET) and starts over if the routes change
	-- again meanwhile; routes change on every blocking placement or sale.
	local laneGeneration = 0
	local function buildLaneTiles()
		laneGeneration += 1
		local generation = laneGeneration
		local lanes = routes
		task.spawn(function()
			local cells: { CFrame } = {}
			local started = os.clock()
			-- Yields when over budget (a merged grid is big); true once the routes changed again.
			local function pause(): boolean
				if os.clock() - started > LANE_BUDGET then
					task.wait()
					started = os.clock()
				end
				return generation ~= laneGeneration
			end
			-- A copy: mounts may add grids while it yields.
			cells = BuildRules.laneCells(table.clone(grids), lanes, pause)
			if generation ~= laneGeneration then
				return
			end
			local spare = laneTiles:GetChildren()
			for _, cframe in cells do
				local tile = table.remove(spare) :: BasePart?
				if not tile then
					local part = Instance.new("Part")
					part.Anchored = true
					part.CanCollide = false
					part.CanQuery = false
					part.CanTouch = false
					part.CastShadow = false
					part.Material = Enum.Material.SmoothPlastic
					part.Color = LANE_COLOR
					part.Transparency = LANE_TRANSPARENCY
					part.Size = Vector3.new(Config.GRID_CELL_SIZE - 0.3, 0.05, Config.GRID_CELL_SIZE - 0.3)
					part.Parent = laneTiles
					tile = part
				end
				(tile :: BasePart).CFrame = cframe * CFrame.new(0, 0.14, 0)
			end
			for _, extra in spare do
				extra:Destroy()
			end
		end)
	end
	buildLaneTiles()
	-- The server sets every route's attributes before bumping RoutesVersion.
	enemyFolder:GetAttributeChangedSignal(EnemyRules.ATTR.RoutesVersion):Connect(function()
		routes = EnemyRules.readField(enemyFolder:GetAttributes()).routes
		buildLaneTiles()
	end)
	local placeDefense = Remotes.get("RequestPlaceDefense")
	local placeLine = Remotes.get("RequestPlaceLine")
	local sellDefense = Remotes.get("RequestSellDefense")
	local repairDefense = Remotes.get("RequestRepairDefense")
	local upgradeDefense = Remotes.get("RequestUpgradeDefense")

	local gui = Ui.screen("BuildMenu")
	gui.Enabled = false

	-- Along the bottom: the hint, the card, the trap bar (laid out every frame, from the bottom up).
	local bottom = Instance.new("Frame")
	bottom.Name = "Bottom"
	bottom.BackgroundTransparency = 1
	bottom.Size = UDim2.fromOffset(BAR_WIDTH, BAR_HEIGHT)
	bottom.Parent = gui
	local bottomScale = Ui.scaled(bottom)
	bottomFrame = bottom
	local panel = Ui.panel(bottom, "Traps")
	panel.AnchorPoint = Vector2.new(0, 1)
	panel.Size = UDim2.fromOffset(BAR_WIDTH, BAR_HEIGHT)
	-- The bar's (and the tray's) shrink on the smallest phones (MIN_BAR_SHRINK).
	local barScale = Instance.new("UIScale")
	barScale.Parent = panel
	local hintLabel = Ui.label(bottom, "Hint")
	hintLabel.AnchorPoint = Vector2.new(0, 1)
	hintLabel.Size = UDim2.fromOffset(BAR_WIDTH, HINT_HEIGHT)

	local menuOpen = false
	local function setMenu(open: boolean)
		menuOpen = open
		CameraController.setMenuOpen("Loadout", open)
		LoadoutMenu.setOpen(open)
	end
	-- Set before the state folder replicates.
	local sandbox = state:GetAttribute(MatchRules.ATTR.Sandbox) == true
	-- The Practice Yard's menu too: free swaps, saved like the lobby's.
	local practice = state:GetAttribute(PracticeRules.ATTR.Practice) == true
	local free = sandbox or practice
	LoadoutMenu.start({
		swapCost = function()
			local wave = state:GetAttribute(MatchRules.ATTR.Wave)
			return if free or TestRules.cheat(player, "Swaps")
				then 0
				else LoadoutRules.swapCost(if typeof(wave) == "number" then wave else 0)
		end,
		-- This menu opens only when free (the sandbox, the Practice Yard), or with cheat mode's free swaps (toggleKit).
		freeHint = if sandbox
			then "Testing Range · every swap free"
			elseif practice then "Practice Yard · free, saved to your loadout"
			else "Cheat mode · free swaps",
		sandbox = sandbox,
		onClose = function()
			setMenu(false)
		end,
		onDenied = function()
			Sounds.play("PlaceDenied")
		end,
		onTooPoor = function()
			OfferBadge.report("ShortCoins")
		end,
	})

	-- The ray of the last tap on the world (touch screens), aimed along instead of the crosshair while set.
	local tapRay: Ray? = nil
	-- A free cursor's click, resolved next frame: opens the card under it, or closes it when it's already open.
	local clickRay: Ray? = nil
	local seenAttack = attackedAt
	TouchControls.onTap(function(position)
		local phase = state:GetAttribute(MatchRules.ATTR.Phase)
		if gui.Enabled and (MatchRules.isBuildTime(phase) or phase == "Combat") then
			tapRay = workspace.CurrentCamera:ScreenPointToRay(position.X, position.Y)
		end
	end)

	-- Picking a defense waits until the loadout menu or the shop is closed; true (with a toast) while one is open.
	local function menuBlocks(): boolean
		local menu = if CameraController.isMenuOpen("Shop") then "shop" elseif menuOpen then "loadout" else nil
		if menu then
			Ui.toast(`Close the {menu} to place traps`)
			Sounds.play("PlaceDenied")
		end
		return menu ~= nil
	end

	-- C and the loadout button: the sandbox's loadout menu, else the shop's Loadout tab; the weapon tile opens either on
	-- its Weapons subtab (`kind`), switching to it rather than closing when another shows.
	local function toggleKit(kind: LoadoutSwap.Kind?)
		-- Loadouts change only in a build phase.
		if state:GetAttribute(MatchRules.ATTR.Phase) ~= "Build" then
			Ui.toast("Swap your loadout in the build phase")
			Sounds.play("PlaceDenied")
			return
		end
		-- Not from under another menu (the Codex, Stats, the match menu): it would open behind that one.
		if
			CameraController.isAnyMenuOpen()
			and not CameraController.isMenuOpen("Shop")
			and not CameraController.isMenuOpen("Loadout")
		then
			return
		end
		if free or TestRules.cheat(player, "Swaps") then
			if menuOpen and kind and LoadoutMenu.showKind(kind) then
				return
			end
			setMenu(not menuOpen)
			if menuOpen and kind then
				LoadoutMenu.showKind(kind)
			end
		else
			ShopMenu.toggleLoadout(kind)
		end
	end

	-- Picks `id`, or puts it away when it's the one picked.
	local function choose(id: Types.DefenseId?)
		selected = if id == selected then nil else id
		if selected then
			setMenu(false)
		else
			tapRay = nil
		end
	end

	-- The loadout's slots, kept in step with the player's slot attributes.
	local slots = LoadoutRules.readSlots(player:GetAttributes())
	local rented = LoadoutRules.readRented(player:GetAttributes())
	local slotAttrs: { [string]: true } = { [LoadoutRules.ATTR.Rented] = true }
	for index = 1, Config.LOADOUT_SLOTS do
		slotAttrs[LoadoutRules.slotAttr(index)] = true
	end
	player.AttributeChanged:Connect(function(name)
		if slotAttrs[name] then
			slots = LoadoutRules.readSlots(player:GetAttributes())
			rented = LoadoutRules.readRented(player:GetAttributes())
		end
	end)

	-- Button `index`'s defense: a slot's, then the ones always in the loadout (of a tile shared with mounts, the one
	-- picked, else its first).
	local function entry(index: number): Types.DefenseId?
		if index <= Config.LOADOUT_SLOTS then
			return slots[index]
		end
		local group = CYCLE[ALWAYS[index - Config.LOADOUT_SLOTS]]
		return if group and selected and table.find(group, selected) then selected elseif group then group[1] else nil
	end
	-- Column `column`'s x (1 the weapon, then the trap slots, the always-there defenses and the loadout button).
	local function slotAt(column: number): number
		local gaps = math.max(column - 2, 0) * SLOT_GAP
			+ (if column > 1 then GROUP_GAP else 0)
			+ (if column > Config.LOADOUT_SLOTS + 1 then GROUP_GAP - SLOT_GAP else 0)
			+ (if column > TILES + 1 then GROUP_GAP - SLOT_GAP else 0)
		return Ui.PAD + (column - 1) * SLOT + gaps
	end
	-- Picks tile `index`'s defense.
	-- A shared tile (the Barricade's) steps to its next piece, putting it away after the last.
	local function pickTile(index: number)
		local id = entry(index)
		if not id or menuBlocks() then
			return
		end
		local group = if index > Config.LOADOUT_SLOTS then CYCLE[ALWAYS[index - Config.LOADOUT_SLOTS]] else nil
		-- The tutorial says why it won't take this one (another form, or not placing yet), unless the step's form is
		-- further along this tile (the mount lesson steps through the Barricade and the Stone Wall).
		local refused = if group and TutorialRules.mayCycle(player:GetAttributes(), group)
			then nil
			else TutorialRules.placeText(player:GetAttributes(), id, function(form)
				local stats = Config.DEFENSES[form]
				return if stats then stats.displayName else form
			end)
		if refused then
			Ui.toast(refused)
			Sounds.play("PlaceDenied")
			return
		end
		local at = group and selected and table.find(group, selected)
		if group and at and group[at + 1] then
			choose(group[at + 1])
		else
			choose(id)
		end
	end
	-- A thin brass line in the middle of a group gap, before column `column`.
	local function divider(parent: Instance, x: number): Frame
		local line = Instance.new("Frame")
		line.Name = "Divider"
		line.AnchorPoint = Vector2.new(0.5, 0)
		line.Position = UDim2.fromOffset(x, Ui.PAD + 6)
		line.Size = UDim2.fromOffset(2, SLOT - 12)
		line.BorderSizePixel = 0
		line.BackgroundColor3 = COLOR.Brass
		line.Parent = parent
		return line
	end
	local barDividers = {
		divider(panel, slotAt(2) - GROUP_GAP / 2),
		divider(panel, slotAt(Config.LOADOUT_SLOTS + 2) - GROUP_GAP / 2),
		divider(panel, slotAt(TILES + 2) - GROUP_GAP / 2),
	}
	-- The equipped weapon (tapped: the loadout on its Weapons subtab), then a square picture per defense (FormTile):
	-- its key top left, its place cost bottom right; last the loadout button.
	local kitTile = FormTile.new(panel, "Weapon")
	kitTile.button.Position = UDim2.fromOffset(slotAt(1), Ui.PAD)
	kitTile.button.Size = UDim2.fromOffset(SLOT, SLOT)
	kitTile.button.Activated:Connect(function()
		toggleKit("Weapons")
	end)
	local tiles: { FormTile.Tile } = {}
	for index = 1, TILES do
		local tile = FormTile.new(panel, `Slot{index}`)
		tile.button.Position = UDim2.fromOffset(slotAt(index + 1), Ui.PAD)
		tile.button.Size = UDim2.fromOffset(SLOT, SLOT)
		tile.button.Activated:Connect(function()
			pickTile(index)
		end)
		tiles[index] = tile
	end
	-- The loadout button: the Loadout icon, C top left (tapped: toggleKit), and its pulse ring until first used.
	local loadoutTile = FormTile.new(panel, "Loadout")
	loadoutTile.button.Position = UDim2.fromOffset(slotAt(TILES + 2), Ui.PAD)
	loadoutTile.button.Size = UDim2.fromOffset(SLOT, SLOT)
	loadoutTile.button.Activated:Connect(function()
		toggleKit()
	end)
	local loadoutIcon = Icons.make(loadoutTile.button, "Loadout", math.floor(SLOT * LOADOUT_ICON_SHARE))
	loadoutIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	loadoutIcon.Position = UDim2.fromScale(0.5, 0.5)
	local pulse = Instance.new("Frame")
	pulse.Name = "Pulse"
	pulse.AnchorPoint = Vector2.new(0.5, 0.5)
	pulse.BackgroundTransparency = 1
	pulse.Visible = false
	pulse.Parent = panel
	local pulseCorner = Instance.new("UICorner")
	pulseCorner.CornerRadius = UDim.new(0.2, 0)
	pulseCorner.Parent = pulse
	local pulseRing = Instance.new("UIStroke")
	pulseRing.Color = COLOR.Coin
	pulseRing.Thickness = 3.5
	pulseRing.Parent = pulse
	-- Whether the player has opened the loadout in a match before (profile `seen`, mirrored in BadgeRules.ATTR.Seen;
	-- nil until it arrives), and the remote that saves it.
	local markSeen = Remotes.get("RequestMarkSeen")
	local loadoutFound: boolean? = nil
	local function readFound()
		local seen = player:GetAttribute(BadgeRules.ATTR.Seen)
		if typeof(seen) == "string" and not loadoutFound then
			loadoutFound = BadgeRules.decode(seen).LoadoutButton ~= nil
		end
	end
	readFound()
	player:GetAttributeChangedSignal(BadgeRules.ATTR.Seen):Connect(readFound)

	-- The tray (shop goods held for later, ShopRules.readTray): a tile per slot, its key top left; tapped or keyed,
	-- it's used (RequestUseGood). A row over the bar, its tiles over trap slots 1-4 (user 2026-11-16).
	local useGood = Remotes.get("RequestUseGood")
	local trayPanel = Ui.panel(bottom, "Tray")
	trayPanel.AnchorPoint = Vector2.new(0, 1)
	trayPanel.Size = UDim2.fromOffset(TRAY_WIDTH, BAR_HEIGHT)
	local trayScale = Instance.new("UIScale")
	trayScale.Parent = trayPanel
	-- Uses the good in tray slot `slot`, or says why not.
	local function useTray(slot: number)
		local good = ShopRules.readTray(player:GetAttributes())[slot]
		if not good then
			return
		end
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.Health <= 0 then
			return
		end
		local stats = Config.GOODS[good]
		-- Defenses its repair would fix: own, or anyone's for a Team kit.
		local repairable = 0
		if stats.repair then
			for _, defense in defenses:GetChildren() do
				local hp = defense:GetAttribute(ATTR.Hp)
				local maxHp = defense:GetAttribute(ATTR.MaxHp)
				if
					(stats.repair == "Team" or defense:GetAttribute(ATTR.Owner) == player.UserId)
					and typeof(hp) == "number"
					and typeof(maxHp) == "number"
					and hp < maxHp
				then
					repairable += 1
				end
			end
		end
		-- The strongest active potion buff of its kind in its group (round-long or Enduring; ModifierRules.detailAttr),
		-- and which potion.
		local buff = stats.buff
		local strongest, from = if buff and buff.kind == "Resistance" then 0 else 1, nil
		if buff then
			for _, lead in ModifierRules.decodeLeads(player:GetAttribute(ModifierRules.detailAttr(buff.kind))) do
				if lead.value > strongest and ModifierRules.groupOf(lead.source) == ModifierRules.groupOf(good) then
					strongest, from = lead.value, lead.source
				end
			end
		end
		local problem = ShopRules.useProblem(
			good,
			humanoid.Health,
			humanoid.MaxHealth,
			repairable,
			strongest,
			player:GetAttribute(ShopRules.ATTR.AutoRepair) == true,
			stats.helper ~= nil
				and OfferRules.helperProblem(stats.helper, player:GetAttributes(), ShopRules.ATTR.AutoRepair) ~= nil
		)
		if problem == "AlreadyOn" then
			Ui.toast(`{stats.displayName} is already on this run`)
			Sounds.play("PlaceDenied")
		elseif problem == "FullHp" then
			Ui.toast("You're at full HP")
			Sounds.play("PlaceDenied")
		elseif problem == "NothingToRepair" then
			Ui.toast(
				if stats.repair == "Team" then "No defense needs a repair" else "None of your defenses need a repair"
			)
			Sounds.play("PlaceDenied")
		elseif problem == "BuffActive" and buff and from then
			local word = string.lower(buff.kind)
			Ui.toast(
				if from == good
					then `{stats.displayName} is already active`
					elseif strongest > buff.value then `{ModifierRules.sourceName(from)} already gives more {word}`
					else `{ModifierRules.sourceName(from)} already gives as much {word}`
			)
			Sounds.play("PlaceDenied")
		elseif problem == nil then
			useGood:FireServer(slot)
			Sounds.play("PerkPick")
		end
	end
	-- The toggle (keyboards): a satchel tile beside the bar, its key top left and how many goods the tray holds top
	-- right. A tap or B deploys the tray over the bar and folds it again.
	local trayToggle = Ui.panel(bottom, "TrayToggle")
	trayToggle.AnchorPoint = Vector2.new(0, 1)
	trayToggle.Size = UDim2.fromOffset(TOGGLE_WIDTH, BAR_HEIGHT)
	local toggleTile = FormTile.new(trayToggle, "Satchel")
	toggleTile.button.Position = UDim2.fromOffset(Ui.PAD, Ui.PAD)
	toggleTile.button.Size = UDim2.fromOffset(SLOT, SLOT)
	local satchel = Icons.make(toggleTile.button, "Satchel", math.floor(SLOT * SATCHEL_SHARE))
	satchel.AnchorPoint = Vector2.new(0.5, 0.5)
	satchel.Position = UDim2.fromScale(0.5, 0.5)
	local trayOpen = false
	-- Goods the tray held last frame: one more deploys it.
	local trayHeld = 0
	local function toggleTray()
		trayOpen = not trayOpen
		Sounds.play("UiClick")
	end
	toggleTile.button.Activated:Connect(toggleTray)
	local trayTiles: { FormTile.Tile } = {}
	for slot = 1, Config.TRAY_SLOTS do
		local tile = FormTile.new(trayPanel, `Tray{slot}`)
		tile.button.Size = UDim2.fromOffset(SLOT, SLOT)
		tile.button.Activated:Connect(function()
			useTray(slot)
		end)
		trayTiles[slot] = tile
	end
	-- Where a bought good flies (UiJuice): its tray slot, while the bar shows (a folded tray deploys for a new good).
	UiJuice.setTarget("Tray", function(key)
		local tile = trayTiles[key :: number]
		if tile and (UiJuice.shown(tile.button) or UiJuice.shown(trayToggle)) then
			return tile.button
		end
		return nil
	end)

	-- Touch screens (user 2026-11-16): no weapon tile, no drawers; every slot is out in a grid of two rows, the trap
	-- slots over the always-there defenses and, set apart, the tray's slots, with the loadout button right of them
	-- between both rows. The tiles move into the grid and back with the layout.
	local function gridAt(column: number, row: number): (number, number)
		return Ui.PAD + (column - 1) * (SLOT + SLOT_GAP), Ui.PAD + (row - 1) * (SLOT + SLOT_GAP)
	end
	local gridLoadoutX = Ui.PAD + GRID_COLUMNS * (SLOT + SLOT_GAP) - SLOT_GAP + GROUP_GAP
	local gridLoadoutY = Ui.PAD + (SLOT + SLOT_GAP) / 2
	-- In the gap between the always-there defenses and the tray, and before the loadout button down both rows.
	local alwaysEnd = gridAt(#ALWAYS + 1, 2) - SLOT_GAP
	local trayStart = gridAt(GRID_COLUMNS - Config.TRAY_SLOTS + 1, 2)
	local trayLine = divider(panel, (alwaysEnd + trayStart) / 2)
	trayLine.Position = UDim2.fromOffset((alwaysEnd + trayStart) / 2, Ui.PAD + SLOT + SLOT_GAP + 6)
	local loadoutLine = divider(panel, gridLoadoutX - GROUP_GAP / 2)
	loadoutLine.Size = UDim2.fromOffset(2, GRID_HEIGHT - 2 * Ui.PAD - 12)
	local gridDividers = { trayLine, loadoutLine }
	-- The panel's glass and rim, hidden while the grid tucks away (placing on a touch screen).
	local panelGlass = panel.BackgroundTransparency
	local panelRim = panel:FindFirstChildOfClass("UIStroke")
	Ui.onLayout(function(touch)
		for index, tile in tiles do
			local x, y = slotAt(index + 1), Ui.PAD
			if touch then
				if index <= Config.LOADOUT_SLOTS then
					x, y = gridAt(index, 1)
				else
					x, y = gridAt(index - Config.LOADOUT_SLOTS, 2)
				end
			end
			tile.button.Position = UDim2.fromOffset(x, y)
		end
		for slot, tile in trayTiles do
			local x, y = Ui.PAD + (slot - 1) * (SLOT + SLOT_GAP), Ui.PAD
			if touch then
				x, y = gridAt(GRID_COLUMNS - Config.TRAY_SLOTS + slot, 2)
			end
			tile.button.Parent = if touch then panel else trayPanel
			tile.button.Position = UDim2.fromOffset(x, y)
		end
		for _, line in barDividers do
			line.Visible = not touch
		end
		for _, line in gridDividers do
			line.Visible = touch
		end
		kitTile.button.Visible = not touch
		local loadoutX, loadoutY = slotAt(TILES + 2), Ui.PAD
		if touch then
			loadoutX, loadoutY = gridLoadoutX, gridLoadoutY
		end
		loadoutTile.button.Position = UDim2.fromOffset(loadoutX, loadoutY)
		pulse.Position = UDim2.fromOffset(loadoutX + SLOT / 2, loadoutY + SLOT / 2)
		panel.Size = if touch
			then UDim2.fromOffset(GRID_WIDTH, GRID_HEIGHT)
			else UDim2.fromOffset(BAR_WIDTH, BAR_HEIGHT)
	end)

	-- The managed defense's card: title and HP on top, its kills, what the next tier changes, then Upgrade, Repair
	-- and Sell with their prices.
	local card = Ui.panel(bottom, "Card")
	card.AnchorPoint = Vector2.new(0, 1)
	card.Size = UDim2.fromOffset(BAR_WIDTH, CARD_HEIGHT)
	card.Visible = false
	local cardTitle = Ui.label(card, "Title", nil, "Heading")
	cardTitle.Position = UDim2.fromOffset(Ui.PAD, 6)
	cardTitle.Size = UDim2.fromOffset(CARD_TITLE_WIDTH, 26)
	cardTitle.TextXAlignment = Enum.TextXAlignment.Left
	-- Its health and what's wrong with it (Broken, Dazed, repairing), right of the title.
	local cardState = Icons.tagList(card, "State", "Body", true)
	cardState.frame.AnchorPoint = Vector2.new(1, 0)
	cardState.frame.Position = UDim2.new(1, -Ui.PAD, 0, 8)
	cardState.frame.Size = UDim2.fromOffset(BAR_WIDTH - CARD_TITLE_WIDTH - 2 * Ui.PAD, 0)
	local stateList = cardState.frame:FindFirstChildOfClass("UIListLayout") :: UIListLayout
	stateList.HorizontalAlignment = Enum.HorizontalAlignment.Right
	-- Its tier, its owner's level and mastery stars in its form (FormLevels), and its own match stats
	-- (StatsService): kills and damage.
	local cardStats = Icons.tagList(card, "Stats", "Small", true)
	cardStats.frame.Position = UDim2.fromOffset(Ui.PAD, 34)
	cardStats.frame.Size = UDim2.new(1, -2 * Ui.PAD, 0, 0)
	-- The next tier's gains as stat icons, wrapping onto a second line.
	local cardNext = Icons.tagList(card, "Next", "Body", true)
	cardNext.frame.Position = UDim2.fromOffset(Ui.PAD, 56)
	cardNext.frame.Size = UDim2.new(1, -2 * Ui.PAD, 0, 0)
	-- Each card button: its words over its price after a coin.
	local function cardButton(name: string, column: number): (TextButton, TextLabel, Icons.Tag)
		local button = Ui.rowButton(card, name, BAR_WIDTH, column, 3, CARD_HEIGHT - Ui.PAD - CARD_BUTTON, CARD_BUTTON)
		local words = Ui.label(button, "Words", nil, "Body")
		words.Size = UDim2.new(1, 0, 0, 24)
		local price = Icons.tag(button, "Price", "Small")
		price.frame.AnchorPoint = Vector2.new(0.5, 1)
		price.frame.Position = UDim2.fromScale(0.5, 1)
		return button, words, price
	end
	local upgradeButton, upgradeWords, upgradePrice = cardButton("Upgrade", 1)
	local repairButton, repairWords, repairPrice = cardButton("Repair", 2)
	local sellButton, sellWords, sellPrice = cardButton("Sell", 3)
	-- The card `width` panel pixels wide (narrower on a phone, clear of the touch controls).
	local cardWidth = BAR_WIDTH
	local function fitCard(width: number)
		if width == cardWidth then
			return
		end
		cardWidth = width
		card.Size = UDim2.fromOffset(width, CARD_HEIGHT)
		cardState.frame.Size = UDim2.fromOffset(width - CARD_TITLE_WIDTH - 2 * Ui.PAD, 0)
		for column, button in { upgradeButton, repairButton, sellButton } do
			Ui.placeInRow(button, width, column, 3, CARD_HEIGHT - Ui.PAD - CARD_BUTTON, CARD_BUTTON)
		end
	end

	-- Off: Tab shows the match stats (StatsView), whose team table lists everyone.
	Ui.onLayout(function()
		pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.PlayerList, false)
	end)

	gui.Parent = player:WaitForChild("PlayerGui")

	-- Lives under the hovered defense, so it goes when that defense is sold: made anew per hover.
	local function newHighlight(): Highlight
		local made = Instance.new("Highlight")
		made.FillTransparency = 1
		made.OutlineColor = COLOR.Coin
		-- Occluded flickers against the see-through zone part around the defense.
		made.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		return made
	end
	local highlight = newHighlight()

	local rotation = 0
	-- One preview model per piece (more while dragging a line), of `previewId`.
	local previews: { Model } = {}
	local previewId: Types.DefenseId? = nil
	-- Where the preview is, for the next click: the cell aimed at and, while making a line, its start (`from`);
	-- `problem` says why nothing can be placed there (nil when some piece fits).
	local target: { grid: number, x: number, z: number, from: { number }?, problem: string? }? = nil
	-- The start of a line being made: held left mouse, or the touch Line button.
	local lineStart: { grid: number, x: number, z: number }? = nil
	local dragging = false
	-- When the right mouse button last went down.
	local rightAt = -math.huge
	local hovered: Model? = nil

	-- The routes enemies would take with the previewed pieces placed, drawn over the floor; rebuilt only when the
	-- pieces or the routes change.
	local routeLines = Instance.new("Folder")
	routeLines.Name = "RoutePreview"
	local routeKey = ""
	-- The spot the preview last moved to, and when.
	local routeWanted, routeWantedAt = "", 0
	local routeSeals = false
	local routeBreaks = false
	local function routePart(size: Vector3, cframe: CFrame, color: Color3): Part
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Material = Enum.Material.Neon
		part.Color = color
		part.Size = size
		part.CFrame = cframe
		part.Parent = routeLines
		return part
	end
	-- Every standing blocking defense's walk cells: closed ones, and breakable ones with their cost.
	local function blockedCells(): ({ [number]: true }, { [number]: number })
		local closed: { [number]: true }, breakable: { [number]: number } = {}, {}
		for _, defense in defenses:GetChildren() do
			local placed = Config.DEFENSES[defense:GetAttribute(ATTR.Defense) :: string]
			if not placed or not placed.blocks or defense:GetAttribute(ATTR.Broken) == true then
				continue
			end
			for _, i in FlowField.decodeCells(defense:GetAttribute(ATTR.Cells)) do
				if placed.smashable then
					breakable[i] = Config.HEDGE_ROUTE_COST
				else
					closed[i] = true
				end
			end
		end
		return closed, breakable
	end
	-- Recomputes the preview routes for blocking `stats` covering `cells` (walk cells) if they changed. Returns
	-- whether they would seal every route (only closed ones can) and whether some route would smash through a
	-- breakable one (Thorn Hedge).
	local function previewRoutes(stats: Types.DefenseStats, cells: { number }): (boolean, boolean)
		if not walkGrid then
			return false, false
		end
		local grid = walkGrid
		local key = `{enemyFolder:GetAttribute(EnemyRules.ATTR.RoutesVersion)}:{FlowField.encodeCells(cells)}`
		if key == routeKey then
			return routeSeals, routeBreaks
		end
		-- Flow fields are heavy on a big map: only once the preview rests on a spot, not for each cell swept over.
		if key ~= routeWanted then
			routeWanted, routeWantedAt = key, os.clock()
		end
		if os.clock() - routeWantedAt < ROUTE_PREVIEW_REST then
			return routeSeals, routeBreaks
		end
		routeKey = key
		routeLines:ClearAllChildren()
		local closed, breakable = blockedCells()
		routeSeals = not stats.smashable and FlowField.seals(grid, walkSpawns, walkGoals, closed, cells)
		routeBreaks = false
		if routeSeals then
			return routeSeals, routeBreaks
		end
		for _, i in cells do
			if stats.smashable then
				breakable[i] = Config.HEDGE_ROUTE_COST
			else
				closed[i] = true
			end
		end
		-- Seals looks at every spawn (a lane opening later must have a way through); this shows the open ones.
		local open = state:GetAttribute(MatchRules.ATTR.OpenLanes)
		local openSpawns = if typeof(open) == "number"
			then table.move(walkSpawns, 1, math.min(open, #walkSpawns), 1, {})
			else walkSpawns
		local newRoutes: { FlowField.Route } = FlowField.routes(grid, openSpawns, walkGoals, closed, breakable, 1) or {}
		for _, route in newRoutes do
			for k = 2, #route.points do
				local a, b = route.points[k - 1], route.points[k]
				a, b = a + Vector3.new(0, 0.3, 0), b + Vector3.new(0, 0.3, 0)
				local length = (b - a).Magnitude
				if length > 0 then
					routePart(
						Vector3.new(ROUTE_WIDTH, 0.1, length),
						CFrame.lookAt(a, b) * CFrame.new(0, 0, -length / 2),
						ROUTE_COLOR
					)
				end
			end
			for _, i in route.breaks do
				routeBreaks = true
				local center = FlowField.center(grid, i)
				routePart(Vector3.one * 1.2, CFrame.new(center.X, center.Y + stats.height + 1, center.Z), BREAK_COLOR)
			end
		end
		return routeSeals, routeBreaks
	end

	-- Shows or hides the zone part, touching Parent only on a change (re-adding it every frame flickers).
	local function showZone(shown: boolean)
		local parent = if shown then workspace else nil
		if zonePart.Parent ~= parent then
			zonePart.Parent = parent
		end
	end

	local function clearPreview()
		for _, model in previews do
			model:Destroy()
		end
		table.clear(previews)
		previewId, target = nil, nil
		routeLines.Parent = nil
	end

	-- True when this player may sell `defense`: it's theirs, or its owner left.
	local function mine(defense: Model): boolean
		local owner = defense:GetAttribute(ATTR.Owner)
		return owner == player.UserId or typeof(owner) ~= "number" or Players:GetPlayerByUserId(owner) == nil
	end

	-- How many defenses stand on `mount`'s faces (they are sold with it, DefenseService.sell).
	local function trapsOn(mount: Model): number
		local faces = BuildRules.decodeGrids(mount:GetAttribute(ATTR.Grids))
		local count = 0
		for _, defense in defenses:GetChildren() do
			if defense ~= mount and table.find(faces, defense:GetAttribute(ATTR.Grid) :: number) then
				count += 1
			end
		end
		return count
	end

	-- The tutorial's word on input `action` while it's locked (TutorialRules.lockedText): true when it was.
	local function tutorialRefuses(action: TutorialRules.Action, quiet: boolean?): boolean
		local text = TutorialRules.lockedText(player:GetAttributes(), action)
		if text and not quiet then
			Ui.toast(text)
			Sounds.play("PlaceDenied")
		end
		return text ~= nil
	end

	local function sell()
		local defense = hovered
		if not defense or tutorialRefuses("Sell") then
			return
		end
		if not mine(defense) then
			Ui.toast("A teammate's · only they can sell it")
			Sounds.play("PlaceDenied")
			return
		end
		local traps = trapsOn(defense)
		if traps == 0 then
			sellDefense:FireServer(defense)
			Sounds.play("SellDefense")
			return
		end
		-- A mount takes the traps on it along: ask first.
		CameraController.setMenuOpen("Confirm", true)
		local function closed()
			CameraController.setMenuOpen("Confirm", false)
		end
		ConfirmBox.ask({
			icon = "Sell",
			title = if traps == 1 then "Sell it with the trap on it?" else `Sell it with the {traps} traps on it?`,
			text = "Each trap is sold too, its coins going to its owner.",
			action = "Sell all",
			color = COLOR.Bad,
			onConfirm = function()
				closed()
				if defense.Parent then
					sellDefense:FireServer(defense)
					Sounds.play("SellDefense")
				end
			end,
			onCancel = closed,
		})
	end

	-- A defense's HP and max HP, the coins a repair would cost and whether one is under way.
	local function condition(defense: Model): (number, number, number, boolean)
		local hp = defense:GetAttribute(ATTR.Hp) :: number? or 0
		local maxHp = defense:GetAttribute(ATTR.MaxHp) :: number? or 0
		local cost = BuildRules.repairCost(defense:GetAttribute(ATTR.Spent) :: number? or 0, hp, maxHp)
		return hp, maxHp, cost, defense:GetAttribute(ATTR.RepairEnd) ~= nil
	end

	-- Repairs `defense` (default the hovered one); `quiet` (a held key sweeping over it) says nothing when it can't.
	local function repair(on: Model?, quiet: boolean?)
		local defense = on or hovered
		if not defense or tutorialRefuses("Repair", quiet) then
			return
		end
		local hp, maxHp, cost, repairing = condition(defense)
		local coins = player:GetAttribute(ATTR.Coins) :: number? or 0
		local problem = if repairing
			then "Already repairing"
			elseif hp >= maxHp then "Not damaged"
			elseif coins < cost then `Not enough coins · need {cost}`
			else nil
		if problem and quiet then
			return
		elseif problem then
			Ui.toast(problem)
			Sounds.play("PlaceDenied")
			if coins < cost and state:GetAttribute(MatchRules.ATTR.Phase) == "Build" then
				OfferBadge.report("ShortCoins")
			end
		else
			repairDefense:FireServer(defense)
			Sounds.play("RepairStart")
		end
	end

	-- Upgrades `defense` (default the hovered one); `quiet` as for `repair`.
	local function upgrade(on: Model?, quiet: boolean?)
		local defense = on or hovered
		if not defense or tutorialRefuses("Upgrade", quiet) then
			return
		end
		if defense:GetAttribute(ATTR.Broken) == true then
			if quiet then
				return
			end
			Ui.toast("Broken · repair it first")
			Sounds.play("PlaceDenied")
			return
		end
		local tier = UpgradeRules.tier(defense:GetAttribute(ATTR.Tier))
		local coins = player:GetAttribute(ATTR.Coins) :: number? or 0
		local id = defense:GetAttribute(ATTR.Defense) :: string
		local problem = UpgradeRules.problem(id, tier, coins)
		if problem and quiet then
			return
		elseif problem then
			local nextTier = UpgradeRules.nextTier(id, tier)
			Ui.toast(
				if problem == "TooPoor" and nextTier
					then `Not enough coins · need {nextTier.cost}`
					else "Already at max tier"
			)
			Sounds.play("PlaceDenied")
			if problem == "TooPoor" and state:GetAttribute(MatchRules.ATTR.Phase) == "Build" then
				OfferBadge.report("ShortCoins")
			end
		else
			upgradeDefense:FireServer(defense)
		end
	end
	-- The held key or card button (Config.HOLD_MANAGE): what it does, when it started, the defense it last acted on
	-- and when, and whether a held card button acted (its release then doesn't act again).
	local holding: "Upgrade" | "Repair" | nil = nil
	local holdSince, holdLast = 0, 0
	local holdTarget: Model? = nil
	local holdActed = false
	-- The press holding a card button down (nil for a held key): the hold ends when it does, wherever that is.
	local holdInput: InputObject? = nil
	local function startHold(kind: "Upgrade" | "Repair")
		if player:GetAttribute(ATTR.HoldManage) == true then
			holding = kind
			holdSince, holdLast = os.clock(), os.clock()
			holdTarget = hovered
			holdActed = false
		end
	end
	local function stopHold()
		holding = nil
	end
	-- Acts on `defense` for the held key once its delay and gaps allow.
	local function stepHold(defense: Model?)
		local now = os.clock()
		local hold = Config.HOLD_MANAGE
		if not holding or not defense or now - holdSince < hold.delay then
			return
		elseif now - holdLast < (if defense == holdTarget then hold.sameGap else hold.gap) then
			return
		end
		holdTarget, holdLast, holdActed = defense, now, true
		if holding == "Upgrade" then
			upgrade(defense, true)
		else
			repair(defense, true)
		end
	end
	-- A card button: a tap acts on release, holding it repeats (a release after that doesn't act again).
	local function holdButton(button: TextButton, kind: "Upgrade" | "Repair", act: () -> ())
		button.InputBegan:Connect(function(input)
			if
				input.UserInputType == Enum.UserInputType.Touch
				or input.UserInputType == Enum.UserInputType.MouseButton1
			then
				holdInput = input
				startHold(kind)
			end
		end)
		button.InputEnded:Connect(function(input)
			if
				input.UserInputType == Enum.UserInputType.Touch
				or input.UserInputType == Enum.UserInputType.MouseButton1
			then
				stopHold()
			end
		end)
		button.Activated:Connect(function()
			if not holdActed then
				act()
			end
			holdActed = false
		end)
	end
	holdButton(upgradeButton, "Upgrade", function()
		upgrade()
	end)
	holdButton(repairButton, "Repair", function()
		repair()
	end)
	sellButton.Activated:Connect(sell)
	-- The pick last sounded (BuildOn/BuildOff), and whether it went away by placing it (the place sound plays).
	local shownPick: string? = nil
	local placedPick = false
	local function place()
		local from = target and target.from
		lineStart = nil
		if not selected or not target then
			return
		end
		if target.problem then
			-- The coins lesson: its own line, and the server hears it was tried.
			local short = target.problem == PROBLEM_TEXT.TooPoor and shortStep()
			Ui.toast(if short then TutorialRules.SHORT_TEXT else target.problem)
			Sounds.play("PlaceDenied")
			if short then
				Remotes.get("RequestTutorial"):FireServer("Short")
			elseif target.problem == PROBLEM_TEXT.TooPoor then
				OfferBadge.report("ShortCoins")
			end
		elseif from and (from[1] ~= target.x or from[2] ~= target.z) then
			placeLine:FireServer(selected, target.grid, from[1], from[2], target.x, target.z)
			placedPick = true
			choose(nil)
		else
			placeDefense:FireServer(selected, target.grid, target.x, target.z, rotation)
			placedPick = true
			choose(nil)
		end
	end
	local function turn(by: number)
		if selected and Config.DEFENSES[selected].turns then
			rotation = (rotation + by) % 4
		end
	end
	-- Starts a line at the aimed cell (or drops the one started).
	local function startLine()
		if lineStart then
			lineStart = nil
		elseif selected and Config.DEFENSES[selected].line and target then
			lineStart = { grid = target.grid, x = target.x, z = target.z }
		end
	end

	local placeButton = TouchControls.add("Place", "Main")
	placeButton.Text = "PLACE"
	placeButton.Activated:Connect(place)
	local turnButton = TouchControls.add("Turn", "Second")
	turnButton.Text = "TURN"
	turnButton.Activated:Connect(function()
		turn(1)
	end)
	local lineButton = TouchControls.add("Line", "UpperJump")
	lineButton.Activated:Connect(startLine)
	local cancelButton = TouchControls.add("Cancel", "UpperSecond")
	cancelButton.Text = "CANCEL"
	cancelButton.Activated:Connect(function()
		choose(nil)
	end)
	-- Fills the card for `defense` with this player's `coins`.
	local function showCard(defense: Model, coins: number)
		local id = defense:GetAttribute(ATTR.Defense) :: string
		local tier = UpgradeRules.tier(defense:GetAttribute(ATTR.Tier))
		local stats = UpgradeRules.stats(id, tier)
		if not stats then
			return
		end
		local upgradable = #stats.upgrades > 0
		cardTitle.Text = stats.displayName
		local time = MatchClock.now()
		local hp, maxHp, repairCost, repairing = condition(defense)
		local broken = defense:GetAttribute(ATTR.Broken) == true
		local dazedFor = (defense:GetAttribute(ATTR.DazedUntil) :: number? or 0) - time
		local repairFor = math.max((defense:GetAttribute(ATTR.RepairEnd) :: number? or 0) - time, 0)
		local health: { Icons.TagRow } =
			{ { icon = "Heart", text = `{math.ceil(hp)}/{maxHp}`, color = if broken then COLOR.Bad else nil } }
		if repairing then
			table.insert(health, { icon = "Repair", text = `{math.ceil(repairFor)}s` })
		elseif broken then
			table.insert(health, { icon = "Broken", text = "", color = COLOR.Bad })
		elseif dazedFor > 0 then
			table.insert(health, { icon = "Dazed", text = `{math.ceil(dazedFor)}s` })
		end
		cardState.set(health)
		local damage = defense:GetAttribute(StatsRules.ATTR.Damage) :: number? or 0
		local kills = defense:GetAttribute(StatsRules.ATTR.Kills) :: number? or 0
		local tags: { Icons.TagRow } = {}
		if upgradable then
			table.insert(tags, { icon = "Tier", text = `{tier}/{UpgradeRules.MAX_TIER}`, color = COLOR.Brass })
		end
		local ownerId = defense:GetAttribute(ATTR.Owner)
		local placer = if typeof(ownerId) == "number" then Players:GetPlayerByUserId(ownerId) else nil
		if placer then
			local formLevel = LevelRules.decode(placer:GetAttribute(LevelRules.ATTR.Levels))[id] or 0
			local stars = LevelRules.decodeStars(placer:GetAttribute(LevelRules.ATTR.Stars))[id] or 0
			table.insert(tags, { icon = "Level", text = tostring(formLevel), color = COLOR.Brass })
			if stars > 0 then
				table.insert(tags, { icon = "Star", text = tostring(stars), color = COLOR.Coin })
			end
		end
		table.insert(tags, { icon = "Skull", text = tostring(kills), color = COLOR.Brass })
		table.insert(tags, { icon = "Damage", text = StatsRules.short(damage), color = COLOR.Brass })
		cardStats.set(tags)
		local nextTier = UpgradeRules.nextTier(id, tier)
		if nextTier then
			local rows: { Icons.TagRow } = { { icon = "Tier", text = `{tier + 1}:`, color = COLOR.Brass } }
			for _, change in UpgradeRules.changes(id, tier) do
				local value = UpgradeRules.value(change)
				table.insert(rows, {
					icon = change.stat,
					text = if change.note then `{value} {change.note}` else value,
					color = if UpgradeRules.helps(change) then COLOR.Health else COLOR.Warn,
				})
			end
			if hp < maxHp and not broken then
				table.insert(rows, { icon = "Repair", text = "free", color = COLOR.Health })
			end
			cardNext.set(rows)
			upgradeWords.Text = `{Ui.key(Keys.labelOf(UPGRADE_KEY))}Upgrade`
			upgradePrice.set("Coin", tostring(nextTier.cost))
		else
			cardNext.set({ { text = if upgradable then "Fully upgraded" else "No upgrades" } })
			upgradeWords.Text = if upgradable then "Max tier" else "No upgrades"
		end
		upgradePrice.frame.Visible = nextTier ~= nil
		local own = mine(defense)
		local attributes = player:GetAttributes()
		local able = UpgradeRules.problem(id, tier, coins) == nil
			and not broken
			and TutorialRules.isLive(attributes, "Upgrade")
		Ui.paint(upgradeButton, if able then COLOR.Good else COLOR.Off, able)
		local mayRepair = hp < maxHp and not repairing
		repairWords.Text = if repairing
			then "Repairing…"
			elseif mayRepair then `{Ui.key(Keys.labelOf(REPAIR_KEY))}Repair`
			else "Not damaged"
		repairPrice.set("Coin", tostring(repairCost))
		repairPrice.frame.Visible = mayRepair
		local affordable = mayRepair and coins >= repairCost and TutorialRules.isLive(attributes, "Repair")
		Ui.paint(repairButton, if affordable then COLOR.Good else COLOR.Off, affordable)
		-- Fresh pays all back to its owner only (DefenseService.sell).
		local fresh = defense:GetAttribute(ATTR.Fresh) == true and own
		local spent = defense:GetAttribute(ATTR.Spent) :: number? or 0
		local refund = BuildRules.refund(spent, hp, maxHp, fresh)
		local owner = if own then nil else Players:GetPlayerByUserId(defense:GetAttribute(ATTR.Owner) :: number)
		sellWords.Text = if owner
			then `{owner.DisplayName}'s`
			elseif fresh then `{Ui.key(Keys.labelOf(SELL_KEY))}Sell (full)`
			else `{Ui.key(Keys.labelOf(SELL_KEY))}Sell`
		local shares, rest =
			BuildRules.refundShares(refund, spent, BuildRules.decodePaid(defense:GetAttribute(ATTR.Paid)))
		-- Yours of a sale: all but teammates' shares if you sell it, your share if a teammate does.
		local mineOfIt = if own then rest + (shares[player.UserId] or 0) else shares[player.UserId] or 0
		sellPrice.set("Coin", tostring(mineOfIt))
		sellPrice.frame.Visible = own or mineOfIt > 0
		local sellable = own and TutorialRules.isLive(attributes, "Sell")
		Ui.paint(sellButton, if sellable then COLOR.Sell else COLOR.Off, sellable)
		-- Faded with their button.
		for _, button in { upgradeButton, repairButton, sellButton } do
			local faded = button.TextTransparency
			for _, child in button:GetDescendants() do
				if child:IsA("TextLabel") then
					child.TextTransparency = faded
				end
			end
		end
	end

	-- The ray under a free mouse cursor, or nil while it's locked or on touch screens.
	local function cursorRay(): Ray?
		if Ui.touchOnly() or CameraController.isMouseLocked() then
			return nil
		end
		local at = UserInputService:GetMouseLocation()
		return workspace.CurrentCamera:ViewportPointToRay(at.X, at.Y)
	end

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or not gui.Enabled then
			return
		elseif
			CameraController.isAnyMenuOpen()
			and (
				input.KeyCode == SELL_KEY
				or input.KeyCode == UPGRADE_KEY
				or (input.KeyCode == REPAIR_KEY and not selected)
			)
		then
			-- The card is hidden under a menu: its keys rest with it.
			return
		elseif input.KeyCode == SELL_KEY then
			sell()
			return
		elseif input.KeyCode == UPGRADE_KEY then
			upgrade()
			startHold("Upgrade")
			return
		elseif input.KeyCode == REPAIR_KEY and not selected then
			repair()
			startHold("Repair")
			return
		end
		local phase = state:GetAttribute(MatchRules.ATTR.Phase)
		if not MatchRules.isBuildTime(phase) and phase ~= "Combat" then
			return
		end
		local traySlot = table.find(TRAY_KEYS, input.KeyCode)
		if traySlot and traySlot <= Config.TRAY_SLOTS then
			useTray(traySlot)
			return
		elseif input.KeyCode == TRAY_TOGGLE_KEY then
			toggleTray()
			return
		end
		local number = table.find(NUMBER_KEYS, input.KeyCode)
		local always = table.find(ALWAYS_KEYS, input.KeyCode)
		local tile = if number and number <= Config.LOADOUT_SLOTS
			then number
			elseif always then Config.LOADOUT_SLOTS + always
			else nil
		if tile then
			pickTile(tile)
		elseif input.KeyCode == MENU_KEY then
			toggleKit()
		elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
			rightAt = os.clock()
		elseif input.KeyCode == CANCEL_KEY then
			-- Also drops a line being dragged.
			dragging = false
			choose(nil)
		elseif input.KeyCode == ROTATE_KEY then
			local shift = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift)
				or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)
			turn(if shift then -1 else 1)
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
			local cursor = cursorRay()
			if cursor and not selected then
				clickRay = cursor
			elseif selected and Config.DEFENSES[selected].line and target then
				-- Placed on release, as a line if the aim moved.
				dragging = true
				lineStart = { grid = target.grid, x = target.x, z = target.z }
			else
				place()
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.KeyCode == UPGRADE_KEY or input.KeyCode == REPAIR_KEY then
			stopHold()
		end
		-- A card button's press let go off the button: its own InputEnded never hears that.
		local pressed = holdInput
		if
			pressed
			and (
				input == pressed
				or (
					input.UserInputType == Enum.UserInputType.MouseButton1
					and pressed.UserInputType == Enum.UserInputType.MouseButton1
				)
			)
		then
			holdInput = nil
			stopHold()
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 and dragging then
			dragging = false
			place()
		elseif
			input.UserInputType == Enum.UserInputType.MouseButton2
			and selected
			and os.clock() - rightAt < CANCEL_CLICK
		then
			dragging = false
			choose(nil)
		end
	end)

	-- A placed defense arrives before its parts (its PrimaryPart a frame later), so the clunk waits for them.
	defenses.ChildAdded:Connect(function(defense)
		if defense:GetAttribute(ATTR.Owner) ~= player.UserId or not defense:IsA("Model") then
			return
		end
		local model = defense :: Model
		local stats = Config.DEFENSES[model:GetAttribute(ATTR.Defense) :: string]
		local since = os.clock()
		while not model.PrimaryPart and model.Parent and os.clock() - since < PLACE_SOUND_WAIT do
			task.wait()
		end
		local primary = model.PrimaryPart
		if primary then
			Sounds.play(stats and stats.placeSound or "PlaceSet", primary.Position)
		end
	end)

	-- Made once: these run every frame.
	local sellParams = RaycastParams.new()
	sellParams.FilterType = Enum.RaycastFilterType.Include
	sellParams.FilterDescendantsInstances = { defenses }
	local previewParams = RaycastParams.new()
	previewParams.FilterType = Enum.RaycastFilterType.Exclude
	previewParams.RespectCanCollide = true
	-- The cells placed defenses cover, rebuilt only when one comes or goes.
	local placedCells: { [string]: boolean }? = nil
	local function forgetCells()
		placedCells = nil
	end
	defenses.ChildAdded:Connect(forgetCells)
	defenses.ChildRemoved:Connect(forgetCells)
	-- Every placed defense's body (BuildRules.hitsBody), made with the occupied cells.
	local placedBodies: { { cframe: CFrame, size: Vector3 } } = {}
	local function occupiedCells(): { [string]: boolean }
		local cells = placedCells
		if not cells then
			local made: { [string]: boolean } = {}
			table.clear(placedBodies)
			for _, defense in defenses:GetChildren() do
				local placed = Config.DEFENSES[defense:GetAttribute(ATTR.Defense) :: string]
				local index, px, pz =
					defense:GetAttribute(ATTR.Grid), defense:GetAttribute(ATTR.X), defense:GetAttribute(ATTR.Z)
				if
					placed
					and typeof(index) == "number"
					and typeof(px) == "number"
					and typeof(pz) == "number"
					and grids[index]
				then
					for _, key in BuildRules.keysOf(placed, index, px, pz) do
						made[key] = true
					end
					local facing = defense:GetAttribute(ATTR.Rotation)
					local cframe, size = BuildRules.bodyOf(
						grids[index],
						placed,
						px,
						pz,
						if typeof(facing) == "number" then facing else 0
					)
					table.insert(placedBodies, { cframe = cframe, size = size })
				end
			end
			placedCells = made
			cells = made
		end
		return table.clone(cells :: { [string]: boolean })
	end

	-- The defense under the crosshair (anyone's: any may be repaired), or nil.
	local function sellableAt(ray: Ray): Model?
		local result = ViewGhost.cast(ray.Origin, ray.Direction.Unit * RAY_LENGTH, sellParams)
		local model = result and result.Instance:FindFirstAncestorOfClass("Model")
		return if model and model.Parent == defenses then model else nil
	end

	-- The cell the preview last snapped to (a tick sounds as it moves to another), nil while it isn't on a grid.
	local tickCell: string? = nil
	-- Updates the preview for `id` under the aim ray; returns the hint to show.
	-- How many `id` this player may still place for nothing (a Barricade Bundle).
	local function freeCount(id: Types.DefenseId?): number
		local count = player:GetAttribute(ShopRules.ATTR.FreeBarricades)
		return if id == "Barricade" and typeof(count) == "number" then count else 0
	end

	local function updatePreview(id: Types.DefenseId, ray: Ray, character: Model?, root: BasePart?): string
		local stats = Config.DEFENSES[id]
		local ignore: { Instance } = { defenses }
		-- Wall and ceiling traps aim at mounts' faces too (Stone Wall, Canopy), and towers at a Stone Wall's roof
		-- (BuildRules.onTop); the rest see through every defense.
		local faces = table.find(stats.surfaces, "Wall") ~= nil or table.find(stats.surfaces, "Ceiling") ~= nil
		if faces or BuildRules.onTop(stats) then
			ignore = {}
			for _, defense in defenses:GetChildren() do
				local kind = defense:GetAttribute(ATTR.Defense)
				local mount = if typeof(kind) == "string" and Config.DEFENSES[kind]
					then Config.DEFENSES[kind].mount
					else nil
				if defense:GetAttribute(ATTR.Grids) == nil or not (faces or mount == "Wall") then
					table.insert(ignore, defense)
				end
			end
		end
		if character then
			table.insert(ignore, character)
		end
		for _, model in previews do
			table.insert(ignore, model)
		end
		previewParams.FilterDescendantsInstances = ignore
		local result = ViewGhost.cast(ray.Origin, ray.Direction.Unit * RAY_LENGTH, previewParams)
		local gridIndex = result and BuildRules.gridAt(grids, result.Position)
		local grid = gridIndex and grids[gridIndex]
		local x, z
		if result and grid then
			x, z = BuildRules.snap(grid, result.Position, stats.size)
		end
		if not gridIndex or not grid or not x or not z then
			for _, model in previews do
				model.Parent = nil
			end
			routeLines.Parent = nil
			target = nil
			tickCell = nil
			showZone(false)
			return `{if Ui.touchOnly() then "Tap" else "Aim at"} a {BuildRules.surfaceText(stats)}`
		end
		local start = lineStart
		if start and (start.grid ~= gridIndex or not stats.line) then
			start = nil
		end

		-- The tutorial's step may set the way its form faces (a Spring Pad toward the drop).
		local face = player:GetAttribute(TutorialRules.ATTR.Face)
		if typeof(face) == "Vector3" and stats.turns and not start then
			rotation = BuildRules.facing(grid, x, z, stats.size, face)
		end
		local occupied = occupiedCells()
		-- Free ones (a Barricade Bundle) cost nothing: count them as coins to spare.
		local gifts = freeCount(id)
		local coins = (player:GetAttribute(ATTR.Coins) :: number? or 0) + gifts * stats.cost
		local pieces, turns = { { x, z } }, rotation
		if start then
			pieces, turns = BuildRules.line(start.x, start.z, x, z, Config.LINE_MAX, stats.size)
		end
		turns = BuildRules.placedRotation(grid, stats, turns)
		-- Each piece's problem, paying for the ones before it that fit; the blocking ones' walk cells.
		local problems: { [number]: Types.PlaceProblem } = {}
		local walkCells: { number } = {}
		local fitting: number, firstProblem: Types.PlaceProblem? = 0, nil
		local roots = {}
		if stats.kind == "Block" then
			for _, other in Players:GetPlayers() do
				local otherRoot = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
				if otherRoot and otherRoot:IsA("BasePart") then
					table.insert(roots, otherRoot.Position)
				end
			end
		end
		-- The Practice Yard: only in your own lane.
		local area = PracticeRules.area(ReplicatedStorage:FindFirstChild(MatchRules.STATE_FOLDER), player)
		for k, piece in pieces do
			local problem: Types.PlaceProblem? = BuildRules.canPlace(
				grids,
				occupied,
				stats,
				gridIndex,
				piece[1],
				piece[2],
				coins - fitting * stats.cost,
				root and root.Position,
				area
			)
			if
				not problem
				-- A line form's pieces start on the step's cells exactly (TutorialService.onTile).
				and not TutorialRules.onTile(
					player:GetAttributes(),
					gridIndex,
					piece[1],
					piece[2],
					if stats.line then 1 else stats.size
				)
			then
				problem = "NotTheTile"
			end
			if not problem and not TutorialRules.mayPlace(player:GetAttributes(), id) then
				problem = "NotTheForm"
			end
			if not problem then
				local cframe, size = BuildRules.bodyOf(grid, stats, piece[1], piece[2], turns)
				if BuildRules.hitsBody(cframe, size, placedBodies) then
					problem = "Blocked"
				elseif stats.mount and BuildRules.hitsMap(grid, stats, piece[1], piece[2], turns, solidIndex()) then
					problem = "MapInWay"
				end
			end
			if not problem and #roots > 0 then
				local cframe, size = BuildRules.bodyOf(grid, stats, piece[1], piece[2], turns)
				if BuildRules.holdsPlayer(stats, cframe, size, roots) then
					problem = "PlayerInside"
				end
			end
			if problem then
				problems[k] = problem
				firstProblem = firstProblem or problem
				continue
			end
			fitting += 1
			for _, key in BuildRules.cellKeys(gridIndex, piece[1], piece[2], stats.size) do
				occupied[key] = true
			end
			if stats.blocks and walkGrid then
				local cframe, size = BuildRules.bodyOf(grid, stats, piece[1], piece[2], turns)
				for _, i in FlowField.cellsIn(walkGrid, { cframe = cframe, size = size }) do
					table.insert(walkCells, i)
				end
			end
		end
		-- The tutorial takes a line only when all of it is on its valid cells (TutorialService's gate).
		local offTile = false
		for _, problem in problems do
			offTile = offTile or problem == "NotTheTile"
		end
		if start and offTile then
			fitting, firstProblem, walkCells = 0, "NotTheTile", {}
			for k in pieces do
				problems[k] = problems[k] or "NotTheTile" :: Types.PlaceProblem
			end
		end
		local seals, breaks = false, false
		if stats.blocks and #walkCells > 0 then
			seals, breaks = previewRoutes(stats, walkCells)
			routeLines.Parent = if seals then nil else workspace
		else
			routeLines.Parent = nil
		end
		if seals then
			fitting = 0
			firstProblem = "Seals"
			for k in pieces do
				problems[k] = problems[k] or "Seals" :: Types.PlaceProblem
			end
		end
		local problem = if fitting > 0 then nil else firstProblem
		local problemText = problem and string.format(PROBLEM_TEXT[problem], BuildRules.surfaceText(stats))
		local cell = `{gridIndex}:{x}:{z}`
		if tickCell and cell ~= tickCell then
			Sounds.playSpaced("BuildTick", TICK_GAP)
		end
		tickCell = cell
		target = {
			grid = gridIndex,
			x = x,
			z = z,
			from = if start then { start.x, start.z } else nil,
			problem = problemText,
		}
		local center = BuildRules.footprintCFrame(grid, x, z, stats.size, 0).Position
		-- With the player's threads for it, as the server places it (reach).
		local specs = PerkRules.decodeSet(player:GetAttribute(PerkRules.ATTR.Perks)).specs[id] or {}
		local fitted = PerkRules.specialize(stats, specs)
		local zone = DefenseRules.zone(grid, fitted, x, z, turns, groundAt)
		local reaches = stats.kind == "Block"
			or stats.kind == "Aura"
			or stats.contracts == true
			or BuildRules.reachesLane(routes, center, fitted.reach)
				and DefenseRules.reachesGround(zone, groundAt(center))

		local look = id
		if previewId ~= look then
			clearPreview()
			previewId = look
		end
		for k, piece in pieces do
			local cframe, size = BuildRules.bodyOf(grid, stats, piece[1], piece[2], turns)
			local model = previews[k]
			if not model then
				local built = DefenseModel.build(id, stats, cframe, size, zone)
				if stats.push == "Facing" then
					DefenseModel.addFacingArrow(built, cframe, size)
				end
				model = built
				previews[k] = built
			end
			model:PivotTo(cframe)
			local color = if problems[k] then BLOCKED_COLOR elseif reaches then FITS_COLOR else MISSES_COLOR
			DefenseModel.tint(model, color, PREVIEW_TRANSPARENCY)
			model.Parent = workspace
		end
		for k = #pieces + 1, #previews do
			previews[k].Parent = nil
		end
		if stats.kind == "Block" then
			showZone(false)
		else
			local color = if problem then BLOCKED_COLOR elseif reaches then FITS_COLOR else MISSES_COLOR
			DefenseModel.placeZone(zonePart, zone, color)
			showZone(true)
		end
		if problemText then
			return problemText
		end
		local warning = if breaks then "Enemies will smash through · " else ""
		if #pieces > 1 then
			return `{warning}Line of {fitting} · {math.max(fitting - gifts, 0) * stats.cost} coins`
		elseif Ui.touchOnly() then
			if stats.line then
				return `{warning}Tap a spot, then Place or Line`
			end
			return if reaches then "Tap a spot, then Place" else "Won't reach the path · place anyway"
		elseif stats.line then
			return `{warning}Click to place · drag for a line`
		end
		if not reaches then
			return "Won't reach the path · click to place anyway"
		end
		return if stats.turns
			then "Click to place · [R] turn · [Q]/right-click cancel"
			else "Click to place · [Q]/right-click cancel"
	end

	RunService.RenderStepped:Connect(function()
		local inMatch = player:GetAttribute(MatchRules.ATTR.InMatch) == true
		local phase = state:GetAttribute(MatchRules.ATTR.Phase)
		-- The Perk phase builds too once its full-screen pick is closed (user 2026-11-11).
		gui.Enabled = inMatch
			and phase ~= "Ended"
			and phase ~= "BuyIn"
			and not (phase == "Perk" and CameraController.isMenuOpen("Perk"))
		local buildPhase = gui.Enabled and MatchRules.isBuildTime(phase)
		local combat = gui.Enabled and phase == "Combat"
		-- Defenses can be placed in both.
		local building = buildPhase or combat
		panel.Visible = building
		local coins = player:GetAttribute(ATTR.Coins) :: number? or 0
		local stillThere = selected ~= nil
			and (LoadoutRules.slotOf(slots, selected) ~= nil or Config.DEFENSES[selected].always)
		if not building or (selected and not stillThere) then
			if selected or not combat then
				tapRay = nil
			end
			selected = nil
			if menuOpen then
				setMenu(false)
			end
		end
		-- The free loadout menu goes with the build phase (swaps are refused outside it).
		if menuOpen and not (gui.Enabled and phase == "Build") then
			setMenu(false)
		end
		-- The shop puts the picked defense away: no placing while it's open.
		if selected and CameraController.isMenuOpen("Shop") then
			choose(nil)
			dragging, lineStart = false, nil
		end
		-- In combat the crosshair shows no card right after an attack or while aiming; an attack or aiming closes a
		-- tapped or clicked one.
		local fighting = CameraController.isAiming() or os.clock() - attackedAt < Config.MANAGE_ATTACK_PAUSE
		if combat and (CameraController.isAiming() or attackedAt ~= seenAttack) then
			tapRay = nil
		end
		seenAttack = attackedAt
		if clickRay then
			-- A second click on the open card's defense closes it.
			local same = tapRay ~= nil and hovered ~= nil and sellableAt(clickRay) == hovered
			tapRay = if same then nil else clickRay
			clickRay = nil
		end
		if menuOpen and not LoadoutMenu.isOpen() then
			setMenu(false)
		end

		-- A free cursor aims like a finger: the preview follows it and only a click shows a card.
		local cursor = cursorRay()
		local pointing = Ui.touchOnly() or cursor ~= nil
		if tapRay and (not pointing or (not selected and not sellableAt(tapRay))) then
			tapRay = nil
		end
		local camera = workspace.CurrentCamera
		local ray = (if selected then cursor else nil)
			or tapRay
			or camera:ViewportPointToRay(camera.ViewportSize.X / 2, camera.ViewportSize.Y / 2)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local aimedDefense = if cursor and building and not selected then sellableAt(cursor) else nil
		if
			aimedDefense
			and combat
			and not (
				root ~= nil
				and root:IsA("BasePart")
				and BuildRules.inReach(aimedDefense:GetPivot().Position, root.Position)
			)
		then
			aimedDefense = nil
		end
		cursorOnDefense = aimedDefense ~= nil

		if not selected then
			lineStart, dragging = nil, false
		end
		-- Build mode on (a pick, or another one) and off (put away, not placed: that has its own sound).
		local pick = selected
		if pick ~= shownPick then
			if pick then
				Sounds.play("BuildOn")
			elseif not placedPick then
				Sounds.play("BuildOff")
			end
			shownPick = pick
			tickCell = nil
		end
		placedPick = false
		hovered = nil
		local zoneShown = false
		laneTiles.Parent = if selected then workspace else nil
		local hint = if Ui.touchOnly()
			then "Pick a defense · tap one you placed to manage it"
			elseif cursor then `Click a placed trap to manage · [1-{Config.LOADOUT_SLOTS}] · [{Keys.labelOf(
				MENU_KEY
			)}] loadout`
			else `Pick a defense · [1-{Config.LOADOUT_SLOTS}] · [{Keys.labelOf(MENU_KEY)}] loadout`
		if selected then
			hint = updatePreview(selected, ray, character, if root and root:IsA("BasePart") then root else nil)
			zoneShown = zonePart.Parent ~= nil
		else
			clearPreview()
			-- On touch screens and with a free cursor only a tapped or clicked defense gets its card.
			if tapRay ~= nil or (not pointing and (buildPhase or not fighting)) then
				hovered = sellableAt(ray)
				local position = if root and root:IsA("BasePart") then root.Position else nil
				if
					hovered
					and combat
					and not (position and BuildRules.inReach(hovered:GetPivot().Position, position))
				then
					hovered = nil
					tapRay = nil
				end
				if hovered then
					local sweep = if player:GetAttribute(ATTR.HoldManage) == true then " · hold to sweep" else ""
					hint = if mine(hovered)
						then `[{Keys.labelOf(UPGRADE_KEY)}] upgrade · [{Keys.labelOf(REPAIR_KEY)}] repair · [{Keys.labelOf(
							SELL_KEY
						)}] sell{sweep}`
						else `[{Keys.labelOf(UPGRADE_KEY)}] upgrade · [{Keys.labelOf(REPAIR_KEY)}] repair{sweep}`
					showCard(hovered, coins)
					local zone = DefenseRules.readZone(hovered:GetAttributes())
					if zone then
						DefenseModel.placeZone(zonePart, zone, HOVER_ZONE_COLOR)
						zoneShown = true
					end
				end
			end
		end
		showZone(zoneShown)
		managing = hovered ~= nil
		-- A held key acts on what the aim is on: the hovered one, or the one under a free cursor.
		if holding and (selected or CameraController.isAnyMenuOpen() or not building) then
			holding = nil
		end
		local sweeping = hovered
		if not sweeping and aimedDefense and (buildPhase or not fighting) then
			sweeping = aimedDefense
		end
		stepHold(sweeping)
		-- From the bottom up: the bar (unless the card takes its place on a short screen), the tray (keyboards), the
		-- card, the hint.
		local stacked = Ui.fitHeight() >= STACK_ROOM
		-- Nothing of it over an open menu.
		local covered = CameraController.isAnyMenuOpen()
		panel.Visible = building and (stacked or not managing) and not covered
		card.Visible = managing and not covered
		-- Upgrade and the prompts (the shop stall, the Practice lanes) share E: while a card is up on a keyboard, E
		-- upgrades and the prompts step aside.
		local promptsOn = not card.Visible or Ui.touchOnly()
		if ProximityPromptService.Enabled ~= promptsOn then
			ProximityPromptService.Enabled = promptsOn
		end
		hintLabel.Visible = building and not managing and not covered
		-- A new good deploys the tray.
		local tray = ShopRules.readTray(player:GetAttributes())
		local held = 0
		for _ in tray do
			held += 1
		end
		if held > trayHeld then
			trayOpen = true
		end
		trayHeld = held
		-- Keyboards: the tray's toggle beside the bar, its slots deployed in a row over the bar, over trap slots 1-4 (user
		-- 2026-11-16). Touch screens: the grid holds them. While placing there, the grid tucks away (clear of the touch
		-- controls' Cancel; user 2026-11-16), all but a picked always-there tile, which steps to its next piece; its room
		-- is kept, so the hint over it stays put.
		local touch = Ui.touchOnly()
		local tucked = touch and selected ~= nil
		trayToggle.Visible = panel.Visible and not touch
		trayPanel.Visible = panel.Visible and trayOpen and not touch
		panel.BackgroundTransparency = if tucked then 1 else panelGlass
		if panelRim then
			panelRim.Enabled = not tucked
		end
		for _, line in gridDividers do
			line.Visible = touch and not tucked
		end
		loadoutTile.button.Visible = not tucked
		for index, tile in tiles do
			local group = if index > Config.LOADOUT_SLOTS then CYCLE[ALWAYS[index - Config.LOADOUT_SLOTS]] else nil
			tile.button.Visible = not tucked
				or (group ~= nil and #group > 1 and selected ~= nil and table.find(group, selected) ~= nil)
		end
		for _, tile in trayTiles do
			tile.button.Visible = not tucked
		end
		-- Touch screens (user 2026-11-16): the grid centred on the screen, else as near the middle as fits left of the
		-- touch controls (compact when it doesn't fit beside them), over the thumbstick's zone where it must be (a touch
		-- on a tile is the tile's), shrunk a little on the smallest phones; the hint over it, the card from the safe area's left edge, left of the
		-- touch controls' rows over the bottom one. `bottom` is the grid's width, at its left edge. In screen pixels.
		local uiScale = math.max(bottomScale.Scale, 0.01)
		local shrink = 1
		-- How wide the card may be, and the hint, in panel pixels.
		local stackWidth = BAR_WIDTH
		local hintWidth = BAR_WIDTH
		-- The grid's left edge on screen, and the card's x in `bottom` (panel pixels).
		local left, cardX = 0, 0
		if touch then
			local usual, packed = TouchControls.edges()
			local full = GRID_WIDTH * uiScale
			local middle = gui.AbsoluteSize.X / 2
			local packNow = middle + full / 2 > usual - Ui.GAP
			TouchControls.setCompact(packNow)
			local right = (if packNow then packed else usual) - Ui.GAP
			local upper = TouchControls.upperEdge() - Ui.GAP
			shrink = math.clamp((right - Ui.MARGIN) / full, MIN_BAR_SHRINK, 1)
			local wide = full * shrink
			left = math.max(math.min(middle - wide / 2, right - wide), Ui.MARGIN)
			cardX = (Ui.MARGIN - left) / uiScale
			stackWidth = math.clamp((upper - Ui.MARGIN) / uiScale, TRAY_WIDTH, BAR_WIDTH)
			hintWidth = GRID_WIDTH * shrink
			if tucked then
				hintWidth = math.min(hintWidth, math.max(upper - left, 0) / uiScale)
			end
		else
			TouchControls.setCompact(false)
		end
		barScale.Scale = shrink
		trayScale.Scale = shrink
		fitCard(math.floor(stackWidth))
		local trayLeft = (slotAt(2) - Ui.PAD) * shrink
		local trayRight = trayLeft + TRAY_WIDTH * shrink
		local height = 0
		-- The hint: over the bar, or right of the deployed tray (user 2026-11-15), not over it.
		local trayRow: number? = nil
		local hintBeside = not touch and trayPanel.Visible and hintLabel.Visible
		hintLabel.TextWrapped = hintBeside
		for _, object in { panel, trayPanel, card, hintLabel } :: { GuiObject } do
			if object == hintLabel and hintBeside and trayRow then
				hintLabel.Position = UDim2.new(0, trayRight + Ui.GAP, 1, -trayRow)
				hintLabel.Size = UDim2.fromOffset(math.max(stackWidth - trayRight - Ui.GAP, 0), BAR_HEIGHT * shrink)
			elseif object.Visible then
				if object == trayPanel then
					trayRow = height
				elseif object == hintLabel then
					hintLabel.Size = UDim2.fromOffset(hintWidth, HINT_HEIGHT)
				end
				local x = if object == trayPanel then trayLeft elseif object == card then cardX else 0
				object.Position = UDim2.new(0, x, 1, -height)
				local scaled = object == panel or object == trayPanel
				height += object.Size.Y.Offset * (if scaled then shrink else 1) + Ui.GAP
			end
		end
		trayToggle.Position = UDim2.new(0, BAR_WIDTH + Ui.GAP, 1, 0)
		height = math.max(height - Ui.GAP, 1)
		local bottomWidth = if touch
			then GRID_WIDTH * shrink
			elseif trayToggle.Visible then BAR_WIDTH + Ui.GAP + TOGGLE_WIDTH
			else BAR_WIDTH
		if bottom.Size.Y.Offset ~= height or bottom.Size.X.Offset ~= bottomWidth then
			bottom.Size = UDim2.fromOffset(bottomWidth, height)
		end
		-- Centred, or at the grid's left edge on touch screens.
		if touch then
			bottom.AnchorPoint = Vector2.new(0, 1)
			bottom.Position = UDim2.new(0, left, 1, -Ui.MARGIN)
		else
			bottom.AnchorPoint = Vector2.new(0.5, 1)
			bottom.Position = UDim2.new(0.5, 0, 1, -Ui.MARGIN)
		end
		if highlight.Adornee ~= hovered then
			highlight:Destroy()
			highlight = newHighlight()
			highlight.Adornee = hovered
			highlight.Parent = hovered
		end
		hintLabel.Text = Ui.hint(hint)
		placeButton.Visible = building and selected ~= nil
		turnButton.Visible = placeButton.Visible and selected ~= nil and Config.DEFENSES[selected].turns == true
		cancelButton.Visible = placeButton.Visible
		lineButton.Visible = placeButton.Visible and Config.DEFENSES[selected :: string].line == true
		lineButton.Text = if lineStart then "LINE\nOFF" else "LINE"
		Ui.paint(lineButton, if lineStart then COLOR.Good else nil)
		local fits = target ~= nil and target.problem == nil
		Ui.paint(placeButton, if fits then COLOR.Good else COLOR.Off, fits)
		-- In the coins lesson, short of coins still counts (the tutorial's hint shows where to try it).
		fitsNow = fits or (target ~= nil and target.problem == PROBLEM_TEXT.TooPoor and shortStep())
		local keys = Ui.key(Keys.labelOf(MENU_KEY)) ~= ""
		local weapon = player:GetAttribute(WeaponRules.ATTR.Weapon)
		kitTile.set(if typeof(weapon) == "string" then weapon else nil, {
			rimmed = menuOpen or ShopMenu.isOpen(),
			level = false,
		})
		local kitOpen = menuOpen or ShopMenu.loadoutOpen()
		loadoutTile.set(nil, {
			key = if keys then Keys.labelOf(MENU_KEY) else nil,
			rimmed = kitOpen,
			level = false,
			empty = "",
		})
		-- The first time the loadout opens, the pulse stops for good.
		if kitOpen and loadoutFound == false then
			loadoutFound = true
			markSeen:FireServer("LoadoutButton")
		end
		-- Pulses in the build phase until then, unless the tutorial keeps the loadout shut.
		pulse.Visible = loadoutFound == false
			and building
			and loadoutTile.button.Visible
			and state:GetAttribute(MatchRules.ATTR.Phase) == "Build"
			and TutorialRules.lockedText(player:GetAttributes(), "Loadout") == nil
		if pulse.Visible then
			local t = (os.clock() % PULSE_PERIOD) / PULSE_PERIOD
			local grow = 2 * (PULSE_START + PULSE_GROW * t)
			pulse.Size = UDim2.fromOffset(SLOT + grow, SLOT + grow)
			pulseRing.Transparency = t * t
		end

		local attributes = player:GetAttributes()
		for index, tile in tiles do
			local id = entry(index)
			local stats = id and Config.DEFENSES[id]
			-- Free ones left (a Barricade Bundle): no price, their count in the top right.
			local gifts = freeCount(id)
			local cost = if stats and gifts == 0 then stats.cost else 0
			tile.set(id, {
				key = if not keys
					then nil
					elseif index <= Config.LOADOUT_SLOTS then Keys.labelOf(NUMBER_KEYS[index])
					else Keys.labelOf(ALWAYS_KEYS[index - Config.LOADOUT_SLOTS]),
				price = if stats then { icon = "Coin", text = tostring(cost) } else nil,
				mark = if gifts > 0 then `×{gifts}` else nil,
				faded = stats ~= nil and coins < cost,
				-- Locked while the tutorial teaches something else (open while it steps toward one of its pieces).
				locked = id ~= nil
					and not TutorialRules.mayPlace(attributes, id)
					and not (
						index > Config.LOADOUT_SLOTS
						and TutorialRules.mayCycle(attributes, CYCLE[ALWAYS[index - Config.LOADOUT_SLOTS]])
					),
				rimmed = stats ~= nil and id == selected,
				preview = rented[index] == true,
				level = false,
				empty = "",
			})
		end
		for slot, tile in trayTiles do
			tile.set(tray[slot], {
				key = if keys then Keys.labelOf(TRAY_KEYS[slot]) else nil,
				level = false,
				empty = "",
			})
		end
		toggleTile.set(nil, {
			key = if keys then Keys.labelOf(TRAY_TOGGLE_KEY) else nil,
			mark = if held > 0 then `×{held}` else "",
			rimmed = trayOpen,
			level = false,
			empty = "",
		})
	end)
end

return BuildController

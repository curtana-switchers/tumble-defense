--!strict
-- In the build phase, the build menu and placement (the coin counter is MatchHud's). Aiming always uses the
-- crosshair at screen center. C opens the loadout menu (LoadoutMenu: weapon and starter traps, LoadoutRules.swapCost)
-- and frees the cursor (CameraController.setMenuOpen) so it, the build menu and the card can be clicked; C again,
-- its Close button, leaving the build phase or another menu closing it (ShopMenu) closes it. While it or the shop
-- is open, number keys and slot buttons don't pick a defense: a toast (Ui.toast) says to close it first. Opening
-- the shop puts away the defense being placed.
-- The menu lists the loadout's trap slots (LoadoutRules.slotAttr), then the defenses always in it (the Barricade, key
-- G). Pick a defense (button or key) and a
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
-- its zone and a card beside the menu (tier, HP and state, what the next tier changes and costs): T or the card's
-- button upgrades it (RequestUpgradeDefense; not while Broken), V or the card's button repairs it when damaged
-- (RequestRepairDefense, BuildRules.repairCost), X or the card's button sells it (RequestSellDefense, less its
-- repair cost; in full while Fresh). A teammate's defense (owner still here) can only be repaired. The camera stays
-- still while the menu is open, so the card keeps its defense while the cursor moves to it. The card works in
-- combat too, where placing doesn't: only for defenses in reach (BuildRules.inReach), not while aiming or for
-- Config.MANAGE_ATTACK_PAUSE after an attack (WeaponController calls `noteAttack`), and at the build menu's spot
-- (which is hidden). Sounds: a clunk when one of this player's defenses appears, coins on
-- selling, a buzz and a toast with the reason on clicking where it won't fit or upgrading what can't be. The server
-- checks everything again (BuildRules.canPlace).
-- On touch screens (TouchControls) a tap on the world aims instead of the crosshair until it's cleared: the
-- preview moves to the tapped cell (Place, Turn and Cancel buttons; Line starts a line at it for a `line` defense,
-- then taps pick its end), or a tapped defense gets its card (tapping
-- off it goes back to the crosshair; in combat only a tap shows a card, and an attack clears it). A Loadout button stands in for C. The touch layout has fingertip-sized
-- slots in a grid at the top right under their hint (each its defense's model over its price, no name), and the card at the top left under Surrender with its
-- Upgrade and Sell in the touch controls (Sell where Loadout was; in combat over the Aim button; Upgrade turns into
-- Repair while it is damaged; `isManaging`). Roblox's player list, which opens over that
-- corner, is off while the touch layout is on.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local CameraController = require(script.Parent.CameraController)
local Config = require(ReplicatedStorage.Shared.Config)
local FlowField = require(ReplicatedStorage.Shared.FlowField)
local DefenseModel = require(ReplicatedStorage.Shared.DefenseModel)
local DefenseRules = require(ReplicatedStorage.Shared.DefenseRules)
local EnemyRules = require(ReplicatedStorage.Shared.EnemyRules)
local Icons = require(ReplicatedStorage.Shared.Icons)
local LoadoutMenu = require(ReplicatedStorage.Shared.LoadoutMenu)
local LoadoutRules = require(ReplicatedStorage.Shared.LoadoutRules)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local OfferCard = require(script.Parent.OfferCard)
local PerkRules = require(ReplicatedStorage.Shared.PerkRules)
local Sounds = require(script.Parent.Parent.Sounds)
local StatsRules = require(ReplicatedStorage.Shared.StatsRules)
local Thumbnail = require(ReplicatedStorage.Shared.Thumbnail)
local TouchControls = require(script.Parent.TouchControls)
local Types = require(ReplicatedStorage.Shared.Types)
local Ui = require(ReplicatedStorage.Shared.Ui)
local UpgradeRules = require(ReplicatedStorage.Shared.UpgradeRules)

local ATTR = BuildRules.ATTR
local COLOR = Ui.COLOR
local BUTTON_HEIGHT = 38
local PANEL_WIDTH = 230
-- On touch screens: the slot grid's width and columns (clear of the coin counter and above the touch controls).
local TOUCH_PANEL_WIDTH = 300
local TOUCH_COLUMNS = 3
local CARD_WIDTH = 240
local CARD_HEIGHT = 278
-- Without its buttons, on touch screens; there it sits below MatchHud's touch vote panel (Ui.TAP + 2 PAD tall).
local TOUCH_CARD_Y = Ui.TAP + 2 * Ui.PAD + Ui.GAP
local TOUCH_CARD_HEIGHT = Ui.TOUCH_TOP_LEFT - TOUCH_CARD_Y
local FITS_COLOR = Color3.fromRGB(90, 230, 110)
local MISSES_COLOR = Color3.fromRGB(250, 200, 60)
local LANE_COLOR = Color3.fromRGB(255, 240, 150)
local LANE_TRANSPARENCY = 0.75
local BLOCKED_COLOR = Color3.fromRGB(240, 70, 70)
local ROUTE_COLOR = Color3.fromRGB(255, 255, 255)
local ROUTE_WIDTH = 0.35
local BREAK_COLOR = Color3.fromRGB(255, 60, 60)
local PREVIEW_TRANSPARENCY = 0.45
local HOVER_ZONE_COLOR = COLOR.Coin
-- How far the aim ray looks for a grid, in studs.
local RAY_LENGTH = 300
local MENU_KEY = Enum.KeyCode.C
local ROTATE_KEY = Enum.KeyCode.R
local CANCEL_KEY = Enum.KeyCode.Q
local SELL_KEY = Enum.KeyCode.X
local UPGRADE_KEY = Enum.KeyCode.T
local REPAIR_KEY = Enum.KeyCode.V
-- One per defense that is always in the loadout, in menu order.
local ALWAYS_KEYS = { Enum.KeyCode.G }
local NUMBER_KEYS = {
	Enum.KeyCode.One,
	Enum.KeyCode.Two,
	Enum.KeyCode.Three,
	Enum.KeyCode.Four,
	Enum.KeyCode.Five,
	Enum.KeyCode.Six,
}
assert(#NUMBER_KEYS >= Config.LOADOUT_SLOTS, "BuildController needs a number key per loadout slot")
local ALWAYS: { Types.DefenseId } = {}
for _, id in BuildRules.IDS do
	if Config.DEFENSES[id].always then
		table.insert(ALWAYS, id)
	end
end
assert(#ALWAYS <= #ALWAYS_KEYS, "BuildController needs a key per defense that is always in the loadout")

local PROBLEM_TEXT: { [string]: string } = {
	WrongSurface = "Goes on a %s",
	Blocked = "Space taken",
	TooFar = "Too far away",
	TooPoor = "Not enough coins",
	Seals = "Would block every path",
	PlayerInside = "A player is in the way",
}

local BuildController = {}

local selected: Types.DefenseId? = nil
local managing = false
local attackedAt = -math.huge

-- True while a defense is picked for placing (left mouse places instead of attacking).
function BuildController.isPlacing(): boolean
	return selected ~= nil
end

-- True while the card of a defense shows (its Upgrade and Sell touch buttons too).
function BuildController.isManaging(): boolean
	return managing
end

-- This player just attacked: the card stays away for a moment in combat.
function BuildController.noteAttack()
	attackedAt = os.clock()
end

-- The grids DefenseService published, with their NoBuild cells blocked.
local function readGrids(state: Instance): { Types.Grid }
	local grids = {}
	while true do
		local index = #grids + 1
		local cframe = state:GetAttribute(BuildRules.gridAttr(index))
		local size = state:GetAttribute(BuildRules.gridSizeAttr(index))
		if typeof(cframe) ~= "CFrame" or typeof(size) ~= "Vector3" then
			break
		end
		table.insert(grids, BuildRules.newGrid(cframe, size))
	end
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
	BuildRules.block(grids, boxes)
	return grids
end

function BuildController.start()
	local player = Players.LocalPlayer
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
	local grids = readGrids(ReplicatedStorage:WaitForChild(BuildRules.FOLDER))
	local defenses = workspace:WaitForChild(BuildRules.DEFENSES_FOLDER)
	local enemyFolder = ReplicatedStorage:WaitForChild(EnemyRules.FOLDER)
	local field = EnemyRules.readField(enemyFolder:GetAttributes())
	local routes = field.routes
	local groundY = EnemyRules.groundY(field)
	local zonePart = DefenseModel.zonePart()
	local walkGrid, walkSpawns, walkGoals =
		FlowField.decode(ReplicatedStorage:WaitForChild(FlowField.FOLDER):GetAttributes())

	-- One flat tile per lane cell, shown while placing; rebuilt when the routes change.
	local laneTiles = Instance.new("Folder")
	laneTiles.Name = "LaneTiles"
	local function buildLaneTiles()
		laneTiles:ClearAllChildren()
		for _, cframe in BuildRules.laneCells(grids, routes) do
			local tile = Instance.new("Part")
			tile.Anchored = true
			tile.CanCollide = false
			tile.CanQuery = false
			tile.CanTouch = false
			tile.CastShadow = false
			tile.Material = Enum.Material.SmoothPlastic
			tile.Color = LANE_COLOR
			tile.Transparency = LANE_TRANSPARENCY
			tile.Size = Vector3.new(Config.GRID_CELL_SIZE - 0.3, 0.05, Config.GRID_CELL_SIZE - 0.3)
			tile.CFrame = cframe * CFrame.new(0, 0.14, 0)
			tile.Parent = laneTiles
		end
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

	local panel = Ui.panel(gui, "Build")
	Ui.legacyScaled(panel)
	local titleLabel = Ui.line(panel, "Title", 6, 26, nil, "Heading")
	local hintLabel = Ui.line(panel, "Hint", 0, 34, nil, "Small")

	local menuOpen = false
	local function setMenu(open: boolean)
		menuOpen = open
		CameraController.setMenuOpen("Loadout", open)
		LoadoutMenu.setOpen(open)
	end
	-- Set before the state folder replicates.
	local sandbox = state:GetAttribute(MatchRules.ATTR.Sandbox) == true
	LoadoutMenu.start({
		swapCost = function()
			local wave = state:GetAttribute(MatchRules.ATTR.Wave)
			return if sandbox then 0 else LoadoutRules.swapCost(if typeof(wave) == "number" then wave else 0)
		end,
		freeHint = if sandbox
			then "Studio sandbox · every swap free in the build phase"
			else "Free until wave 1 starts",
		sandbox = sandbox,
		closeKey = MENU_KEY.Name,
		onClose = function()
			setMenu(false)
		end,
		onDenied = function()
			Sounds.play("PlaceDenied")
		end,
		onTooPoor = function()
			OfferCard.report("ShortCoins")
		end,
	})

	-- The ray of the last tap on the world (touch screens), aimed along instead of the crosshair while set.
	local tapRay: Ray? = nil
	TouchControls.onTap(function(position)
		local phase = state:GetAttribute(MatchRules.ATTR.Phase)
		if gui.Enabled and (phase == "Build" or phase == "Combat") then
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
	local slotAttrs: { [string]: true } = {}
	for index = 1, Config.LOADOUT_SLOTS do
		slotAttrs[LoadoutRules.slotAttr(index)] = true
	end
	player.AttributeChanged:Connect(function(name)
		if slotAttrs[name] then
			slots = LoadoutRules.readSlots(player:GetAttributes())
		end
	end)

	-- Button `index`'s defense: a slot's, then the ones always in the loadout.
	local function entry(index: number): Types.DefenseId?
		return if index <= Config.LOADOUT_SLOTS then slots[index] else ALWAYS[index - Config.LOADOUT_SLOTS]
	end
	-- Each slot button: its defense's model with its key on a brass tab (with a keyboard), its name, and its price
	-- after a coin.
	local buttons: { TextButton } = {}
	local slotViews: { ViewportFrame } = {}
	local slotNames: { TextLabel } = {}
	local slotKeys: { TextLabel } = {}
	local slotPrices: { Icons.Tag } = {}
	local slotShown: { [number]: string | false } = {}
	for index = 1, Config.LOADOUT_SLOTS + #ALWAYS do
		local button = Ui.button(panel, `Slot{index}`)
		button.Activated:Connect(function()
			local id = entry(index)
			if id and not menuBlocks() then
				choose(id)
			end
		end)
		local view = Thumbnail.new(button)
		local key = Ui.label(button, "Key", nil, "Small")
		key.Position = UDim2.fromOffset(-4, -1)
		key.Size = UDim2.fromOffset(18, 16)
		key.BackgroundTransparency = 0
		key.BackgroundColor3 = COLOR.Brass
		key.TextColor3 = COLOR.Ink
		key.TextStrokeTransparency = 1
		key.ZIndex = 2
		local keyCorner = Instance.new("UICorner")
		keyCorner.CornerRadius = UDim.new(0, 4)
		keyCorner.Parent = key
		slotKeys[index] = key
		local name = Ui.label(button, "ItemName")
		name.TextXAlignment = Enum.TextXAlignment.Left
		name.TextWrapped = false
		local price = Icons.tag(button, "Price", "Small")
		price.label.TextColor3 = COLOR.Coin
		buttons[index], slotViews[index], slotNames[index], slotPrices[index] = button, view, name, price
		slotShown[index] = false
	end

	-- The managed defense's card in `cardSpot`, which covers the build menu: left of its top in the build phase,
	-- in its place in combat. On touch screens `cardSpot` is at the top left.
	local cardSpot = Instance.new("Frame")
	cardSpot.Name = "CardSpot"
	cardSpot.BackgroundTransparency = 1
	cardSpot.Parent = gui
	Ui.legacyScaled(cardSpot)
	local card = Ui.panel(cardSpot, "Card")
	card.Visible = false
	local cardTitle = Ui.line(card, "Title", 6, 26, nil, "Heading")
	local cardState = Icons.tag(card, "State")
	cardState.frame.AnchorPoint = Vector2.new(0.5, 0)
	cardState.frame.Position = UDim2.new(0.5, 0, 0, 32)
	-- Its own match stats (StatsService): damage and kills.
	local cardStats = Icons.tag(card, "Stats", "Small")
	cardStats.frame.AnchorPoint = Vector2.new(0.5, 0)
	cardStats.frame.Position = UDim2.new(0.5, 0, 0, 58)
	cardStats.label.TextColor3 = COLOR.Brass
	local cardNext = Ui.line(card, "Next", 80, 72, nil, "Small")
	cardNext.TextXAlignment = Enum.TextXAlignment.Left
	cardNext.TextYAlignment = Enum.TextYAlignment.Top
	local upgradeButton = Ui.button(card, "Upgrade")
	upgradeButton.Position = UDim2.fromOffset(Ui.PAD, 158)
	upgradeButton.Size = UDim2.new(1, -2 * Ui.PAD, 0, BUTTON_HEIGHT - 4)
	local repairButton = Ui.button(card, "Repair")
	repairButton.Position = UDim2.fromOffset(Ui.PAD, 198)
	repairButton.Size = UDim2.new(1, -2 * Ui.PAD, 0, BUTTON_HEIGHT - 4)
	local sellButton = Ui.button(card, "Sell")
	sellButton.Position = UDim2.fromOffset(Ui.PAD, 238)
	sellButton.Size = UDim2.new(1, -2 * Ui.PAD, 0, BUTTON_HEIGHT - 4)
	Ui.paint(sellButton, COLOR.Sell)
	-- Each card button: its words on the left, its price after a coin on the right.
	local function priced(button: TextButton): Icons.Tag
		button.TextXAlignment = Enum.TextXAlignment.Left
		local price = Icons.tag(button, "Price")
		price.frame.AnchorPoint = Vector2.new(1, 0.5)
		price.frame.Position = UDim2.fromScale(1, 0.5)
		return price
	end
	local upgradePrice, repairPrice, sellPrice = priced(upgradeButton), priced(repairButton), priced(sellButton)

	-- Right middle; on touch screens top right under the top right bar (Settings, TEST) as a grid of big slots with
	-- the hint over them (MatchHud's status panel already says BUILD), keeping the bottom corners for touch controls.
	local function layout(touch: boolean)
		-- Off: Tab shows the match stats (StatsView), whose team table lists everyone.
		pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.PlayerList, false)
		local width = if touch then TOUCH_PANEL_WIDTH else PANEL_WIDTH
		local columns = if touch then TOUCH_COLUMNS else 1
		local slotHeight = Ui.tap(BUTTON_HEIGHT)
		local each = (width - 2 * Ui.PAD - (columns - 1) * Ui.GAP) / columns
		local rows = math.ceil(#buttons / columns)
		local height = if touch
			then 36 + rows * (slotHeight + Ui.GAP) - Ui.GAP + Ui.PAD
			else 82 + #buttons * (slotHeight + Ui.GAP)
		panel.Size = UDim2.fromOffset(width, height)
		panel.AnchorPoint = Vector2.new(1, if touch then 0 else 0.5)
		panel.Position = if touch
			then UDim2.new(1, -Ui.MARGIN, 0, Ui.topRightBottom())
			else UDim2.new(1, -Ui.MARGIN, 0.5, 0)
		titleLabel.Visible = not touch
		titleLabel.Text = Ui.hint(`BUILD · [{MENU_KEY.Name}] loadout`)
		hintLabel.Position = UDim2.fromOffset(Ui.PAD, if touch then 6 else height - 42)
		hintLabel.Size = UDim2.new(1, -2 * Ui.PAD, 0, if touch then 26 else 34)
		-- The button's padding leaves this much of its height inside.
		local inner = slotHeight - 4
		local viewSize = if touch then inner - 22 else inner
		for index, button in buttons do
			local column, row = (index - 1) % columns, (index - 1) // columns
			button.Position = UDim2.fromOffset(Ui.PAD + column * (each + Ui.GAP), 36 + row * (slotHeight + Ui.GAP))
			button.Size = UDim2.fromOffset(each, slotHeight)
			local view, name, price = slotViews[index], slotNames[index], slotPrices[index]
			view.AnchorPoint = Vector2.new(if touch then 0.5 else 0, 0)
			view.Position = UDim2.fromScale(if touch then 0.5 else 0, 0)
			view.Size = UDim2.fromOffset(viewSize, viewSize)
			name.Visible = not touch
			name.Position = UDim2.fromOffset(viewSize + 4, 0)
			name.Size = UDim2.new(1, -viewSize - 48, 1, 0)
			slotKeys[index].Visible = not touch
			price.frame.AnchorPoint = if touch then Vector2.new(0.5, 1) else Vector2.new(1, 0.5)
			price.frame.Position = if touch then UDim2.fromScale(0.5, 1) else UDim2.fromScale(1, 0.5)
		end

		cardSpot.AnchorPoint = if touch then Vector2.zero else panel.AnchorPoint
		cardSpot.Position = if touch then UDim2.fromOffset(Ui.MARGIN, Ui.MARGIN) else panel.Position
		cardSpot.Size = if touch then UDim2.fromOffset(CARD_WIDTH, Ui.TOUCH_TOP_LEFT) else panel.Size
		card.AnchorPoint = if touch then Vector2.zero else Vector2.new(1, 0)
		card.Position = if touch then UDim2.fromOffset(0, TOUCH_CARD_Y) else UDim2.fromOffset(-10, 0)
		card.Size = UDim2.fromOffset(CARD_WIDTH, if touch then TOUCH_CARD_HEIGHT else CARD_HEIGHT)
		-- The touch card stops under the tier changes.
		cardNext.Size = UDim2.new(1, -2 * Ui.PAD, 0, if touch then TOUCH_CARD_HEIGHT - 80 - Ui.PAD / 2 else 72)
		upgradeButton.Visible = not touch
		repairButton.Visible = not touch
		sellButton.Visible = not touch
	end
	Ui.onLayout(layout)
	Ui.onScale(function()
		layout(Ui.touchOnly())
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
	local hovered: Model? = nil

	-- The routes enemies would take with the previewed pieces placed, drawn over the floor; rebuilt only when the
	-- pieces or the routes change.
	local routeLines = Instance.new("Folder")
	routeLines.Name = "RoutePreview"
	local routeKey = ""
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
		local y = groundY + 0.3
		local newRoutes: { FlowField.Route } = FlowField.routes(grid, walkSpawns, walkGoals, closed, breakable) or {}
		for _, route in newRoutes do
			for k = 2, #route.points do
				local a, b = route.points[k - 1], route.points[k]
				a, b = Vector3.new(a.X, y, a.Z), Vector3.new(b.X, y, b.Z)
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
				routePart(Vector3.one * 1.2, CFrame.new(center.X, groundY + stats.height + 1, center.Z), BREAK_COLOR)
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

	-- True when this player may upgrade and sell `defense`: it's theirs, or its owner left.
	local function mine(defense: Model): boolean
		local owner = defense:GetAttribute(ATTR.Owner)
		return owner == player.UserId or typeof(owner) ~= "number" or Players:GetPlayerByUserId(owner) == nil
	end

	local function sell()
		if hovered and not mine(hovered) then
			Ui.toast("A teammate's · only repairs")
			Sounds.play("PlaceDenied")
		elseif hovered then
			sellDefense:FireServer(hovered)
			Sounds.play("SellDefense")
		end
	end

	-- A defense's HP and max HP, the coins a repair would cost and whether one is under way.
	local function condition(defense: Model): (number, number, number, boolean)
		local hp = defense:GetAttribute(ATTR.Hp) :: number? or 0
		local maxHp = defense:GetAttribute(ATTR.MaxHp) :: number? or 0
		local cost = BuildRules.repairCost(defense:GetAttribute(ATTR.Spent) :: number? or 0, hp, maxHp)
		return hp, maxHp, cost, defense:GetAttribute(ATTR.RepairEnd) ~= nil
	end

	local function repair()
		local defense = hovered
		if not defense then
			return
		end
		local hp, maxHp, cost, repairing = condition(defense)
		local coins = player:GetAttribute(ATTR.Coins) :: number? or 0
		local problem = if repairing
			then "Already repairing"
			elseif hp >= maxHp then "Not damaged"
			elseif coins < cost then `Not enough coins · need {cost}`
			else nil
		if problem then
			Ui.toast(problem)
			Sounds.play("PlaceDenied")
			if coins < cost and state:GetAttribute(MatchRules.ATTR.Phase) == "Build" then
				OfferCard.report("ShortCoins")
			end
		else
			repairDefense:FireServer(defense)
			Sounds.play("RepairStart")
		end
	end

	local function upgrade()
		local defense = hovered
		if not defense then
			return
		end
		if not mine(defense) then
			Ui.toast("A teammate's · only repairs")
			Sounds.play("PlaceDenied")
			return
		elseif defense:GetAttribute(ATTR.Broken) == true then
			Ui.toast("Broken · repair it first")
			Sounds.play("PlaceDenied")
			return
		end
		local tier = UpgradeRules.tier(defense:GetAttribute(ATTR.Tier))
		local coins = player:GetAttribute(ATTR.Coins) :: number? or 0
		local id = defense:GetAttribute(ATTR.Defense) :: string
		local problem = UpgradeRules.problem(id, tier, coins)
		if problem then
			local nextTier = UpgradeRules.nextTier(id, tier)
			Ui.toast(
				if problem == "TooPoor" and nextTier
					then `Not enough coins · need {nextTier.cost}`
					else "Already at max tier"
			)
			Sounds.play("PlaceDenied")
			if problem == "TooPoor" and state:GetAttribute(MatchRules.ATTR.Phase) == "Build" then
				OfferCard.report("ShortCoins")
			end
		else
			upgradeDefense:FireServer(defense)
		end
	end
	upgradeButton.Activated:Connect(upgrade)
	repairButton.Activated:Connect(repair)
	sellButton.Activated:Connect(sell)
	-- The touch Upgrade button repairs instead while the defense is damaged and not already repairing.
	local function needsRepair(defense: Model?): boolean
		if not defense then
			return false
		end
		local hp, maxHp, _, repairing = condition(defense)
		return hp < maxHp and not repairing
	end

	local function place()
		local from = target and target.from
		lineStart = nil
		if not selected or not target then
			return
		end
		if target.problem then
			Ui.toast(target.problem)
			Sounds.play("PlaceDenied")
			if target.problem == PROBLEM_TEXT.TooPoor then
				OfferCard.report("ShortCoins")
			end
		elseif from and (from[1] ~= target.x or from[2] ~= target.z) then
			placeLine:FireServer(selected, target.grid, from[1], from[2], target.x, target.z)
		else
			placeDefense:FireServer(selected, target.grid, target.x, target.z, rotation)
		end
	end
	local function turn(by: number)
		rotation = (rotation + by) % 4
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
	local loadoutButton = TouchControls.add("Loadout", "Second")
	loadoutButton.Activated:Connect(function()
		setMenu(not menuOpen)
	end)
	-- A round touch button showing an icon over a price after a coin; with no icon, its own words instead.
	local function iconPad(button: TextButton): (kind: Icons.Kind?, text: string) -> ()
		local icon = Icons.make(button, "Upgrade", 28)
		icon.Position = UDim2.fromScale(0.5, 0.34)
		local price = Icons.tag(button, "Price", "Small")
		price.frame.AnchorPoint = Vector2.new(0.5, 0.5)
		price.frame.Position = UDim2.fromScale(0.5, 0.74)
		local shown: Icons.Kind? = nil
		return function(kind: Icons.Kind?, text: string)
			if kind and kind ~= shown then
				Icons.paint(icon, kind)
			end
			shown = kind
			icon.Visible = kind ~= nil
			price.frame.Visible = kind ~= nil
			price.set("Coin", text)
			button.Text = if kind then "" else text
		end
	end
	local touchUpgrade = TouchControls.add("Upgrade", "UpperJump")
	local showTouchUpgrade = iconPad(touchUpgrade)
	touchUpgrade.Activated:Connect(function()
		if needsRepair(hovered) then
			repair()
		else
			upgrade()
		end
	end)
	local touchSell = TouchControls.add("Sell", "Second")
	local showTouchSell = iconPad(touchSell)
	touchSell.Activated:Connect(sell)
	Ui.paint(touchSell, COLOR.Sell)

	-- Fills the card for `defense` with this player's `coins`.
	local function showCard(defense: Model, coins: number)
		local id = defense:GetAttribute(ATTR.Defense) :: string
		local tier = UpgradeRules.tier(defense:GetAttribute(ATTR.Tier))
		local stats = UpgradeRules.stats(id, tier)
		if not stats then
			return
		end
		local upgradable = #stats.upgrades > 0
		cardTitle.Text = if upgradable
			then `{stats.displayName} · Tier {tier}/{UpgradeRules.MAX_TIER}`
			else stats.displayName
		local time = workspace:GetServerTimeNow()
		local hp, maxHp, repairCost, repairing = condition(defense)
		local broken = defense:GetAttribute(ATTR.Broken) == true
		local dazedFor = (defense:GetAttribute(ATTR.DazedUntil) :: number? or 0) - time
		local repairFor = math.max((defense:GetAttribute(ATTR.RepairEnd) :: number? or 0) - time, 0)
		local status = if repairing
			then `Repairing · {math.ceil(repairFor)}s`
			elseif broken then "BROKEN"
			elseif dazedFor > 0 then `Dazed · {math.ceil(dazedFor)}s`
			else "Working"
		cardState.set("Heart", `{math.ceil(hp)}/{maxHp} · {status}`)
		cardState.label.TextColor3 = if broken then COLOR.Bad else COLOR.Cream
		local damage = defense:GetAttribute(StatsRules.ATTR.Damage) :: number? or 0
		local kills = defense:GetAttribute(StatsRules.ATTR.Kills) :: number? or 0
		cardStats.set("Skull", `{kills} kills · {StatsRules.short(damage)} damage`)
		local nextTier = UpgradeRules.nextTier(id, tier)
		if nextTier then
			local lines = { `Upgrade to tier {tier + 1}:` }
			for _, change in UpgradeRules.changes(id, tier) do
				table.insert(lines, `  {UpgradeRules.describe(change)}`)
			end
			cardNext.Text = table.concat(lines, "\n")
			upgradeButton.Text = `{Ui.key(UPGRADE_KEY.Name)}Upgrade`
			upgradePrice.set("Coin", tostring(nextTier.cost))
			showTouchUpgrade("Upgrade", tostring(nextTier.cost))
		else
			cardNext.Text = if upgradable then "Fully upgraded" else "No upgrades"
			upgradeButton.Text = if upgradable then "Max tier" else "No upgrades"
			showTouchUpgrade(nil, if upgradable then "MAX" else "—")
		end
		upgradePrice.frame.Visible = nextTier ~= nil
		local own = mine(defense)
		local able = own and UpgradeRules.problem(id, tier, coins) == nil and not broken
		Ui.paint(upgradeButton, if able then COLOR.Good else COLOR.Off, able)
		Ui.paint(touchUpgrade, if able then COLOR.Good else COLOR.Off, able)
		local mayRepair = hp < maxHp and not repairing
		repairButton.Text = if repairing
			then "Repairing…"
			elseif mayRepair then `{Ui.key(REPAIR_KEY.Name)}Repair`
			else "Not damaged"
		repairPrice.set("Coin", tostring(repairCost))
		repairPrice.frame.Visible = mayRepair
		local affordable = mayRepair and coins >= repairCost
		Ui.paint(repairButton, if affordable then COLOR.Good else COLOR.Off, affordable)
		if mayRepair then
			showTouchUpgrade("Repair", tostring(repairCost))
			Ui.paint(touchUpgrade, if affordable then COLOR.Good else COLOR.Off, affordable)
		end
		local fresh = defense:GetAttribute(ATTR.Fresh) == true
		local refund = BuildRules.refund(defense:GetAttribute(ATTR.Spent) :: number? or 0, hp, maxHp, fresh)
		local owner = if own then nil else Players:GetPlayerByUserId(defense:GetAttribute(ATTR.Owner) :: number)
		sellButton.Text = if owner
			then `{owner.DisplayName}'s`
			elseif fresh then `{Ui.key(SELL_KEY.Name)}Sell (full)`
			else `{Ui.key(SELL_KEY.Name)}Sell`
		sellPrice.set("Coin", tostring(refund))
		sellPrice.frame.Visible = own
		if own then
			showTouchSell("Sell", tostring(refund))
		else
			showTouchSell(nil, "—")
		end
		Ui.paint(sellButton, if own then COLOR.Sell else COLOR.Off, own)
		Ui.paint(touchSell, if own then COLOR.Sell else COLOR.Off, own)
	end

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or not gui.Enabled then
			return
		elseif input.KeyCode == SELL_KEY then
			sell()
			return
		elseif input.KeyCode == UPGRADE_KEY then
			upgrade()
			return
		elseif input.KeyCode == REPAIR_KEY then
			repair()
			return
		elseif state:GetAttribute(MatchRules.ATTR.Phase) ~= "Build" then
			return
		end
		local number = table.find(NUMBER_KEYS, input.KeyCode)
		local always = table.find(ALWAYS_KEYS, input.KeyCode)
		local picked = if number then slots[number] elseif always then ALWAYS[always] else nil
		if picked then
			if not menuBlocks() then
				choose(picked)
			end
		elseif input.KeyCode == MENU_KEY then
			setMenu(not menuOpen)
		elseif input.KeyCode == CANCEL_KEY or (input.UserInputType == Enum.UserInputType.MouseButton2 and selected) then
			-- Also drops a line being dragged.
			dragging = false
			choose(nil)
		elseif input.KeyCode == ROTATE_KEY then
			local shift = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift)
				or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)
			turn(if shift then -1 else 1)
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
			if selected and Config.DEFENSES[selected].line and target then
				-- Placed on release, as a line if the aim moved.
				dragging = true
				lineStart = { grid = target.grid, x = target.x, z = target.z }
			else
				place()
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 and dragging then
			dragging = false
			place()
		end
	end)

	defenses.ChildAdded:Connect(function(defense)
		if defense:GetAttribute(ATTR.Owner) == player.UserId and defense:IsA("Model") and defense.PrimaryPart then
			local stats = Config.DEFENSES[defense:GetAttribute(ATTR.Defense) :: string]
			Sounds.play(stats and stats.placeSound or "PlaceDefense", defense.PrimaryPart.Position)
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
	local function occupiedCells(): { [string]: boolean }
		local cells = placedCells
		if not cells then
			local made: { [string]: boolean } = {}
			for _, defense in defenses:GetChildren() do
				local placed = Config.DEFENSES[defense:GetAttribute(ATTR.Defense) :: string]
				local index, px, pz =
					defense:GetAttribute(ATTR.Grid), defense:GetAttribute(ATTR.X), defense:GetAttribute(ATTR.Z)
				if placed and typeof(index) == "number" and typeof(px) == "number" and typeof(pz) == "number" then
					for _, key in BuildRules.cellKeys(index, px, pz, placed.size) do
						made[key] = true
					end
				end
			end
			placedCells = made
			cells = made
		end
		return table.clone(cells :: { [string]: boolean })
	end

	-- The defense under the crosshair (anyone's: any may be repaired), or nil.
	local function sellableAt(ray: Ray): Model?
		local result = workspace:Raycast(ray.Origin, ray.Direction.Unit * RAY_LENGTH, sellParams)
		local model = result and result.Instance:FindFirstAncestorOfClass("Model")
		return if model and model.Parent == defenses then model else nil
	end

	-- Updates the preview for `id` under the aim ray; returns the hint to show.
	local function updatePreview(id: Types.DefenseId, ray: Ray, character: Model?, root: BasePart?): string
		local stats = Config.DEFENSES[id]
		local ignore: { Instance } = { defenses }
		if character then
			table.insert(ignore, character)
		end
		for _, model in previews do
			table.insert(ignore, model)
		end
		previewParams.FilterDescendantsInstances = ignore
		local result = workspace:Raycast(ray.Origin, ray.Direction.Unit * RAY_LENGTH, previewParams)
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
			showZone(false)
			return `{if Ui.touchOnly() then "Tap" else "Aim at"} a {BuildRules.surfaceText(stats)}`
		end
		local start = lineStart
		if start and (start.grid ~= gridIndex or not stats.line) then
			start = nil
		end

		local occupied = occupiedCells()
		local coins = player:GetAttribute(ATTR.Coins) :: number? or 0
		local pieces, turns = { { x, z } }, rotation
		if start then
			pieces, turns = BuildRules.line(start.x, start.z, x, z, Config.LINE_MAX)
		end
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
		for k, piece in pieces do
			local problem: Types.PlaceProblem? = BuildRules.canPlace(
				grids,
				occupied,
				stats,
				gridIndex,
				piece[1],
				piece[2],
				coins - fitting * stats.cost,
				root and root.Position
			)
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
		target = {
			grid = gridIndex,
			x = x,
			z = z,
			from = if start then { start.x, start.z } else nil,
			problem = problemText,
		}
		local center = BuildRules.footprintCFrame(grid, x, z, stats.size, 0).Position
		-- With the player's Specializations for it, as the server places it (reach).
		local specs = PerkRules.decodeSet(player:GetAttribute(PerkRules.ATTR.Perks)).specs[id] or {}
		local fitted = PerkRules.specialize(stats, specs)
		local zone = DefenseRules.zone(grid, fitted, x, z, turns, groundY)
		local reaches = stats.kind == "Block"
			or BuildRules.reachesLane(routes, center, fitted.reach) and DefenseRules.reachesGround(zone, groundY)

		if previewId ~= id then
			clearPreview()
			previewId = id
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
			return `{warning}Line of {fitting} · {fitting * stats.cost} coins`
		elseif Ui.touchOnly() then
			if stats.line then
				return `{warning}Tap a spot, then Place or Line`
			end
			return if reaches then "Tap a spot, then Place" else "Won't reach the path · place anyway"
		elseif stats.line then
			return `{warning}Click to place · drag for a line · [R] turn`
		end
		return if reaches
			then "Click to place · [R] turn · [Q]/right-click cancel"
			else "Won't reach the path · click to place anyway"
	end

	RunService.RenderStepped:Connect(function()
		local inMatch = player:GetAttribute(MatchRules.ATTR.InMatch) == true
		local phase = state:GetAttribute(MatchRules.ATTR.Phase)
		gui.Enabled = inMatch and phase ~= "Ended" and phase ~= "BuyIn" and phase ~= "Perk"
		local building = gui.Enabled and phase == "Build"
		local combat = gui.Enabled and phase == "Combat"
		panel.Visible = building
		local coins = player:GetAttribute(ATTR.Coins) :: number? or 0
		if
			not building
			or (selected and not LoadoutRules.slotOf(slots, selected) and not Config.DEFENSES[selected].always)
		then
			if selected or not combat then
				tapRay = nil
			end
			selected = nil
			if menuOpen then
				setMenu(false)
			end
		end
		-- The shop puts the picked defense away: no placing while it's open.
		if selected and CameraController.isMenuOpen("Shop") then
			choose(nil)
			dragging, lineStart = false, nil
		end
		-- In combat: never right after an attack or while aiming, and on touch screens only for a tap.
		local fighting = CameraController.isAiming() or os.clock() - attackedAt < Config.MANAGE_ATTACK_PAUSE
		if combat and fighting then
			tapRay = nil
		end
		if menuOpen and not LoadoutMenu.isOpen() then
			setMenu(false)
		end

		if tapRay and (not Ui.touchOnly() or (not selected and not sellableAt(tapRay))) then
			tapRay = nil
		end
		local camera = workspace.CurrentCamera
		local ray = tapRay or camera:ViewportPointToRay(camera.ViewportSize.X / 2, camera.ViewportSize.Y / 2)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")

		if not selected then
			lineStart, dragging = nil, false
		end
		hovered = nil
		local zoneShown = false
		laneTiles.Parent = if selected then workspace else nil
		local hint = `Pick a defense · [1-{Config.LOADOUT_SLOTS}]`
		if selected then
			hint = updatePreview(selected, ray, character, if root and root:IsA("BasePart") then root else nil)
			zoneShown = zonePart.Parent ~= nil
		else
			clearPreview()
			if building or (combat and not fighting and (tapRay ~= nil or not Ui.touchOnly())) then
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
					hint = if mine(hovered)
						then `[{UPGRADE_KEY.Name}] upgrade · [{REPAIR_KEY.Name}] repair · [{SELL_KEY.Name}] sell`
						else `[{REPAIR_KEY.Name}] repair`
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
		card.Visible = managing
		if not Ui.touchOnly() then
			card.Position = if building then UDim2.fromOffset(-10, 0) else UDim2.fromScale(1, 0)
		end
		if highlight.Adornee ~= hovered then
			highlight:Destroy()
			highlight = newHighlight()
			highlight.Adornee = hovered
			highlight.Parent = hovered
		end
		hintLabel.Text = Ui.hint(hint)
		placeButton.Visible = building and selected ~= nil
		turnButton.Visible = placeButton.Visible
		cancelButton.Visible = placeButton.Visible
		lineButton.Visible = placeButton.Visible and Config.DEFENSES[selected :: string].line == true
		lineButton.Text = if lineStart then "LINE\nOFF" else "LINE"
		Ui.paint(lineButton, if lineStart then COLOR.Good else nil)
		local fits = target ~= nil and target.problem == nil
		Ui.paint(placeButton, if fits then COLOR.Good else COLOR.Off, fits)
		touchUpgrade.Visible = managing
		touchSell.Visible = managing
		TouchControls.setSlot(touchSell, if building then "Second" else "UpperSecond")
		loadoutButton.Visible = building and not selected and not hovered
		loadoutButton.Text = if menuOpen then "CLOSE" else "KIT"

		for index, button in buttons do
			local id = entry(index)
			local stats = id and Config.DEFENSES[id]
			local affordable = stats ~= nil and coins >= stats.cost
			slotKeys[index].Text = if index <= Config.LOADOUT_SLOTS
				then tostring(index)
				else ALWAYS_KEYS[index - Config.LOADOUT_SLOTS].Name
			if slotShown[index] ~= (id or false) then
				slotShown[index] = id or false
				Thumbnail.show(slotViews[index], id)
			end
			slotNames[index].Text = if stats then stats.displayName else "Empty"
			slotPrices[index].set(if stats then "Coin" else nil, if stats then tostring(stats.cost) else "")
			local color = if stats and id == selected then stats.color elseif affordable then nil else COLOR.Off
			Ui.paint(button, color, affordable)
			local faded = if affordable then 0 else 0.45
			slotNames[index].TextTransparency = faded
			slotPrices[index].label.TextTransparency = faded
			slotViews[index].ImageTransparency = faded
		end
	end)
end

return BuildController

--!strict
-- In the build phase, the build menu and placement (the coin counter is MatchHud's). Aiming always uses the
-- crosshair at screen center. B opens the loadout menu (LoadoutMenu: weapon and starter traps, LoadoutRules.swapCost)
-- and frees the cursor (CameraController.setMenuOpen) so it, the build menu and the card can be clicked; B again,
-- its Close button, leaving the build phase or another menu closing it (ShopMenu) closes it. While it or the shop
-- is open, number keys and slot buttons don't pick a defense: a toast (Ui.toast) says to close it first.
-- The menu lists the loadout's trap slots (LoadoutRules.slotAttr). Pick a defense (button or number key) and a
-- see-through preview snaps to the grid under the crosshair: green
-- where it fits, yellow where its reach misses every enemy lane (still placeable), red with the reason where
-- not; the cells enemies walk over are tinted meanwhile, and the defense's zone (DefenseRules.zone) shows in the
-- same color. A wall trap whose zone stays above the enemies counts as missing too. Left mouse places (RequestPlaceDefense), R turns it, Q or the
-- same key again puts it away. With nothing picked, aiming at a defense you may manage highlights it, shows
-- its zone and a card beside the menu (tier, HP, what the next tier changes and costs): U or the card's button
-- upgrades it (RequestUpgradeDefense), X or the card's button sells it (RequestSellDefense). The camera stays
-- still while the menu is open, so the card keeps its defense while the cursor moves to it. The card works in
-- combat too, where placing doesn't: only for defenses in reach (BuildRules.inReach), not while aiming or for
-- Config.MANAGE_ATTACK_PAUSE after an attack (WeaponController calls `noteAttack`), and at the build menu's spot
-- (which is hidden). Sounds: a clunk when one of this player's defenses appears, coins on
-- selling, a buzz and a toast with the reason on clicking where it won't fit or upgrading what can't be. The server
-- checks everything again (BuildRules.canPlace).
-- On touch screens (TouchControls) a tap on the world aims instead of the crosshair until it's cleared: the
-- preview moves to the tapped cell (Place, Turn and Cancel buttons), or a tapped defense gets its card (tapping
-- off it goes back to the crosshair; in combat only a tap shows a card, and an attack clears it). A Loadout button stands in for B. The touch layout has fingertip-sized
-- slots in a grid at the top right under their hint, and the card at the top left under Surrender with its
-- Upgrade and Sell in the touch controls (Sell where Loadout was; in combat over the Aim button; `isManaging`). Roblox's player list, which opens over that
-- corner, is off while the touch layout is on.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local CameraController = require(script.Parent.CameraController)
local Config = require(ReplicatedStorage.Shared.Config)
local DefenseModel = require(ReplicatedStorage.Shared.DefenseModel)
local DefenseRules = require(ReplicatedStorage.Shared.DefenseRules)
local EnemyRules = require(ReplicatedStorage.Shared.EnemyRules)
local LoadoutMenu = require(ReplicatedStorage.Shared.LoadoutMenu)
local LoadoutRules = require(ReplicatedStorage.Shared.LoadoutRules)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Sounds = require(script.Parent.Parent.Sounds)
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
local CARD_HEIGHT = 214
-- Without its buttons, on touch screens; there it sits below MatchHud's touch vote panel (Ui.TAP + 2 PAD tall).
local TOUCH_CARD_HEIGHT = 134
local TOUCH_CARD_Y = Ui.TAP + 2 * Ui.PAD + Ui.GAP
local CARD_TEXT_SIZE = 16
local FITS_COLOR = Color3.fromRGB(90, 230, 110)
local MISSES_COLOR = Color3.fromRGB(250, 200, 60)
local LANE_COLOR = Color3.fromRGB(255, 240, 150)
local LANE_TRANSPARENCY = 0.75
local BLOCKED_COLOR = Color3.fromRGB(240, 70, 70)
local PREVIEW_TRANSPARENCY = 0.45
local HOVER_ZONE_COLOR = COLOR.Coin
-- How far the aim ray looks for a grid, in studs.
local RAY_LENGTH = 300
local MENU_KEY = Enum.KeyCode.B
local ROTATE_KEY = Enum.KeyCode.R
local CANCEL_KEY = Enum.KeyCode.Q
local SELL_KEY = Enum.KeyCode.X
local UPGRADE_KEY = Enum.KeyCode.U
local NUMBER_KEYS = {
	Enum.KeyCode.One,
	Enum.KeyCode.Two,
	Enum.KeyCode.Three,
	Enum.KeyCode.Four,
	Enum.KeyCode.Five,
	Enum.KeyCode.Six,
}
assert(#NUMBER_KEYS >= Config.LOADOUT_SLOTS, "BuildController needs a number key per loadout slot")

local PROBLEM_TEXT: { [string]: string } = {
	WrongSurface = "Goes on a %s",
	Blocked = "Space taken",
	TooFar = "Too far away",
	TooPoor = "Not enough coins",
	Seals = "Would block every path",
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
	local sellDefense = Remotes.get("RequestSellDefense")
	local upgradeDefense = Remotes.get("RequestUpgradeDefense")

	local gui = Ui.screen("BuildMenu")
	gui.Enabled = false

	local panel = Ui.panel(gui, "Build")
	Ui.scaled(panel)
	local titleLabel = Ui.line(panel, "Title", 6, 26)
	local hintLabel = Ui.line(panel, "Hint", 0, 34)
	hintLabel.TextWrapped = true

	local menuOpen = false
	local function setMenu(open: boolean)
		menuOpen = open
		CameraController.setMenuOpen("Loadout", open)
		LoadoutMenu.setOpen(open)
	end
	LoadoutMenu.start({
		swapCost = function()
			local wave = state:GetAttribute(MatchRules.ATTR.Wave)
			return LoadoutRules.swapCost(if typeof(wave) == "number" then wave else 0)
		end,
		freeHint = "Free until wave 1 starts",
		closeKey = MENU_KEY.Name,
		onClose = function()
			setMenu(false)
		end,
		onDenied = function()
			Sounds.play("PlaceDenied")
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

	local buttons: { TextButton } = {}
	for index = 1, Config.LOADOUT_SLOTS do
		local button = Ui.button(panel, `Slot{index}`)
		button.Activated:Connect(function()
			if slots[index] and not menuBlocks() then
				choose(slots[index])
			end
		end)
		buttons[index] = button
	end

	-- The managed defense's card in `cardSpot`, which covers the build menu: left of its top in the build phase,
	-- in its place in combat. On touch screens `cardSpot` is at the top left.
	local cardSpot = Instance.new("Frame")
	cardSpot.Name = "CardSpot"
	cardSpot.BackgroundTransparency = 1
	cardSpot.Parent = gui
	Ui.scaled(cardSpot)
	local card = Ui.panel(cardSpot, "Card")
	card.Visible = false
	local cardTitle = Ui.line(card, "Title", 6, 26)
	local cardState = Ui.line(card, "State", 34, 18)
	local cardNext = Ui.line(card, "Next", 58, 72)
	cardNext.TextScaled = false
	cardNext.TextSize = CARD_TEXT_SIZE
	cardNext.TextXAlignment = Enum.TextXAlignment.Left
	cardNext.TextYAlignment = Enum.TextYAlignment.Top
	local upgradeButton = Ui.button(card, "Upgrade")
	upgradeButton.Position = UDim2.fromOffset(Ui.PAD, 134)
	upgradeButton.Size = UDim2.new(1, -2 * Ui.PAD, 0, BUTTON_HEIGHT - 4)
	local sellButton = Ui.button(card, "Sell")
	sellButton.Position = UDim2.fromOffset(Ui.PAD, 174)
	sellButton.Size = UDim2.new(1, -2 * Ui.PAD, 0, BUTTON_HEIGHT - 4)
	Ui.paint(sellButton, COLOR.Sell)

	-- Right middle; on touch screens top right as a grid of big slots with the hint over them (MatchHud's status
	-- panel already says BUILD), keeping the bottom corners for touch controls.
	Ui.onLayout(function(touch)
		pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.PlayerList, not touch)
		local width = if touch then TOUCH_PANEL_WIDTH else PANEL_WIDTH
		local columns = if touch then TOUCH_COLUMNS else 1
		local slotHeight = Ui.tap(BUTTON_HEIGHT)
		local each = (width - 2 * Ui.PAD - (columns - 1) * Ui.GAP) / columns
		local rows = math.ceil(Config.LOADOUT_SLOTS / columns)
		local height = if touch
			then 36 + rows * (slotHeight + Ui.GAP) - Ui.GAP + Ui.PAD
			else 82 + Config.LOADOUT_SLOTS * (slotHeight + Ui.GAP)
		panel.Size = UDim2.fromOffset(width, height)
		panel.AnchorPoint = Vector2.new(1, if touch then 0 else 0.5)
		panel.Position = if touch then UDim2.new(1, -Ui.MARGIN, 0, Ui.MARGIN) else UDim2.new(1, -Ui.MARGIN, 0.5, 0)
		titleLabel.Visible = not touch
		titleLabel.Text = Ui.hint(`BUILD · [{MENU_KEY.Name}] loadout`)
		hintLabel.Position = UDim2.fromOffset(Ui.PAD, if touch then 6 else height - 42)
		hintLabel.Size = UDim2.new(1, -2 * Ui.PAD, 0, if touch then 26 else 34)
		for index, button in buttons do
			local column, row = (index - 1) % columns, (index - 1) // columns
			button.Position = UDim2.fromOffset(Ui.PAD + column * (each + Ui.GAP), 36 + row * (slotHeight + Ui.GAP))
			button.Size = UDim2.fromOffset(each, slotHeight)
		end

		cardSpot.AnchorPoint = if touch then Vector2.zero else panel.AnchorPoint
		cardSpot.Position = if touch then UDim2.fromOffset(Ui.MARGIN, Ui.MARGIN) else panel.Position
		cardSpot.Size = if touch then UDim2.fromOffset(CARD_WIDTH, TOUCH_CARD_Y + TOUCH_CARD_HEIGHT) else panel.Size
		card.AnchorPoint = if touch then Vector2.zero else Vector2.new(1, 0)
		card.Position = if touch then UDim2.fromOffset(0, TOUCH_CARD_Y) else UDim2.fromOffset(-10, 0)
		card.Size = UDim2.fromOffset(CARD_WIDTH, if touch then TOUCH_CARD_HEIGHT else CARD_HEIGHT)
		upgradeButton.Visible = not touch
		sellButton.Visible = not touch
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
	local preview: Model? = nil
	local previewId: Types.DefenseId? = nil
	-- Where the preview is, for the next click; `problem` says why it can't be placed there (nil when it fits).
	local target: { grid: number, x: number, z: number, problem: string? }? = nil
	local hovered: Model? = nil

	-- Shows or hides the zone part, touching Parent only on a change (re-adding it every frame flickers).
	local function showZone(shown: boolean)
		local parent = if shown then workspace else nil
		if zonePart.Parent ~= parent then
			zonePart.Parent = parent
		end
	end

	local function clearPreview()
		if preview then
			preview:Destroy()
		end
		preview, previewId, target = nil, nil, nil
	end

	local function sell()
		if hovered then
			sellDefense:FireServer(hovered)
			Sounds.play("SellDefense")
		end
	end

	local function upgrade()
		local defense = hovered
		if not defense then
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
		else
			upgradeDefense:FireServer(defense)
		end
	end
	upgradeButton.Activated:Connect(upgrade)
	sellButton.Activated:Connect(sell)

	local function place()
		if not selected or not target then
			return
		end
		if target.problem then
			Ui.toast(target.problem)
			Sounds.play("PlaceDenied")
		else
			placeDefense:FireServer(selected, target.grid, target.x, target.z, rotation)
		end
	end
	local function turn()
		rotation = (rotation + 1) % 4
	end

	local placeButton = TouchControls.add("Place", "Main")
	placeButton.Text = "PLACE"
	placeButton.Activated:Connect(place)
	local turnButton = TouchControls.add("Turn", "Second")
	turnButton.Text = "TURN"
	turnButton.Activated:Connect(turn)
	local cancelButton = TouchControls.add("Cancel", "UpperSecond")
	cancelButton.Text = "CANCEL"
	cancelButton.Activated:Connect(function()
		choose(nil)
	end)
	local loadoutButton = TouchControls.add("Loadout", "Second")
	loadoutButton.Activated:Connect(function()
		setMenu(not menuOpen)
	end)
	local touchUpgrade = TouchControls.add("Upgrade", "UpperJump")
	touchUpgrade.Activated:Connect(upgrade)
	local touchSell = TouchControls.add("Sell", "Second")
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
		cardTitle.Text = `{stats.displayName} · Tier {tier}/{UpgradeRules.MAX_TIER}`
		local dazedFor = (defense:GetAttribute(ATTR.DazedUntil) :: number? or 0) - workspace:GetServerTimeNow()
		cardState.Text = if dazedFor > 0 then `Dazed · {math.ceil(dazedFor)}s` else "Working"
		local nextTier = UpgradeRules.nextTier(id, tier)
		if nextTier then
			local lines = { `Tier {tier + 1}:` }
			for _, change in UpgradeRules.changes(id, tier) do
				table.insert(lines, string.format("  %s %g → %g", change.label, change.from, change.to))
			end
			cardNext.Text = table.concat(lines, "\n")
			upgradeButton.Text = `{Ui.key(UPGRADE_KEY.Name)}Upgrade · {nextTier.cost}`
			touchUpgrade.Text = `UPGRADE\n{nextTier.cost}`
		else
			cardNext.Text = "Fully upgraded"
			upgradeButton.Text = "Max tier"
			touchUpgrade.Text = "MAX"
		end
		local able = UpgradeRules.problem(id, tier, coins) == nil
		Ui.paint(upgradeButton, if able then COLOR.Good else COLOR.Off, able)
		Ui.paint(touchUpgrade, if able then COLOR.Good else COLOR.Off, able)
		local refund = BuildRules.refund(defense:GetAttribute(ATTR.Spent) :: number? or 0)
		sellButton.Text = `{Ui.key(SELL_KEY.Name)}Sell · {refund}`
		touchSell.Text = `SELL\n{refund}`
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
		elseif state:GetAttribute(MatchRules.ATTR.Phase) ~= "Build" then
			return
		end
		local number = table.find(NUMBER_KEYS, input.KeyCode)
		if number and slots[number] then
			if not menuBlocks() then
				choose(slots[number])
			end
		elseif input.KeyCode == MENU_KEY then
			setMenu(not menuOpen)
		elseif input.KeyCode == CANCEL_KEY then
			choose(nil)
		elseif input.KeyCode == ROTATE_KEY then
			turn()
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
			place()
		end
	end)

	defenses.ChildAdded:Connect(function(defense)
		if defense:GetAttribute(ATTR.Owner) == player.UserId and defense:IsA("Model") and defense.PrimaryPart then
			Sounds.play("PlaceDefense", defense.PrimaryPart.Position)
		end
	end)

	-- The defense under the crosshair that this player may sell, or nil.
	local function sellableAt(ray: Ray): Model?
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { defenses }
		local result = workspace:Raycast(ray.Origin, ray.Direction.Unit * RAY_LENGTH, params)
		local model = result and result.Instance:FindFirstAncestorOfClass("Model")
		if not model or model.Parent ~= defenses then
			return nil
		end
		local owner = model:GetAttribute(ATTR.Owner)
		if owner ~= player.UserId and typeof(owner) == "number" and Players:GetPlayerByUserId(owner) then
			return nil
		end
		return model
	end

	-- Updates the preview for `id` under the aim ray; returns the hint to show.
	local function updatePreview(id: Types.DefenseId, ray: Ray, character: Model?, root: BasePart?): string
		local stats = Config.DEFENSES[id]
		if previewId ~= id then
			clearPreview()
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		local ignore: { Instance } = { defenses }
		if character then
			table.insert(ignore, character)
		end
		if preview then
			table.insert(ignore, preview)
		end
		params.FilterDescendantsInstances = ignore
		params.RespectCanCollide = true
		local result = workspace:Raycast(ray.Origin, ray.Direction.Unit * RAY_LENGTH, params)
		local gridIndex = result and BuildRules.gridAt(grids, result.Position)
		local grid = gridIndex and grids[gridIndex]
		local x, z
		if result and grid then
			x, z = BuildRules.snap(grid, result.Position, stats.size)
		end
		if not gridIndex or not grid or not x or not z then
			if preview then
				preview.Parent = nil
			end
			target = nil
			showZone(false)
			return `{if Ui.touchOnly() then "Tap" else "Aim at"} a {BuildRules.surfaceText(stats)}`
		end

		local occupied: { [string]: boolean } = {}
		for _, defense in defenses:GetChildren() do
			local placed = Config.DEFENSES[defense:GetAttribute(ATTR.Defense) :: string]
			local index, px, pz =
				defense:GetAttribute(ATTR.Grid), defense:GetAttribute(ATTR.X), defense:GetAttribute(ATTR.Z)
			if placed and typeof(index) == "number" and typeof(px) == "number" and typeof(pz) == "number" then
				for _, key in BuildRules.cellKeys(index, px, pz, placed.size) do
					occupied[key] = true
				end
			end
		end
		local coins = player:GetAttribute(ATTR.Coins) :: number? or 0
		local problem = BuildRules.canPlace(grids, occupied, stats, gridIndex, x, z, coins, root and root.Position)
		local problemText = problem and string.format(PROBLEM_TEXT[problem], BuildRules.surfaceText(stats))
		target = { grid = gridIndex, x = x, z = z, problem = problemText }
		local center = BuildRules.footprintCFrame(grid, x, z, stats.size, 0).Position
		local zone = DefenseRules.zone(grid, stats, x, z, rotation, groundY)
		local reaches = BuildRules.reachesLane(routes, center, stats.reach)
			and DefenseRules.reachesGround(zone, groundY)

		local cframe, size = BuildRules.bodyOf(grid, stats, x, z, rotation)
		if not preview then
			preview = DefenseModel.build(stats, cframe, size)
			previewId = id
		end
		local model = preview :: Model
		model:PivotTo(cframe)
		local color = if problem then BLOCKED_COLOR elseif reaches then FITS_COLOR else MISSES_COLOR
		DefenseModel.tint(model, color, PREVIEW_TRANSPARENCY)
		model.Parent = workspace
		DefenseModel.placeZone(zonePart, zone, color)
		showZone(true)
		if problemText then
			return problemText
		end
		if Ui.touchOnly() then
			return if reaches then "Tap a spot, then Place" else "Won't reach the path · place anyway"
		end
		return if reaches
			then "Click to place · [R] turn · [Q] cancel"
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
		if not building or (selected and not LoadoutRules.slotOf(slots, selected)) then
			if selected or not combat then
				tapRay = nil
			end
			selected = nil
			if menuOpen then
				setMenu(false)
			end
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
					hint = "[U] upgrade · [X] sell"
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
		local fits = target ~= nil and target.problem == nil
		Ui.paint(placeButton, if fits then COLOR.Good else COLOR.Off, fits)
		touchUpgrade.Visible = managing
		touchSell.Visible = managing
		TouchControls.setSlot(touchSell, if building then "Second" else "UpperSecond")
		loadoutButton.Visible = building and not selected and not hovered
		loadoutButton.Text = if menuOpen then "CLOSE" else "LOADOUT"

		for index, button in buttons do
			local id = slots[index]
			local stats = id and Config.DEFENSES[id]
			local affordable = stats ~= nil and coins >= stats.cost
			local key = Ui.key(tostring(index))
			local split = if Ui.touchOnly() then "\n" else " · "
			button.Text = if stats then `{key}{stats.displayName}{split}{stats.cost}` else `{key}Empty`
			local color = if stats and id == selected then stats.color elseif affordable then nil else COLOR.Off
			Ui.paint(button, color, affordable)
		end
	end)
end

return BuildController

--!strict
-- In the build phase, the build menu and placement (the coin counter is MatchHud's). Aiming always uses the
-- crosshair at screen center. B opens the loadout menu (LoadoutMenu: weapon and starter traps, LoadoutRules.swapCost)
-- and frees the cursor (CameraController.setMenuOpen) so it, the build menu and the card can be clicked; B again,
-- its Close button, picking a defense, leaving the build phase or another menu closing it (ShopMenu) closes it.
-- The menu lists the loadout's trap slots (LoadoutRules.slotAttr). Pick a defense (button or number key) and a
-- see-through preview snaps to the grid under the crosshair: green
-- where it fits, yellow where its reach misses every enemy lane (still placeable), red with the reason where
-- not; the cells enemies walk over are tinted meanwhile, and the defense's zone (DefenseRules.zone) shows in the
-- same color. A wall trap whose zone stays above the enemies counts as missing too. Left mouse places (RequestPlaceDefense), R turns it, Q or the
-- same key again puts it away. With nothing picked, aiming at a defense you may manage highlights it, shows
-- its zone and a card beside the menu (tier, HP, what the next tier changes and costs): U or the card's button
-- upgrades it (RequestUpgradeDefense), X or the card's button sells it (RequestSellDefense). The camera stays
-- still while the menu is open, so the card keeps its defense while the cursor moves to it. Sounds: a clunk when one of this player's defenses appears, coins on
-- selling, a buzz on clicking where it won't fit or upgrading what can't be. The server checks everything again (BuildRules.canPlace).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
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
local Types = require(ReplicatedStorage.Shared.Types)
local UpgradeRules = require(ReplicatedStorage.Shared.UpgradeRules)

local ATTR = BuildRules.ATTR
local FONT = Enum.Font.FredokaOne
local BUTTON_HEIGHT = 38
local IDLE_COLOR = Color3.fromRGB(60, 60, 80)
local POOR_COLOR = Color3.fromRGB(45, 45, 55)
local UPGRADE_COLOR = Color3.fromRGB(70, 150, 90)
local SELL_COLOR = Color3.fromRGB(150, 110, 50)
local CARD_WIDTH = 240
local CARD_TEXT_SIZE = 16
local FITS_COLOR = Color3.fromRGB(90, 230, 110)
local MISSES_COLOR = Color3.fromRGB(250, 200, 60)
local LANE_COLOR = Color3.fromRGB(255, 240, 150)
local LANE_TRANSPARENCY = 0.75
local BLOCKED_COLOR = Color3.fromRGB(240, 70, 70)
local PREVIEW_TRANSPARENCY = 0.45
local HOVER_ZONE_COLOR = Color3.fromRGB(255, 220, 90)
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
}

local BuildController = {}

local selected: Types.DefenseId? = nil

-- True while a defense is picked for placing (left mouse places instead of attacking).
function BuildController.isPlacing(): boolean
	return selected ~= nil
end

local function makeLabel(parent: Instance, text: string, y: number, height: number): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromOffset(8, y)
	label.Size = UDim2.new(1, -16, 0, height)
	label.Font = FONT
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.5
	label.Text = text
	label.Parent = parent
	return label
end

local function makeButton(parent: Instance, y: number, height: number): TextButton
	local button = Instance.new("TextButton")
	button.Position = UDim2.fromOffset(8, y)
	button.Size = UDim2.new(1, -16, 0, height)
	button.Font = FONT
	button.TextScaled = true
	button.TextColor3 = Color3.new(1, 1, 1)
	button.Parent = parent
	Instance.new("UICorner").Parent = button
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 6)
	padding.PaddingRight = UDim.new(0, 6)
	padding.PaddingTop = UDim.new(0, 6)
	padding.PaddingBottom = UDim.new(0, 6)
	padding.Parent = button
	return button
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
	local field = EnemyRules.readField(ReplicatedStorage:WaitForChild(EnemyRules.FOLDER):GetAttributes())
	local routes = field.routes
	local groundY = EnemyRules.groundY(field)
	local zonePart = DefenseModel.zonePart()

	-- One flat tile per lane cell, shown while placing.
	local laneTiles = Instance.new("Folder")
	laneTiles.Name = "LaneTiles"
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
	local placeDefense = Remotes.get("RequestPlaceDefense")
	local sellDefense = Remotes.get("RequestSellDefense")
	local upgradeDefense = Remotes.get("RequestUpgradeDefense")

	local gui = Instance.new("ScreenGui")
	gui.Name = "BuildMenu"
	gui.ResetOnSpawn = false
	gui.Enabled = false

	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(1, 0.5)
	panel.Position = UDim2.new(1, -16, 0.5, 0)
	panel.Size = UDim2.fromOffset(230, 82 + Config.LOADOUT_SLOTS * (BUTTON_HEIGHT + 6))
	panel.BackgroundColor3 = Color3.fromRGB(30, 30, 45)
	panel.BackgroundTransparency = 0.3
	panel.Parent = gui
	Instance.new("UICorner").Parent = panel
	makeLabel(panel, "BUILD · [B] loadout", 6, 26)
	local hintLabel = makeLabel(panel, "", panel.Size.Y.Offset - 42, 34)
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
		closeText = "[B] Close",
		onClose = function()
			setMenu(false)
		end,
	})

	local function choose(id: Types.DefenseId?)
		selected = if id == selected then nil else id
		if selected then
			setMenu(false)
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
		local button = makeButton(panel, 36 + (index - 1) * (BUTTON_HEIGHT + 6), BUTTON_HEIGHT)
		button.Name = `Slot{index}`
		button.Activated:Connect(function()
			if slots[index] then
				choose(slots[index])
			end
		end)
		buttons[index] = button
	end

	-- The managed defense's card, left of the build menu.
	local card = Instance.new("Frame")
	card.AnchorPoint = Vector2.new(1, 0.5)
	card.Position = UDim2.new(1, -16 - panel.Size.X.Offset - 10, 0.5, 0)
	card.Size = UDim2.fromOffset(CARD_WIDTH, 214)
	card.BackgroundColor3 = panel.BackgroundColor3
	card.BackgroundTransparency = panel.BackgroundTransparency
	card.Visible = false
	card.Parent = gui
	Instance.new("UICorner").Parent = card
	local cardTitle = makeLabel(card, "", 6, 26)
	local cardHp = makeLabel(card, "", 34, 18)
	local cardNext = makeLabel(card, "", 58, 72)
	cardNext.TextScaled = false
	cardNext.TextSize = CARD_TEXT_SIZE
	cardNext.TextXAlignment = Enum.TextXAlignment.Left
	cardNext.TextYAlignment = Enum.TextYAlignment.Top
	local upgradeButton = makeButton(card, 134, BUTTON_HEIGHT - 4)
	local sellButton = makeButton(card, 174, BUTTON_HEIGHT - 4)
	sellButton.BackgroundColor3 = SELL_COLOR

	gui.Parent = player:WaitForChild("PlayerGui")

	-- Lives under the hovered defense, so it goes when that defense is sold or destroyed: made anew per hover.
	local function newHighlight(): Highlight
		local made = Instance.new("Highlight")
		made.FillTransparency = 1
		made.OutlineColor = Color3.fromRGB(255, 220, 90)
		-- Occluded flickers against the see-through zone part around the defense.
		made.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		return made
	end
	local highlight = newHighlight()

	local rotation = 0
	local preview: Model? = nil
	local previewId: Types.DefenseId? = nil
	-- Where the preview sits and whether it fits, for the next click.
	local target: { grid: number, x: number, z: number, fits: boolean }? = nil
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
		if UpgradeRules.problem(defense:GetAttribute(ATTR.Defense) :: string, tier, coins) then
			Sounds.play("PlaceDenied")
		else
			upgradeDefense:FireServer(defense)
		end
	end
	upgradeButton.Activated:Connect(upgrade)
	sellButton.Activated:Connect(sell)

	-- Fills the card for `defense` with this player's `coins`.
	local function showCard(defense: Model, coins: number)
		local id = defense:GetAttribute(ATTR.Defense) :: string
		local tier = UpgradeRules.tier(defense:GetAttribute(ATTR.Tier))
		local stats = UpgradeRules.stats(id, tier)
		if not stats then
			return
		end
		cardTitle.Text = `{stats.displayName} · Tier {tier}/{UpgradeRules.MAX_TIER}`
		local hp, maxHp =
			defense:GetAttribute(ATTR.Hp) :: number? or 0, defense:GetAttribute(ATTR.MaxHp) :: number? or 0
		cardHp.Text = `HP {math.ceil(hp)}/{maxHp}`
		local nextTier = UpgradeRules.nextTier(id, tier)
		if nextTier then
			local lines = { `Tier {tier + 1}:` }
			for _, change in UpgradeRules.changes(id, tier) do
				table.insert(lines, string.format("  %s %g → %g", change.label, change.from, change.to))
			end
			cardNext.Text = table.concat(lines, "\n")
			upgradeButton.Text = `[U] Upgrade · {nextTier.cost}`
		else
			cardNext.Text = "Fully upgraded"
			upgradeButton.Text = "Max tier"
		end
		local able = UpgradeRules.problem(id, tier, coins) == nil
		upgradeButton.BackgroundColor3 = if able then UPGRADE_COLOR else POOR_COLOR
		upgradeButton.TextTransparency = if able then 0 else 0.5
		sellButton.Text = `[X] Sell · {BuildRules.refund(defense:GetAttribute(ATTR.Spent) :: number? or 0)}`
	end

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or not gui.Enabled or state:GetAttribute(MatchRules.ATTR.Phase) ~= "Build" then
			return
		end
		local number = table.find(NUMBER_KEYS, input.KeyCode)
		if number and slots[number] then
			choose(slots[number])
		elseif input.KeyCode == MENU_KEY then
			setMenu(not menuOpen)
		elseif input.KeyCode == CANCEL_KEY then
			selected = nil
		elseif input.KeyCode == ROTATE_KEY then
			rotation = (rotation + 1) % 4
		elseif input.KeyCode == SELL_KEY then
			sell()
		elseif input.KeyCode == UPGRADE_KEY then
			upgrade()
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 and selected and target then
			if target.fits then
				placeDefense:FireServer(selected, target.grid, target.x, target.z, rotation)
			else
				Sounds.play("PlaceDenied")
			end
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
			return `Aim at a {string.lower(stats.surface)}`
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
		target = { grid = gridIndex, x = x, z = z, fits = problem == nil }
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
		if problem then
			return string.format(PROBLEM_TEXT[problem], string.lower(stats.surface))
		end
		return if reaches
			then "Click to place · [R] turn · [Q] cancel"
			else "Won't reach the path · click to place anyway"
	end

	RunService.RenderStepped:Connect(function()
		local inMatch = player:GetAttribute(MatchRules.ATTR.InMatch) == true
		local phase = state:GetAttribute(MatchRules.ATTR.Phase)
		gui.Enabled = inMatch and phase ~= "Ended" and phase ~= "BuyIn"
		local building = gui.Enabled and phase == "Build"
		panel.Visible = building
		local coins = player:GetAttribute(ATTR.Coins) :: number? or 0
		if not building or (selected and not LoadoutRules.slotOf(slots, selected)) then
			selected = nil
			if menuOpen then
				setMenu(false)
			end
		end
		if menuOpen and not LoadoutMenu.isOpen() then
			setMenu(false)
		end

		local camera = workspace.CurrentCamera
		local ray = camera:ViewportPointToRay(camera.ViewportSize.X / 2, camera.ViewportSize.Y / 2)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")

		hovered = nil
		local zoneShown = false
		laneTiles.Parent = if selected then workspace else nil
		local hint = `Pick a defense [1-{Config.LOADOUT_SLOTS}]`
		if selected then
			hint = updatePreview(selected, ray, character, if root and root:IsA("BasePart") then root else nil)
			zoneShown = zonePart.Parent ~= nil
		else
			clearPreview()
			if building then
				hovered = sellableAt(ray)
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
		card.Visible = hovered ~= nil
		if highlight.Adornee ~= hovered then
			highlight:Destroy()
			highlight = newHighlight()
			highlight.Adornee = hovered
			highlight.Parent = hovered
		end
		hintLabel.Text = hint

		for index, button in buttons do
			local id = slots[index]
			local stats = id and Config.DEFENSES[id]
			local affordable = stats ~= nil and coins >= stats.cost
			button.Text = if stats then `[{index}] {stats.displayName} · {stats.cost}` else `[{index}] Empty`
			button.BackgroundColor3 = if stats and id == selected
				then stats.color
				elseif affordable then IDLE_COLOR
				else POOR_COLOR
			button.TextTransparency = if affordable then 0 else 0.5
		end
	end)
end

return BuildController

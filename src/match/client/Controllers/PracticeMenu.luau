--!strict
-- The Practice Yard's lane menu (PracticeRules; phone-first), opened from the prompt this client puts on its own
-- lane's post (its PracticeReset button; no one else sees it), as the shop stall's prompt is made (ShopStall). Tap an enemy to send it down your lane, tap
-- a pack size for how many walk it at once (RequestPracticeEnemies; sizes that would put the server over
-- Config.PRACTICE.maxEnemies are greyed out), or Reset lane to clear what you built and start its enemies over
-- (RequestPracticeReset, after a confirm). Enemies your Codex hasn't found show as ??? and can't be picked (the
-- first kind always can). Closes on X, or once you walk away from the post.
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CameraController = require(ReplicatedStorage.Shared.CameraController)
local CodexRules = require(ReplicatedStorage.Shared.CodexRules)
local Config = require(ReplicatedStorage.Shared.Config)
local ConfirmBox = require(ReplicatedStorage.Shared.ConfirmBox)
local EnemyLook = require(ReplicatedStorage.Shared.EnemyLook)
local Icons = require(ReplicatedStorage.Shared.Icons)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local PracticeRules = require(ReplicatedStorage.Shared.PracticeRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Thumbnail = require(ReplicatedStorage.Shared.Thumbnail)
local Types = require(ReplicatedStorage.Shared.Types)
local Ui = require(ReplicatedStorage.Shared.Ui)

local COLOR = Ui.COLOR
local MENU = "PracticeMenu"
local WIDTH = 520
local COLUMNS = 3
local TILE = 112
local NAME = 26
local LABEL = 24
local KINDS_Y = Ui.HEADER + LABEL
local KINDS_ROWS = math.ceil(#Config.PRACTICE.kinds / COLUMNS)
local PACK_LABEL_Y = KINDS_Y + KINDS_ROWS * (TILE + Ui.GAP) + Ui.GAP
local PACK_Y = PACK_LABEL_Y + LABEL
local RESET_Y = PACK_Y + Ui.TOUCH + Ui.PAD
local HEIGHT = RESET_Y + Ui.TOUCH + Ui.PAD
-- The prompt's reach, and the menu closes once you are REACH from the post.
local PROMPT_DISTANCE = 10
local REACH = 16
-- The way enemy pictures look at their model (as the Testing Range's menu).
local LOOK = Vector3.new(0.45, 0.3, -1).Unit

local PracticeMenu = {}

function PracticeMenu.start()
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
	if state:GetAttribute(PracticeRules.ATTR.Practice) ~= true then
		return
	end
	local player = Players.LocalPlayer
	local setEnemies = Remotes.get("RequestPracticeEnemies")
	local reset = Remotes.get("RequestPracticeReset")

	local gui = Ui.screen(MENU, 20)
	local menu = Ui.menu(gui, MENU, "MY LANE")
	menu.Visible = false
	menu.Size = UDim2.fromOffset(WIDTH, HEIGHT)
	Ui.belowTop(menu)
	Ui.scaled(menu)
	local title = menu:FindFirstChild("Title") :: TextLabel
	local close = Ui.closeButton(menu)
	local function label(name: string, text: string, y: number)
		local l = Ui.label(menu, name, text, "Small")
		l.Position = UDim2.fromOffset(Ui.PAD, y)
		l.Size = UDim2.fromOffset(WIDTH - 2 * Ui.PAD - Ui.TOUCH, LABEL)
		l.TextXAlignment = Enum.TextXAlignment.Left
	end
	label("EnemiesLabel", "What walks your lane", Ui.HEADER)
	label("PackLabel", "How many at once", PACK_LABEL_Y)

	-- An enemy tile: its picture and name, or ??? and a lock until the Codex has it.
	type Tile = { button: TextButton, name: TextLabel, lock: Frame, view: ViewportFrame }
	local tiles: { [string]: Tile } = {}
	for i, kind in Config.PRACTICE.kinds do
		local button = Ui.button(menu, kind, "")
		Ui.placeInRow(
			button,
			WIDTH,
			(i - 1) % COLUMNS + 1,
			COLUMNS,
			KINDS_Y + math.floor((i - 1) / COLUMNS) * (TILE + Ui.GAP),
			TILE
		)
		local view = Thumbnail.new(button)
		view.Position = UDim2.fromOffset(4, 4)
		view.Size = UDim2.new(1, -8, 1, -NAME - 4)
		local stats = Config.ENEMIES[kind :: Types.EnemyKind]
		local spell = stats.spells and (Config.SPELLS :: any)[stats.spells[1]] :: Types.SpellStats?
		Thumbnail.showModel(
			view,
			EnemyLook.build(kind, kind :: Types.EnemyKind, stats, spell and spell.color).model,
			LOOK
		)
		local name =
			Ui.label(button, "Name", CodexRules.ENEMIES[kind] and CodexRules.ENEMIES[kind].name or kind, "Small")
		name.AnchorPoint = Vector2.new(0, 1)
		name.Position = UDim2.new(0, 4, 1, -2)
		name.Size = UDim2.new(1, -8, 0, NAME)
		local lock = Icons.make(button, "Lock", 36)
		lock.Position = UDim2.new(0.5, 0, 0.5, -NAME / 2)
		tiles[kind] = { button = button, name = name, lock = lock, view = view }
	end
	local packButtons: { [number]: TextButton } = {}
	for i, pack in Config.PRACTICE.packs do
		local button = Ui.button(menu, `Pack{pack}`, `x{pack}`, "Title")
		Ui.placeInRow(button, WIDTH, i, #Config.PRACTICE.packs, PACK_Y, Ui.TOUCH)
		packButtons[pack] = button
	end
	local resetButton = Ui.button(menu, "Reset", "Reset lane", "Body")
	resetButton.Position = UDim2.fromOffset(Ui.PAD, RESET_Y)
	resetButton.Size = UDim2.fromOffset(WIDTH - 2 * Ui.PAD, Ui.TOUCH)
	Ui.paint(resetButton, COLOR.Bad)
	gui.Parent = player:WaitForChild("PlayerGui")

	local post: BasePart? = nil
	local function myLane(): number?
		local lane = player:GetAttribute(PracticeRules.ATTR.Lane)
		return if typeof(lane) == "number" then lane else nil
	end
	local function current(): (string?, number)
		local lane = myLane()
		if not lane then
			return nil, 0
		end
		local kind = state:GetAttribute(PracticeRules.laneAttr(lane, "Kind"))
		local pack = state:GetAttribute(PracticeRules.laneAttr(lane, "Pack"))
		return if typeof(kind) == "string" then kind else nil, if typeof(pack) == "number" then pack else 0
	end
	local function found(kind: string): boolean
		if kind == Config.PRACTICE.kinds[1] then
			return true
		end
		local key = CodexRules.enemyKey(kind)
		return key ~= nil and table.find(CodexRules.decode(player:GetAttribute(CodexRules.ATTR.Found)), key) ~= nil
	end
	local function refresh()
		local lane = myLane()
		title.Text = if lane then `LANE {lane}` else "MY LANE"
		local kind, pack = current()
		for id, tile in tiles do
			local open = found(id)
			tile.view.Visible = open
			tile.lock.Visible = not open
			tile.name.Text = if open then CodexRules.ENEMIES[id].name else "???"
			Ui.paint(tile.button, if id == kind then COLOR.Good elseif open then nil else COLOR.Off, open)
		end
		local planned = state:GetAttribute(PracticeRules.ATTR.Planned)
		local total = if typeof(planned) == "number" then planned else 0
		for size, button in packButtons do
			local fits = PracticeRules.fits(total, pack, size)
			Ui.paint(button, if size == pack then COLOR.Good elseif fits then nil else COLOR.Off, fits)
		end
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

	for id, tile in tiles do
		tile.button.Activated:Connect(function()
			local _, pack = current()
			if found(id) and pack > 0 then
				setEnemies:FireServer(id, pack)
			end
		end)
	end
	for size, button in packButtons do
		button.Activated:Connect(function()
			local kind, pack = current()
			local planned = state:GetAttribute(PracticeRules.ATTR.Planned)
			if not kind or not PracticeRules.fits(if typeof(planned) == "number" then planned else 0, pack, size) then
				Ui.toast(`At most {Config.PRACTICE.maxEnemies} enemies in the yard`)
				return
			end
			setEnemies:FireServer(kind, size)
		end)
	end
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
	prompt.KeyboardKeyCode = Enum.KeyCode.E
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

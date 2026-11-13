--!strict
-- The tutorial match's guide (TutorialRules, TutorialService; user 2026-11-07: prominent, but the player must see
-- what they're doing). Each new step opens a window in the middle of the screen: its icon, title and what to do
-- (said for touch screens where that differs), the step count, Skip tutorial (ConfirmBox, RequestTutorial "Skip")
-- and Okay (on an Info step RequestTutorial "Next"; on a Task it just closes the window). With the window closed, a
-- Task's short instruction (`hint`) sits over the loadout bar (BuildController.barTop) with Skip step (a passable
-- Task: RequestTutorial "Pass"). The window stays closed until the step is done or skipped (user 2026-11-07). A gold arrow bobs over the step's
-- `marker` (the first part with that tag in the arena). Both step aside while a menu is open. On the Pick step the
-- level pick (PickMenu) opens by itself instead of the window. Only in the tutorial match (TutorialRules.MATCH_ATTR).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BuildController = require(script.Parent.BuildController)
local CameraController = require(ReplicatedStorage.Shared.CameraController)
local ConfirmBox = require(ReplicatedStorage.Shared.ConfirmBox)
local Icons = require(ReplicatedStorage.Shared.Icons)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local PickMenu = require(ReplicatedStorage.Shared.PickMenu)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SettingsMenu = require(ReplicatedStorage.Shared.SettingsMenu)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local TutorialRules = require(ReplicatedStorage.Shared.TutorialRules)
local Ui = require(ReplicatedStorage.Shared.Ui)

local ATTR = TutorialRules.ATTR
local COLOR = Ui.COLOR
-- The window, in panel pixels.
local WIDTH = 460
local ICON = 40
local TITLE_HEIGHT = 26
local TEXT_HEIGHT = 78
local BUTTON_WIDTH = 160
local TEXT_X = 2 * Ui.PAD + ICON
local ROW_Y = Ui.PAD + TITLE_HEIGHT + TEXT_HEIGHT + Ui.GAP
local HEIGHT = ROW_Y + Ui.TOUCH + Ui.PAD
-- The instruction over the loadout bar, in panel pixels.
local STRIP_WIDTH = 460
local STRIP_ICON = 28
local STRIP_SKIP = 120
local STRIP_HEIGHT = Ui.TOUCH + 2 * Ui.PAD
-- Over the HUD and offer cards, under menus.
local ORDER = 9
-- The arrow over a marker: its size in pixels, studs over the part's top, and its bob.
local ARROW = 64
local ARROW_UP = 3
local BOB = 1
local BOB_SPEED = 3
-- Checkpoint gate models (CheckpointService).
local GATE_TAG = "CheckpointGate"

local TutorialGuide = {}

-- The Task's instruction strip (set by `start`).
local stripPanel: Frame? = nil

-- The top of the Task's instruction on screen while it shows, else nil.
function TutorialGuide.top(): number?
	local frame = stripPanel
	if frame and frame.Visible then
		return frame.AbsolutePosition.Y
	end
	return nil
end

function TutorialGuide.start()
	local player = Players.LocalPlayer
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
	if state:GetAttribute(TutorialRules.MATCH_ATTR) ~= true then
		return
	end
	local request = Remotes.get("RequestTutorial")

	local gui = Ui.screen("TutorialGuide", ORDER)

	-- The step's window, in the middle of the screen.
	local window = Ui.panel(gui, "Guide")
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.5)
	window.Size = UDim2.fromOffset(WIDTH, HEIGHT)
	window.BackgroundColor3 = COLOR.Ink
	window.Visible = false
	local stroke = Instance.new("UIStroke")
	stroke.Color = COLOR.Coin
	stroke.Thickness = 2
	stroke.Parent = window
	Ui.scaled(window)
	local icon = Icons.make(window, "Player", ICON)
	icon.Position = UDim2.fromOffset(Ui.PAD + ICON / 2, Ui.PAD + ICON / 2)
	local title = Ui.label(window, "Title", "", "Heading")
	title.Position = UDim2.fromOffset(TEXT_X, Ui.PAD)
	title.Size = UDim2.fromOffset(WIDTH - TEXT_X - Ui.PAD - 70, TITLE_HEIGHT)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextColor3 = COLOR.Coin
	local count = Ui.label(window, "Count", "", "Small")
	count.Position = UDim2.fromOffset(WIDTH - Ui.PAD - 70, Ui.PAD)
	count.Size = UDim2.fromOffset(70, TITLE_HEIGHT)
	count.TextXAlignment = Enum.TextXAlignment.Right
	local text = Ui.label(window, "Text", "", "Body")
	text.Position = UDim2.fromOffset(TEXT_X, Ui.PAD + TITLE_HEIGHT)
	text.Size = UDim2.fromOffset(WIDTH - TEXT_X - Ui.PAD, TEXT_HEIGHT)
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.TextYAlignment = Enum.TextYAlignment.Top
	text.TextWrapped = true
	local skip = Ui.button(window, "Skip", "Skip tutorial", "Small")
	Ui.paint(skip, COLOR.Grey)
	skip.Position = UDim2.fromOffset(Ui.PAD, ROW_Y)
	skip.Size = UDim2.fromOffset(BUTTON_WIDTH, Ui.TOUCH)
	local okay = Ui.button(window, "Okay", "Okay", "Heading")
	Ui.paint(okay, COLOR.Good)
	okay.Position = UDim2.fromOffset(WIDTH - Ui.PAD - BUTTON_WIDTH, ROW_Y)
	okay.Size = UDim2.fromOffset(BUTTON_WIDTH, Ui.TOUCH)

	-- The Task's instruction over the loadout bar, with Skip step.
	local strip = Ui.panel(gui, "Instruction")
	strip.AnchorPoint = Vector2.new(0.5, 1)
	strip.Size = UDim2.fromOffset(STRIP_WIDTH, STRIP_HEIGHT)
	strip.BackgroundColor3 = COLOR.Ink
	strip.Visible = false
	stripPanel = strip
	local stripStroke = Instance.new("UIStroke")
	stripStroke.Color = COLOR.Coin
	stripStroke.Thickness = 2
	stripStroke.Parent = strip
	Ui.scaled(strip)
	local stripIcon = Icons.make(strip, "Player", STRIP_ICON)
	stripIcon.Position = UDim2.fromOffset(Ui.PAD + STRIP_ICON / 2, STRIP_HEIGHT / 2)
	local stripText = Ui.label(strip, "Text", "", "Body")
	stripText.Position = UDim2.fromOffset(2 * Ui.PAD + STRIP_ICON, 0)
	stripText.TextXAlignment = Enum.TextXAlignment.Left
	stripText.TextWrapped = true
	local skipStep = Ui.button(strip, "SkipStep", "Skip step", "Small")
	Ui.paint(skipStep, COLOR.Grey)
	skipStep.Size = UDim2.fromOffset(STRIP_SKIP, Ui.TOUCH)
	skipStep.Position = UDim2.fromOffset(STRIP_WIDTH - Ui.PAD - STRIP_SKIP, Ui.PAD)
	gui.Parent = player:WaitForChild("PlayerGui")

	-- The level pick, opened by itself on the Pick step.
	local pickGui = Ui.screen("TutorialPick", ORDER + 1)
	local pick = PickMenu.new(pickGui)
	pickGui.Parent = player.PlayerGui

	-- The arrow over the current step's marker.
	local arrow = Instance.new("BillboardGui")
	arrow.Name = "TutorialArrow"
	arrow.AlwaysOnTop = true
	arrow.Size = UDim2.fromOffset(ARROW, ARROW)
	arrow.Enabled = false
	local arrowText = Instance.new("TextLabel")
	arrowText.BackgroundTransparency = 1
	arrowText.Size = UDim2.fromScale(1, 1)
	arrowText.Text = "▼"
	arrowText.TextScaled = true
	arrowText.TextColor3 = COLOR.Coin
	arrowText.TextStrokeTransparency = 0
	arrowText.Font = Enum.Font.GothamBlack
	arrowText.Parent = arrow
	arrow.Parent = player.PlayerGui
	local arrowLift = 0

	local current: TutorialRules.Step? = nil
	-- Whether the current step's window is open (each new step opens it; Okay closes it on a Task).
	local windowOpen = false

	-- What the arrow points at for marker tag `tag`, and its height: a checkpoint gate still standing (broken ones
	-- stay down), else the first part with the tag in the arena.
	local function markerOf(tag: string): (Instance?, number)
		local arenas = workspace:FindFirstChild("Arenas")
		if tag == "Checkpoint" then
			for _, gate in CollectionService:GetTagged(GATE_TAG) do
				if gate:IsA("Model") and gate:GetAttribute(MatchRules.ATTR.CheckpointBroken) ~= true then
					return gate, gate:GetExtentsSize().Y
				end
			end
		end
		for _, tagged in CollectionService:GetTagged(tag) do
			if tagged:IsA("BasePart") and arenas and tagged:IsDescendantOf(arenas) then
				return tagged, tagged.Size.Y
			end
		end
		return nil, 0
	end

	local function refresh()
		local step = TutorialRules.get(player:GetAttribute(ATTR.Step))
		local changed = step ~= current
		current = step
		if not step then
			windowOpen = false
			arrow.Enabled = false
			return
		end
		if changed then
			-- The level pick is its own window.
			windowOpen = step.id ~= "Pick"
			Sounds.play("UiClick")
		end
		local touch = Ui.touchOnly()
		Icons.paint(icon, step.icon :: any)
		Icons.paint(stripIcon, step.icon :: any)
		title.Text = step.title
		text.Text = if touch and step.touch then step.touch else step.text
		stripText.Text = (if touch and step.hintTouch then step.hintTouch else step.hint) or step.title
		local index, total = player:GetAttribute(ATTR.Index), player:GetAttribute(ATTR.Count)
		count.Text = if typeof(index) == "number" and typeof(total) == "number" then `{index}/{total}` else ""
		okay.Text = if step.kind == "Info" then "Next" else "Okay"
		local passable = TutorialRules.passable(step)
		skipStep.Visible = passable
		local textWidth = STRIP_WIDTH - 3 * Ui.PAD - STRIP_ICON - (if passable then STRIP_SKIP + Ui.GAP else 0)
		stripText.Size = UDim2.fromOffset(textWidth, STRIP_HEIGHT)
		local target, height = nil, 0
		if step.marker then
			target, height = markerOf(step.marker)
		end
		(arrow :: any).Adornee = target
		arrow.Enabled = target ~= nil
		arrowLift = height / 2 + ARROW_UP
	end

	skip.Activated:Connect(function()
		ConfirmBox.ask({
			icon = "Stop",
			title = "Skip the tutorial?",
			text = "You can play it again any time from the Tinker's Keep pad in the lobby.",
			action = "Skip",
			color = COLOR.Bad,
			onConfirm = function()
				request:FireServer("Skip")
			end,
		})
	end)
	okay.Activated:Connect(function()
		if not current then
			return
		end
		if current.kind == "Info" then
			request:FireServer("Next")
		else
			windowOpen = false
		end
	end)
	skipStep.Activated:Connect(function()
		if current and TutorialRules.passable(current) then
			request:FireServer("Pass")
		end
	end)
	for _, name in { ATTR.Step, ATTR.Index, ATTR.Count } do
		player:GetAttributeChangedSignal(name):Connect(refresh)
	end
	Ui.onLayout(refresh)
	refresh()

	local pickOpen = false
	RunService.RenderStepped:Connect(function()
		-- The level pick on its step, while one waits.
		local wantPick = current ~= nil and current.id == "Pick" and pick.waiting()
		if wantPick ~= pickOpen then
			pickOpen = wantPick
			pick.menu.Visible = wantPick
			CameraController.setMenuOpen("TutorialPick", wantPick)
			if wantPick then
				pick.opened()
			end
		end
		arrow.StudsOffsetWorldSpace = Vector3.new(0, arrowLift + BOB * math.sin(os.clock() * BOB_SPEED), 0)
		-- Out of the way of open menus (the shop), unless it's the pick.
		local menu = (CameraController.isAnyMenuOpen() and not pickOpen) or SettingsMenu.isOpen()
		window.Visible = current ~= nil and windowOpen and not menu and not pickOpen
		strip.Visible = current ~= nil and current.kind == "Task" and not window.Visible and not (menu and not pickOpen)
		if not strip.Visible then
			return
		end
		-- Over the loadout bar's stack (centred on it: it moves left of the touch controls), else at the bottom.
		local offset = gui.AbsolutePosition
		local size = gui.AbsoluteSize
		local barTop, barMiddle = BuildController.barTop()
		local over = barTop ~= nil and not pickOpen
		local bottom = if over then (barTop :: number) - Ui.GAP else offset.Y + size.Y - Ui.MARGIN
		local middle = if over then barMiddle - offset.X else size.X / 2
		-- Never past the screen's edges.
		local half = strip.AbsoluteSize.X / 2
		middle =
			math.clamp(middle, math.min(half + Ui.MARGIN, size.X / 2), math.max(size.X - half - Ui.MARGIN, size.X / 2))
		strip.Position = UDim2.fromOffset(middle, bottom - offset.Y)
	end)
end

return TutorialGuide

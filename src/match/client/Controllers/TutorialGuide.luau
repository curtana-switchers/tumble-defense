--!strict
-- The tutorial match's guide (TutorialRules, TutorialService): a panel under the top bar with the player's current
-- step (its icon, title and what to do, said for touch screens where that differs), the step count, Next on an
-- Info step (RequestTutorial "Next") and Skip tutorial (ConfirmBox, RequestTutorial "Skip"). A gold arrow bobs over
-- the step's `marker` (the first part with that tag in the arena). The panel steps aside while a menu is open. On
-- the Pick step the level pick (PickMenu) opens by itself. Only in the tutorial match (TutorialRules.MATCH_ATTR).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CameraController = require(ReplicatedStorage.Shared.CameraController)
local ConfirmBox = require(ReplicatedStorage.Shared.ConfirmBox)
local Icons = require(ReplicatedStorage.Shared.Icons)
local MatchHud = require(script.Parent.MatchHud)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local PickMenu = require(ReplicatedStorage.Shared.PickMenu)
local SettingsMenu = require(ReplicatedStorage.Shared.SettingsMenu)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local TutorialRules = require(ReplicatedStorage.Shared.TutorialRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Ui = require(ReplicatedStorage.Shared.Ui)

local ATTR = TutorialRules.ATTR
local COLOR = Ui.COLOR
-- In panel pixels.
local WIDTH = 460
local ICON = 40
local TITLE_HEIGHT = 26
local TEXT_HEIGHT = 58
local SKIP_WIDTH = 150
local NEXT_WIDTH = 150
local TEXT_X = 2 * Ui.PAD + ICON
local ROW_Y = Ui.PAD + TITLE_HEIGHT + TEXT_HEIGHT + Ui.GAP
local HEIGHT = ROW_Y + Ui.TOUCH + Ui.PAD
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

function TutorialGuide.start()
	local player = Players.LocalPlayer
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
	if state:GetAttribute(TutorialRules.MATCH_ATTR) ~= true then
		return
	end
	local request = Remotes.get("RequestTutorial")

	local gui = Ui.screen("TutorialGuide", ORDER)
	local panel = Ui.panel(gui, "Guide")
	panel.AnchorPoint = Vector2.new(0.5, 0)
	panel.Size = UDim2.fromOffset(WIDTH, HEIGHT)
	panel.BackgroundColor3 = COLOR.Ink
	panel.Visible = false
	local stroke = Instance.new("UIStroke")
	stroke.Color = COLOR.Coin
	stroke.Thickness = 2
	stroke.Parent = panel
	Ui.scaled(panel)
	local icon = Icons.make(panel, "Player", ICON)
	icon.Position = UDim2.fromOffset(Ui.PAD + ICON / 2, Ui.PAD + ICON / 2)
	local title = Ui.label(panel, "Title", "", "Heading")
	title.Position = UDim2.fromOffset(TEXT_X, Ui.PAD)
	title.Size = UDim2.fromOffset(WIDTH - TEXT_X - Ui.PAD - 70, TITLE_HEIGHT)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextColor3 = COLOR.Coin
	local count = Ui.label(panel, "Count", "", "Small")
	count.Position = UDim2.fromOffset(WIDTH - Ui.PAD - 70, Ui.PAD)
	count.Size = UDim2.fromOffset(70, TITLE_HEIGHT)
	count.TextXAlignment = Enum.TextXAlignment.Right
	local text = Ui.label(panel, "Text", "", "Body")
	text.Position = UDim2.fromOffset(TEXT_X, Ui.PAD + TITLE_HEIGHT)
	text.Size = UDim2.fromOffset(WIDTH - TEXT_X - Ui.PAD, TEXT_HEIGHT)
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.TextYAlignment = Enum.TextYAlignment.Top
	text.TextWrapped = true
	local skip = Ui.button(panel, "Skip", "Skip tutorial", "Small")
	Ui.paint(skip, COLOR.Grey)
	skip.Position = UDim2.fromOffset(Ui.PAD, ROW_Y)
	skip.Size = UDim2.fromOffset(SKIP_WIDTH, Ui.TOUCH)
	local nextButton = Ui.button(panel, "Next", "Next", "Heading")
	Ui.paint(nextButton, COLOR.Good)
	nextButton.Position = UDim2.fromOffset(WIDTH - Ui.PAD - NEXT_WIDTH, ROW_Y)
	nextButton.Size = UDim2.fromOffset(NEXT_WIDTH, Ui.TOUCH)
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
			panel.Visible = false
			arrow.Enabled = false
			return
		end
		Icons.paint(icon, step.icon :: any)
		title.Text = step.title
		text.Text = if Ui.touchOnly() and step.touch then step.touch else step.text
		local index, total = player:GetAttribute(ATTR.Index), player:GetAttribute(ATTR.Count)
		count.Text = if typeof(index) == "number" and typeof(total) == "number" then `{index}/{total}` else ""
		nextButton.Visible = step.kind == "Info"
		local target, height = nil, 0
		if step.marker then
			target, height = markerOf(step.marker)
		end
		(arrow :: any).Adornee = target
		arrow.Enabled = target ~= nil
		arrowLift = height / 2 + ARROW_UP
		if changed then
			Sounds.play("UiClick")
		end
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
	nextButton.Activated:Connect(function()
		if current and current.kind == "Info" then
			request:FireServer("Next")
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
		-- Out of the way of open menus (the shop sits under the top bar too), unless it's the pick.
		local menu = (CameraController.isAnyMenuOpen() and not pickOpen) or SettingsMenu.isOpen()
		panel.Visible = current ~= nil and not menu
		if not panel.Visible then
			return
		end
		local offset = gui.AbsolutePosition
		if pickOpen then
			-- Under the pick menu, at the bottom.
			panel.AnchorPoint = Vector2.new(0.5, 1)
			panel.Position = UDim2.new(0.5, 0, 1, -Ui.MARGIN)
		else
			local spot = MatchHud.promptSpot()
			panel.AnchorPoint = Vector2.new(0.5, 0)
			panel.Position = UDim2.fromOffset(
				spot.AbsolutePosition.X + spot.AbsoluteSize.X / 2 - offset.X,
				spot.AbsolutePosition.Y + spot.AbsoluteSize.Y + Ui.GAP - offset.Y
			)
		end
	end)
end

return TutorialGuide

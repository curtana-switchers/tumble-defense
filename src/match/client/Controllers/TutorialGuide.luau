--!strict
-- The tutorial match's guide (TutorialRules, TutorialService; storyboard: docs/tutorial-storyboard.md), no text.
-- Skip (⏭) sits in the top right bar on every step: one tap turns it into a confirm (✓, its bar running down
-- Config.TUTORIAL_MATCH.skipConfirm seconds), a second tap leaves the tutorial (RequestTutorial "Skip"), else it folds
-- back. A gold arrow bobs over the step's cue arrow (the first part with that tag in the arena), growing and
-- bobbing harder once the step has been up Config.TUTORIAL_MATCH.cueGrow seconds. A Picked step opens the level pick
-- (PickMenu). Locked inputs grey out where they're drawn (TutorialRules.isLive). The guidance kit task builds on
-- this. Only in the tutorial match (TutorialRules.MATCH_ATTR).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CameraController = require(ReplicatedStorage.Shared.CameraController)
local Config = require(ReplicatedStorage.Shared.Config)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local PickMenu = require(ReplicatedStorage.Shared.PickMenu)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local TutorialBeats = require(ReplicatedStorage.Shared.TutorialBeats)
local TutorialRules = require(ReplicatedStorage.Shared.TutorialRules)
local Ui = require(ReplicatedStorage.Shared.Ui)

local ATTR = TutorialRules.ATTR
local COLOR = Ui.COLOR
-- Left of the top right bar's other buttons.
local SKIP_ORDER = -10
-- The confirm's running-down bar, in panel pixels.
local BAR_HEIGHT = 4
-- Over the HUD and offer cards, under menus.
local ORDER = 9
-- The arrow over a cue's marker: its size in pixels, studs over the part's top, its bob; after cueGrow, x GROW and
-- bobbing GROW_SPEED times as fast.
local ARROW = 64
local ARROW_UP = 3
local BOB = 1
local BOB_SPEED = 3
local GROW = 1.5
local GROW_SPEED = 2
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

	-- Skip, in the top right bar.
	local skip = Ui.button(Ui.topRight(), "TutorialSkip", "⏭", "Heading")
	skip.Size = UDim2.fromOffset(Ui.TOUCH, Ui.TOUCH)
	skip.LayoutOrder = SKIP_ORDER
	Ui.paint(skip, COLOR.Grey)
	local bar = Instance.new("Frame")
	bar.Name = "Confirm"
	bar.AnchorPoint = Vector2.new(0, 1)
	bar.Position = UDim2.fromScale(0, 1)
	bar.BorderSizePixel = 0
	bar.BackgroundColor3 = COLOR.Cream
	bar.Visible = false
	bar.Parent = skip
	-- When the confirm folds back (os.clock()), 0 while folded.
	local confirmUntil = 0
	skip.Activated:Connect(function()
		if confirmUntil > os.clock() then
			confirmUntil = 0
			request:FireServer("Skip")
		else
			confirmUntil = os.clock() + Config.TUTORIAL_MATCH.skipConfirm
			Sounds.play("UiClick")
		end
	end)

	-- The level pick, opened by itself on a Picked step.
	local pickGui = Ui.screen("TutorialPick", ORDER + 1)
	local pick = PickMenu.new(pickGui)
	pickGui.Parent = player:WaitForChild("PlayerGui")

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
		local step = TutorialBeats.step(player:GetAttribute(ATTR.Step))
		if step ~= current and step then
			Sounds.play("UiClick")
		end
		current = step
		skip.Visible = player:GetAttribute(ATTR.Step) ~= nil
		local tag = if step and step.cue then step.cue.arrow else nil
		local target, height = nil, 0
		if tag then
			target, height = markerOf(tag)
		end
		(arrow :: any).Adornee = target
		arrow.Enabled = target ~= nil
		arrowLift = height / 2 + ARROW_UP
	end
	player:GetAttributeChangedSignal(ATTR.Step):Connect(refresh)
	refresh()

	local pickOpen = false
	RunService.RenderStepped:Connect(function()
		-- The level pick on its step, while one waits.
		local wantPick = current ~= nil and current.check.kind == "Picked" and pick.waiting()
		if wantPick ~= pickOpen then
			pickOpen = wantPick
			pick.menu.Visible = wantPick
			CameraController.setMenuOpen("TutorialPick", wantPick)
			if wantPick then
				pick.opened()
			end
		end
		-- The cue grows once the step has been up a while.
		local stepAt = player:GetAttribute(ATTR.StepAt)
		local grown = typeof(stepAt) == "number"
			and workspace:GetServerTimeNow() - stepAt >= Config.TUTORIAL_MATCH.cueGrow
		local size = if grown then ARROW * GROW else ARROW
		arrow.Size = UDim2.fromOffset(size, size)
		local speed = if grown then BOB_SPEED * GROW_SPEED else BOB_SPEED
		arrow.StudsOffsetWorldSpace = Vector3.new(0, arrowLift + BOB * math.sin(os.clock() * speed), 0)
		-- The Skip confirm.
		local left = confirmUntil - os.clock()
		local confirming = left > 0
		skip.Text = if confirming then "✓" else "⏭"
		Ui.paint(skip, if confirming then COLOR.Bad else COLOR.Grey)
		bar.Visible = confirming
		bar.Size = UDim2.new(math.clamp(left / Config.TUTORIAL_MATCH.skipConfirm, 0, 1), 0, 0, BAR_HEIGHT)
	end)
end

return TutorialGuide

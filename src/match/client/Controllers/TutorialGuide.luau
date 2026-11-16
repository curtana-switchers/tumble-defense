--!strict
-- The tutorial match's guidance kit (TutorialRules, TutorialService; storyboard: docs/tutorial-storyboard.md), no
-- text. Only in the tutorial match (TutorialRules.MATCH_ATTR). Phones first: sized in panel pixels x Ui.scale().
-- - Skip Tutorial, a wide button under the top right bar on every step (user 2026-11-14: text is fine here): one
--   tap turns it into a confirm (red, its bar running down Config.TUTORIAL_MATCH.skipConfirm seconds), a second
--   tap leaves the tutorial (RequestTutorial "Skip").
-- - World arrow: a gold arrow bobs over the step's target (its tile, else its cue's map spot, else the first part
--   tagged its cue's `arrow` in the arena); while the target is off screen an arrow on the screen's edge points the way.
-- - The valid tiles: a gold glow on the step's tile (ATTR.TileAt, its form's size) or on each cell of its line
--   (ATTR.Tile), with a ghost Barricade on each line cell; BuildController refuses the rest.
-- - Ring: a gold disk on the cue's map spot (where to walk or stand).
-- - Glyph: the cue's input (TutorialRules.Glyph) as keycaps or a mouse on PC (over the input's button when it has
--   one, else low in the middle) and a tapping hand on its button on touch screens, with the cue's icon.
-- - Icon card: ATTR.Card's icons and signs, popped up top middle for Config.TUTORIAL_MATCH.card seconds.
-- - Glow: the cue's `glow` marker (the Core as the basics start) pulses gold; `own`: the player's placed traps glow
--   and the arrow points at the nearest; until its card opens the glyph taps or clicks it.
-- - Chevrons on the ground lead to the target on walk steps, and on any step while it's a walk away; none while
--   the player is held still.
-- - Coins: every enemy that pops (EnemyPops) sends a few coins flying from it into the HUD's purse, which pulses.
-- - Cue escalation: once the step has been up Config.TUTORIAL_MATCH.cueGrow seconds the arrow and glyph grow and
--   bob faster (nothing is done for the player: user 2026-11-13).
-- Locked inputs grey out where they're drawn (TutorialRules.isLive).
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local BuildController = require(script.Parent.BuildController)
local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local CameraController = require(ReplicatedStorage.Shared.CameraController)
local Config = require(ReplicatedStorage.Shared.Config)
local EnemyPops = require(script.Parent.Parent.EnemyPops)
local Icons = require(ReplicatedStorage.Shared.Icons)
local LoadoutRules = require(ReplicatedStorage.Shared.LoadoutRules)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local ProfileRules = require(ReplicatedStorage.Shared.ProfileRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local TutorialBeats = require(ReplicatedStorage.Shared.TutorialBeats)
local TutorialRules = require(ReplicatedStorage.Shared.TutorialRules)
local Ui = require(ReplicatedStorage.Shared.Ui)

local ATTR = TutorialRules.ATTR
local COLOR = Ui.COLOR
local TUTORIAL = Config.TUTORIAL_MATCH
-- Skip Tutorial: its width in panel pixels, its texts (folded, confirming) and its screen's DisplayOrder (the top
-- right bar's).
local SKIP_WIDTH = 150
local SKIP_TEXT, SKIP_CONFIRM_TEXT = "Skip Tutorial", "Tap to skip"
local SKIP_DISPLAY = 6
-- Seconds after the first Skip tap before a second one confirms (a double tap isn't a confirm).
local SKIP_GAP = 0.4
-- Seconds between repeats of the away state to the server.
local AWAY_RESEND = 3
-- The confirm's running-down bar, in panel pixels.
local BAR_HEIGHT = 4
-- Over the HUD, under menus.
local ORDER = 9
-- The arrow over a target: its size in pixels, studs over its top, its bob; after cueGrow, x GROW and bobbing
-- GROW_SPEED times as fast.
local ARROW = 64
local ARROW_UP = 3
local BOB = 1
local BOB_SPEED = 3
local GROW = 1.5
local GROW_SPEED = 2
-- The edge arrow (target off screen): its size and how far in from the screen's edge, in panel pixels.
local EDGE_ARROW = 56
local EDGE_IN = 48
-- The tile's glow: inset from the cell's edge, its thickness and its middle's height off the face, clear of the
-- lane tiles (0.14) and the route preview (0.3) so nothing is coplanar; its transparency pulses between these.
local TILE_INSET = 0.6
local TILE_THICK = 0.08
local TILE_LIFT = 0.42
-- How far under a map spot the gold ring looks for the floor (studs).
local RING_DROP = 12
local TILE_PULSE = NumberRange.new(0.15, 0.6)
-- A ghost line's Barricades (Step `line`): a block on each valid cell, inset this much (more than the glow, so no
-- side is coplanar with it), from GHOST_FROM to GHOST_TO studs off the face, its transparency pulsing between these.
local GHOST_INSET = 1
local GHOST_FROM = 0.6
local GHOST_TO = 3.6
local GHOST_PULSE = NumberRange.new(0.55, 0.85)
-- The ring on a cue's map spot (a walk's goal, where to stand): a flat disk this wide and thick, its middle TILE_LIFT
-- off the ground.
local RING = 7
-- Glyphs, in panel pixels: a keycap, the hand and the cue icon; the hand's tap bob; spacing.
local KEY = 40
-- The mouse glyph's size and how fast its lit button pulses (radians a second).
local MOUSE = Vector2.new(34, 50)
local MOUSE_PULSE = 8
-- How far over the tile (screen pixels at scale 1) the mouse glyph sits while a preview there would place.
local MOUSE_OVER = 24
local HAND = 52
local GLYPH_ICON = 36
local TAP = 8
local TAP_SPEED = 6
-- Without a button to point at, the glyph's middle as a share of the screen.
local GLYPH_HOME = Vector2.new(0.5, 0.64)
-- The Move glyph (playtest 2026-11-13: a hand on the empty thumbstick area read as nothing): on touch a drawn
-- thumbstick (`ring` across, its `knob` pushed up to `reach` toward the target, `speed` pushes a second), centred on
-- the thumbstick area or at `home` (a share of the screen); on PC the WASD keys toward the target lit (a key lights
-- when the way to the target is within about 67 degrees of it: `lit` of the unit direction).
local STICK = { ring = 92, knob = 40, reach = 26, speed = 1.6, home = Vector2.new(0.2, 0.7), lit = 0.38 }
-- Chevrons on the ground from the player toward a Move step's target: at these distances (studs) while short of it
-- by `stop`, each `length` long, `width` wide, `height` thick (the second bar a little thicker: their tops overlap
-- at the tip), lifted `lift` over the ground, pulsing toward the target.
local CHEVRON = { at = { 3.5, 6, 8.5 }, stop = 3, length = 1.6, width = 0.32, height = 0.12, lift = 0.06, speed = 5 }
-- On other steps the chevrons lead to the target while it's farther than this (studs, flat): a walk away.
local CHEVRON_FAR = 12
-- How often the glyph looks for its button again, in seconds.
local FIND_EVERY = 0.4
-- Frames a rebuilt glyph stays hidden while its contents lay out.
local SETTLE_FRAMES = 2
-- The icon card: icon size, sign size, its middle as a share of the screen, pop time.
local CARD_ICON = 56
local CARD_SIGN = 40
local CARD_HOME = Vector2.new(0.5, 0.3)
local CARD_POP = TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
-- The cue's glowing marker: its outline and fill pulse between these transparencies.
local MARK_FILL = NumberRange.new(0.45, 0.85)
-- Coins flying into the purse from a popped enemy: how many, their size (panel pixels), flight time, the gap
-- between them, at most this many in the air; the purse's pulse.
local COIN_FLIGHT = { count = 3, size = 22, time = 0.5, stagger = 0.07, most = 18 }
local COIN_FLY = TweenInfo.new(COIN_FLIGHT.time, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local PURSE_PULSE = TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local PURSE_GROW = 1.2
-- Checkpoint gate models (CheckpointService).
local GATE_TAG = "CheckpointGate"

-- What each glyph shows: keycaps (PC), a mouse with the button to click lit (PC), and the GUI button it points at (its name,
-- searched in the ScreenGui `screen` when given: the shop's loadout bar has Slot buttons too), on touch screens with a
-- tapping hand. `menu`: the glyph's input is in a menu, so it stays up while menus are open (every other glyph hides
-- then: what it points at is covered).
type GlyphSpec = {
	keys: { string }?,
	mouse: ("Left" | "Right")?,
	button: string?,
	screen: string?,
	menu: boolean?,
	-- Once placing has begun (BuildController.isPlacing): while the preview fits (placeFits) the glyph shows the place
	-- input instead (the hand on the touch Place button; on PC the mouse, left button lit, over the preview's tile),
	-- and while it doesn't the glyph hides (the tile's glow and arrow show where), playtest 2026-11-13.
	confirm: boolean?,
}
-- The touch controls' ScreenGui and its Place button (TouchControls, BuildController).
local TOUCH_SCREEN = "TouchControls"
local PLACE_BUTTON = "Place"
-- The build bar's ScreenGui (BuildController), which holds the trap slots.
local BUILD_SCREEN = "BuildMenu"
local GLYPHS: { [string]: GlyphSpec } = {
	Move = { keys = { "W", "A", "S", "D" }, button = "DynamicThumbstickFrame" },
	Jump = { keys = { "Space" }, button = "JumpButton" },
	Attack = { mouse = "Left", button = "Attack" },
	-- The step form's slot: its key and tile (filled in at show time).
	Place = { keys = { "1" }, button = "Slot1", screen = BUILD_SCREEN, confirm = true },
	Barricade = { keys = { "G" }, button = `Slot{Config.LOADOUT_SLOTS + 1}`, screen = BUILD_SCREEN, confirm = true },
	Ready = { keys = { "F" }, button = "Ready" },
	Upgrade = { keys = { "T" }, button = "Upgrade" },
	Sell = { keys = { "X" }, button = "Sell" },
	Repair = { keys = { "R" }, button = "Repair" },
	Shop = { keys = { "E" }, menu = true },
	Loadout = { keys = { "C" }, menu = true },
	Goods = { keys = { "7" }, button = "Tray1" },
	Perk = { mouse = "Left", menu = true },
}

local TutorialGuide = {}

-- The first visible GuiObject named `name` in `root` whose ScreenGui is on.
local function findVisible(root: Instance, name: string): GuiObject?
	for _, item in root:GetDescendants() do
		if item.Name == name and item:IsA("GuiObject") then
			local gui = item:FindFirstAncestorWhichIsA("LayerCollector")
			local shown = gui ~= nil and gui.Enabled
			local at: Instance? = item
			while shown and at and at:IsA("GuiObject") do
				shown = at.Visible
				at = at.Parent
			end
			if shown and item.AbsoluteSize.X > 0 then
				return item
			end
		end
	end
	return nil
end

function TutorialGuide.start()
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
	if state:GetAttribute(TutorialRules.MATCH_ATTR) ~= true then
		return
	end
	local request = Remotes.get("RequestTutorial")
	local touch = false

	-- No Reset in the Roblox menu (it would get past the hook's ForceField); SetCore fails until the core scripts
	-- have registered it, so keep trying a while.
	task.spawn(function()
		for _ = 1, 20 do
			if pcall(StarterGui.SetCore, StarterGui, "ResetButtonCallback", false) then
				return
			end
			task.wait(0.5)
		end
	end)

	-- Away while the Roblox menu is open or (outside Studio, where testing tools take the focus) the window is
	-- unfocused: the server stops its fallback clocks, so the tutorial doesn't play itself meanwhile.
	local menuOpen, unfocused, away = false, false, false
	local function reportAway()
		local now = menuOpen or unfocused
		if now ~= away then
			away = now
			request:FireServer(if now then "Away" else "Back")
		end
	end
	GuiService.MenuOpened:Connect(function()
		menuOpen = true
		reportAway()
	end)
	GuiService.MenuClosed:Connect(function()
		menuOpen = false
		reportAway()
	end)
	-- Said again now and then: a dropped "Back" (the remote's rate limit) would stop the fallback clocks for good.
	task.spawn(function()
		while true do
			task.wait(AWAY_RESEND)
			request:FireServer(if away then "Away" else "Back")
		end
	end)
	if not RunService:IsStudio() then
		UserInputService.WindowFocusReleased:Connect(function()
			unfocused = true
			reportAway()
		end)
		UserInputService.WindowFocused:Connect(function()
			unfocused = false
			reportAway()
		end)
	end
	Ui.onLayout(function(touchOnly)
		touch = touchOnly
	end)

	-- Skip Tutorial, under the top right bar (in it, a button this wide would leave the top bar no room on a small
	-- phone).
	local skipGui = Ui.screen("TutorialSkip", SKIP_DISPLAY)
	local skip = Ui.button(skipGui, "TutorialSkip", SKIP_TEXT, "Body")
	skip.AnchorPoint = Vector2.new(1, 0)
	skip.Size = UDim2.fromOffset(SKIP_WIDTH, Ui.TOUCH)
	skip.Visible = false
	Ui.paint(skip, COLOR.Grey)
	Ui.scaled(skip)
	skipGui.Parent = playerGui
	local bar = Instance.new("Frame")
	bar.Name = "Confirm"
	bar.AnchorPoint = Vector2.new(0, 1)
	bar.Position = UDim2.fromScale(0, 1)
	bar.BorderSizePixel = 0
	bar.BackgroundColor3 = COLOR.Cream
	bar.Visible = false
	bar.Parent = skip
	-- When the confirm folds back (os.clock()), 0 while folded, and when it opened.
	local confirmUntil, confirmFrom = 0, 0
	-- Skip needs the profile loaded (the server marks it done there): greyed and ignored until then.
	local function loaded(): boolean
		return player:GetAttribute(ProfileRules.ATTR.Loaded) == true
	end
	skip.Activated:Connect(function()
		if not loaded() then
			return
		elseif confirmUntil > os.clock() then
			if os.clock() - confirmFrom < SKIP_GAP then
				-- A double tap's second half, not a confirm.
				return
			end
			confirmUntil = 0
			request:FireServer("Skip")
		else
			confirmFrom = os.clock()
			confirmUntil = confirmFrom + TUTORIAL.skipConfirm
			Sounds.play("UiClick")
		end
	end)

	-- The screen the glyph, edge arrow and card draw on: the whole viewport, so offsets are viewport pixels.
	local screen = Instance.new("ScreenGui")
	screen.Name = "TutorialGuide"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.ScreenInsets = Enum.ScreenInsets.None
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.DisplayOrder = ORDER
	screen.Parent = playerGui

	local function arrowLabel(parent: Instance, name: string, text: string): TextLabel
		local label = Instance.new("TextLabel")
		label.Name = name
		label.BackgroundTransparency = 1
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Text = text
		label.TextScaled = true
		label.TextColor3 = COLOR.Coin
		label.TextStrokeTransparency = 0
		label.Font = Enum.Font.GothamBlack
		label.Parent = parent
		return label
	end

	-- The arrow over the target, in the world.
	local arrow = Instance.new("BillboardGui")
	arrow.Name = "TutorialArrow"
	arrow.AlwaysOnTop = true
	arrow.Size = UDim2.fromOffset(ARROW, ARROW)
	arrow.Enabled = false
	-- Parented to PlayerGui: it would go with the old character on a respawn.
	arrow.ResetOnSpawn = false
	local arrowText = arrowLabel(arrow, "Arrow", "▼")
	arrowText.Size = UDim2.fromScale(1, 1)
	arrowText.Position = UDim2.fromScale(0.5, 0.5)
	arrow.Parent = playerGui
	local arrowLift = 0
	-- The arrow on the screen's edge while the target is off screen (▲ turned toward it).
	local edge = arrowLabel(screen, "EdgeArrow", "▲")
	edge.Visible = false

	-- The tile's glow.
	local glow = Instance.new("Part")
	glow.Name = "TutorialTile"
	glow.Anchored = true
	glow.CanCollide = false
	glow.CanQuery = false
	glow.CanTouch = false
	glow.CastShadow = false
	glow.Material = Enum.Material.Neon
	glow.Color = COLOR.Coin
	glow.Size = Vector3.new(Config.GRID_CELL_SIZE - TILE_INSET, TILE_THICK, Config.GRID_CELL_SIZE - TILE_INSET)
	-- A line's other cells' glows and every cell's ghost Barricade.
	local cellFolder = Instance.new("Folder")
	cellFolder.Name = "TutorialCells"
	local function cellPart(name: string, size: Vector3, cframe: CFrame): BasePart
		local piece = glow:Clone()
		piece.Name = name
		piece.Size = size
		piece.CFrame = cframe
		piece.Parent = cellFolder
		return piece
	end
	-- The ring on a cue's spot.
	local spotRing = Instance.new("Part")
	spotRing.Name = "TutorialRing"
	spotRing.Shape = Enum.PartType.Cylinder
	spotRing.Anchored, spotRing.CanCollide, spotRing.CanQuery, spotRing.CanTouch = true, false, false, false
	spotRing.CastShadow = false
	spotRing.Material = Enum.Material.Neon
	spotRing.Color = COLOR.Coin
	spotRing.Size = Vector3.new(TILE_THICK, RING, RING)

	-- The cue's glowing marker.
	local mark = Instance.new("Highlight")
	mark.Name = "TutorialMark"
	mark.FillColor = COLOR.Coin
	mark.OutlineColor = COLOR.Coin
	mark.DepthMode = Enum.HighlightDepthMode.Occluded
	mark.Enabled = false
	mark.Parent = playerGui

	-- The glyph: keycaps or a mouse, or a hand, and the cue's icon, in one row.
	local glyph = Instance.new("Frame")
	glyph.Name = "Glyph"
	glyph.BackgroundTransparency = 1
	glyph.AnchorPoint = Vector2.new(0.5, 1)
	glyph.AutomaticSize = Enum.AutomaticSize.XY
	glyph.Visible = false
	glyph.Parent = screen
	local glyphScale = Instance.new("UIScale")
	glyphScale.Parent = glyph
	local row = Instance.new("UIListLayout")
	row.FillDirection = Enum.FillDirection.Horizontal
	row.VerticalAlignment = Enum.VerticalAlignment.Center
	row.Padding = UDim.new(0, Ui.GAP)
	row.SortOrder = Enum.SortOrder.LayoutOrder
	row.Parent = glyph

	-- The Move glyph's parts lit by direction: the keycaps by their text, and the thumbstick's knob.
	local caps: { [string]: TextLabel } = {}
	local knob: Frame? = nil
	local function keycap(text: string, order: number)
		local cap = Ui.label(glyph, `Key{order}`, text, "Heading")
		caps[text] = cap
		cap.LayoutOrder = order
		cap.Size = UDim2.fromOffset(math.max(KEY, #text * 14 + 16), KEY)
		cap.BackgroundTransparency = 0
		cap.BackgroundColor3 = COLOR.Cream
		cap.TextColor3 = COLOR.Ink
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 8)
		corner.Parent = cap
		local stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Color = COLOR.Ink
		stroke.Thickness = 3
		stroke.Parent = cap
	end
	-- A thumbstick: a ring with a knob in it (pushed toward the target in the render loop).
	local function stick(order: number)
		local ring = Instance.new("Frame")
		ring.Name = `Stick{order}`
		ring.LayoutOrder = order
		ring.Size = UDim2.fromOffset(STICK.ring, STICK.ring)
		ring.BackgroundColor3 = COLOR.Ink
		ring.BackgroundTransparency = 0.45
		ring.Parent = glyph
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0.5, 0)
		round.Parent = ring
		local rim = Instance.new("UIStroke")
		rim.Color = COLOR.Cream
		rim.Thickness = 3
		rim.Parent = ring
		local nub = Instance.new("Frame")
		nub.Name = "Knob"
		nub.AnchorPoint = Vector2.new(0.5, 0.5)
		nub.Position = UDim2.fromScale(0.5, 0.5)
		nub.Size = UDim2.fromOffset(STICK.knob, STICK.knob)
		nub.BackgroundColor3 = COLOR.Coin
		nub.Parent = ring
		local nubRound = round:Clone()
		nubRound.Parent = nub
		local nubRim = rim:Clone()
		nubRim.Color = COLOR.Ink
		nubRim.Parent = nub
		knob = nub
	end
	local function emoji(text: string, size: number, order: number)
		local label = Instance.new("TextLabel")
		label.Name = `Emoji{order}`
		label.LayoutOrder = order
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromOffset(size, size)
		label.Text = text
		label.TextScaled = true
		label.Parent = glyph
	end

	-- A mouse (playtest 2026-11-13: show which button): its body, the two buttons, the one to click (`which`) lit
	-- gold and pulsing (`pressed`, in the render loop).
	local pressed: Frame? = nil
	local function mouse(which: "Left" | "Right", order: number)
		local body = Instance.new("Frame")
		body.Name = `Mouse{order}`
		body.LayoutOrder = order
		body.Size = UDim2.fromOffset(MOUSE.X, MOUSE.Y)
		body.BackgroundColor3 = COLOR.Cream
		body.Parent = glyph
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.45, 0)
		corner.Parent = body
		local stroke = Instance.new("UIStroke")
		stroke.Color = COLOR.Ink
		stroke.Thickness = 3
		stroke.Parent = body
		for index, side in { "Left", "Right" } do
			local half = Instance.new("Frame")
			half.Name = side
			half.Position = UDim2.fromScale((index - 1) / 2, 0)
			half.Size = UDim2.fromScale(0.5, 0.45)
			half.BackgroundColor3 = COLOR.Cream
			half.BorderSizePixel = 0
			half.Parent = body
			local round = Instance.new("UICorner")
			round.CornerRadius = UDim.new(0.45, 0)
			round.Parent = half
			if side == which then
				pressed = half
			end
		end
		-- The seam between the buttons and under them.
		local seam = Instance.new("Frame")
		seam.Name = "Seam"
		seam.AnchorPoint = Vector2.new(0.5, 0)
		seam.Position = UDim2.fromScale(0.5, 0)
		seam.Size = UDim2.new(0, 3, 0.45, 0)
		seam.BackgroundColor3 = COLOR.Ink
		seam.BorderSizePixel = 0
		seam.Parent = body
		local base = seam:Clone()
		base.Name = "Base"
		base.AnchorPoint = Vector2.new(0, 0.5)
		base.Position = UDim2.fromScale(0, 0.45)
		base.Size = UDim2.new(1, 0, 0, 3)
		base.Parent = body
	end

	-- The glyph's contents for the current cue, and the button it points at.
	local glyphKey: string? = nil
	local glyphButton: string? = nil
	local glyphSpec: GlyphSpec? = nil
	-- The button the glyph points at, and when to look for it again (at once when the glyph changes: a new step).
	local button: GuiObject? = nil
	local barSlot: GuiObject? = nil
	-- The touch Place button while placing (a `confirm` glyph), else nil.
	local placeButton: GuiObject? = nil
	local nextFind = 0
	-- In a menu: the element the glyph taps (the cue's `path`, deepest showing first; else, in a menu the step
	-- doesn't use, its X), or nil.
	local tapTarget: GuiObject? = nil
	-- Frames to keep a rebuilt glyph hidden: its new contents aren't laid out on the first (playtest 2026-11-13: the
	-- hand flashed off its slot as the Place step began).
	local settling = 0
	local function buildGlyph(cue: TutorialRules.Cue?)
		local kind = cue and cue.glyph
		local spec = kind and GLYPHS[kind]
		local confirm = spec ~= nil and spec.confirm == true and BuildController.placeFits()
		-- Pointing at one of the player's traps until its card opens (cue `own`).
		local pick = cue ~= nil and cue.own == true and not BuildController.isManaging()
		local tapping = tapTarget ~= nil
		local key = if spec
			then `{kind}:{cue and cue.icon or ""}:{touch}:{player:GetAttribute(ATTR.Form) or ""}:{confirm}:{pick}:{tapping}`
			else nil
		if key == glyphKey then
			return
		end
		glyphKey = key
		for _, child in glyph:GetChildren() do
			if not child:IsA("UIListLayout") and not child:IsA("UIScale") then
				child:Destroy()
			end
		end
		glyphButton, glyphSpec, button, settling = nil, spec, nil, SETTLE_FRAMES
		-- A new step looks for its button at once (a tap target switching keeps its own find clock).
		if not tapping then
			nextFind = 0
		end
		table.clear(caps)
		knob = nil
		pressed = nil
		if not spec or not kind then
			return
		end
		local keys = spec.keys
		glyphButton = spec.button
		if kind == "Place" then
			-- The slot holding the step's form, else slot 1.
			local form = player:GetAttribute(ATTR.Form)
			local slot = 1
			for index, id in LoadoutRules.readSlots(player:GetAttributes()) do
				if id == form then
					slot = index
				end
			end
			keys = { tostring(slot) }
			glyphButton = `Slot{slot}`
		end
		-- On touch the cue's icon stacks over the hand, so the glyph's anchor (its bottom middle) is the fingertip,
		-- on the button's middle (playtest 2026-11-13: a row put the hand half the icon's width off it).
		row.FillDirection = if touch then Enum.FillDirection.Vertical else Enum.FillDirection.Horizontal
		row.HorizontalAlignment = Enum.HorizontalAlignment.Center
		if pick or tapping then
			-- Tap or click the trap first (the glyph sits on it on screen), or the menu element it points at.
			if touch then
				emoji("👇", HAND, 1)
			else
				mouse("Left", 1)
			end
			glyphButton = nil
		elseif confirm and not touch then
			-- Placing, and it fits: click.
			mouse("Left", 1)
			glyphButton = nil
		elseif touch and kind == "Move" then
			stick(1)
		elseif touch then
			emoji("👇", HAND, 1)
		elseif spec.mouse then
			mouse(spec.mouse, 1)
		elseif keys then
			for i, text in keys do
				keycap(text, i)
			end
		end
		if cue and cue.icon and Icons.has(cue.icon) then
			local holder = Instance.new("Frame")
			holder.Name = "CueIcon"
			holder.LayoutOrder = if touch then 0 else 100
			holder.BackgroundTransparency = 1
			holder.Size = UDim2.fromOffset(GLYPH_ICON, GLYPH_ICON)
			holder.Parent = glyph
			local icon = Icons.make(holder, cue.icon :: any, GLYPH_ICON)
			icon.Position = UDim2.fromScale(0.5, 0.5)
		end
	end

	-- The icon card.
	local card = Ui.panel(screen, "IconCard")
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.AutomaticSize = Enum.AutomaticSize.XY
	card.Visible = false
	local cardScale = Instance.new("UIScale")
	cardScale.Parent = card
	local cardPad = Instance.new("UIPadding")
	for _, side in { "PaddingTop", "PaddingBottom", "PaddingLeft", "PaddingRight" } do
		(cardPad :: any)[side] = UDim.new(0, Ui.PAD * 2)
	end
	cardPad.Parent = card
	local cardRow = row:Clone()
	cardRow.Padding = UDim.new(0, Ui.PAD)
	cardRow.Parent = card
	local cardShown: string? = nil
	local function buildCard(value: unknown)
		for _, child in card:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		for i, token in TutorialRules.decodeCard(value) do
			if TutorialRules.isSign(token) then
				local sign = Ui.label(card, `Sign{i}`, token, "Title")
				sign.LayoutOrder = i
				sign.Size = UDim2.fromOffset(CARD_SIGN, CARD_ICON)
				sign.TextColor3 = if token == "✗" then COLOR.Bad else COLOR.Cream
			else
				local holder = Instance.new("Frame")
				holder.Name = `Icon{i}`
				holder.LayoutOrder = i
				holder.BackgroundTransparency = 1
				holder.Size = UDim2.fromOffset(CARD_ICON, CARD_ICON)
				holder.Parent = card
				if Icons.has(token) then
					Icons.make(holder, token :: any, CARD_ICON).Position = UDim2.fromScale(0.5, 0.5)
				else
					warn(`[TutorialGuide] icon card: no icon {token}`)
				end
			end
		end
	end

	local current: TutorialRules.Step? = nil

	-- What the arrow points at for marker tag `tag`, and its height: a checkpoint gate still standing (broken ones
	-- stay down), else the first part with the tag in the arena.
	local function markerOf(tag: string): (PVInstance?, number)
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

	-- Map spot `name` (TutorialRules.SPOT_TAG) in the arena, and its height.
	local function spotOf(name: string): (PVInstance?, number)
		local arenas = workspace:FindFirstChild("Arenas")
		for _, tagged in CollectionService:GetTagged(TutorialRules.SPOT_TAG) do
			if
				tagged:IsA("BasePart")
				and tagged:GetAttribute(TutorialRules.SPOT_ATTR) == name
				and arenas
				and tagged:IsDescendantOf(arenas)
			then
				return tagged, tagged.Size.Y
			end
		end
		return nil, 0
	end

	-- The player's placed traps (not line pieces such as Barricades; only the cue's `ownForm` when it names one), and
	-- the nearest of them.
	local ownMarks: { [Model]: Highlight } = {}
	local function ownTraps(): { Model }
		local found = {}
		local folder = workspace:FindFirstChild(BuildRules.DEFENSES_FOLDER)
		local children: { Instance } = if folder then folder:GetChildren() else {}
		local only = if current and current.cue then current.cue.ownForm else nil
		for _, defense in children do
			local form = defense:GetAttribute(BuildRules.ATTR.Defense)
			local stats = Config.DEFENSES[form :: any]
			if
				defense:IsA("Model")
				and defense:GetAttribute(BuildRules.ATTR.Owner) == player.UserId
				and stats
				and not stats.line
				and not stats.mount
				and (only == nil or form == only)
			then
				table.insert(found, defense)
			end
		end
		return found
	end
	-- Marks every own trap (or none when `on` is false) and returns the nearest, with its height.
	local function markOwn(on: boolean): (Model?, number)
		local traps: { Model } = if on then ownTraps() else {}
		local keep: { [Model]: true } = {}
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local nearest, best = nil, math.huge
		for _, defense in traps do
			keep[defense] = true
			if not ownMarks[defense] then
				local highlight = mark:Clone()
				highlight.Name = "TutorialOwn"
				highlight.Adornee = defense
				highlight.Enabled = true
				highlight.Parent = playerGui
				ownMarks[defense] = highlight
			end
			local gap = if root and root:IsA("BasePart")
				then (defense:GetPivot().Position - root.Position).Magnitude
				else 0
			if gap < best then
				nearest, best = defense, gap
			end
		end
		for defense, highlight in ownMarks do
			if not keep[defense] or not defense.Parent then
				highlight:Destroy()
				ownMarks[defense] = nil
			end
		end
		return nearest, if nearest then nearest:GetExtentsSize().Y else 0
	end

	local target: PVInstance? = nil
	local screenWay: () -> Vector2?
	local chevrons: (clock: number) -> ()
	local function refresh()
		local step = TutorialBeats.step(player:GetAttribute(ATTR.Step))
		if step ~= current and step then
			Sounds.play("UiClick")
		end
		current = step
		skip.Visible = player:GetAttribute(ATTR.Step) ~= nil
		-- Right-edge panels (shop preview) and TESTING go below it.
		Ui.setUnderTopRight("Skip", if skip.Visible then Ui.TOUCH + Ui.GAP else 0)
		-- The tile glows and the arrow points at it; else at the cue's marker.
		local tileAt = player:GetAttribute(ATTR.TileAt)
		local height = 0
		cellFolder:ClearAllChildren()
		spotRing.Parent = nil
		if typeof(tileAt) == "CFrame" then
			local cell = Config.GRID_CELL_SIZE
			-- One tile or each piece of a line: its form's footprint.
			local grid, cells = TutorialRules.tileCells(player:GetAttributes())
			local form = if step and step.form then Config.DEFENSES[step.form] else nil
			local size = if form then form.size else 1
			glow.Size = Vector3.new(cell * size - TILE_INSET, TILE_THICK, cell * size - TILE_INSET)
			glow.CFrame = tileAt * CFrame.new(0, TILE_LIFT, 0)
			glow.Parent = workspace
			target, height = glow, 0
			local ghosts = step ~= nil and step.line ~= nil
			for index, at in cells do
				local face = if grid then BuildController.footprintAt(grid, at[1], at[2], size) else nil
				if not face then
					continue
				end
				if index > 1 then
					cellPart("Glow", glow.Size, face * CFrame.new(0, TILE_LIFT, 0))
				end
				if ghosts then
					local tall = GHOST_TO - GHOST_FROM
					cellPart(
						"Ghost",
						Vector3.new(cell * size - GHOST_INSET, tall, cell * size - GHOST_INSET),
						face * CFrame.new(0, GHOST_FROM + tall / 2, 0)
					)
				end
			end
			cellFolder.Parent = workspace
		else
			glow.Parent = nil
			local tag = if step and step.cue then step.cue.arrow else nil
			local spot = if step and step.cue then step.cue.spot else nil
			target = nil
			if spot then
				target, height = spotOf(spot)
				local marker = target
				if marker and marker:IsA("BasePart") then
					-- On the floor under the spot (user 2026-11-14: the Hall's exit spot sits 3 studs up, and the
					-- ring cut through the player's waist), else the marker's own bottom.
					local params = RaycastParams.new()
					params.RespectCanCollide = true
					params.FilterType = Enum.RaycastFilterType.Exclude
					local ignore: { Instance } = { marker }
					if player.Character then
						table.insert(ignore, player.Character)
					end
					params.FilterDescendantsInstances = ignore
					local hit = workspace:Raycast(marker.Position, Vector3.new(0, -RING_DROP, 0), params)
					local ground = if hit
						then hit.Position + Vector3.new(0, TILE_LIFT, 0)
						else marker.Position - Vector3.new(0, marker.Size.Y / 2 - TILE_LIFT, 0)
					spotRing.CFrame = CFrame.new(ground) * CFrame.Angles(0, 0, math.pi / 2)
					spotRing.Parent = workspace
				end
			elseif tag then
				target, height = markerOf(tag)
			elseif step and step.cue and step.cue.own then
				target, height = markOwn(true)
			end
		end
		if not (step and step.cue and step.cue.own) then
			markOwn(false)
		end
		(arrow :: any).Adornee = target
		arrow.Enabled = target ~= nil
		arrowLift = height / 2 + ARROW_UP
		local glowTag = if step and step.cue then step.cue.glow else nil
		local marked = if glowTag then markerOf(glowTag) else nil
		mark.Adornee = marked
		mark.Enabled = marked ~= nil
		buildGlyph(step and step.cue)
	end
	for _, name in { ATTR.Step, ATTR.Tile, ATTR.TileAt, ATTR.Form } do
		player:GetAttributeChangedSignal(name):Connect(refresh)
	end
	Ui.onLayout(function()
		task.defer(refresh)
	end)
	refresh()

	local function readCard()
		local value = player:GetAttribute(ATTR.Card)
		cardShown = if type(value) == "string" then value else nil
		buildCard(value)
	end
	player:GetAttributeChangedSignal(ATTR.Card):Connect(readCard)
	player:GetAttributeChangedSignal(ATTR.CardAt):Connect(function()
		if cardShown then
			cardScale.Scale = 0
			TweenService:Create(cardScale, CARD_POP, { Scale = Ui.scale() }):Play()
			Sounds.play("UiClick")
		end
	end)
	-- A card already up when this client starts.
	readCard()
	if cardShown then
		cardScale.Scale = Ui.scale()
	end

	-- Where `object` is on our screen (its top middle), in pixels.
	local function topMiddle(object: GuiObject): Vector2
		local at = object.AbsolutePosition - screen.AbsolutePosition
		return Vector2.new(at.X + object.AbsoluteSize.X / 2, at.Y)
	end

	-- Coins fly from each popped enemy into the purse, which pulses as they land.
	local flying = 0
	local function pulsePurse()
		local purse = playerGui:FindFirstChild("Purse", true)
		if not purse or not purse:IsA("GuiObject") then
			return
		end
		local found = purse:FindFirstChild("CoinPulse")
		local scale: UIScale
		if found and found:IsA("UIScale") then
			scale = found
		else
			scale = Instance.new("UIScale")
			scale.Name = "CoinPulse"
			scale.Parent = purse
		end
		scale.Scale = PURSE_GROW
		TweenService:Create(scale, PURSE_PULSE, { Scale = 1 }):Play()
	end
	EnemyPops.listen(function(center)
		local camera = workspace.CurrentCamera
		local purse = playerGui:FindFirstChild("Purse", true)
		if not camera or not purse or not purse:IsA("GuiObject") or not purse.Visible then
			return
		end
		local from, inFront = camera:WorldToViewportPoint(center)
		if not inFront then
			return
		end
		-- Onto the purse's coin icon (else its left end).
		local icon = purse:FindFirstChild("CoinIcon")
		local into: GuiObject = if icon and icon:IsA("GuiObject") then icon else purse
		local goal = into.AbsolutePosition
			- screen.AbsolutePosition
			+ Vector2.new(math.min(into.AbsoluteSize.X, into.AbsoluteSize.Y) / 2, into.AbsoluteSize.Y / 2)
		for i = 1, COIN_FLIGHT.count do
			if flying >= COIN_FLIGHT.most then
				return
			end
			flying += 1
			task.delay((i - 1) * COIN_FLIGHT.stagger, function()
				local coin = Icons.make(screen, "Coin", COIN_FLIGHT.size * Ui.scale())
				coin.Name = "FlyingCoin"
				local spread = (i - (COIN_FLIGHT.count + 1) / 2) * COIN_FLIGHT.size * Ui.scale()
				coin.Position = UDim2.fromOffset(from.X + spread, from.Y)
				local tween = TweenService:Create(coin, COIN_FLY, { Position = UDim2.fromOffset(goal.X, goal.Y) })
				tween.Completed:Once(function()
					coin:Destroy()
					flying -= 1
					pulsePurse()
				end)
				tween:Play()
			end)
		end
	end)

	-- The flat way from the player to the step's target, or nil (no body, no target, or there already).
	local function groundWay(): (Vector3?, number)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local goal = target
		if not root or not root:IsA("BasePart") or not goal then
			return nil, 0
		end
		local to = goal:GetPivot().Position - root.Position
		local flat = Vector3.new(to.X, 0, to.Z)
		if flat.Magnitude < 0.5 then
			return nil, 0
		end
		return flat.Unit, flat.Magnitude
	end
	-- That way as the camera sees it: x to the right, y forward (a unit Vector2), or nil.
	function screenWay(): Vector2?
		local way = groundWay()
		local camera = workspace.CurrentCamera
		if not way or not camera then
			return nil
		end
		local look = camera.CFrame.LookVector
		local forward = Vector3.new(look.X, 0, look.Z)
		if forward.Magnitude < 0.01 then
			return nil
		end
		forward = forward.Unit
		local right = forward:Cross(Vector3.yAxis)
		local flat = Vector2.new(way:Dot(right), way:Dot(forward))
		return if flat.Magnitude > 0.01 then flat.Unit else nil
	end

	-- The ground chevrons (two bars each, a ">" pointing on), made once and shown on Move steps.
	local chevronFolder = Instance.new("Folder")
	chevronFolder.Name = "TutorialChevrons"
	local chevronBars: { { BasePart } } = {}
	for index = 1, #CHEVRON.at do
		local pair: { BasePart } = {}
		for side = 1, 2 do
			local piece: BasePart = Instance.new("Part")
			piece.Name = `Chevron{index}`
			piece.Anchored, piece.CanCollide, piece.CanQuery, piece.CanTouch = true, false, false, false
			piece.CastShadow = false
			piece.Material = Enum.Material.Neon
			piece.Color = COLOR.Coin
			-- The second bar a little thicker, so the tops where they cross at the tip never share a plane.
			piece.Size = Vector3.new(CHEVRON.width, CHEVRON.height + (side - 1) * 0.04, CHEVRON.length)
			piece.Parent = chevronFolder
			table.insert(pair, piece)
		end
		table.insert(chevronBars, pair)
	end
	local groundParams = RaycastParams.new()
	groundParams.FilterType = Enum.RaycastFilterType.Exclude
	-- Places the chevrons along the way to a Move step's target, or hides them.
	function chevrons(clock: number)
		local way, distance = groundWay()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local walking = current ~= nil
			and current.cue ~= nil
			and (current.cue.glyph == "Move" or current.cue.glyph == "Jump")
		local show = way ~= nil
			and root ~= nil
			and current ~= nil
			and (walking or distance > CHEVRON_FAR)
			and not (humanoid and humanoid.WalkSpeed <= 0)
			and not CameraController.isAnyMenuOpen()
		if not show or not way or not root or not root:IsA("BasePart") then
			chevronFolder.Parent = nil
			return
		end
		chevronFolder.Parent = workspace
		groundParams.FilterDescendantsInstances = { character :: any, chevronFolder, glow, cellFolder, spotRing }
		for index, pair in chevronBars do
			local along = CHEVRON.at[index]
			local near = along <= distance - CHEVRON.stop
			local ground: Vector3? = nil
			if near then
				local over = root.Position + way * along
				local hit = workspace:Raycast(over + Vector3.new(0, 4, 0), Vector3.new(0, -14, 0), groundParams)
				ground = if hit then hit.Position else nil
			end
			local fade = 0.15 + 0.6 * (0.5 + 0.5 * math.sin(clock * CHEVRON.speed - index * 1.1))
			for side, piece in pair do
				if not ground then
					piece.Transparency = 1
					continue
				end
				local tip = CFrame.lookAt(ground, ground + way)
					* CFrame.new(0, CHEVRON.lift + piece.Size.Y / 2, -CHEVRON.length / 2)
				local turn = if side == 1 then math.rad(40) else math.rad(-40)
				piece.CFrame = tip * CFrame.Angles(0, turn, 0) * CFrame.new(0, 0, CHEVRON.length / 2)
				piece.Transparency = fade
			end
		end
	end

	RunService.RenderStepped:Connect(function()
		local clock = os.clock()
		local scale = Ui.scale()
		local view = screen.AbsoluteSize
		-- The cue grows once the step has been up a while.
		local stepAt = player:GetAttribute(ATTR.StepAt)
		local grown = typeof(stepAt) == "number" and workspace:GetServerTimeNow() - stepAt >= TUTORIAL.cueGrow
		local grow = if grown then GROW else 1
		local speed = if grown then BOB_SPEED * GROW_SPEED else BOB_SPEED
		local size = ARROW * grow
		arrow.Size = UDim2.fromOffset(size, size)
		arrow.StudsOffsetWorldSpace = Vector3.new(0, arrowLift + BOB * math.sin(clock * speed), 0)

		-- The edge arrow while the target is off screen.
		local camera = workspace.CurrentCamera
		local off = false
		if target and target.Parent and camera then
			local point = target:GetPivot().Position
			local viewport, inFront = camera:WorldToViewportPoint(point)
			local inside = inFront
				and viewport.X >= 0
				and viewport.X <= view.X
				and viewport.Y >= 0
				and viewport.Y <= view.Y
			if not inside then
				off = true
				local middle = view / 2
				local toward = Vector2.new(viewport.X, viewport.Y) - middle
				if not inFront then
					toward = -toward
				end
				if toward.Magnitude < 1 then
					toward = Vector2.new(0, 1)
				end
				local unit = toward.Unit
				-- Grown, it keeps the same gap to the edge.
				local inset = (EDGE_IN + EDGE_ARROW * (grow - 1) / 2) * scale
				local half = middle - Vector2.new(inset, inset)
				local reach = math.min(
					if unit.X ~= 0 then half.X / math.abs(unit.X) else math.huge,
					if unit.Y ~= 0 then half.Y / math.abs(unit.Y) else math.huge
				)
				local at = middle + unit * (reach - BOB * 6 * math.abs(math.sin(clock * speed)))
				edge.Position = UDim2.fromOffset(at.X, at.Y)
				edge.Rotation = math.deg(math.atan2(unit.X, -unit.Y))
				edge.Size = UDim2.fromOffset(EDGE_ARROW * scale * grow, EDGE_ARROW * scale * grow)
			end
		end
		edge.Visible = off
		arrow.Enabled = target ~= nil and not off

		-- The tile and the marked marker pulse.
		local pulse = (math.sin(clock * speed) + 1) / 2
		if glow.Parent then
			glow.Transparency = TILE_PULSE.Min + (TILE_PULSE.Max - TILE_PULSE.Min) * pulse
			for _, piece in cellFolder:GetChildren() do
				if piece:IsA("BasePart") then
					local range = if piece.Name == "Ghost" then GHOST_PULSE else TILE_PULSE
					piece.Transparency = range.Min + (range.Max - range.Min) * pulse
				end
			end
		end
		if spotRing.Parent then
			spotRing.Transparency = TILE_PULSE.Min + (TILE_PULSE.Max - TILE_PULSE.Min) * pulse
		end
		if mark.Enabled then
			mark.FillTransparency = MARK_FILL.Min + (MARK_FILL.Max - MARK_FILL.Min) * pulse
			mark.OutlineTransparency = (MARK_FILL.Min + (MARK_FILL.Max - MARK_FILL.Min) * pulse) / 2
		end

		-- The glyph, over its button (a hand tapping on it on touch screens) or low in the middle.
		local spec = glyphSpec
		if clock >= nextFind then
			nextFind = clock + FIND_EVERY
			-- The nearest own trap changes as the player walks and builds.
			if current and current.cue and current.cue.own then
				local nearest, height = markOwn(true)
				target = nearest;
				(arrow :: any).Adornee = nearest
				arrowLift = height / 2 + ARROW_UP
			end
			-- In a menu: the deepest element of the cue's path showing, else the X of a menu the step doesn't use.
			tapTarget = nil
			local path = if current and current.cue then current.cue.path else nil
			for index = #(path or {}), 1, -1 do
				local entry = (path :: { string })[index]
				-- "Screen/Name": in a ScreenGui whose name starts with Screen (a menu's safe-area copy, ConfirmBoxSafe).
				local screenName, name = string.match(entry, "^(%w+)/(%w+)$")
				local found: GuiObject? = nil
				local roots: { Instance } = if screenName then playerGui:GetChildren() else { playerGui }
				for _, within in roots do
					if not screenName or string.sub(within.Name, 1, #screenName) == screenName then
						found = found or findVisible(within, name or entry)
					end
				end
				if found then
					tapTarget = found
					break
				end
			end
			if not tapTarget and CameraController.isAnyMenuOpen() and not (spec and spec.menu) then
				tapTarget = findVisible(playerGui, "Close")
			end
			local tapGui = tapTarget and tapTarget:FindFirstAncestorWhichIsA("ScreenGui")
			screen.DisplayOrder = if tapGui then math.max(ORDER, tapGui.DisplayOrder + 1) else ORDER
			local root = if spec and spec.screen then playerGui:FindFirstChild(spec.screen) else playerGui
			button = if glyphButton and root then findVisible(root, glyphButton) else nil
			local controls = playerGui:FindFirstChild(TOUCH_SCREEN)
			placeButton = if touch
					and spec
					and spec.confirm
					and controls
				then findVisible(controls, PLACE_BUTTON)
				else nil
			-- The build bar's first slot: the thumbstick stays above the bar (playtest 2026-11-13).
			local build = playerGui:FindFirstChild(BUILD_SCREEN)
			barSlot = if knob and build then findVisible(build, "Slot1") else nil
		end
		-- Hidden while a menu covers the screen (unless its input is in one), and while a button it looks for in its
		-- own screen (a slot) is missing; others without their button (PC: no thumbstick) sit low in the middle.
		local settled = settling <= 0
		settling -= 1
		-- Placing: the glyph on the place input while the preview fits, hidden while it doesn't.
		buildGlyph(current and current.cue)
		-- A piece on the way to the step's form (G toward the Canopy) isn't placing yet: the glyph stays on its key.
		local placing = spec ~= nil
			and spec.confirm == true
			and BuildController.isPlacing()
			and not BuildController.onTheWay()
		local fits = placing and BuildController.placeFits()
		local onPlace = fits and placeButton ~= nil and placeButton.Parent ~= nil
		local tapAt = tapTarget
		local hasGlyph = glyphKey ~= nil
			and settled
			and (not placing or fits)
			and (
				(tapAt ~= nil and tapAt.Parent ~= nil)
				or (
					(spec == nil or spec.menu == true or not CameraController.isAnyMenuOpen())
					and (spec == nil or spec.screen == nil or glyphButton == nil or button ~= nil)
				)
			)
		glyph.Visible = hasGlyph
		if hasGlyph then
			local tap = TAP * math.abs(math.sin(clock * TAP_SPEED * (if grown then GROW_SPEED else 1)))
			local pointAt = if tapAt and tapAt.Parent then tapAt elseif onPlace then placeButton else button
			local at = if pointAt and pointAt.Parent
				then topMiddle(pointAt) + Vector2.new(0, if touch then pointAt.AbsoluteSize.Y / 2 else -Ui.GAP)
				else Vector2.new(view.X * GLYPH_HOME.X, view.Y * GLYPH_HOME.Y)
			-- On one of the player's traps until its card opens: the fingertip or the mouse on it.
			if current and current.cue and current.cue.own and not BuildController.isManaging() and target then
				local point, onScreen = workspace.CurrentCamera:WorldToViewportPoint(target:GetPivot().Position)
				if onScreen then
					at = Vector2.new(point.X, point.Y) - Vector2.new(0, if touch then 0 else MOUSE_OVER * scale)
				end
			end
			-- PC, placing and it fits: the mouse just over the tile.
			if fits and not touch and target then
				local point, onScreen = workspace.CurrentCamera:WorldToViewportPoint(target:GetPivot().Position)
				if onScreen then
					at = Vector2.new(point.X, point.Y) - Vector2.new(0, MOUSE_OVER * scale)
				end
			end
			-- Touch, the stall's menu not open yet: the fingertip on the stall's prompt bubble, hidden while the stall
			-- is off screen (the arrows lead there; mid-screen the hand pointed at nothing: code review 2026-11-14).
			if touch and current and current.cue and current.cue.glyph == "Shop" and not (tapAt and tapAt.Parent) then
				local stall = CollectionService:GetTagged("ShopStall")[1]
				local prompt = stall and stall:FindFirstChildWhichIsA("ProximityPrompt", true)
				local holder = prompt and prompt.Parent
				local point, onScreen = Vector3.zero, false
				if holder and holder:IsA("BasePart") then
					point, onScreen = workspace.CurrentCamera:WorldToViewportPoint(holder.Position)
				end
				if onScreen then
					at = Vector2.new(point.X, point.Y)
				else
					glyph.Visible = false
				end
			end
			local moving = knob ~= nil
			if moving then
				-- The thumbstick sits centred on the thumbstick area (or low on the left), still.
				local home = if button and button.Parent
					then topMiddle(button) + Vector2.new(0, button.AbsoluteSize.Y / 2)
					else Vector2.new(view.X * STICK.home.X, view.Y * STICK.home.Y)
				at = home + Vector2.new(0, STICK.ring / 2 * scale * grow)
				-- Its bottom a GAP over the build bar's panel (the slots' parent), wherever the thumbstick area is.
				local slot = barSlot
				local panel = slot and slot.Parent
				if panel and panel:IsA("GuiObject") then
					at = Vector2.new(at.X, math.min(at.Y, topMiddle(panel).Y - Ui.GAP * scale))
				end
				tap = 0
			end
			glyph.Position = UDim2.fromOffset(at.X, at.Y + tap * scale)
			glyphScale.Scale = scale * grow
			if pressed then
				local lit = 0.5 + 0.5 * math.sin(clock * MOUSE_PULSE * (if grown then GROW_SPEED else 1))
				pressed.BackgroundColor3 = COLOR.Coin:Lerp(COLOR.Cream, lit * 0.6)
			end
			-- Move: the way to the target as the camera sees it (x right, y forward), pushing the knob or lighting keys.
			local way = if current and current.cue and current.cue.glyph == "Move" then screenWay() else nil
			local nub = knob
			if nub then
				local push = if way
					then way * STICK.reach * math.abs(math.sin(clock * STICK.speed * math.pi / 2))
					else Vector2.zero
				nub.Position = UDim2.new(0.5, push.X, 0.5, -push.Y)
			end
			for text, cap in caps do
				local on = way ~= nil
					and (
						(text == "W" and way.Y > STICK.lit)
						or (text == "S" and way.Y < -STICK.lit)
						or (text == "D" and way.X > STICK.lit)
						or (text == "A" and way.X < -STICK.lit)
					)
				cap.BackgroundColor3 = if on then COLOR.Coin else COLOR.Cream
			end
		end
		chevrons(clock)

		-- The icon card, while its time lasts.
		local cardAt = player:GetAttribute(ATTR.CardAt)
		card.Visible = cardShown ~= nil
			and typeof(cardAt) == "number"
			and workspace:GetServerTimeNow() - cardAt < TUTORIAL.card
		card.Position = UDim2.fromOffset(view.X * CARD_HOME.X, view.Y * CARD_HOME.Y)

		-- The Skip confirm.
		local left = confirmUntil - clock
		local confirming = left > 0
		skip.Text = if confirming then SKIP_CONFIRM_TEXT else SKIP_TEXT
		skip.Position = UDim2.new(1, -Ui.MARGIN, 0, Ui.underTopRightAt("Skip"))
		Ui.paint(skip, if confirming then COLOR.Bad else COLOR.Grey)
		skip.TextTransparency = if loaded() then 0 else 0.6
		bar.Visible = confirming
		bar.Size = UDim2.new(math.clamp(left / TUTORIAL.skipConfirm, 0, 1), 0, 0, BAR_HEIGHT)
	end)
end

return TutorialGuide

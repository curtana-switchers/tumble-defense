--!strict
-- The lobby after the tutorial (ROADMAP M7; DESIGN: Tutorial match; Config.LOBBY_GUIDE), no text. Phones first.
-- - Emblem shot: once the player holds the tutorial's emblem (EmblemRules.TUTORIAL) at a level not yet shown off
--   (BadgeRules.GUIDE Emblem), it is built up mid-screen piece by piece (as at the tutorial's win), the camera cuts
--   to Tinker's Keep's pad and the emblem flies onto its sign (which flashes gold: QueuePad draws it there), then the
--   camera cuts to the next map's pad, its emblem still dull, under the gold arrow, and back. The player stands
--   still meanwhile; a tap or click skips to the end.
-- - Next map: while more campaign maps are open than when the player last reached the next one's pad (GUIDE Map),
--   a gold arrow bobs over the first open map with no clear (EmblemRules.nextMap), an arrow on the screen's edge
--   while it's off screen, until the player stands on that pad.
-- - Rewards: while the player has played at most `rewardRuns` runs (the tutorial counts none) and rewards wait,
--   a hand points at the Rewards tile (at the Menu button while the tray is folded: LobbyHud.rewardsCue) and a gold
--   frame pulses round it.
-- - Asked for (`pointAt`, the daily box's chip): the same gold arrow over a part until the player reaches it, the
--   next map's pad taking precedence.
-- - Daily chest (`setChest`, from BoxChip): after those, the same gold arrow over the player's ready daily chest
--   whenever they aren't standing at it.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local BadgeRules = require(ReplicatedStorage.Shared.BadgeRules)
local Config = require(ReplicatedStorage.Shared.Config)
local EmblemRules = require(ReplicatedStorage.Shared.EmblemRules)
local Icons = require(ReplicatedStorage.Shared.Icons)
local LobbyHud = require(script.Parent.LobbyHud)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local Ui = require(ReplicatedStorage.Shared.Ui)

local GUIDE = Config.LOBBY_GUIDE
local COLOR = Ui.COLOR
-- Over the lobby screen (1), under its menus (7).
local ORDER = 6
-- The arrow over the next map's pad: its size in pixels, studs over the pad, its bob (studs) and speed.
local ARROW = 64
local ARROW_UP = 4
local BOB = 1
local BOB_SPEED = 3
-- The edge arrow (the pad off screen): its size and how far in from the screen's edge, in panel pixels.
local EDGE_ARROW = 56
local EDGE_IN = 48
-- The emblem built mid-screen, in panel pixels.
local EMBLEM = 180
-- The hand under the Rewards cue (panel pixels), its tap bob and speed; the gold frame's outset and thickness.
local HAND = 48
local TAP = 6
local TAP_SPEED = 6
local FRAME_OUT = 4
local FRAME_THICK = 3
-- How far (studs) the shot camera stays off whatever stands between it and the sign.
local SHOT_CLEAR = 1
-- The sign's emblem: its middle in panel pixels from the board's left edge and its size (LobbySign: 20 + size / 2,
-- size min(height - 40, 160) at 50 pixels a stud).
local SIGN_PIXELS = 50
local FLASH = TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local LobbyGuide = {}

local playing = false
-- The part `pointAt` asked for, and when (os.clock()); dropped once reached or after ASKED_FOR seconds.
local asked: BasePart? = nil
local askedAt = 0
local ASKED_FOR = 90

-- The player's ready daily chest (nil: none ready or not streamed in).
local chest: BasePart? = nil

-- Points the gold arrow at `part` until the player reaches it (nil stops it).
function LobbyGuide.pointAt(part: BasePart?)
	asked = part
	askedAt = os.clock()
end

-- The daily chest ready for the player now (nil: none); the arrow stands over it when nothing else wants it.
function LobbyGuide.setChest(part: BasePart?)
	chest = part
end

-- True while the emblem shot plays.
function LobbyGuide.playing(): boolean
	return playing
end

-- The Survival queue pad for `map`, if it has streamed in.
local function padOf(map: string): BasePart?
	for _, pad in CollectionService:GetTagged("QueuePad") do
		if pad:IsA("BasePart") and pad:GetAttribute("Map") == map and pad:GetAttribute("Mode") == "Survival" then
			return pad
		end
	end
	return nil
end

-- The sign a shot of `pad` looks at: its hanging sign (map spokes), else its sign.
local function boardOf(pad: BasePart): BasePart?
	local parent = pad.Parent
	if not parent then
		return nil
	end
	local board = parent:FindFirstChild(`{pad.Name}SignHang`) or parent:FindFirstChild(`{pad.Name}Sign`)
	return if board and board:IsA("BasePart") then board else nil
end

-- A still shot of `board` (its front is its LookVector) and the pad under it, kept clear of walls.
local function shotOf(board: BasePart, ignore: { Instance }): CFrame
	local front = board.CFrame.LookVector
	local flat = Vector3.new(front.X, 0, front.Z)
	flat = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.zAxis
	local look = board.Position - Vector3.new(0, GUIDE.drop, 0)
	local from = board.Position + flat * GUIDE.back
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(board.Position + flat * (board.Size.Z / 2 + 0.1), from - board.Position, params)
	if hit then
		from = hit.Position - flat * SHOT_CLEAR
	end
	return CFrame.lookAt(from, look)
end

-- The middle of `board`'s sign emblem in the world, and its size in studs (LobbySign draws it on the front's left:
-- seen from the front, the part's +X side).
local function signEmblem(board: BasePart): (Vector3, number)
	local size = math.min(board.Size.Y * SIGN_PIXELS - 40, 160)
	local fromLeft = (20 + size / 2) / SIGN_PIXELS
	local point = board.CFrame * Vector3.new(board.Size.X / 2 - fromLeft, 0, -board.Size.Z / 2)
	return point, size / SIGN_PIXELS
end

-- `point` on the viewport seen from `view` (the camera's field of view), and whether it's in front. Worked out from
-- the view itself: outside the render steps CurrentCamera.CFrame reads the player's camera, not a still shot.
local function project(point: Vector3, view: CFrame): (Vector2, boolean)
	local camera = workspace.CurrentCamera
	local size = camera.ViewportSize
	local relative = view:PointToObjectSpace(point)
	local depth = -relative.Z
	local focal = size.Y / 2 / math.tan(math.rad(camera.FieldOfView) / 2)
	local safe = if math.abs(depth) < 1e-3 then 1e-3 else math.abs(depth)
	local x, y = relative.X / safe * focal, relative.Y / safe * focal
	if depth < 0 then
		x, y = -x, -y
	end
	return Vector2.new(size.X / 2 + x, size.Y / 2 - y), depth > 0
end

function LobbyGuide.start()
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")
	local markSeen = Remotes.get("RequestMarkSeen")

	-- The whole viewport (the dip, the emblem, the edge arrow): offsets are viewport pixels.
	local screen = Instance.new("ScreenGui")
	screen.Name = "LobbyGuide"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.ScreenInsets = Enum.ScreenInsets.None
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.DisplayOrder = ORDER
	screen.Parent = playerGui
	-- The Rewards cue: laid out as the lobby screen is (Ui.screen), so its tiles' AbsolutePositions match.
	local cueGui = Ui.screen("LobbyGuideCue", ORDER)
	cueGui.Parent = playerGui

	local dip = Instance.new("Frame")
	dip.Name = "Dip"
	dip.BorderSizePixel = 0
	dip.BackgroundColor3 = Color3.new(0, 0, 0)
	dip.BackgroundTransparency = 1
	dip.Position = UDim2.fromOffset(-200, -200)
	dip.Size = UDim2.new(1, 400, 1, 400)
	dip.ZIndex = 1
	dip.Parent = screen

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
	local arrow = Instance.new("BillboardGui")
	arrow.Name = "NextMapArrow"
	arrow.AlwaysOnTop = true
	arrow.Size = UDim2.fromOffset(ARROW, ARROW)
	arrow.Enabled = false
	arrow.ResetOnSpawn = false
	local arrowText = arrowLabel(arrow, "Arrow", "▼")
	arrowText.Size = UDim2.fromScale(1, 1)
	arrowText.Position = UDim2.fromScale(0.5, 0.5)
	arrow.Parent = playerGui
	local edge = arrowLabel(screen, "EdgeArrow", "▲")
	edge.Visible = false

	local hand = Instance.new("TextLabel")
	hand.Name = "RewardsHand"
	hand.BackgroundTransparency = 1
	hand.AnchorPoint = Vector2.new(0.5, 0)
	hand.Text = "👆"
	hand.TextScaled = true
	hand.Visible = false
	hand.ZIndex = 2
	hand.Parent = cueGui
	local ring = Instance.new("Frame")
	ring.Name = "RewardsFrame"
	ring.BackgroundTransparency = 1
	ring.Visible = false
	ring.Parent = cueGui
	local ringStroke = Instance.new("UIStroke")
	ringStroke.Color = COLOR.Coin
	ringStroke.Thickness = FRAME_THICK
	ringStroke.Parent = ring
	local ringCorner = Instance.new("UICorner")
	ringCorner.CornerRadius = UDim.new(0, 10)
	ringCorner.Parent = ring

	-- What the player's attributes say: loaded once Seen is mirrored (the profile is in).
	local loaded = false
	local seen: { [string]: number } = {}
	local progress: EmblemRules.Progress = {}
	local nextMap: string? = nil
	local openMaps = 0
	local runs = 0
	-- The open count already reached this visit (the server's Seen catches up a moment later).
	local reachedOpen = 0
	local function read()
		local value = player:GetAttribute(BadgeRules.ATTR.Seen)
		loaded = value ~= nil
		seen = BadgeRules.decode(value)
		progress = EmblemRules.decode(player:GetAttribute(EmblemRules.ATTR))
		nextMap, openMaps =
			EmblemRules.nextMap(progress, EmblemRules.decodeOwned(player:GetAttribute(EmblemRules.OWNED_ATTR)))
		local count = player:GetAttribute(BadgeRules.ATTR.Runs)
		runs = if type(count) == "number" then count else 0
	end
	read()
	for _, attribute in { BadgeRules.ATTR.Seen, BadgeRules.ATTR.Runs, EmblemRules.ATTR, EmblemRules.OWNED_ATTR } do
		player:GetAttributeChangedSignal(attribute):Connect(read)
	end

	-- The camera's still shot (nil: the player's own camera).
	local shot: CFrame? = nil
	-- During the shot, the pad its arrow stands over.
	local shotPad: BasePart? = nil
	RunService:BindToRenderStep("LobbyGuideShot", Enum.RenderPriority.Camera.Value + 2, function()
		if shot then
			workspace.CurrentCamera.CFrame = shot
		end
	end)

	local function playShot()
		local entry = EmblemRules.entry(progress, EmblemRules.TUTORIAL)
		local tier, crown = EmblemRules.tier(entry.cleared), EmblemRules.tier(entry.solo)
		local keepPad = padOf(EmblemRules.TUTORIAL)
		local keepBoard = keepPad and boardOf(keepPad)
		local nextPad = if nextMap then padOf(nextMap) else nil
		local nextBoard = nextPad and boardOf(nextPad)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not keepBoard or not humanoid or not character then
			return
		end
		playing = true
		local ignore: { Instance } = { character }
		local skipped = false
		local skip = UserInputService.InputBegan:Connect(function(input)
			local kind = input.UserInputType
			if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
				skipped = true
			end
		end)
		local walk, jump, jumpPower = humanoid.WalkSpeed, humanoid.JumpHeight, humanoid.JumpPower
		humanoid.WalkSpeed, humanoid.JumpHeight, humanoid.JumpPower = 0, 0, 0
		-- Waits `seconds`; false once skipped.
		local function hold(seconds: number): boolean
			local stop = os.clock() + seconds
			while os.clock() < stop and not skipped do
				task.wait()
			end
			return not skipped
		end
		-- A dip to black, the cut onto `view` (nil: back to the player) at its bottom, and up again.
		local function cut(view: CFrame?)
			TweenService:Create(dip, TweenInfo.new(GUIDE.dip), { BackgroundTransparency = 0 }):Play()
			task.wait(GUIDE.dip)
			shot = view
			task.wait()
			TweenService:Create(dip, TweenInfo.new(GUIDE.dip), { BackgroundTransparency = 1 }):Play()
		end

		-- The emblem, built mid-screen over everything (the dip too).
		local scale = Ui.scale()
		local emblem = Icons.make(screen, "EmblemBronze", EMBLEM)
		emblem.Name = "Emblem"
		emblem.AnchorPoint = Vector2.new(0.5, 0.5)
		emblem.Position = UDim2.fromScale(0.5, 0.45)
		emblem.ZIndex = 3
		local emblemScale = Instance.new("UIScale")
		emblemScale.Scale = scale
		emblemScale.Parent = emblem
		Icons.paintEmblem(emblem, tier, crown)
		local pieces = {}
		for _, child in emblem:GetChildren() do
			if child:IsA("GuiObject") then
				child.Visible = false
				table.insert(pieces, child)
			end
		end
		local gap = math.min(GUIDE.pieceGap, GUIDE.build / math.max(#pieces, 1))
		for _, piece in pieces do
			piece.Visible = true
			if not skipped then
				Sounds.play("UiClick")
				hold(gap)
			end
		end
		if hold(math.max(GUIDE.build - gap * #pieces, 0)) then
			-- Onto Tinker's Keep's sign: the emblem flies into the sign's own and the board flashes.
			local keepView = shotOf(keepBoard, ignore)
			cut(keepView)
			local point, studs = signEmblem(keepBoard)
			local middle = project(point, keepView)
			local top = project(point + keepBoard.CFrame.UpVector * studs / 2, keepView)
			local pixels = math.max(math.abs(middle.Y - top.Y) * 2, 8)
			local fly = TweenInfo.new(GUIDE.fly, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			TweenService:Create(emblem, fly, { Position = UDim2.fromOffset(middle.X, middle.Y) }):Play()
			TweenService:Create(emblemScale, fly, { Scale = pixels / EMBLEM }):Play()
			if hold(GUIDE.fly) then
				emblem:Destroy()
				Sounds.play("Unlock")
				local flash = Instance.new("Highlight")
				flash.Name = "LobbyGuideFlash"
				flash.FillColor = COLOR.Coin
				flash.OutlineColor = COLOR.Coin
				flash.FillTransparency = 0.2
				flash.DepthMode = Enum.HighlightDepthMode.Occluded
				flash.Adornee = keepBoard
				flash.Parent = keepBoard
				TweenService:Create(flash, FLASH, { FillTransparency = 1, OutlineTransparency = 1 }):Play()
				task.delay(FLASH.Time, function()
					flash:Destroy()
				end)
				if hold(GUIDE.keep) and nextPad and nextBoard then
					-- The next map's pad, under the arrow (no cut when it's Tinker's Keep's own: its stage 2).
					if nextPad ~= keepPad then
						cut(shotOf(nextBoard, ignore))
					end
					shotPad = nextPad
					hold(GUIDE.next)
				end
			end
		end
		if emblem.Parent then
			emblem:Destroy()
		end
		cut(nil)
		shotPad = nil
		skip:Disconnect()
		if humanoid.Parent then
			humanoid.WalkSpeed, humanoid.JumpHeight, humanoid.JumpPower = walk, jump, jumpPower
		end
		markSeen:FireServer("Emblem")
		playing = false
	end

	task.spawn(function()
		while not loaded do
			player:GetAttributeChangedSignal(BadgeRules.ATTR.Seen):Wait()
			-- Its own read: the handler connected above may not have run yet.
			read()
		end
		task.wait(GUIDE.delay)
		local character = player.Character or player.CharacterAdded:Wait()
		character:WaitForChild("Humanoid", 10)
		-- Up to the tutorial's stage (as Seen keeps it): Tinker's Keep's later Survival clears play no shot.
		local keep = math.min(EmblemRules.entry(progress, EmblemRules.TUTORIAL).cleared, EmblemRules.TUTORIAL_STAGE)
		if keep > (seen.Emblem or 0) then
			playShot()
		end
	end)

	RunService.RenderStepped:Connect(function()
		local clock = os.clock()
		local camera = workspace.CurrentCamera
		local view = camera.ViewportSize
		local scale = Ui.scale()
		local menuOpen = LobbyHud.isMenuOpen()

		-- Whether the player stands within reach of `part`.
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local function reached(part: BasePart): boolean
			if not root or not root:IsA("BasePart") then
				return false
			end
			local offset = root.Position - part.Position
			return Vector2.new(offset.X, offset.Z).Magnitude <= GUIDE.reach and math.abs(offset.Y) < GUIDE.reach
		end

		-- The next map's pad.
		local target: BasePart? = shotPad
		if not playing and loaded and nextMap and openMaps > math.max(seen.Map or 0, reachedOpen) then
			target = padOf(nextMap)
			if target and reached(target) then
				reachedOpen = openMaps
				markSeen:FireServer("Map")
				target = nil
			end
		end
		if not target and asked and not playing then
			if reached(asked) or clock - askedAt > ASKED_FOR or not asked:IsDescendantOf(workspace) then
				asked = nil
			else
				target = asked
			end
		end
		-- The ready daily chest.
		if not target and chest and not playing and chest:IsDescendantOf(workspace) and not reached(chest) then
			target = chest
		end
		local off = false
		if target then
			arrow.Adornee = target
			arrow.StudsOffsetWorldSpace =
				Vector3.new(0, target.Size.Y / 2 + ARROW_UP + BOB * math.sin(clock * BOB_SPEED), 0)
			local viewport, inFront = project(target.Position, shot or camera.CFrame)
			local inside = inFront
				and viewport.X >= 0
				and viewport.X <= view.X
				and viewport.Y >= 0
				and viewport.Y <= view.Y
			if not inside and not menuOpen then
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
				local inset = EDGE_IN * scale
				local half = middle - Vector2.new(inset, inset)
				local reach = math.min(
					if unit.X ~= 0 then half.X / math.abs(unit.X) else math.huge,
					if unit.Y ~= 0 then half.Y / math.abs(unit.Y) else math.huge
				)
				local at = middle + unit * (reach - BOB * 6 * math.abs(math.sin(clock * BOB_SPEED)))
				edge.Position = UDim2.fromOffset(at.X, at.Y)
				edge.Rotation = math.deg(math.atan2(unit.X, -unit.Y))
				edge.Size = UDim2.fromOffset(EDGE_ARROW * scale, EDGE_ARROW * scale)
			end
		end
		edge.Visible = off
		arrow.Enabled = target ~= nil and not off and not menuOpen

		-- The Rewards cue.
		local button = if not playing and loaded and runs <= GUIDE.rewardRuns then LobbyHud.rewardsCue() else nil
		if button and button.Visible and button.AbsoluteSize.X > 0 then
			local at, size = button.AbsolutePosition, button.AbsoluteSize
			local out = FRAME_OUT * scale
			ring.Position = UDim2.fromOffset(at.X - out, at.Y - out)
			ring.Size = UDim2.fromOffset(size.X + 2 * out, size.Y + 2 * out)
			ringStroke.Transparency = 0.5 - 0.5 * math.sin(clock * BOB_SPEED * 2)
			local handSize = HAND * scale
			local bob = TAP * scale * math.abs(math.sin(clock * TAP_SPEED))
			hand.Position = UDim2.fromOffset(at.X + size.X / 2, at.Y + size.Y - handSize * 0.15 + bob)
			hand.Size = UDim2.fromOffset(handSize, handSize)
			hand.Visible, ring.Visible = true, true
		else
			hand.Visible, ring.Visible = false, false
		end
	end)
end

return LobbyGuide

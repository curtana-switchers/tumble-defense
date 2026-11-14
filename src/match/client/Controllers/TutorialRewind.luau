--!strict
-- The tutorial hook's loss and rewind on screen (TutorialHook; storyboard beat 1). Only in the tutorial match.
-- - Fall (TutorialRules.ATTR.Fall): the Core shatters (hidden, its shards burst out and hang there), the screen
--   drains to grey and the loss is spelled out (user 2026-11-13: text is clearest here, as the game goes on after
--   it): YOU LOST! about the middle and "The Core broke!" under it, which turns to a green "Let's try again!" as the
--   rewind starts (user 2026-11-13: so it doesn't feel like the player's mistake).
-- - Rewind (ATTR.Rewind): a rewind glyph (⏪) pulses under the banner, the shards fly back together over the rewind and
--   the Core is whole again; each staged defense shrinks away from its UNBUILD_ATTR time (the server takes it down
--   once shrunk).
-- - Both cleared (the hook unstaged, or Skip): colour comes back and everything is put right.
-- - The camera (user 2026-11-13: so nobody misses it): from the troll's slams (the Troll step) through the grey
--   screen and the rewind it holds a fixed side view of the troll and the Core; in and out with a quick dip to black
--   and a cut (playtest 2026-11-13: an eased sweep across the island jerked, and re-aiming at the slamming troll
--   shook). The same cut takes the camera to a server shot (ATTR.Shot, the Spring Pad's first fling) and back.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")

local Config = require(ReplicatedStorage.Shared.Config)
local DefenseRules = require(ReplicatedStorage.Shared.DefenseRules)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local TutorialRules = require(ReplicatedStorage.Shared.TutorialRules)
local Ui = require(ReplicatedStorage.Shared.Ui)

local ATTR = TutorialRules.ATTR
local HOOK = Config.TUTORIAL_MATCH.hook
-- The grey screen.
local GREY = { Saturation = -1, Contrast = 0.15, Brightness = -0.05, TintColor = Color3.fromRGB(225, 225, 232) }
local GREY_IN = TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local GREY_OUT = TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
-- The Core's shards: how many, their size range in studs, how far they burst and how long it takes.
local SHARDS = 16
local SHARD_SIZE = NumberRange.new(0.6, 1.6)
local SHARD_FLY = NumberRange.new(5, 11)
local BURST = TweenInfo.new(0.7, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
-- The rewind glyph in panel pixels and its pulse.
local GLYPH = 80
local PULSE_SPEED = 5
-- The loss banner (panel pixels), a column centred at HOME (a share of the screen; playtest 2026-11-13: lower than
-- 0.42): YOU LOST!, the line under it, then room for the rewind glyph; the text fades in.
local LOST = { width = 460, headline = 60, gap = 8, line = 40 }
local HOME = Vector2.new(0.5, 0.58)
local LOST_RED = Color3.fromRGB(232, 72, 56)
local LOST_TEXT = "YOU LOST!"
local LOST_LINE = "The Core broke!"
local AGAIN_LINE = "Let's try again!"
local AGAIN_GREEN = Color3.fromRGB(130, 220, 95)
local FADE_IN = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
-- A defense shrinks to this share of its size before the server takes it down.
local SHRUNK = 0.05
-- The slam shot: how far the camera stands from the middle of the troll and the Core (at least `least` studs, else
-- `per` times their distance apart), how far to the side and up (shares of that distance), and how far over their
-- middle it looks. The dip around each cut: seconds down to black, then back up.
local SCENE = { least = 30, per = 1.5, side = 0.85, up = 0.5, lookUp = 4 }
local DIP = { down = 0.15, up = 0.3 }
-- The Spring Pad shot (ATTR.Shot): the camera `along` studs down the lane from the pad, `out` over the drop and `up`
-- high, looking `lookOut` past the pad's middle toward the drop and `lookUp` over it.
local PAD_SHOT = { along = 16, out = 11, up = 7, lookOut = 2, lookUp = 1 }
-- The troll's step (TutorialBeats): the shot starts with its slams.
local TROLL_STEP = "Troll"
-- Over the HUD, under menus (TutorialGuide is 9).
local ORDER = 8

local TutorialRewind = {}

function TutorialRewind.start()
	local player = Players.LocalPlayer
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
	if state:GetAttribute(TutorialRules.MATCH_ATTR) ~= true then
		return
	end
	local grey = Instance.new("ColorCorrectionEffect")
	grey.Name = "TutorialGrey"
	grey.Enabled = false
	grey.Parent = Lighting

	local gui = Ui.screen("TutorialRewind", ORDER)
	gui.IgnoreGuiInset = true
	-- The loss banner: the headline, the line under it, the rewind glyph's room at the bottom.
	local lost = Instance.new("Frame")
	lost.Name = "Lost"
	lost.BackgroundTransparency = 1
	lost.AnchorPoint = Vector2.new(0.5, 0.5)
	lost.Position = UDim2.fromScale(HOME.X, HOME.Y)
	lost.Size = UDim2.fromOffset(LOST.width, LOST.headline + LOST.gap * 2 + LOST.line + GLYPH)
	lost.Visible = false
	lost.Parent = gui
	Ui.scaled(lost)
	local headline = Ui.label(lost, "Headline", LOST_TEXT, "Hero")
	headline.Size = UDim2.new(1, 0, 0, LOST.headline)
	headline.TextColor3 = LOST_RED
	local line = Ui.label(lost, "Line", LOST_LINE, "Title")
	line.Position = UDim2.fromOffset(0, LOST.headline + LOST.gap)
	line.Size = UDim2.new(1, 0, 0, LOST.line)
	line.TextWrapped = true
	local glyph = Ui.label(lost, "Rewind", "⏪", "Heading")
	glyph.AnchorPoint = Vector2.new(0.5, 1)
	glyph.Position = UDim2.fromScale(0.5, 1)
	glyph.Size = UDim2.fromOffset(GLYPH, GLYPH)
	glyph.TextScaled = true
	glyph.TextColor3 = Ui.COLOR.Cream
	glyph.Visible = false
	-- Its pulse (the column carries the screen's scale).
	local glyphScale = Instance.new("UIScale")
	glyphScale.Parent = glyph
	local lostLabels = { headline, line }
	gui.Parent = player:WaitForChild("PlayerGui")

	-- The shattered Core: its part, what was switched off on it, and the shards with where each flew to.
	local core: BasePart? = nil
	local lightsOff: { Light } = {}
	local emittersOff: { ParticleEmitter } = {}
	local shards: { { part: BasePart, out: Vector3 } } = {}
	local fallen, rewinding = false, false
	local rewindAt = 0
	local shrinking: { [Model]: { at: number, from: number } } = {}

	local function findCore(): BasePart?
		local arenas = workspace:FindFirstChild("Arenas")
		for _, item in CollectionService:GetTagged("Core") do
			if item:IsA("BasePart") and arenas and item:IsDescendantOf(arenas) then
				return item
			end
		end
		return nil
	end

	local function shatter()
		core = findCore()
		local found = core
		if not found then
			return
		end
		found.LocalTransparencyModifier = 1
		for _, item in found:GetDescendants() do
			if item:IsA("Light") and item.Enabled then
				item.Enabled = false
				table.insert(lightsOff, item)
			elseif item:IsA("ParticleEmitter") and item.Enabled then
				item.Enabled = false
				table.insert(emittersOff, item)
			end
		end
		local random = Random.new()
		for _ = 1, SHARDS do
			local size = random:NextNumber(SHARD_SIZE.Min, SHARD_SIZE.Max)
			local shard: BasePart = Instance.new("Part")
			shard.Name = "CoreShard"
			shard.Anchored, shard.CanCollide, shard.CanQuery, shard.CanTouch = true, false, false, false
			shard.CastShadow = false
			shard.Material = Enum.Material.Neon
			shard.Color = found.Color
			shard.Size = Vector3.new(size, size * 1.6, size * 0.5)
			shard.CFrame = CFrame.new(found.Position)
				* CFrame.Angles(random:NextNumber(0, math.pi * 2), random:NextNumber(0, math.pi * 2), 0)
			shard.Parent = workspace
			local out = random:NextUnitVector() * random:NextNumber(SHARD_FLY.Min, SHARD_FLY.Max)
			out = Vector3.new(out.X, math.abs(out.Y) * 0.6, out.Z)
			table.insert(shards, { part = shard, out = out })
			TweenService:Create(shard, BURST, { CFrame = shard.CFrame + out }):Play()
		end
	end

	-- Everything back as it was.
	local function mend()
		for _, shard in shards do
			shard.part:Destroy()
		end
		table.clear(shards)
		if core then
			core.LocalTransparencyModifier = 0
		end
		for _, light in lightsOff do
			light.Enabled = true
		end
		for _, emitter in emittersOff do
			emitter.Enabled = true
		end
		table.clear(lightsOff)
		table.clear(emittersOff)
		core = nil
	end

	local function refresh()
		local fall, rewind = player:GetAttribute(ATTR.Fall), player:GetAttribute(ATTR.Rewind)
		if typeof(fall) == "number" and not fallen then
			fallen = true
			shatter()
			grey.Enabled = true
			TweenService:Create(grey, GREY_IN, GREY):Play()
			lost.Visible = true
			line.Text, line.TextColor3 = LOST_LINE, Ui.COLOR.Cream
			for _, label in lostLabels do
				label.TextTransparency, label.TextStrokeTransparency = 1, 1
				TweenService:Create(label, FADE_IN, { TextTransparency = 0, TextStrokeTransparency = 0 }):Play()
			end
		end
		if typeof(rewind) == "number" and not rewinding then
			rewinding, rewindAt = true, rewind
			glyph.Visible = true
			line.Text, line.TextColor3 = AGAIN_LINE, AGAIN_GREEN
			line.TextTransparency, line.TextStrokeTransparency = 1, 1
			TweenService:Create(line, FADE_IN, { TextTransparency = 0, TextStrokeTransparency = 0 }):Play()
			for _, shard in shards do
				local home = if core then core.Position else shard.part.Position - shard.out
				TweenService:Create(
					shard.part,
					TweenInfo.new(HOOK.rewind, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
					{ CFrame = CFrame.new(home), Size = shard.part.Size * 0.2 }
				):Play()
			end
		end
		if fall == nil and rewind == nil and (fallen or rewinding) then
			fallen, rewinding = false, false
			glyph.Visible = false
			lost.Visible = false
			mend()
			TweenService:Create(grey, GREY_OUT, {
				Saturation = 0,
				Contrast = 0,
				Brightness = 0,
				TintColor = Color3.new(1, 1, 1),
			}):Play()
		end
	end
	-- The slam shot: where the troll stands (its model in EnemyVisuals), the view, and how far the camera has eased
	-- onto it.
	local function trollAt(): Vector3?
		local enemies = ReplicatedStorage:FindFirstChild("Enemies")
		local visuals = workspace:FindFirstChild("EnemyVisuals")
		if not enemies or not visuals then
			return nil
		end
		for _, folder in enemies:GetChildren() do
			if folder:GetAttribute("Boss") ~= nil then
				local model = visuals:FindFirstChild(folder.Name)
				if model and model:IsA("Model") then
					return model:GetPivot().Position
				end
			end
		end
		return nil
	end
	local scene: CFrame? = nil
	-- The camera is on the shot; when (os.clock()) a dip toward a cut began, nil when none is under way.
	local shotOn = false
	local dipAt: number? = nil
	local dip = Instance.new("Frame")
	dip.Name = "Dip"
	dip.BorderSizePixel = 0
	dip.BackgroundColor3 = Color3.new(0, 0, 0)
	dip.BackgroundTransparency = 1
	-- Past every edge: the screen sits in the safe area, and the dip covers Roblox's top bar strip and notches too.
	dip.Position = UDim2.fromOffset(-200, -200)
	dip.Size = UDim2.new(1, 400, 1, 400)
	dip.ZIndex = 10
	dip.Parent = gui
	local function sceneView(): CFrame?
		local corePart = findCore()
		if not corePart then
			return nil
		end
		local at = corePart.Position
		local troll = trollAt()
		local camera = workspace.CurrentCamera
		local toward = if troll then Vector3.new(troll.X - at.X, 0, troll.Z - at.Z) else Vector3.zero
		if toward.Magnitude < 1 then
			local look = camera.CFrame.LookVector
			toward = -Vector3.new(look.X, 0, look.Z)
		end
		local apart = if troll then (troll - at).Magnitude else 0
		local distance = math.max(SCENE.least, apart * SCENE.per)
		local middle = (if troll then (at + troll) / 2 else at) + Vector3.new(0, SCENE.lookUp, 0)
		local side = toward.Unit:Cross(Vector3.yAxis)
		local from = middle + side * distance * SCENE.side + Vector3.new(0, distance * SCENE.up, 0)
		return CFrame.lookAt(from, middle)
	end
	-- A server shot (ATTR.Shot: the Spring Pad's middle, facing its throw): from over the drop, downstream along the
	-- lane (the side the player stands on), so the enemies walk toward the camera and the fling comes off the edge
	-- beside it; nothing stands over the drop to block the view.
	local function shotView(at: CFrame): CFrame
		local center = at.Position
		local look = at.LookVector
		local face = Vector3.new(look.X, 0, look.Z)
		face = if face.Magnitude > 1e-3 then face.Unit else Vector3.xAxis
		local side = face:Cross(Vector3.yAxis)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and (root.Position - center):Dot(side) < 0 then
			side = -side
		end
		local from = center + side * PAD_SHOT.along + face * PAD_SHOT.out + Vector3.new(0, PAD_SHOT.up, 0)
		return CFrame.lookAt(from, center + face * PAD_SHOT.lookOut + Vector3.new(0, PAD_SHOT.lookUp, 0))
	end
	RunService:BindToRenderStep("TutorialScene", Enum.RenderPriority.Camera.Value + 2, function()
		local shotAt = player:GetAttribute(ATTR.Shot)
		local active = player:GetAttribute(ATTR.Step) == TROLL_STEP or fallen or rewinding or shotAt ~= nil
		local now = os.clock()
		if active ~= shotOn and not dipAt then
			dipAt = now
		end
		local at = dipAt
		if at then
			local since = now - at
			-- At the bottom of the dip, the cut: onto the shot (worked out once, so it holds still) or back.
			if since >= DIP.down and active ~= shotOn then
				shotOn = active
				scene = if not shotOn then nil elseif typeof(shotAt) == "CFrame" then shotView(shotAt) else sceneView()
			end
			dip.BackgroundTransparency = if since < DIP.down
				then 1 - since / DIP.down
				else math.clamp((since - DIP.down) / DIP.up, 0, 1)
			if since >= DIP.down + DIP.up then
				dipAt = nil
			end
		end
		local shot = scene
		if shotOn and shot then
			workspace.CurrentCamera.CFrame = shot
		end
	end)

	player:GetAttributeChangedSignal(ATTR.Fall):Connect(refresh)
	player:GetAttributeChangedSignal(ATTR.Rewind):Connect(refresh)
	refresh()

	RunService.RenderStepped:Connect(function()
		if not rewinding then
			if next(shrinking) then
				table.clear(shrinking)
			end
			return
		end
		local now = workspace:GetServerTimeNow()
		glyphScale.Scale = 1 + 0.08 * math.sin((now - rewindAt) * PULSE_SPEED)
		-- The Core is whole again once its shards are home.
		if core and now - rewindAt >= HOOK.rewind and #shards > 0 then
			mend()
		end
		for _, defense in CollectionService:GetTagged(DefenseRules.TAG) do
			local at = defense:GetAttribute(TutorialRules.UNBUILD_ATTR)
			if defense:IsA("Model") and typeof(at) == "number" and now >= at and not shrinking[defense] then
				shrinking[defense] = { at = at, from = defense:GetScale() }
			end
		end
		for defense, shrink in shrinking do
			if not defense.Parent then
				shrinking[defense] = nil
				continue
			end
			local alpha = math.clamp((now - shrink.at) / HOOK.shrink, 0, 1)
			local scale = shrink.from * (1 - (1 - SHRUNK) * alpha * alpha)
			if math.abs(defense:GetScale() - scale) > 1e-3 then
				defense:ScaleTo(scale)
			end
		end
	end)
end

return TutorialRewind

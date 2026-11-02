--!strict
-- Animates one placed defense when it fires (BuildRules.ATTR FiredAt), by its `shot` style. Striker: a plate
-- pushed out of its face, across its zone and back (the Spring Pad's top hops, the Battering Ram's ram shoots
-- out, the Stone Crusher's stone drops to the floor). Drop: a blob falls to the floor (Lava Cauldron). Beam: a
-- straight beam to its Target. Shower: droplets rain across its zone (Rain Cloud). Bolt: a zigzag to the Target and on
-- along its Chain (Lightning Spire). Flare: puffs burst up across its zone (Tar Pit, Hot Coals). Spray: puffs
-- stream out of its face, spreading across the zone (Dragon Head, Rust Gargoyle, Frost Gargoyle). Arrow: arrows fly to
-- its Target and the end of each Chain line (Arrow Tower's volley, Ballista). Swing: a ball hanging on a rope
-- from its outer face, resting swung back against its arrow, swings through the zone and back (Swinging Log).
-- Claw: the model's own Arm shoots out across the zone with its jaws open, they snap shut, and it yanks back and
-- opens again (Iron Claw, DefenseModel.poseClaw).
-- Each plays its sound and bursts in its element's color where the hit lands,
-- timed to land with the windup. While Dazed (DazedUntil) it goes dim and stars circle over its outer face; the
-- hit that Dazes it bursts and thunks. Static sparks crackle off it while a Jamming aura is over it (Jam). Local
-- to this client. Gold pips on its back edge show its upgrade tier (Tier); an upgrade sparkles and chimes, and a
-- Striker's reach follows its new zone. One with HP (Barricade) shows an HP bar over it while hurt, throws
-- splinters and thunks on each hit, and lies tipped over and faded while Broken.
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Config = require(ReplicatedStorage.Shared.Config)
local DefenseModel = require(ReplicatedStorage.Shared.DefenseModel)
local DefenseRules = require(ReplicatedStorage.Shared.DefenseRules)
local Effects = require(script.Parent.Parent.Effects)
local Sounds = require(script.Parent.Parent.Sounds)
local Types = require(ReplicatedStorage.Shared.Types)
local UpgradeRules = require(ReplicatedStorage.Shared.UpgradeRules)

local ATTR = BuildRules.ATTR
local STRIKER_THICKNESS = 0.4
local MIN_STRIKE = 1 -- studs
local MIN_OUT_TIME = 0.06
local BACK_TIME = 0.35
local BEAM_TIME = 0.12
local BEAM_WIDTH = 0.3
local DROP_SIZE = 1.4
local DROPLETS = 14
local DROPLET_SIZE = 0.4
-- Seconds between droplets leaving; each takes the windup to arrive.
local DROPLET_GAP = 0.02
local MIN_FLIGHT = 0.15
local FLARE_PUFFS = 6
local FLARE_LIFT = 0.3 -- studs over the zone's floor
local SPRAY_PUFFS = 18
local SPRAY_GAP = 0.015
local SPRAY_SIZE = 0.5
local SPRAY_GROWTH = 4 -- times its size by the far end
local ARROW_LENGTH = 0.8 -- studs per footprint cell
local ARROW_WIDTH = 0.2
local ROPE_WIDTH = 0.2
local BALL_SHARE = 0.6 -- of the body's width
local BALL_CLEARANCE = 0.3 -- studs between the ball's bottom and the floor
local SWING_MAX_ANGLE = 1.1 -- radians from straight down
local SWING_BACK_TIME = 0.9
local CLAW_SHUT_TIME = 0.06
local CLAW_OPEN_TIME = 0.25
local BOLT_SEGMENTS = 6
local BOLT_JITTER = 0.8 -- studs
-- Matches the Jamming aura's color (Config.AURAS).
local JAM_COLOR = Config.AURAS.Jamming.color
local JAM_SPARKS = 20 -- per second
local DAZE_COLOR = Color3.fromRGB(255, 230, 90)
local DAZE_STARS = 3
local DAZE_STAR_SIZE = 0.45
local DAZE_SPIN = 5 -- radians per second
-- How much darker a Dazed defense looks (its Highlight's fill transparency).
local DAZE_DIM = 0.55
local PIP_COLOR = Color3.fromRGB(255, 210, 70)
local PIP_SIZE = 0.3
local PIP_GAP = 0.55
local HP_BAR_SIZE = UDim2.fromOffset(60, 8)
local HP_COLOR = Color3.fromRGB(110, 220, 90)
local HP_LOW_COLOR = Color3.fromRGB(240, 90, 60)
local BROKEN_TRANSPARENCY = 0.55
-- How far a broken one tips over (radians) and how long that takes.
local BROKEN_TILT = 1.35
local BROKEN_TIME = 0.35

local function makePart(name: string, size: Vector3, color: Color3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Parent = parent
	return part
end

-- Calls `step(alpha)` every frame for `duration` seconds (alpha 0 to 1), then `done`.
local function animate(duration: number, step: (alpha: number) -> (), done: () -> ())
	local started = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local alpha = math.min(1, (os.clock() - started) / duration)
		step(alpha)
		if alpha >= 1 then
			connection:Disconnect()
			done()
		end
	end)
end

-- A neon zigzag from `from` to `to` that vanishes after BEAM_TIME.
local function bolt(from: Vector3, to: Vector3, color: Color3)
	local points = { from }
	for i = 1, BOLT_SEGMENTS - 1 do
		local jitter = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 2 * BOLT_JITTER
		table.insert(points, from:Lerp(to, i / BOLT_SEGMENTS) + jitter)
	end
	table.insert(points, to)
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local length = (b - a).Magnitude
		local segment = makePart("Bolt", Vector3.new(BEAM_WIDTH, BEAM_WIDTH, length), color, workspace)
		segment.Material = Enum.Material.Neon
		segment.CFrame = CFrame.lookAt(a, b) * CFrame.new(0, 0, -length / 2)
		Debris:AddItem(segment, BEAM_TIME)
	end
end

-- Static sparks crackling off a jammed defense's body (`size`), off until enabled.
local function buildJamSparks(attachment: Attachment, size: Vector3): ParticleEmitter
	local sparks = Instance.new("ParticleEmitter")
	sparks.Enabled = false
	sparks.Color = ColorSequence.new(JAM_COLOR)
	sparks.LightEmission = 1
	sparks.Rate = JAM_SPARKS
	sparks.Lifetime = NumberRange.new(0.15, 0.3)
	sparks.Speed = NumberRange.new(4, 8)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Shape = Enum.ParticleEmitterShape.Box
	sparks.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	sparks.Size = NumberSequence.new(math.min(size.X, size.Z) * 0.08)
	sparks.Parent = attachment
	return sparks
end

return function(instance: Instance): Types.Cleanup
	local stats = Config.DEFENSES[instance:GetAttribute(ATTR.Defense) :: string]
	local body = instance:WaitForChild("Body", 5)
	local foundZone = DefenseRules.readZone(instance:GetAttributes())
	if not stats or not body or not body:IsA("BasePart") or not foundZone then
		return function() end
	end
	local zone: Types.Zone = foundZone
	local bodyPart = body
	local element = Config.ELEMENT_COLORS[stats.element]
	local connections: { RBXScriptConnection } = {}

	-- Striker: a plate resting on the body's outer face.
	local striker: Part? = nil
	local rest, strike = CFrame.identity, CFrame.identity
	if stats.shot == "Striker" and stats.kind ~= "Block" then
		local size = bodyPart.Size
		local plate = makePart(
			"Striker",
			Vector3.new(size.X * 0.8, STRIKER_THICKNESS, size.Z * 0.8),
			stats.color:Lerp(Color3.new(1, 1, 1), 0.4),
			instance
		)
		rest = bodyPart.CFrame * CFrame.new(0, (size.Y + STRIKER_THICKNESS) / 2, 0)
		plate.CFrame = rest
		striker = plate
	end
	local function aimStriker()
		local reach = math.max(MIN_STRIKE, zone.size.Y - bodyPart.Size.Y - STRIKER_THICKNESS)
		strike = rest * CFrame.new(0, reach, 0)
	end
	aimStriker()

	-- Swing: a rope from the outer face (`pivot`) with a ball on its end, swung `angle` radians about the body's
	-- right axis (positive = back, against its arrow).
	local rope: Part?, ball: Part? = nil, nil
	local pivot = bodyPart.CFrame * CFrame.new(0, bodyPart.Size.Y / 2, 0)
	local ropeLength, restAngle = MIN_STRIKE, 0
	local function poseSwing(angle: number)
		if rope and ball then
			local swung = pivot * CFrame.Angles(angle, 0, 0)
			rope.CFrame = swung * CFrame.new(0, (ropeLength - ROPE_WIDTH) / 2, 0)
			ball.CFrame = swung * CFrame.new(0, ropeLength, 0)
		end
	end
	-- The rope reaches down to just over the floor and rests swung back to the zone's edge.
	local function aimSwing()
		if not ball then
			return
		end
		local radius = ball.Size.X / 2
		ropeLength = math.max(MIN_STRIKE + radius, zone.size.Y - bodyPart.Size.Y - radius - BALL_CLEARANCE)
		restAngle = math.min(SWING_MAX_ANGLE, math.asin(math.clamp(zone.size.X / 2 / ropeLength, 0, 1)))
		if rope then
			rope.Size = Vector3.new(ROPE_WIDTH, ropeLength + ROPE_WIDTH, ROPE_WIDTH)
		end
		poseSwing(restAngle)
	end
	if stats.shot == "Swing" then
		rope = makePart("Rope", Vector3.one * ROPE_WIDTH, Color3.fromRGB(70, 60, 50), instance)
		local made = makePart(
			"Ball",
			Vector3.one * math.min(bodyPart.Size.X, bodyPart.Size.Z) * BALL_SHARE,
			stats.color,
			instance
		)
		made.Shape = Enum.PartType.Ball
		made.Material = Enum.Material.Metal
		ball = made
	end
	aimSwing()

	-- Claw: shot out until the shut jaws' tips reach the zone's end.
	local clawModel: Model? = if stats.shot == "Claw" and instance:IsA("Model") then instance else nil
	local clawReach = MIN_STRIKE
	local function aimClaw()
		clawReach = math.max(MIN_STRIKE, zone.size.Y - bodyPart.Size.Y - DefenseModel.CLAW_LENGTH)
	end
	aimClaw()

	local flight = math.max(stats.windup, MIN_FLIGHT)

	-- A blob from the body's outer face down across the zone to the floor.
	local function drop()
		local face = bodyPart.CFrame * CFrame.new(0, bodyPart.Size.Y / 2, 0)
		local fall = math.max(MIN_STRIKE, zone.size.Y - bodyPart.Size.Y)
		local land = face * CFrame.new(0, fall, 0)
		local blob = makePart("Drop", Vector3.one * DROP_SIZE, element, workspace)
		blob.Shape = Enum.PartType.Ball
		blob.Material = Enum.Material.Neon
		blob.CFrame = face
		animate(flight, function(alpha)
			blob.CFrame = face:Lerp(land, alpha * alpha)
		end, function()
			blob:Destroy()
			Effects.burst(land.Position, element, 16, 18, 0.7)
		end)
	end

	-- Droplets falling from the body's outer face to random spots across the zone, one after another.
	local function shower()
		local face = bodyPart.CFrame * CFrame.new(0, bodyPart.Size.Y / 2, 0)
		local fall = math.max(MIN_STRIKE, zone.size.Y - bodyPart.Size.Y)
		local half = zone.size.X / 2
		for i = 1, DROPLETS do
			task.delay((i - 1) * DROPLET_GAP, function()
				local droplet = makePart("Droplet", Vector3.one * DROPLET_SIZE, element, workspace)
				droplet.Shape = Enum.PartType.Ball
				droplet.Material = Enum.Material.Glass
				droplet.Transparency = 0.2
				local spot = Vector3.new((math.random() * 2 - 1) * half, 0, (math.random() * 2 - 1) * half)
				local from = face * CFrame.new(spot * 0.3)
				local land = face * CFrame.new(spot + Vector3.new(0, fall, 0))
				droplet.CFrame = from
				animate(flight, function(alpha)
					droplet.CFrame = from:Lerp(land, alpha * alpha)
				end, function()
					droplet:Destroy()
					Effects.burst(land.Position, element, 3, 8, 0.3)
				end)
			end)
		end
	end

	-- Puffs bursting up from random spots across the zone's floor once the windup is over.
	local function flare()
		task.delay(stats.windup, function()
			if not instance.Parent then
				return
			end
			local half = zone.size / 2
			for _ = 1, FLARE_PUFFS do
				local spot = zone.cframe
					* CFrame.new(
						(math.random() * 2 - 1) * half.X,
						-half.Y + FLARE_LIFT,
						(math.random() * 2 - 1) * half.Z
					)
				Effects.burst(spot.Position, element, 6, 10, 0.5)
			end
		end)
	end

	-- Puffs streaming from the body's outer face to random spots across the zone's far end, swelling and fading
	-- as they go.
	local function spray()
		local face = bodyPart.CFrame * CFrame.new(0, bodyPart.Size.Y / 2, 0)
		local length = math.max(MIN_STRIKE, zone.size.Y - bodyPart.Size.Y)
		local half = zone.size.X / 2
		for i = 1, SPRAY_PUFFS do
			task.delay((i - 1) * SPRAY_GAP, function()
				local puff = makePart("Puff", Vector3.one * SPRAY_SIZE, element, workspace)
				puff.Shape = Enum.PartType.Ball
				puff.Material = Enum.Material.Neon
				puff.Transparency = 0.3
				local spot = Vector3.new((math.random() * 2 - 1) * half, 0, (math.random() * 2 - 1) * half)
				local from = face * CFrame.new(spot * 0.15)
				local land = face * CFrame.new(spot + Vector3.new(0, length, 0))
				puff.CFrame = from
				animate(flight, function(alpha)
					puff.CFrame = from:Lerp(land, alpha)
					puff.Size = Vector3.one * SPRAY_SIZE * (1 + (SPRAY_GROWTH - 1) * alpha)
					puff.Transparency = 0.3 + 0.6 * alpha
				end, function()
					puff:Destroy()
				end)
			end)
		end
		task.delay(flight, function()
			if instance.Parent then
				Effects.burst((face * CFrame.new(0, length, 0)).Position, element, 10, 14, 0.5)
			end
		end)
	end

	-- The ball swings from resting back, through the bottom as the windup ends, out to the front and back again.
	local swinging = false
	local function swing()
		if swinging then
			return
		end
		swinging = true
		local hitDone = false
		animate(flight * 2, function(alpha)
			poseSwing(restAngle * math.cos(math.pi * alpha))
			local hitBall = ball
			if alpha >= 0.5 and not hitDone and hitBall then
				hitDone = true
				Effects.burst(hitBall.Position, element, 14, 20, 0.6)
			end
		end, function()
			animate(SWING_BACK_TIME, function(alpha)
				poseSwing(-restAngle * math.cos(math.pi * alpha))
			end, function()
				swinging = false
			end)
		end)
	end

	-- Out open, speeding up, to land as the windup ends; snaps shut, yanks back fast and opens.
	local clawing = false
	local function claw()
		local model = clawModel
		if not model or clawing then
			return
		end
		clawing = true
		animate(flight, function(alpha)
			DefenseModel.poseClaw(model, clawReach * alpha * alpha, 0)
		end, function()
			animate(CLAW_SHUT_TIME, function(alpha)
				DefenseModel.poseClaw(model, clawReach, alpha)
			end, function()
				local head = model:FindFirstChild("Head")
				if head and head:IsA("BasePart") then
					Effects.burst(head.Position, element, 12, 20, 0.6)
				end
				animate(BACK_TIME, function(alpha)
					DefenseModel.poseClaw(model, clawReach * (1 - alpha) * (1 - alpha), 1)
				end, function()
					animate(CLAW_OPEN_TIME, function(alpha)
						DefenseModel.poseClaw(model, 0, 1 - alpha)
					end, function()
						clawing = false
					end)
				end)
			end)
		end)
	end

	-- An arrow from the body to each of `targets`, landing as the windup ends.
	local function arrows(targets: { Vector3 })
		local from = bodyPart.Position
		for _, target in targets do
			local arrow = makePart(
				"Arrow",
				Vector3.new(ARROW_WIDTH, ARROW_WIDTH, ARROW_LENGTH) * stats.size,
				stats.color,
				workspace
			)
			local aim = CFrame.lookAt(from, target)
			arrow.CFrame = aim
			animate(flight, function(alpha)
				arrow.CFrame = aim + (target - from) * alpha
			end, function()
				arrow:Destroy()
				Effects.burst(target, element, 6, 12, 0.4)
			end)
		end
	end

	local function fire()
		Sounds.play(stats.sound, bodyPart.Position)
		if stats.kind == "Block" then
			-- Thorns: a puff of bits off its sides.
			Effects.burst(bodyPart.Position, element, 10, 14, 0.4)
			return
		end
		if stats.shot == "Drop" then
			drop()
			return
		elseif stats.shot == "Shower" then
			shower()
			return
		elseif stats.shot == "Flare" then
			flare()
			return
		elseif stats.shot == "Spray" then
			spray()
			return
		elseif stats.shot == "Swing" then
			swing()
			return
		elseif stats.shot == "Claw" then
			claw()
			return
		end
		local plate = striker
		if plate then
			local out = math.max(stats.windup, MIN_OUT_TIME)
			local tween = TweenService:Create(
				plate,
				TweenInfo.new(out, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{ CFrame = strike }
			)
			tween.Completed:Once(function()
				if plate.Parent then
					Effects.burst(plate.Position, element, 12, 20, 0.6)
					TweenService:Create(plate, TweenInfo.new(BACK_TIME, Enum.EasingStyle.Quad), { CFrame = rest })
						:Play()
				end
			end)
			tween:Play()
			return
		end
		local target = instance:GetAttribute(ATTR.Target)
		if typeof(target) ~= "Vector3" then
			return
		end
		local chain = DefenseRules.decodeChain(instance:GetAttribute(ATTR.Chain))
		if stats.shot == "Arrow" then
			local targets = { target }
			for _, jump in chain do
				table.insert(targets, jump[2])
			end
			arrows(targets)
			return
		end
		task.delay(stats.windup, function()
			if not instance.Parent then
				return
			end
			local from = bodyPart.Position
			if stats.shot == "Bolt" then
				bolt(from, target, element)
				for _, jump in chain do
					bolt(jump[1], jump[2], element)
					Effects.burst(jump[2], element, 6, 12, 0.4)
				end
			else
				local length = (target - from).Magnitude
				local beam = makePart("Beam", Vector3.new(BEAM_WIDTH, BEAM_WIDTH, length), element, workspace)
				beam.Material = Enum.Material.Neon
				beam.CFrame = CFrame.lookAt(from, target) * CFrame.new(0, 0, -length / 2)
				Debris:AddItem(beam, BEAM_TIME)
			end
			Effects.burst(target, element, 8, 14, 0.5)
		end)
	end

	-- Dazed: a dim Highlight and stars circling over the outer face, until DazedUntil passes.
	local dazeFolder: Folder? = nil
	local dazeSpin: RBXScriptConnection? = nil
	local function endDaze()
		if dazeSpin then
			dazeSpin:Disconnect()
			dazeSpin = nil
		end
		if dazeFolder then
			dazeFolder:Destroy()
			dazeFolder = nil
		end
	end
	local function showDaze()
		local untilTime = instance:GetAttribute(ATTR.DazedUntil)
		if typeof(untilTime) ~= "number" or workspace:GetServerTimeNow() >= untilTime then
			return
		end
		Effects.burst(bodyPart.Position, DAZE_COLOR, 10, 16, 0.5)
		Sounds.play("DefenseDazed", bodyPart.Position)
		if dazeFolder then
			return
		end
		local made = Instance.new("Folder")
		made.Name = "Daze"
		local dim = Instance.new("Highlight")
		dim.FillColor = Color3.new(0, 0, 0)
		dim.FillTransparency = DAZE_DIM
		dim.OutlineTransparency = 1
		dim.Adornee = instance
		dim.Parent = made
		local stars = {}
		for i = 1, DAZE_STARS do
			local star = makePart("Star", Vector3.one * DAZE_STAR_SIZE, DAZE_COLOR, made)
			star.Shape = Enum.PartType.Ball
			star.Material = Enum.Material.Neon
			stars[i] = star
		end
		made.Parent = instance
		dazeFolder = made
		local size = bodyPart.Size
		local center = bodyPart.CFrame * CFrame.new(0, size.Y / 2 + 1, 0)
		local radius = math.min(size.X, size.Z) * 0.35 + 0.4
		dazeSpin = RunService.RenderStepped:Connect(function()
			local current = instance:GetAttribute(ATTR.DazedUntil)
			if typeof(current) ~= "number" or workspace:GetServerTimeNow() >= current then
				endDaze()
				return
			end
			local turn = os.clock() * DAZE_SPIN
			for i, star in stars do
				local angle = turn + (i - 1) * 2 * math.pi / DAZE_STARS
				star.CFrame = center * CFrame.Angles(0, angle, 0) * CFrame.new(radius, 0.2 * math.sin(angle * 2), 0)
			end
		end)
	end
	showDaze()

	local jamAttachment = Instance.new("Attachment")
	jamAttachment.Parent = bodyPart
	local jamSparks = buildJamSparks(jamAttachment, bodyPart.Size)
	local function showJam()
		jamSparks.Enabled = typeof(instance:GetAttribute(ATTR.Jam)) == "number"
	end
	showJam()

	-- One pip per tier in a row along the back edge of the outer face (the arrow points the other way).
	local pips = Instance.new("Folder")
	pips.Name = "Pips"
	pips.Parent = instance
	local shownTier = UpgradeRules.tier(instance:GetAttribute(ATTR.Tier))
	local function showTier()
		local tier = UpgradeRules.tier(instance:GetAttribute(ATTR.Tier))
		pips:ClearAllChildren()
		local size = bodyPart.Size
		for i = 1, tier do
			local pip = makePart("Pip", Vector3.one * PIP_SIZE, PIP_COLOR, pips)
			pip.Material = Enum.Material.Neon
			local x = (i - (tier + 1) / 2) * PIP_GAP
			pip.CFrame = bodyPart.CFrame * CFrame.new(x, size.Y / 2 + PIP_SIZE / 2, size.Z * 0.46)
		end
		zone = DefenseRules.readZone(instance:GetAttributes()) or zone
		aimStriker()
		aimClaw()
		if not swinging then
			aimSwing()
		end
		if tier > shownTier then
			Effects.burst(bodyPart.Position, PIP_COLOR, 16, 16, 0.5)
			Sounds.play("UpgradeDefense", bodyPart.Position)
		end
		shownTier = tier
	end
	showTier()

	-- HP: a bar over it while hurt, a burst on each hit, and tipped over while Broken.
	local hpBar: BillboardGui? = nil
	if stats.hp and instance:IsA("Model") then
		local model = instance
		local gui = Instance.new("BillboardGui")
		gui.Name = "HpBar"
		gui.Size = HP_BAR_SIZE
		gui.StudsOffsetWorldSpace = Vector3.new(0, bodyPart.Size.Y / 2 + 1.2, 0)
		gui.AlwaysOnTop = true
		gui.MaxDistance = 80
		gui.Adornee = bodyPart
		local back = Instance.new("Frame")
		back.Size = UDim2.fromScale(1, 1)
		back.BackgroundColor3 = Color3.new(0, 0, 0)
		back.BackgroundTransparency = 0.4
		back.BorderSizePixel = 0
		back.Parent = gui
		local fill = Instance.new("Frame")
		fill.BorderSizePixel = 0
		fill.Parent = back
		gui.Parent = instance
		hpBar = gui
		local standing = model:GetPivot()
		local shownHp = instance:GetAttribute(ATTR.Hp) :: number? or 0
		local wasBroken = false
		-- No sounds for the state it already had when it streamed in.
		local shownOnce = false
		local function showHp()
			local hp = instance:GetAttribute(ATTR.Hp) :: number? or 0
			local maxHp = math.max(instance:GetAttribute(ATTR.MaxHp) :: number? or 1, 1)
			local isBroken = instance:GetAttribute(ATTR.Broken) == true
			gui.Enabled = hp < maxHp and not isBroken
			fill.Size = UDim2.fromScale(math.clamp(hp / maxHp, 0, 1), 1)
			fill.BackgroundColor3 = HP_LOW_COLOR:Lerp(HP_COLOR, hp / maxHp)
			if hp < shownHp then
				Effects.burst(bodyPart.Position, stats.color, 6, 12, 0.4)
				Sounds.play("BarricadeHit", bodyPart.Position)
			end
			shownHp = hp
			if isBroken ~= wasBroken then
				wasBroken = isBroken
				local from = model:GetPivot()
				local to = if isBroken
					then standing * CFrame.new(0, -bodyPart.Size.Y / 2 + 0.4, 0) * CFrame.Angles(BROKEN_TILT, 0, 0)
					else standing
				animate(BROKEN_TIME, function(alpha)
					if model.Parent then
						model:PivotTo(from:Lerp(to, alpha))
					end
				end, function() end)
				for _, part in model:GetDescendants() do
					if part:IsA("BasePart") and part ~= bodyPart and part.Name ~= "Pip" then
						part.Transparency = if isBroken then BROKEN_TRANSPARENCY else 0
					end
				end
				if isBroken then
					Effects.burst(bodyPart.Position, stats.color, 20, 18, 0.7)
				end
				if shownOnce then
					Sounds.play(if isBroken then "BarricadeBreak" else "BarricadeRestore", bodyPart.Position)
				end
			end
			shownOnce = true
		end
		showHp()
		table.insert(connections, instance:GetAttributeChangedSignal(ATTR.Hp):Connect(showHp))
		table.insert(connections, instance:GetAttributeChangedSignal(ATTR.MaxHp):Connect(showHp))
		table.insert(connections, instance:GetAttributeChangedSignal(ATTR.Broken):Connect(showHp))
	end

	table.insert(connections, instance:GetAttributeChangedSignal(ATTR.FiredAt):Connect(fire))
	table.insert(connections, instance:GetAttributeChangedSignal(ATTR.Tier):Connect(showTier))
	table.insert(connections, instance:GetAttributeChangedSignal(ATTR.DazedUntil):Connect(showDaze))
	table.insert(connections, instance:GetAttributeChangedSignal(ATTR.Jam):Connect(showJam))

	return function()
		for _, connection in connections do
			connection:Disconnect()
		end
		if striker then
			striker:Destroy()
		end
		if rope then
			rope:Destroy()
		end
		if ball then
			ball:Destroy()
		end
		endDaze()
		jamAttachment:Destroy()
		pips:Destroy()
		if hpBar then
			hpBar:Destroy()
		end
	end
end

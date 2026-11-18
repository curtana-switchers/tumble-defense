--!strict
-- Animates one placed defense when it fires (BuildRules.ATTR FiredAt), by its `shot` style, moving its model's
-- own parts (DefenseModel). Striker: its striking parts shoot out of its face, across its zone and back (the
-- Spring Pad's pad hops, Spike Tiles' spikes rise, the Snare's loop lifts and pulls tight, the Battering Ram's
-- ram shoots out, the Stone Crusher's stone drops to the floor). Drop: a blob falls to the floor (Lava
-- Cauldron). Beam: a straight beam to its Target. Shower: droplets rain across its zone (Storm Cloud; its lightning
-- (BoltAt) is a thick zigzag from its belly to the Target with a crack of thunder, and its Flash light flickers
-- now and then, brightly on a strike). Bolt: a
-- zigzag from its Muzzle to the Target and on along its Chain (Lightning Spire). Flare: puffs burst up across its
-- zone (Tar Pit, Hot Coals). Spray: the head's jaw drops open and puffs stream out of its Mouth, spreading across
-- the zone (Dragon Head, Rust Gargoyle, Frost Gargoyle). Arrow: the crossbow swings to its Target and arrows fly
-- from its Muzzle to the Target and the end of each Chain line, then the string recocks (Arrow Tower's volley,
-- Ballista). Swing: the log, resting swung back against its facing, swings through the zone and back (Swinging
-- Log). Claw: the Arm shoots out across the zone with its jaws open, they snap shut, and it yanks back and opens
-- again (Iron Claw). Ball: a ball flies from its Muzzle along each Chain line in turn, through enemies and off
-- walls (Ricochet).
-- Wheel: the wheel spins while it works and sparks at most once per cooldown (Thornwheel). Chakram: a spinning blade
-- flies from its Muzzle to the zone's end and back (Chakram Launcher), spinning in place there a while first with
-- its owner's Hover Blade thread (Specs).
-- Each plays its sound and bursts in its element's color where the hit lands,
-- timed to land with the windup. While Dazed (DazedUntil) it goes dim and stars circle over its outer face; the
-- hit that Dazes it bursts and thunks. It is dim too while the mount it stands on is broken (Unmounted), and a broken
-- mount stays upright. Static sparks crackle off it while a Jamming aura is over it (Jam). Local
-- to this client. Gold pips on its back edge show its upgrade tier (Tier); an upgrade sparkles, flashes gold, hops, sends
-- a ring up it and chimes a step higher each tier (TrapJuice), and a
-- Striker's reach follows its new zone. Every one shows an HP bar over it while hurt (Durability) and throws
-- splinters and thunks on each hit; while Broken it is faded, smokes and is tagged BROKEN (a Block also lies
-- tipped over), and while repairing (RepairEnd) the bar turns blue under a REPAIRING tag. A Decoy Dummy wears its
-- threads once built (DecoyLook). Still traps idle (TrapIdle).
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local BuildStages = require(script.Parent.Parent.BuildStages)
local Config = require(ReplicatedStorage.Shared.Config)
local DecoyLook = require(script.Parent.Parent.DecoyLook)
local DefenseModel = require(ReplicatedStorage.Shared.DefenseModel)
local DefenseRules = require(ReplicatedStorage.Shared.DefenseRules)
local Effects = require(ReplicatedStorage.Shared.Effects)
local MatchClock = require(ReplicatedStorage.Shared.MatchClock)
local PerkRules = require(ReplicatedStorage.Shared.PerkRules)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local TrapIdle = require(script.Parent.Parent.TrapIdle)
local TrapJuice = require(script.Parent.Parent.TrapJuice)
local Types = require(ReplicatedStorage.Shared.Types)
local Ui = require(ReplicatedStorage.Shared.Ui)
local UpgradeRules = require(ReplicatedStorage.Shared.UpgradeRules)

local ATTR = BuildRules.ATTR
local MIN_STRIKE = 1 -- studs
-- An upgrade's juice: its chime's pitch rises this much a tier, and it hops this high over this long.
local UPGRADE_PITCH_STEP = 0.12
local UPGRADE_HOP = 0.5
local UPGRADE_HOP_TIME = 0.3
local MIN_OUT_TIME = 0.06
local BACK_TIME = 0.35
local BEAM_TIME = 0.12
local BEAM_WIDTH = 0.3
local BEAM_HOLD = 0.85 -- share of its cooldown a Beam stays up
local WHEEL_SPIN = 7 -- radians per second
local WHEEL_DRAW_DISTANCE = 150 -- studs from the camera past which it stops spinning
local CHAKRAM_SIZE = 2.4 -- studs across
local CHAKRAM_TOOTH = 3.0 -- studs tip to tip
local CHAKRAM_SPIN = 30 -- radians per second
local DROP_SIZE = 1.4
local DROPLETS = 14
local DROPLET_SIZE = 0.4
-- Seconds between droplets leaving; each takes the windup to arrive.
local DROPLET_GAP = 0.02
local MIN_FLIGHT = 0.15
local CANNON_KICK = 0.6 -- studs a Boulder Cannon's barrel recoils
local CANNON_RECOIL_TIME = 0.45
local HOP_DUST = Color3.fromRGB(150, 135, 115)
local FLARE_PUFFS = 6
local FLARE_LIFT = 0.3 -- studs over the zone's floor
local SPRAY_PUFFS = 18
local SPRAY_GAP = 0.015
local SPRAY_SIZE = 0.5
local SPRAY_GROWTH = 4 -- times its size by the far end
local ARROW_LENGTH = 0.8 -- studs per footprint cell
local ARROW_WIDTH = 0.2
local SWING_BACK_TIME = 0.9
local RECOCK_TIME = 0.5
local AIM_KICK = 0.35 -- studs a tower's crossbow recoils
local COG_CLICK_TIME = 0.4 -- a gearbox cog's click per shot
local MOUTH_SHUT_TIME = 0.3
local CLAW_SHUT_TIME = 0.06
local CLAW_OPEN_TIME = 0.25
-- An aura's ring: its thickness, height over the floor (up to twice this), seconds and starting transparency.
local PULSE_THICK = 0.08
local PULSE_LIFT = 0.1
local PULSE_TIME = 0.9
local PULSE_FADE = 0.65
local BOLT_SEGMENTS = 6
local BOLT_JITTER = 0.8 -- studs
-- Storm Cloud lightning: its width and how long it stays, its fork's share of the way down, and the cloud's
-- Flash: a strike's brightness and time, and the seconds between idle flickers.
local STORM_WIDTH = 0.45
local STORM_TIME = 0.2
local STORM_FORK = 0.55
local STORM_COLOR = Color3.fromRGB(255, 250, 200)
local FLASH_BRIGHTNESS = 6
local FLASH_TIME = 0.15
local FLICKER_GAP = NumberRange.new(3, 7)
local FLICKER_TIME = 0.08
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
-- The BROKEN/REPAIRING tag over the HP bar, in pixels.
local HP_TAG_HEIGHT = 14
local REPAIR_COLOR = Color3.fromRGB(90, 190, 255)
local SMOKE_COLOR = Color3.fromRGB(70, 70, 70)
local SMOKE_RATE = 6 -- per second, while Broken
-- A `showsArea` aura's area on the ground: studs over the floor and how thick, the rim's width, and how see-through
-- the disc and the rim are. A dashed rim ("Defenses") has a dash about every AREA_DASH_STEP studs round, at least
-- AREA_DASH_MIN, each AREA_DASH_SHARE of its step long and a little thicker than the disc, so their faces never
-- share a plane.
local AREA_LIFT = 0.2
local AREA_HEIGHT = 0.05
local AREA_RIM = 0.6
local AREA_FILL = 0.82
local AREA_EDGE = 0.15
local AREA_DASH_STEP = 2.4
local AREA_DASH_MIN = 12
local AREA_DASH_SHARE = 0.55
local AREA_DASH_HEIGHT = 0.09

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

-- A neon zigzag from `from` to `to`, `width` thick (BEAM_WIDTH when nil), that vanishes after `time` (BEAM_TIME).
local function bolt(from: Vector3, to: Vector3, color: Color3, width: number?, time: number?)
	local points = { from }
	for i = 1, BOLT_SEGMENTS - 1 do
		local jitter = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 2 * BOLT_JITTER
		table.insert(points, from:Lerp(to, i / BOLT_SEGMENTS) + jitter)
	end
	table.insert(points, to)
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local length = (b - a).Magnitude
		local thick = width or BEAM_WIDTH
		local segment = makePart("Bolt", Vector3.new(thick, thick, length), color, workspace)
		segment.Material = Enum.Material.Neon
		segment.CFrame = CFrame.lookAt(a, b) * CFrame.new(0, 0, -length / 2)
		Debris:AddItem(segment, time or BEAM_TIME)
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
	-- Base, framing and structure while it builds (Config.BUILD_TIME).
	local stopBuilding: (() -> ())? = nil
	local buildEnd = instance:GetAttribute(ATTR.BuildEnd)
	if typeof(buildEnd) == "number" and buildEnd > MatchClock.now() then
		stopBuilding = BuildStages.play(instance, bodyPart, buildEnd, function(part, solid)
			local faded = instance:GetAttribute(ATTR.Broken) == true and part.Name ~= "Pip"
			return if faded then math.max(solid, BROKEN_TRANSPARENCY) else solid
		end)
	end
	local element = Config.ELEMENT_COLORS[stats.element]
	local connections: { RBXScriptConnection } = {}
	-- Sold: the build stages backwards until it's gone (Config.SELL_TIME).
	local function startSelling()
		local sellEnd = instance:GetAttribute(ATTR.SellEnd)
		if typeof(sellEnd) ~= "number" then
			return
		end
		if stopBuilding then
			stopBuilding()
		end
		stopBuilding = BuildStages.play(instance, bodyPart, sellEnd, function(_, solid)
			return solid
		end, true)
	end
	table.insert(connections, instance:GetAttributeChangedSignal(ATTR.SellEnd):Connect(startSelling))
	startSelling()

	local defenseModel: Model? = if instance:IsA("Model") then instance else nil

	-- Striker: out until it reaches the zone's end.
	local strikeReach = MIN_STRIKE
	local function aimStriker()
		strikeReach = math.max(MIN_STRIKE, zone.size.Y - bodyPart.Size.Y)
	end
	aimStriker()

	-- Swing: the rope reaches down to just over the floor and rests swung back to the zone's edge.
	local restAngle = 0
	local function aimSwing()
		if defenseModel and stats.shot == "Swing" then
			restAngle = DefenseModel.fitSwing(defenseModel, zone)
			DefenseModel.poseSwing(defenseModel, restAngle)
		end
	end
	aimSwing()

	-- Where its shots start: its Muzzle or Mouth, else its middle.
	local function muzzle(): Vector3
		local part = instance:FindFirstChild("Muzzle") or instance:FindFirstChild("Mouth")
		return if part and part:IsA("BasePart") then part.Position else bodyPart.Position
	end

	-- Claw: shot out until the shut jaws' tips reach the zone's end.
	local clawModel: Model? = if stats.shot == "Claw" then defenseModel else nil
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
			MatchClock.delay((i - 1) * DROPLET_GAP, function()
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
		MatchClock.delay(stats.windup, function()
			if not instance.Parent then
				return
			end
			local half = zone.size / 2
			-- Near the floor where enemies walk: the zone's bottom on the floor, its far end from a ceiling, all along
			-- its depth out of a wall.
			local up = zone.cframe.UpVector.Y
			for _ = 1, FLARE_PUFFS do
				local depth = if up > 0.9
					then -half.Y + FLARE_LIFT
					elseif up < -0.9 then half.Y - FLARE_LIFT
					else (math.random() * 2 - 1) * half.Y
				local spot = zone.cframe
					* CFrame.new((math.random() * 2 - 1) * half.X, depth, (math.random() * 2 - 1) * half.Z)
				Effects.burst(spot.Position, element, 6, 10, 0.5)
			end
		end)
	end

	-- The jaw drops open and puffs stream from the Mouth to random spots across the zone's far end, swelling and
	-- fading as they go; the jaw shuts after.
	local function spray()
		local face = bodyPart.CFrame * CFrame.new(0, bodyPart.Size.Y / 2, 0)
		local length = math.max(MIN_STRIKE, zone.size.Y - bodyPart.Size.Y)
		local mouth = face:PointToObjectSpace(muzzle())
		face *= CFrame.new(mouth.X, 0, mouth.Z)
		local head = defenseModel
		if head then
			animate(MIN_OUT_TIME, function(alpha)
				DefenseModel.poseMouth(head, alpha)
			end, function()
				MatchClock.delay(flight, function()
					animate(MOUTH_SHUT_TIME, function(alpha)
						DefenseModel.poseMouth(head, 1 - alpha)
					end, function() end)
				end)
			end)
		end
		local half = zone.size.X / 2
		for i = 1, SPRAY_PUFFS do
			MatchClock.delay((i - 1) * SPRAY_GAP, function()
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
		MatchClock.delay(flight, function()
			if instance.Parent then
				Effects.burst((face * CFrame.new(0, length, 0)).Position, element, 10, 14, 0.5)
			end
		end)
	end

	-- The log swings from resting back, through the bottom as the windup ends, out to the front and back again.
	local swinging = false
	local function swing()
		local log = defenseModel
		if swinging or not log then
			return
		end
		swinging = true
		local hitDone = false
		animate(flight * 2, function(alpha)
			local at = DefenseModel.poseSwing(log, restAngle * math.cos(math.pi * alpha))
			if alpha >= 0.5 and not hitDone and at then
				hitDone = true
				Effects.burst(at, element, 14, 20, 0.6)
			end
		end, function()
			animate(SWING_BACK_TIME, function(alpha)
				DefenseModel.poseSwing(log, -restAngle * math.cos(math.pi * alpha))
			end, function()
				swinging = false
			end)
		end)
	end

	-- How far the claw reaches for its Target (the enemy it grabs): until the shut jaws' tips reach it, no further
	-- than the zone's end.
	local function clawOut(): number
		local target = instance:GetAttribute(ATTR.Target)
		if typeof(target) ~= "Vector3" then
			return clawReach
		end
		local out = bodyPart.CFrame.UpVector
		local gap = (target - bodyPart.Position):Dot(out) - bodyPart.Size.Y / 2
		return math.clamp(gap - bodyPart.Size.Y - DefenseModel.CLAW_LENGTH, MIN_STRIKE, clawReach)
	end
	-- Seconds a dragged enemy skids `studs` to a stop (DefenseRules.skidTo: it slows evenly to the stop).
	local function skidTime(studs: number): number
		return math.max(math.sqrt(2 * math.max(studs, 0) / Config.KNOCK_FRICTION), CLAW_SHUT_TIME)
	end

	-- Out open, speeding up, to land on its target as the windup ends; snaps shut and drags it back to the wall as
	-- fast as it skids, then opens. On a held enemy (Grip) it stays shut `grip` seconds, tugs it `nudge` studs back,
	-- opens and draws back alone.
	local clawing = false
	local function claw()
		local model = clawModel
		if not model or clawing then
			return
		end
		clawing = true
		local reach = clawOut()
		local held = instance:GetAttribute(ATTR.Grip) == true
		local function open(from: number)
			animate(BACK_TIME, function(alpha)
				DefenseModel.poseClaw(model, from * (1 - alpha) * (1 - alpha), 1 - alpha)
			end, function()
				DefenseModel.poseClaw(model, 0, 0)
				clawing = false
			end)
		end
		animate(flight, function(alpha)
			DefenseModel.poseClaw(model, reach * alpha * alpha, 0)
		end, function()
			animate(CLAW_SHUT_TIME, function(alpha)
				DefenseModel.poseClaw(model, reach, alpha)
			end, function()
				local head = model:FindFirstChild("Head")
				if head and head:IsA("BasePart") then
					Effects.burst(head.Position, element, 12, 20, 0.6)
				end
				if not held then
					local back = skidTime(reach)
					animate(back, function(alpha)
						DefenseModel.poseClaw(model, reach * (1 - alpha) * (1 - alpha), 1)
					end, function()
						animate(CLAW_OPEN_TIME, function(alpha)
							DefenseModel.poseClaw(model, 0, 1 - alpha)
						end, function()
							clawing = false
						end)
					end)
					return
				end
				local tug = math.min(stats.nudge or 0, reach)
				MatchClock.delay(stats.grip or 0, function()
					if not model.Parent then
						clawing = false
						return
					end
					animate(skidTime(tug), function(alpha)
						DefenseModel.poseClaw(model, reach - tug * (1 - (1 - alpha) * (1 - alpha)), 1)
					end, function()
						open(reach - tug)
					end)
				end)
			end)
		end)
	end

	-- The crossbow swings to the first of `targets` over the flight (its turntable and pinion with it) and an arrow
	-- flies from where its Muzzle ends up to each, landing as the windup ends; the string snaps forward, the bow
	-- kicks back, and it eases forward as it recocks (its ratchet clicking round).
	local function arrows(targets: { Vector3 })
		local from = muzzle()
		local turret = defenseModel
		if turret then
			local yaw = turret:GetAttribute("Yaw")
			local was = if typeof(yaw) == "number" then yaw else 0
			from = DefenseModel.poseAim(turret, targets[1], 0, AIM_KICK) or from
			local goal = turret:GetAttribute("Yaw")
			if typeof(goal) == "number" then
				local turn = (goal - was + math.pi) % (2 * math.pi) - math.pi
				animate(flight, function(alpha)
					turret:SetAttribute("Yaw", was + turn * (1 - (1 - alpha) ^ 2))
					DefenseModel.poseAim(turret, nil, 0, AIM_KICK)
				end, function() end)
			end
			MatchClock.delay(flight, function()
				animate(RECOCK_TIME, function(alpha)
					DefenseModel.poseAim(turret, nil, alpha, AIM_KICK * (1 - alpha) ^ 2)
				end, function() end)
			end)
		end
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

	-- A ball setting off as the windup ends and flying along `legs` (the first from the Muzzle) at its speed,
	-- bursting where each leg ends (Split Shot's fragments leave together: DefenseRules.legStarts). With `ballHop`
	-- it follows the floor (DefenseRules.ballTracks, as the server does): rolling, hopping and dropping off ledges,
	-- thudding and puffing dust where it lands, gone into a pit. A cannon swings its barrel onto the first leg over
	-- the windup, kicks back as it fires and reloads.
	local function ball(legs: { { Vector3 } })
		local speed = stats.ballSpeed or Config.RICOCHET.speed
		local starts = DefenseRules.legStarts(legs, speed)
		local tracks = if stats.ballHop
			then DefenseRules.ballTracks(legs, stats, DefenseRules.arenaBallGround())
			else nil
		local radius = Config.RICOCHET.ballSize * stats.size / 2
		local cannon = if defenseModel and defenseModel:GetAttribute("CannonPivot") then defenseModel else nil
		if cannon and legs[1] then
			local aim, was = legs[1][2], muzzle()
			animate(math.max(stats.windup, MIN_FLIGHT), function(alpha)
				DefenseModel.poseCannon(cannon, was:Lerp(aim, alpha * alpha * (3 - 2 * alpha)), 0, true)
			end, function()
				animate(CANNON_RECOIL_TIME, function(alpha)
					DefenseModel.poseCannon(cannon, aim, CANNON_KICK * (1 - alpha) ^ 2, false)
				end, function()
					MatchClock.delay(math.min(stats.cooldown * 0.5, 1), function()
						if cannon.Parent then
							DefenseModel.poseCannon(cannon, nil, 0, true)
						end
					end)
				end)
			end)
		end
		local delay = if cannon then math.max(stats.windup, MIN_FLIGHT) else stats.windup
		for i, leg in legs do
			local track = tracks and tracks[i]
			if tracks and not track then
				break
			end
			local length = if track then track.length else DefenseRules.legLength(leg)
			MatchClock.delay(delay + starts[i], function()
				if not instance.Parent then
					return
				end
				local from, to = if i == 1 then muzzle() else leg[1], leg[2]
				local shot =
					makePart("Ball", Vector3.one * Config.RICOCHET.ballSize * stats.size, stats.color, workspace)
				shot.Shape = Enum.PartType.Ball
				shot.Material = if stats.element == "Magic" then Enum.Material.Neon else Enum.Material.Slate
				shot.Position = from
				-- Where a floor-following ball is `along` studs into the leg: on its track, the first leg easing in
				-- from the Muzzle over its straight flight.
				local flatWay = Vector3.new(leg[2].X - leg[1].X, 0, leg[2].Z - leg[1].Z)
				local heading = if flatWay.Magnitude > 1e-3 then flatWay.Unit else Vector3.zero
				local spinAxis = Vector3.new(0, 1, 0):Cross(heading)
				local function onTrack(along: number): Vector3
					local way = track :: DefenseRules.Track
					local here = leg[1] + heading * along
					local point = Vector3.new(here.X, DefenseRules.trackY(way, along), here.Z)
					if i == 1 then
						point += (from - leg[1]) * math.max(0, 1 - along / math.max(way.flight, 2))
					end
					return point
				end
				local finish = if track then onTrack(length) else to
				animate(math.max(length / speed, 0.03), function(alpha)
					if track then
						local along = alpha * length
						shot.CFrame = CFrame.new(onTrack(along))
							* (
								if spinAxis.Magnitude > 1e-3
									then CFrame.fromAxisAngle(spinAxis.Unit, along / radius)
									else CFrame.identity
							)
					else
						shot.Position = from:Lerp(to, alpha)
					end
				end, function()
					shot:Destroy()
					Effects.burst(finish, element, 8, 14, 0.5)
				end)
				if track then
					for _, landing in track.landings do
						MatchClock.delay(landing.at / speed, function()
							local landed = onTrack(landing.at) - Vector3.new(0, radius, 0)
							Effects.burst(landed, HOP_DUST, 6, 6 + landing.height * 2, 0.5)
							Sounds.play("WallThud", landed, 0.7, math.clamp(landing.height / 2, 0.3, 1.2))
						end)
					end
				end
			end)
		end
	end

	-- A spinning blade from the Muzzle straight out to the zone's end as the windup ends, and back in another.
	local function chakram()
		local from = muzzle()
		local up = zone.cframe.UpVector
		local far = (zone.cframe * CFrame.new(0, zone.size.Y / 2, 0)).Position
		local to = from + up * math.max(MIN_STRIKE, up:Dot(far - from))
		-- As big as the launcher's own Blade (grown with its footprint, DefenseModel).
		local blade = instance:FindFirstChild("Blade")
		local scale = if blade and blade:IsA("BasePart") then blade.Size.Y / CHAKRAM_SIZE else 1
		local disc =
			makePart("Chakram", Vector3.new(0.2, CHAKRAM_SIZE * scale, CHAKRAM_SIZE * scale), stats.color, workspace)
		disc.Shape = Enum.PartType.Cylinder
		disc.Material = Enum.Material.Metal
		-- A hair apart in thickness, so the crossed teeth share no face plane.
		local tooth1 = makePart("Tooth", Vector3.new(CHAKRAM_TOOTH * scale, 0.12, 0.5 * scale), stats.color, workspace)
		local tooth2 = makePart("Tooth", Vector3.new(0.5 * scale, 0.14, CHAKRAM_TOOTH * scale), stats.color, workspace)
		local function place(point: Vector3, spun: number)
			local frame = CFrame.new(point) * CFrame.Angles(0, spun, 0)
			disc.CFrame = frame * CFrame.Angles(0, 0, math.pi / 2)
			tooth1.CFrame = frame
			tooth2.CFrame = frame
		end
		local started = os.clock()
		local function spun(): number
			return (os.clock() - started) * CHAKRAM_SPIN
		end
		place(from, 0)
		local hover =
			PerkRules.specialize(stats, PerkRules.decodeIds(instance:GetAttribute(PerkRules.ATTR.Specs))).hover
		local function back()
			animate(flight, function(alpha)
				place(to:Lerp(from, alpha), spun())
			end, function()
				disc:Destroy()
				tooth1:Destroy()
				tooth2:Destroy()
			end)
		end
		animate(flight, function(alpha)
			place(from:Lerp(to, alpha), spun())
		end, function()
			Effects.burst(to, element, 8, 14, 0.4)
			Sounds.play(stats.sound, to)
			if not hover then
				back()
				return
			end
			-- Hover Blade: spins in place, throwing sparks on each cut.
			local cuts = 0
			animate(hover.seconds, function(alpha)
				place(to, spun())
				local due = math.floor(alpha * hover.ticks)
				if due > cuts then
					cuts = due
					Effects.burst(to, element, 6, 12, 0.3)
				end
			end, back)
		end)
	end

	-- A faint ring spreading from its foot to the zone's edge. Rings from auras side by side sit at different heights.
	local function pulse()
		local ground = zone.cframe.Position.Y - zone.size.Y / 2 + 1 + PULSE_LIFT + math.random() * PULSE_LIFT
		local centre = Vector3.new(zone.cframe.Position.X, ground, zone.cframe.Position.Z)
		local ring = makePart("Pulse", Vector3.new(PULSE_THICK, 1, 1), stats.color, workspace)
		ring.Shape = Enum.PartType.Cylinder
		ring.Material = Enum.Material.Neon
		ring.CFrame = CFrame.new(centre) * CFrame.Angles(0, 0, math.pi / 2)
		animate(PULSE_TIME, function(alpha)
			local across = math.max(zone.size.X * alpha, 1)
			ring.Size = Vector3.new(PULSE_THICK, across, across)
			ring.Transparency = PULSE_FADE + (1 - PULSE_FADE) * alpha
		end, function()
			ring:Destroy()
		end)
	end

	-- `showsArea`: its zone drawn on the ground all the time, a see-through disc with a bright rim: solid in its own
	-- colour for an aura on players (War Banner), dashed in Config.DEFENSE_AREA_COLOR for one on other traps (Mana
	-- Crystal). Handle adornments, so nothing lies on the floor's plane (and overlapping ones don't flicker). The
	-- disc is area[1], the rim or the dashes the rest.
	local dashed = stats.showsArea == "Defenses"
	local areaColor = if dashed then Config.DEFENSE_AREA_COLOR else stats.color
	local area: { HandleAdornment } = {}
	local function showArea()
		local hidden = instance:GetAttribute(ATTR.Broken) == true
		for i, ring in area do
			ring.Transparency = if hidden then 1 elseif i == 1 then AREA_FILL else AREA_EDGE
		end
	end
	local function addArea(ring: HandleAdornment)
		ring.Name = "Area"
		ring.Adornee = bodyPart
		ring.Color3 = areaColor
		ring.Parent = bodyPart
		table.insert(area, ring)
	end
	local function placeArea()
		local radius = zone.size.X / 2
		local ground = zone.cframe.Position.Y - zone.size.Y / 2 + 1 + AREA_LIFT
		-- Its local Z points straight up: the disc lies in its X-Y plane.
		local spot = bodyPart.CFrame:ToObjectSpace(
			CFrame.new(zone.cframe.Position.X, ground, zone.cframe.Position.Z) * CFrame.Angles(math.pi / 2, 0, 0)
		)
		if dashed then
			for i = #area, 2, -1 do
				area[i]:Destroy()
				area[i] = nil
			end
			local count = math.max(AREA_DASH_MIN, math.floor(2 * math.pi * radius / AREA_DASH_STEP))
			local length = 2 * math.pi * radius / count * AREA_DASH_SHARE
			for i = 1, count do
				local dash = Instance.new("BoxHandleAdornment")
				dash.Size = Vector3.new(length, AREA_RIM, AREA_DASH_HEIGHT)
				dash.CFrame = spot
					* CFrame.Angles(0, 0, (i - 1) / count * 2 * math.pi)
					* CFrame.new(0, math.max(radius - AREA_RIM / 2, 0), 0)
				addArea(dash)
			end
		end
		for i, ring in area do
			if ring:IsA("CylinderHandleAdornment") then
				ring.CFrame = spot
				ring.Radius = radius
				ring.InnerRadius = if i == 1 then 0 else math.max(radius - AREA_RIM, 0)
			end
		end
		showArea()
	end
	if stats.showsArea then
		for _ = 1, if dashed then 1 else 2 do
			local ring = Instance.new("CylinderHandleAdornment")
			ring.Height = AREA_HEIGHT
			addArea(ring)
		end
		placeArea()
	end
	local areaBroken = instance:GetAttributeChangedSignal(ATTR.Broken):Connect(showArea)

	local wheelQuietUntil = 0
	local function fire()
		if stats.shot == "Wheel" then
			-- A contact trap fires for each enemy: one rasp and one spray of sparks per cooldown is plenty.
			local now = os.clock()
			if now >= wheelQuietUntil then
				wheelQuietUntil = now + stats.cooldown
				Sounds.play(stats.sound, bodyPart.Position)
				local rim = bodyPart.CFrame * CFrame.new(0, bodyPart.Size.Y / 2 + DefenseModel.WHEEL_OUT, 0)
				Effects.burst(rim.Position, element, 6, 12, 0.3)
			end
			return
		end
		Sounds.play(stats.sound, bodyPart.Position)
		-- Clockwork: its gearbox's cog clicks a tooth round (DefenseModel.workCog).
		local worked = defenseModel
		if worked and worked:GetAttribute("WorkCog") then
			animate(COG_CLICK_TIME, function(alpha)
				DefenseModel.workCog(worked, alpha)
			end, function() end)
		end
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
		elseif stats.shot == "Chakram" then
			chakram()
			return
		elseif stats.shot == "Pulse" then
			pulse()
			return
		end
		local struck = defenseModel
		if stats.shot == "Striker" and struck then
			-- Out speeding up, a burst where it lands, then back easing in.
			animate(math.max(stats.windup, MIN_OUT_TIME), function(alpha)
				DefenseModel.poseStrike(struck, strikeReach * alpha * alpha)
			end, function()
				local at = DefenseModel.poseStrike(struck, strikeReach)
				if at and struck.Parent then
					Effects.burst(at, element, 12, 20, 0.6)
				end
				animate(BACK_TIME, function(alpha)
					local left = 1 - alpha
					DefenseModel.poseStrike(struck, strikeReach * left * left)
				end, function() end)
			end)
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
		elseif stats.shot == "Ball" then
			ball(chain)
			return
		end
		MatchClock.delay(stats.windup, function()
			if not instance.Parent then
				return
			end
			local from = muzzle()
			if stats.shot == "Bolt" then
				bolt(from, target, element)
				for _, jump in chain do
					bolt(jump[1], jump[2], element)
					Effects.burst(jump[2], element, 6, 12, 0.4)
				end
			else
				local length = (target - from).Magnitude
				local beam = makePart("Beam", Vector3.new(BEAM_WIDTH, BEAM_WIDTH, length), stats.color, workspace)
				beam.Material = Enum.Material.Neon
				beam.CFrame = CFrame.lookAt(from, target) * CFrame.new(0, 0, -length / 2)
				-- Held until nearly the next shot, so it reads as one steady beam.
				Debris:AddItem(beam, math.max(BEAM_TIME, stats.cooldown * BEAM_HOLD))
			end
			Effects.burst(target, if stats.shot == "Beam" then stats.color else element, 8, 14, 0.5)
		end)
	end

	-- Storm Cloud: its Flash light lights up for `seconds` at `brightness`.
	local flashLight = instance:FindFirstChild("Flash", true)
	local flashes = 0
	local function flash(brightness: number, seconds: number)
		if not flashLight or not flashLight:IsA("PointLight") then
			return
		end
		local light = flashLight
		flashes += 1
		local mine = flashes
		light.Brightness = brightness
		light.Enabled = true
		MatchClock.delay(seconds, function()
			if flashes == mine then
				light.Enabled = false
			end
		end)
	end

	-- Its lightning: a thick zigzag from the belly to the Target, a fork off it, a burst, a flash and thunder.
	local function strike()
		local target = instance:GetAttribute(ATTR.Target)
		if typeof(target) ~= "Vector3" then
			return
		end
		local from = (bodyPart.CFrame * CFrame.new(0, bodyPart.Size.Y / 2, 0)).Position
		bolt(from, target, STORM_COLOR, STORM_WIDTH, STORM_TIME)
		local split = from:Lerp(target, STORM_FORK)
		local side = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 6
		bolt(split, split:Lerp(target, 0.6) + side, STORM_COLOR, STORM_WIDTH * 0.5, STORM_TIME)
		Effects.burst(target, Config.ELEMENT_COLORS["Shock" :: Types.Element], 16, 18, 0.6)
		flash(FLASH_BRIGHTNESS, FLASH_TIME)
		Sounds.play("ThunderCrack", bodyPart.Position)
	end

	-- Idle flickers inside the cloud while it stands.
	local flickers = if flashLight and stats.boltEvery
		then task.spawn(function()
			while true do
				task.wait(FLICKER_GAP.Min + math.random() * (FLICKER_GAP.Max - FLICKER_GAP.Min))
				if instance:GetAttribute(ATTR.Broken) ~= true then
					flash(FLASH_BRIGHTNESS * 0.4, FLICKER_TIME)
				end
			end
		end)
		else nil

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
		if typeof(untilTime) ~= "number" or MatchClock.now() >= untilTime then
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
			if typeof(current) ~= "number" or MatchClock.now() >= current then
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
		if #area > 0 then
			placeArea()
		end
		aimStriker()
		aimClaw()
		if not swinging then
			aimSwing()
		end
		if tier > shownTier then
			Effects.burst(bodyPart.Position, PIP_COLOR, 16, 16, 0.5)
			-- Juice: it flashes gold and hops, a ring rises up it, and the chime climbs a step a tier.
			Sounds.play("UpgradeDefense", bodyPart.Position, 1 + UPGRADE_PITCH_STEP * (tier - 1))
			local base = bodyPart.CFrame * CFrame.new(0, -size.Y / 2, 0)
			local tall = if defenseModel then defenseModel:GetExtentsSize().Magnitude * 0.5 else size.Y
			TrapJuice.sparkleRing(base, Vector2.new(size.X, size.Z) / 2, math.max(tall, 2), PIP_COLOR)
			if defenseModel then
				TrapJuice.glow(defenseModel, PIP_COLOR)
				TrapJuice.bounce(defenseModel, base.UpVector, UPGRADE_HOP, UPGRADE_HOP_TIME)
			end
		end
		shownTier = tier
	end
	showTier()

	-- HP: a bar over it while hurt or repairing, a burst on each hit, a tag while Broken or repairing; while
	-- Broken it is faded and smokes, and a Block lies tipped over.
	local hpBar: BillboardGui? = nil
	local smoke: ParticleEmitter? = nil
	if instance:IsA("Model") then
		local model = instance
		local gui = Instance.new("BillboardGui")
		gui.Name = "HpBar"
		gui.Size = UDim2.new(HP_BAR_SIZE.X, UDim.new(0, HP_BAR_SIZE.Y.Offset + HP_TAG_HEIGHT))
		gui.StudsOffsetWorldSpace = Vector3.new(0, bodyPart.Size.Y / 2 + 1.4, 0)
		gui.AlwaysOnTop = true
		gui.MaxDistance = 80
		gui.Adornee = bodyPart
		local tag = Instance.new("TextLabel")
		tag.BackgroundTransparency = 1
		tag.Size = UDim2.new(1, 0, 0, HP_TAG_HEIGHT)
		tag.Font = Ui.FONT
		tag.TextScaled = true
		tag.TextStrokeTransparency = 0.3
		tag.Parent = gui
		local back = Instance.new("Frame")
		back.Position = UDim2.fromOffset(0, HP_TAG_HEIGHT)
		back.Size = UDim2.new(1, 0, 0, HP_BAR_SIZE.Y.Offset)
		back.BackgroundColor3 = Color3.new(0, 0, 0)
		back.BackgroundTransparency = 0.4
		back.BorderSizePixel = 0
		back.Parent = gui
		local fill = Instance.new("Frame")
		fill.BorderSizePixel = 0
		fill.Parent = back
		gui.Parent = instance
		hpBar = gui
		local emitter = Instance.new("ParticleEmitter")
		emitter.Color = ColorSequence.new(SMOKE_COLOR)
		emitter.LightInfluence = 1
		emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1.6) })
		emitter.Transparency =
			NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1) })
		emitter.Lifetime = NumberRange.new(1, 1.6)
		emitter.Speed = NumberRange.new(1.5, 3)
		emitter.SpreadAngle = Vector2.new(25, 25)
		emitter.Rate = 0
		emitter.Parent = bodyPart
		smoke = emitter
		-- A broken mount stays upright: the traps on it would float.
		local tips = stats.kind == "Block" and not stats.mount
		local standing = model:GetPivot()
		-- Each part's own transparency, to fade from and back to.
		local clear: { [BasePart]: number } = {}
		local shownHp = instance:GetAttribute(ATTR.Hp) :: number? or 0
		local wasBroken = false
		-- No sounds for the state it already had when it streamed in.
		local shownOnce = false
		local function showHp()
			local hp = instance:GetAttribute(ATTR.Hp) :: number? or 0
			local maxHp = math.max(instance:GetAttribute(ATTR.MaxHp) :: number? or 1, 1)
			local isBroken = instance:GetAttribute(ATTR.Broken) == true
			local repairing = instance:GetAttribute(ATTR.RepairEnd) ~= nil
			gui.Enabled = (hp < maxHp and not isBroken) or repairing or isBroken
			back.Visible = hp < maxHp and (repairing or not isBroken)
			tag.Visible = isBroken or repairing
			tag.Text = if repairing then "REPAIRING" else "BROKEN"
			tag.TextColor3 = if repairing then REPAIR_COLOR else HP_LOW_COLOR
			fill.Size = UDim2.fromScale(math.clamp(hp / maxHp, 0, 1), 1)
			fill.BackgroundColor3 = if repairing then REPAIR_COLOR else HP_LOW_COLOR:Lerp(HP_COLOR, hp / maxHp)
			if hp < shownHp then
				Effects.burst(bodyPart.Position, stats.color, 6, 12, 0.4)
				Sounds.play("BarricadeHit", bodyPart.Position)
			end
			shownHp = hp
			if isBroken ~= wasBroken then
				wasBroken = isBroken
				emitter.Rate = if isBroken then SMOKE_RATE else 0
				if tips then
					local from = model:GetPivot()
					local to = if isBroken
						then standing * CFrame.new(0, -bodyPart.Size.Y / 2 + 0.4, 0) * CFrame.Angles(BROKEN_TILT, 0, 0)
						else standing
					animate(BROKEN_TIME, function(alpha)
						if model.Parent then
							model:PivotTo(from:Lerp(to, alpha))
						end
					end, function() end)
				end
				for _, part in model:GetDescendants() do
					if part:IsA("BasePart") and part ~= bodyPart and part.Name ~= "Pip" then
						if clear[part] == nil then
							local solid = part:GetAttribute(BuildStages.SOLID)
							clear[part] = if typeof(solid) == "number" then solid else part.Transparency
						end
						part.Transparency = if isBroken then math.max(clear[part], BROKEN_TRANSPARENCY) else clear[part]
					end
				end
				if isBroken then
					Effects.burst(bodyPart.Position, stats.color, 20, 18, 0.7)
				end
				if shownOnce then
					Sounds.play(if isBroken then "BarricadeBreak" else "RepairDone", bodyPart.Position)
				end
			end
			shownOnce = true
		end
		local function showRepair()
			if instance:GetAttribute(ATTR.RepairEnd) ~= nil then
				Effects.burst(bodyPart.Position, REPAIR_COLOR, 10, 10, 0.4)
			elseif shownOnce and not wasBroken then
				Sounds.play("RepairDone", bodyPart.Position)
			end
			showHp()
		end
		showHp()
		table.insert(connections, instance:GetAttributeChangedSignal(ATTR.Hp):Connect(showHp))
		table.insert(connections, instance:GetAttributeChangedSignal(ATTR.MaxHp):Connect(showHp))
		table.insert(connections, instance:GetAttributeChangedSignal(ATTR.Broken):Connect(showHp))
		table.insert(connections, instance:GetAttributeChangedSignal(ATTR.RepairEnd):Connect(showRepair))
	end

	-- Wheel: turns all the time, but not while Dazed or Broken or far from the camera.
	if stats.shot == "Wheel" and defenseModel then
		local wheelModel = defenseModel
		local spin: ((angle: number) -> ())? = nil
		local angle = 0
		-- Its parts can arrive or change after the spinner was made.
		local function respin()
			spin = nil
		end
		table.insert(connections, wheelModel.ChildAdded:Connect(respin))
		table.insert(connections, wheelModel.ChildRemoved:Connect(respin))
		table.insert(
			connections,
			RunService.RenderStepped:Connect(function(delta)
				local dazed = instance:GetAttribute(ATTR.DazedUntil)
				if
					instance:GetAttribute(ATTR.Broken) == true
					or (typeof(dazed) == "number" and MatchClock.now() < dazed)
				then
					return
				end
				local camera = workspace.CurrentCamera
				if not camera or (camera.CFrame.Position - bodyPart.Position).Magnitude > WHEEL_DRAW_DISTANCE then
					return
				end
				spin = spin or DefenseModel.spinner(wheelModel)
				if spin then
					angle = (angle + WHEEL_SPIN * delta) % (2 * math.pi)
					spin(angle)
				end
			end)
		)
	end

	-- Decoy Dummy: its thread looks, once it stands built.
	local stopDecoy: (() -> ())? = nil
	local decoyWait: thread? = nil
	if stats.decoy and defenseModel then
		local decoyModel = defenseModel
		local wait = if typeof(buildEnd) == "number" then buildEnd - MatchClock.now() else 0
		decoyWait = task.delay(math.max(wait, 0), function()
			decoyWait = nil
			stopDecoy = DecoyLook.attach(instance, decoyModel, bodyPart)
		end)
	end

	-- Idle life on the still ones (TrapIdle).
	local stopIdle = if defenseModel
		then TrapIdle.attach(instance, defenseModel, bodyPart, instance:GetAttribute(ATTR.Defense) :: string)
		else nil

	table.insert(connections, instance:GetAttributeChangedSignal(ATTR.FiredAt):Connect(fire))
	table.insert(connections, instance:GetAttributeChangedSignal(ATTR.BoltAt):Connect(strike))
	table.insert(connections, instance:GetAttributeChangedSignal(ATTR.Tier):Connect(showTier))
	table.insert(connections, instance:GetAttributeChangedSignal(ATTR.DazedUntil):Connect(showDaze))
	table.insert(connections, instance:GetAttributeChangedSignal(ATTR.Jam):Connect(showJam))

	-- Off while the mount it stands on is broken (Unmounted): dimmed like a Dazed one, without the stars.
	local unmountedDim = Instance.new("Highlight")
	unmountedDim.FillColor = Color3.new(0, 0, 0)
	unmountedDim.FillTransparency = DAZE_DIM
	unmountedDim.OutlineTransparency = 1
	unmountedDim.Adornee = instance
	local function showUnmounted()
		unmountedDim.Parent = if instance:GetAttribute(ATTR.Unmounted) == true then instance else nil
	end
	showUnmounted()
	table.insert(connections, instance:GetAttributeChangedSignal(ATTR.Unmounted):Connect(showUnmounted))

	return function()
		unmountedDim:Destroy()
		if stopIdle then
			stopIdle()
		end
		if stopBuilding then
			stopBuilding()
		end
		for _, connection in connections do
			connection:Disconnect()
		end
		if flickers then
			task.cancel(flickers)
		end
		if decoyWait then
			task.cancel(decoyWait)
		end
		if stopDecoy then
			stopDecoy()
		end
		endDaze()
		areaBroken:Disconnect()
		for _, ring in area do
			ring:Destroy()
		end
		jamAttachment:Destroy()
		pips:Destroy()
		if hpBar then
			hpBar:Destroy()
		end
		if smoke then
			smoke:Destroy()
		end
	end
end

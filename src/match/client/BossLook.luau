--!strict
-- How a boss shows its attacks (Config.BOSS_ATTACKS, BossService). While it winds one up, its name pops over the
-- boss with a warning sound and its telegraph lies on the floor in the attack's color, filling in toward the
-- strike: a ring where a Slam or War Roar reaches or a boulder will land, a lane where a log will roll, an arrow
-- down the boss's own route where a Boar Charge will run, a ring under each Mortar Barrage shell. The
-- strike plays out: a Slam's dust and shockwave, a log rolling down its lane, a boulder (held overhead while it
-- winds up) arcing to its ring, a Roar's ring and a Summon's burst. Logs and boulders in flight finish even if
-- the boss is gone. Reads the boss's attributes (EnemyRules.ATTR); local to this client, built by the Enemy
-- component.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BossRules = require(ReplicatedStorage.Shared.BossRules)
local Config = require(ReplicatedStorage.Shared.Config)
local Effects = require(ReplicatedStorage.Shared.Effects)
local EnemyRules = require(ReplicatedStorage.Shared.EnemyRules)
local MatchClock = require(ReplicatedStorage.Shared.MatchClock)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local Types = require(ReplicatedStorage.Shared.Types)

local ATTR = EnemyRules.ATTR

-- Telegraph heights over the floor: above surface tiles (0.03), aura (0.18) and Rally (0.26) rings and trap
-- flares (0.3), the fill over the base, so no two share a plane.
local BASE_LIFT = 0.36
local FILL_LIFT = 0.42
local FLAT = 0.04
local BASE_FADE = 0.75
local FILL_FADE = 0.45
-- Strikes older than this when first seen (a late join, a far boss) don't play.
local STRIKE_LATE = 0.5
local SHOCK_TIME = 0.45
local DUST = Color3.fromRGB(225, 218, 200)
local BARK = Color3.fromRGB(110, 75, 45)
local STONE = Color3.fromRGB(130, 125, 120)
local LOG_DIAMETER = 2.6
local BOULDER_SIZE = 3
-- A boulder's arc peaks this high over the line from the throw to its ring; a mortar shell's higher.
local BOULDER_PEAK = 12
local SHELL_PEAK = 22
local SHELL_SIZE = 1.6
local SHELL_COLOR = Color3.fromRGB(45, 45, 50)
local SMOKE = Color3.fromRGB(150, 145, 140)
-- The most rings a Mortar Barrage shows (EnemyRules.bossTargetAttr).
local MAX_SHELLS = 6
-- A charge arrow's pieces follow the route this many studs at a time; every other one sits CHARGE_STAGGER higher,
-- so where two meet on a bend they never share a plane.
local CHARGE_STEP = 3
local CHARGE_STAGGER = 0.02
local MAX_CHARGE_PIECES = 24
local ARROW_HEAD = 4

export type Look = {
	parent: Instance,
	-- Ring telegraph (base and growing fill) and lane telegraph (base and fill growing along it).
	ring: Part,
	ringFill: Part,
	lane: Part,
	laneFill: Part,
	-- The boulder held overhead while a Boulder Toss winds up.
	held: Part,
	-- A Boar Charge's arrow pieces along the route, its head, and the route distance it starts at (fixed when the
	-- wind-up starts).
	pieces: { Part },
	heads: { Part },
	-- A Mortar Barrage's rings and their fills, one pair per shell.
	shellRings: { { ring: Part, fill: Part } },
	chargeAt: number,
	-- The DrawAt and ShotAt last seen.
	drawSeen: unknown,
	shotSeen: unknown,
}

local BossLook = {}

-- Logs and boulders in flight: each steps every frame until it returns true (done).
local flights: { (time: number) -> boolean } = {}
RunService.RenderStepped:Connect(function()
	local time = MatchClock.now()
	for i = #flights, 1, -1 do
		if flights[i](time) then
			table.remove(flights, i)
		end
	end
end)

local function newPart(name: string, shape: Enum.PartType, size: Vector3, color: Color3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = shape
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.Neon
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = parent
	return part
end

-- A flat disc of `radius` on the floor at `ground`, `lift` up (Cylinders stand along their X axis).
local function disc(part: Part, ground: Vector3, radius: number, lift: number)
	part.Size = Vector3.new(FLAT, radius * 2, radius * 2)
	part.CFrame = CFrame.new(ground + Vector3.new(0, lift, 0)) * CFrame.Angles(0, 0, math.pi / 2)
end

-- A flat strip `width` wide on the floor from `from` `length` studs toward `to`, `lift` up.
local function strip(part: Part, from: Vector3, to: Vector3, width: number, length: number, lift: number)
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	if flat.Magnitude < 1e-3 or length <= 0 then
		part.Transparency = 1
		return
	end
	local direction = flat.Unit
	local center = from + direction * length / 2 + Vector3.new(0, lift, 0)
	part.Size = Vector3.new(width, FLAT, length)
	part.CFrame = CFrame.lookAt(center, center + direction)
end

-- A ring on the floor that grows out to `radius` and fades over SHOCK_TIME.
local function shockwave(ground: Vector3, radius: number, color: Color3)
	local folder = workspace:FindFirstChild("EnemyVisuals") or workspace
	local part = newPart("Shockwave", Enum.PartType.Cylinder, Vector3.one, color, folder)
	local start = MatchClock.now()
	table.insert(flights, function(time)
		local t = math.clamp((time - start) / SHOCK_TIME, 0, 1)
		disc(part, ground, math.max(radius * (1 - (1 - t) ^ 2), 0.5), FILL_LIFT + 0.04)
		part.Transparency = 0.3 + 0.7 * t
		if t >= 1 then
			part:Destroy()
			return true
		end
		return false
	end)
end

-- A log rolling from `from` to `to` (ground points) at `stats.speed`, from server time `at`.
local function rollLog(from: Vector3, to: Vector3, at: number, stats: Types.BossAttackStats)
	local folder = workspace:FindFirstChild("EnemyVisuals") or workspace
	local width = stats.width or 4
	local log = newPart("Log", Enum.PartType.Cylinder, Vector3.new(width, LOG_DIAMETER, LOG_DIAMETER), BARK, folder)
	log.Material = Enum.Material.Wood
	log.Transparency = 0
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local length = flat.Magnitude
	local direction = if length > 1e-3 then flat.Unit else Vector3.zAxis
	local speed = stats.speed or 1
	Sounds.play("LogRoll", from)
	table.insert(flights, function(time)
		local along = math.clamp((time - at) * speed, 0, length)
		local point = from + direction * along + Vector3.new(0, LOG_DIAMETER / 2, 0)
		-- Lies across the lane (a Cylinder's X axis, sideways once it faces down the lane) and turns as it rolls.
		local roll = along / (LOG_DIAMETER / 2)
		log.CFrame = CFrame.lookAt(point, point + direction) * CFrame.Angles(-roll, 0, 0)
		if along >= length then
			Effects.burst(point, BARK, 20, 30, 0.8)
			log:Destroy()
			return true
		end
		return false
	end)
end

-- A boulder thrown from `from` at server time `at`, landing on `target` `stats.flight` seconds later.
-- A boulder (or a mortar shell: `size`, `color`, `peak`) thrown from `from` at server time `at`, landing on
-- `target` `stats.flight` seconds later.
local function throwBoulder(
	from: Vector3,
	target: Vector3,
	at: number,
	stats: Types.BossAttackStats,
	size: number,
	color: Color3,
	peak: number
)
	local folder = workspace:FindFirstChild("EnemyVisuals") or workspace
	local rock = newPart("Boulder", Enum.PartType.Ball, Vector3.one * size, color, folder)
	rock.Material = Enum.Material.Slate
	rock.Transparency = 0
	local flight = math.max(stats.flight or 1, 0.05)
	local landing = target + Vector3.new(0, size / 2, 0)
	table.insert(flights, function(time)
		local t = math.clamp((time - at) / flight, 0, 1)
		rock.CFrame = CFrame.new(from:Lerp(landing, t) + Vector3.new(0, BossRules.arc(t, peak), 0))
			* CFrame.Angles(t * 6, t * 4, 0)
		if t >= 1 then
			Effects.burst(target, STONE, 30, 40, 1)
			Effects.burst(target, DUST, 20, 25, 1.2)
			shockwave(target, stats.radius or 3, stats.color)
			Sounds.play("BoulderLand", target)
			rock:Destroy()
			return true
		end
		return false
	end)
end

-- Builds a boss's telegraph parts in `parent`, its model (hidden until it winds up; they go with the model). `drawAt`/`shotAt` = its
-- DrawAt and ShotAt when built, so attacks from before it was seen don't replay.
function BossLook.new(parent: Instance, drawAt: unknown, shotAt: unknown): Look
	return {
		parent = parent,
		ring = newPart("BossRing", Enum.PartType.Cylinder, Vector3.one, Color3.new(1, 0, 0), parent),
		ringFill = newPart("BossRingFill", Enum.PartType.Cylinder, Vector3.one, Color3.new(1, 0, 0), parent),
		lane = newPart("BossLane", Enum.PartType.Block, Vector3.one, Color3.new(1, 0, 0), parent),
		laneFill = newPart("BossLaneFill", Enum.PartType.Block, Vector3.one, Color3.new(1, 0, 0), parent),
		held = (function()
			local rock = newPart("HeldBoulder", Enum.PartType.Ball, Vector3.one * BOULDER_SIZE, STONE, parent)
			rock.Material = Enum.Material.Slate
			return rock
		end)(),
		pieces = (function()
			local list = {}
			for i = 1, MAX_CHARGE_PIECES do
				list[i] = newPart("ChargeArrow", Enum.PartType.Block, Vector3.one, Color3.new(1, 0, 0), parent)
			end
			return list
		end)(),
		heads = {
			newPart("ChargeHead", Enum.PartType.Wedge, Vector3.one, Color3.new(1, 0, 0), parent),
			newPart("ChargeHead", Enum.PartType.Wedge, Vector3.one, Color3.new(1, 0, 0), parent),
		},
		chargeAt = 0,
		shellRings = (function()
			local list = {}
			for i = 1, MAX_SHELLS do
				list[i] = {
					ring = newPart("ShellRing", Enum.PartType.Cylinder, Vector3.one, Color3.new(1, 0, 0), parent),
					fill = newPart("ShellRingFill", Enum.PartType.Cylinder, Vector3.one, Color3.new(1, 0, 0), parent),
				}
			end
			return list
		end)(),
		drawSeen = drawAt,
		shotSeen = shotAt,
	}
end

-- Lays a Boar Charge's arrow down `path` from `distance`, `length` studs on and `width` wide, filled in up to
-- `progress` of the way; false hides it.
local function chargeArrow(
	look: Look,
	show: boolean,
	path: Types.EnemyPath,
	distance: number,
	length: number,
	width: number,
	progress: number,
	color: Color3
)
	local finish = math.min(distance + length, path.length)
	local count = if show then math.min(math.ceil((finish - distance) / CHARGE_STEP), MAX_CHARGE_PIECES) else 0
	for i, piece in look.pieces do
		if i > count then
			piece.Transparency = 1
			continue
		end
		local a = EnemyRules.sample(path, distance + (i - 1) * CHARGE_STEP)
		local b = EnemyRules.sample(path, math.min(distance + i * CHARGE_STEP, finish))
		local lift = BASE_LIFT + (i % 2) * CHARGE_STAGGER
		strip(piece, a, b, width, Vector3.new(b.X - a.X, 0, b.Z - a.Z).Magnitude, lift)
		piece.Color = color
		piece.Transparency = if (i - 0.5) / count <= progress then FILL_FADE else BASE_FADE
	end
	if count == 0 then
		for _, head in look.heads do
			head.Transparency = 1
		end
		return
	end
	-- The head points on along the last piece, past the end.
	local tip = EnemyRules.sample(path, finish)
	local before = EnemyRules.sample(path, math.max(finish - 1, distance))
	local flat = Vector3.new(tip.X - before.X, 0, tip.Z - before.Z)
	local direction = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.zAxis
	local center = tip + direction * ARROW_HEAD / 2 + Vector3.new(0, FILL_LIFT, 0)
	local half = width * 0.8
	-- Two Wedges laid on their sides, mirrored: each one's thin edge (local -Y) on the middle line and its point
	-- (-Z) ahead, so together they make the arrow's head.
	for i, side in { 1, -1 } do
		local head = look.heads[i]
		local frame = CFrame.lookAt(center, center + direction)
		head.Size = Vector3.new(FLAT, half, ARROW_HEAD)
		head.CFrame = frame * CFrame.new(-side * half / 2, 0, 0) * CFrame.Angles(0, 0, side * math.pi / 2)
		head.Color = color
		head.Transparency = if progress >= 1 then FILL_FADE else BASE_FADE
	end
end

-- Shows the boss's telegraph from its `attributes` at server time `time`; `center` = its body's center, `radius`
-- its body radius, `path` the lane it walks and `distance` how far along it is.
function BossLook.step(
	look: Look,
	attributes: { [string]: unknown },
	time: number,
	center: Vector3,
	radius: number,
	path: Types.EnemyPath,
	distance: number
)
	local attackId, drawAt, shotAt = attributes[ATTR.BossAttack], attributes[ATTR.DrawAt], attributes[ATTR.ShotAt]
	local from, target = attributes[ATTR.BossFrom], attributes[ATTR.BossTarget]
	local stats = if typeof(attackId) == "string"
		then (Config.BOSS_ATTACKS :: any)[attackId] :: Types.BossAttackStats?
		else nil
	local winding = stats ~= nil
		and typeof(drawAt) == "number"
		and not (typeof(shotAt) == "number" and shotAt >= drawAt)
		and typeof(from) == "Vector3"
		and typeof(target) == "Vector3"
	local head = center + Vector3.new(0, radius * 1.6, 0)

	-- A new wind-up: its name over the boss and a warning.
	if drawAt ~= look.drawSeen then
		look.drawSeen = drawAt
		look.chargeAt = distance
		if winding and stats and time - (drawAt :: number) < STRIKE_LATE then
			Effects.popText(head + Vector3.new(0, 1, 0), `{string.upper(stats.displayName)}!`, stats.color, true)
			Sounds.play("BossWarn", center)
		end
	end
	-- A strike.
	if shotAt ~= look.shotSeen then
		look.shotSeen = shotAt
		if
			stats
			and typeof(shotAt) == "number"
			and time - shotAt < STRIKE_LATE
			and typeof(from) == "Vector3"
			and typeof(target) == "Vector3"
		then
			if attackId == "Slam" then
				Effects.burst(from, DUST, 50, 45, 1.6)
				shockwave(from, stats.radius or 0, stats.color)
				Sounds.play("BossSlam", from)
			elseif attackId == "LogRoll" then
				rollLog(from, target, shotAt, stats)
			elseif attackId == "Boulder" then
				throwBoulder(head, target, shotAt, stats, BOULDER_SIZE, STONE, BOULDER_PEAK)
				Sounds.play("BossThrow", head)
			elseif attackId == "Mortar" then
				local mouth = center + Vector3.new(0, radius * 1.1, 0)
				for i = 1, MAX_SHELLS do
					local point = attributes[EnemyRules.bossTargetAttr(i)]
					if typeof(point) == "Vector3" then
						throwBoulder(mouth, point, shotAt, stats, SHELL_SIZE, SHELL_COLOR, SHELL_PEAK)
					end
				end
				Effects.burst(mouth, SMOKE, 30, 20, 1.5)
				Sounds.play("MortarFire", mouth)
			elseif attackId == "Roar" then
				shockwave(from, stats.radius or 0, stats.color)
				Effects.popText(head + Vector3.new(0, 2, 0), "ROAR!", stats.color, true)
				Sounds.play("BossRoar", center)
			elseif attackId == "Summon" then
				Effects.burst(center, stats.color, 40, 40, 1)
				Sounds.play("BossRoar", center)
			elseif attackId == "Charge" then
				Effects.burst(from, DUST, 40, 35, 1.4)
				Sounds.play("BoarCharge", center)
			end
		end
	end

	local progress = if winding and stats then math.clamp((time - (drawAt :: number)) / stats.windUp, 0, 1) else 0
	local pulse = 0.08 * math.sin(time * 18)
	local showRing, showLane, showCharge = false, false, false
	if winding and stats then
		local color = stats.color
		look.ring.Color, look.ringFill.Color, look.lane.Color, look.laneFill.Color = color, color, color, color
		if attackId == "LogRoll" then
			local start, finish = from :: Vector3, target :: Vector3
			local length = Vector3.new(finish.X - start.X, 0, finish.Z - start.Z).Magnitude
			local width = stats.width or 4
			strip(look.lane, start, finish, width, length, BASE_LIFT)
			strip(look.laneFill, start, finish, width * 0.9, length * progress, FILL_LIFT)
			showLane = true
		elseif attackId == "Charge" then
			showCharge = true
		elseif attackId ~= "Summon" and attackId ~= "Mortar" then
			local at = if attackId == "Boulder" then target :: Vector3 else from :: Vector3
			local reach = stats.radius or 0
			disc(look.ring, at, reach, BASE_LIFT)
			disc(look.ringFill, at, math.max(reach * progress, 0.1), FILL_LIFT)
			showRing = true
		end
	end
	-- A boulder's ring stays until it lands.
	if
		not winding
		and attackId == "Boulder"
		and stats
		and typeof(shotAt) == "number"
		and typeof(target) == "Vector3"
	then
		if time < shotAt + (stats.flight or 0) then
			look.ring.Color, look.ringFill.Color = stats.color, stats.color
			disc(look.ring, target, stats.radius or 0, BASE_LIFT)
			disc(look.ringFill, target, stats.radius or 0, FILL_LIFT)
			showRing = true
			progress = 1
		end
	end
	chargeArrow(
		look,
		showCharge,
		path,
		look.chargeAt,
		if stats then stats.range or 0 else 0,
		radius * 2 + (if stats then stats.width or 0 else 0) * 2,
		progress,
		if stats then stats.color else Color3.new(1, 0, 0)
	)
	-- Mortar rings: filling in while it loads, full until the shells land.
	local shelling = stats ~= nil
		and attackId == "Mortar"
		and (winding or (typeof(shotAt) == "number" and time < shotAt + (stats.flight or 0)))
	for i, pair in look.shellRings do
		local point = attributes[EnemyRules.bossTargetAttr(i)]
		if shelling and stats and typeof(point) == "Vector3" then
			local reach = stats.radius or 0
			pair.ring.Color, pair.fill.Color = stats.color, stats.color
			disc(pair.ring, point, reach, BASE_LIFT)
			disc(pair.fill, point, math.max(reach * (if winding then progress else 1), 0.1), FILL_LIFT)
			pair.ring.Transparency = BASE_FADE
			pair.fill.Transparency = FILL_FADE + pulse
		else
			pair.ring.Transparency = 1
			pair.fill.Transparency = 1
		end
	end
	look.ring.Transparency = if showRing then BASE_FADE else 1
	look.ringFill.Transparency = if showRing then FILL_FADE + pulse else 1
	look.lane.Transparency = if showLane then BASE_FADE else 1
	look.laneFill.Transparency = if showLane and progress > 0 then FILL_FADE + pulse else 1
	-- The boulder held up overhead while it winds up.
	local holding = winding and attackId == "Boulder"
	look.held.Transparency = if holding then 0 else 1
	if holding then
		look.held.CFrame = CFrame.new(head + Vector3.new(0, BOULDER_SIZE / 2, 0))
	end
end

return BossLook

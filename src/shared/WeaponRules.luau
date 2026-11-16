--!strict
-- Pure weapon rules plus the attribute names WeaponService sets for clients. Testable through MCP.
-- The server finds every hit itself from the player's aim direction; clients never report hits.
local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

local WeaponRules = {}

-- Player: Weapon (Types.WeaponId), set by the server in both places.
-- Match only: AttackAt (number) = server time of the last accepted attack, for other players' animations.
-- AimPitch (number) = degrees up (negative down) of the last attack, for other players' arms.
-- AttackStep (number) = the last attack's place in its chain (1, 2, 3...; `chainStep`), for their animations.
-- Aim (Vector3) = the last attack's unit aim, for drawing their thrown weapons.
-- MomentumUntil (number) = server time Finisher's Momentum ends, so the client attacks as fast as the server allows.
-- Streak (number) = strikes in a row that hit, for a weapon with a `streak` (Greatsword); unset without one.
-- MeleeShield, MeleeShieldMax (numbers) = the melee shield left and its full size, unset without one (PlayerService).
-- The attribute on a hittable body's visual model (EnemyVisuals: enemies, training dummies) holding its radius, for aiming.
WeaponRules.RADIUS_ATTR = "Radius"
-- AnyWay (true; server-set, the tutorial's hook: TutorialHook) = attacks turn to the nearest enemy in reach
-- whichever way it is (`nearest`), not held to the facing.
WeaponRules.ATTR = table.freeze({
	AnyWay = "AimAnyWay",
	Aim = "Aim",
	Weapon = "Weapon",
	AttackAt = "AttackAt",
	AimPitch = "AimPitch",
	AttackStep = "AttackStep",
	MomentumUntil = "MomentumUntil",
	Streak = "WeaponStreak",
	Shield = "MeleeShield",
	ShieldMax = "MeleeShieldMax",
})

-- Height above the root part that attacks start from (about the shoulders).
WeaponRules.AIM_HEIGHT = 1.5

-- Every weapon id, in picker order.
local ids: { Types.WeaponId } = {}
for id in Config.WEAPONS do
	table.insert(ids, id)
end
table.sort(ids, function(a, b)
	return Config.WEAPONS[a].order < Config.WEAPONS[b].order
end)
WeaponRules.IDS = table.freeze(ids)
assert(Config.WEAPONS[Config.DEFAULT_WEAPON], "Config.DEFAULT_WEAPON is not a weapon")
for id, stats in Config.WEAPONS do
	assert(Config.WEAPON_FRAMEWORKS[stats.framework], `{id}: unknown framework {stats.framework}`)
	local function check(strikes: { Types.WeaponStrike }, interval: number)
		assert(#strikes > 0, `{id}: no strikes`)
		for i, strike in strikes do
			local before = if i > 1 then strikes[i - 1].at else 0
			assert(strike.at >= before and strike.at <= interval, `{id}: strikes out of order or past the interval`)
			assert(strike.status == nil or Config.STATUSES[strike.status], `{id}: unknown status`)
		end
	end
	check(stats.strikes, stats.interval)
	local chain: { Types.WeaponChainStep } = stats.chain or {}
	for _, link in chain do
		check(link.strikes or stats.strikes, link.interval or stats.interval)
	end
	assert(stats.strikeSound == nil or Config.SOUNDS[stats.strikeSound], `{id}: unknown strikeSound`)
	assert(stats.startSound == nil or Config.SOUNDS[stats.startSound], `{id}: unknown startSound`)
	assert(Config.SOUNDS[stats.hitSound], `{id}: unknown hitSound`)
	assert(
		stats.thrust == nil or Config.WEAPON_FRAMEWORKS[stats.framework].hit == "Arc",
		`{id}: only an Arc weapon thrusts`
	)
	assert(
		not stats.single or Config.WEAPON_FRAMEWORKS[stats.framework].hit == "Arc",
		`{id}: only an Arc weapon hits a single target`
	)
	assert((stats.strikeLag or 0) < stats.strikes[1].at or not stats.strikeLag, `{id}: strikeLag past its strike`)
	assert(
		(stats.pierce == nil and stats.tracerWidth == nil) or Config.WEAPON_FRAMEWORKS[stats.framework].hit == "Ray",
		`{id}: only a Ray weapon has a pierce or tracerWidth`
	)
	assert(stats.pullStop == nil or stats.knockback < 0, `{id}: pullStop is for a weapon that pulls`)
	for _, link in chain do
		assert(
			link.pullStop == nil or (link.knockback or stats.knockback) < 0,
			`{id}: pullStop is for a chain step that pulls`
		)
	end
	local streak = stats.streak
	assert(
		streak == nil or (streak.per > 0 and streak.max >= 1 and streak.lapse > 0),
		`{id}: a streak needs a per, a max and a lapse`
	)
	local fan = stats.fan
	assert(
		fan == nil or (Config.WEAPON_FRAMEWORKS[stats.framework].hit == "Arrow" and fan.count >= 2 and fan.spread > 0),
		`{id}: only an Arrow weapon fans, with 2+ arrows over a spread`
	)
	if Config.WEAPON_FRAMEWORKS[stats.framework].hit == "Thrown" then
		assert(#stats.strikes == 1 and stats.chain == nil, `{id}: a Thrown weapon throws once per attack`)
		assert(
			stats.bomb or (stats.bounces and stats.bounceReach),
			`{id}: a Thrown weapon needs a bomb, or bounces and a bounceReach`
		)
	else
		assert(stats.bomb == nil, `{id}: only a Thrown weapon lobs bombs`)
	end
	local hit = Config.WEAPON_FRAMEWORKS[stats.framework].hit
	if hit == "Missile" or hit == "Arrow" or hit == "Thrown" then
		local speed = if stats.bomb then 1 else stats.speed
		assert(speed and speed > 0, `{id}: a {hit} weapon needs a speed`)
	end
	assert(
		(stats.turnRate == nil and stats.boltSize == nil) or hit == "Missile",
		`{id}: only a Missile weapon has a turnRate or boltSize`
	)
	assert(stats.burst == nil or hit == "Missile", `{id}: only a Missile weapon bursts`)
	assert(not stats.beam or hit == "Missile", `{id}: only a Missile weapon is a beam`)
end

-- The framework a weapon form is built on.
function WeaponRules.framework(stats: Types.WeaponStats): Types.FrameworkStats
	return Config.WEAPON_FRAMEWORKS[stats.framework]
end

-- Whether a weapon is melee (its framework hits in an arc): melee forms carry the shield (Config.MELEE_SHIELD).
function WeaponRules.isMelee(weapon: Types.WeaponId?): boolean
	local stats = if weapon then Config.WEAPONS[weapon] else nil
	return stats ~= nil and WeaponRules.framework(stats).hit == "Arc"
end

-- Splits `amount` of damage between a melee shield and HP: the shield left and the damage that reaches HP.
function WeaponRules.absorb(shield: number, amount: number): (number, number)
	local soaked = math.clamp(amount, 0, math.max(shield, 0))
	return shield - soaked, amount - soaked
end

-- A melee shield after `dt` seconds, `quiet` seconds since it was last hit or since a melee weapon came out
-- (Config.MELEE_SHIELD): it refills from empty in `refill` seconds once `quiet` reaches `delay`.
function WeaponRules.shieldStep(shield: number, dt: number, quiet: number): number
	local stats = Config.MELEE_SHIELD
	if quiet < stats.delay then
		return shield
	end
	return math.min(stats.max, shield + stats.max / stats.refill * dt)
end

-- What a form holds and how its arms move: its own, or its framework's.
function WeaponRules.modelOf(stats: Types.WeaponStats): Types.WeaponModel
	return stats.model or WeaponRules.framework(stats).model
end

function WeaponRules.motionOf(stats: Types.WeaponStats): Types.WeaponMotion
	return stats.motion or WeaponRules.framework(stats).motion
end

-- True when the weapon shoots, casts or throws along the aim (and gets the aim camera).
function WeaponRules.aims(stats: Types.WeaponStats): boolean
	return WeaponRules.framework(stats).hit ~= "Arc"
end

-- Whether to start an attack at `now` (any clock): the next is ready at `readyAt` and the button is held, or
-- was tapped at `tappedAt` no more than Config.ATTACK_BUFFER before. Release stops new attacks; one under
-- way still finishes its strikes.
function WeaponRules.wantsAttack(held: boolean, tappedAt: number?, now: number, readyAt: number): boolean
	if now < readyAt then
		return false
	end
	return held or (tappedAt ~= nil and readyAt - tappedAt <= Config.ATTACK_BUFFER)
end

-- The chain step of an attack `since` seconds after the one at `step` (nil = none yet): the next one, or 1
-- when the chain lapsed (Config.CHAIN_RESET past the weapon's `interval`).
function WeaponRules.chainStep(step: number?, since: number, interval: number): number
	return if step and since <= interval + Config.CHAIN_RESET then step + 1 else 1
end

-- The timing, reach and force of an attack at chain `step` (1 when not chaining).
function WeaponRules.link(stats: Types.WeaponStats, step: number): Types.WeaponLink
	local chain = stats.chain
	local link: Types.WeaponChainStep = if chain then chain[(step - 1) % #chain + 1] else {}
	return {
		interval = link.interval or stats.interval,
		strikes = link.strikes or stats.strikes,
		damage = link.damage or stats.damage,
		range = link.range or stats.range,
		arc = link.arc or stats.arc,
		knockback = link.knockback or stats.knockback,
		lift = link.lift or stats.lift,
		element = link.element or stats.element,
		pullStop = link.pullStop or stats.pullStop,
	}
end

-- The damage multiplier for a strike after `streak` strikes in a row that hit (Momentum: `stats.streak`).
function WeaponRules.streakBoost(stats: Types.WeaponStats, streak: number): number
	local rules = stats.streak
	return if rules then 1 + rules.per * math.min(streak, rules.max) else 1
end

-- `value` as a weapon id, or nil if it is not one.
function WeaponRules.toWeapon(value: unknown): Types.WeaponId?
	return if typeof(value) == "string" and Config.WEAPONS[value] ~= nil then value else nil
end

-- The weapon a party member picked in the lobby, or the default.
function WeaponRules.pick(weapons: { [string]: Types.WeaponId }?, userId: number): Types.WeaponId
	return WeaponRules.toWeapon(if weapons then weapons[tostring(userId)] else nil) or Config.DEFAULT_WEAPON
end

function WeaponRules.aimOrigin(rootPosition: Vector3): Vector3
	return rootPosition + Vector3.new(0, WeaponRules.AIM_HEIGHT, 0)
end

-- The unit aim for an attack by a character facing `facing`, at a point `toTarget` away: pitched toward it
-- (at most Config.AIM_MAX_PITCH), turned toward it at most `maxYaw` degrees (default Config.AIM_MAX_YAW) from the facing.
function WeaponRules.forwardAim(facing: Vector3, toTarget: Vector3, maxYaw: number?): Vector3
	local front = Vector3.new(facing.X, 0, facing.Z)
	front = if front.Magnitude > 1e-3 then front.Unit else Vector3.zAxis
	local across = Vector3.new(toTarget.X, 0, toTarget.Z)
	local heading = front
	if across.Magnitude > 1e-3 then
		local yaw = math.atan2(front:Cross(across.Unit).Y, front:Dot(across.Unit))
		local limit = math.rad(maxYaw or Config.AIM_MAX_YAW)
		local turn = math.clamp(yaw, -limit, limit)
		heading = CFrame.fromAxisAngle(Vector3.yAxis, turn):VectorToWorldSpace(front)
	end
	local limit = math.rad(Config.AIM_MAX_PITCH)
	local pitch = math.clamp(math.atan2(toTarget.Y, across.Magnitude), -limit, limit)
	return heading * math.cos(pitch) + Vector3.yAxis * math.sin(pitch)
end

-- Of `targets` (body centers and radii), the index of the one nearest `origin` across the ground with some of its
-- body within `reach` studs, or nil. `aimed` (the one under the crosshair, as in WeaponRules.assist) wins when in reach.
function WeaponRules.nearest(
	origin: Vector3,
	targets: { { center: Vector3, radius: number } },
	reach: number,
	aimed: number?
): number?
	local best: number?, bestGap = nil, math.huge
	for index, target in targets do
		local gap = Vector3.new(target.center.X - origin.X, 0, target.center.Z - origin.Z).Magnitude - target.radius
		if gap <= reach and index == aimed then
			return index
		elseif gap <= reach and gap < bestGap then
			best, bestGap = index, gap
		end
	end
	return best
end

-- Degrees each side of the crosshair line aim assist reaches for an enemy `distance` studs away: widest up
-- close, narrowing linearly to far away (Config.AIM_ASSIST_*), wider when `touch`.
function WeaponRules.assistAngle(distance: number, touch: boolean): number
	local cone = if touch then Config.AIM_ASSIST_TOUCH else Config.AIM_ASSIST_MOUSE
	local span = Config.AIM_ASSIST_FAR - Config.AIM_ASSIST_NEAR
	local alpha = math.clamp((distance - Config.AIM_ASSIST_NEAR) / span, 0, 1)
	return cone.near + (cone.far - cone.near) * alpha
end

-- Aim assist: of `targets` (body centers and radii), the index of the one nearest the line from `origin` toward
-- `wanted` (what the crosshair is on) by angle, if one lies inside its WeaponRules.assistAngle cone, within
-- `reach` studs (plus its radius) and with some of its body at most Config.AIM_ASSIST_MAX_YAW from `facing`.
-- A body the line already touches, or touching the player's, counts as 0 degrees off. With `level` (melee), or
-- for a body within Config.AIM_ASSIST_NEAR studs across the ground, only the angle across the ground counts: up
-- close the drop from the shoulders to a short enemy is geometry, not aim. `aimed`, the index of the enemy under
-- the crosshair, wins whenever it is within reach and yaw (user 2026-11-16: a nearer enemy also on the line, or
-- touching the player, took the shot from the one aimed at); with none, or it out of reach, the nearest-line pick.
function WeaponRules.assist(
	origin: Vector3,
	facing: Vector3,
	wanted: Vector3,
	targets: { { center: Vector3, radius: number } },
	reach: number,
	touch: boolean,
	level: boolean,
	aimed: number?
): number?
	local line = wanted - origin
	local front = Vector3.new(facing.X, 0, facing.Z)
	if line.Magnitude < 1e-3 or front.Magnitude < 1e-3 then
		return nil
	end
	local flatLine = Vector3.new(line.X, 0, line.Z)
	flatLine = if flatLine.Magnitude > 1e-3 then flatLine else front
	local maxYaw = math.rad(Config.AIM_ASSIST_MAX_YAW)
	local function angleBetween(a: Vector3, b: Vector3): number
		return math.acos(math.clamp(a.Unit:Dot(b.Unit), -1, 1))
	end
	-- Half the angle a body of `radius` covers seen from `distance` away (all of it from inside).
	local function slackOf(radius: number, distance: number): number
		return if distance > radius then math.asin(radius / distance) else math.pi
	end
	local best: number?, bestScore, bestDistance = nil, math.huge, math.huge
	for i, target in targets do
		local full = target.center - origin
		local across = Vector3.new(full.X, 0, full.Z)
		local flat = level or across.Magnitude <= Config.AIM_ASSIST_NEAR
		local offset = if flat then across else full
		local distance = offset.Magnitude
		if distance > reach + target.radius then
			continue
		end
		-- The aim turns at most maxYaw, so some of the body must lie within it.
		local bearing = if across.Magnitude > 1e-3 then angleBetween(across, front) else 0
		if bearing - slackOf(target.radius, across.Magnitude) > maxYaw then
			continue
		end
		if i == aimed then
			return i
		end
		local angle = if distance > 1e-3 then angleBetween(offset, if flat then flatLine else line) else 0
		-- A body touching the player's is always on target.
		local touching = across.Magnitude <= target.radius + Config.PLAYER_BODY_RADIUS
		local off = if touching then 0 else math.max(0, angle - slackOf(target.radius, distance))
		local allowed = math.rad(WeaponRules.assistAngle(distance, touch))
		-- How far off as a share of its own cone; ties (several on the line) go to the nearest.
		local score = off / allowed
		if score <= 1 and (score < bestScore or (score == bestScore and distance < bestDistance)) then
			best, bestScore, bestDistance = i, score, distance
		end
	end
	return best
end

-- How far an attack's start is moved from the trusted shoulders `trusted` to `claimed`, where the client says it
-- attacked from: all the way when at most `maxGap` studs, else not at all.
function WeaponRules.originOffset(trusted: Vector3, claimed: Vector3, maxGap: number): Vector3
	local offset = claimed - trusted
	return if offset.Magnitude <= maxGap then offset else Vector3.zero
end

-- A later shot of a burst aimed `aim` from `origin`, following the enemy of `radius` at `center` it locked onto:
-- the unit direction to it, or nil once it is more than Config.AIM_TRACK_MAX degrees off the burst's aim and
-- not touching the player's body.
function WeaponRules.track(origin: Vector3, aim: Vector3, center: Vector3, radius: number): Vector3?
	local offset = center - origin
	if offset.Magnitude < 1e-3 then
		return nil
	end
	local across = Vector3.new(offset.X, 0, offset.Z).Magnitude
	local touching = across <= radius + Config.PLAYER_BODY_RADIUS
	local angle = math.acos(math.clamp(offset.Unit:Dot(aim), -1, 1))
	return if touching or angle <= math.rad(Config.AIM_TRACK_MAX) then offset.Unit else nil
end

-- Degrees a unit aim points up (negative down).
function WeaponRules.pitch(aim: Vector3): number
	return math.deg(math.asin(math.clamp(aim.Y, -1, 1)))
end

-- How far along a ray (unit `direction`) it first touches a sphere, or nil if it misses or the sphere is
-- behind. A ray starting inside the sphere hits at 0.
function WeaponRules.raySphere(origin: Vector3, direction: Vector3, center: Vector3, radius: number): number?
	local offset = center - origin
	local along = offset:Dot(direction)
	local closest = offset.Magnitude ^ 2 - along * along
	if closest > radius * radius then
		return nil
	end
	local entry = along - math.sqrt(radius * radius - closest)
	if entry < 0 then
		return if offset.Magnitude <= radius then 0 else nil
	end
	return entry
end

-- True when a body of `radius` at `point` is within `range` studs of `origin` and inside the `arc`
-- (degrees, centered on `aim`). Both ignore height.
function WeaponRules.inArc(
	origin: Vector3,
	aim: Vector3,
	point: Vector3,
	radius: number,
	range: number,
	arc: number
): boolean
	local offset = Vector3.new(point.X - origin.X, 0, point.Z - origin.Z)
	local distance = offset.Magnitude
	if distance > range + radius then
		return false
	end
	local flatAim = Vector3.new(aim.X, 0, aim.Z)
	if distance < 1e-3 or flatAim.Magnitude < 1e-3 then
		return true
	end
	-- A body touching the arc's edge counts, so widen the half angle by the body's angular size.
	local slack = math.asin(math.min(1, radius / distance))
	local angle = math.acos(math.clamp(offset.Unit:Dot(flatAim.Unit), -1, 1))
	return angle <= math.rad(arc) / 2 + slack
end

-- True when a body of `radius` at `point` touches the straight thrust from `origin` along `aim`, `range` studs long
-- and `width` studs to each side. Both ignore height.
function WeaponRules.inLine(
	origin: Vector3,
	aim: Vector3,
	point: Vector3,
	radius: number,
	range: number,
	width: number
): boolean
	local offset = Vector3.new(point.X - origin.X, 0, point.Z - origin.Z)
	local flatAim = Vector3.new(aim.X, 0, aim.Z)
	if flatAim.Magnitude < 1e-3 then
		return offset.Magnitude <= radius + width
	end
	local forward = flatAim.Unit
	local ahead = offset:Dot(forward)
	return ahead >= -radius and ahead <= range + radius and (offset - forward * ahead).Magnitude <= radius + width
end

-- The aim of each arrow a shot looses: `aim` alone, or `stats.fan`'s arrows spread evenly around it, turned about
-- the vertical so the pitch stays the same.
function WeaponRules.fanAims(stats: Types.WeaponStats, aim: Vector3): { Vector3 }
	local fan = stats.fan
	if not fan then
		return { aim }
	end
	local aims = {}
	for i = 1, fan.count do
		local yaw = math.rad(fan.spread) * ((i - 1) / (fan.count - 1) - 0.5)
		aims[i] = CFrame.Angles(0, yaw, 0):VectorToWorldSpace(aim)
	end
	return aims
end

-- A flying thrown weapon, as WeaponRules.newBoomerang starts it. `target` is the enemy key it is bouncing to.
export type Boomerang = {
	position: Vector3,
	aim: Vector3,
	travelled: number,
	time: number,
	home: boolean,
	target: unknown?,
	hits: number,
	hit: { [unknown]: true },
}
-- An enemy as boomerangStep sees it: any key the caller knows it by, its middle and radius.
export type BoomerangBody = { key: unknown, center: Vector3, radius: number }

function WeaponRules.newBoomerang(origin: Vector3, aim: Vector3): Boomerang
	return { position = origin, aim = aim, travelled = 0, time = 0, home = false, target = nil, hits = 0, hit = {} }
end

-- The nearest body `boomerang` hasn't hit within `reach` studs of `from` (gap between surfaces) that `clear`
-- says it can fly straight to, or nil.
local function nextBounce(
	boomerang: Boomerang,
	from: Vector3,
	reach: number,
	bodies: { BoomerangBody },
	clear: (from: Vector3, to: Vector3) -> boolean
): BoomerangBody?
	local best, bestGap = nil, reach
	for _, body in bodies do
		local gap = (body.center - from).Magnitude - body.radius
		if not boomerang.hit[body.key] and gap <= bestGap and clear(from, body.center) then
			best, bestGap = body, gap
		end
	end
	return best
end

-- On the way out, before its first hit: the body `boomerang` hasn't hit nearest its aim across the ground,
-- within Config.THROWN_SEEK_ANGLE degrees of it (some of the body counts) and the rest of `range`, that `clear`
-- says it can fly straight to, or nil. Forgiving aim: a throw curves onto a goblin it would just miss.
local function seek(
	boomerang: Boomerang,
	range: number,
	bodies: { BoomerangBody },
	clear: (from: Vector3, to: Vector3) -> boolean
): BoomerangBody?
	local from = boomerang.position
	local front = Vector3.new(boomerang.aim.X, 0, boomerang.aim.Z)
	if front.Magnitude < 1e-3 then
		return nil
	end
	local left = range - boomerang.travelled
	local maxAngle = math.rad(Config.THROWN_SEEK_ANGLE)
	local best, bestAngle, bestGap = nil, math.huge, math.huge
	for _, body in bodies do
		local offset = body.center - from
		local across = Vector3.new(offset.X, 0, offset.Z)
		local gap = offset.Magnitude - body.radius
		if boomerang.hit[body.key] or gap > left then
			continue
		end
		local angle = 0
		if across.Magnitude > body.radius then
			local off = math.acos(math.clamp(across.Unit:Dot(front.Unit), -1, 1))
			angle = math.max(0, off - math.asin(body.radius / across.Magnitude))
		end
		if
			angle <= maxAngle
			and (angle < bestAngle or (angle == bestAngle and gap < bestGap))
			and clear(from, body.center)
		then
			best, bestAngle, bestGap = body, angle, gap
		end
	end
	return best
end

-- Moves `boomerang` on by `dt` seconds and returns the bodies it hit this step and whether it was caught. Out
-- along its aim up to `range` studs (`wall` gives where a move first meets the arena, or nil), curving onto a
-- body near the aim (seek), it hits the first body within `width` of it, then bounces at `speed` onto the nearest unhit body in sight within `reach`
-- (`clear`), chasing it as it moves, up to `bounces` times; once out of range, blocked, out of bounces or of
-- targets it flies home to `home` (the thrower's shoulders now), through walls, hitting nothing.
function WeaponRules.boomerangStep(
	boomerang: Boomerang,
	dt: number,
	stats: { speed: number, range: number, width: number, bounces: number, reach: number },
	bodies: { BoomerangBody },
	home: Vector3,
	wall: (from: Vector3, move: Vector3) -> Vector3?,
	clear: (from: Vector3, to: Vector3) -> boolean
): ({ BoomerangBody }, boolean)
	boomerang.time += dt
	local before = boomerang.position
	if boomerang.home or boomerang.time >= Config.THROWN_MAX_TIME then
		boomerang.home = true
		local offset = home - before
		local move = stats.speed * Config.THROWN_HOME_SPEED * dt
		if offset.Magnitude <= math.max(move, Config.THROWN_CATCH) or boomerang.time >= 2 * Config.THROWN_MAX_TIME then
			boomerang.position = home
			return {}, true
		end
		boomerang.position = before + offset.Unit * move
		return {}, false
	end

	local heading = boomerang.aim
	if boomerang.target == nil and boomerang.hits == 0 then
		local sought = seek(boomerang, stats.range, bodies, clear)
		boomerang.target = sought and sought.key
	end
	if boomerang.target ~= nil then
		local chased: BoomerangBody? = nil
		for _, body in bodies do
			if body.key == boomerang.target then
				chased = body
			end
		end
		-- Gone (killed by someone else): the nearest other in reach, else home.
		chased = chased or nextBounce(boomerang, before, stats.reach, bodies, clear)
		if not chased then
			boomerang.home = true
			return {}, false
		end
		boomerang.target = chased.key
		local offset = chased.center - before
		if offset.Magnitude > 1e-3 then
			heading = offset.Unit
		end
	end
	local length = stats.speed * dt
	-- Turns home on the step that reaches `range` (positions are float32, so `travelled` may never quite get there).
	local spent = false
	if boomerang.target == nil and length >= stats.range - boomerang.travelled then
		length, spent = math.max(0, stats.range - boomerang.travelled), true
	end
	local move = heading * length
	local blocked = wall(before, move)
	local position = blocked or before + move
	boomerang.position = position
	boomerang.travelled += (position - before).Magnitude

	local hits = {}
	for _, body in bodies do
		if
			not boomerang.hit[body.key]
			and WeaponRules.segmentDistance(before, position, body.center) <= body.radius + stats.width
		then
			boomerang.hit[body.key] = true
			boomerang.hits += 1
			table.insert(hits, body)
			local bounce = if boomerang.hits <= stats.bounces
				then nextBounce(boomerang, body.center, stats.reach, bodies, clear)
				else nil
			boomerang.target = bounce and bounce.key
			boomerang.home = bounce == nil
			return hits, false
		end
	end
	if blocked or (boomerang.target == nil and spent) then
		boomerang.home = true
	end
	return hits, false
end

-- A missile's launch heading off `aim`: turned a random 25 to 60 degrees to either side and tipped 10 to 35
-- degrees up, from `random`, the first of MISSILE_LAUNCH_TRIES that `clear` accepts (no wall close ahead), else
-- the aim itself.
function WeaponRules.missileLaunch(aim: Vector3, random: Random, clear: (heading: Vector3) -> boolean): Vector3
	for _ = 1, Config.MISSILE_LAUNCH_TRIES do
		local side = if random:NextNumber() < 0.5 then -1 else 1
		local yaw = math.rad(random:NextNumber(25, 60)) * side
		local tip = math.rad(random:NextNumber(10, 35))
		local turned = CFrame.fromAxisAngle(Vector3.yAxis, yaw):VectorToWorldSpace(aim)
		local across = turned:Cross(Vector3.yAxis)
		local heading = if across.Magnitude < 1e-3
			then turned
			else CFrame.fromAxisAngle(across.Unit, tip):VectorToWorldSpace(turned).Unit
		if clear(heading) then
			return heading
		end
	end
	return aim
end

-- A missile's unit heading `t` seconds after launch along `launch`, with its target `toward` (a unit direction
-- from the missile): swinging from the launch onto it, quickest at first, fully on it from MISSILE_TURN_TIME.
function WeaponRules.missileHeading(launch: Vector3, toward: Vector3, t: number): Vector3
	local alpha = math.sin(math.pi / 2 * math.clamp(t / Config.MISSILE_TURN_TIME, 0, 1))
	local mixed = launch:Lerp(toward, alpha)
	return if mixed.Magnitude > 1e-3 then mixed.Unit else toward
end

-- Unit `heading` turned toward unit `toward` by at most `maxAngle` radians (a `stats.turnRate` missile).
function WeaponRules.missileTurn(heading: Vector3, toward: Vector3, maxAngle: number): Vector3
	local angle = math.acos(math.clamp(heading:Dot(toward), -1, 1))
	if angle <= maxAngle then
		return toward
	end
	local axis = heading:Cross(toward)
	return if axis.Magnitude < 1e-3
		then heading
		else CFrame.fromAxisAngle(axis.Unit, maxAngle):VectorToWorldSpace(heading).Unit
end

-- A missile's first heading off `aim`: straight along it with a `stats.turnRate`, else missileLaunch's wide one.
function WeaponRules.missileStart(
	stats: Types.WeaponStats,
	aim: Vector3,
	random: Random,
	clear: (heading: Vector3) -> boolean
): Vector3
	return if stats.turnRate then aim else WeaponRules.missileLaunch(aim, random, clear)
end

-- A missile's next heading after `dt` more seconds, `t` after launch along `launch` (see missileHeading, missileTurn).
function WeaponRules.missileSteer(
	stats: Types.WeaponStats,
	launch: Vector3,
	heading: Vector3,
	toward: Vector3,
	t: number,
	dt: number
): Vector3
	local rate = stats.turnRate
	return if rate
		then WeaponRules.missileTurn(heading, toward, math.rad(rate) * dt)
		else WeaponRules.missileHeading(launch, toward, t)
end

-- The damage multiplier of a hit by `stats` on an enemy, `has` telling which statuses it has: `debuffBonus.per`
-- more for each, up to `debuffBonus.cap` more.
function WeaponRules.debuffMultiplier(stats: Types.WeaponStats, has: (status: Types.StatusId) -> boolean): number
	local bonus = stats.debuffBonus
	if not bonus then
		return 1
	end
	local count = 0
	for status in Config.STATUSES do
		if has(status) then
			count += 1
		end
	end
	return 1 + math.min(count * bonus.per, bonus.cap)
end

-- The damage multiplier of a direct hit by `stats` on an enemy that already has `statusBonus.status` (Jinx Book's
-- runes on an Exposed enemy), else 1.
function WeaponRules.statusBonus(stats: Types.WeaponStats, has: (status: Types.StatusId) -> boolean): number
	local bonus = stats.statusBonus
	return if bonus and has(bonus.status) then bonus.multiplier else 1
end

-- The index of the one of `targets` (body centers and radii, all in sight) a missile cast from `origin` along
-- `aim` locks onto: the one least off the aim (counting its size), at most MISSILE_LOCK_CONE degrees off and
-- within `range` studs plus its radius; ties go to the nearest.
function WeaponRules.missileTarget(
	origin: Vector3,
	aim: Vector3,
	targets: { { center: Vector3, radius: number } },
	range: number
): number?
	local best: number?, bestOff, bestDistance = nil, math.huge, math.huge
	local cone = math.rad(Config.MISSILE_LOCK_CONE)
	for i, target in targets do
		local offset = target.center - origin
		local distance = offset.Magnitude
		if distance > range + target.radius then
			continue
		end
		local off = 0
		if distance > target.radius then
			local angle = math.acos(math.clamp(offset.Unit:Dot(aim), -1, 1))
			off = math.max(0, angle - math.asin(target.radius / distance))
		end
		if off <= cone and (off < bestOff or (off == bestOff and distance < bestDistance)) then
			best, bestOff, bestDistance = i, off, distance
		end
	end
	return best
end

-- How near the segment from `a` to `b` passes to `point`.
function WeaponRules.segmentDistance(a: Vector3, b: Vector3, point: Vector3): number
	local line = b - a
	local length = line:Dot(line)
	local along = if length > 1e-6 then math.clamp((point - a):Dot(line) / length, 0, 1) else 0
	return (a + line * along - point).Magnitude
end

-- Studs an arrow has fallen below its straight line `t` seconds after leaving at `speed`.
local function arrowDrop(speed: number, t: number): number
	local falling = math.max(0, t - Config.ARROW_STRAIGHT / speed)
	return Config.ARROW_GRAVITY / 2 * falling * falling
end

-- Where an arrow shot from `origin` along unit `heading` at `speed` is `t` seconds later, and its velocity.
function WeaponRules.arrowAt(origin: Vector3, heading: Vector3, speed: number, t: number): (Vector3, Vector3)
	local falling = math.max(0, t - Config.ARROW_STRAIGHT / speed)
	local position = origin + heading * speed * t - Vector3.yAxis * arrowDrop(speed, t)
	return position, heading * speed - Vector3.yAxis * Config.ARROW_GRAVITY * falling
end

-- The unit heading that makes an arrow from `origin` at `speed` come down on `point`: aimed above it by however
-- far the arrow falls on the way. `aim` when the point is right at the origin.
function WeaponRules.arrowLoft(origin: Vector3, point: Vector3, speed: number, aim: Vector3): Vector3
	local offset = point - origin
	if offset.Magnitude < 1e-3 then
		return aim
	end
	local aimed = offset
	for _ = 1, 4 do
		aimed = offset + Vector3.yAxis * arrowDrop(speed, aimed.Magnitude / speed)
	end
	return aimed.Unit
end

-- Where an arrow from `origin` at `speed` meets a target now at `point` moving at `velocity` (only its ground
-- motion counts, so a knocked one isn't led into the floor): ahead by the flight time, at most ARROW_LEAD_MAX.
function WeaponRules.arrowLead(origin: Vector3, point: Vector3, velocity: Vector3, speed: number): Vector3
	local ground = Vector3.new(velocity.X, 0, velocity.Z)
	local ahead = point
	for _ = 1, 3 do
		local t = math.min((ahead - origin).Magnitude / speed, Config.ARROW_LEAD_MAX)
		ahead = point + ground * t
	end
	return ahead
end

-- The knockback (negative: toward the player) for a pull on an enemy `gap` studs out that brings it in to `stop`
-- studs, launched with `lift`: its flight (up and down at Config.KNOCK_GRAVITY) plus the skid after it (KNOCK_SLIDE_KEEP
-- of the speed, slowing at KNOCK_FRICTION; EnemyRules.plan) cover the distance. No stronger than `knockback`; an
-- enemy's own `knockback` still shortens it.
function WeaponRules.pullKnockback(knockback: number, gap: number, stop: number, lift: number): number
	local distance = math.max(gap - stop, 0)
	if distance <= 0 then
		return 0
	end
	local air = 2 * math.max(lift, 0) / Config.KNOCK_GRAVITY
	local skid = Config.KNOCK_SLIDE_KEEP ^ 2 / (2 * Config.KNOCK_FRICTION)
	local speed = (-air + math.sqrt(air * air + 4 * skid * distance)) / (2 * skid)
	return -math.min(-knockback, speed)
end

-- Launch velocity for a hit: away from `from` across the ground at `knockback`, plus `lift` upward.
-- Falls back to `aim` when the enemy is right on top of the player.
-- Where a bomb thrown from `origin` along `aim` comes to rest. On the enemy in sight nearest the aim
-- (WeaponRules.missileTarget; `targets` are those in sight), led to where it will be when the fuse ends and put on
-- the floor just under it, or left at its middle when nothing is that close below (a flying enemy). With no target:
-- on the floor under the aim, `range` out or short of a wall. `cast` is a world raycast returning the hit point.
function WeaponRules.bombPoint(
	origin: Vector3,
	aim: Vector3,
	range: number,
	bomb: { flight: number, fuse: number },
	targets: { { center: Vector3, radius: number, velocity: Vector3 } },
	cast: (from: Vector3, move: Vector3) -> Vector3?
): Vector3
	local spots = {}
	for _, target in targets do
		table.insert(spots, { center = target.center, radius = target.radius })
	end
	local pick = WeaponRules.missileTarget(origin, aim, spots, range)
	if pick then
		local target = targets[pick]
		local time = math.min(bomb.flight + bomb.fuse, Config.ARROW_LEAD_MAX)
		local lead = Vector3.new(target.velocity.X, 0, target.velocity.Z) * time
		local point = if cast(target.center, lead) then target.center else target.center + lead
		local floor = cast(point, Vector3.new(0, -(target.radius + Config.BOMB_FLOOR_GAP), 0))
		return if floor then floor + Vector3.new(0, Config.BOMB_REST, 0) else point
	end
	local wall = cast(origin, aim * range)
	local point = if wall then wall - aim else origin + aim * range
	local floor = cast(point + Vector3.new(0, Config.BOMB_FLOOR_GAP, 0), Vector3.new(0, -Config.BOMB_DROP, 0))
	return if floor then floor + Vector3.new(0, Config.BOMB_REST, 0) else point
end

-- A lobbed bomb `t` seconds into its `flight`: a parabola from `origin` to `point`, peaking BOMB_PEAK of the way's
-- length above the straight line (at most BOMB_PEAK_MAX studs).
function WeaponRules.bombAt(origin: Vector3, point: Vector3, flight: number, t: number): Vector3
	local u = math.clamp(t / flight, 0, 1)
	local peak = math.min((point - origin).Magnitude * Config.BOMB_PEAK, Config.BOMB_PEAK_MAX)
	return origin:Lerp(point, u) + Vector3.new(0, 4 * peak * u * (1 - u), 0)
end

function WeaponRules.knockVelocity(from: Vector3, to: Vector3, aim: Vector3, knockback: number, lift: number): Vector3
	local away = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	if away.Magnitude < 1e-3 then
		away = Vector3.new(aim.X, 0, aim.Z)
	end
	local flatAway = if away.Magnitude > 1e-3 then away.Unit else Vector3.zero
	return flatAway * knockback + Vector3.new(0, lift, 0)
end

return WeaponRules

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
WeaponRules.ATTR = table.freeze({
	Weapon = "Weapon",
	AttackAt = "AttackAt",
	AimPitch = "AimPitch",
	AttackStep = "AttackStep",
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
	assert(Config.SOUNDS[stats.strikeSound], `{id}: unknown strikeSound`)
	assert(stats.startSound == nil or Config.SOUNDS[stats.startSound], `{id}: unknown startSound`)
end

-- The framework a weapon form is built on.
function WeaponRules.framework(stats: Types.WeaponStats): Types.FrameworkStats
	return Config.WEAPON_FRAMEWORKS[stats.framework]
end

-- True when the weapon shoots along the aim ray (and gets the aim camera).
function WeaponRules.aims(stats: Types.WeaponStats): boolean
	return WeaponRules.framework(stats).hit == "Ray"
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
	}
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

-- Launch velocity for a hit: away from `from` across the ground at `knockback`, plus `lift` upward.
-- Falls back to `aim` when the enemy is right on top of the player.
function WeaponRules.knockVelocity(from: Vector3, to: Vector3, aim: Vector3, knockback: number, lift: number): Vector3
	local away = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	if away.Magnitude < 1e-3 then
		away = Vector3.new(aim.X, 0, aim.Z)
	end
	local flatAway = if away.Magnitude > 1e-3 then away.Unit else Vector3.zero
	return flatAway * knockback + Vector3.new(0, lift, 0)
end

return WeaponRules

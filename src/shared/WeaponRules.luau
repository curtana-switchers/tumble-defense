--!strict
-- Pure weapon rules plus the attribute names WeaponService sets for clients. Testable through MCP.
-- The server finds every hit itself from the player's aim direction; clients never report hits.
local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

local WeaponRules = {}

-- Player: Weapon (Types.WeaponId), set by the server in both places.
-- Match only: SpecialTarget (Vector3) = where the last special lands or centers, then SpecialAt (number) =
-- server time it started (nil after a weapon swap). Its next use is ready at SpecialAt + the special's cooldown.
-- AttackAt (number) = server time of the last accepted basic attack, for other players' swing animations.
WeaponRules.ATTR = table.freeze({
	Weapon = "Weapon",
	AttackAt = "AttackAt",
	SpecialTarget = "SpecialTarget",
	SpecialAt = "SpecialAt",
})

-- A grenade's arc peaks this share of its throw distance above the straight line, at least GRENADE_MIN_ARC.
WeaponRules.GRENADE_ARC = 0.25
WeaponRules.GRENADE_MIN_ARC = 2
-- Shortest grenade flight, in seconds.
WeaponRules.GRENADE_MIN_FLIGHT = 0.25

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

-- `value` as a weapon id, or nil if it is not one.
function WeaponRules.toWeapon(value: unknown): Types.WeaponId?
	return if typeof(value) == "string" and Config.WEAPONS[value] ~= nil then value else nil
end

-- The weapon a party member picked in the lobby, or the default.
function WeaponRules.pick(weapons: { [string]: Types.WeaponId }?, userId: number): Types.WeaponId
	-- True when a body of `radius` centered at `point` touches the blast sphere (`center`, `blastRadius`).
	function WeaponRules.inBlast(center: Vector3, point: Vector3, radius: number, blastRadius: number): boolean
		return (point - center).Magnitude <= blastRadius + radius
	end

	-- Seconds a grenade thrown at `speed` takes from `from` to `to`.
	function WeaponRules.flightTime(from: Vector3, to: Vector3, speed: number): number
		return math.max(WeaponRules.GRENADE_MIN_FLIGHT, (to - from).Magnitude / speed)
	end

	-- Where a grenade thrown from `from` to `to` is, `alpha` (0..1) of the way through its flight.
	function WeaponRules.arcPoint(from: Vector3, to: Vector3, alpha: number): Vector3
		local height = math.max(WeaponRules.GRENADE_MIN_ARC, (to - from).Magnitude * WeaponRules.GRENADE_ARC)
		return from:Lerp(to, alpha) + Vector3.new(0, 4 * height * alpha * (1 - alpha), 0)
	end

	return WeaponRules.toWeapon(if weapons then weapons[tostring(userId)] else nil) or Config.DEFAULT_WEAPON
end

function WeaponRules.aimOrigin(rootPosition: Vector3): Vector3
	return rootPosition + Vector3.new(0, WeaponRules.AIM_HEIGHT, 0)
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

-- True when a body of `radius` centered at `point` touches the blast sphere (`center`, `blastRadius`).
function WeaponRules.inBlast(center: Vector3, point: Vector3, radius: number, blastRadius: number): boolean
	return (point - center).Magnitude <= blastRadius + radius
end

-- Seconds a grenade thrown at `speed` takes from `from` to `to`.
function WeaponRules.flightTime(from: Vector3, to: Vector3, speed: number): number
	return math.max(WeaponRules.GRENADE_MIN_FLIGHT, (to - from).Magnitude / speed)
end

-- Where a grenade thrown from `from` to `to` is, `alpha` (0..1) of the way through its flight.
function WeaponRules.arcPoint(from: Vector3, to: Vector3, alpha: number): Vector3
	local height = math.max(WeaponRules.GRENADE_MIN_ARC, (to - from).Magnitude * WeaponRules.GRENADE_ARC)
	return from:Lerp(to, alpha) + Vector3.new(0, 4 * height * alpha * (1 - alpha), 0)
end

return WeaponRules

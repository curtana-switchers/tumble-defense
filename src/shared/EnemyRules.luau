--!strict
-- Pure enemy movement rules plus the names EnemyService uses for clients. Testable through MCP.
-- Enemies have no server parts: each is a tagged Folder in ReplicatedStorage.Enemies whose attributes
-- describe its motion. Server and clients both compute positions from those with `distanceAt` and `sample`,
-- or `plan` and `planAt` while knocked.
local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

local EnemyRules = {}

EnemyRules.FOLDER = "Enemies"
EnemyRules.TAG = "Enemy"

-- Each enemy Folder: Kind, Route (index into the field's routes), Lane (studs sideways from the route, see
-- lanePath; its distances are along that lane), Distance (route distance at StartedAt),
-- StartedAt (server time), Speed, Hp, MaxHp.
-- While knocked it also has KnockOrigin, KnockVelocity, KnockAt, KnockRejoinMax and KnockSpeed (see Types.Knock);
-- the walk attributes take over again once the knock plan ends. AttackAt = server time of its latest attack.
-- Combo/ComboAt = the latest status combo's displayName and server time. Juggle/JuggleAt = the latest Juggle
-- count of 2 or more and its server time. Multiplier = its Combo Multiplier, set when it dies with one
-- above 1 (EnemyRules.comboMultiplier). Aura = its AuraId (Enchanted), set at spawn. Statuses: StatusRules.attr. Armor pieces: ArmorRules.attr.
-- The Enemies folder holds each route r as Route<r>Waypoint1..N (Vector3, on the ground) with Route<r>Width1..N
-- (free half-widths, FlowField), RoutesVersion (counts route changes), the floor bounds as BoundsMin/BoundsMax and the pits as Pit1..PitN (CFrame) with PitSize1..PitSizeN.
EnemyRules.ATTR = table.freeze({
	Kind = "Kind",
	Route = "Route",
	Lane = "Lane",
	Distance = "Distance",
	StartedAt = "StartedAt",
	Speed = "Speed",
	Hp = "Hp",
	MaxHp = "MaxHp",
	-- The Types.Element of the latest damage, set just before Hp drops.
	HitElement = "HitElement",
	KnockOrigin = "KnockOrigin",
	KnockVelocity = "KnockVelocity",
	KnockAt = "KnockAt",
	KnockRejoinMax = "KnockRejoinMax",
	KnockSpeed = "KnockSpeed",
	AttackAt = "AttackAt",
	Combo = "Combo",
	ComboAt = "ComboAt",
	Juggle = "Juggle",
	JuggleAt = "JuggleAt",
	Multiplier = "Multiplier",
	Aura = "Aura",
	-- True while Marked (EnemyService.mark).
	Marked = "Marked",
	BoundsMin = "BoundsMin",
	BoundsMax = "BoundsMax",
	RoutesVersion = "RoutesVersion",
})

-- The Juggle count after `defense` hits an enemy whose last defense hit was `count` from `last`. `knocked` =
-- it is still flying or skidding. A different defense than last time adds one; anything else starts over at 1.
function EnemyRules.juggleCount(count: number, last: Instance?, defense: Instance, knocked: boolean): number
	if knocked and last ~= nil and last ~= defense then
		return count + 1
	end
	return 1
end

-- Damage multiplier and bonus coins for a hit at Juggle `count`.
function EnemyRules.juggleBonus(count: number): (number, number)
	local steps = math.clamp(count, 1, Config.JUGGLE_MAX) - 1
	return 1 + Config.JUGGLE_DAMAGE * steps, Config.JUGGLE_COINS * steps
end

-- Spins per second while tumbling through the air.
local TUMBLE_SPINS = 1.5

function EnemyRules.waypointAttr(route: number, index: number): string
	return `Route{route}Waypoint{index}`
end

function EnemyRules.widthAttr(route: number, index: number): string
	return `Route{route}Width{index}`
end

function EnemyRules.pitAttr(index: number): string
	return `Pit{index}`
end

function EnemyRules.pitSizeAttr(index: number): string
	return `PitSize{index}`
end

-- Precomputes the distance along the path at each point. `widths` = each point's free half-width, if known.
function EnemyRules.newPath(points: { Vector3 }, widths: { number }?): Types.EnemyPath
	assert(#points > 0, "a path needs at least one point")
	local starts = { 0 }
	for i = 2, #points do
		starts[i] = starts[i - 1] + (points[i] - points[i - 1]).Magnitude
	end
	return { points = points, starts = starts, length = starts[#starts], widths = widths }
end

-- How far along the path an enemy is at `now`, never past the end.
function EnemyRules.distanceAt(
	path: Types.EnemyPath,
	distance: number,
	speed: number,
	startedAt: number,
	now: number
): number
	return math.clamp(distance + speed * (now - startedAt), 0, path.length)
end

-- Position on the path at `distance`, and the unit direction of travel there.
function EnemyRules.sample(path: Types.EnemyPath, distance: number): (Vector3, Vector3)
	local points, starts = path.points, path.starts
	if #points == 1 then
		return points[1], Vector3.new(0, 0, -1)
	end
	local d = math.clamp(distance, 0, path.length)
	local i = 1
	while i < #points - 1 and starts[i + 1] <= d do
		i += 1
	end
	local a, b = points[i], points[i + 1]
	local segment = starts[i + 1] - starts[i]
	local alpha = if segment > 0 then (d - starts[i]) / segment else 0
	local direction = if segment > 0 then (b - a).Unit else Vector3.new(0, 0, -1)
	return a:Lerp(b, alpha), direction
end

-- Studs between samples when looking ahead for walls (`blockedBy`).
local BLOCK_STEP = 0.5

-- The first of `walls` an enemy of body `radius` at `distance` on `path` walks into within `ahead` studs: a point
-- of the path ahead brings its body over the wall's footprint. Nil when none does.
function EnemyRules.blockedBy(
	path: Types.EnemyPath,
	distance: number,
	radius: number,
	ahead: number,
	walls: { Types.DefenseBody }
): Types.DefenseBody?
	local here = EnemyRules.sample(path, distance)
	local near = {}
	for _, wall in walls do
		local offset = wall.cframe.Position - here
		local half = wall.size / 2
		if Vector3.new(offset.X, 0, offset.Z).Magnitude <= ahead + radius + math.max(half.X, half.Z) * 1.5 then
			table.insert(near, wall)
		end
	end
	if #near == 0 then
		return nil
	end
	local steps = math.max(math.ceil(ahead / BLOCK_STEP), 1)
	for k = 1, steps do
		local point = EnemyRules.sample(path, math.min(distance + ahead * k / steps, path.length))
		for _, wall in near do
			local inWall = wall.cframe:PointToObjectSpace(point)
			local half = wall.size / 2
			if math.abs(inWall.X) < half.X + radius and math.abs(inWall.Z) < half.Z + radius then
				return wall
			end
		end
	end
	return nil
end

-- Rebuilds the field from the Enemies folder's attributes (`folder:GetAttributes()`).
function EnemyRules.readField(attributes: { [string]: unknown }): Types.EnemyField
	local routes = {}
	while typeof(attributes[EnemyRules.waypointAttr(#routes + 1, 1)]) == "Vector3" do
		local r = #routes + 1
		local points, widths = {}, {}
		while typeof(attributes[EnemyRules.waypointAttr(r, #points + 1)]) == "Vector3" do
			local i = #points + 1
			table.insert(points, attributes[EnemyRules.waypointAttr(r, i)] :: Vector3)
			local width = attributes[EnemyRules.widthAttr(r, i)]
			widths[i] = if typeof(width) == "number" then width else Config.ENEMY_LANE_HALF_WIDTH
		end
		table.insert(routes, EnemyRules.newPath(points, widths))
	end
	local pits = {}
	while true do
		local cframe = attributes[EnemyRules.pitAttr(#pits + 1)]
		local size = attributes[EnemyRules.pitSizeAttr(#pits + 1)]
		if typeof(cframe) ~= "CFrame" or typeof(size) ~= "Vector3" then
			break
		end
		table.insert(pits, { cframe = cframe, size = size })
	end
	local min, max = attributes[EnemyRules.ATTR.BoundsMin], attributes[EnemyRules.ATTR.BoundsMax]
	return {
		routes = routes,
		pits = pits,
		min = if typeof(min) == "Vector3" then min else Vector3.one * -math.huge,
		max = if typeof(max) == "Vector3" then max else Vector3.one * math.huge,
	}
end

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

-- `path` shifted `offset` studs sideways (the sign picks the side), keeping each corner's miter so the lane
-- stays parallel. Enemies walk their own lane, so a crowd spreads across the path instead of walking single file.
-- Where the path's free half-width is under Config.ENEMY_LANE_HALF_WIDTH the offset shrinks with it, so
-- lanes squeeze through gaps.
function EnemyRules.lanePath(path: Types.EnemyPath, offset: number): Types.EnemyPath
	local points = path.points
	if offset == 0 or #points < 2 then
		return path
	end
	local function right(a: Vector3, b: Vector3): Vector3?
		local direction = flat(b - a)
		return if direction.Magnitude > 1e-6 then direction.Unit:Cross(Vector3.yAxis) else nil
	end
	local shifted = {}
	for i, point in points do
		local before = if i > 1 then right(points[i - 1], point) else nil
		local after = if i < #points then right(point, points[i + 1]) else nil
		local normal = before or after or Vector3.zero
		if before and after and (before + after).Magnitude > 1e-3 then
			local miter = (before + after).Unit
			normal = miter / math.max(miter:Dot(before), 0.5)
		end
		local width = if path.widths then path.widths[i] else nil
		local scale = if width then math.clamp(width / Config.ENEMY_LANE_HALF_WIDTH, 0, 1) else 1
		shifted[i] = point + normal * offset * scale
	end
	return EnemyRules.newPath(shifted, path.widths)
end

-- How far an enemy `distance` along `lane` (`route` shifted by lanePath, so the same corners) still has to go
-- along `route` to its end. Lanes differ in length at corners and routes at forks, so this, not the lane
-- distance, says which enemy is closer to the Core.
function EnemyRules.leftToEnd(route: Types.EnemyPath, lane: Types.EnemyPath, distance: number): number
	local starts = lane.starts
	if #starts < 2 or #route.starts ~= #starts then
		return math.max(route.length - distance, 0)
	end
	local d = math.clamp(distance, 0, lane.length)
	local i = 1
	while i < #starts - 1 and starts[i + 1] <= d do
		i += 1
	end
	local segment = starts[i + 1] - starts[i]
	local alpha = if segment > 0 then (d - starts[i]) / segment else 0
	local along = route.starts[i] + alpha * (route.starts[i + 1] - route.starts[i])
	return math.max(route.length - along, 0)
end

-- The widest lane offset (either side) for an enemy of body `size`: Config.ENEMY_LANE_OFFSET, less whatever
-- would push its body past Config.ENEMY_LANE_HALF_WIDTH.
function EnemyRules.maxLane(size: number): number
	return math.clamp(Config.ENEMY_LANE_HALF_WIDTH - size / 2, 0, Config.ENEMY_LANE_OFFSET)
end

-- The path an enemy walks, from its Route and Lane attributes (the first route and no offset if missing).
function EnemyRules.route(field: Types.EnemyField, route: unknown, lane: unknown): Types.EnemyPath
	local path = if typeof(route) == "number" and field.routes[route] then field.routes[route] else field.routes[1]
	return if typeof(lane) == "number" then EnemyRules.lanePath(path, lane) else path
end

-- How far `point` is from the path, ignoring height.
function EnemyRules.gap(path: Types.EnemyPath, point: Vector3): number
	local points = path.points
	local best = flat(point - points[1]).Magnitude
	for i = 1, #points - 1 do
		local a, b = flat(points[i]), flat(points[i + 1])
		local segment = b - a
		local p = flat(point)
		local alpha = if segment.Magnitude > 1e-6
			then math.clamp((p - a):Dot(segment) / segment:Dot(segment), 0, 1)
			else 0
		best = math.min(best, (p - a:Lerp(b, alpha)).Magnitude)
	end
	return best
end

-- An enemy's current knock from its attributes (`instance:GetAttributes()`), or nil while it walks.
function EnemyRules.readKnock(attributes: { [string]: unknown }): Types.Knock?
	local ATTR = EnemyRules.ATTR
	local origin, velocity = attributes[ATTR.KnockOrigin], attributes[ATTR.KnockVelocity]
	local at, rejoinMax = attributes[ATTR.KnockAt], attributes[ATTR.KnockRejoinMax]
	local speed = attributes[ATTR.KnockSpeed]
	if
		typeof(origin) ~= "Vector3"
		or typeof(velocity) ~= "Vector3"
		or typeof(at) ~= "number"
		or typeof(rejoinMax) ~= "number"
		or typeof(speed) ~= "number"
	then
		return nil
	end
	return { origin = origin, velocity = velocity, at = at, rejoinMax = rejoinMax, speed = speed }
end

-- The path distance of the path point closest to `point` (ignoring height), searching only up to `maxDistance`.
function EnemyRules.closestDistance(path: Types.EnemyPath, point: Vector3, maxDistance: number): number
	local points, starts = path.points, path.starts
	local best, bestDistance = math.huge, 0
	for i = 1, #points - 1 do
		local start = starts[i]
		if start > maxDistance then
			break
		end
		local a, b = points[i], points[i + 1]
		local segment = starts[i + 1] - start
		local alpha = 0
		if segment > 0 then
			alpha = math.clamp((point - a):Dot(b - a) / (segment * segment), 0, 1)
			alpha = math.min(alpha, (maxDistance - start) / segment)
		end
		local offset = point - a:Lerp(b, alpha)
		local gap = Vector3.new(offset.X, 0, offset.Z).Magnitude
		if gap < best then
			best, bestDistance = gap, start + alpha * segment
		end
	end
	return bestDistance
end

-- The floor is flat at the path's height.
function EnemyRules.groundY(field: Types.EnemyField): number
	return field.routes[1].points[1].Y
end

-- Keeps a center `radius` inside the floor bounds.
function EnemyRules.clampBounds(field: Types.EnemyField, point: Vector3, radius: number): Vector3
	local function axis(value: number, low: number, high: number): number
		low, high = low + radius, high - radius
		return if low > high then (low + high) / 2 else math.clamp(value, low, high)
	end
	return Vector3.new(axis(point.X, field.min.X, field.max.X), point.Y, axis(point.Z, field.min.Z, field.max.Z))
end

local function insidePit(pit: Types.Pit, point: Vector3): boolean
	local l = pit.cframe:PointToObjectSpace(point)
	return math.abs(l.X) <= pit.size.X / 2 and math.abs(l.Z) <= pit.size.Z / 2
end

local function clampPit(pit: Types.Pit, point: Vector3): Vector3
	local l = pit.cframe:PointToObjectSpace(point)
	local hx, hz = pit.size.X / 2, pit.size.Z / 2
	return pit.cframe:PointToWorldSpace(Vector3.new(math.clamp(l.X, -hx, hx), l.Y, math.clamp(l.Z, -hz, hz)))
end

local function pitBottom(pit: Types.Pit): number
	return pit.cframe.Position.Y - pit.size.Y / 2
end

-- The pit whose footprint holds `point`, if any.
function EnemyRules.pitAt(field: Types.EnemyField, point: Vector3): Types.Pit?
	for _, pit in field.pits do
		if insidePit(pit, point) then
			return pit
		end
	end
	return nil
end

-- The first pit the ground segment a -> b enters, and how far along it (0..1) that happens.
local function pitEntry(field: Types.EnemyField, a: Vector3, b: Vector3): (Types.Pit?, number)
	local first: Types.Pit?, firstAlpha = nil, math.huge
	for _, pit in field.pits do
		local la, lb = pit.cframe:PointToObjectSpace(a), pit.cframe:PointToObjectSpace(b)
		local low, high = 0, 1
		for _, axis in { { la.X, lb.X, pit.size.X / 2 }, { la.Z, lb.Z, pit.size.Z / 2 } } do
			local from, delta, half = axis[1], axis[2] - axis[1], axis[3]
			if math.abs(delta) < 1e-6 then
				if math.abs(from) > half then
					low, high = 1, 0
				end
			else
				local t1, t2 = (-half - from) / delta, (half - from) / delta
				low, high = math.max(low, math.min(t1, t2)), math.min(high, math.max(t1, t2))
			end
		end
		if low <= high and low < firstAlpha then
			first, firstAlpha = pit, low
		end
	end
	return first, firstAlpha
end

local function ballistic(origin: Vector3, velocity: Vector3, t: number): Vector3
	return origin + velocity * t - Vector3.new(0, Config.KNOCK_GRAVITY * t * t / 2, 0)
end

-- Time to fall `height` studs when starting with vertical speed `vy`.
local function dropTime(vy: number, height: number): number
	local g = Config.KNOCK_GRAVITY
	return (vy + math.sqrt(math.max(0, vy * vy + 2 * g * math.max(0, height)))) / g
end

-- Works out a whole knock: fly, land, skid, then walk back to `path` (the enemy's route), or drop into a pit
-- on the way (landing, skidding or walking back). Server and clients both run this, so one set of attributes
-- describes the whole motion. The skid's pit check ignores the floor bounds.
function EnemyRules.plan(
	field: Types.EnemyField,
	path: Types.EnemyPath,
	knock: Types.Knock,
	radius: number
): Types.KnockPlan
	local speed = knock.speed
	local ground = EnemyRules.groundY(field)
	local velocity = knock.velocity
	local airTime = dropTime(velocity.Y, knock.origin.Y - ground)
	local landAt = knock.at + airTime
	local landing = EnemyRules.clampBounds(field, ballistic(knock.origin, velocity, airTime), radius)
	landing = Vector3.new(landing.X, ground, landing.Z)
	local landVelocity = velocity - Vector3.new(0, Config.KNOCK_GRAVITY * airTime, 0)

	local plan: Types.KnockPlan = {
		knock = knock,
		path = path,
		radius = radius,
		speed = speed,
		landAt = landAt,
		slideStart = landing,
		slideVelocity = Vector3.zero,
		returnAt = landAt,
		returnStart = landing,
		rejoinPoint = landing,
		rejoinDistance = 0,
		pitted = false,
		endsAt = landAt,
	}
	local function fall(pit: Types.Pit, at: number, start: Vector3, fallVelocity: Vector3)
		plan.pit, plan.fallAt, plan.fallStart, plan.fallVelocity = pit, at, start, fallVelocity
		plan.pitted = true
		plan.returnAt = at
		plan.endsAt = at + dropTime(fallVelocity.Y, ground - pitBottom(pit))
	end

	local landedPit = EnemyRules.pitAt(field, landing)
	if landedPit then
		fall(landedPit, landAt, landing, landVelocity)
		return plan
	end

	local skid = flat(landVelocity) * Config.KNOCK_SLIDE_KEEP
	local skidSpeed = skid.Magnitude
	local friction = Config.KNOCK_FRICTION
	plan.slideVelocity = skid
	local slideEnd = landing
	if skidSpeed > 1e-3 then
		local direction = skid / skidSpeed
		local length = skidSpeed * skidSpeed / (2 * friction)
		slideEnd = landing + direction * length
		local pit, alpha = pitEntry(field, landing, slideEnd)
		if pit then
			local d = alpha * length
			local t = (skidSpeed - math.sqrt(math.max(0, skidSpeed * skidSpeed - 2 * friction * d))) / friction
			fall(pit, landAt + t, landing + direction * d, direction * (skidSpeed - friction * t))
			return plan
		end
		slideEnd = EnemyRules.clampBounds(field, slideEnd, radius)
	end
	plan.returnAt = landAt + skidSpeed / friction
	plan.returnStart = slideEnd
	plan.rejoinDistance = EnemyRules.closestDistance(path, slideEnd, knock.rejoinMax)
	plan.rejoinPoint = EnemyRules.sample(path, plan.rejoinDistance)
	local toward = flat(plan.rejoinPoint - slideEnd)
	local gap = toward.Magnitude
	plan.endsAt = plan.returnAt + if speed > 0 then gap / speed else 0
	local pit, alpha = pitEntry(field, slideEnd, plan.rejoinPoint)
	if pit and gap > 1e-3 and speed > 0 then
		-- Walks into it on the way back: the Return phase runs until then.
		local at = plan.returnAt + alpha * gap / speed
		plan.pit, plan.fallAt, plan.fallStart, plan.fallVelocity =
			pit, at, slideEnd + toward * alpha, toward.Unit * speed
		plan.pitted = true
		plan.endsAt = at + dropTime(0, ground - pitBottom(pit))
	end
	return plan
end

-- Where a knocked enemy is at `now` (ground position, may be in the air), the way it faces, its phase, and
-- its tumble angle in radians (spin around the axis across its flight).
function EnemyRules.planAt(
	field: Types.EnemyField,
	plan: Types.KnockPlan,
	now: number
): (Vector3, Vector3, Types.KnockPhase, number)
	local knock = plan.knock
	local flight = flat(knock.velocity)
	local facing = if flight.Magnitude > 1e-3 then flight.Unit else Vector3.new(0, 0, -1)

	local fallAt, fallStart, fallVelocity, pit = plan.fallAt, plan.fallStart, plan.fallVelocity, plan.pit
	if fallAt and fallStart and fallVelocity and pit and now >= fallAt then
		local t = math.min(now, plan.endsAt) - fallAt
		local spin = (now - knock.at) * TUMBLE_SPINS * 2 * math.pi
		return clampPit(pit, ballistic(fallStart, fallVelocity, t)), facing, "Fall", spin
	end
	if now < plan.landAt then
		local t = math.max(0, now - knock.at)
		local airTime = plan.landAt - knock.at
		-- Whole turns only, so it lands upright.
		local turns = math.max(1, math.floor(airTime * TUMBLE_SPINS + 0.5))
		local point = EnemyRules.clampBounds(field, ballistic(knock.origin, knock.velocity, t), plan.radius)
		return point, facing, "Air", 2 * math.pi * turns * t / airTime
	end
	if now < plan.returnAt then
		local skidSpeed = plan.slideVelocity.Magnitude
		local t = math.min(now - plan.landAt, skidSpeed / Config.KNOCK_FRICTION)
		local direction = if skidSpeed > 1e-3 then plan.slideVelocity / skidSpeed else facing
		local travelled = skidSpeed * t - Config.KNOCK_FRICTION * t * t / 2
		return EnemyRules.clampBounds(field, plan.slideStart + direction * travelled, plan.radius), facing, "Slide", 0
	end
	if now < plan.endsAt then
		local toward = flat(plan.rejoinPoint - plan.returnStart)
		local gap = toward.Magnitude
		local alpha = if gap > 1e-3 then math.min(1, plan.speed * (now - plan.returnAt) / gap) else 1
		return plan.returnStart:Lerp(plan.rejoinPoint, alpha),
			if toward.Magnitude > 1e-3 then toward.Unit else facing,
			"Return",
			0
	end
	local distance = math.min(plan.rejoinDistance + plan.speed * (now - plan.endsAt), plan.path.length)
	local point, direction = EnemyRules.sample(plan.path, distance)
	return point, direction, "Walk", 0
end

assert(#Config.COMBO_MULTIPLIER > 0, "Config.COMBO_MULTIPLIER is empty")

-- The Combo Multiplier of a kill with `count` distinct statuses (Config.COMBO_MULTIPLIER).
function EnemyRules.comboMultiplier(count: number): number
	local curve = Config.COMBO_MULTIPLIER
	return curve[math.clamp(count + 1, 1, #curve)]
end

-- The score a kill with Combo Multiplier `multiplier` adds.
function EnemyRules.killScore(multiplier: number): number
	return math.round(Config.KILL_SCORE * multiplier)
end

return EnemyRules

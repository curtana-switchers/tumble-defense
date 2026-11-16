--!strict
-- Pure enemy movement rules plus the names EnemyService uses for clients. Testable through MCP.
-- Enemies have no server parts: each is a tagged Folder in ReplicatedStorage.Enemies whose attributes
-- describe its motion. Server and clients both compute positions from those with `distanceAt` and `sample`,
-- or `plan` and `planAt` while knocked.
local Config = require(script.Parent.Config)
local FlowField = require(script.Parent.FlowField)
local Types = require(script.Parent.Types)

local EnemyRules = {}

EnemyRules.FOLDER = "Enemies"
EnemyRules.TAG = "Enemy"

-- Each enemy Folder: Kind, Route (index into the field's routes), Lane (studs sideways from the route, see
-- lanePath; its distances are along that lane), Distance (route distance at StartedAt),
-- StartedAt (server time), Speed, Hp, MaxHp.
-- While knocked it also has KnockOrigin, KnockVelocity, KnockAt, KnockRejoinMax and KnockSpeed (see Types.Knock);
-- the walk attributes take over again once the knock plan ends. AttackAt = server time of its latest attack.
-- CritAt = server time of its latest critical weapon hit. EchoAt = the same for an Echo thread's second landing. Combo/ComboAt = the latest status combo's displayName and server time. Juggle/JuggleAt = the latest Juggle
-- count of 2 or more and its server time. Multiplier = its Combo Multiplier, set when it dies with one
-- above 1 (EnemyRules.comboMultiplier). Aura = its AuraId (Enchanted), Elite = true on an Elite, both set at spawn (an Elite's trait attributes: below). Statuses: StatusRules.attr. Armor pieces: ArmorRules.attr.
-- The Enemies folder holds each route r as Route<r>Waypoint1..N (Vector3, on the ground) with Route<r>Width1..N
-- (free half-widths, FlowField), WalkRoutes (the indices new ordinary enemies walk, comma-separated: the rest are
-- smash routes, air lanes (AirRoutes) and ones older enemies still walk), RoutesVersion (counts route changes), the floor bounds as BoundsMin/BoundsMax and the pits as Pit1..PitN (CFrame) with PitSize1..PitSizeN.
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
	-- The WeaponId of the latest damage when it was a direct weapon hit, else nil, and the hitter's UserId (for
	-- their skin's hit sound, WeaponSounds); set with HitElement.
	HitWeapon = "HitWeapon",
	HitBy = "HitBy",
	KnockOrigin = "KnockOrigin",
	KnockVelocity = "KnockVelocity",
	KnockAt = "KnockAt",
	KnockRejoinMax = "KnockRejoinMax",
	KnockSpeed = "KnockSpeed",
	AttackAt = "AttackAt",
	Combo = "Combo",
	ComboAt = "ComboAt",
	CritAt = "CritAt",
	EchoAt = "EchoAt",
	Juggle = "Juggle",
	JuggleAt = "JuggleAt",
	Multiplier = "Multiplier",
	-- The UserId of the player credited with its defeat (EnemyService), set just before Hp drops to 0 or it falls
	-- into a pit; clients burst that player's confetti (CosmeticRules).
	Killer = "Killer",
	Aura = "Aura",
	-- True on an Elite (Config.ELITE), set at spawn.
	Elite = "Elite",
	-- An Elite's trait (Config.ELITE_TRAITS), set at spawn. Split = true on a Splitter's copy (EnemyRules.split).
	-- Enraged = true once Enrage set in. ChargeUntil = server time a Bouncer charge ends. Regen = true while
	-- Regenerating heals. DrainAt = server time Vampiric last healed.
	Trait = "Trait",
	Split = "Split",
	Enraged = "Enraged",
	ChargeUntil = "ChargeUntil",
	Regen = "Regen",
	DrainAt = "DrainAt",
	-- True while Marked (EnemyService.mark).
	Marked = "Marked",
	-- True while it carries a Bounty (EnemyService.bounty).
	Bounty = "Bounty",
	-- Ranged (EnemyBow) and Casters (SpellStats): DrawAt = server time it started drawing or casting (nil once
	-- cut short), AimAt = where it aims (the target's position, kept up meanwhile), ShotAt = when it last
	-- released, ShotFrom/ShotDirection = where its latest arrow or bolt set off (nil for a Ward).
	-- School = a Caster's SpellId, set at spawn. Shield/ShieldMax = a Ward shield's HP left and full size,
	-- ShieldUntil = the server time it runs out.
	School = "School",
	Shield = "Shield",
	ShieldMax = "ShieldMax",
	ShieldUntil = "ShieldUntil",
	DrawAt = "DrawAt",
	-- Server time a Spellbreaker hit last cut its draw or cast short.
	InterruptAt = "InterruptAt",
	AimAt = "AimAt",
	ShotAt = "ShotAt",
	ShotFrom = "ShotFrom",
	ShotDirection = "ShotDirection",
	-- Bosses (Config.BOSSES, BossService): Boss = its BossId and Mini = true on a Mini, both set at spawn.
	-- While it winds up an attack, BossAttack = the Types.BossAttack, DrawAt = when it started (nil once cut short;
	-- InterruptAt pops), AimAt = what it faces, BossFrom = the ground point the attack starts from, BossTarget =
	-- where it lands or (Log Roll) the lane's far end. ShotAt = when it struck; BossAttack and the points stay
	-- until the next attack, so clients can play the strike out (the log rolling, the boulder flying).
	Boss = "Boss",
	Mini = "Mini",
	-- True on a boss's next phase, thrown off its fallen mount (BossService).
	Dismounted = "Dismounted",
	BossAttack = "BossAttack",
	BossFrom = "BossFrom",
	-- (A Mortar Barrage's other landing points follow as EnemyRules.bossTargetAttr(2..), nil past the last.)
	BossTarget = "BossTarget",
	BoundsMin = "BoundsMin",
	BoundsMax = "BoundsMax",
	RoutesVersion = "RoutesVersion",
	WalkRoutes = "WalkRoutes",
	-- The Enemies folder: the air lanes new flyers take (comma-separated route indices, like WalkRoutes).
	AirRoutes = "AirRoutes",
	-- The Enemies folder: the Stone Walls flyers climb over (encodeOverfly).
	Overfly = "Overfly",
	-- A flyer (Config.FLYING): Airborne = true while it flies its air lane (its Route); LiftAt = server time it
	-- took off and LiftFrom = the ground point it took off from (`lift`), nil for one spawned in the air.
	Airborne = "Airborne",
	LiftAt = "LiftAt",
	LiftFrom = "LiftFrom",
	-- The point a melee enemy faces while it stands battering a sub-core (SubCoreService), nil otherwise.
	FaceAt = "FaceAt",
})

-- The attribute holding a boss attack's `index`th landing point (BossTarget for the first; Mortar Barrage has more).
function EnemyRules.bossTargetAttr(index: number): string
	return if index == 1 then EnemyRules.ATTR.BossTarget else `BossTarget{index}`
end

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
-- The share of a slam's slide down the wall (EnemyField.slamSlide) spent turning upright.
local SLAM_UPRIGHT = 0.3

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

-- `position` (a walking enemy's point on its lane) on the walk floor under it. A route's line is fitted to the floor
-- along its middle only, so a lane shifted sideways (lanePath) can sit under or over the floor beside it, e.g. where
-- a street drops to a ramp: a crowd held there would stand sunk. A floor more than FlowField.MAX_STEP away is
-- another level (a balcony over it, a ledge below), so that keeps the lane's own height.
function EnemyRules.ground(field: Types.EnemyField, position: Vector3): Vector3
	local walls = field.walls
	if not walls then
		return position
	end
	local y = FlowField.heightAt(walls, position)
	return if math.abs(y - position.Y) <= FlowField.MAX_STEP then Vector3.new(position.X, y, position.Z) else position
end

-- Studs between samples when looking ahead for walls (`blockedBy`).
local BLOCK_STEP = 0.5

-- The first of `walls` an enemy of body `radius` at `distance` on `path` walks into within `ahead` studs: a point
-- of the path ahead brings its body over the wall's footprint. Nil when none does. Also returns how far along the
-- path its body just touches that wall, at most `distance`: further back when it is already over the footprint
-- (it walked on past its last check, or a knock left it there), so it never stops inside a wall.
function EnemyRules.blockedBy(
	path: Types.EnemyPath,
	distance: number,
	radius: number,
	ahead: number,
	walls: { Types.DefenseBody }
): (Types.DefenseBody?, number)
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
		return nil, distance
	end
	local function over(d: number): Types.DefenseBody?
		local point = EnemyRules.sample(path, d)
		for _, wall in near do
			local inWall = wall.cframe:PointToObjectSpace(point)
			local half = wall.size / 2
			if math.abs(inWall.X) < half.X + radius and math.abs(inWall.Z) < half.Z + radius then
				return wall
			end
		end
		return nil
	end
	local wall = over(distance)
	if wall then
		-- Already over it: back along the path to where the body clears it (no further than the wall is deep).
		local back = distance
		local limit = math.max(0, distance - 2 * radius - math.max(wall.size.X, wall.size.Z))
		while back > limit and over(back) do
			back = math.max(limit, back - BLOCK_STEP)
		end
		return wall, back
	end
	local steps = math.max(math.ceil(ahead / BLOCK_STEP), 1)
	for k = 1, steps do
		wall = over(math.min(distance + ahead * k / steps, path.length))
		if wall then
			return wall, distance
		end
	end
	return nil, distance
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
		overfly = EnemyRules.decodeOverfly(attributes[EnemyRules.ATTR.Overfly]),
		min = if typeof(min) == "Vector3" then min else Vector3.one * -math.huge,
		max = if typeof(max) == "Vector3" then max else Vector3.one * math.huge,
	}
end

-- `walls` (Types.Overfly) as the Overfly attribute's text, and back: "x,y,z,yaw,width,depth,height;...".
function EnemyRules.encodeOverfly(walls: { Types.Overfly }): string?
	local parts = {}
	for _, wall in walls do
		local p = wall.cframe.Position
		local _, yaw = wall.cframe:ToOrientation()
		table.insert(
			parts,
			string.format(
				"%.2f,%.2f,%.2f,%.4f,%.2f,%.2f,%.2f",
				p.X,
				p.Y,
				p.Z,
				yaw,
				wall.size.X,
				wall.size.Z,
				wall.size.Y
			)
		)
	end
	return if #parts > 0 then table.concat(parts, ";") else nil
end

function EnemyRules.decodeOverfly(value: unknown): { Types.Overfly }
	local walls: { Types.Overfly } = {}
	if typeof(value) ~= "string" then
		return walls
	end
	for entry in string.gmatch(value, "[^;]+") do
		local n = {}
		for number in string.gmatch(entry, "[^,]+") do
			table.insert(n, tonumber(number) or 0)
		end
		if #n == 7 then
			table.insert(walls, {
				cframe = CFrame.new(n[1], n[2], n[3]) * CFrame.Angles(0, n[4], 0),
				size = Vector3.new(n[5], n[7], n[6]),
			})
		end
	end
	return walls
end

-- How much higher than Config.FLYING.height a flyer over floor point `ground` flies to clear `walls`: its feet
-- FLYING.overClear over a wall's roof above it, easing up over FLYING.overRamp studs before the wall.
function EnemyRules.overflyAt(walls: { Types.Overfly }?, ground: Vector3): number
	if not walls then
		return 0
	end
	local fly = Config.FLYING
	local extra = 0
	for _, wall in walls do
		local need = wall.cframe.Position.Y + fly.overClear - ground.Y - fly.height
		if need <= extra then
			continue
		end
		local at = wall.cframe:PointToObjectSpace(ground)
		local dx = math.max(0, math.abs(at.X) - wall.size.X / 2)
		local dz = math.max(0, math.abs(at.Z) - wall.size.Z / 2)
		local gap = math.sqrt(dx * dx + dz * dz)
		if gap < fly.overRamp then
			-- Smooth at both ends: it noses up, then levels off over the roof.
			local alpha = 1 - gap / fly.overRamp
			extra = math.max(extra, need * alpha * alpha * (3 - 2 * alpha))
		end
	end
	return extra
end

-- Where an airborne flyer is at `time`, from `ground`, its point on its air lane: Config.FLYING.height above it,
-- or on the way there over Config.FLYING.rise seconds from `liftFrom` (where it took off at `liftAt`); higher over
-- the Stone Walls in `walls` (overflyAt). Server and clients both use it.
function EnemyRules.lift(
	ground: Vector3,
	liftFrom: Vector3?,
	liftAt: number?,
	time: number,
	walls: { Types.Overfly }?
): Vector3
	local up = Vector3.new(0, Config.FLYING.height + EnemyRules.overflyAt(walls, ground), 0)
	if not liftFrom or not liftAt then
		return ground + up
	end
	local alpha = math.clamp((time - liftAt) / Config.FLYING.rise, 0, 1)
	-- Eases out: it leaps off the ground, then settles at its height.
	local eased = 1 - (1 - alpha) * (1 - alpha)
	return liftFrom:Lerp(ground, alpha) + up * eased
end

-- The route indices new ordinary enemies walk, from the Enemies folder's WalkRoutes attribute (or, with `air`,
-- the air lanes new flyers take, from AirRoutes).
function EnemyRules.walkRoutes(attributes: { [string]: unknown }, air: boolean?): { number }
	local list = {}
	local value = attributes[if air then EnemyRules.ATTR.AirRoutes else EnemyRules.ATTR.WalkRoutes]
	if typeof(value) == "string" then
		for index in string.gmatch(value, "%d+") do
			table.insert(list, tonumber(index) :: number)
		end
	end
	return list
end

-- The walk grid from FlowField.encode's attributes (the FlowField.FOLDER folder's), or nil until they are all
-- there. Just what knocks bounce off (EnemyField.walls).
function EnemyRules.readWalls(attributes: { [string]: unknown }): Types.WalkGrid?
	local min, cell, columns, rows, open =
		attributes.Min, attributes.Cell, attributes.Columns, attributes.Rows, attributes.Open
	if
		typeof(min) ~= "Vector3"
		or typeof(cell) ~= "number"
		or typeof(columns) ~= "number"
		or typeof(rows) ~= "number"
		or typeof(open) ~= "string"
		or #open ~= columns * rows
	then
		return nil
	end
	local cells: { [number]: true } = {}
	for i = 1, #open do
		if string.byte(open, i) == 49 then -- "1"
			cells[i] = true
		end
	end
	local height: { [number]: number } = {}
	for i in cells do
		height[i] = min.Y
	end
	local slope, below = {}, {}
	FlowField.readHeights(attributes, height, slope, below)
	return {
		min = min,
		cell = cell,
		columns = columns,
		rows = rows,
		open = cells,
		height = height,
		slope = slope,
		below = below,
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

-- The hunter tags (Types.EnemyTag) an enemy with `stats` has: Caster with spells, Ranged with a bow, Elite when
-- `elite`, Boss on a boss.
function EnemyRules.tags(stats: Types.EnemyStats, elite: boolean?): { [Types.EnemyTag]: true }
	local tags: { [Types.EnemyTag]: true } = {}
	if stats.spells then
		tags["Caster" :: Types.EnemyTag] = true
	end
	if stats.bow then
		tags["Ranged" :: Types.EnemyTag] = true
	end
	if elite then
		tags["Elite" :: Types.EnemyTag] = true
	end
	if stats.boss then
		tags["Boss" :: Types.EnemyTag] = true
	end
	if stats.flying then
		tags["Flying" :: Types.EnemyTag] = true
	end
	return tags
end

-- `stats` as an Elite's (Config.ELITE): bigger, more HP, reward and Core damage, and crowd-control resistance.
-- Server and clients both use it, so the body they size, pose and hit is the same.
function EnemyRules.elite(stats: Types.EnemyStats): Types.EnemyStats
	local elite = table.clone(stats)
	elite.size *= Config.ELITE.size
	elite.maxHp = math.floor(stats.maxHp * Config.ELITE.hp + 0.5)
	elite.reward *= Config.ELITE.coins
	elite.coreDamage *= Config.ELITE.coreDamage
	elite.ccResist = 1 - (1 - (stats.ccResist or 0)) * (1 - Config.ELITE.ccResist)
	return elite
end

-- Every Elite trait, in a fixed order (for rolling one).
EnemyRules.TRAITS = {} :: { Types.EliteTrait }
for trait in Config.ELITE_TRAITS do
	table.insert(EnemyRules.TRAITS, trait)
end
table.sort(EnemyRules.TRAITS)
table.freeze(EnemyRules.TRAITS)

-- `stats` as a Splitter's copy (Config.ELITE_TRAITS.Splitter): smaller and paying less. Server and clients both use it.
function EnemyRules.split(stats: Types.EnemyStats): Types.EnemyStats
	local trait = Config.ELITE_TRAITS["Splitter" :: Types.EliteTrait]
	local copy = table.clone(stats)
	copy.size *= trait.size or 1
	copy.reward *= trait.coins or 1
	return copy
end

-- The most a Regenerating Elite may heal to, as a share of its max HP, after dropping to `share`: the next of
-- `steps` equal steps above it (at 60% with 4 steps: 75%), and never above `cap`, the one it had.
function EnemyRules.regenCap(cap: number, share: number, steps: number): number
	return math.min(cap, (math.floor(share * steps) + 1) / steps, 1)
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

-- How far `point` is from the path across the ground.
-- With a `level`, only the stretches of path within FlowField.MAX_STEP + 1 of that height count (a floor cell
-- under a balcony's lane isn't on it).
function EnemyRules.gap(path: Types.EnemyPath, point: Vector3, level: number?): number
	local points = path.points
	local best = if level and math.abs(points[1].Y - level) > FlowField.MAX_STEP + 1
		then math.huge
		else flat(point - points[1]).Magnitude
	for i = 1, #points - 1 do
		local a, b = flat(points[i]), flat(points[i + 1])
		local segment = b - a
		local p = flat(point)
		local alpha = if segment.Magnitude > 1e-6
			then math.clamp((p - a):Dot(segment) / segment:Dot(segment), 0, 1)
			else 0
		if
			not (
				level
				and math.abs(points[i].Y + (points[i + 1].Y - points[i].Y) * alpha - level) > FlowField.MAX_STEP + 1
			)
		then
			best = math.min(best, (p - a:Lerp(b, alpha)).Magnitude)
		end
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

-- The floor's height at the first route's start (where there are no floor heights, the floor is flat there).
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

-- A knocked center keeps at most this share of a cell from walls, so big enemies still bounce down corridors
-- one cell wide.
local WALL_REACH = 0.45
-- How far a bounce leaves its wall, so the next leg starts outside it.
local WALL_GAP = 1e-3

-- The cell under `point` on the walk grid, as its column and row (either may be off the grid).
local function gridCoords(walls: Types.WalkGrid, point: Vector3): (number, number)
	local offset = point - walls.min
	return math.floor(offset.X / walls.cell) + 1, math.floor(offset.Z / walls.cell) + 1
end

local function cellCenter(walls: Types.WalkGrid, column: number, row: number): Vector3
	return walls.min + Vector3.new((column - 0.5) * walls.cell, 0, (row - 0.5) * walls.cell)
end

-- How far above or below a knocked body's floor a walk cell must be to stop it like a wall (a ledge).
local KNOCK_LEDGE = FlowField.MAX_STEP * 1.5

-- True when a knocked body on a floor at `level` can't be in the cell at (column, row): off the grid, under a
-- blocking defense, a ledge above or below it, or closed and not over a pit (enemies still fly and skid into
-- pits, whose floor may be missing).
local function solidCell(
	field: Types.EnemyField,
	walls: Types.WalkGrid,
	column: number,
	row: number,
	level: number
): boolean
	if column < 1 or row < 1 or column > walls.columns or row > walls.rows then
		return true
	end
	local i = column + (row - 1) * walls.columns
	if field.blocked and field.blocked[i] then
		return true
	end
	if walls.open[i] then
		local height = walls.height and walls.height[i]
		return height ~= nil and math.abs(height - level) > KNOCK_LEDGE
	end
	return EnemyRules.pitAt(field, cellCenter(walls, column, row)) == nil
end

-- Where the ground segment a -> b first brings a center of `radius` against a wall: how far along (0..1, more
-- than 1 when it doesn't), the wall's normal, or nil, and the walk cell hit (nil off the grid or without one). Walls are the solid walk cells (solidCell) grown by
-- `radius`, or without a walk grid the floor bounds. A segment that starts inside a wall (a body pressed against
-- a Barricade overlaps its grown cell) hits it at once through the nearest face when it heads deeper, and is let
-- out when it heads away.
local function hitWall(field: Types.EnemyField, a: Vector3, b: Vector3, radius: number): (number, Vector3?, number?)
	local delta = flat(b - a)
	local best, normal: Vector3? = math.huge, nil
	-- The cell `box` is testing, and the one hit.
	local current: number?, hit: number? = nil, nil
	local function box(lowX: number, highX: number, lowZ: number, highZ: number)
		if a.X > lowX and a.X < highX and a.Z > lowZ and a.Z < highZ then
			-- The face nearest the center.
			local depth = math.min(a.X - lowX, highX - a.X, a.Z - lowZ, highZ - a.Z)
			local face = if depth == a.X - lowX
				then Vector3.new(-1, 0, 0)
				elseif depth == highX - a.X then Vector3.new(1, 0, 0)
				elseif depth == a.Z - lowZ then Vector3.new(0, 0, -1)
				else Vector3.new(0, 0, 1)
			if delta:Dot(face) < 0 and 0 < best then
				best, normal, hit = 0, face, current
			end
			return
		end
		-- Slab test: when the segment is inside each axis's band, and the face it enters through last.
		local enter, leave, face: Vector3? = -math.huge, 1, nil
		if math.abs(delta.X) < 1e-9 then
			if a.X <= lowX or a.X >= highX then
				return
			end
		else
			local near, far = (lowX - a.X) / delta.X, (highX - a.X) / delta.X
			if near > far then
				near, far = far, near
			end
			if near > enter then
				enter, face = near, Vector3.new(-math.sign(delta.X), 0, 0)
			end
			leave = math.min(leave, far)
		end
		if math.abs(delta.Z) < 1e-9 then
			if a.Z <= lowZ or a.Z >= highZ then
				return
			end
		else
			local near, far = (lowZ - a.Z) / delta.Z, (highZ - a.Z) / delta.Z
			if near > far then
				near, far = far, near
			end
			if near > enter then
				enter, face = near, Vector3.new(0, 0, -math.sign(delta.Z))
			end
			leave = math.min(leave, far)
		end
		if face and enter >= 0 and enter < leave and enter < best then
			best, normal, hit = enter, face, current
		end
	end

	local walls = field.walls
	if not walls then
		-- Leaving the floor bounds: each side is the near face of a huge box.
		local far = 1e6
		box(-far, field.min.X + radius, -far, far)
		box(field.max.X - radius, far, -far, far)
		box(-far, far, -far, field.min.Z + radius)
		box(-far, far, field.max.Z - radius, far)
		return best, normal
	end
	local reach = if field.fullReach then radius else math.min(radius, walls.cell * WALL_REACH)
	local c1, r1 = gridCoords(walls, a:Min(b) - Vector3.one * (reach + walls.cell))
	local c2, r2 = gridCoords(walls, a:Max(b) + Vector3.one * (reach + walls.cell))
	-- One ring off the grid is enough: it walls the whole edge.
	for row = math.max(r1, 0), math.min(r2, walls.rows + 1) do
		for column = math.max(c1, 0), math.min(c2, walls.columns + 1) do
			if solidCell(field, walls, column, row, a.Y) then
				local onGrid = column >= 1 and row >= 1 and column <= walls.columns and row <= walls.rows
				current = if onGrid then column + (row - 1) * walls.columns else nil
				local low = walls.min
					+ Vector3.new((column - 1) * walls.cell - reach, 0, (row - 1) * walls.cell - reach)
				local size = walls.cell + 2 * reach
				box(low.X, low.X + size, low.Z, low.Z + size)
			end
		end
	end
	return best, normal, hit
end

-- Traces a flight (`friction` 0, for `duration` seconds) or a skid (slowing by `friction` until it stops) from
-- ground point `start` at server time `at` with horizontal `velocity`, bouncing off walls (hitWall) up to
-- `bounces` times; past that a wall stops it. Hitting one head-on at Config.KNOCK_SLAM_SPEED or more is a slam:
-- it stops there (the leg's `slam` is that speed). A field's propCells/slamSpeed/propKeep change that: props
-- always bounce, keeping propKeep, and other solids slam at its speed. Appends its legs to `legs` and returns where and when it ends
-- and the bounces left.
local function trace(
	field: Types.EnemyField,
	legs: { Types.KnockLeg },
	start: Vector3,
	velocity: Vector3,
	at: number,
	duration: number,
	friction: number,
	radius: number,
	bounces: number
): (Vector3, number, number)
	local endsAt = at + duration
	local bounce, slam: number? = false, nil
	while true do
		table.insert(legs, { at = at, start = start, velocity = velocity, bounce = bounce, slam = slam })
		local speed = velocity.Magnitude
		local time = if friction > 0 then speed / friction else endsAt - at
		if speed < 1e-3 or time <= 0 then
			return start, if friction > 0 then at else endsAt, bounces
		end
		local length = speed * time - friction * time * time / 2
		local direction = velocity / speed
		local alpha, normal, cell = hitWall(field, start, start + direction * length, radius)
		if not normal then
			return start + direction * length, at + time, bounces
		end
		local d = alpha * length
		local t = if friction > 0
			then (speed - math.sqrt(math.max(0, speed * speed - 2 * friction * d))) / friction
			else d / speed
		start = start + direction * d + normal * WALL_GAP
		at += t
		local hitVelocity = direction * (speed - friction * t)
		local impact = -hitVelocity:Dot(normal)
		local prop = cell ~= nil and field.propCells ~= nil and field.propCells[cell] == true
		if not prop and impact >= (field.slamSpeed or Config.KNOCK_SLAM_SPEED) then
			velocity, slam = Vector3.zero, impact
		elseif bounces > 0 then
			local keep = if prop then field.propKeep or Config.KNOCK_BOUNCE_KEEP else Config.KNOCK_BOUNCE_KEEP
			velocity = (hitVelocity - normal * 2 * hitVelocity:Dot(normal)) * keep
			bounces -= 1
		else
			velocity = Vector3.zero
		end
		bounce = true
	end
end

-- The leg of `legs` running at `now` (the first before it starts).
local function legAt(legs: { Types.KnockLeg }, now: number): Types.KnockLeg
	local leg = legs[1]
	for i = 2, #legs do
		if legs[i].at > now then
			break
		end
		leg = legs[i]
	end
	return leg
end

-- Walk-grid steps for `walkBack`: 8 ways, diagonals only past open corners.
local STEPS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } }

-- The way an enemy walks from `from` to `to`: straight when no wall is in the way, else through open walk cells
-- (fewest steps), cutting every corner it can see past. Ground points, `from` first and `to` last.
local function walkBack(field: Types.EnemyField, from: Vector3, to: Vector3): { Vector3 }
	local walls = field.walls
	local function clear(a: Vector3, b: Vector3): boolean
		return (hitWall(field, a, b, 0)) > 1
	end
	if not walls or clear(from, to) then
		return { from, to }
	end
	local columns = walls.columns
	local function free(column: number, row: number): boolean
		return not solidCell(field, walls, column, row, from.Y)
	end
	local fc, fr = gridCoords(walls, from)
	local tc, tr = gridCoords(walls, to)
	if not free(fc, fr) or not free(tc, tr) then
		return { from, to }
	end
	-- Breadth-first from `from`'s cell until `to`'s.
	local first, goal = fc + (fr - 1) * columns, tc + (tr - 1) * columns
	local cameFrom: { [number]: number } = { [first] = 0 }
	local queue, head = { first }, 1
	while head <= #queue and not cameFrom[goal] do
		local i = queue[head]
		head += 1
		local column, row = (i - 1) % columns + 1, (i - 1) // columns + 1
		for _, step in STEPS do
			local c, r = column + step[1], row + step[2]
			local n = c + (r - 1) * columns
			if
				free(c, r)
				and not cameFrom[n]
				and (step[1] == 0 or step[2] == 0 or (free(c, row) and free(column, r)))
			then
				cameFrom[n] = i
				table.insert(queue, n)
			end
		end
	end
	if not cameFrom[goal] then
		return { from, to }
	end
	local cells: { number } = {}
	local i = goal
	while i ~= 0 do
		table.insert(cells, 1, i)
		i = cameFrom[i]
	end
	-- From each point on, the furthest cell center still in sight (at least the next cell), until `to` is.
	local points = { from }
	local k = 1
	while k < #cells and not clear(points[#points], to) do
		local here = points[#points]
		local j = #cells
		while j > k + 1 do
			local c = cells[j]
			if clear(here, cellCenter(walls, (c - 1) % columns + 1, (c - 1) // columns + 1)) then
				break
			end
			j -= 1
		end
		local c = cells[j]
		local center = cellCenter(walls, (c - 1) % columns + 1, (c - 1) // columns + 1)
		table.insert(points, Vector3.new(center.X, from.Y, center.Z))
		k = j
	end
	table.insert(points, to)
	return points
end

-- Works out a whole knock: fly, land, skid, then walk back to `path` (the enemy's route), or drop into a pit
-- on the way (landing, skidding or walking back). Flight and skid bounce off walls and floor edges
-- (Config.KNOCK_BOUNCE_KEEP, Config.KNOCK_BOUNCES between them), or slam into one and stay pinned against it
-- for Config.KNOCK_SLAM_PIN, and the walk back goes around them. Server and clients both run this, so one set
-- of attributes describes the whole motion.
function EnemyRules.plan(
	field: Types.EnemyField,
	path: Types.EnemyPath,
	knock: Types.Knock,
	radius: number
): Types.KnockPlan
	local speed = knock.speed
	local ground = if field.walls then FlowField.heightAt(field.walls, knock.origin) else EnemyRules.groundY(field)
	local velocity = knock.velocity
	local airTime = dropTime(velocity.Y, knock.origin.Y - ground)
	local flight = {}
	local start = EnemyRules.clampBounds(field, Vector3.new(knock.origin.X, ground, knock.origin.Z), radius)
	local landing, landAt, bounces =
		trace(field, flight, start, flat(velocity), knock.at, airTime, 0, radius, Config.KNOCK_BOUNCES)
	local landVelocity = flight[#flight].velocity + Vector3.new(0, velocity.Y - Config.KNOCK_GRAVITY * airTime, 0)
	-- Stuck to a wall it slammed into, it slides down it and lands later.
	local slamAt: number?, slamHeight: number?, airEnd: number? = nil, nil, nil
	local slamSlide = field.slamSlide
	if slamSlide then
		for _, leg in flight do
			if leg.slam then
				slamAt, airEnd = leg.at, landAt
				slamHeight = ballistic(knock.origin, velocity, leg.at - knock.at).Y
				landAt = math.max(landAt, leg.at + slamSlide)
				break
			end
		end
	end

	local plan: Types.KnockPlan = {
		knock = knock,
		path = path,
		radius = radius,
		speed = speed,
		landAt = landAt,
		flight = flight,
		slide = { { at = landAt, start = landing, velocity = Vector3.zero, bounce = false } },
		returnAt = landAt,
		returnPath = { landing, landing },
		rejoinDistance = 0,
		pitted = false,
		endsAt = landAt,
		slamAt = slamAt,
		slamHeight = slamHeight,
		airEnd = airEnd,
	}
	local function fall(pit: Types.Pit, at: number, from: Vector3, fallVelocity: Vector3)
		plan.pit, plan.fallAt, plan.fallStart, plan.fallVelocity = pit, at, from, fallVelocity
		plan.pitted = true
		plan.returnAt = at
		plan.endsAt = at + dropTime(fallVelocity.Y, ground - pitBottom(pit))
	end

	local landedPit = EnemyRules.pitAt(field, landing)
	if landedPit then
		fall(landedPit, landAt, landing, landVelocity)
		return plan
	end

	local friction = Config.KNOCK_FRICTION
	local slide = {}
	local slideEnd, stopAt =
		trace(field, slide, landing, flat(landVelocity) * Config.KNOCK_SLIDE_KEEP, landAt, 0, friction, radius, bounces)
	plan.slide = slide
	for i, leg in slide do
		local legEnd = if slide[i + 1] then slide[i + 1].start else slideEnd
		local pit, alpha = pitEntry(field, leg.start, legEnd)
		local legSpeed = leg.velocity.Magnitude
		if pit and legSpeed > 1e-3 then
			local d = alpha * (legEnd - leg.start).Magnitude
			local t = (legSpeed - math.sqrt(math.max(0, legSpeed * legSpeed - 2 * friction * d))) / friction
			local direction = leg.velocity / legSpeed
			fall(pit, leg.at + t, leg.start + direction * d, direction * (legSpeed - friction * t))
			return plan
		end
	end
	slideEnd = EnemyRules.clampBounds(field, slideEnd, radius)
	if EnemyRules.slam(plan) then
		stopAt += Config.KNOCK_SLAM_PIN
	end
	plan.returnAt = stopAt
	plan.rejoinDistance = EnemyRules.closestDistance(path, slideEnd, knock.rejoinMax)
	local returnPath = walkBack(field, slideEnd, (EnemyRules.sample(path, plan.rejoinDistance)))
	plan.returnPath = returnPath
	local walked = 0
	for i = 1, #returnPath - 1 do
		local a, b = returnPath[i], returnPath[i + 1]
		local gap = flat(b - a).Magnitude
		local pit, alpha = pitEntry(field, a, b)
		if pit and gap > 1e-3 and speed > 0 then
			-- Walks into it on the way back: the Return phase runs until then.
			local at = stopAt + (walked + alpha * gap) / speed
			plan.pit, plan.fallAt, plan.fallStart, plan.fallVelocity =
				pit, at, a:Lerp(b, alpha), flat(b - a).Unit * speed
			plan.pitted = true
			plan.endsAt = at + dropTime(0, ground - pitBottom(pit))
			return plan
		end
		walked += gap
	end
	plan.endsAt = stopAt + if speed > 0 then walked / speed else 0
	return plan
end

-- `point` moved onto the walk floor under it (a ramp's slope), when the field knows the floor's heights.
local function onFloor(field: Types.EnemyField, point: Vector3): Vector3
	local walls = field.walls
	if walls and walls.height then
		return Vector3.new(point.X, FlowField.heightAt(walls, point), point.Z)
	end
	return point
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
		local airTime = (plan.airEnd or plan.landAt) - knock.at
		-- Whole turns only, so it lands upright. It keeps facing its launch, so a bounce sends it flying backwards.
		local turns = math.max(1, math.floor(airTime * TUMBLE_SPINS + 0.5))
		local leg = legAt(plan.flight, now)
		local point = leg.start + leg.velocity * math.max(0, now - leg.at)
		local slamAt, slamHeight = plan.slamAt, plan.slamHeight
		if slamAt and slamHeight and now >= slamAt then
			-- Stuck to the wall: turns upright over the first SLAM_UPRIGHT of the slide and slides down it, faster
			-- as it goes.
			local u = math.clamp((now - slamAt) / math.max(plan.landAt - slamAt, 1e-3), 0, 1)
			local ground = plan.slide[1].start.Y
			local stuck = 2 * math.pi * turns * (slamAt - knock.at) / airTime
			local upright = 2 * math.pi * math.floor(stuck / (2 * math.pi) + 0.5)
			local spin = stuck + (upright - stuck) * math.min(1, u / SLAM_UPRIGHT)
			point = Vector3.new(point.X, slamHeight + (ground - slamHeight) * u * u, point.Z)
			return EnemyRules.clampBounds(field, point, plan.radius), facing, "Air", spin
		end
		point = Vector3.new(point.X, ballistic(knock.origin, knock.velocity, t).Y, point.Z)
		return EnemyRules.clampBounds(field, point, plan.radius), facing, "Air", 2 * math.pi * turns * t / airTime
	end
	if now < plan.returnAt then
		local leg = legAt(plan.slide, now)
		local skidSpeed = leg.velocity.Magnitude
		local t = math.clamp(now - leg.at, 0, skidSpeed / Config.KNOCK_FRICTION)
		local direction = if skidSpeed > 1e-3 then leg.velocity / skidSpeed else facing
		local travelled = skidSpeed * t - Config.KNOCK_FRICTION * t * t / 2
		return onFloor(field, EnemyRules.clampBounds(field, leg.start + direction * travelled, plan.radius)),
			facing,
			"Slide",
			0
	end
	if now < plan.endsAt then
		local left = plan.speed * (now - plan.returnAt)
		local points = plan.returnPath
		for i = 1, #points - 1 do
			local toward = flat(points[i + 1] - points[i])
			local gap = toward.Magnitude
			if left < gap or i == #points - 1 then
				local alpha = if gap > 1e-3 then math.min(1, left / gap) else 1
				return onFloor(field, points[i]:Lerp(points[i + 1], alpha)),
					if gap > 1e-3 then toward.Unit else facing,
					"Return",
					0
			end
			left -= gap
		end
	end
	local distance = math.min(plan.rejoinDistance + plan.speed * (now - plan.endsAt), plan.path.length)
	local point, direction = EnemyRules.sample(plan.path, distance)
	return point, direction, "Walk", 0
end

-- Each wall bounce of `plan` before any fall (server time, ground point, and the impact speed of a slam), in
-- order.
function EnemyRules.bounces(plan: Types.KnockPlan): { { at: number, point: Vector3, slam: number? } }
	local list = {}
	for _, legs in { plan.flight, plan.slide } do
		for _, leg in legs do
			if leg.bounce and (not plan.fallAt or leg.at < plan.fallAt) then
				table.insert(list, { at = leg.at, point = leg.start, slam = leg.slam })
			end
		end
	end
	return list
end

-- When `plan` slams its enemy into a wall (before any fall) and how hard (studs per second), or nil.
function EnemyRules.slam(plan: Types.KnockPlan): (number?, number)
	for _, legs in { plan.flight, plan.slide } do
		for _, leg in legs do
			if leg.slam and (not plan.fallAt or leg.at < plan.fallAt) then
				return leg.at, leg.slam
			end
		end
	end
	return nil, 0
end

-- Damage a slam at `impact` studs per second deals (Config.KNOCK_SLAM_DAMAGE).
function EnemyRules.slamDamage(impact: number): number
	local damage = Config.KNOCK_SLAM_DAMAGE
	return math.min(damage.max, impact * damage.perSpeed)
end

-- Seconds into a leg at `speed` slowing by `friction` (0 = steady) when it has covered `distance`.
local function legTime(speed: number, friction: number, distance: number): number
	if friction <= 0 then
		return distance / speed
	end
	return (speed - math.sqrt(math.max(0, speed * speed - 2 * friction * distance))) / friction
end

-- When `plan`'s flight or skid first touches a wall or one of `others` (standing enemies: ground points and
-- radii), before any fall, or nil (Hook Crossbow's pull slam, WeaponStats.pullSlam). Enemies behind it don't count.
function EnemyRules.contactAt(plan: Types.KnockPlan, others: { { position: Vector3, radius: number } }): number?
	local stopAt = plan.fallAt or math.huge
	local legs: { { leg: Types.KnockLeg, friction: number } } = {}
	for _, leg in plan.flight do
		table.insert(legs, { leg = leg, friction = 0 })
	end
	for _, leg in plan.slide do
		table.insert(legs, { leg = leg, friction = Config.KNOCK_FRICTION })
	end
	local slideEnd = plan.fallStart or plan.returnPath[1]
	for i, entry in legs do
		local leg = entry.leg
		if leg.at >= stopAt then
			return nil
		end
		if leg.bounce then
			return leg.at
		end
		local speed = flat(leg.velocity).Magnitude
		local after = legs[i + 1]
		local legEnd = if after then after.leg.start else slideEnd
		local length = flat(legEnd - leg.start).Magnitude
		if speed > 1e-3 and length > 1e-3 then
			local direction = flat(leg.velocity) / speed
			local first: number? = nil
			for _, other in others do
				local offset = flat(other.position - leg.start)
				local along = offset:Dot(direction)
				local reach = plan.radius + other.radius
				local side = (offset - direction * along).Magnitude
				if along > 0 and side < reach then
					local touch = math.max(0, along - math.sqrt(reach * reach - side * side))
					if touch <= length and (not first or touch < first) then
						first = touch
					end
				end
			end
			if first then
				local at = leg.at + legTime(speed, entry.friction, first)
				return if at < stopAt then at else nil
			end
		end
	end
	return nil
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

-- Where a Ranged enemy (EnemyBow) standing at ground point `position` looses its arrows from: its bow, at the
-- height of its middle-upper body.
function EnemyRules.bowPoint(position: Vector3, size: number): Vector3
	return position + Vector3.new(0, size * 0.6, 0)
end

-- How far `point` is from the segment `a`-`b`.
function EnemyRules.segmentGap(a: Vector3, b: Vector3, point: Vector3): number
	local line = b - a
	local length = line:Dot(line)
	local t = if length > 0 then math.clamp((point - a):Dot(line) / length, 0, 1) else 0
	return (a + line * t - point).Magnitude
end

return EnemyRules

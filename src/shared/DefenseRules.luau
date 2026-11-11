--!strict
-- Pure trap and tower rules: effect zones, who is in them, which way hits launch and which enemy a tower picks.
-- Testable through MCP. Placed defenses carry their zone as BuildRules.ATTR Zone/ZoneSize/ZoneRound, and the
-- tags TAG (client visuals) and their kind ("Trap" or "Tower", server behavior).
local BuildRules = require(script.Parent.BuildRules)
local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

local DefenseRules = {}

DefenseRules.TAG = "Defense"

-- An enemy a defense could hit: its ground position, body radius, route distance left to the Core and HP,
-- whether it is the tower's prey (Mage Hunter, Boss Hunter; picked first) and whether it is Marked (picked next).
export type Candidate = {
	position: Vector3,
	radius: number,
	left: number,
	hp: number,
	marked: boolean?,
	prey: boolean?,
}

-- The smallest enemy's height: a zone must come down this close to the floor to hit anything.
local lowest = math.huge
for _, stats in Config.ENEMIES do
	lowest = math.min(lowest, stats.size)
end

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

-- The zone of `defense` placed at (x, z) on `grid`, turned `rotation` quarter turns, over the floor `groundAt`
-- gives under its footprint (the floor top at or under a point).
-- Towers and auras: a cylinder of radius `reach` around the defense, from the floor to Config.TOWER_ZONE_HEADROOM (plus its
-- `headroom`, Skyhunter) above it; a `frontZone` tower on a wall: that height, `reach` to each side and straight out,
-- so nothing behind the wall. Floor traps: `reach` to each side, Config.TRAP_FLOOR_ZONE_HEIGHT tall. Ceiling traps: `reach` to each
-- side, down to the floor. Wall traps: the footprint, `reach` straight out of the wall.
function DefenseRules.zone(
	grid: Types.Grid,
	defense: Types.DefenseStats,
	x: number,
	z: number,
	rotation: number,
	groundAt: (point: Vector3) -> number
): Types.Zone
	local footprint = BuildRules.footprintCFrame(grid, x, z, defense.size, rotation)
	local groundY = groundAt(footprint.Position)
	local across = defense.reach * 2
	if defense.kind == "Tower" or defense.kind == "Aura" or defense.kind == "Summon" then
		local center = footprint.Position
		local low = groundY - 1
		local high = math.max(center.Y, groundY) + Config.TOWER_ZONE_HEADROOM + (defense.headroom or 0)
		if defense.frontZone and grid.surface == "Wall" then
			local out = flat(footprint.UpVector).Unit
			local middle = Vector3.new(center.X, (low + high) / 2, center.Z) + out * (defense.reach / 2)
			return {
				cframe = CFrame.lookAt(middle, middle + out),
				size = Vector3.new(across, high - low, defense.reach),
				round = false,
			}
		end
		return {
			cframe = CFrame.new(center.X, (low + high) / 2, center.Z),
			size = Vector3.new(across, high - low, across),
			round = true,
		}
	end
	local depth, width = Config.TRAP_FLOOR_ZONE_HEIGHT, across
	if grid.surface == "Ceiling" then
		depth = math.max(1, footprint.Position.Y - groundY)
	elseif grid.surface == "Wall" then
		depth, width = defense.reach, defense.size * Config.GRID_CELL_SIZE
	end
	return {
		cframe = footprint * CFrame.new(0, depth / 2, 0),
		size = Vector3.new(width, depth, width),
		round = false,
	}
end

-- True when a ball of `radius` centered at `center` touches the zone.
function DefenseRules.touches(zone: Types.Zone, center: Vector3, radius: number): boolean
	local point = zone.cframe:PointToObjectSpace(center)
	local half = zone.size / 2
	if zone.round then
		return Vector2.new(point.X, point.Z).Magnitude <= half.X + radius and math.abs(point.Y) <= half.Y + radius
	end
	local closest = Vector3.new(
		math.clamp(point.X, -half.X, half.X),
		math.clamp(point.Y, -half.Y, half.Y),
		math.clamp(point.Z, -half.Z, half.Z)
	)
	return (point - closest).Magnitude <= radius
end

-- True when an enemy standing at ground `position` with body `radius` touches the zone.
function DefenseRules.contains(zone: Types.Zone, position: Vector3, radius: number): boolean
	return DefenseRules.touches(zone, position + Vector3.new(0, radius, 0), radius)
end

-- How far a defense body (`cframe`, `size`) is from an enemy at ground `position` whose body is `height` tall:
-- the ground distance from the enemy's middle to the body's nearest point, and that point's height above its feet.
function DefenseRules.bodyGap(cframe: CFrame, size: Vector3, position: Vector3, height: number): (number, number)
	local probe = cframe:PointToObjectSpace(position + Vector3.new(0, height / 2, 0))
	local half = size / 2
	local nearest = cframe:PointToWorldSpace(
		Vector3.new(
			math.clamp(probe.X, -half.X, half.X),
			math.clamp(probe.Y, -half.Y, half.Y),
			math.clamp(probe.Z, -half.Z, half.Z)
		)
	)
	local offset = nearest - position
	return flat(offset).Magnitude, offset.Y
end

-- True when the zone comes low enough to touch the smallest enemy on a floor at `groundY`.
function DefenseRules.reachesGround(zone: Types.Zone, groundY: number): boolean
	local cframe, half = zone.cframe, zone.size / 2
	local drop = math.abs(cframe.RightVector.Y) * half.X
		+ math.abs(cframe.UpVector.Y) * half.Y
		+ math.abs(cframe.LookVector.Y) * half.Z
	return cframe.Position.Y - drop <= groundY + lowest
end

-- The launch that skids an enemy at `position` along the ground to a stop at `center`, no faster than `speed`.
function DefenseRules.skidTo(position: Vector3, center: Vector3, speed: number): Vector3
	local offset = flat(center - position)
	local gap = offset.Magnitude
	if gap < 1e-3 then
		return Vector3.zero
	end
	return offset.Unit * math.min(speed, math.sqrt(2 * Config.KNOCK_FRICTION * gap) / Config.KNOCK_SLIDE_KEEP)
end

-- Launch velocity for an enemy at ground `position` hit by `defense`, whose body has `body` (BuildRules.bodyOf:
-- LookVector = its arrow, UpVector = out of its surface).
function DefenseRules.pushVelocity(
	defense: Types.DefenseStats,
	body: CFrame,
	zone: Types.Zone,
	position: Vector3
): Vector3
	local direction = Vector3.zero
	if defense.push == "Facing" then
		direction = flat(body.LookVector)
	elseif defense.push == "Outward" then
		direction = flat(body.UpVector)
	elseif defense.push == "Radial" then
		direction = flat(position - zone.cframe.Position)
		if direction.Magnitude < 1e-3 then
			direction = flat(body.LookVector)
		end
	elseif defense.push == "Inward" then
		-- Weaker the further out: up to `pullFalloff` of the pull lost at the edge of its reach.
		local gap = flat(zone.cframe.Position - position).Magnitude
		local falloff = (defense.pullFalloff or 0) * math.clamp(gap / math.max(defense.reach, 1), 0, 1)
		return DefenseRules.skidTo(position, zone.cframe.Position, defense.knockback * (1 - falloff))
	else
		return Vector3.zero
	end
	direction = if direction.Magnitude > 1e-3 then direction.Unit else Vector3.zero
	return direction * defense.knockback + Vector3.new(0, defense.lift, 0)
end

-- True when an enemy with body `radius` counts as large (Config.LARGE_ENEMY_SIZE).
function DefenseRules.isLarge(radius: number): boolean
	return radius * 2 >= Config.LARGE_ENEMY_SIZE
end

-- The indices of the (at most) `count` ground `positions` nearest `center` across the ground, nearest first.
-- With `first` (true for the indices to put ahead), those come before the rest, nearest first among themselves.
function DefenseRules.nearest(
	positions: { Vector3 },
	center: Vector3,
	count: number,
	first: { [number]: boolean }?
): { number }
	local order = {}
	for i in positions do
		table.insert(order, i)
	end
	local ahead = first or {}
	table.sort(order, function(a, b)
		if (ahead[a] == true) ~= (ahead[b] == true) then
			return ahead[a] == true
		end
		local gapA, gapB = flat(positions[a] - center).Magnitude, flat(positions[b] - center).Magnitude
		return if gapA == gapB then a < b else gapA < gapB
	end)
	for i = #order, count + 1, -1 do
		order[i] = nil
	end
	return order
end

-- The index of the candidate a tower at `from` attacks with `mode`, or nil when there are none. Prey come
-- first, then Marked candidates, then the best by `mode`. Ties go to the earlier candidate.
function DefenseRules.pickTarget(candidates: { Candidate }, mode: Types.TargetMode, from: Vector3): number?
	local best: number?, bestRank, bestScore = nil, -1, -math.huge
	for i, candidate in candidates do
		local rank = (if candidate.prey then 2 else 0) + (if candidate.marked then 1 else 0)
		local score = if mode == "Strongest"
			then candidate.hp
			elseif mode == "Closest" then -flat(candidate.position - from).Magnitude
			else -candidate.left
		if rank > bestRank or (rank == bestRank and score > bestScore) then
			best, bestRank, bestScore = i, rank, score
		end
	end
	return best
end

-- The indices of the (at most) `count` candidates a tower at `from` attacks with `mode`, best first.
function DefenseRules.pickTargets(
	candidates: { Candidate },
	mode: Types.TargetMode,
	from: Vector3,
	count: number
): { number }
	local left, indices, picked = {}, {}, {}
	for i, candidate in candidates do
		table.insert(left, candidate)
		table.insert(indices, i)
	end
	while #picked < count do
		local pick = DefenseRules.pickTarget(left, mode, from)
		if not pick then
			break
		end
		table.insert(picked, indices[pick])
		table.remove(left, pick)
		table.remove(indices, pick)
	end
	return picked
end

-- The candidates a shot from `from` at candidate `target` goes on through (`pierce`): up to `count` whose bodies
-- (ignoring height) lie on the line past the target, at most Config.PIERCE_REACH studs further, nearest first.
function DefenseRules.pierce(candidates: { Candidate }, target: number, from: Vector3, count: number): { number }
	local start = candidates[target].position
	local line = Vector3.new(start.X - from.X, 0, start.Z - from.Z)
	if count <= 0 or line.Magnitude < 1e-3 then
		return {}
	end
	line = line.Unit
	local found: { { index: number, ahead: number } } = {}
	for i, candidate in candidates do
		local offset = Vector3.new(candidate.position.X - start.X, 0, candidate.position.Z - start.Z)
		local ahead = offset:Dot(line)
		local side = (offset - line * ahead).Magnitude
		if i ~= target and ahead > 0 and ahead <= Config.PIERCE_REACH and side <= candidate.radius + 1 then
			table.insert(found, { index = i, ahead = ahead })
		end
	end
	table.sort(found, function(a, b)
		return a.ahead < b.ahead
	end)
	local picked = {}
	for i = 1, math.min(count, #found) do
		table.insert(picked, found[i].index)
	end
	return picked
end

-- Where a flat move from `from` to `to` first meets something, and that surface's normal; nil if nothing is in
-- the way. Ricochet towers pass the arena's walls and the Barricades (Tower).
export type WallCast = (from: Vector3, to: Vector3) -> (Vector3?, Vector3?)

-- `direction` mirrored off a surface with `normal`, kept flat (nil when the normal is flat-less: a floor).
function DefenseRules.reflect(direction: Vector3, normal: Vector3): Vector3?
	local n = flat(normal)
	if n.Magnitude < 1e-3 then
		return nil
	end
	n = n.Unit
	local out = flat(direction - n * 2 * direction:Dot(n))
	return if out.Magnitude > 1e-3 then out.Unit else nil
end

-- Where the flat segment `a`-`b` enters the box `cframe`/`size` (its height ignored), as a share of the way
-- (0-1), and the face's normal; nil if it misses or starts inside.
function DefenseRules.boxHit(a: Vector3, b: Vector3, cframe: CFrame, size: Vector3): (number?, Vector3?)
	local la, lb = cframe:PointToObjectSpace(a), cframe:PointToObjectSpace(b)
	local half = size / 2
	local enter, leave, axis, sign = 0, 1, "", 0
	for _, key in { "X", "Z" } do
		local p = if key == "X" then la.X else la.Z
		local d = (if key == "X" then lb.X else lb.Z) - p
		local h = if key == "X" then half.X else half.Z
		if math.abs(d) < 1e-6 then
			if p < -h or p > h then
				return nil
			end
		else
			local t1, t2 = (-h - p) / d, (h - p) / d
			local s = -1
			if t1 > t2 then
				t1, t2, s = t2, t1, 1
			end
			if t1 > enter then
				enter, axis, sign = t1, key, s
			end
			leave = math.min(leave, t2)
			if enter > leave then
				return nil
			end
		end
	end
	if axis == "" then
		return nil
	end
	local localNormal = if axis == "X" then Vector3.new(sign, 0, 0) else Vector3.new(0, 0, sign)
	return enter, cframe:VectorToWorldSpace(localNormal)
end

-- A Ricochet ball's legs (from, to point pairs): straight from `from` along flat `direction` until `cast` meets
-- a wall (stopping `radius` short of it) or `reach` studs pass, then mirrored off it, `bounces` times at most.
-- Returns the legs and the direction it was going at the end (for Split Shot's fragments).
function DefenseRules.ricochetLegs(
	from: Vector3,
	direction: Vector3,
	bounces: number,
	reach: number,
	radius: number,
	cast: WallCast
): ({ { Vector3 } }, Vector3, boolean)
	local legs: { { Vector3 } } = {}
	local at, heading = from, flat(direction)
	heading = if heading.Magnitude > 1e-3 then heading.Unit else Vector3.new(0, 0, -1)
	local walled = false
	for _ = 0, bounces do
		local hit, normal = cast(at, at + heading * reach)
		if not hit or not normal then
			table.insert(legs, { at, at + heading * reach })
			walled = false
			break
		end
		local stop = Vector3.new(hit.X, at.Y, hit.Z) - heading * radius
		if (stop - at):Dot(heading) < 0 then
			stop = at
		end
		table.insert(legs, { at, stop })
		walled = true
		local mirrored = DefenseRules.reflect(heading, normal)
		if not mirrored then
			break
		end
		at, heading = stop, mirrored
	end
	return legs, heading, walled
end

-- Split Shot: `count` fragments from `at`, fanned `spread` degrees in all around flat `direction`, each flying
-- straight until `cast` meets a wall or `reach` studs pass.
function DefenseRules.splitLegs(
	at: Vector3,
	direction: Vector3,
	count: number,
	spread: number,
	reach: number,
	radius: number,
	cast: WallCast
): { { Vector3 } }
	local legs = {}
	for i = 1, count do
		local angle = if count > 1 then math.rad(spread) * ((i - 1) / (count - 1) - 0.5) else 0
		local heading = CFrame.Angles(0, angle, 0):VectorToWorldSpace(direction)
		local hit = cast(at, at + heading * reach)
		local stop = if hit then Vector3.new(hit.X, at.Y, hit.Z) - heading * radius else at + heading * reach
		if (stop - at):Dot(heading) > 0 then
			table.insert(legs, { at, stop })
		end
	end
	return legs
end

-- A hopping ball's hops along a leg `length` long, as {start, length, height} (studs along the leg): the first
-- `height` high and `hopLength` long, each next Config.RICOCHET.hopDecay as high and as long as a thrown ball's
-- (the square root of that), until one would be under Config.RICOCHET.hopMin; then it rolls. A leg too short for
-- them all squeezes them in, lower too.
export type Hop = { start: number, length: number, height: number }
function DefenseRules.hops(length: number, height: number, hopLength: number): { Hop }
	local list: { Hop } = {}
	local decay = Config.RICOCHET.hopDecay
	local h, l, total = height, hopLength, 0
	while h >= Config.RICOCHET.hopMin and l > 0 and #list < 16 do
		table.insert(list, { start = total, length = l, height = h })
		total += l
		h *= decay
		l *= math.sqrt(decay)
	end
	if total > length and total > 0 then
		local squeeze = length / total
		for _, hop in list do
			hop.start *= squeeze
			hop.length *= squeeze
			hop.height *= squeeze
		end
	end
	return list
end

-- How high (studs) a hopping ball is `along` studs into its leg with `hops` (DefenseRules.hops): on a parabola
-- within a hop, on the floor between and after them.
function DefenseRules.hopHeight(along: number, hops: { Hop }): number
	for _, hop in hops do
		local u = (along - hop.start) / hop.length
		if u >= 0 and u <= 1 then
			return hop.height * 4 * u * (1 - u)
		end
	end
	return 0
end

-- Each of a ball's `legs`' hops (DefenseRules.hops): none on the first (it flies straight out), or without
-- `ballHop`. Clients and the server share it.
function DefenseRules.legHops(legs: { { Vector3 } }, stats: Types.DefenseStats): { { Hop } }
	local result = {}
	for i, leg in legs do
		local height = stats.ballHop
		result[i] = if i > 1 and height
			then DefenseRules.hops((leg[2] - leg[1]).Magnitude, height, stats.hopLength or height * 2)
			else {}
	end
	return result
end

-- When each of a ball's legs starts, in seconds after it sets off at `speed`: one after another, but a leg
-- starting where the one before started (Split Shot's fragments) leaves with it. Clients and the server share it.
function DefenseRules.legStarts(legs: { { Vector3 } }, speed: number): { number }
	local starts = {}
	local clock = 0
	for i, leg in legs do
		local before = legs[i - 1]
		if before and (leg[1] - before[1]).Magnitude < 0.2 then
			starts[i] = starts[i - 1]
		else
			starts[i] = clock
		end
		clock = starts[i] + (leg[2] - leg[1]).Magnitude / speed
	end
	return starts
end

-- `stats` with its hit scaled to `share`: damage and launch (a bounce's falloff).
function DefenseRules.scaled(stats: Types.DefenseStats, share: number): Types.DefenseStats
	local result = table.clone(stats)
	result.damage *= share
	result.knockback *= share
	result.lift *= share
	return result
end

-- The launch that pulls an enemy at `position` straight toward `center` at `speed` (Magnet Core).
function DefenseRules.pull(position: Vector3, center: Vector3, speed: number): Vector3
	local direction = flat(center - position)
	return if direction.Magnitude > 1e-3 then direction.Unit * speed else Vector3.zero
end

-- The hops a chain makes from candidate `start`: each eligible candidate whose body gap (ignoring height) to an
-- already reached one is at most `range`, nearest hops first. Returns {to, from} index pairs in the order reached.
function DefenseRules.chain(
	candidates: { Candidate },
	start: number,
	range: number,
	eligible: { boolean }
): { { number } }
	local hops = {}
	local reached = { [start] = true }
	local frontier = { start }
	while #frontier > 0 do
		local nextFrontier = {}
		for _, from in frontier do
			local a = candidates[from]
			local found = {}
			for i, b in candidates do
				local gap = flat(b.position - a.position).Magnitude - a.radius - b.radius
				if not reached[i] and eligible[i] and gap <= range then
					table.insert(found, { i, gap })
				end
			end
			table.sort(found, function(x, y)
				return x[2] < y[2]
			end)
			for _, entry in found do
				local i = entry[1]
				if not reached[i] then
					reached[i] = true
					table.insert(hops, { i, from })
					table.insert(nextFrontier, i)
				end
			end
		end
		frontier = nextFrontier
	end
	return hops
end

-- A chain's jumps (from, to point pairs) as one string attribute, and back. Bad input decodes to no jumps.
function DefenseRules.encodeChain(jumps: { { Vector3 } }): string
	local parts = {}
	for _, jump in jumps do
		local a, b = jump[1], jump[2]
		table.insert(parts, string.format("%.1f,%.1f,%.1f,%.1f,%.1f,%.1f", a.X, a.Y, a.Z, b.X, b.Y, b.Z))
	end
	return table.concat(parts, ";")
end

function DefenseRules.decodeChain(value: unknown): { { Vector3 } }
	local jumps = {}
	if typeof(value) ~= "string" then
		return jumps
	end
	for part in string.gmatch(value, "[^;]+") do
		local n = {}
		for number in string.gmatch(part, "[^,]+") do
			table.insert(n, tonumber(number))
		end
		if #n == 6 then
			table.insert(jumps, { Vector3.new(n[1], n[2], n[3]), Vector3.new(n[4], n[5], n[6]) })
		end
	end
	return jumps
end

-- A placed defense's zone from its attributes (`model:GetAttributes()`), or nil if they are missing.
function DefenseRules.readZone(attributes: { [string]: unknown }): Types.Zone?
	local ATTR = BuildRules.ATTR
	local cframe, size = attributes[ATTR.Zone], attributes[ATTR.ZoneSize]
	if typeof(cframe) ~= "CFrame" or typeof(size) ~= "Vector3" then
		return nil
	end
	return { cframe = cframe, size = size, round = attributes[ATTR.ZoneRound] == true }
end

return DefenseRules

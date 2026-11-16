--!strict
-- Pure trap and tower rules: effect zones, who is in them, which way hits launch and which enemy a tower picks.
-- Testable through MCP. Placed defenses carry their zone as BuildRules.ATTR Zone/ZoneSize/ZoneRound, and the
-- tags TAG (client visuals) and their kind ("Trap" or "Tower", server behavior).
local BuildRules = require(script.Parent.BuildRules)
local Config = require(script.Parent.Config)
local EnemyRules = require(script.Parent.EnemyRules)
local FlowField = require(script.Parent.FlowField)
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
-- `headroom`, Skyhunter) above it; a tower on a wall: that height, `reach` to each side and straight out, so
-- nothing behind the wall. Floor traps: `reach` to each side, Config.TRAP_FLOOR_ZONE_HEIGHT tall. Ceiling traps: `reach` to each
-- side, down to the floor. Wall traps: the footprint (plus `zonePad` cells round it), `reach` straight out of the wall.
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
		if defense.kind == "Tower" and grid.surface == "Wall" then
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
		depth, width = defense.reach, (defense.size + 2 * (defense.zonePad or 0)) * Config.GRID_CELL_SIZE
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

-- What a hopping ball (`ballHop`) rolls on under `point`: the top of the floor at or just under height `y` (nil
-- off every floor), and the pit there, if any (it falls in). See DefenseRules.ballGround.
export type BallGround = (point: Vector3, y: number) -> (number?, Types.Pit?)

local function pitHolds(pit: Types.Pit, point: Vector3): boolean
	local l = pit.cframe:PointToObjectSpace(point)
	return math.abs(l.X) <= pit.size.X / 2 and math.abs(l.Z) <= pit.size.Z / 2
end

-- The BallGround over the walk grid `walls` (FlowField; nil = no floors known) and the arena's `pits`. Clients and
-- the server build it from the same replicated attributes (EnemyRules.readWalls, readField), so balls agree.
function DefenseRules.ballGround(walls: Types.WalkGrid?, pits: { Types.Pit }): BallGround
	return function(point: Vector3, y: number): (number?, Types.Pit?)
		for _, pit in pits do
			if pitHolds(pit, point) then
				return nil, pit
			end
		end
		if not walls then
			return nil, nil
		end
		local i = FlowField.cellAt(walls, point)
		if not (i and walls.height and walls.height[i]) then
			return nil, nil
		end
		return FlowField.groundBelow(walls, Vector3.new(point.X, y, point.Z)), nil
	end
end

-- The arena's BallGround, read once from ReplicatedStorage's walk grid (FlowField.FOLDER) and Enemies folders
-- (the map never changes in a match); flat and pitless until both are there.
local readGround: BallGround? = nil
function DefenseRules.arenaBallGround(): BallGround
	if readGround then
		return readGround
	end
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local walk = ReplicatedStorage:FindFirstChild(FlowField.FOLDER)
	local enemies = ReplicatedStorage:FindFirstChild(EnemyRules.FOLDER)
	local walls = if walk then EnemyRules.readWalls(walk:GetAttributes()) else nil
	local ground =
		DefenseRules.ballGround(walls, if enemies then EnemyRules.readField(enemies:GetAttributes()).pits else {})
	if walls and enemies then
		readGround = ground
	end
	return ground
end

-- The top of a pit's volume (the floor round it) and its bottom.
function DefenseRules.pitTop(pit: Types.Pit): number
	return pit.cframe.Position.Y + pit.size.Y / 2
end
local function pitBottom(pit: Types.Pit): number
	return pit.cframe.Position.Y - pit.size.Y / 2
end

-- Studs between a ball track's height samples.
local TRACK_STEP = 0.25

-- A hopping ball's way along one leg (DefenseRules.ballTracks): its centre's height every `step` studs along the
-- leg (ys[1] at its start), how far it gets (`length`, flat studs: short of the leg's end when it drops into a pit,
-- `pitted`), where it touches down (`at` studs along, falling from `height` studs above) and, on the first leg,
-- how far it flies straight out of the barrel before its first touchdown (`flight`).
export type Track = {
	step: number,
	ys: { number },
	length: number,
	pitted: boolean,
	landings: { { at: number, height: number } },
	flight: number,
}

-- A leg's flat length (balls travel at a flat speed).
function DefenseRules.legLength(leg: { Vector3 }): number
	return flat(leg[2] - leg[1]).Magnitude
end

-- The tracks of a hopping ball (`ballHop`) along `legs` over `ground`, faked but consistent physics: the first leg
-- flies straight from legs[1][1] along the line to legs[1][2] (aimed at its target's feet) until it meets the
-- floor; each wall bounce after kicks it up `ballHop` high. In the air it falls with the gravity that makes a
-- `ballHop` high hop `hopLength` long; landing it bounces back up Config.RICOCHET.hopDecay as high, rolling once
-- that is under hopMin. Rolling it follows the floor up ramps and steps and drops off ledges; over a pit it falls
-- in and is gone (the tracks end there). Clients and the server share it.
function DefenseRules.ballTracks(legs: { { Vector3 } }, stats: Types.DefenseStats, ground: BallGround): { Track }
	local tracks: { Track } = {}
	local first = legs[1]
	if not first then
		return tracks
	end
	local radius = Config.RICOCHET.ballSize * stats.size / 2
	local hop = math.max(stats.ballHop or 0, 0.05)
	local span = math.max(stats.hopLength or hop * 2, 0.1)
	-- Gravity per stud travelled, squared (the speed is flat and steady, so time never enters).
	local gravity = 8 * hop / (span * span)
	local kick = math.sqrt(2 * gravity * hop)
	local keep = math.sqrt(Config.RICOCHET.hopDecay)
	local y, rise, rolling = first[1].Y, 0, false
	local lastFloor: number? = nil
	local starts: { { y: number, rise: number, rolling: boolean, lastFloor: number? } } = {}
	for i, leg in legs do
		local before = legs[i - 1]
		if before and (leg[1] - before[1]).Magnitude < 0.2 then
			-- Split Shot's fragments leave together, as the one before did.
			local was = starts[i - 1]
			y, rise, rolling, lastFloor = was.y, was.rise, was.rolling, was.lastFloor
		elseif i > 1 then
			rise, rolling = math.max(rise, kick), false
		end
		starts[i] = { y = y, rise = rise, rolling = rolling, lastFloor = lastFloor }
		local length = DefenseRules.legLength(leg)
		local heading = if length > 1e-3 then flat(leg[2] - leg[1]) / length else Vector3.zero
		-- The first leg's straight flight, as height per stud (only downward: up, it simply falls).
		local straight: number? = nil
		if i == 1 and length > 1e-3 then
			local slope = (leg[2].Y - leg[1].Y) / length
			if slope < 0 then
				straight = slope
			else
				rise = slope
			end
		end
		local track: Track =
			{ step = TRACK_STEP, ys = { y }, length = length, pitted = false, landings = {}, flight = 0 }
		local function land(base: number, at: number)
			local height = rise * rise / (2 * gravity)
			table.insert(track.landings, { at = at, height = math.max(height, y - radius - base) })
			y = base + radius
			local out = keep * math.abs(rise)
			if out * out / (2 * gravity) < Config.RICOCHET.hopMin then
				rise, rolling = 0, true
			else
				rise = out
			end
		end
		local along = 0
		while along < length - 1e-6 do
			local step = math.min(TRACK_STEP, length - along)
			along += step
			local point = leg[1] + heading * along
			local floor, pit = ground(point, y)
			if floor then
				lastFloor = floor
			end
			local base = if pit then pitBottom(pit) else floor or lastFloor or (y - radius)
			if straight then
				y += straight * step
				if y - radius <= base then
					track.flight = along
					rise, straight = straight, nil
					land(base, along)
				end
			elseif rolling then
				if base + radius < y - step then
					rolling, rise = false, 0
				else
					y = base + radius
				end
			end
			if not straight and not rolling then
				local was = rise
				rise -= gravity * step
				y += (was + rise) / 2 * step
				if y - radius <= base then
					land(base, along)
				end
			end
			if step < TRACK_STEP then
				-- The leg's last, short step: keep samples evenly spaced by stretching it onto the grid.
				if step > 0.01 then
					local last = track.ys[#track.ys]
					table.insert(track.ys, last + (y - last) * TRACK_STEP / step)
				end
			else
				table.insert(track.ys, y)
			end
			-- Wholly below the floor at the pit's edge: it's gone.
			if pit and y + radius < (lastFloor or DefenseRules.pitTop(pit)) then
				track.pitted, track.length = true, along
				break
			end
		end
		tracks[i] = track
		if track.pitted then
			break
		end
	end
	return tracks
end

-- A hopping ball's centre height `along` studs into a leg with `track` (DefenseRules.ballTracks).
function DefenseRules.trackY(track: Track, along: number): number
	local ys = track.ys
	local u = math.clamp(along, 0, track.length) / track.step
	local k = math.floor(u)
	local a, b = ys[k + 1] or ys[#ys], ys[k + 2] or ys[#ys]
	return a + (b - a) * (u - k)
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
		clock = starts[i] + DefenseRules.legLength(leg) / speed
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

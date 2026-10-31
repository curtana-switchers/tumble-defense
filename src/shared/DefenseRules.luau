--!strict
-- Pure trap and tower rules: effect zones, who is in them, which way hits launch and which enemy a tower picks.
-- Testable through MCP. Placed defenses carry their zone as BuildRules.ATTR Zone/ZoneSize/ZoneRound, and the
-- tags TAG (client visuals) and their kind ("Trap" or "Tower", server behavior).
local BuildRules = require(script.Parent.BuildRules)
local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

local DefenseRules = {}

DefenseRules.TAG = "Defense"

-- An enemy a defense could hit: its ground position, body radius, path progress and HP.
export type Candidate = { position: Vector3, radius: number, progress: number, hp: number }

-- The smallest enemy's height: a zone must come down this close to the floor to hit anything.
local lowest = math.huge
for _, stats in Config.ENEMIES do
	lowest = math.min(lowest, stats.size)
end

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

-- The zone of `defense` placed at (x, z) on `grid`, turned `rotation` quarter turns, over a floor at `groundY`.
-- Towers: a cylinder of radius `reach` around the defense, from the floor to Config.TOWER_ZONE_HEADROOM above
-- it. Floor traps: `reach` to each side, Config.TRAP_FLOOR_ZONE_HEIGHT tall. Ceiling traps: `reach` to each
-- side, down to the floor. Wall traps: the footprint, `reach` straight out of the wall.
function DefenseRules.zone(
	grid: Types.Grid,
	defense: Types.DefenseStats,
	x: number,
	z: number,
	rotation: number,
	groundY: number
): Types.Zone
	local footprint = BuildRules.footprintCFrame(grid, x, z, defense.size, rotation)
	local across = defense.reach * 2
	if defense.kind == "Tower" then
		local center = footprint.Position
		local low, high = groundY - 1, math.max(center.Y, groundY) + Config.TOWER_ZONE_HEADROOM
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

-- True when the zone comes low enough to touch the smallest enemy on a floor at `groundY`.
function DefenseRules.reachesGround(zone: Types.Zone, groundY: number): boolean
	local cframe, half = zone.cframe, zone.size / 2
	local drop = math.abs(cframe.RightVector.Y) * half.X
		+ math.abs(cframe.UpVector.Y) * half.Y
		+ math.abs(cframe.LookVector.Y) * half.Z
	return cframe.Position.Y - drop <= groundY + lowest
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
	else
		return Vector3.zero
	end
	direction = if direction.Magnitude > 1e-3 then direction.Unit else Vector3.zero
	return direction * defense.knockback + Vector3.new(0, defense.lift, 0)
end

-- The index of the candidate a tower at `from` attacks with `mode`, or nil when there are none. Ties go to the
-- earlier candidate.
function DefenseRules.pickTarget(candidates: { Candidate }, mode: Types.TargetMode, from: Vector3): number?
	local best: number?, bestScore = nil, -math.huge
	for i, candidate in candidates do
		local score = if mode == "Strongest"
			then candidate.hp
			elseif mode == "Closest" then -flat(candidate.position - from).Magnitude
			else candidate.progress
		if score > bestScore then
			best, bestScore = i, score
		end
	end
	return best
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

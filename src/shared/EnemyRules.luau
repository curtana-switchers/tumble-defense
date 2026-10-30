--!strict
-- Pure enemy movement rules plus the names EnemyService uses for clients. Testable through MCP.
-- Enemies have no server parts: each is a tagged Folder in ReplicatedStorage.Enemies whose attributes
-- describe its motion. Server and clients both compute positions from those with `distanceAt` and `sample`.
local Types = require(script.Parent.Types)

local EnemyRules = {}

EnemyRules.FOLDER = "Enemies"
EnemyRules.TAG = "Enemy"

-- Each enemy Folder: Kind, Distance (path distance at StartedAt), StartedAt (server time), Speed, Hp, MaxHp.
-- The Enemies folder holds the path as Waypoint1..WaypointN (Vector3, on the ground).
EnemyRules.ATTR = table.freeze({
	Kind = "Kind",
	Distance = "Distance",
	StartedAt = "StartedAt",
	Speed = "Speed",
	Hp = "Hp",
	MaxHp = "MaxHp",
})

function EnemyRules.waypointAttr(index: number): string
	return `Waypoint{index}`
end

-- Precomputes the distance along the path at each point.
function EnemyRules.newPath(points: { Vector3 }): Types.EnemyPath
	assert(#points > 0, "a path needs at least one point")
	local starts = { 0 }
	for i = 2, #points do
		starts[i] = starts[i - 1] + (points[i] - points[i - 1]).Magnitude
	end
	return { points = points, starts = starts, length = starts[#starts] }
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

return EnemyRules

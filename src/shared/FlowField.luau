--!strict
-- Pure enemy pathfinding over the floor (DESIGN: Defenses, Pathing). The floor is a walk grid of
-- Config.GRID_CELL_SIZE cells: a cell is open when it lies on a floor and nothing solid stands in it (walls,
-- trim, the Core, a blocking defense). `distances` is a flow field: each open cell's cost to the nearest goal
-- cell (beside the Core), walking 8 ways without cutting corners. Cells near anything solid cost more
-- (Config.ROUTE_WALL_COST up to Config.ROUTE_CLEARANCE cells away), so routes keep to the middle of corridors.
-- `routes` reads each spawn's routes off the field: the first is the cheapest, each next one avoids the cells
-- of those before it where it can (Config.ROUTE_ALT_COST), so a map's lanes stay in use. Each route is
-- smoothed into a few straight lines and carries its free half-width at every point (EnemyRules.lanePath
-- narrows lanes there). A route that can't reach a goal means the placement sealed it (`seals`).
-- Floors may sit at different heights (a balcony, a ramp up to it): each cell walks on the highest floor top over
-- its middle (`height`, with `slope` on a tilted `Ramp`), and enemies only step between neighbours at most
-- MAX_STEP apart, so a floor's edge over a lower one is a ledge they walk along, never off. Lower floors under a
-- higher one (`below`) only serve defenses' zones (`groundBelow`).
-- Breakable cells (Barricades) count as solid for clearance and smoothing, but a route may still go through
-- one at its extra cost when every way around costs more; the route lists those cells (`breaks`).
-- RouteService publishes the walk grid as attributes of ReplicatedStorage[FOLDER] (`encode`/`decode`) so
-- clients can preview routes. Testable through MCP.
local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

local FlowField = {}

FlowField.FOLDER = "Walk"

-- Cells are numbered column + (row - 1) * columns; column 1 / row 1 is the cell at `min` (lowest X / Z).
export type Grid = {
	min: Vector3,
	cell: number,
	columns: number,
	rows: number,
	open: { [number]: true },
	-- Cells to the nearest closed cell or ledge (Chebyshev): 1 = beside a wall. Open cells only.
	clearance: { [number]: number },
	-- Floor top at the middle of every cell over a floor (open or not), and its rise per stud along X / Z on a
	-- ramp; the tops of lower floors under it, highest first, where floors stack.
	height: { [number]: number },
	slope: { [number]: Vector2 },
	below: { [number]: { number } },
}

-- Most a walk may rise or drop between neighbouring cells' middles.
FlowField.MAX_STEP = 2

-- The extra cells a goal ring reaches past the cell nearest the Core.
local GOAL_SLACK = 0.75
-- The band above the floor that must be clear for enemies to walk a cell: anything lower is stepped over.
local STEP_HEIGHT = 1
local WALK_HEIGHT = 6
-- Overlap (studs) below which a solid only touches a cell's edge.
local TOUCH = 0.05
local SQRT2 = math.sqrt(2)
-- Most a route's line may stray above or below the floor before it bends there.
local HEIGHT_FIT = 0.15
local NEIGHBORS = {
	{ 1, 0 },
	{ -1, 0 },
	{ 0, 1 },
	{ 0, -1 },
	{ 1, 1 },
	{ 1, -1 },
	{ -1, 1 },
	{ -1, -1 },
}

local function index(grid: Grid, column: number, row: number): number?
	if column < 1 or row < 1 or column > grid.columns or row > grid.rows then
		return nil
	end
	return column + (row - 1) * grid.columns
end

local function coords(grid: Grid, i: number): (number, number)
	return (i - 1) % grid.columns + 1, (i - 1) // grid.columns + 1
end

-- The ground point in the middle of cell `i`.
function FlowField.center(grid: Grid, i: number): Vector3
	local column, row = coords(grid, i)
	local y = grid.height[i]
	return Vector3.new(
		grid.min.X + (column - 0.5) * grid.cell,
		if y then y else grid.min.Y,
		grid.min.Z + (row - 0.5) * grid.cell
	)
end

-- The cell under `point` (any height), or nil off the grid.
function FlowField.cellAt(grid: Types.WalkGrid, point: Vector3): number?
	local offset = point - grid.min
	local column, row = math.floor(offset.X / grid.cell) + 1, math.floor(offset.Z / grid.cell) + 1
	if column < 1 or row < 1 or column > grid.columns or row > grid.rows then
		return nil
	end
	return column + (row - 1) * grid.columns
end

-- The walk floor's height under `point` (on a ramp, exactly), or the grid's height off every floor.
function FlowField.heightAt(grid: Types.WalkGrid, point: Vector3): number
	local i = FlowField.cellAt(grid, point)
	local y = grid.height and i and grid.height[i]
	if not (y and i) then
		return grid.min.Y
	end
	local slope = grid.slope and grid.slope[i]
	if slope then
		local column, row = (i - 1) % grid.columns + 1, (i - 1) // grid.columns + 1
		y += slope.X * (point.X - (grid.min.X + (column - 0.5) * grid.cell)) + slope.Y * (point.Z - (grid.min.Z + (row - 0.5) * grid.cell))
	end
	return y
end

-- The top of the highest floor at or just under `point` (a defense's floor, for its zone): the walk floor, or a
-- lower one under it.
function FlowField.groundBelow(grid: Types.WalkGrid, point: Vector3): number
	local y = FlowField.heightAt(grid, point)
	if y <= point.Y + STEP_HEIGHT then
		return y
	end
	local i = FlowField.cellAt(grid, point)
	local lower = grid.below and i and grid.below[i]
	if not lower then
		return y
	end
	for _, top in lower do
		if top <= point.Y + STEP_HEIGHT then
			return top
		end
	end
	return lower[#lower]
end

-- True when a walk may step between cells `i` and `n`: their heights are close enough.
local function climbable(grid: Grid, i: number, n: number): boolean
	local a, b = grid.height[i], grid.height[n]
	return a == nil or b == nil or math.abs(a - b) <= FlowField.MAX_STEP
end

-- A box's world-space bounds.
local function bounds(box: Types.Box): (Vector3, Vector3)
	local half = box.size / 2
	local min, max = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, x in { -1, 1 } do
		for _, y in { -1, 1 } do
			for _, z in { -1, 1 } do
				local corner = box.cframe:PointToWorldSpace(half * Vector3.new(x, y, z))
				min, max = min:Min(corner), max:Max(corner)
			end
		end
	end
	return min, max
end

-- Every cell a solid `box` stands in: it overlaps the cell (more than touching an edge) and rises into the walk
-- band above the floor.
function FlowField.cellsIn(grid: Grid, box: Types.Box): { number }
	local low, high = bounds(box)
	local cells = {}
	local first = Vector3.new(low.X + TOUCH, 0, low.Z + TOUCH) - grid.min
	local last = Vector3.new(high.X - TOUCH, 0, high.Z - TOUCH) - grid.min
	local cell = grid.cell
	for column = math.max(math.floor(first.X / cell) + 1, 1), math.min(math.floor(last.X / cell) + 1, grid.columns) do
		for row = math.max(math.floor(first.Z / cell) + 1, 1), math.min(math.floor(last.Z / cell) + 1, grid.rows) do
			local i = column + (row - 1) * grid.columns
			local floorY = grid.height[i] or grid.min.Y
			if high.Y > floorY + STEP_HEIGHT and low.Y < floorY + WALK_HEIGHT then
				table.insert(cells, i)
			end
		end
	end
	return cells
end

-- Each open cell's clearance: a breadth-first spread from every closed cell and the grid's edge.
local function clearances(grid: Grid, closed: { [number]: true }?): { [number]: number }
	local clearance: { [number]: number } = {}
	local frontier = {}
	for i in grid.open do
		if closed and closed[i] then
			continue
		end
		local column, row = coords(grid, i)
		for _, step in NEIGHBORS do
			local n = index(grid, column + step[1], row + step[2])
			if not n or not grid.open[n] or (closed and closed[n]) or not climbable(grid, i, n) then
				clearance[i] = 1
				table.insert(frontier, i)
				break
			end
		end
	end
	local level = 1
	while #frontier > 0 do
		local nextFrontier = {}
		level += 1
		for _, i in frontier do
			local column, row = coords(grid, i)
			for _, step in NEIGHBORS do
				local n = index(grid, column + step[1], row + step[2])
				if n and grid.open[n] and not clearance[n] and not (closed and closed[n]) and climbable(grid, i, n) then
					clearance[n] = level
					table.insert(nextFrontier, n)
				end
			end
		end
		frontier = nextFrontier
	end
	return clearance
end

-- A floor's top face: its corners' bounds, its height over (x, z) (nil off the face) and its slope.
local function topOf(floor: Types.Floor): (Vector3, Vector3, (number, number) -> number?, Vector2)
	local cframe, half = floor.cframe, floor.size / 2
	local up = cframe.UpVector
	local top = cframe.Position + up * half.Y
	local min, max = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			local corner = cframe:PointToWorldSpace(Vector3.new(x * half.X, half.Y, z * half.Z))
			min, max = min:Min(corner), max:Max(corner)
		end
	end
	local slope = Vector2.new(-up.X / up.Y, -up.Z / up.Y)
	if math.abs(slope.X) < 1e-4 and math.abs(slope.Y) < 1e-4 then
		slope = Vector2.zero
	end
	local function heightAt(x: number, z: number): number?
		local y = top.Y + slope.X * (x - top.X) + slope.Y * (z - top.Z)
		local l = cframe:PointToObjectSpace(Vector3.new(x, y, z))
		if math.abs(l.X) < half.X and math.abs(l.Z) < half.Z then
			return y
		end
		return nil
	end
	return min, max, heightAt, slope
end

-- The walk grid over the `floors` (upward faces, cell-aligned with each other; tilted ones are ramps), with
-- every cell a `solids` box stands in closed. Cells are `cellSize` studs (Config.GRID_CELL_SIZE when nil).
function FlowField.newGrid(
	floors: { Types.Floor },
	solids: { Types.Box },
	cellSize: number?,
	reach: { Types.Box }?
): Grid
	local cell = cellSize or Config.GRID_CELL_SIZE
	local min, max = Vector3.one * math.huge, Vector3.one * -math.huge
	local tops = {}
	for k, floor in floors do
		local low, high, heightAt, slope = topOf(floor)
		tops[k] = { heightAt = heightAt, slope = slope }
		min, max = min:Min(low), max:Max(high)
	end
	-- `reach` boxes (Tumble Pits past the floors' edge) stretch the grid over their footprints, so knocks carry
	-- enemies off an island's edge into them (EnemyRules: a pit cell isn't a wall).
	for _, box in reach or {} :: { Types.Box } do
		local half = box.size / 2
		for _, corner in { Vector3.new(-1, 0, -1), Vector3.new(1, 0, 1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, -1) } do
			local point = box.cframe:PointToWorldSpace(half * corner)
			min = Vector3.new(math.min(min.X, point.X), min.Y, math.min(min.Z, point.Z))
			max = Vector3.new(math.max(max.X, point.X), max.Y, math.max(max.Z, point.Z))
		end
	end
	local columns = math.max(math.floor((max.X - min.X) / cell + 0.5), 0)
	local rows = math.max(math.floor((max.Z - min.Z) / cell + 0.5), 0)
	local grid: Grid = {
		min = Vector3.new(min.X, max.Y, min.Z),
		cell = cell,
		columns = columns,
		rows = rows,
		open = {},
		clearance = {},
		height = {},
		slope = {},
		below = {},
	}
	for i = 1, columns * rows do
		local center = FlowField.center(grid, i)
		local found: { { y: number, slope: Vector2 } } = {}
		for _, top in tops do
			local y = top.heightAt(center.X, center.Z)
			if y then
				table.insert(found, { y = y, slope = top.slope })
			end
		end
		if #found > 0 then
			table.sort(found, function(a, b)
				return a.y > b.y
			end)
			grid.open[i] = true
			grid.height[i] = found[1].y
			if found[1].slope ~= Vector2.zero then
				grid.slope[i] = found[1].slope
			end
			for k = 2, #found do
				-- Floors meeting edge to edge (or a ramp's foot on a floor) are one floor.
				if found[1].y - found[k].y > STEP_HEIGHT then
					grid.below[i] = grid.below[i] or {}
					table.insert(grid.below[i], found[k].y)
				end
			end
		end
	end
	for _, box in solids do
		for _, i in FlowField.cellsIn(grid, box) do
			grid.open[i] = nil
		end
	end
	grid.clearance = clearances(grid, nil)
	return grid
end

-- The open cells beside the Core at `core`: every one within GOAL_SLACK cells of the nearest.
function FlowField.goals(grid: Grid, core: Vector3): { number }
	local function gap(i: number): number
		local offset = FlowField.center(grid, i) - core
		return Vector3.new(offset.X, 0, offset.Z).Magnitude
	end
	local nearest = math.huge
	for i in grid.open do
		nearest = math.min(nearest, gap(i))
	end
	local goals = {}
	for i in grid.open do
		if gap(i) <= nearest + GOAL_SLACK * grid.cell then
			table.insert(goals, i)
		end
	end
	table.sort(goals)
	return goals
end

-- How much more a cell costs to walk through for being near something solid.
local function weight(clearance: number): number
	return 1 + Config.ROUTE_WALL_COST * math.max(Config.ROUTE_CLEARANCE - clearance, 0)
end

-- True when the step from (column, row) by `step` is allowed: the target is walkable and a diagonal doesn't
-- squeeze past a corner (of anything closed or `breakable`).
local function canStep(
	grid: Grid,
	walkable: (number) -> boolean,
	column: number,
	row: number,
	step: { number },
	breakable: { [number]: number }?
): number?
	local i = column + (row - 1) * grid.columns
	local n = index(grid, column + step[1], row + step[2])
	if not n or not walkable(n) or not climbable(grid, i, n) then
		return nil
	end
	if step[1] ~= 0 and step[2] ~= 0 then
		local a, b = index(grid, column + step[1], row), index(grid, column, row + step[2])
		if
			not a
			or not b
			or not walkable(a)
			or not walkable(b)
			or (breakable and (breakable[a] or breakable[b]))
			or not climbable(grid, i, a)
			or not climbable(grid, i, b)
		then
			return nil
		end
	end
	return n
end

-- `closed` and every `breakable` cell together (what clearance counts as solid), or nil when both are empty.
local function solids(closed: { [number]: true }?, breakable: { [number]: number }?): { [number]: true }?
	if not breakable or not next(breakable) then
		return if closed and next(closed) then closed else nil
	end
	local all = if closed then table.clone(closed) else {}
	for i in breakable do
		all[i] = true
	end
	return all
end

-- The flow field: every reachable cell's cost to the nearest of `goals`, avoiding `closed` cells, with
-- `extra` cost added per cell (alternate routes) and each `breakable` cell's cost on top. Unreachable cells are
-- missing.
function FlowField.distances(
	grid: Grid,
	goals: { number },
	closed: { [number]: true }?,
	extra: { [number]: number }?,
	breakable: { [number]: number }?
): { [number]: number }
	local solid = solids(closed, breakable)
	local clearance = if solid then clearances(grid, solid) else grid.clearance
	local function walkable(i: number): boolean
		return grid.open[i] == true and not (closed and closed[i])
	end
	local function cost(i: number): number
		return weight(clearance[i] or 1)
			+ (if extra then extra[i] or 0 else 0)
			+ (if breakable then breakable[i] or 0 else 0)
	end
	local distance: { [number]: number } = {}
	-- Binary min-heap of { cost, cell }.
	local heap: { { number } } = {}
	local function push(d: number, i: number)
		table.insert(heap, { d, i })
		local k = #heap
		while k > 1 do
			local parent = k // 2
			if heap[parent][1] <= heap[k][1] then
				break
			end
			heap[parent], heap[k] = heap[k], heap[parent]
			k = parent
		end
	end
	local function pop(): { number }
		local top = heap[1]
		local last = table.remove(heap) :: { number }
		if #heap > 0 then
			heap[1] = last
			local k = 1
			while true do
				local left, right, smallest = k * 2, k * 2 + 1, k
				if left <= #heap and heap[left][1] < heap[smallest][1] then
					smallest = left
				end
				if right <= #heap and heap[right][1] < heap[smallest][1] then
					smallest = right
				end
				if smallest == k then
					break
				end
				heap[smallest], heap[k] = heap[k], heap[smallest]
				k = smallest
			end
		end
		return top
	end
	for _, goal in goals do
		if walkable(goal) then
			distance[goal] = 0
			push(0, goal)
		end
	end
	while #heap > 0 do
		local entry = pop()
		local d, i = entry[1], entry[2]
		if d > distance[i] then
			continue
		end
		local column, row = coords(grid, i)
		for _, step in NEIGHBORS do
			local n = canStep(grid, walkable, column, row, step, breakable)
			if n then
				local length = if step[1] ~= 0 and step[2] ~= 0 then SQRT2 else 1
				local alt = d + length * (cost(i) + cost(n)) / 2
				if alt < (distance[n] or math.huge) then
					distance[n] = alt
					push(alt, n)
				end
			end
		end
	end
	return distance
end

-- The cells from `start` down the field to a goal (cost 0), or nil when `start` can't reach one.
local function descend(
	grid: Grid,
	distance: { [number]: number },
	start: number,
	breakable: { [number]: number }?
): { number }?
	if not distance[start] then
		return nil
	end
	local function walkable(i: number): boolean
		return distance[i] ~= nil
	end
	local cells = { start }
	local current = start
	while distance[current] > 0 do
		local column, row = coords(grid, current)
		local best, bestDistance = nil, distance[current]
		for _, step in NEIGHBORS do
			local n = canStep(grid, walkable, column, row, step, breakable)
			if n and distance[n] < bestDistance then
				best, bestDistance = n, distance[n]
			end
		end
		if not best then
			break
		end
		current = best
		table.insert(cells, current)
	end
	return cells
end

-- A cell's free half-width in studs, up to Config.ENEMY_LANE_HALF_WIDTH.
local function halfWidth(grid: Grid, clearance: number): number
	return math.min(clearance * grid.cell - grid.cell / 2, Config.ENEMY_LANE_HALF_WIDTH)
end

-- Ground distance from segment a -> b to the box from `low` to `high` (0 when it crosses it).
local function segmentBoxGap(a: Vector3, b: Vector3, low: Vector3, high: Vector3): number
	local function pointBox(p: Vector3): number
		local dx = math.max(low.X - p.X, 0, p.X - high.X)
		local dz = math.max(low.Z - p.Z, 0, p.Z - high.Z)
		return math.sqrt(dx * dx + dz * dz)
	end
	local delta = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	local length2 = delta:Dot(delta)
	local function pointSegment(p: Vector3): number
		local t = if length2 > 0 then math.clamp(Vector3.new(p.X - a.X, 0, p.Z - a.Z):Dot(delta) / length2, 0, 1) else 0
		local closest = a + delta * t
		return Vector3.new(p.X - closest.X, 0, p.Z - closest.Z).Magnitude
	end
	-- Crossing: the slab test on both axes.
	local enter, leave = 0, 1
	for _, axis in { "X", "Z" } do
		local from, step = (a :: any)[axis] :: number, (delta :: any)[axis] :: number
		local lo, hi = (low :: any)[axis] :: number, (high :: any)[axis] :: number
		if math.abs(step) < 1e-9 then
			if from < lo or from > hi then
				enter = math.huge
			end
		else
			local t1, t2 = (lo - from) / step, (hi - from) / step
			enter, leave = math.max(enter, math.min(t1, t2)), math.min(leave, math.max(t1, t2))
		end
	end
	if enter <= leave then
		return 0
	end
	local best = math.min(pointBox(a), pointBox(b))
	for _, corner in { low, high, Vector3.new(low.X, 0, high.Z), Vector3.new(high.X, 0, low.Z) } do
		best = math.min(best, pointSegment(corner))
	end
	return best
end

-- `cells` smoothed into straight lines from `from`: each line runs as far as it can without leaving open cells,
-- coming within half a cell of anything solid, or closer than the cells it skips. Extra points go where the free
-- width changes, so lanes narrow into gaps; no point's width is more than its lines' true distance to anything
-- solid, so lanes (inside their width) never cut a corner. `solid` cells count as closed, except the ones `cells`
-- goes through (broken through, at the narrowest width). Returns the points and their half-widths.
local function smooth(
	grid: Grid,
	clearance: { [number]: number },
	solid: { [number]: true }?,
	from: Vector3,
	cells: { number }
): ({ Vector3 }, { number })
	local step = grid.cell / 4
	local onRoute: { [number]: true } = {}
	for _, i in cells do
		onRoute[i] = true
	end
	local function clearAt(point: Vector3): number
		local i = FlowField.cellAt(grid, point)
		if not i or not grid.open[i] or math.abs(FlowField.heightAt(grid, point) - point.Y) > FlowField.MAX_STEP then
			return 0
		elseif solid and solid[i] then
			return if onRoute[i] then 1 else 0
		end
		return clearance[i] or 1
	end
	-- Ground distance from line a -> b to the nearest closed cell (off the grid counts), up to `limit`.
	local function gapTo(a: Vector3, b: Vector3, limit: number): number
		local cell = grid.cell
		local low, high = a:Min(b) - grid.min - Vector3.one * limit, a:Max(b) - grid.min + Vector3.one * limit
		local best = limit
		local delta = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
		local length2 = delta:Dot(delta)
		-- A cell well above or below the line where the line passes it is a ledge.
		local function ledge(i: number): boolean
			local center = FlowField.center(grid, i)
			local t = if length2 > 0
				then math.clamp(Vector3.new(center.X - a.X, 0, center.Z - a.Z):Dot(delta) / length2, 0, 1)
				else 0
			return math.abs(center.Y - (a.Y + (b.Y - a.Y) * t)) > FlowField.MAX_STEP + 1
		end
		for row = math.floor(low.Z / cell) + 1, math.floor(high.Z / cell) + 1 do
			for column = math.floor(low.X / cell) + 1, math.floor(high.X / cell) + 1 do
				local i = index(grid, column, row)
				if not i or not grid.open[i] or (solid and solid[i] and not onRoute[i]) or ledge(i) then
					local corner = grid.min + Vector3.new((column - 1) * cell, 0, (row - 1) * cell)
					best = math.min(best, segmentBoxGap(a, b, corner, corner + Vector3.new(cell, 0, cell)))
				end
			end
		end
		return best
	end
	-- Samples along a to b (inclusive), calling `visit` with each sample, its clearance and its fraction of the way.
	local function along(a: Vector3, b: Vector3, visit: (Vector3, number, number) -> boolean): boolean
		local count = math.max(math.ceil((b - a).Magnitude / step), 1)
		for k = 0, count do
			local point = a:Lerp(b, k / count)
			if not visit(point, clearAt(point), k / count) then
				return false
			end
		end
		return true
	end
	local points = { from }
	for k = 2, #cells do
		points[k] = FlowField.center(grid, cells[k])
	end
	-- How close to something solid a line may come at fraction t of the way from cell a to cell b: as close as
	-- the cells it skips there, up to Config.ROUTE_CLEARANCE.
	local function needed(a: number, b: number, t: number): number
		local c = clearAt(points[math.clamp(math.floor(a + (b - a) * t + 0.5), a, b)])
		return math.max(math.min(c, Config.ROUTE_CLEARANCE), 1)
	end
	local kept = { from }
	local i = 1
	while i < #points do
		local j = i + 1
		while j < #points do
			local ok = along(points[i], points[j + 1], function(_, c, t)
				return c >= needed(i, j + 1, t)
			end) and gapTo(points[i], points[j + 1], grid.cell / 2) >= grid.cell / 2 - 1e-6
			if not ok then
				break
			end
			j += 1
		end
		table.insert(kept, points[j])
		i = j
	end

	-- Half-widths, with a point added wherever the width changes along a line.
	local result, widths = { kept[1] }, { halfWidth(grid, clearAt(kept[1])) }
	for k = 2, #kept do
		local a, b = kept[k - 1], kept[k]
		local current = widths[#widths]
		along(a, b, function(point, c)
			local width = halfWidth(grid, math.max(c, 1))
			if width ~= current and point ~= a and point ~= b then
				table.insert(result, point)
				table.insert(widths, math.min(width, current))
				current = width
			end
			return true
		end)
		table.insert(result, b)
		table.insert(widths, halfWidth(grid, math.max(clearAt(b), 1)))
	end
	for k = 1, #result - 1 do
		local gap = gapTo(result[k], result[k + 1], Config.ENEMY_LANE_HALF_WIDTH)
		widths[k] = math.min(widths[k], gap)
		widths[k + 1] = math.min(widths[k + 1], gap)
	end

	-- Heights: a bend wherever the floor under a line strays from it (onto a ramp, off it), so routes keep to the
	-- floor.
	local k = 1
	-- A hard stop, so a case the bends never settle on can't hang the server.
	local bendsLeft = 50 * #cells + 100
	while k < #result and bendsLeft > 0 do
		local a, b = result[k], result[k + 1]
		local worst, worstPoint = HEIGHT_FIT, nil
		along(a, b, function(point)
			local gap = math.abs(FlowField.heightAt(grid, point) - point.Y)
			if gap > worst then
				worst, worstPoint = gap, point
			end
			return true
		end)
		-- Apart on the ground, not just in height: at a sudden drop (a ramp's side) a 3D gap never shrinks, and the
		-- bends would pile up forever.
		local function apart(p: Vector3, q: Vector3): boolean
			return Vector3.new(p.X - q.X, 0, p.Z - q.Z).Magnitude > 0.1
		end
		if worstPoint and apart(worstPoint, a) and apart(worstPoint, b) then
			table.insert(result, k + 1, Vector3.new(worstPoint.X, FlowField.heightAt(grid, worstPoint), worstPoint.Z))
			table.insert(widths, k + 1, math.min(widths[k], widths[k + 1]))
			bendsLeft -= 1
			if bendsLeft == 0 then
				warn(`[FlowField] route height bends didn't settle near {worstPoint}`)
			end
		else
			k += 1
		end
	end
	return result, widths
end

-- A route as ground points with their free half-widths, the index of the spawn it starts at and the breakable
-- cells it goes through.
export type Route = { points: { Vector3 }, widths: { number }, spawn: number, breaks: { number } }

-- Every spawn's routes to the goals, `Config.ROUTES_PER_SPAWN` each (fewer when an alternate would repeat one),
-- spawns in order; nil when some spawn can't reach a goal. `closed` = extra closed cells (unbreakable blocking
-- defenses), `breakable` = cells that cost that much more to go through (Barricades).
function FlowField.routes(
	grid: Grid,
	spawns: { Vector3 },
	goals: { number },
	closed: { [number]: true }?,
	breakable: { [number]: number }?,
	perSpawn: number?
): { Route }?
	local solid = solids(closed, breakable)
	local clearance = if solid then clearances(grid, solid) else grid.clearance
	local base = FlowField.distances(grid, goals, closed, nil, breakable)
	local result = {}
	for s, spawn in spawns do
		local start = FlowField.cellAt(grid, spawn)
		local cells = start and descend(grid, base, start, breakable)
		if not cells then
			return nil
		end
		local seen: { [string]: true } = {}
		local extra: { [number]: number } = {}
		-- Each route past the first is a whole flow field more (`perSpawn` lowers it: the build preview's every move).
		for r = 1, perSpawn or Config.ROUTES_PER_SPAWN do
			if r > 1 then
				local distance = FlowField.distances(grid, goals, closed, extra, breakable)
				cells = descend(grid, distance, start :: number, breakable) :: { number }
			end
			local key = table.concat(cells, ",")
			if not seen[key] then
				seen[key] = true
				-- From the spawn's spot on the floor, so the whole route sits at floor height.
				local from = Vector3.new(spawn.X, FlowField.heightAt(grid, spawn), spawn.Z)
				local points, widths = smooth(grid, clearance, solid, from, cells)
				local breaks = {}
				for _, i in cells do
					if breakable and breakable[i] then
						table.insert(breaks, i)
					end
				end
				table.insert(result, { points = points, widths = widths, spawn = s, breaks = breaks })
			end
			-- The next route avoids these cells and their neighbours.
			for _, i in cells do
				local column, row = coords(grid, i)
				extra[i] = Config.ROUTE_ALT_COST
				for _, step in NEIGHBORS do
					local n = index(grid, column + step[1], row + step[2])
					if n then
						extra[n] = math.max(extra[n] or 0, Config.ROUTE_ALT_COST / 2)
					end
				end
			end
		end
	end
	return result
end

-- True when closing `cells` (on top of `closed`) would leave some spawn without a way to a goal.
function FlowField.seals(
	grid: Grid,
	spawns: { Vector3 },
	goals: { number },
	closed: { [number]: true },
	cells: { number }
): boolean
	local test = table.clone(closed)
	for _, i in cells do
		test[i] = true
	end
	local distance = FlowField.distances(grid, goals, test, nil)
	for _, spawn in spawns do
		local start = FlowField.cellAt(grid, spawn)
		if not start or not distance[start] then
			return true
		end
	end
	return false
end

-- Cell indices as an attribute string ("12,13,14"), and back (bad entries skipped).
function FlowField.encodeCells(cells: { number }): string
	return table.concat(cells, ",")
end

function FlowField.decodeCells(value: unknown): { number }
	local cells = {}
	if typeof(value) == "string" then
		for _, part in string.split(value, ",") do
			local i = tonumber(part)
			if i then
				table.insert(cells, i)
			end
		end
	end
	return cells
end

-- The walk grid, its spawns and goals as attributes (Open: one "1" or "0" per cell).
function FlowField.encode(grid: Grid, spawns: { Vector3 }, goals: { number }): { [string]: any }
	local open = table.create(grid.columns * grid.rows, "0")
	for i in grid.open do
		open[i] = "1"
	end
	local attributes: { [string]: any } = {
		Min = grid.min,
		Cell = grid.cell,
		Columns = grid.columns,
		Rows = grid.rows,
		Open = table.concat(open),
		Goals = FlowField.encodeCells(goals),
	}
	-- Heights, only when the floor isn't flat: per cell "" (no floor), "y" or "y:slopeX:slopeZ", then ";top" for
	-- each lower floor.
	local flat = true
	local heights = table.create(grid.columns * grid.rows, "")
	local function number(value: number): string
		return string.format("%.5g", value)
	end
	for i, y in grid.height do
		local text = number(y)
		local slope = grid.slope[i]
		if slope then
			text ..= `:{number(slope.X)}:{number(slope.Y)}`
		end
		local lower = grid.below[i]
		if lower then
			for _, top in lower do
				text ..= `;{number(top)}`
			end
		end
		heights[i] = text
		if math.abs(y - grid.min.Y) > 1e-3 or slope or grid.below[i] then
			flat = false
		end
	end
	if not flat then
		attributes.Heights = table.concat(heights, ",")
	end
	for s, spawn in spawns do
		attributes[`Spawn{s}`] = spawn
	end
	return attributes
end

-- `encode`'s Heights attribute into `height`, `slope` and `below` (cells it doesn't name keep theirs).
function FlowField.readHeights(
	attributes: { [string]: unknown },
	height: { [number]: number },
	slope: { [number]: Vector2 },
	below: { [number]: { number } }
)
	local heights = attributes.Heights
	if typeof(heights) ~= "string" then
		return
	end
	for i, text in string.split(heights, ",") do
		local levels = string.split(text, ";")
		local parts = string.split(levels[1], ":")
		local y = tonumber(parts[1])
		if y then
			height[i] = y
			local sx, sz = tonumber(parts[2]), tonumber(parts[3])
			if sx and sz then
				slope[i] = Vector2.new(sx, sz)
			end
			for k = 2, #levels do
				local top = tonumber(levels[k])
				if top then
					below[i] = below[i] or {}
					table.insert(below[i], top)
				end
			end
		end
	end
end

-- `encode`'s attributes back as the grid, spawns and goals; a nil grid until they are all there.
function FlowField.decode(attributes: { [string]: unknown }): (Grid?, { Vector3 }, { number })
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
		return nil, {}, {}
	end
	local grid: Grid = {
		min = min,
		cell = cell,
		columns = columns,
		rows = rows,
		open = {},
		clearance = {},
		height = {},
		slope = {},
		below = {},
	}
	for i = 1, #open do
		if string.sub(open, i, i) == "1" then
			grid.open[i] = true
			grid.height[i] = min.Y
		end
	end
	FlowField.readHeights(attributes, grid.height, grid.slope, grid.below)
	grid.clearance = clearances(grid, nil)
	local spawns = {}
	while typeof(attributes[`Spawn{#spawns + 1}`]) == "Vector3" do
		table.insert(spawns, attributes[`Spawn{#spawns + 1}`] :: Vector3)
	end
	return grid, spawns, FlowField.decodeCells(attributes.Goals)
end

return FlowField

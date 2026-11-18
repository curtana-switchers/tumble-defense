--!strict
-- Pure build-phase rules: placement grids, footprints and snapping, what may be placed where, kill shares and
-- sell refunds and repairs. Testable through MCP.
-- DefenseService sets ReplicatedStorage[FOLDER]'s attributes gridAttr(i)/gridSizeAttr(i) once per GridSurface and
-- noBuildAttr(i)/noBuildSizeAttr(i) once per NoBuild marker (cells inside one are blocked, `block`), and puts each placed defense in Workspace[DEFENSES_FOLDER] as a Model with the defense ATTR below.
-- EconomyService sets each player's ATTR.Coins.
local Config = require(script.Parent.Config)
local EnemyRules = require(script.Parent.EnemyRules)
local FlowField = require(script.Parent.FlowField)
local PracticeRules = require(script.Parent.PracticeRules)
local Types = require(script.Parent.Types)

local BuildRules = {}

BuildRules.FOLDER = "Build"
BuildRules.DEFENSES_FOLDER = "Defenses"

-- Player: Coins (number).
-- Defense Model: Defense (DefenseId), Owner (UserId), Grid (index), X, Z (first cell), Rotation (quarter turns),
--   Spent (coins put into it, upgrades included, refunded in part on sale), Tier (UpgradeRules, 0 when placed), Zone/ZoneSize/ZoneRound (its
--   Types.Zone, see DefenseRules), FiredAt (server time it last fired), Target (towers: where that shot's
--   target was, set just before FiredAt), Chain (towers: the jumps that shot made, DefenseRules.encodeChain),
--   Jam (cooldown multiplier from a Jamming aura, nil when none), DazedUntil (server time its Daze ends; it
--   doesn't fire before then), Hp, MaxHp, Broken (true at 0 HP until repaired), RepairStart/RepairEnd (server
--   times of the repair under way, nil when none), Fresh (true from being placed until its build phase's wave
--   starts: sells for all it cost), Paid (`encodePaid`: coins teammates put into its upgrades,
--   part of Spent). Blocking ones: Cells (the
--   walk-grid cells it stands in, FlowField.encodeCells).
BuildRules.ATTR = table.freeze({
	Coins = "Coins",
	Defense = "Defense",
	Owner = "Owner",
	Grid = "Grid",
	X = "X",
	Z = "Z",
	Rotation = "Rotation",
	Spent = "Spent",
	Tier = "Tier",
	Zone = "Zone",
	ZoneSize = "ZoneSize",
	ZoneRound = "ZoneRound",
	FiredAt = "FiredAt",
	-- Gnome Hut: its Types.ContractId, once picked (SummonService).
	Contract = "Contract",
	-- Decoy Dummy: its thread looks (comma-separated "Spiked:<reach>", "Jinxed:<reach>", "Boom"; DecoyLook), the
	-- server time of its last pulse, and the time and reach of its blast when it broke (reach set first).
	DecoyLook = "DecoyLook",
	PulseAt = "PulseAt",
	BlastAt = "BlastAt",
	BlastRadius = "BlastRadius",
	BoltAt = "BoltAt",
	Target = "Target",
	-- Iron Claw: true when the enemy it grabs as it fires (at its Target) is held, not dragged (DefenseStats.grip).
	Grip = "Grip",
	Chain = "Chain",
	Jam = "Jam",
	DazedUntil = "DazedUntil",
	Hp = "Hp",
	MaxHp = "MaxHp",
	Broken = "Broken",
	RepairStart = "RepairStart",
	RepairEnd = "RepairEnd",
	Fresh = "Fresh",
	Paid = "Paid",
	-- Player: true when holding the repair or upgrade key sweeps over defenses (DefenseService.holdAccess).
	HoldManage = "HoldManage",
	Cells = "Cells",
	-- Server time a defense finishes building (Config.BUILD_TIME); nil once it has or for one placed by the server.
	BuildEnd = "BuildEnd",
	-- Server time a sold defense finishes coming down (Config.SELL_TIME) and is gone.
	SellEnd = "SellEnd",
	-- A mount (`mount`): the indices of the grids its faces give, comma-separated (encodeGrids).
	Grids = "Grids",
	-- A defense on a mount's face: true while that mount is broken (it is off meanwhile).
	Unmounted = "Unmounted",
})

-- Upper bounds for remote arguments.
-- Bodies overlapping by less than this only touch (hitsBody).
local BODY_TOUCH = 0.05
-- blockDecor: how far decoration must stick out to block a cell, how near the face it must start, and how much it
-- must overlap a cell along the face (studs).
local DECOR_PROUD = 0.6
local DECOR_REACH = 2
local DECOR_INSET = 0.2
BuildRules.MAX_GRIDS = 512
BuildRules.MAX_CELLS = 1024

-- How far above a grid's +Y face a point still counts as on it (path strips sit just above floors).
local FACE_REACH = 0.6
-- Gap left around a defense inside its footprint, in studs.
local MARGIN = 0.2

-- Every defense id, in build menu order.
local ids: { Types.DefenseId } = {}
for id in Config.DEFENSES do
	table.insert(ids, id)
end
table.sort(ids, function(a, b)
	return Config.DEFENSES[a].order < Config.DEFENSES[b].order
end)
BuildRules.IDS = table.freeze(ids)

function BuildRules.gridAttr(index: number): string
	return `Grid{index}`
end

function BuildRules.gridSizeAttr(index: number): string
	return `GridSize{index}`
end

-- A grid's blocked cells (`encodeBlocked`).
function BuildRules.gridBlockedAttr(index: number): string
	return `GridBlocked{index}`
end

-- A merged grid's holes (`merge`), encoded like its blocked cells.
function BuildRules.gridHolesAttr(index: number): string
	return `GridHoles{index}`
end

-- True on a Stone Wall's roof grid (Types.Grid.top).
function BuildRules.gridTopAttr(index: number): string
	return `GridTop{index}`
end

function BuildRules.noBuildAttr(index: number): string
	return `NoBuild{index}`
end

function BuildRules.noBuildSizeAttr(index: number): string
	return `NoBuildSize{index}`
end

-- Floor, wall or ceiling, from which way the +Y face points.
function BuildRules.surfaceOf(cframe: CFrame): Types.GridSurface
	local up = cframe.UpVector.Y
	return if up > 0.9 then "Floor" elseif up < -0.9 then "Ceiling" else "Wall"
end

function BuildRules.newGrid(cframe: CFrame, size: Vector3): Types.Grid
	return { cframe = cframe, size = size, surface = BuildRules.surfaceOf(cframe) }
end

-- How near two grids' frames must agree to merge (studs, and 1 - dot for axes).
local MERGE_EPSILON = 0.01

-- `grids` with every set lying on one plane, facing the same way, turned the same and cell-aligned, merged into one
-- grid over their bounds (playtest 2026-11-12: a map's floor is cut into rectangles, and a footprint couldn't cross
-- the seam between two, so a 2x2 trap wouldn't go on a strip one cell deep). A merged grid's cells under none of its
-- pieces are holes: blocked, and in Types.Grid.holes. A lone grid comes back as it was. Merge before anything
-- blocks cells.
function BuildRules.merge(grids: { Types.Grid }): { Types.Grid }
	local cell = Config.GRID_CELL_SIZE
	local function whole(value: number): boolean
		return math.abs(value - math.floor(value / cell + 0.5) * cell) < MERGE_EPSILON
	end
	local function fits(base: Types.Grid, grid: Types.Grid): boolean
		local a, b = base.cframe, grid.cframe
		if
			base.surface ~= grid.surface
			or a.RightVector:Dot(b.RightVector) < 1 - MERGE_EPSILON
			or a.UpVector:Dot(b.UpVector) < 1 - MERGE_EPSILON
		then
			return false
		end
		-- The same face plane, with corners a whole number of cells apart.
		local faceA = a * Vector3.new(0, base.size.Y / 2, 0)
		local faceB = b * Vector3.new(0, grid.size.Y / 2, 0)
		local offset = a:VectorToObjectSpace(faceB - faceA)
		return math.abs(offset.Y) < MERGE_EPSILON
			and whole(offset.X - grid.size.X / 2 + base.size.X / 2)
			and whole(offset.Z - grid.size.Z / 2 + base.size.Z / 2)
	end
	local groups: { { Types.Grid } } = {}
	for _, grid in grids do
		local home: { Types.Grid }? = nil
		for _, group in groups do
			if fits(group[1], grid) then
				home = group
				break
			end
		end
		if home then
			table.insert(home, grid)
		else
			table.insert(groups, { grid })
		end
	end
	local merged: { Types.Grid } = {}
	for _, group in groups do
		local base = group[1]
		if #group == 1 then
			table.insert(merged, base)
			continue
		end
		-- Each piece's rectangle and the bounds, in the base grid's face frame.
		local face = base.cframe * CFrame.new(0, base.size.Y / 2, 0)
		local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
		local rects: { { low: Vector3, high: Vector3 } } = {}
		for _, grid in group do
			local center = face:PointToObjectSpace(grid.cframe * Vector3.new(0, grid.size.Y / 2, 0))
			local half = Vector3.new(grid.size.X / 2, 0, grid.size.Z / 2)
			table.insert(rects, { low = center - half, high = center + half })
			low, high = low:Min(center - half), high:Max(center + half)
		end
		local middle = (low + high) / 2
		local grid = BuildRules.newGrid(
			face * CFrame.new(middle.X, -base.size.Y / 2, middle.Z),
			Vector3.new(high.X - low.X, base.size.Y, high.Z - low.Z)
		)
		local holes: { [string]: true } = {}
		local columns, rows = BuildRules.cellCount(grid)
		for x = 0, columns - 1 do
			for z = 0, rows - 1 do
				local px, pz = low.X + (x + 0.5) * cell, low.Z + (z + 0.5) * cell
				local covered = false
				for _, rect in rects do
					if px > rect.low.X and px < rect.high.X and pz > rect.low.Z and pz < rect.high.Z then
						covered = true
						break
					end
				end
				if not covered then
					holes[`{x}_{z}`] = true
				end
			end
		end
		if next(holes) then
			grid.holes = holes
			grid.blocked = table.clone(holes)
		end
		table.insert(merged, grid)
	end
	return merged
end

-- Columns (along X) and rows (along Z) of cells on a grid.
function BuildRules.cellCount(grid: Types.Grid): (number, number)
	local cell = Config.GRID_CELL_SIZE
	return math.floor(grid.size.X / cell + 0.5), math.floor(grid.size.Z / cell + 0.5)
end

-- The grid whose +Y face `position` lies on (a raycast hit), or nil. A merged grid's holes aren't its face.
function BuildRules.gridAt(grids: { Types.Grid }, position: Vector3): number?
	local cell = Config.GRID_CELL_SIZE
	for index, grid in grids do
		local localPos = grid.cframe:PointToObjectSpace(position)
		local height = localPos.Y - grid.size.Y / 2
		if
			height >= -0.05
			and height <= FACE_REACH
			and math.abs(localPos.X) <= grid.size.X / 2 + 0.05
			and math.abs(localPos.Z) <= grid.size.Z / 2 + 0.05
		then
			local holes = grid.holes
			if holes then
				local columns, rows = BuildRules.cellCount(grid)
				local x = math.clamp(math.floor((localPos.X + grid.size.X / 2) / cell), 0, columns - 1)
				local z = math.clamp(math.floor((localPos.Z + grid.size.Z / 2) / cell), 0, rows - 1)
				if holes[`{x}_{z}`] then
					continue
				end
			end
			return index
		end
	end
	return nil
end

-- The first cell (lowest column and row) of the `size` x `size` footprint centered nearest `position`,
-- kept inside the grid. Nil when the footprint is bigger than the grid.
function BuildRules.snap(grid: Types.Grid, position: Vector3, size: number): (number?, number?)
	local columns, rows = BuildRules.cellCount(grid)
	if size > columns or size > rows then
		return nil, nil
	end
	local cell = Config.GRID_CELL_SIZE
	local localPos = grid.cframe:PointToObjectSpace(position)
	local x = math.floor((localPos.X + grid.size.X / 2) / cell - size / 2 + 0.5)
	local z = math.floor((localPos.Z + grid.size.Z / 2) / cell - size / 2 + 0.5)
	return math.clamp(x, 0, columns - size), math.clamp(z, 0, rows - size)
end

-- True when the footprint starting at (x, z) lies fully on the grid.
function BuildRules.fits(grid: Types.Grid, x: number, z: number, size: number): boolean
	local columns, rows = BuildRules.cellCount(grid)
	return x >= 0 and z >= 0 and x + size <= columns and z + size <= rows
end

-- A key per cell of the footprint, for occupancy.
function BuildRules.cellKeys(gridIndex: number, x: number, z: number, size: number): { string }
	local keys = {}
	for dx = 0, size - 1 do
		for dz = 0, size - 1 do
			table.insert(keys, `{gridIndex}_{x + dx}_{z + dz}`)
		end
	end
	return keys
end

-- The occupancy keys `defense` takes at (x, z): its footprint's cells, except a Canopy's (`mount` "Ceiling"),
-- which only keep other Canopies off them and leave the floor under it free.
function BuildRules.keysOf(defense: Types.DefenseStats, gridIndex: number, x: number, z: number): { string }
	local keys = BuildRules.cellKeys(gridIndex, x, z, defense.size)
	if defense.mount == "Ceiling" then
		for i, key in keys do
			keys[i] = `Roof{key}`
		end
	end
	return keys
end

-- How thick a mount's grids are; their +Y face is the surface, on the body's face.
local MOUNT_GRID = 0.2

-- The grids (GridSurface frames) a mount with body `cframe`, `size` (bodyOf) gives: a Wall Block's four sides, each
-- as wide and tall as its footprint, then its roof (a Floor face: Types.Grid.top); a Canopy's roof underside, facing
-- down. Grid sizes are whole cells, so a face may reach a margin past the body's edge.
function BuildRules.mountFaces(defense: Types.DefenseStats, cframe: CFrame, size: Vector3): { Types.Box }
	local cell = Config.GRID_CELL_SIZE
	local span = defense.size * cell
	local faces: { Types.Box } = {}
	if defense.mount == "Wall" then
		local rows = math.max(1, math.floor(size.Y / cell + 0.5)) * cell
		for turn = 0, 3 do
			local side = cframe * CFrame.Angles(0, turn * math.pi / 2, 0)
			local out = side.LookVector
			local at = side.Position + out * (size.Z / 2 - MOUNT_GRID / 2)
			-- +Y out of the side, X along it, Z up or down it.
			table.insert(faces, {
				cframe = CFrame.fromMatrix(at, side.RightVector, out),
				size = Vector3.new(span, MOUNT_GRID, rows),
			})
		end
		local at = cframe.Position + cframe.UpVector * (size.Y / 2 - MOUNT_GRID / 2)
		table.insert(faces, { cframe = CFrame.new(at) * cframe.Rotation, size = Vector3.new(span, MOUNT_GRID, span) })
	elseif defense.mount == "Ceiling" then
		local at = cframe.Position - cframe.UpVector * (size.Y / 2 - MOUNT_GRID / 2)
		table.insert(faces, {
			cframe = CFrame.new(at) * cframe.Rotation * CFrame.Angles(math.pi, 0, 0),
			size = Vector3.new(span, MOUNT_GRID, span),
		})
	end
	return faces
end

-- A mount's grid indices as ATTR.Grids, and back.
function BuildRules.encodeGrids(indices: { number }): string
	local parts = {}
	for _, index in indices do
		table.insert(parts, tostring(index))
	end
	return table.concat(parts, ",")
end

function BuildRules.decodeGrids(value: unknown): { number }
	local indices = {}
	if typeof(value) == "string" then
		for part in string.gmatch(value, "%d+") do
			table.insert(indices, tonumber(part) :: number)
		end
	end
	return indices
end

-- Blocks every grid cell whose middle (on the face) lies inside one of `boxes` (Types.Grid.blocked).
function BuildRules.block(grids: { Types.Grid }, boxes: { Types.Box })
	for _, grid in grids do
		local columns, rows = BuildRules.cellCount(grid)
		for x = 0, columns - 1 do
			for z = 0, rows - 1 do
				local point = BuildRules.footprintCFrame(grid, x, z, 1, 0).Position
				for _, box in boxes do
					local offset = box.cframe:PointToObjectSpace(point)
					if
						math.abs(offset.X) <= box.size.X / 2
						and math.abs(offset.Y) <= box.size.Y / 2
						and math.abs(offset.Z) <= box.size.Z / 2
					then
						grid.blocked = grid.blocked or {}
						(grid.blocked :: { [string]: true })[`{x}_{z}`] = true
						break
					end
				end
			end
		end
	end
end

-- Where a defense sits: the middle of its footprint on the grid face, turned `rotation` quarter turns about
-- the face's normal. +Y points away from the surface.
function BuildRules.footprintCFrame(grid: Types.Grid, x: number, z: number, size: number, rotation: number): CFrame
	local cell = Config.GRID_CELL_SIZE
	return grid.cframe
		* CFrame.new(
			-grid.size.X / 2 + (x + size / 2) * cell,
			grid.size.Y / 2,
			-grid.size.Z / 2 + (z + size / 2) * cell
		)
		* CFrame.Angles(0, rotation * math.pi / 2, 0)
end

-- The quarter turns that face a `size` footprint at (x, z) on `grid` (its LookVector) nearest world way `face`.
function BuildRules.facing(grid: Types.Grid, x: number, z: number, size: number, face: Vector3): number
	local best, bestDot = 0, -math.huge
	for turns = 0, 3 do
		local dot = BuildRules.footprintCFrame(grid, x, z, size, turns).LookVector:Dot(face)
		if dot > bestDot + 1e-3 then
			best, bestDot = turns, dot
		end
	end
	return best
end

-- The quarter turns `defense` is really placed at on `grid`: `rotation` for a form that `turns`, else one fixed
-- orientation: on a wall its top (-Z, the way a head's brow points) as near straight up as the grid allows, so
-- models stand upright; on floors and ceilings the grid's own.
function BuildRules.placedRotation(grid: Types.Grid, defense: Types.DefenseStats, rotation: number): number
	if defense.turns then
		return rotation
	end
	if grid.surface ~= "Wall" then
		return 0
	end
	local best, bestUp = 0, -math.huge
	for turns = 0, 3 do
		local up = (grid.cframe * CFrame.Angles(0, turns * math.pi / 2, 0)).LookVector.Y
		if up > bestUp + 1e-3 then
			best, bestUp = turns, up
		end
	end
	return best
end

-- The defense's body: its CFrame (centered, standing off the face) and size.
function BuildRules.bodyOf(
	grid: Types.Grid,
	defense: Types.DefenseStats,
	x: number,
	z: number,
	rotation: number
): (CFrame, Vector3)
	local width = defense.size * Config.GRID_CELL_SIZE - MARGIN * 2
	local base = BuildRules.footprintCFrame(grid, x, z, defense.size, rotation)
	if defense.mount == "Ceiling" then
		-- A Canopy's body is its roof slab, `height` up: the space under it stays free for enemies and floor traps.
		local roof = Config.CANOPY_ROOF
		return base * CFrame.new(0, defense.height - roof / 2, 0), Vector3.new(width, roof, width)
	end
	return base * CFrame.new(0, defense.height / 2, 0), Vector3.new(width, defense.height, width)
end

-- True when a solid defense (a Block) with body `cframe` and `size` would be placed on a player whose root part is
-- at one of `roots` (Config.PLAYER_BODY_*); standing on top doesn't count. Placing it there would shove them out.
function BuildRules.holdsPlayer(defense: Types.DefenseStats, cframe: CFrame, size: Vector3, roots: { Vector3 }): boolean
	if defense.kind ~= "Block" or defense.mount == "Ceiling" then
		return false
	end
	local half = size / 2
	for _, root in roots do
		local at = cframe:PointToObjectSpace(root)
		if
			math.abs(at.X) < half.X + Config.PLAYER_BODY_RADIUS
			and math.abs(at.Z) < half.Z + Config.PLAYER_BODY_RADIUS
			and at.Y - Config.PLAYER_BODY_BELOW < half.Y - 0.1
			and at.Y + Config.PLAYER_BODY_ABOVE > -half.Y
		then
			return true
		end
	end
	return false
end

-- How far each half of a body reaches along the world's axes (bodies are square to them, or turned by 90 degrees).
local function reachOf(cframe: CFrame, size: Vector3): Vector3
	local half = size / 2
	return Vector3.new(
		math.abs(cframe.RightVector.X * half.X)
			+ math.abs(cframe.UpVector.X * half.Y)
			+ math.abs(cframe.LookVector.X * half.Z),
		math.abs(cframe.RightVector.Y * half.X)
			+ math.abs(cframe.UpVector.Y * half.Y)
			+ math.abs(cframe.LookVector.Y * half.Z),
		math.abs(cframe.RightVector.Z * half.X)
			+ math.abs(cframe.UpVector.Z * half.Y)
			+ math.abs(cframe.LookVector.Z * half.Z)
	)
end

-- True when a body faces up or down (stands on a floor, hangs from a ceiling) and the other faces sideways (hangs
-- on a wall).
local function flatAndWall(a: CFrame, b: CFrame): boolean
	local ay, by = math.abs(a.UpVector.Y), math.abs(b.UpVector.Y)
	return (ay > 0.9 and by < 0.1) or (by > 0.9 and ay < 0.1)
end

-- True when a body `cframe`, `size` runs into one of `bodies`: traps on different surfaces meeting in a corner (two
-- walls' traps at a corner) have free cells but would stand in each other. A floor or ceiling trap and a wall trap may
-- overlap a little where they meet (user 2026-11-17: put floor traps right against wall traps; ceiling traps too).
function BuildRules.hitsBody(cframe: CFrame, size: Vector3, bodies: { { cframe: CFrame, size: Vector3 } }): boolean
	local reach = reachOf(cframe, size)
	for _, body in bodies do
		if flatAndWall(cframe, body.cframe) then
			continue
		end
		local gap = body.cframe.Position - cframe.Position
		local both = reach + reachOf(body.cframe, body.size) - Vector3.one * BODY_TOUCH
		if math.abs(gap.X) < both.X and math.abs(gap.Y) < both.Y and math.abs(gap.Z) < both.Z then
			return true
		end
	end
	return false
end

-- A part as a Solid. A wedge (WedgePart) is its real shape: full height at its back (+Z), its slope facing -Z and up;
-- every other part is its box (balls, cylinders and meshes only ever a little bigger than they are).
function BuildRules.solidOf(cframe: CFrame, size: Vector3, wedge: boolean?): Types.Solid
	local h = size / 2
	local corners: { Vector3 } = {}
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			table.insert(corners, cframe * Vector3.new(sx * h.X, -h.Y, sz * h.Z))
			if not wedge or sz == 1 then
				table.insert(corners, cframe * Vector3.new(sx * h.X, h.Y, sz * h.Z))
			end
		end
	end
	local right, up, look = cframe.RightVector, cframe.UpVector, cframe.LookVector
	local normals = { right, up, look }
	local edges = { right, up, look }
	if wedge and h.Y > 0 and h.Z > 0 then
		table.insert(normals, cframe:VectorToWorldSpace(Vector3.new(0, h.Z, -h.Y).Unit))
		table.insert(edges, cframe:VectorToWorldSpace(Vector3.new(0, h.Y, h.Z).Unit))
	end
	return { center = cframe.Position, radius = h.Magnitude, corners = corners, normals = normals, edges = edges }
end

-- How far apart `a` and `b`'s corners lie along `axis` (> 0: a gap that far; <= 0: they overlap that deep).
local function gapAlong(axis: Vector3, a: { Vector3 }, b: { Vector3 }): number
	local aMin, aMax, bMin, bMax = math.huge, -math.huge, math.huge, -math.huge
	for _, p in a do
		local d = p:Dot(axis)
		aMin, aMax = math.min(aMin, d), math.max(aMax, d)
	end
	for _, p in b do
		local d = p:Dot(axis)
		bMin, bMax = math.min(bMin, d), math.max(bMax, d)
	end
	return math.max(bMin - aMax, aMin - bMax)
end

-- True when convex `a` and `b` overlap (separating axes: each one's face normals and their edges' crosses).
function BuildRules.solidsMeet(a: Types.Solid, b: Types.Solid): boolean
	if (a.center - b.center).Magnitude > a.radius + b.radius then
		return false
	end
	for _, list in { a.normals, b.normals } do
		for _, axis in list do
			if gapAlong(axis, a.corners, b.corners) > 0 then
				return false
			end
		end
	end
	for _, ea in a.edges do
		for _, eb in b.edges do
			local axis = ea:Cross(eb)
			if axis.Magnitude > 1e-4 and gapAlong(axis.Unit, a.corners, b.corners) > 0 then
				return false
			end
		end
	end
	return true
end

-- How wide an XZ chunk of `solidIndex` is (studs).
local SOLID_CHUNK = 16

-- The XZ chunks a solid's corners span.
local function chunkRange(solid: Types.Solid): (number, number, number, number)
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, p in solid.corners do
		x0, x1 = math.min(x0, p.X), math.max(x1, p.X)
		z0, z1 = math.min(z0, p.Z), math.max(z1, p.Z)
	end
	return math.floor(x0 / SOLID_CHUNK),
		math.floor(x1 / SOLID_CHUNK),
		math.floor(z0 / SOLID_CHUNK),
		math.floor(z1 / SOLID_CHUNK)
end

-- `solids` bucketed by the XZ chunks they span, for `hitsMap`.
function BuildRules.solidIndex(solids: { Types.Solid }): Types.SolidIndex
	local buckets: { [string]: { Types.Solid } } = {}
	for _, solid in solids do
		local x0, x1, z0, z1 = chunkRange(solid)
		for cx = x0, x1 do
			for cz = z0, z1 do
				local key = `{cx}_{cz}`
				local bucket = buckets[key]
				if not bucket then
					bucket = {}
					buckets[key] = bucket
				end
				table.insert(bucket, solid)
			end
		end
	end
	return { buckets = buckets }
end

-- The tags on the map parts mounts keep out of (MapService.getMountBlockers), so clients index the same parts as the
-- server and not their own visuals: colliding parts, and visible dressing (user 2026-11-15: roofs, stall posts,
-- lanterns, trees), which a mount may reach DRESSING_SLACK into, so it still stands flush against a building front
-- whose sills and frames stick out a little.
BuildRules.MAP_SOLID_TAG = "MapSolid"
BuildRules.MAP_DRESSING_TAG = "MapDressing"
local DRESSING_SLACK = 0.5

-- `parts` (the tagged map parts) as an index for `hitsMap`: what a mount must not stand in.
function BuildRules.mapSolids(parts: { BasePart }): Types.SolidIndex
	local solids = {}
	for _, part in parts do
		local solid = BuildRules.solidOf(part.CFrame, part.Size, part:IsA("WedgePart"))
		solid.slack = part:HasTag(BuildRules.MAP_DRESSING_TAG) or nil
		table.insert(solids, solid)
	end
	return BuildRules.solidIndex(solids)
end

-- How high a Canopy's rim beams stand over its roof (DefenseModel).
local CANOPY_RIM_TOP = 0.35

-- The room a mount takes on `grid` at (x, z) (its whole column for a Canopy: posts at its corners, the roof and rim
-- on top), less FACE_REACH at the bottom (floors and the path strips just over them) and BODY_TOUCH on each side
-- (a mount may touch a wall); nil for a defense that isn't a mount.
function BuildRules.mountRoom(
	grid: Types.Grid,
	defense: Types.DefenseStats,
	x: number,
	z: number,
	rotation: number
): Types.Box?
	if not defense.mount then
		return nil
	end
	local top = defense.height + (if defense.mount == "Ceiling" then CANOPY_RIM_TOP else 0)
	local width = defense.size * Config.GRID_CELL_SIZE - (MARGIN + BODY_TOUCH) * 2
	local tall = top - FACE_REACH - BODY_TOUCH
	local base = BuildRules.footprintCFrame(grid, x, z, defense.size, rotation)
	return { cframe = base * CFrame.new(0, FACE_REACH + tall / 2, 0), size = Vector3.new(width, tall, width) }
end

-- True when a mount at (x, z) on `grid` would stand in a map part (`map`, mapSolids), or more than DRESSING_SLACK
-- into a piece of dressing from its sides. Always false for other defenses.
function BuildRules.hitsMap(
	grid: Types.Grid,
	defense: Types.DefenseStats,
	x: number,
	z: number,
	rotation: number,
	map: Types.SolidIndex
): boolean
	local room = BuildRules.mountRoom(grid, defense, x, z, rotation)
	if not room then
		return false
	end
	local solid = BuildRules.solidOf(room.cframe, room.size)
	local inner = BuildRules.solidOf(room.cframe, room.size - Vector3.new(DRESSING_SLACK * 2, 0, DRESSING_SLACK * 2))
	local seen: { [Types.Solid]: true } = {}
	local x0, x1, z0, z1 = chunkRange(solid)
	for cx = x0, x1 do
		for cz = z0, z1 do
			local bucket: { Types.Solid } = map.buckets[`{cx}_{cz}`] or {}
			for _, other in bucket do
				if not seen[other] then
					seen[other] = true
					if BuildRules.solidsMeet(if other.slack then inner else solid, other) then
						return true
					end
				end
			end
		end
	end
	return false
end

-- Blocks each grid cell a piece of `decor` (boxes of see-only map decoration) stands in: anything sticking out at
-- least DECOR_PROUD off the face within DECOR_REACH of it. Flat dressing (windows, doors, banners) leaves cells free.
function BuildRules.blockDecor(grids: { Types.Grid }, decor: { Types.Box })
	local cell = Config.GRID_CELL_SIZE
	for _, grid in grids do
		local columns, rows = BuildRules.cellCount(grid)
		local half = grid.size / 2
		for _, box in decor do
			local inGrid = grid.cframe:ToObjectSpace(box.cframe)
			local reach = reachOf(inGrid, box.size)
			local center = inGrid.Position
			local top, bottom = center.Y + reach.Y - half.Y, center.Y - reach.Y - half.Y
			if top < DECOR_PROUD or bottom > DECOR_REACH then
				continue
			end
			local x0 = math.max(math.floor((center.X - reach.X + half.X + DECOR_INSET) / cell), 0)
			local x1 = math.min(math.ceil((center.X + reach.X + half.X - DECOR_INSET) / cell) - 1, columns - 1)
			local z0 = math.max(math.floor((center.Z - reach.Z + half.Z + DECOR_INSET) / cell), 0)
			local z1 = math.min(math.ceil((center.Z + reach.Z + half.Z - DECOR_INSET) / cell) - 1, rows - 1)
			for x = x0, x1 do
				for z = z0, z1 do
					grid.blocked = grid.blocked or {}
					(grid.blocked :: { [string]: true })[`{x}_{z}`] = true
				end
			end
		end
	end
end

-- A grid's blocked cells (its `holes` when `holes`) as an attribute's text, and back onto a grid (into blocked, and
-- into holes too when `holes`).
function BuildRules.encodeBlocked(grid: Types.Grid, holes: boolean?): string
	local keys = {}
	local blocked: { [string]: true } = (if holes then grid.holes else grid.blocked) or {}
	for key in blocked do
		table.insert(keys, key)
	end
	return table.concat(keys, ",")
end

function BuildRules.decodeBlocked(grid: Types.Grid, text: unknown, holes: boolean?)
	if typeof(text) == "string" and text ~= "" then
		local blocked: { [string]: true } = grid.blocked or {}
		local holeSet: { [string]: true } = grid.holes or {}
		for _, key in string.split(text, ",") do
			blocked[key] = true
			if holes then
				holeSet[key] = true
			end
		end
		grid.blocked = blocked
		if holes then
			grid.holes = holeSet
		end
	end
end

-- True when a player at `from` may build at, or manage a defense at, `center` (Config.BUILD_RANGE).
function BuildRules.inReach(center: Vector3, from: Vector3): boolean
	return (center - from).Magnitude <= Config.BUILD_RANGE
end

-- True when `defense` may stand on a Stone Wall's roof (Config.WALL_TOP_FAMILIES).
function BuildRules.onTop(defense: Types.DefenseStats): boolean
	return table.find(Config.WALL_TOP_FAMILIES, defense.family) ~= nil
end

-- True when `defense` may go on `grid`: a Stone Wall's roof takes Config.WALL_TOP_FAMILIES, any other grid the
-- defense's surfaces.
function BuildRules.fitsSurface(grid: Types.Grid, defense: Types.DefenseStats): boolean
	if grid.top then
		return BuildRules.onTop(defense)
	end
	return table.find(defense.surfaces, grid.surface) ~= nil
end

-- The surfaces `defense` mounts on, in lower case: "floor", "floor or wall".
function BuildRules.surfaceText(defense: Types.DefenseStats): string
	local names = {}
	for _, surface in defense.surfaces do
		table.insert(names, string.lower(surface))
	end
	return table.concat(names, " or ")
end

-- Why `defense` can't go at (x, z) on grid `gridIndex`, or nil when it can. `occupied` holds cellKeys of
-- placed defenses (the grid's blocked cells count too); `from` = the builder's position (nil skips the range check);
-- `area` = where the builder may build (PracticeRules.area: their Practice Yard lane; nil = anywhere).
function BuildRules.canPlace(
	grids: { Types.Grid },
	occupied: { [string]: unknown },
	defense: Types.DefenseStats,
	gridIndex: number,
	x: number,
	z: number,
	coins: number,
	from: Vector3?,
	area: Types.Box?
): Types.PlaceProblem?
	local grid = grids[gridIndex]
	if not grid then
		return "WrongSurface"
	end
	if not BuildRules.fitsSurface(grid, defense) then
		return if grid.top then "OffTop" else "WrongSurface"
	end
	if not BuildRules.fits(grid, x, z, defense.size) then
		return "Blocked"
	end
	for _, key in BuildRules.keysOf(defense, gridIndex, x, z) do
		if occupied[key] ~= nil then
			return "Blocked"
		end
	end
	if grid.blocked then
		for dx = 0, defense.size - 1 do
			for dz = 0, defense.size - 1 do
				if grid.blocked[`{x + dx}_{z + dz}`] then
					return "Blocked"
				end
			end
		end
	end
	if area and not PracticeRules.inside(area, BuildRules.footprintCFrame(grid, x, z, defense.size, 0).Position) then
		return "NotYourLane"
	end
	if from and not BuildRules.inReach(BuildRules.footprintCFrame(grid, x, z, defense.size, 0).Position, from) then
		return "TooFar"
	end
	if coins < defense.cost then
		return "TooPoor"
	end
	return nil
end

-- True when a defense at `center` with `reach` can touch some enemy lane (any route, widened by
-- Config.ENEMY_LANE_OFFSET). Out of reach is allowed, only warned about.
function BuildRules.reachesLane(routes: { Types.EnemyPath }, center: Vector3, reach: number): boolean
	for _, route in routes do
		if EnemyRules.gap(route, center) <= reach + Config.ENEMY_LANE_OFFSET then
			return true
		end
	end
	return false
end

-- Every floor cell enemies can walk over: its center lies within the lane offset plus half a cell of a route.
-- Returned as each cell's top-center CFrame.
-- `pause`, when given, is called before each column (a merged grid is big): it may yield, and true stops early.
function BuildRules.laneCells(grids: { Types.Grid }, routes: { Types.EnemyPath }, pause: (() -> boolean)?): { CFrame }
	local cells = {}
	local half = Config.GRID_CELL_SIZE / 2
	for _, grid in grids do
		if grid.surface ~= "Floor" then
			continue
		end
		local holes: { [string]: true } = grid.holes or {}
		local columns, rows = BuildRules.cellCount(grid)
		for x = 0, columns - 1 do
			if pause and pause() then
				return cells
			end
			for z = 0, rows - 1 do
				if holes[`{x}_{z}`] then
					continue
				end
				local cframe = BuildRules.footprintCFrame(grid, x, z, 1, 0)
				for _, route in routes do
					if EnemyRules.gap(route, cframe.Position, cframe.Position.Y) <= Config.ENEMY_LANE_OFFSET + half then
						table.insert(cells, cframe)
						break
					end
				end
			end
		end
	end
	return cells
end

-- Each player's share of a kill's `reward` among `playerCount` players: an equal share but at least
-- Config.KILL_SHARE_MIN of it, rounded, at least 1.
function BuildRules.share(reward: number, playerCount: number): number
	if playerCount <= 0 or reward <= 0 then
		return 0
	end
	return math.max(1, math.floor(reward * math.max(1 / playerCount, Config.KILL_SHARE_MIN) + 0.5))
end

-- The pieces of a line of `size` x `size` footprints (1 when left out) dragged from the footprint at (x1, z1) toward
-- the one at (x2, z2), snapped to a row, a column or a diagonal, edge to edge and at most `max` pieces: each piece's
-- first cell (BuildRules.snap), first piece first, and the quarter turns that face each piece along it. The last
-- piece stops at the aimed footprint, never past it.
function BuildRules.line(
	x1: number,
	z1: number,
	x2: number,
	z2: number,
	max: number,
	size: number?
): ({ { number } }, number)
	local step = size or 1
	local dx, dz = x2 - x1, z2 - z1
	if math.abs(dx) >= 2 * math.abs(dz) then
		dz = 0
	elseif math.abs(dz) >= 2 * math.abs(dx) then
		dx = 0
	end
	local length = math.min(math.floor(math.max(math.abs(dx), math.abs(dz)) / step), max - 1)
	local sx, sz = math.sign(dx), math.sign(dz)
	local cells = {}
	for k = 0, math.max(length, 0) do
		table.insert(cells, { x1 + sx * k * step, z1 + sz * k * step })
	end
	return cells, if sx == 0 and sz ~= 0 then 1 else 0
end

-- The share of its max HP a defense with `hp` of `maxHp` is missing, 0 to 1.
local function missing(hp: number, maxHp: number): number
	return if maxHp > 0 then math.clamp(1 - hp / maxHp, 0, 1) else 0
end

-- Coins to repair a defense that `spent` coins went into from `hp` to its `maxHp` (0 when whole).
function BuildRules.repairCost(spent: number, hp: number, maxHp: number): number
	return math.ceil(missing(hp, maxHp) * spent * Config.REPAIR_RATE)
end

-- Seconds that repair takes.
function BuildRules.repairTime(hp: number, maxHp: number): number
	return missing(hp, maxHp) * Config.REPAIR_TIME
end

-- Coins back for selling a defense that `spent` coins went into, at `hp` of `maxHp` (whole when left out):
-- Config.SELL_REFUND of it, minus its repair cost, never below Config.SELL_MIN_REFUND of `spent`; all of it when
-- `fresh` (placed this build phase).
function BuildRules.refund(spent: number, hp: number?, maxHp: number?, fresh: boolean?): number
	if fresh then
		return spent
	end
	local repair = if hp and maxHp then BuildRules.repairCost(spent, hp, maxHp) else 0
	local share = math.floor(spent * Config.SELL_REFUND)
	return math.max(share - repair, math.floor(spent * Config.SELL_MIN_REFUND))
end

-- "userId:coins,userId:coins" for the coins each teammate put into a defense's upgrades.
function BuildRules.encodePaid(paid: { [number]: number }): string?
	local parts = {}
	for userId, coins in paid do
		table.insert(parts, `{userId}:{coins}`)
	end
	table.sort(parts)
	return if #parts > 0 then table.concat(parts, ",") else nil
end

-- The table in a Paid attribute; anything else reads as none.
function BuildRules.decodePaid(value: unknown): { [number]: number }
	local paid: { [number]: number } = {}
	if typeof(value) == "string" then
		for userId, coins in string.gmatch(value, "(%-?%d+):(%d+)") do
			paid[tonumber(userId) :: number] = tonumber(coins) :: number
		end
	end
	return paid
end

-- Splits `refund` coins of a sale: each teammate in `paid` gets the share of `base` (the coins the refund is out of)
-- they paid, rounded down; the owner or seller gets `rest`, so no coin is lost or made.
function BuildRules.refundShares(
	refund: number,
	base: number,
	paid: { [number]: number }
): ({ [number]: number }, number)
	local shares: { [number]: number } = {}
	local rest = refund
	if base > 0 then
		for userId, coins in paid do
			local share = math.min(math.floor(refund * math.min(coins, base) / base), rest)
			if share > 0 then
				shares[userId] = share
				rest -= share
			end
		end
	end
	return shares, rest
end

-- MatchRules.ATTR.CheckpointBroken (MatchRules can't be required here: it would loop back through LoadoutRules).
local GATE_BROKEN = "CheckpointBroken"

-- The walk cells of every standing blocking defense (Barricades, Thorn Hedges) among `defenses` (each placed
-- defense's attributes) and every standing checkpoint gate among `gates` (each gate Model's attributes), which
-- knocked enemies bounce off (EnemyField.blocked), so none is knocked into one. Server and clients both read
-- Workspace[DEFENSES_FOLDER] and the CheckpointGate tag, so they agree.
function BuildRules.blockedCells(
	defenses: { { [string]: unknown } },
	gates: { { [string]: unknown } }?
): { [number]: true }
	local cells: { [number]: true } = {}
	local gateList: { { [string]: unknown } } = gates or {}
	for _, attributes in gateList do
		if attributes[GATE_BROKEN] ~= true then
			for _, i in FlowField.decodeCells(attributes[BuildRules.ATTR.Cells]) do
				cells[i] = true
			end
		end
	end
	for _, attributes in defenses do
		local id = attributes[BuildRules.ATTR.Defense]
		local stats = if typeof(id) == "string" then Config.DEFENSES[id] else nil
		if stats and stats.blocks and attributes[BuildRules.ATTR.Broken] ~= true then
			for _, i in FlowField.decodeCells(attributes[BuildRules.ATTR.Cells]) do
				cells[i] = true
			end
		end
	end
	return cells
end

return BuildRules

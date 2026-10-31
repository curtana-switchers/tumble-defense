--!strict
-- Pure floor-cell rules: which cell a point is on, cell centers and neighbors, surface combos, and how cells
-- replicate. Testable through MCP.
-- SurfaceService sets ReplicatedStorage[FOLDER]'s attributes: floorAttr(i)/floorSizeAttr(i) once per floor, and
-- attr(cell) = encode(kind, expires) for each cell with a surface (nil = none). Clients fade from `expires`, so
-- a cell's attribute only changes when its surface does.
local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

local SurfaceRules = {}

SurfaceRules.FOLDER = "Surfaces"
SurfaceRules.CELL_PREFIX = "Cell"

function SurfaceRules.floorAttr(index: number): string
	return `Floor{index}`
end

function SurfaceRules.floorSizeAttr(index: number): string
	return `FloorSize{index}`
end

function SurfaceRules.key(cell: Types.Cell): string
	return `{cell.floor}_{cell.x}_{cell.z}`
end

function SurfaceRules.attr(cell: Types.Cell): string
	return `{SurfaceRules.CELL_PREFIX}{SurfaceRules.key(cell)}`
end

-- The cell an attribute name stands for, or nil if it is not a cell attribute.
function SurfaceRules.parseAttr(name: string): Types.Cell?
	local floor, x, z = string.match(name, `^{SurfaceRules.CELL_PREFIX}(%d+)_(%d+)_(%d+)$`)
	if not floor then
		return nil
	end
	return { floor = tonumber(floor) :: number, x = tonumber(x) :: number, z = tonumber(z) :: number }
end

function SurfaceRules.encode(kind: Types.SurfaceKind, expires: number): string
	return `{kind}|{expires}`
end

-- The surface and end time in a cell attribute, or nil if it is not a valid one.
function SurfaceRules.decode(value: unknown): (Types.SurfaceKind?, number)
	if typeof(value) ~= "string" then
		return nil, 0
	end
	local kind, expires = string.match(value, "^(%w+)|(.+)$")
	local time = tonumber(expires)
	if not kind or not time or not Config.SURFACES[kind] then
		return nil, 0
	end
	return kind, time
end

-- Columns and rows of cells on a floor.
function SurfaceRules.cellCount(floor: Types.Floor): (number, number)
	local size = Config.GRID_CELL_SIZE
	return math.floor(floor.size.X / size + 0.5), math.floor(floor.size.Z / size + 0.5)
end

-- The cell `position` stands on: inside a floor's top face, at most Config.SURFACE_REACH above it.
function SurfaceRules.cellAt(floors: { Types.Floor }, position: Vector3): Types.Cell?
	local size = Config.GRID_CELL_SIZE
	for index, floor in floors do
		local localPos = floor.cframe:PointToObjectSpace(position)
		local height = localPos.Y - floor.size.Y / 2
		if height < -1 or height > Config.SURFACE_REACH then
			continue
		end
		local columns, rows = SurfaceRules.cellCount(floor)
		local x = math.floor((localPos.X + floor.size.X / 2) / size)
		local z = math.floor((localPos.Z + floor.size.Z / 2) / size)
		if x >= 0 and x < columns and z >= 0 and z < rows then
			return { floor = index, x = x, z = z }
		end
	end
	return nil
end

-- The world CFrame at the middle of a cell's top, facing the floor's way.
function SurfaceRules.center(floors: { Types.Floor }, cell: Types.Cell): CFrame
	local floor = floors[cell.floor]
	local size = Config.GRID_CELL_SIZE
	return floor.cframe
		* CFrame.new(
			-floor.size.X / 2 + (cell.x + 0.5) * size,
			floor.size.Y / 2,
			-floor.size.Z / 2 + (cell.z + 0.5) * size
		)
end

-- The cells beside `cell` (sharing an edge), across floors too.
function SurfaceRules.neighbors(floors: { Types.Floor }, cell: Types.Cell): { Types.Cell }
	local center = SurfaceRules.center(floors, cell)
	local size = Config.GRID_CELL_SIZE
	local result = {}
	for _, offset in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
		local neighbor = SurfaceRules.cellAt(floors, center:PointToWorldSpace(offset * size + Vector3.yAxis * 0.1))
		if neighbor then
			table.insert(result, neighbor)
		end
	end
	return result
end

-- Every cell whose center is within `radius` studs of `position` (across the floor), plus the cell under it.
function SurfaceRules.cellsNear(floors: { Types.Floor }, position: Vector3, radius: number): { Types.Cell }
	local result = {}
	local seen = {}
	local under = SurfaceRules.cellAt(floors, position)
	if under then
		table.insert(result, under)
		seen[SurfaceRules.key(under)] = true
	end
	local size = Config.GRID_CELL_SIZE
	for index, floor in floors do
		local localPos = floor.cframe:PointToObjectSpace(position)
		local height = localPos.Y - floor.size.Y / 2
		if height < -1 or height > Config.SURFACE_REACH then
			continue
		end
		local columns, rows = SurfaceRules.cellCount(floor)
		local fromX = math.max(0, math.floor((localPos.X - radius + floor.size.X / 2) / size))
		local toX = math.min(columns - 1, math.floor((localPos.X + radius + floor.size.X / 2) / size))
		local fromZ = math.max(0, math.floor((localPos.Z - radius + floor.size.Z / 2) / size))
		local toZ = math.min(rows - 1, math.floor((localPos.Z + radius + floor.size.Z / 2) / size))
		for x = fromX, toX do
			for z = fromZ, toZ do
				local cx = -floor.size.X / 2 + (x + 0.5) * size
				local cz = -floor.size.Z / 2 + (z + 0.5) * size
				local cell = { floor = index, x = x, z = z }
				local key = SurfaceRules.key(cell)
				if not seen[key] and Vector2.new(cx - localPos.X, cz - localPos.Z).Magnitude <= radius then
					seen[key] = true
					table.insert(result, cell)
				end
			end
		end
	end
	return result
end

-- The combo a cell with `surface` sets off when hit by `element`, or when `placed` is put on it (the first
-- match in Config.SURFACE_COMBOS).
function SurfaceRules.combo(
	surface: Types.SurfaceKind,
	element: Types.Element?,
	placed: Types.SurfaceKind?
): Types.SurfaceCombo?
	for _, combo in Config.SURFACE_COMBOS do
		if
			combo.surface == surface
			and ((element and combo.element == element) or (placed and combo.placed == placed))
		then
			return combo
		end
	end
	return nil
end

-- How opaque a surface looks at `time` (1 = its normal look): fades out over the last Config.SURFACE_FADE.
function SurfaceRules.fade(expires: number, time: number): number
	return math.clamp((expires - time) / Config.SURFACE_FADE, 0, 1)
end

return SurfaceRules

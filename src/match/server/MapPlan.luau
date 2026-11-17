--!strict
-- Builds a map's ground from a plan drawn in text (ROBLOX.md, Maps): one character per GRID_CELL_SIZE cell, row 0 the
-- northmost, column 0 the westmost, so floors stay cell-aligned and a layout can be read off the file. Equal
-- characters merge into the largest rectangles (floor grids, wall blocks). Every stretch of solid facing a buildable
-- floor gets one long wall grid, however many blocks stand behind it, so walls take 2x2 traps across block seams.
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local MapKit = require(script.Parent.MapKit)

local MapPlan = {}

local CELL = Config.GRID_CELL_SIZE
-- Wall grids stop here above their floor: higher up a trap reaches nobody.
local GRID_REACH = 16
local LIFT = 0.02 -- how far an invisible wall grid stands off its wall

-- Floor: a walk floor and build grid. Plain: a floor enemies don't walk (ROBLOX.md, Maps), for players' shortcuts.
-- Floor `top` above 0 stands on a base in `cap` (a raised floor's sides), or in its own look.
-- Solid: a block to `top`. Pit: a Tumble Pit (floors round it at 0), a dark shaft or filled with its `liquid`. Ramp:
-- left to the map's `ramp` call. Void: nothing (open sky round a flying island; the map adds any drop's Tumble Pit
-- itself).
export type Kind = "Floor" | "Plain" | "Solid" | "Pit" | "Ramp" | "Void"
export type Key = {
	kind: Kind,
	top: number,
	look: MapKit.Look?,
	cap: MapKit.Look?,
	merlons: boolean?,
	liquid: MapKit.Liquid?,
}
export type Face = {
	along: string,
	u0: number,
	u1: number,
	v: number,
	out: number,
	floor: number,
	rows: number,
}
export type Plan = {
	parent: Instance,
	west: number,
	north: number,
	columns: number,
	rows: { string },
	keys: { [string]: Key },
	roofs: { { number } },
	faces: { Face },
}

local function keyAt(plan: Plan, column: number, row: number): (string?, Key?)
	local text = plan.rows[row + 1]
	if not text or column < 0 or column >= plan.columns then
		return nil, nil
	end
	local char = string.sub(text, column + 1, column + 1)
	return char, plan.keys[char]
end

-- World bounds of cells c0..c1, r0..r1 (inclusive): x0, z0, x1, z1.
function MapPlan.rect(plan: Plan, c0: number, r0: number, c1: number, r1: number): (number, number, number, number)
	return plan.west + c0 * CELL, plan.north - (r1 + 1) * CELL, plan.west + (c1 + 1) * CELL, plan.north - r0 * CELL
end

-- Rectangles covering every `char` cell: unbroken runs along rows (or columns, `byColumn`) stacked with the
-- identical runs next to them.
local function slabs(plan: Plan, char: string, byColumn: boolean): { { number } }
	local outerCount = if byColumn then plan.columns else #plan.rows
	local innerCount = if byColumn then #plan.rows else plan.columns
	local function isChar(outer: number, inner: number): boolean
		local c, r = if byColumn then outer else inner, if byColumn then inner else outer
		return keyAt(plan, c, r) == char
	end
	local open: { [string]: { number } } = {}
	local result: { { number } } = {}
	for outer = 0, outerCount do
		local current: { [string]: true } = {}
		local inner = 0
		while inner < innerCount do
			if isChar(outer, inner) then
				local last = inner
				while last + 1 < innerCount and isChar(outer, last + 1) do
					last += 1
				end
				local id = `{inner}:{last}`
				current[id] = true
				if open[id] then
					open[id][4] = outer
				else
					open[id] = { inner, outer, last, outer }
				end
				inner = last + 1
			else
				inner += 1
			end
		end
		for id, rect in open do
			if not current[id] then
				table.insert(
					result,
					if byColumn then { rect[2], rect[1], rect[4], rect[3] } else { rect[1], rect[2], rect[3], rect[4] }
				)
				open[id] = nil
			end
		end
	end
	return result
end

-- How many cells of `rects` lie in 1-wide rectangles (fewer, thinner parts; footprints cross seams since
-- BuildRules.merge).
local function thinCells(rects: { { number } }): number
	local cells = 0
	for _, r in rects do
		local w, h = r[3] - r[1] + 1, r[4] - r[2] + 1
		if w == 1 or h == 1 then
			cells += w * h
		end
	end
	return cells
end

-- Whichever of the two stackings leaves the fewest cells in 1-wide strips.
local function rectangles(plan: Plan, char: string): { { number } }
	local rows, columns = slabs(plan, char, false), slabs(plan, char, true)
	return if thinCells(columns) < thinCells(rows) then columns else rows
end

local function buildCells(plan: Plan, parent: Instance)
	local chars: { [string]: true } = {}
	for _, text in plan.rows do
		for i = 1, #text do
			chars[string.sub(text, i, i)] = true
		end
	end
	for char in chars do
		local key = plan.keys[char]
		assert(key, `[MapPlan] no key for '{char}'`)
		if key.kind == "Void" then
			continue
		end
		for i, r in rectangles(plan, char) do
			local x0, z0, x1, z1 = MapPlan.rect(plan, r[1], r[2], r[3], r[4])
			local name = `{key.kind}{string.byte(char)}_{i}`
			local style = key.look or MapKit.PIT
			if key.kind == "Floor" then
				MapKit.floor(parent, name, x0, z0, x1, z1, key.top, style)
				if key.top > 0 then
					MapKit.box(parent, `{name}Base`, x0, -2, z0, x1, key.top - 2, z1, key.cap or style)
				end
			elseif key.kind == "Plain" then
				MapKit.box(parent, name, x0, -2, z0, x1, key.top, z1, style)
			elseif key.kind == "Ramp" then
				MapKit.box(parent, name, x0, -2, z0, x1, 0, z1, style)
			elseif key.kind == "Pit" then
				MapKit.pit(parent, name, x0, z0, x1, z1, key.liquid)
			else
				MapKit.box(parent, name, x0, -2, z0, x1, key.top, z1, style)
				if key.cap then
					MapKit.box(parent, `{name}Cap`, x0, key.top, z0, x1, key.top + 1, z1, key.cap)
				end
			end
		end
	end
end

-- The lowest roof over cell (column, row), or nil.
local function roofOver(plan: Plan, column: number, row: number): number?
	local lowest: number? = nil
	for _, roof in plan.roofs do
		if column >= roof[1] and column <= roof[3] and row >= roof[2] and row <= roof[4] then
			lowest = math.min(lowest or math.huge, roof[5])
		end
	end
	return lowest
end

-- How many grid rows the solid (or raised floor) at (c, r) shows to the buildable floor at (nc, nr), and that floor's top.
local function exposure(plan: Plan, c: number, r: number, nc: number, nr: number): (number, number)
	local _, key = keyAt(plan, c, r)
	local _, near = keyAt(plan, nc, nr)
	if not key or not near or (near.kind ~= "Floor" and near.kind ~= "Pit") then
		return 0, 0
	end
	if key.kind ~= "Solid" and not (key.kind == "Floor" and key.top > near.top) then
		return 0, 0
	end
	local height = math.min(key.top - near.top, GRID_REACH)
	local roof = roofOver(plan, nc, nr)
	if roof then
		height = math.min(height, roof - near.top)
	end
	return math.max(math.floor(height / CELL), 0), near.top
end

local DIRECTIONS = {
	{ name = "North", dc = 0, dr = -1, along = "X", rotation = MapKit.FACE_N, out = 1 },
	{ name = "South", dc = 0, dr = 1, along = "X", rotation = MapKit.FACE_S, out = -1 },
	{ name = "East", dc = 1, dr = 0, along = "Z", rotation = MapKit.FACE_E, out = 1 },
	{ name = "West", dc = -1, dr = 0, along = "Z", rotation = MapKit.FACE_W, out = -1 },
}

-- One invisible wall grid per unbroken run of equally tall wall.
local function buildFaces(plan: Plan, parent: Instance)
	local height = #plan.rows
	for _, d in DIRECTIONS do
		local lines = if d.along == "X" then height else plan.columns
		local steps = if d.along == "X" then plan.columns else height
		for line = 0, lines - 1 do
			local start: number?, startRows, startFloor = nil, 0, 0
			for step = 0, steps do
				local c = if d.along == "X" then step else line
				local r = if d.along == "X" then line else step
				local rows, floorTop = 0, 0
				if step < steps then
					rows, floorTop = exposure(plan, c, r, c + d.dc, r + d.dr)
				end
				if start and (rows ~= startRows or floorTop ~= startFloor) then
					local a, b = start, step - 1
					local c0 = if d.along == "X" then a else line
					local c1 = if d.along == "X" then b else line
					local r0 = if d.along == "X" then line else a
					local r1 = if d.along == "X" then line else b
					local x0, z0, x1, z1 = MapPlan.rect(plan, c0, r0, c1, r1)
					local u0, u1 = if d.along == "X" then x0 else z0, if d.along == "X" then x1 else z1
					local v = if d.along == "X" then (if d.out > 0 then z1 else z0) else (if d.out > 0 then x1 else x0)
					local tall = startRows * CELL
					local surface = MapKit.part(
						parent,
						`Face{d.name}{#plan.faces + 1}`,
						MapKit.at(d.along, (u0 + u1) / 2, startFloor + tall / 2, v + d.out * (LIFT - 0.5)),
						Vector3.new(u1 - u0, 1, tall),
						d.rotation,
						MapKit.MARKER,
						{ "GridSurface" }
					)
					surface.Transparency, surface.CastShadow = 1, false
					surface.CanCollide, surface.CanTouch = false, false
					table.insert(plan.faces, {
						along = d.along,
						u0 = u0,
						u1 = u1,
						v = v,
						out = d.out,
						floor = startFloor,
						rows = startRows,
					})
					start = nil
				end
				if not start and rows > 0 then
					start, startRows, startFloor = step, rows, floorTop
				end
			end
		end
	end
end

-- Small stone teeth along every wall top beside open ground (a key's `merlons`).
local function buildMerlons(plan: Plan, parent: Instance)
	for r = 0, #plan.rows - 1 do
		for c = 0, plan.columns - 1 do
			local _, key = keyAt(plan, c, r)
			if key and key.kind == "Solid" and key.merlons and key.cap and (c + r) % 2 == 0 then
				local exposed = false
				for _, d in DIRECTIONS do
					local _, near = keyAt(plan, c + d.dc, r + d.dr)
					exposed = exposed or (near ~= nil and near.kind ~= "Solid")
				end
				if exposed then
					local x0, z0, x1, z1 = MapPlan.rect(plan, c, r, c, r)
					local top = key.top + 1
					MapKit.ghost(MapKit.box(parent, "Merlon", x0 + 1, top, z0 + 1, x1 - 1, top + 1.6, z1 - 1, key.cap))
				end
			end
		end
	end
end

-- Builds the plan into `parent`. `roofs` are { c0, r0, c1, r1, y }: ceiling grids, their undersides at y.
function MapPlan.build(
	parent: Instance,
	west: number,
	north: number,
	rows: { string },
	keys: { [string]: Key },
	roofs: { { number } },
	roofLook: MapKit.Look
): Plan
	local plan: Plan = {
		parent = parent,
		west = west,
		north = north,
		columns = #rows[1],
		rows = rows,
		keys = keys,
		roofs = roofs,
		faces = {},
	}
	for i, text in rows do
		assert(#text == plan.columns, `[MapPlan] row {i - 1} is {#text} long, not {plan.columns}`)
	end
	local ground = MapKit.folder(parent, "Ground")
	buildCells(plan, ground)
	buildFaces(plan, MapKit.folder(parent, "WallGrids"))
	buildMerlons(plan, MapKit.folder(parent, "Merlons"))
	local overhead = MapKit.folder(parent, "Roofs")
	for i, roof in roofs do
		local x0, z0, x1, z1 = MapPlan.rect(plan, roof[1], roof[2], roof[3], roof[4])
		MapKit.part(
			overhead,
			`Roof{i}`,
			Vector3.new((x0 + x1) / 2, roof[5] + 1, (z0 + z1) / 2),
			Vector3.new(x1 - x0, 2, z1 - z0),
			MapKit.DOWN,
			roofLook,
			{ "GridSurface" }
		)
	end
	return plan
end

-- A walk-only ramp over cells c0..c1, r0..r1 (they should be a Ramp key), rising from y0 to y1 toward "N" or "E" (y0
-- may be the higher: then it falls that way). `fill`: the look closing the space under it (MapKit.ramp), for a ramp
-- with an open side.
function MapPlan.ramp(
	plan: Plan,
	name: string,
	c0: number,
	r0: number,
	c1: number,
	r1: number,
	y0: number,
	y1: number,
	toward: string,
	style: MapKit.Look,
	fill: MapKit.Look?
)
	local x0, z0, x1, z1 = MapPlan.rect(plan, c0, r0, c1, r1)
	MapKit.ramp(plan.parent, name, x0, z0, x1, z1, y0, y1, toward, style, fill)
end

return MapPlan

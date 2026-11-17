--!strict
-- Enemy routes for the arena (FlowField): the walk grid from the map, the cells blocking defenses close, and
-- the routes from every spawn to the Core, handed to EnemyService whenever a blocking defense comes or goes, with
-- the smash routes a smashing boss walks (every blocking cell costs only Config.BOSS_SMASH_COST to go through)
-- and the air lanes flyers take (nothing blocks them: Config.FLYING). Enemies a new closed blocker cuts off get
-- detours from where they are (`detours`, EnemyService.setDetours).
-- A breakable one (Thorn Hedge) only makes its cells cost more, so routes may go through it; a checkpoint gate
-- (CheckpointService) is breakable at no extra cost. DefenseService asks
-- `seals` before placing a closed one (Barricade), so some way to the Core always stays open, if only through
-- breakable ones. The walk grid
-- reaches clients as ReplicatedStorage[FlowField.FOLDER] attributes (FlowField.encode), for route previews.
-- A change (block, unblock, clear, a batch's end) doesn't rebuild at once: changes in the same frame merge into one
-- rebuild, which runs over the next frames, a spawn's routes per frame, and starts over if more changes come in
-- meanwhile (well inside a defense's build time), so placing or selling many never stalls the server.
-- In Studio, ServerStorage.DebugBreakCost (BindableEvent: cost) sets every breakable blocker's cost, for tests.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local EnemyService = require(script.Parent.EnemyService)
local FlowField = require(ReplicatedStorage.Shared.FlowField)
local MapService = require(script.Parent.MapService)
local Types = require(ReplicatedStorage.Shared.Types)

local RouteService = {}

local grid: FlowField.Grid
local spawns: { Vector3 } = {}
local goals: { number } = {}
-- Flyers' air lanes (Config.FLYING): the routes with nothing blocking, worked out once.
local airRoutes: { FlowField.Route } = {}
-- The cells each blocking defense covers and their extra cost (nil = closed).
local blockers: { [Instance]: { cells: { number }, cost: number? } } = {}
-- Inside `batch`: routes are rebuilt once at its end, if anything changed.
local batching = false
local stale = false

-- Every blocker's cells: the closed ones, and the breakable ones with their cost.
local function blocked(): ({ [number]: true }, { [number]: number })
	local closed: { [number]: true }, breakable: { [number]: number } = {}, {}
	for _, blocker in blockers do
		for _, i in blocker.cells do
			if blocker.cost then
				breakable[i] = math.max(breakable[i] or 0, blocker.cost)
			else
				closed[i] = true
			end
		end
	end
	return closed, breakable
end

-- A rebuild is waiting, and one is running (over several frames).
local pending = false
local running = false

-- Every spawn's routes for `closed` and `breakable` (FlowField.routes, spawns in order), a spawn at a time with
-- `step()` between them: when it returns true the work is stale and stops. Returns the routes, or nil when some spawn
-- has no way to the Core, and whether it stopped.
local function routesFor(
	closed: { [number]: true }?,
	breakable: { [number]: number }?,
	step: (() -> boolean)?
): ({ FlowField.Route }?, boolean)
	local all: { FlowField.Route } = {}
	for s, spawn in spawns do
		if s > 1 and step and step() then
			return nil, true
		end
		local list = FlowField.routes(grid, { spawn }, goals, closed, breakable)
		if not list then
			return nil, false
		end
		for _, route in list do
			route.spawn = s
			table.insert(all, route)
		end
	end
	return all, false
end

-- What every blocking cell costs a smashing boss to go through.
local function smashCosts(closed: { [number]: true }, breakable: { [number]: number }): { [number]: number }
	local cheap: { [number]: number } = {}
	for i, cost in breakable do
		cheap[i] = math.min(cost, Config.BOSS_SMASH_COST)
	end
	for i in closed do
		cheap[i] = Config.BOSS_SMASH_COST
	end
	return cheap
end

-- Works out the walking and smash routes for the blockers as they are and hands them to EnemyService. Returns false
-- when some spawn has no way to the Core, nil when `step` said the work went stale.
local function rebuild(step: (() -> boolean)?): boolean?
	local closed, breakable = blocked()
	local routes, stopped = routesFor(closed, breakable, step)
	if stopped then
		return nil
	elseif not routes then
		warn("[RouteService] no way to the Core")
		return false
	end
	if step and step() then
		return nil
	end
	local smash, smashStopped = routesFor(nil, smashCosts(closed, breakable), step)
	if smashStopped then
		return nil
	end
	EnemyService.setRoutes(routes, smash, airRoutes, closed)
	return true
end

-- A route from each of `from` (enemies' spots) to the Core for the blockers as they are (smash routes for a
-- smashing boss), nil for a spot with no way there. One flow field for all of them.
local function detours(from: { Vector3 }, smash: boolean): { FlowField.Route? }
	local closed: { [number]: true }?, breakable = blocked()
	if smash then
		closed, breakable = nil, smashCosts(closed :: { [number]: true }, breakable)
	end
	local all = FlowField.routes(grid, from, goals, closed, breakable, 1)
	if all then
		return all :: any
	end
	-- Some spot is walled in: the rest still get theirs.
	local result: { FlowField.Route? } = {}
	for k, point in from do
		local one = FlowField.routes(grid, { point }, goals, closed, breakable, 1)
		result[k] = if one then one[1] else nil
	end
	return result
end

-- Asks for a rebuild: it starts next frame, runs a spawn per frame, and starts over while changes keep coming.
local function refresh()
	if batching then
		stale = true
		return
	end
	pending = true
	if running then
		return
	end
	running = true
	task.spawn(function()
		while pending do
			pending = false
			task.wait()
			rebuild(function(): boolean
				task.wait()
				return pending
			end)
		end
		running = false
	end)
end

-- Runs `changes` (blocks and unblocks), then rebuilds the routes once. `seals` still sees each change.
function RouteService.batch(changes: () -> ())
	batching, stale = true, false
	local ok, problem = pcall(function(): unknown
		changes()
		return nil
	end)
	batching = false
	if stale then
		refresh()
	end
	if not ok then
		error(problem, 0)
	end
end

-- The walk-grid cells a solid `box` stands in.
function RouteService.cellsIn(box: Types.Box): { number }
	return FlowField.cellsIn(grid, box)
end

-- True when closed `cells` would leave some spawn without a way to the Core (breakable cells count as open).
function RouteService.seals(cells: { number }): boolean
	local closed = blocked()
	return FlowField.seals(grid, spawns, goals, closed, cells)
end

-- Enemies route around `defense`'s `cells` until `unblock`; with a `cost`, through them when that is cheaper.
function RouteService.block(defense: Instance, cells: { number }, cost: number?)
	blockers[defense] = { cells = cells, cost = cost }
	refresh()
end

function RouteService.unblock(defense: Instance)
	if blockers[defense] then
		blockers[defense] = nil
		refresh()
	end
end

-- Opens every blocked cell (the defenses were cleared).
function RouteService.clear()
	if next(blockers) then
		table.clear(blockers)
		refresh()
	end
end

-- The walk floor's height under `point`.
function RouteService.heightAt(point: Vector3): number
	return FlowField.heightAt(grid, point)
end

-- The top of the floor at or just under `point` (FlowField.groundBelow): what a defense there stands over.
function RouteService.groundAt(point: Vector3): number
	return FlowField.groundBelow(grid, point)
end

-- Reads the walk grid from `arena`, publishes it and sets the first routes. Call once, after EnemyService.start.
function RouteService.start(arena: Instance)
	grid, spawns, goals = MapService.getWalk(arena)
	local state = Instance.new("Folder")
	state.Name = FlowField.FOLDER
	for name, value in FlowField.encode(grid, spawns, goals) do
		state:SetAttribute(name, value)
	end
	state.Parent = ReplicatedStorage
	EnemyService.setWalls(grid)
	EnemyService.setDetours(detours)
	airRoutes = FlowField.routes(grid, spawns, goals) or {}
	-- A spawn off the walk grid or walled in is a map bug: without routes no enemy could spawn. The first routes are
	-- worked out at once, so they're there before any enemy.
	assert(rebuild(), `[RouteService] {arena.Name}: some EnemySpawn has no way to the Core`)
	MapService.addPortals(arena, airRoutes, grid)

	if RunService:IsStudio() then
		local debugCost = Instance.new("BindableEvent")
		debugCost.Name = "DebugBreakCost"
		debugCost.Event:Connect(function(cost: unknown)
			if typeof(cost) == "number" and cost >= 0 then
				for _, blocker in blockers do
					if blocker.cost then
						blocker.cost = cost
					end
				end
				refresh()
			end
		end)
		debugCost.Parent = ServerStorage
	end
end

return RouteService

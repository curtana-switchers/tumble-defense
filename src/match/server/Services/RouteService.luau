--!strict
-- Enemy routes for the arena (FlowField): the walk grid from the map, the cells blocking defenses close, and
-- the routes from every spawn to the Core, handed to EnemyService whenever a blocking defense comes or goes, with
-- the smash routes a smashing boss walks (every blocking cell costs only Config.BOSS_SMASH_COST to go through)
-- and the air lanes flyers take (nothing blocks them: Config.FLYING).
-- A breakable one (Thorn Hedge) only makes its cells cost more, so routes may go through it; a checkpoint gate
-- (CheckpointService) is breakable at no extra cost. DefenseService asks
-- `seals` before placing a closed one (Barricade), so some way to the Core always stays open, if only through
-- breakable ones. The walk grid
-- reaches clients as ReplicatedStorage[FlowField.FOLDER] attributes (FlowField.encode), for route previews.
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

-- False when some spawn has no way to the Core.
local function refresh(): boolean
	if batching then
		stale = true
		return true
	end
	local closed, breakable = blocked()
	local routes = FlowField.routes(grid, spawns, goals, closed, breakable)
	if routes then
		local cheap: { [number]: number } = {}
		for i, cost in breakable do
			cheap[i] = math.min(cost, Config.BOSS_SMASH_COST)
		end
		for i in closed do
			cheap[i] = Config.BOSS_SMASH_COST
		end
		EnemyService.setRoutes(routes, FlowField.routes(grid, spawns, goals, nil, cheap), airRoutes)
	else
		warn("[RouteService] no way to the Core")
	end
	return routes ~= nil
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
	airRoutes = FlowField.routes(grid, spawns, goals) or {}
	-- A spawn off the walk grid or walled in is a map bug: without routes no enemy could spawn.
	assert(refresh(), `[RouteService] {arena.Name}: some EnemySpawn has no way to the Core`)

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

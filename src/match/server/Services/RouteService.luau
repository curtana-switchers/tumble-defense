--!strict
-- Enemy routes for the arena (FlowField): the walk grid from the map, the cells blocking defenses close, and
-- the routes from every spawn to the Core, handed to EnemyService whenever a blocking defense comes or goes.
-- DefenseService asks `seals` before placing one, so some way to the Core always stays open.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EnemyService = require(script.Parent.EnemyService)
local FlowField = require(ReplicatedStorage.Shared.FlowField)
local MapService = require(script.Parent.MapService)
local Types = require(ReplicatedStorage.Shared.Types)

local RouteService = {}

local grid: FlowField.Grid
local spawns: { Vector3 } = {}
local goals: { number } = {}
-- The cells each blocking defense closes, and all of them together.
local blockers: { [Instance]: { number } } = {}
local closed: { [number]: true } = {}

local function refresh()
	table.clear(closed)
	for _, cells in blockers do
		for _, i in cells do
			closed[i] = true
		end
	end
	local routes = FlowField.routes(grid, spawns, goals, closed)
	if routes then
		EnemyService.setRoutes(routes)
	else
		warn("[RouteService] no way to the Core")
	end
end

-- True when a solid `box` would leave some spawn without a way to the Core.
function RouteService.seals(box: Types.Box): boolean
	return FlowField.seals(grid, spawns, goals, closed, FlowField.cellsIn(grid, box))
end

-- Enemies route around `defense`'s `box` until `unblock`.
function RouteService.block(defense: Instance, box: Types.Box)
	blockers[defense] = FlowField.cellsIn(grid, box)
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

-- The floor's height.
function RouteService.groundY(): number
	return grid.min.Y
end

-- Reads the walk grid from `arena` and sets the first routes. Call once, after EnemyService.start.
function RouteService.start(arena: Instance)
	grid, spawns, goals = MapService.getWalk(arena)
	refresh()
end

return RouteService

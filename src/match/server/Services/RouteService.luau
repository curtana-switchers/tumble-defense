--!strict
-- Enemy routes for the arena (FlowField): the walk grid from the map, the cells blocking defenses close, and
-- the routes from every spawn to the Core, handed to EnemyService whenever a blocking defense comes or goes.
-- A breakable one (Barricade) only makes its cells cost more, so routes may go through it. DefenseService asks
-- `seals` before placing one, so some way to the Core always stays open without breaking anything. The walk grid
-- reaches clients as ReplicatedStorage[FlowField.FOLDER] attributes (FlowField.encode), for route previews.
-- In Studio, ServerStorage.DebugBreakCost (BindableEvent: cost) sets every breakable blocker's cost, for tests.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local EnemyService = require(script.Parent.EnemyService)
local FlowField = require(ReplicatedStorage.Shared.FlowField)
local MapService = require(script.Parent.MapService)
local Types = require(ReplicatedStorage.Shared.Types)

local RouteService = {}

local grid: FlowField.Grid
local spawns: { Vector3 } = {}
local goals: { number } = {}
-- The cells each blocking defense covers and their extra cost (nil = closed).
local blockers: { [Instance]: { cells: { number }, cost: number? } } = {}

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

local function refresh()
	local closed, breakable = blocked()
	local routes = FlowField.routes(grid, spawns, goals, closed, breakable)
	if routes then
		EnemyService.setRoutes(routes)
	else
		warn("[RouteService] no way to the Core")
	end
end

-- The walk-grid cells a solid `box` stands in.
function RouteService.cellsIn(box: Types.Box): { number }
	return FlowField.cellsIn(grid, box)
end

-- True when solid `cells` would leave some spawn without a way to the Core that breaks nothing.
function RouteService.seals(cells: { number }): boolean
	local closed, breakable = blocked()
	for i in breakable do
		closed[i] = true
	end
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

-- The floor's height.
function RouteService.groundY(): number
	return grid.min.Y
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
	refresh()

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

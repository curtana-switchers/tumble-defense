--!strict
-- Pure rules for the enemy path graph. Each map waypoint is a node with an id, a ground position and the ids
-- it leads to (`next`). A node with several `next` ids is a fork; several nodes leading to one id merge.
-- The graph has one start (no node leads to it) and one end (leads nowhere, at the Core), and no loops.
-- Enemies walk whole routes (start to end); `chooser` hands out routes taking each fork's branches in turn.
local PathGraph = {}

export type Node = { id: string, position: Vector3, next: { string } }
export type Graph = { nodes: { [string]: Node }, start: string }

-- The ids in a `Next` attribute: comma-separated, spaces ignored. Empty or missing = the end.
function PathGraph.parseNext(value: unknown): { string }
	local ids = {}
	if typeof(value) == "string" then
		for id in string.gmatch(value, "[^,%s]+") do
			table.insert(ids, id)
		end
	end
	return ids
end

-- The graph and a list of problems (empty = valid).
function PathGraph.build(list: { Node }): (Graph, { string })
	local problems = {}
	local nodes: { [string]: Node } = {}
	for _, node in list do
		if nodes[node.id] then
			table.insert(problems, `duplicate waypoint Id {node.id}`)
		end
		nodes[node.id] = node
	end
	local incoming: { [string]: number } = {}
	local ends = {}
	for _, node in list do
		if #node.next == 0 then
			table.insert(ends, node.id)
		end
		for _, id in node.next do
			if not nodes[id] then
				table.insert(problems, `waypoint {node.id} leads to unknown Id {id}`)
			end
			incoming[id] = (incoming[id] or 0) + 1
		end
	end
	local starts = {}
	for _, node in list do
		if not incoming[node.id] then
			table.insert(starts, node.id)
		end
	end
	table.sort(starts)
	if #starts ~= 1 then
		table.insert(problems, `the path needs exactly one start, found {#starts}`)
	end
	if #ends ~= 1 then
		table.insert(problems, `the path needs exactly one end, found {#ends}`)
	end
	local graph = { nodes = nodes, start = starts[1] or "" }

	-- Every node must be reachable from the start, without loops.
	local visiting: { [string]: boolean } = {}
	local seen: { [string]: boolean } = {}
	local function visit(id: string)
		local node = nodes[id]
		if not node or seen[id] then
			return
		end
		if visiting[id] then
			table.insert(problems, `the path loops at {id}`)
			return
		end
		visiting[id] = true
		for _, nextId in node.next do
			visit(nextId)
		end
		visiting[id] = nil
		seen[id] = true
	end
	visit(graph.start)
	for _, node in list do
		if not seen[node.id] then
			table.insert(problems, `waypoint {node.id} is not reachable from the start`)
		end
	end
	return graph, problems
end

-- Every route from the start to the end, as node ids, in fork-branch order. Only for a valid graph.
function PathGraph.routes(graph: Graph): { { string } }
	local result = {}
	local function walk(id: string, trail: { string })
		local route = table.clone(trail)
		table.insert(route, id)
		local node = graph.nodes[id]
		if #node.next == 0 then
			table.insert(result, route)
		end
		for _, nextId in node.next do
			walk(nextId, route)
		end
	end
	walk(graph.start, {})
	return result
end

-- A function that returns the next enemy's route index into `PathGraph.routes(graph)`. Each fork sends
-- enemies down its branches in turn, counted separately for each way of reaching it, so forks in a row
-- don't flip together and every route gets used.
function PathGraph.chooser(graph: Graph): () -> number
	local indexOf: { [string]: number } = {}
	for i, route in PathGraph.routes(graph) do
		indexOf[table.concat(route, ",")] = i
	end
	local turns: { [string]: number } = {}
	return function()
		local route = {}
		local id = graph.start
		while true do
			table.insert(route, id)
			local node = graph.nodes[id]
			if #node.next == 0 then
				break
			end
			local key = table.concat(route, ",")
			local turn = turns[key] or 0
			turns[key] = turn + 1
			id = node.next[turn % #node.next + 1]
		end
		return indexOf[table.concat(route, ",")]
	end
end

-- The ground positions along a route.
function PathGraph.points(graph: Graph, route: { string }): { Vector3 }
	local points = {}
	for _, id in route do
		table.insert(points, graph.nodes[id].position)
	end
	return points
end

return PathGraph

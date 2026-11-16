--!strict
-- Footprint check (paste into MCP execute_luau, Server, during a playtest): for every map built into
-- ServerStorage.Maps, its build grids as the match sees them (merged, NoBuild and decor blocked), per surface: free
-- cells, the cells no 2x2 footprint can cover (only the 1x1 auras fit there since 0.9.40.0), and the grids where no 2x2
-- fits at all (with where they are). Few lone cells is fine; a whole wall or ceiling strip that takes no 2x2 is a lost
-- slot to fix in the map.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local MapService = require(game:GetService("ServerScriptService").Services.MapService)

local lines = {}
for _, map in ServerStorage.Maps:GetChildren() do
	local grids = BuildRules.merge(MapService.getGrids(map))
	BuildRules.block(grids, MapService.getNoBuild(map))
	BuildRules.blockDecor(grids, MapService.getDecor(map))
	local totals: { [string]: { free: number, lone: number } } = {}
	local dead = {}
	for _, grid in grids do
		local columns, rows = BuildRules.cellCount(grid)
		local blocked = grid.blocked or {}
		local covered: { [string]: true } = {}
		local spots = 0
		for x = 0, columns - 2 do
			for z = 0, rows - 2 do
				local key00, key10, key01, key11 = `{x}_{z}`, `{x + 1}_{z}`, `{x}_{z + 1}`, `{x + 1}_{z + 1}`
				if not (blocked[key00] or blocked[key10] or blocked[key01] or blocked[key11]) then
					spots += 1
					covered[key00], covered[key10], covered[key01], covered[key11] = true, true, true, true
				end
			end
		end
		local total = totals[grid.surface] or { free = 0, lone = 0 }
		totals[grid.surface] = total
		local free, lone = 0, 0
		for x = 0, columns - 1 do
			for z = 0, rows - 1 do
				if not blocked[`{x}_{z}`] then
					free += 1
					if not covered[`{x}_{z}`] then
						lone += 1
					end
				end
			end
		end
		total.free += free
		total.lone += lone
		if spots == 0 and free > 0 then
			local p = grid.cframe.Position
			table.insert(
				dead,
				`{grid.surface} {columns}x{rows} ({free} free) at {math.round(p.X)},{math.round(p.Y)},{math.round(p.Z)}`
			)
		end
	end
	local parts = {}
	for surface, total in totals do
		table.insert(parts, `{surface} {total.free} free, {total.lone} 1x1-only`)
	end
	table.sort(parts)
	table.insert(lines, `{map.Name}: {table.concat(parts, "; ")}`)
	for _, text in dead do
		table.insert(lines, `  no 2x2: {text}`)
	end
end
print(table.concat(lines, "\n"))
return table.concat(lines, "\n")

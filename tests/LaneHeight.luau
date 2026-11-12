--!strict
-- Lane height check (paste into MCP execute_luau, Server, during a playtest; set MAP to any built map in
-- ServerStorage.Maps, so the Studio TestMap needn't change): walks every lane (0, half and full offset each side for
-- every enemy size) of every route in 0.25-stud steps and reports how far the drawn body (EnemyRules.ground) sits
-- under or over the walk floor there. `worst` should stay under 0.2.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local EnemyRules = require(Shared.EnemyRules)
local FlowField = require(Shared.FlowField)
local MapService = require(game:GetService("ServerScriptService").Services.MapService)

local MAP = "NightMarket"
local USE_GROUND = true -- false shows the raw lane heights (the bug)

local map = ServerStorage.Maps[MAP]:Clone()
map.Parent = workspace
local grid, spawns, goals = MapService.getWalk(map)
map:Destroy()
local field = { walls = grid } :: any
local worst, where, samples, off = 0, "", 0, 0
for s, spawn in spawns do
	for r, route in FlowField.routes(grid, { spawn }, goals) or {} do
		local path = EnemyRules.newPath(route.points, route.widths)
		for _, stats in Config.ENEMIES do
			local most = EnemyRules.maxLane(stats.size)
			for _, offset in { -most, -most / 2, 0, most / 2, most } do
				local lane = EnemyRules.lanePath(path, offset)
				for d = 0, lane.length, 0.25 do
					samples += 1
					local point = EnemyRules.sample(lane, d)
					if USE_GROUND then
						point = EnemyRules.ground(field, point)
					end
					local gap = math.abs(FlowField.heightAt(grid, point) - point.Y)
					if gap > 0.2 and gap <= FlowField.MAX_STEP + 1 then
						off += 1
					end
					if gap > worst and gap <= FlowField.MAX_STEP + 1 then
						worst, where = gap, `spawn {s} route {r} offset {offset} at {point}`
					end
				end
			end
		end
	end
end
return { worst = worst, where = where, off = off, samples = samples }

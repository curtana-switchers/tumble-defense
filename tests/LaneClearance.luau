--!strict
-- Lane check (paste into MCP execute_luau, Server, during a playtest, after placing the defenses to test): walks
-- every lane (0, half and full offset each side for every enemy size) of every current route in 0.1-stud steps
-- and counts the samples whose center is in a closed walk cell or under a blocking defense. Should be 0.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Config = require(ReplicatedStorage.Shared.Config)
local EnemyRules = require(ReplicatedStorage.Shared.EnemyRules)
local FlowField = require(ReplicatedStorage.Shared.FlowField)

local walls = EnemyRules.readWalls(ReplicatedStorage[FlowField.FOLDER]:GetAttributes()) :: any
local field = EnemyRules.readField(ReplicatedStorage[EnemyRules.FOLDER]:GetAttributes())
local list = {}
for _, defense in workspace[BuildRules.DEFENSES_FOLDER]:GetChildren() do
	table.insert(list, defense:GetAttributes())
end
local blocked = BuildRules.blockedCells(list)
local bad, samples, first = 0, 0, nil
for r, route in field.routes do
	for _, stats in Config.ENEMIES do
		local most = EnemyRules.maxLane(stats.size)
		for _, offset in { -most, -most / 2, 0, most / 2, most } do
			local lane = EnemyRules.lanePath(route, offset)
			for s = 0, lane.length, 0.1 do
				samples += 1
				local point = EnemyRules.sample(lane, s)
				local q = point - walls.min
				local i = math.floor(q.X / walls.cell) + 1 + math.floor(q.Z / walls.cell) * walls.columns
				if blocked[i] or not walls.open[i] then
					bad += 1
					first = first or `route {r} offset {offset} at {point}`
				end
			end
		end
	end
end
return { bad = bad, samples = samples, first = first }

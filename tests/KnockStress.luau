--!strict
-- Worst-case knock test (paste into MCP execute_luau, Server, during a playtest). Random blocking-defense shapes
-- (single cells, lines, L shapes, 2x2 blocks) on an open grid, enemies of every size anywhere outside them, even
-- closer than a walking one can get and in the air, knocked any way at up to Config.KNOCK_MAX_SPEED. Fails when a
-- center ever enters a blocked cell (flight, skid, slam pin or walk back). Returns the count and a few failures.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local EnemyRules = require(ReplicatedStorage.Shared.EnemyRules)

local CELL, SIZE, RUNS = 4, 16, 20000
local rng = Random.new(1)
local open = {}
for i = 1, SIZE * SIZE do
	open[i] = true
end
local walls = { min = Vector3.zero, cell = CELL, columns = SIZE, rows = SIZE, open = open }
local radii = {}
for _, stats in Config.ENEMIES do
	table.insert(radii, stats.size / 2)
end
local shapes = {
	{ { 0, 0 } },
	{ { 0, 0 }, { 1, 0 } },
	{ { 0, 0 }, { 1, 0 }, { 2, 0 }, { 3, 0 }, { 4, 0 } },
	{ { 0, 0 }, { 0, 1 }, { 0, 2 } },
	{ { 0, 0 }, { 1, 0 }, { 2, 0 }, { 2, 1 }, { 2, 2 } },
	{ { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } },
	{ { 0, 0 }, { 1, 1 } },
}

local function cellOf(point: Vector3): number?
	local column, row = math.floor(point.X / CELL) + 1, math.floor(point.Z / CELL) + 1
	if column < 1 or row < 1 or column > SIZE or row > SIZE then
		return nil
	end
	return column + (row - 1) * SIZE
end

local failures, failed, slams, runs = {}, 0, 0, 0
for run = 1, RUNS do
	local blocked: { [number]: true } = {}
	local shape = shapes[rng:NextInteger(1, #shapes)]
	local c0, r0 = rng:NextInteger(5, 9), rng:NextInteger(5, 9)
	for _, offset in shape do
		blocked[c0 + offset[1] + (r0 + offset[2] - 1) * SIZE] = true
	end
	local radius = radii[rng:NextInteger(1, #radii)]
	-- A spot outside the blocked cells but within its radius of one.
	local origin: Vector3
	repeat
		local cell = c0 + shape[rng:NextInteger(1, #shape)][1]
		local row = r0 + shape[rng:NextInteger(1, #shape)][2]
		local center = Vector3.new((cell - 0.5) * CELL, 0, (row - 0.5) * CELL)
		local reach = CELL / 2 + radius
		origin = center + Vector3.new(rng:NextNumber(-reach, reach), 0, rng:NextNumber(-reach, reach))
		local i = cellOf(origin)
	until i and not blocked[i]
	local ground = 0
	local path = EnemyRules.newPath({ origin, origin + Vector3.new(0, 0, 0.01) })
	local field = {
		routes = { path },
		pits = {},
		min = Vector3.zero,
		max = Vector3.new(SIZE * CELL, 0, SIZE * CELL),
		walls = walls,
		blocked = blocked,
	}
	local direction = CFrame.fromAxisAngle(Vector3.yAxis, rng:NextNumber(0, 2 * math.pi)).LookVector
	local velocity = direction * rng:NextNumber(0, Config.KNOCK_MAX_SPEED) + Vector3.new(0, rng:NextNumber(0, 60), 0)
	local lifted =
		Vector3.new(origin.X, ground + (if rng:NextNumber() < 0.3 then rng:NextNumber(0, 10) else 0), origin.Z)
	local knock = { origin = lifted, velocity = velocity, at = 0, rejoinMax = 0, speed = 10 }
	local plan = EnemyRules.plan(field :: any, path, knock, radius)
	runs += 1
	if EnemyRules.slam(plan) then
		slams += 1
	end
	local time = 0
	while time <= plan.endsAt do
		local point = EnemyRules.planAt(field :: any, plan, time)
		local i = cellOf(point)
		if i and blocked[i] then
			if #failures < 5 then
				table.insert(failures, {
					run = run,
					radius = radius,
					origin = tostring(origin),
					velocity = tostring(velocity),
					at = time,
					point = tostring(point),
				})
			end
			failed += 1
			break
		end
		time += 0.002
	end
	if run % 500 == 0 then
		task.wait()
	end
end
return { runs = runs, slams = slams, failed = failed, failures = failures }

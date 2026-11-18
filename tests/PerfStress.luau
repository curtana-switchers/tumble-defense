--!strict
-- The performance pass's worst case (Studio: Workspace TestSandbox on, TestStage 10, TestGnomeCap 48 for 6 players'
-- gnomes, a big map in TestMap; Play, then paste into MCP execute_luau on the Server). Places a 6-player defense
-- along the routes for free (ServerStorage.DebugPlaceDefense: 6 Gnome Huts, then up to PER_FORM of every other form,
-- about TRAPS in all), then sends the map's biggest stage-10 wave at 6 players' count (WaveRules.countScale(6))
-- through ServerStorage.DebugSpawnEnemy on its own timeline, twice over (REPEATS) so the crowd stays up. It runs in the
-- background: poll ServerStorage.PerfStress (StringValue): progress, then the server's numbers (frame time, enemies
-- and gnomes alive). Meanwhile run tests/PerfClient.luau on the Client for the client's side. Debug spawns don't
-- wait for a wave: ready up first (RequestSetReady) to measure the combat phase. 0.10.35.0's numbers: ROADMAP's
-- roadmap_completed/M10.md.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Config = require(ReplicatedStorage.Shared.Config)
local EnemyRules = require(ReplicatedStorage.Shared.EnemyRules)
local SummonRules = require(ReplicatedStorage.Shared.SummonRules)
local Types = require(ReplicatedStorage.Shared.Types)
local WaveRules = require(ReplicatedStorage.Shared.WaveRules)
local SurvivalWaves = require(ServerScriptService.SurvivalWaves)

local PLAYERS = 6
local HUTS = 6
local PER_FORM = 3
local TRAPS = 42
local REPEATS = 2
local STAGE = 10

local output = ServerStorage:FindFirstChild("PerfStress") or Instance.new("StringValue")
output.Name = "PerfStress"
output.Parent = ServerStorage
local player = game:GetService("Players"):GetPlayers()[1]
assert(player, "no player")

local build = ReplicatedStorage:WaitForChild(BuildRules.FOLDER)
local grids: { Types.Grid } = {}
local index = 1
while build:GetAttribute(BuildRules.gridAttr(index)) do
	grids[index] = BuildRules.newGrid(
		build:GetAttribute(BuildRules.gridAttr(index)) :: CFrame,
		build:GetAttribute(BuildRules.gridSizeAttr(index)) :: Vector3
	)
	index += 1
end
assert(#grids > 0, "no grids")

-- Every route's waypoints, interleaved so the defense spreads over the routes.
local enemies = ReplicatedStorage:WaitForChild(EnemyRules.FOLDER)
local routes: { { Vector3 } } = {}
local route = 1
while enemies:GetAttribute(EnemyRules.waypointAttr(route, 1)) do
	local points = {}
	local n = 1
	while enemies:GetAttribute(EnemyRules.waypointAttr(route, n)) do
		table.insert(points, enemies:GetAttribute(EnemyRules.waypointAttr(route, n)) :: Vector3)
		n += 1
	end
	routes[route] = points
	route += 1
end
assert(#routes > 0, "no routes")
local spots: { Vector3 } = {}
for i = 2, 40 do
	for _, points in routes do
		if points[i] and i < #points then
			table.insert(spots, points[i])
		end
	end
end

local defenses = workspace:WaitForChild(BuildRules.DEFENSES_FOLDER)
local next = 1
-- Places `id` near a spot along the routes (on any grid within REACH of it that fits); true if it went in.
local REACH = 14
local function placeOne(id: string): boolean
	local stats = Config.DEFENSES[id]
	for _ = 1, #spots do
		local spot = spots[next]
		next = next % #spots + 1
		for gridIndex, grid in grids do
			if not BuildRules.fitsSurface(grid, stats :: any) then
				continue
			end
			local x, z = BuildRules.snap(grid, spot, stats.size)
			if not x or not z then
				continue
			end
			local at = BuildRules.footprintCFrame(grid, x, z, stats.size, 0).Position
			if (at - spot).Magnitude > REACH then
				continue
			end
			local before = #defenses:GetChildren()
			ServerStorage.DebugPlaceDefense:Fire(player, id, gridIndex, x, z, 0)
			if #defenses:GetChildren() > before then
				return true
			end
		end
	end
	return false
end

task.spawn(function()
	output.Value = "placing"
	local placed = 0
	for _ = 1, HUTS do
		if placeOne("GnomeHut") then
			placed += 1
		end
	end
	for round = 1, PER_FORM do
		for _, id in BuildRules.IDS do
			if placed >= TRAPS + HUTS then
				break
			end
			local stats = Config.DEFENSES[id]
			if id == "GnomeHut" or stats.blocks then
				continue
			end
			if placeOne(id) then
				placed += 1
			end
		end
		task.wait()
	end

	-- The map's biggest wave at 6 players' count.
	local map = workspace:GetAttribute("TestMap") or Config.SURVIVAL_MAP
	local waves = SurvivalWaves.build(map :: string, STAGE)
	local biggest = waves[1]
	for _, wave in waves do
		if WaveRules.total(wave) > WaveRules.total(biggest) then
			biggest = wave
		end
	end
	local spawns = WaveRules.schedule(biggest, WaveRules.countScale(PLAYERS))
	local gnomes = ReplicatedStorage:WaitForChild(SummonRules.FOLDER)

	local frames: { number } = {}
	local peakEnemies, peakGnomes = 0, 0
	local sampler = RunService.Heartbeat:Connect(function(dt)
		table.insert(frames, dt)
		peakEnemies = math.max(peakEnemies, #enemies:GetChildren())
		peakGnomes = math.max(peakGnomes, #gnomes:GetChildren())
	end)
	local started = os.clock()
	for rep = 1, REPEATS do
		local t0 = os.clock()
		for i, spawn in spawns do
			while os.clock() - t0 < spawn.at do
				task.wait()
			end
			ServerStorage.DebugSpawnEnemy:Fire(
				spawn.kind,
				table.concat(spawn.armor or {}, ","),
				spawn.aura or "",
				"",
				spawn.elite == true
			)
			output.Value = `wave {rep}/{REPEATS}: {i}/{#spawns} sent, {#enemies:GetChildren()} alive`
		end
	end
	-- Let the crowd walk in.
	while #enemies:GetChildren() > 0 and os.clock() - started < 120 do
		output.Value = `{#enemies:GetChildren()} alive, {#gnomes:GetChildren()} gnomes`
		task.wait(1)
	end
	sampler:Disconnect()

	table.sort(frames)
	local sum = 0
	for _, dt in frames do
		sum += dt
	end
	local function pct(p: number): number
		return frames[math.max(1, math.ceil(#frames * p))] * 1000
	end
	output.Value = string.format(
		"done: %d defenses (%d huts), %d spawns x%d, peak %d enemies / %d gnomes; server frame avg %.1f ms, p95 %.1f, p99 %.1f, worst %.1f",
		#defenses:GetChildren(),
		HUTS,
		#spawns,
		REPEATS,
		peakEnemies,
		peakGnomes,
		sum / #frames * 1000,
		pct(0.95),
		pct(0.99),
		pct(1)
	)
end)
return "started"

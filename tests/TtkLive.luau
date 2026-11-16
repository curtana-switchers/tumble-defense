--!strict
-- The live TTK run in the test range (Studio: Workspace TestRange on, Play, then paste into MCP execute_luau on the
-- Server). Lanes 1-7 each get one damaging trap (floor, then ceiling, then wall spots), placed free through
-- ServerStorage.DebugPlaceDefense, in batches of seven. Towers shoot over the lane walls, so they get a batch of
-- their own on the walls of lanes TOWER_LANES, with dummies only there and in SPARE_LANES (out of every tower's
-- reach), where a last trap or two can run beside them. Every batch runs each dummy
-- in CONFIGS on all its lanes at once (ServerStorage.DebugRangeDummy) until each lane has a kill or ROUND_TIME
-- passes, then reads the lane readout (RangeRules). It runs in the background: poll ServerStorage.TtkLive
-- (StringValue: progress, then the markdown table). Each cell is "live / math": live is the lane's average time
-- to kill as the dummy walks its loop past the defense (a "~" estimate is toughness / DPS when nothing died in
-- time, "-" when it took no damage), math is TtkRules' time in reach. Weapons are math only (tests/TtkMath.luau):
-- a headless run can't swing or aim like a player; the RANGE panel reads them live.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local ArmorRules = require(ReplicatedStorage.Shared.ArmorRules)
local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Config = require(ReplicatedStorage.Shared.Config)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local RangeRules = require(ReplicatedStorage.Shared.RangeRules)
local TtkRules = require(game:GetService("ServerScriptService").TtkRules)
local Types = require(ReplicatedStorage.Shared.Types)

local LANES = 7
local TOWER_LANES = { 1, 4, 7 }
local SPARE_LANES = { 2 }
local ROUND_TIME = 15
-- Defense ids to run, or nil for all of them (e.g. { "SunPrism" } to rerun one).
local ONLY: { string }? = nil
local DEFENSES = {}
for _, id in TtkRules.DEFENSES do
	if not ONLY or table.find(ONLY, id) then
		table.insert(DEFENSES, id)
	end
end
local CONFIGS: { { name: string, kind: string, pieces: { string } } } = {}
for _, kind in TtkRules.KINDS do
	table.insert(CONFIGS, { name = kind, kind = kind, pieces = {} })
end
for i = 2, #TtkRules.ARMOR_SETS do
	local set = TtkRules.ARMOR_SETS[i]
	table.insert(CONFIGS, { name = `Orc {set.name}`, kind = "Orc", pieces = set.pieces })
end

local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
local output = ServerStorage:FindFirstChild("TtkLive") or Instance.new("StringValue")
output.Name = "TtkLive"
output.Parent = ServerStorage
local player = game:GetService("Players"):GetPlayers()[1]
assert(player, "no player")

-- Grid index of the arena part `name` (the Build folder's grid attributes whose rect holds it).
local build = ReplicatedStorage:WaitForChild(BuildRules.FOLDER)
local grids: { Types.Grid } = {}
local index = 1
while build:GetAttribute(BuildRules.gridAttr(index)) do
	local cframe = build:GetAttribute(BuildRules.gridAttr(index)) :: CFrame
	local size = build:GetAttribute(BuildRules.gridSizeAttr(index)) :: Vector3
	grids[index] = BuildRules.newGrid(cframe, size)
	index += 1
end
assert(#grids > 0, "no grids")
local arena = workspace:FindFirstChild("Lane1Floor", true)
assert(arena, "not in the test range")
arena = arena.Parent :: Instance
local function gridOf(name: string): number?
	local part = arena:FindFirstChild(name)
	if not part or not part:IsA("BasePart") then
		return nil
	end
	-- Coplanar parts can share one merged grid (the lane roofs do), so match the grid whose rect holds the part.
	for i, grid in grids do
		local at = grid.cframe:PointToObjectSpace(part.Position)
		if math.abs(at.Y) < 0.01 and math.abs(at.X) <= grid.size.X / 2 and math.abs(at.Z) <= grid.size.Z / 2 then
			return i
		end
	end
	return nil
end

-- Where defense `id` goes in lane `lane`: grid, cell and the world spot it was snapped from.
local function spotFor(id: string, lane: number): (number?, number?, number?)
	local stats = Config.DEFENSES[id]
	local x0 = (lane - 1) * 20
	-- A 1-cell floor trap can't straddle the lane's middle (a cell edge): it takes the cell on the side the dummies
	-- walk (about 4-9 studs off the west side), not the one past it.
	local floorX = x0 + if stats.size == 1 then 7 else 8
	local spots = {
		Floor = { name = `Lane{lane}FloorNorth`, at = Vector3.new(floorX, 0, 48) },
		Ceiling = { name = `Lane{lane}Roof`, at = Vector3.new(x0 + 8, 16, 56) },
		Wall = { name = if lane == 1 then "WestWall" else `Divider{lane - 1}East`, at = Vector3.new(x0, 2, 48) },
	}
	local order = if stats.kind == "Tower" then { "Wall", "Floor", "Ceiling" } else { "Floor", "Ceiling", "Wall" }
	for _, surface in order do
		if table.find(stats.surfaces, surface :: any) then
			local spot = spots[surface]
			local gridIndex = gridOf(spot.name)
			if gridIndex then
				local x, z = BuildRules.snap(grids[gridIndex], spot.at, stats.size)
				return gridIndex, x, z
			end
		end
	end
	return nil, nil, nil
end

local function toughness(kind: string, pieces: { string }): number
	local maxHp = (Config.ENEMIES :: any)[kind].maxHp
	local total = maxHp
	for _, piece in ArmorRules.new(pieces :: any, maxHp) do
		total += piece.hp
	end
	return total
end

local function laneValue(lane: number, field: string): number?
	local value = state:GetAttribute(RangeRules.laneAttr(lane, field))
	return if typeof(value) == "number" then value else nil
end

local cells: { [string]: { [string]: string } } = {}
local problems = {}
local started = os.clock()

-- Each batch: lane to defense.
local function batches(): { { [number]: string } }
	local traps, towers = {}, {}
	for _, id in DEFENSES do
		table.insert(if Config.DEFENSES[id].kind == "Tower" then towers else traps, id)
	end
	local list = {}
	local spare = #traps % LANES
	local full = #traps - (if spare <= #SPARE_LANES then spare else 0)
	for first = 1, full, LANES do
		local batch = {}
		for lane = 1, math.min(LANES, full - first + 1) do
			batch[lane] = traps[first + lane - 1]
		end
		table.insert(list, batch)
	end
	-- Towers in batches of #TOWER_LANES; the last trap or two run beside the first batch.
	local last = {}
	for i = full + 1, #traps do
		last[SPARE_LANES[i - full]] = traps[i]
	end
	for first = 1, #towers, #TOWER_LANES do
		local batch = if first == 1 then last else {}
		for i = 1, math.min(#TOWER_LANES, #towers - first + 1) do
			batch[TOWER_LANES[i]] = towers[first + i - 1]
		end
		table.insert(list, batch)
	end
	return list
end

local function run()
	local defenses = DEFENSES
	for b, batch in batches() do
		ServerStorage.DebugClearDefenses:Fire()
		ServerStorage.DebugRangeDummy:Fire(0, "", {})
		task.wait(0.5)
		for lane, id in batch do
			local gridIndex, x, z = spotFor(id, lane)
			if gridIndex then
				ServerStorage.DebugPlaceDefense:Fire(player, id, gridIndex, x, z, 0)
			else
				table.insert(problems, `{id}: no spot in lane {lane}`)
			end
		end
		task.wait(1)
		local folder = workspace:FindFirstChild(BuildRules.DEFENSES_FOLDER)
		for lane, id in batch do
			local found = false
			for _, model in if folder then folder:GetChildren() else {} do
				found = found or model:GetAttribute("Defense") == id
			end
			if not found then
				table.insert(problems, `{id}: not placed in lane {lane}`)
			end
		end
		for c, config in CONFIGS do
			output.Value = `running: batch {b}, {config.name} ({c}/{#CONFIGS}), {math.floor(os.clock() - started)} s`
			for lane in batch do
				ServerStorage.DebugRangeDummy:Fire(lane, config.kind, config.pieces)
			end
			local deadline = os.clock() + ROUND_TIME
			repeat
				task.wait(0.5)
				local all = true
				for lane in batch do
					all = all and (laneValue(lane, "Kills") or 0) >= 1
				end
			until all or os.clock() > deadline
			local tough = toughness(config.kind, config.pieces)
			for lane, id in batch do
				local avg, dps = laneValue(lane, "TtkAvg"), laneValue(lane, "Dps") or 0
				local live = if avg == 0
					then "1 hit"
					elseif avg then string.format("%.1f", avg)
					elseif dps > 0 then string.format("~%.0f", tough / dps)
					else "-"
				local calc = TtkRules.format(TtkRules.defense(id, config.kind :: any, config.pieces :: any))
				cells[id] = cells[id] or {}
				cells[id][config.name] = `{live} / {calc}`
			end
		end
	end
	ServerStorage.DebugClearDefenses:Fire()
	ServerStorage.DebugRangeDummy:Fire(0, "", {})

	local header, rule = { "" }, { "---" }
	for _, config in CONFIGS do
		table.insert(header, config.name)
		table.insert(rule, "---:")
	end
	local lines = {
		`Live / math TTK in seconds ({math.floor(os.clock() - started)} s run, {ROUND_TIME} s per round).`,
		"",
		`| {table.concat(header, " | ")} |`,
		`| {table.concat(rule, " | ")} |`,
	}
	for _, id in defenses do
		local row = { Config.DEFENSES[id].displayName }
		for _, config in CONFIGS do
			table.insert(row, (cells[id] or {})[config.name] or "?")
		end
		table.insert(lines, `| {table.concat(row, " | ")} |`)
	end
	if #problems > 0 then
		table.insert(lines, "")
		table.insert(lines, `Problems: {table.concat(problems, "; ")}`)
	end
	output.Value = "done\n" .. table.concat(lines, "\n")
end

task.spawn(function()
	local ok, message = pcall(run)
	if not ok then
		output.Value = `failed: {message}`
	end
end)
return "started"

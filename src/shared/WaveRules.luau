--!strict
-- Pure wave rules: turns a wave definition (the match place's SurvivalWaves) into a spawn timeline. Testable through MCP.
local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

local WaveRules = {}

-- Every enemy in `wave`, ordered by spawn time. Ties keep group order. `scale` (default 1) multiplies each
-- group's count, rounded, its spawns closer together so the group takes as long.
function WaveRules.schedule(wave: Types.Wave, scale: number?): { Types.WaveSpawn }
	local spawns: { Types.WaveSpawn } = {}
	for _, group in wave do
		local count = math.max(1, math.floor(group.count * (scale or 1) + 0.5))
		local interval = if count > 1 then group.interval * (group.count - 1) / (count - 1) else 0
		for i = 0, count - 1 do
			table.insert(spawns, {
				at = (group.delay or 0) + i * interval,
				kind = group.kind,
				armor = group.armor,
				aura = group.aura,
				elite = group.elite,
			})
		end
	end
	-- table.sort is not stable, so break ties on the original index.
	local order = {}
	for i, spawn in spawns do
		order[spawn] = i
	end
	table.sort(spawns, function(a, b)
		if a.at ~= b.at then
			return a.at < b.at
		end
		return order[a] < order[b]
	end)
	return spawns
end

-- `spawns` (in order) with the run's boss of enemy `kind` in `size` added `at` seconds in, after the spawns due
-- at the same time.
function WaveRules.withBoss(
	spawns: { Types.WaveSpawn },
	kind: Types.EnemyKind,
	size: Types.BossSize,
	at: number
): { Types.WaveSpawn }
	local result = table.clone(spawns)
	local index = #result + 1
	for i, spawn in result do
		if spawn.at > at then
			index = i
			break
		end
	end
	table.insert(result, index, { at = at, kind = kind, boss = size })
	return result
end

-- The max HP multiplier for enemies in wave `wave` with `players` players (Config.WAVE_HP, TEAM_SCALE). Bosses
-- skip WAVE_HP.
function WaveRules.hpScale(wave: number, players: number, boss: boolean?): number
	local team = 1 + Config.TEAM_SCALE.hp * math.max(0, players - 1)
	if boss then
		return team
	end
	local list = Config.WAVE_HP
	return team * (list[math.clamp(wave, 1, #list)] or 1)
end

-- The count multiplier for wave groups with `players` players (Config.TEAM_SCALE).
function WaveRules.countScale(players: number): number
	return 1 + Config.TEAM_SCALE.count * math.max(0, players - 1)
end

-- The tutorial run (Config.TUTORIAL_RUNS) for a match whose highest account level is `level`, or nil for a full run.
function WaveRules.tutorial(level: number): Types.TutorialRun?
	return Config.TUTORIAL_RUNS[level]
end

-- Everything tutorial level `level` has brought in so far (its `new` and every earlier level's), as a set.
function WaveRules.tutorialAllowed(level: number): { [string]: true }
	local allowed: { [string]: true } = {}
	for at = 1, level do
		local run = Config.TUTORIAL_RUNS[at]
		if run then
			for _, id in run.new do
				allowed[id] = true
			end
		end
	end
	return allowed
end

-- `waves` cut down for tutorial level `level` (Config.TUTORIAL_RUNS): the first `waves` of them, without groups of
-- kinds, auras or Elites not brought in yet, and without armor pieces not brought in yet.
function WaveRules.tutorialWaves(waves: { Types.Wave }, level: number): { Types.Wave }
	local run = Config.TUTORIAL_RUNS[level]
	local allowed = WaveRules.tutorialAllowed(level)
	local result: { Types.Wave } = {}
	for index = 1, math.min(run.waves, #waves) do
		local wave: Types.Wave = {}
		for _, group in waves[index] do
			local keep = allowed[group.kind]
				and (group.aura == nil or allowed[group.aura])
				and (not group.elite or allowed.Elite)
			if keep then
				local copy = table.clone(group)
				if group.armor then
					local armor = {}
					for _, piece in group.armor do
						if allowed[piece] then
							table.insert(armor, piece)
						end
					end
					copy.armor = if #armor > 0 then armor else nil
				end
				table.insert(wave, copy)
			end
		end
		table.insert(result, wave)
	end
	return result
end

-- The things in `wave` (kinds, armor pieces, auras, "Elite") not in any of `before`, in group order.
function WaveRules.firstSeen(wave: Types.Wave, before: { Types.Wave }): { string }
	local function things(group: Types.WaveGroup): { string }
		local ids: { string } = { group.kind }
		if group.elite then
			table.insert(ids, "Elite")
		end
		if group.aura then
			table.insert(ids, group.aura)
		end
		table.move(group.armor or {}, 1, #(group.armor or {}), #ids + 1, ids)
		return ids
	end
	local seen: { [string]: true } = {}
	for _, earlier in before do
		for _, group in earlier do
			for _, id in things(group) do
				seen[id] = true
			end
		end
	end
	local found: { string } = {}
	for _, group in wave do
		for _, id in things(group) do
			if not seen[id] then
				seen[id] = true
				table.insert(found, id)
			end
		end
	end
	return found
end

-- How many enemies `wave` sends.
function WaveRules.total(wave: Types.Wave): number
	local total = 0
	for _, group in wave do
		total += group.count
	end
	return total
end

return WaveRules

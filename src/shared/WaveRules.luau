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

-- The new-player multiplier (Config.NEW_PLAYER_RAMP) on enemy HP and counts when the highest account level in the
-- match is `level`: NEW_PLAYER_RAMP.first at level 1, rising evenly to 1 at ACCOUNT_LEVEL.earlyLevels.
function WaveRules.rampScale(level: number): number
	local top = Config.ACCOUNT_LEVEL.earlyLevels
	local first = Config.NEW_PLAYER_RAMP.first
	return first + (1 - first) * math.clamp((level - 1) / (top - 1), 0, 1)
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

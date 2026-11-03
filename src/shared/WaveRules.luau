--!strict
-- Pure wave rules: turns a wave definition (the match place's SurvivalWaves) into a spawn timeline. Testable through MCP.
local Types = require(script.Parent.Types)

local WaveRules = {}

-- Every enemy in `wave`, ordered by spawn time. Ties keep group order.
function WaveRules.schedule(wave: Types.Wave): { Types.WaveSpawn }
	local spawns: { Types.WaveSpawn } = {}
	for _, group in wave do
		for i = 0, group.count - 1 do
			table.insert(spawns, {
				at = (group.delay or 0) + i * group.interval,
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

-- How many enemies `wave` sends.
function WaveRules.total(wave: Types.Wave): number
	local total = 0
	for _, group in wave do
		total += group.count
	end
	return total
end

return WaveRules

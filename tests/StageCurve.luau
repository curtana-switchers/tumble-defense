--!strict
-- The stage curve (M6 stage 7-10 tuning): for every campaign map and stage, a solo run's total toughness (enemy HP
-- with WAVE_HP, the stage's HP (MatchRules.stageHp: its `hp` and its group's trim) and `count`, armor pieces, Elites, the stage's Dares, bosses) over the coins a
-- player earns in it (start, kills at `killPay`, clears at `clearPay`), as a multiple of the map's stage 1. Defenses
-- persist, so this ratio is how much more damage per coin spent a stage asks for. Paste into MCP execute_luau
-- (Server, during a playtest: Edit mode can serve a stale module). Returns markdown, the assumptions first. Its last
-- table rates the Weekly Challenges (Config.WEEKLY_CHALLENGES): each run's ratio with its own Dares on top, as the
-- stage on its map with the same ratio (between two stages, interpolated; past 10, extrapolated from 9-10). The Party
-- table (0.9.56.0) is a party's team toughness per team coin (TEAM_SCALE, kills shared at KILL_SHARE_MIN or more each,
-- start and clears per player) as a multiple of solo's on the same map and stage; extra weapons not counted.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Shared = ReplicatedStorage.Shared
local BossRules = require(Shared.BossRules)
local Config = require(Shared.Config)
local MatchRules = require(Shared.MatchRules)
local WaveRules = require(Shared.WaveRules)
local SurvivalWaves = require(ServerScriptService.SurvivalWaves)

-- Expected armor pieces' HP share, Elite odds, speed and armor pieces (each raises the kill's pay) the stage's Dares
-- add to an unarmored, ordinary spawn.
-- The last number is the extra enemies (Horde, and the kinds a Dare brings forward, counted as more of the wave).
local function dareEffects(dares: { string }): (number, number, number, number, number, number)
	local hp, speed, eliteChance, extra = 1, 1, 0, 0
	local armorShare, unarmored, pieces = 0, 1, 0
	for _, id in dares do
		local dare = Config.PERKS[id]
		hp *= dare.hp or 1
		speed *= dare.speed or 1
		if dare.armor then
			local share = 0
			for _, piece in dare.armor do
				share += Config.ARMOR[piece].hpShare
			end
			local chance = dare.armorChance or 0
			armorShare += unarmored * chance * share
			pieces += unarmored * chance * #dare.armor
			unarmored *= 1 - chance
		end
		if dare.eliteChance then
			eliteChance = 1 - (1 - eliteChance) * (1 - dare.eliteChance)
		end
		extra += (dare.extraChance or 0) + (if dare.brings then dare.brings.chance else 0)
	end
	return hp, speed, armorShare, eliteChance, pieces, extra
end

local function bossHp(id: string, mini: boolean): number
	local boss = Config.BOSSES[id]
	local hp = Config.ENEMIES[boss.kind].maxHp
	if boss.dismount then
		hp += Config.ENEMIES[boss.dismount.kind].maxHp
	end
	return hp * (if mini then boss.mini.hp else 1)
end

-- A run's toughness (HP times the Dares' speed: faster enemies spend less time in reach) and the team's coins, with
-- `dares` on (the stage's own when nil), for `players` (solo when nil).
local function run(map: string, stage: number, dares: { string }?, players: number?): (number, number, number)
	local n = players or 1
	local share = math.max(1 / n, Config.KILL_SHARE_MIN) * n
	local info = MatchRules.stage(stage)
	local stageHp = MatchRules.stageHp(map, stage)
	local dareHp, dareSpeed, dareArmor, dareElite, darePieces, dareExtra = dareEffects(dares or info.dares)
	local waves = SurvivalWaves.build(map, stage)
	local rounds = #waves
	local boss = MatchRules.stageBoss(map, stage)
	local tough, coins, lateTough = 0, Config.START_COINS * n, 0
	for wave, list in waves do
		local waveTough = 0
		for _, spawn in WaveRules.schedule(list, WaveRules.countScale(n)) do
			local stats = Config.ENEMIES[spawn.kind]
			local armor = 0
			for _, piece in spawn.armor or {} do
				armor += Config.ARMOR[piece].hpShare
			end
			local pieces = #(spawn.armor or {})
			if not spawn.armor then
				armor, pieces = dareArmor, darePieces
			end
			local elite = if spawn.elite then Config.ELITE.hp else 1 + dareElite * (Config.ELITE.hp - 1)
			local hp = stats.maxHp * WaveRules.hpScale(wave, n) * stageHp * dareHp * (1 + armor) * elite
			waveTough += hp * dareSpeed * (1 + dareExtra)
			local reward = stats.reward
				* (1 + Config.ARMOR_REWARD * pieces)
				* (if spawn.elite then Config.ELITE.coins else 1 + dareElite * (Config.ELITE.coins - 1))
			coins += reward * info.killPay * share * (1 + dareExtra)
		end
		local size = BossRules.waveBoss(wave, rounds)
		if size then
			waveTough += bossHp(boss, size == "Mini") * WaveRules.bossHpScale(rounds, n) * stageHp * dareHp * dareSpeed
			local bossKind = Config.BOSSES[boss].kind
			coins += Config.ENEMIES[bossKind].reward * (if size == "Mini" then 0.5 else 1) * info.killPay * share
		end
		tough += waveTough
		if wave > rounds - 5 then
			lateTough += waveTough
		end
		if wave < rounds then
			coins += MatchRules.clearCoins(wave, stage) * n
		end
	end
	return tough, coins, lateTough
end

local out = {
	"Assumptions:",
	"- Solo; every enemy killed; Dares as expected values (armor odds, Crowned's Elites, HP and speed; their armor and Elites raise kill pay as in game)",
	"- Toughness counts HP plus armor HP, times Dare speed (less time in reach); auras, Hasty's dodging and armor's status immunity not counted",
	"- Horde and the Dares that bring a kind (Sky Raid, Hexed) count as that share more of every wave, paying as they do",
	"- Ratio: run toughness / run coins, as a multiple of the map's stage 1. Late: the last 5 waves' toughness / run coins",
	"",
}
-- Each campaign map's ratio per stage (1 to 10), for the Weekly table.
local curves: { [string]: { number } } = {}
for _, map in Config.SURVIVAL_MAPS do
	if map.test then
		continue
	end
	curves[map.id] = {}
	table.insert(out, `{map.title} ({map.group}, {MatchRules.rounds(map.id)} waves)`)
	table.insert(out, "| Stage | Toughness | Coins | Ratio | Late | Step |")
	table.insert(out, "|---|---|---|---|---|---|")
	local base, baseLate, last
	for stage = 1, #Config.STAGES do
		local tough, coins, late = run(map.id, stage)
		local ratio = tough / coins
		curves[map.id][stage] = ratio
		base = base or ratio
		baseLate = baseLate or late / coins
		table.insert(
			out,
			string.format(
				"| %d | %d | %d | %.2f | %.2f | %s |",
				stage,
				tough,
				coins,
				ratio / base,
				late / coins / baseLate,
				if last then string.format("x%.2f", ratio / last) else "-"
			)
		)
		last = ratio
	end
	table.insert(out, "")
end

-- The stage on `map` whose ratio matches `ratio`.
local function asStage(map: string, ratio: number): number
	local curve = curves[map]
	if ratio <= curve[1] then
		return 1
	end
	for stage = 2, #curve do
		if ratio <= curve[stage] then
			return stage - 1 + (ratio - curve[stage - 1]) / (curve[stage] - curve[stage - 1])
		end
	end
	local last = #curve
	return last + (ratio - curve[last]) / (curve[last] - curve[last - 1])
end

table.insert(out, "Weekly Challenges (Config.WEEKLY_CHALLENGES; every form at level " .. Config.CHALLENGE.level .. ")")
table.insert(out, "| Week | Run | Map | Stage | Dares on top | Ratio | Late | As stage |")
table.insert(out, "|---|---|---|---|---|---|---|---|")
for index, entry in Config.WEEKLY_CHALLENGES do
	local dares = table.clone(MatchRules.stage(entry.stage).dares) :: { string }
	for _, id in entry.dares do
		table.insert(dares, id)
	end
	local tough, coins, late = run(entry.map, entry.stage, dares)
	local baseTough, baseCoins, baseLate = run(entry.map, 1)
	local ratio = tough / coins
	table.insert(
		out,
		string.format(
			"| %d | %s | %s | %d | %s | %.2f | %.2f | %.1f |",
			index,
			entry.title,
			entry.map,
			entry.stage,
			table.concat(entry.dares, ", "),
			ratio / (baseTough / baseCoins),
			late / coins / (baseLate / baseCoins),
			asStage(entry.map, ratio)
		)
	)
end

table.insert(out, "")
table.insert(out, "Party: team toughness per team coin as a multiple of solo's (1 = as hard per coin)")
table.insert(out, "| Map | Stage | 2 players | 3 | 4 | 6 |")
table.insert(out, "|---|---|---|---|---|---|")
for _, map in Config.SURVIVAL_MAPS do
	if map.test then
		continue
	end
	for _, stage in { 1, 5, 10 } do
		local soloTough, soloCoins = run(map.id, stage)
		local cells = {}
		for _, players in { 2, 3, 4, 6 } do
			local tough, coins = run(map.id, stage, nil, players)
			table.insert(cells, string.format("%.2f", tough / coins / (soloTough / soloCoins)))
		end
		table.insert(out, `| {map.title} | {stage} | {table.concat(cells, " | ")} |`)
	end
end
return table.concat(out, "\n")

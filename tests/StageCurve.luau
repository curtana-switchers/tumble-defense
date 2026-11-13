--!strict
-- The stage curve (M6 stage 7-10 tuning): for every campaign map and stage, a solo run's total toughness (enemy HP
-- with WAVE_HP, the stage's `hp` and `count`, armor pieces, Elites, the stage's Dares, bosses) over the coins a
-- player earns in it (start, kills at `killPay`, clears at `clearPay`), as a multiple of the map's stage 1. Defenses
-- persist, so this ratio is how much more damage per coin spent a stage asks for. Paste into MCP execute_luau
-- (Server, during a playtest: Edit mode can serve a stale module). Returns markdown, the assumptions first.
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
local function dareEffects(dares: { string }): (number, number, number, number, number)
	local hp, speed, eliteChance = 1, 1, 0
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
	end
	return hp, speed, armorShare, eliteChance, pieces
end

local function bossHp(id: string, mini: boolean): number
	local boss = Config.BOSSES[id]
	local hp = Config.ENEMIES[boss.kind].maxHp
	if boss.dismount then
		hp += Config.ENEMIES[boss.dismount.kind].maxHp
	end
	return hp * (if mini then boss.mini.hp else 1)
end

-- A solo run's toughness (HP times the Dares' speed: faster enemies spend less time in reach) and coins.
local function run(map: string, stage: number): (number, number, number)
	local info = MatchRules.stage(stage)
	local dareHp, dareSpeed, dareArmor, dareElite, darePieces = dareEffects(info.dares)
	local waves = SurvivalWaves.build(map, stage)
	local rounds = #waves
	local boss = MatchRules.stageBoss(map, stage)
	local tough, coins, lateTough = 0, Config.START_COINS, 0
	for wave, list in waves do
		local waveTough = 0
		for _, spawn in WaveRules.schedule(list) do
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
			local hp = stats.maxHp * WaveRules.hpScale(wave, 1) * info.hp * dareHp * (1 + armor) * elite
			waveTough += hp * dareSpeed
			local reward = stats.reward
				* (1 + Config.ARMOR_REWARD * pieces)
				* (if spawn.elite then Config.ELITE.coins else 1 + dareElite * (Config.ELITE.coins - 1))
			coins += reward * info.killPay
		end
		local size = BossRules.waveBoss(wave, rounds)
		if size then
			waveTough += bossHp(boss, size == "Mini") * info.hp * dareHp * dareSpeed
			local bossKind = Config.BOSSES[boss].kind
			coins += Config.ENEMIES[bossKind].reward * (if size == "Mini" then 0.5 else 1) * info.killPay
		end
		tough += waveTough
		if wave > rounds - 5 then
			lateTough += waveTough
		end
		if wave < rounds then
			coins += MatchRules.clearCoins(wave, stage)
		end
	end
	return tough, coins, lateTough
end

local out = {
	"Assumptions:",
	"- Solo; every enemy killed; Dares as expected values (armor odds, Crowned's Elites, HP and speed; their armor and Elites raise kill pay as in game)",
	"- Toughness counts HP plus armor HP, times Dare speed (less time in reach); auras, Hasty's dodging and armor's status immunity not counted",
	"- Ratio: run toughness / run coins, as a multiple of the map's stage 1. Late: the last 5 waves' toughness / run coins",
	"",
}
for _, map in Config.SURVIVAL_MAPS do
	if map.test then
		continue
	end
	table.insert(out, `{map.title} ({map.group}, {MatchRules.rounds(map.id)} waves)`)
	table.insert(out, "| Stage | Toughness | Coins | Ratio | Late | Step |")
	table.insert(out, "|---|---|---|---|---|---|")
	local base, baseLate, last
	for stage = 1, #Config.STAGES do
		local tough, coins, late = run(map.id, stage)
		local ratio = tough / coins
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
return table.concat(out, "\n")

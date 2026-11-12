--!strict
-- Survival waves (user 2026-11-12, replacing the hand-written lists): `build` makes a run's waves from its map's
-- group (Config.MAP_GROUP_RUNS: how many) and its stage (Config.STAGES: counts), the same every time, so players can
-- learn what comes when. Each wave brings in at most one new thing (Config.WAVE_TYPES), spread over the waves that
-- send no boss; the run ends on its boss with the Mini 2 waves before (BossRules.waveBoss), whose waves send a
-- lighter escort. Config.WAVE_BUILD sets the sizes and shares. Server-only, so clients can't read what's coming.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BossRules = require(ReplicatedStorage.Shared.BossRules)
local Config = require(ReplicatedStorage.Shared.Config)
local MapRules = require(ReplicatedStorage.Shared.MapRules)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Types = require(ReplicatedStorage.Shared.Types)

local SurvivalWaves = {}

local BUILD = Config.WAVE_BUILD
local FLYING = Config.FLYING
-- The kinds `mix` shares a wave among, in group order.
local KINDS: { Types.EnemyKind } = { "Goblin", "Orc", "Ogre", "GoblinArcher", "OrcShaman" }
-- Seconds into the wave each kind's group starts; its armored group comes ARMOR_LATER after.
local DELAY: { [string]: number } = { Goblin = 0, Orc = 2, Ogre = 5, GoblinArcher = 4, OrcShaman = 6 }
local ARMOR_LATER = 3
-- Auras in the order they come in after the first (one more each wave), and the armor sets worn once shields are
-- in, lightest first.
local AURAS: { Types.AuraId } = { "Swift", "Jamming", "Mending", "Warding", "Gloom" }
local ARMOR_SETS: { { Types.ArmorId } } = {
	{ "Helmet" },
	{ "Shield", "Helmet" },
	{ "Helmet", "Chestplate" },
	{ "Shield", "Helmet", "Chestplate" },
}
-- The kinds aura carriers and Elites are, taken in turn from those already in.
local CARRIERS: { Types.EnemyKind } = { "Orc", "Goblin", "Ogre" }
local ELITES: { Types.EnemyKind } = { "Orc", "Ogre", "GoblinArcher", "OrcShaman", "Goblin" }

local function round(value: number): number
	return math.floor(value + 0.5)
end

local function lerp(from: number, to: number, alpha: number): number
	return from + (to - from) * alpha
end

-- How far wave `wave` is from wave `from` to the run's last (`rounds`), 0 to 1.
local function along(wave: number, from: number, rounds: number): number
	if rounds <= from then
		return 1
	end
	return math.clamp((wave - from) / (rounds - from), 0, 1)
end

-- The wave each Config.WAVE_TYPES entry comes in on in a run of `rounds` waves: spread evenly over the waves that
-- send no boss, in order, the first on wave 1.
function SurvivalWaves.introWaves(rounds: number): { [string]: number }
	local slots = {}
	for wave = 1, rounds do
		if not BossRules.waveBoss(wave, rounds) then
			table.insert(slots, wave)
		end
	end
	local types = Config.WAVE_TYPES
	local result = {}
	for index, id in types do
		result[id] = slots[math.min(math.floor((index - 1) * #slots / #types) + 1, #slots)]
	end
	return result
end

-- Stage `stage`'s waves on map `map` (its group's rounds; an unknown stage plays Config.DEFAULT_STAGE).
function SurvivalWaves.build(map: string, stage: number): { Types.Wave }
	local rounds = MatchRules.rounds(map)
	local info = MapRules.get(map)
	local scale = MatchRules.stage(stage).count * (info and info.crowd or 1)
	local intro = SurvivalWaves.introWaves(rounds)
	local waves: { Types.Wave } = {}
	for wave = 1, rounds do
		local function has(id: string): boolean
			return intro[id] ~= nil and intro[id] <= wave
		end
		local function isNew(id: string): boolean
			return intro[id] == wave
		end
		local boss = BossRules.waveBoss(wave, rounds)
		local spread = lerp(BUILD.spread.from, BUILD.spread.to, along(wave, 1, rounds))
		local list: Types.Wave = {}
		local function add(kind: Types.EnemyKind, count: number, delay: number, extra: { [string]: any }?)
			if count < 1 then
				return
			end
			local group: Types.WaveGroup = {
				kind = kind,
				count = count,
				interval = if count > 1 then math.floor(spread / count * 20 + 0.5) / 20 else 0,
				delay = delay,
			}
			if extra then
				group.armor = extra.armor
				group.aura = extra.aura
				group.elite = extra.elite
			end
			table.insert(list, group)
		end

		-- The kinds in so far share the wave's size by `mix`; a kind's first wave sends just its `intro`.
		local size = (BUILD.size.first + BUILD.size.perWave * (wave - 1))
			* scale
			* (if boss then BUILD.escort[boss] else 1)
		local counts: { [string]: number } = {}
		local weights, fixed = 0, 0
		for _, kind in KINDS do
			if not has(kind) then
				continue
			elseif isNew(kind) and BUILD.intro[kind] then
				counts[kind] = BUILD.intro[kind]
				fixed += counts[kind]
			else
				weights += BUILD.mix[kind]
			end
		end
		for _, kind in KINDS do
			if has(kind) and not counts[kind] then
				counts[kind] = math.max(1, round(math.max(size - fixed, 1) * BUILD.mix[kind] / weights))
			end
		end

		-- Armor: from its first wave a growing share of each armorable kind wears it, Helmets alone until shields
		-- come in, then heavier sets as the run goes on (the shields' first wave puts them on the Orcs).
		local armorShare = if has("Helmet")
			then lerp(BUILD.armor.from, BUILD.armor.to, along(wave, intro.Helmet, rounds))
			else 0
		local others = 0
		for index, kind in KINDS do
			local count = counts[kind]
			if not count then
				continue
			end
			local armored = 0
			if armorShare > 0 and table.find(BUILD.armorable, kind) and not isNew(kind) then
				armored = round(count * armorShare)
				if kind == "Orc" and count >= 2 and (isNew("Helmet") or isNew("Shield")) then
					armored = math.max(armored, 1)
				end
			end
			add(kind :: Types.EnemyKind, count - armored, DELAY[kind])
			if armored > 0 then
				local set = ARMOR_SETS[1]
				if kind == "Orc" and isNew("Shield") then
					set = ARMOR_SETS[2]
				elseif has("Shield") then
					local sets = math.min(#ARMOR_SETS, 2 + wave - intro.Shield)
					set = ARMOR_SETS[(index + wave) % sets + 1]
				end
				add(kind :: Types.EnemyKind, armored, DELAY[kind] + ARMOR_LATER, { armor = table.clone(set) })
			end
			others += count
		end

		-- One-off carriers: auras (only Swift on their first wave, one more aura each wave after) and Elites.
		local function inTurn(kinds: { Types.EnemyKind }, turn: number): Types.EnemyKind
			local open: { Types.EnemyKind } = {}
			for _, kind in kinds do
				if has(kind) then
					table.insert(open, kind)
				end
			end
			return open[turn % #open + 1]
		end
		if has("Swift") then
			local count = if isNew("Swift")
				then 1
				else round(lerp(BUILD.auras.from, BUILD.auras.to, along(wave, intro.Swift, rounds)))
			local known = math.min(#AURAS, 1 + wave - intro.Swift)
			for turn = 1, count do
				local aura = if isNew("Swift") then AURAS[1] else AURAS[(wave + turn) % known + 1]
				add(inTurn(CARRIERS, wave + turn), 1, math.min(3 + turn * 2.5, spread), { aura = aura })
			end
		end
		if has("Elite") then
			local count = if isNew("Elite")
				then 1
				else round(lerp(BUILD.elites.from, BUILD.elites.to, along(wave, intro.Elite, rounds)))
			for turn = 1, count do
				add(inTurn(ELITES, wave + turn), 1, math.min(6 + turn * 3, spread), { elite = true })
			end
		end

		-- Flyers on top: a share of the others growing over the run (Config.FLYING).
		if has("GliderGoblin") then
			local share = lerp(FLYING.shareFrom, FLYING.shareTo, along(wave, intro.GliderGoblin, rounds))
			local count = if isNew("GliderGoblin")
				then BUILD.intro.GliderGoblin
				else math.max(FLYING.least, round(others * share))
			table.insert(list, { kind = "GliderGoblin", count = count, interval = 2, delay = FLYING.delay })
		end
		table.insert(waves, list)
	end
	return waves
end

return SurvivalWaves

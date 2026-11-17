--!strict
-- Pure match rules plus the attribute names MatchService sets for clients. Testable through MCP.
local Config = require(script.Parent.Config)
local LoadoutRules = require(script.Parent.LoadoutRules)
local MapRules = require(script.Parent.MapRules)
local Types = require(script.Parent.Types)
local Validate = require(script.Parent.Validate)

local MatchRules = {}

MatchRules.STATE_FOLDER = "MatchState"

-- Where each attribute lives:
-- Match place:
--   ReplicatedStorage.MatchState: Phase, PhaseEndsAt, Wave, WaveCount (waves to win), PlayerCount (incl. party
--     members still arriving, Config.PARTY_JOIN_TIMEOUT), ReadyCount,
--     CoreHp, CoreMaxHp, EnemiesLeft (to spawn + alive), Score (the team's, EnemyRules.killScore, less Config.DOWN_SCORE a down), ScoreLost (the score downs took this run; the HUD pops "-N" as it grows), Result (Types.MatchResult, set when the match ends),
--     SurrenderEndsAt (the running vote's end), SurrenderYes, SurrenderNo, SurrenderBy (UserId of who started it; their yes is locked in), SurrenderReadyAt (when a new vote may start),
--     BuyInDeclines (players who declined the running buy-in offer), BuyInBy (display name of who bought it),
--     Sandbox (true in a Studio test match and the test range: LoadoutRules.pool, Config.SANDBOX_COINS; set before it replicates),
--     Range (true in the test range, mode "Range"; its lanes are RangeRules attributes here),
--     BossNext (in the build phase: the name of the boss leading the coming wave, nil for none), BossNextMini (true
--     when that is a Mini),
--     TutorialNew (in a Survival run's build phase: Config.TUTORIAL_CARDS ids the coming wave brings in first,
--     comma-joined; players below ACCOUNT_LEVEL.earlyLevels see their cards),
--     NextEnemies (in a build phase: the coming wave's enemies, MatchRules.encodeNextEnemies; route ghosts wear
--     them; nil in the range),
--     Stage (a Survival run's stage, Config.STAGES; nil in the range and in the tutorial match),
--     Map (the arena's id; MapRules.get gives a Survival map's title),
--     NextStage (after a won full Survival run below the last stage: the next stage, which the end screen offers to
--     play), Leader (the UserId who may pick that: the first party member still here, else the first player here),
--     NextRun (the stage the team is being sent to, once the leader picked it)
--   A checkpoint gate (Model tagged CheckpointGate in the arena, CheckpointService): CheckpointHp, CheckpointMaxHp,
--     CheckpointBroken (true once it fell; it stays down for the run)
--   A sub-core (Model tagged SubCore in the arena, SubCoreService): SubCoreHp, SubCoreMaxHp, SubCoreFallen (true
--     once it fell; it stays down for the run, unless a buy-in puts it back); on MatchState SubCoreFell = the wave
--     a sub-core fell on (nil while all stand)
--   Player: InMatch, Ready, SurrenderVote (true/false in the running vote, nil = not voted), BuyInDeclined,
--     AutoReady (the HUD's AUTO check: true = on; off at each run's start), AutoReadyAt (when Auto Ready readies
--     them this build phase; nil = it won't)
-- Times are workspace:GetServerTimeNow() values; 0 means no timer.

-- One look a coming wave sends (ATTR.NextEnemies): `count` enemies of `kind` wearing `armor`, Elites or not.
export type NextEnemy = { kind: Types.EnemyKind, count: number, armor: { Types.ArmorId }, elite: boolean }

-- `wave`'s enemies as an ATTR.NextEnemies string: one "Kind*count" entry per look, its armor pieces after "+" and
-- "!" for Elites, ";"-joined (e.g. "Goblin*6;Orc*2+Helmet;Ogre*1!"); nil for none. Bosses aren't in a wave's list.
function MatchRules.encodeNextEnemies(wave: Types.Wave?): string?
	if not wave then
		return nil
	end
	local order: { string } = {}
	local counts: { [string]: number } = {}
	for _, group in wave do
		local key: string = group.kind
		if group.armor then
			key ..= "+" .. table.concat(group.armor, "+")
		end
		if group.elite then
			key ..= "!"
		end
		if not counts[key] then
			table.insert(order, key)
		end
		counts[key] = (counts[key] or 0) + group.count
	end
	local entries = {}
	for _, key in order do
		local at = string.find(key, "[+!]") or #key + 1
		table.insert(entries, `{string.sub(key, 1, at - 1)}*{counts[key]}{string.sub(key, at)}`)
	end
	return if #entries > 0 then table.concat(entries, ";") else nil
end

-- An ATTR.NextEnemies string's looks (unknown kinds and armor left out); empty for nil.
function MatchRules.decodeNextEnemies(text: unknown): { NextEnemy }
	local result: { NextEnemy } = {}
	if typeof(text) ~= "string" then
		return result
	end
	for _, entry in string.split(text, ";") do
		local kind, count, rest = string.match(entry, "^(%w+)%*(%d+)(.*)$")
		if not kind or not (Config.ENEMIES :: any)[kind] then
			continue
		end
		local armor: { Types.ArmorId } = {}
		for piece in string.gmatch(rest :: string, "%+(%w+)") do
			if (Config.ARMOR :: any)[piece] then
				table.insert(armor, piece :: Types.ArmorId)
			end
		end
		table.insert(result, {
			kind = kind :: Types.EnemyKind,
			count = tonumber(count) :: number,
			armor = armor,
			elite = string.find(rest :: string, "!", 1, true) ~= nil,
		})
	end
	return result
end
MatchRules.ATTR = table.freeze({
	Phase = "Phase",
	PhaseEndsAt = "PhaseEndsAt",
	Wave = "Wave",
	WaveCount = "WaveCount",
	PlayerCount = "PlayerCount",
	ReadyCount = "ReadyCount",
	CoreHp = "CoreHp",
	CoreMaxHp = "CoreMaxHp",
	-- The Core skin (CosmeticRules) the Core wears (MatchRules.pickCoreSkin); nil for none.
	CoreSkin = "CoreSkin",
	EnemiesLeft = "EnemiesLeft",
	Score = "Score",
	ScoreLost = "ScoreLost",
	Result = "Result",
	InMatch = "InMatch",
	Ready = "Ready",
	AutoReady = "AutoReady",
	AutoReadyAt = "AutoReadyAt",
	SurrenderEndsAt = "SurrenderEndsAt",
	SurrenderYes = "SurrenderYes",
	SurrenderNo = "SurrenderNo",
	SurrenderBy = "SurrenderBy",
	SurrenderReadyAt = "SurrenderReadyAt",
	SurrenderVote = "SurrenderVote",
	BuyInDeclines = "BuyInDeclines",
	BuyInBy = "BuyInBy",
	Sandbox = "Sandbox",
	Range = "Range",
	BossNext = "BossNext",
	BossNextMini = "BossNextMini",
	-- How many enemy spawns are open (nil: all), and true in the build phase before a wave that opens a new one.
	OpenLanes = "OpenLanes",
	NewLane = "NewLane",
	TutorialNew = "TutorialNew",
	NextEnemies = "NextEnemies",
	Stage = "Stage",
	Map = "Map",
	NextStage = "NextStage",
	Leader = "Leader",
	NextRun = "NextRun",
	BuyInDeclined = "BuyInDeclined",
	CheckpointHp = "CheckpointHp",
	CheckpointMaxHp = "CheckpointMaxHp",
	CheckpointBroken = "CheckpointBroken",
	SubCoreHp = "SubCoreHp",
	SubCoreMaxHp = "SubCoreMaxHp",
	SubCoreFallen = "SubCoreFallen",
	SubCoreFell = "SubCoreFell",
	-- The run's kind (Types.RunKind, MatchRules.kindOf); nil off a Survival run (the tutorial, range, Practice Yard).
	RunKind = "RunKind",
})

-- Each run kind's tag: its icon (Icons) and the one line why, for the pad card, the HUD and the end screen.
MatchRules.KINDS = table.freeze({
	Casual = table.freeze({ icon = "Casual", line = "Robux helpers on · Casual boards" }),
	Competitive = table.freeze({ icon = "Competitive", line = "No Robux helpers · Competitive boards" }),
}) :: { [string]: { icon: string, line: string } }

-- A run's kind from its setup: Survival only (nil for the tutorial, range and Practice Yard); a Challenge run is
-- always Competitive.
function MatchRules.kindOf(setup: Types.MatchSetup): Types.RunKind?
	if setup.mode ~= "Survival" then
		return nil
	end
	return if setup.competitive == true or setup.challenge ~= nil then "Competitive" else "Casual"
end

-- The build phase ends early when there is at least one player and all of them are ready.
-- Whether `value` is a stage (a whole number from 1 to #Config.STAGES).
function MatchRules.isStage(value: unknown): boolean
	return type(value) == "number" and value == math.floor(value) and value >= 1 and value <= #Config.STAGES
end

-- Stage `stage`'s Config.STAGES entry; anything else gets Config.DEFAULT_STAGE's.
function MatchRules.stage(stage: unknown): Types.StageInfo
	return Config.STAGES[if MatchRules.isStage(stage) then stage :: number else Config.DEFAULT_STAGE]
end

-- What a kill worth `coins` (armor and Combo Multiplier in) pays on stage `stage`, before the team's shares.
function MatchRules.killCoins(coins: number, stage: unknown): number
	return math.round(coins * MatchRules.stage(stage).killPay)
end

-- The team's score after a player goes down from `score`, and how much the down took: Config.DOWN_SCORE, never
-- below 0.
function MatchRules.afterDown(score: number): (number, number)
	local lost = math.clamp(Config.DOWN_SCORE, 0, math.max(score, 0))
	return score - lost, lost
end

-- What clearing wave `wave` pays each player on stage `stage` (Config.WAVE_CLEAR_COINS times its `clearPay`).
function MatchRules.clearCoins(wave: number, stage: unknown): number
	local clear = Config.WAVE_CLEAR_COINS
	return math.round((clear.base + clear.perWave * wave) * MatchRules.stage(stage).clearPay)
end

-- Map `map`'s group run (Config.MAP_GROUP_RUNS); an unknown map gets the Normal group's.
function MatchRules.groupRun(map: unknown): Types.GroupRun
	local info = MapRules.get(map)
	local group: Types.MapGroup = if info then info.group else "Normal"
	return Config.MAP_GROUP_RUNS[group]
end

-- Enemy HP times this on map `map`'s stage `stage`: the stage's `hp` times its group's `hp` trim (MAP_GROUP_RUNS)
-- and the map's own `hp` (SURVIVAL_MAPS), to two decimals.
function MatchRules.stageHp(map: unknown, stage: unknown): number
	local index = if MatchRules.isStage(stage) then stage :: number else Config.DEFAULT_STAGE
	local trim = MatchRules.groupRun(map).hp[index] or 1
	local info = MapRules.get(map)
	local own = if info then info.hp or 1 else 1
	return math.round(MatchRules.stage(stage).hp * trim * own * 100) / 100
end

-- How many waves every stage of map `map` plays (its group's `rounds`).
function MatchRules.rounds(map: unknown): number
	return MatchRules.groupRun(map).rounds
end

-- The boss that ends stage `stage` of map `map` (its group's `bosses`).
function MatchRules.stageBoss(map: unknown, stage: unknown): Types.BossId
	local bosses = MatchRules.groupRun(map).bosses
	local index = if MatchRules.isStage(stage) then stage :: number else Config.DEFAULT_STAGE
	return bosses[math.min(index, #bosses)]
end

-- How many of map `map`'s `total` enemy spawns are open on wave `wave` (its group's `lanes`; the last entry opens
-- every spawn left). The last `held` spawns belong to sub-cores, outside the timer: shut while theirs stand, and once
-- `freed` of them fell, every spawn but the ones still held opens (at least one spawn stays open).
function MatchRules.openLanes(map: unknown, wave: number, total: number, held: number?, freed: number?): number
	local holds = math.clamp(held or 0, 0, math.max(0, total - 1))
	local loose = math.clamp(freed or 0, 0, holds)
	if loose > 0 then
		return total - holds + loose
	end
	total -= holds
	local lanes = MatchRules.groupRun(map).lanes
	local count = 0
	for _, at in lanes do
		if wave >= at then
			count += 1
		end
	end
	if count == #lanes then
		return total
	end
	return math.min(count, total)
end

function MatchRules.allReady(readyCount: number, playerCount: number): boolean
	return playerCount > 0 and readyCount >= playerCount
end

-- When the build phase ends (0 = no timer): no timer while nobody is ready, a `countdown` from the first
-- ready-up, and the running timer kept while anyone stays ready. Once all `playerCount` are ready it drops to
-- `allCountdown` from now (never later than it was).
function MatchRules.buildEndsAt(
	endsAt: number,
	readyCount: number,
	playerCount: number,
	now: number,
	countdown: number,
	allCountdown: number
): number
	if readyCount == 0 then
		return 0
	end
	local ends = if endsAt > 0 then endsAt else now + countdown
	return if MatchRules.allReady(readyCount, playerCount) then math.min(ends, now + allCountdown) else ends
end

-- Whether players may build, sell and shop in `phase`: the build phase, or the Perk phase before it (the thread
-- pick waits while the team builds; user 2026-11-11).
function MatchRules.isBuildTime(phase: unknown): boolean
	return phase == "Build" or phase == "Perk"
end

-- Whether the shop is open in `phase`: all run, combat too (playtest 2026-11-12: reaching the stall was cut short
-- when others readied up early). Loadout swaps stay in the build phase.
function MatchRules.isShopTime(phase: unknown): boolean
	return MatchRules.isBuildTime(phase) or phase == "Combat"
end

-- The wave whose build time it is in `phase` at wave `wave`: the Perk phase belongs to the next wave's.
function MatchRules.buildWave(phase: unknown, wave: number): number
	return if phase == "Perk" then wave + 1 else wave
end

-- When the perk pick ends (0 = no timer): never solo; in a party, `pickTime` from the first pick, then kept.
function MatchRules.perkEndsAt(
	endsAt: number,
	picked: number,
	playerCount: number,
	now: number,
	pickTime: number
): number
	if endsAt > 0 then
		return endsAt
	end
	return if playerCount > 1 and picked > 0 then now + pickTime else 0
end

-- When the perk pick ends once everyone has picked: `lockTime` from now to change their minds (user 2026-11-11:
-- accidental clicks), or sooner if the party timer `endsAt` runs out first.
function MatchRules.perkLockEndsAt(endsAt: number, now: number, lockTime: number): number
	return if endsAt > 0 then math.min(endsAt, now + lockTime) else now + lockTime
end

-- Yes votes a surrender needs: more than half the players.
function MatchRules.surrenderNeeded(playerCount: number): number
	return playerCount // 2 + 1
end

-- A surrender vote passes once more than half the players say yes and fails once that can no longer happen.
-- Nil while it is still open.
function MatchRules.surrenderOutcome(yes: number, no: number, playerCount: number): ("Passed" | "Failed")?
	local needed = MatchRules.surrenderNeeded(playerCount)
	if yes >= needed then
		return "Passed"
	elseif playerCount - no < needed then
		return "Failed"
	end
	return nil
end

-- When the buy-in offer closes after its declines went from `before` to `declines` of `playerCount` players:
-- within Config.BUY_IN_ALL_DECLINED_TIME once everyone has declined, Config.BUY_IN_DECLINE_TIME from the
-- first decline, otherwise (and never later than) `endsAt`.
function MatchRules.buyInEndsAt(
	endsAt: number,
	before: number,
	declines: number,
	playerCount: number,
	now: number
): number
	if playerCount > 0 and declines >= playerCount then
		return math.min(endsAt, now + Config.BUY_IN_ALL_DECLINED_TIME)
	elseif before == 0 and declines > 0 then
		return math.min(endsAt, now + Config.BUY_IN_DECLINE_TIME)
	end
	return endsAt
end

local isSetup = Validate.struct({
	mode = Validate.oneOf({ "Survival", "Range", "Tutorial" }),
	map = Validate.string(64),
	party = Validate.array(Validate.integer(1, 2 ^ 53), Config.SURVIVAL_MAX_PLAYERS),
	weapons = Validate.optional(
		Validate.map(Validate.string(20), Validate.oneOf(LoadoutRules.SANDBOX_WEAPONS), Config.SURVIVAL_MAX_PLAYERS)
	),
	traps = Validate.optional(
		Validate.map(
			Validate.string(20),
			Validate.array(Validate.oneOf(LoadoutRules.SANDBOX_TRAPS), Config.LOADOUT_SLOTS),
			Config.SURVIVAL_MAX_PLAYERS
		)
	),
	stage = Validate.optional(Validate.integer(1, #Config.STAGES)),
	-- Types.ChallengeRef (ChallengeRules.KINDS).
	challenge = Validate.optional(Validate.struct({
		kind = Validate.oneOf({ "Daily", "Weekly" }),
		period = Validate.integer(0, 2 ^ 31),
	})),
	competitive = Validate.optional(Validate.boolean()),
})

-- A reserved server's setup note (Common.Teleport), as a fresh MatchSetup, or nil unless it is one the lobby could
-- have written: a known mode and its map (the test range only on Config.RANGE_MAP, the tutorial solo on
-- Config.TUTORIAL_MATCH.map, Survival on a MapRules map), a party of 1 to
-- SURVIVAL_MAX_PLAYERS user ids, a weapon and up to Config.LOADOUT_SLOTS different traps each (locked ones too: the
-- match checks them against each player's unlocks, LoadoutService.checkUnlocks), and a stage, if any, and a Daily or
-- Weekly Challenge (Survival only), and whether it's Competitive (Survival only).
function MatchRules.parseSetup(data: unknown): Types.MatchSetup?
	if not isSetup(data) then
		return nil
	end
	local raw = data :: {
		mode: Types.MatchMode,
		map: string,
		party: { number },
		weapons: { [string]: Types.WeaponId }?,
		traps: { [string]: { Types.DefenseId } }?,
		stage: number?,
		challenge: Types.ChallengeRef?,
		competitive: boolean?,
	}
	local mapOk = if raw.mode == "Range"
		then raw.map == Config.RANGE_MAP
		elseif raw.mode == "Tutorial" then raw.map == Config.TUTORIAL_MATCH.map and #raw.party == 1
		else MapRules.isSurvival(raw.map)
	-- Only a Survival run plays a Challenge.
	local challengeOk = raw.challenge == nil or raw.mode == "Survival"
	-- Only a Survival run is Casual or Competitive.
	local kindOk = raw.competitive == nil or raw.mode == "Survival"
	if not mapOk or not challengeOk or not kindOk or #raw.party == 0 then
		return nil
	end
	local traps: { [string]: { Types.DefenseId } }? = nil
	if raw.traps then
		traps = {}
		for userId, picks in raw.traps do
			if not LoadoutRules.isUnique(picks) then
				return nil
			end
			(traps :: { [string]: { Types.DefenseId } })[userId] = table.clone(picks)
		end
	end
	return {
		mode = raw.mode,
		map = raw.map,
		party = table.clone(raw.party),
		weapons = raw.weapons and table.clone(raw.weapons),
		traps = traps,
		stage = raw.stage,
		challenge = if raw.challenge then { kind = raw.challenge.kind, period = raw.challenge.period } else nil,
		competitive = raw.competitive,
	}
end

-- A nil party lets anyone in (a test match).
-- Who dresses the team's Core and in which Core skin: the party leader (`leader`, the first of MatchSetup.party) if
-- they're here with one equipped; else a random one of `worn` (players here, each with their equipped Core skin or nil)
-- who has one. Without `reroll` the current wearer (`current`) keeps it while they still have one, so joins, leaves and
-- changes don't reshuffle; with it (each new wave) the pick avoids the current wearer and, where it can, their skin.
function MatchRules.pickCoreSkin(
	leader: number?,
	worn: { { userId: number, skin: string? } },
	current: number?,
	random: Random,
	reroll: boolean?
): (number?, string?)
	local options = {}
	local currentSkin: string? = nil
	for _, entry in worn do
		if entry.skin then
			if entry.userId == leader then
				return entry.userId, entry.skin
			end
			table.insert(options, entry)
			if entry.userId == current then
				currentSkin = entry.skin
			end
		end
	end
	if currentSkin and not reroll then
		return current, currentSkin
	end
	-- Narrows to the options not matching `keep` while any are left.
	local function avoid(keep: (entry: { userId: number, skin: string? }) -> boolean)
		local narrowed = {}
		for _, entry in options do
			if keep(entry) then
				table.insert(narrowed, entry)
			end
		end
		if #narrowed > 0 then
			options = narrowed
		end
	end
	avoid(function(entry)
		return entry.userId ~= current
	end)
	avoid(function(entry)
		return entry.skin ~= currentSkin
	end)
	if #options == 0 then
		return nil, nil
	end
	local entry = options[random:NextInteger(1, #options)]
	return entry.userId, entry.skin
end

function MatchRules.isInParty(party: { number }?, userId: number): boolean
	return party == nil or table.find(party, userId) ~= nil
end

-- True when `position` is over the pad's top face and at most `height` studs above it.
function MatchRules.isOnPad(padCFrame: CFrame, padSize: Vector3, position: Vector3, height: number): boolean
	local offset = padCFrame:PointToObjectSpace(position)
	local top = padSize.Y / 2
	return math.abs(offset.X) <= padSize.X / 2
		and math.abs(offset.Z) <= padSize.Z / 2
		and offset.Y >= top
		and offset.Y <= top + height
end

-- Whole seconds until `endsAt`, never negative.
function MatchRules.secondsLeft(endsAt: number, now: number): number
	return math.max(0, math.ceil(endsAt - now))
end

-- 65 -> "1:05"
function MatchRules.formatTime(seconds: number): string
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

return MatchRules

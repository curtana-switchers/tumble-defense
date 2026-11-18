--!strict
-- Runs this server's one match for a party in an arena: build and combat phases with timers and ready-up,
-- the Core's HP, and the waves each combat phase sends (EnemyService). Clearing the last wave wins; the Core
-- falling or a passed surrender vote (MatchRules.surrenderOutcome) loses. Either way the end screen shows, then everyone goes back to the lobby.
-- The first time the Core falls, the wave is cleared and the team gets the defeat buy-in offer instead (phase
-- BuyIn, MatchRules.buyInEndsAt): one Config.PRODUCTS.BuyIn purchase (Marketplace) puts the Core back to its HP
-- at the wave's start (and the checkpoint gates, CheckpointService) and retries the wave after a fresh build
-- phase; so does a Second Chance from a player's stock or bought with Cogs there (RequestSecondChance); the offer
-- running out loses. Each checkpoint gate standing at a wave's clear pays Config.CHECKPOINT.holdCoins.
-- Each won round but the last opens the Perk phase: every player picks a perk card (PerkService) before the
-- next build phase, which starts Config.PERK_LOCK_TIME after all have picked (MatchRules.perkLockEndsAt). In a
-- party the rest have Config.PERK_PICK_TIME after the first pick (MatchRules.perkEndsAt; a perk product's purchase
-- prompt adds some), then get a random thread (PerkService.autoPick) they can change in that same countdown. Everyone ready drops the build timer to 3-2-1.
-- Auto Ready (the HUD's AUTO check, ATTR.AutoReady, off at each run's start) readies a player Config.AUTO_READY_GRACE
-- into each build phase, or after they tick it, unless they pressed Ready or Unready themselves (scheduleAutoReady).
-- A Survival run plays its map's waves for its stage (SurvivalWaves.build; setup.stage) with the stage's enemy HP
-- and its Dares always on (PerkService.setStageDares). The stage's boss (MatchRules.stageBoss; BossService) leads the
-- last wave and its Mini the wave 2 before (BossRules.waveBoss), announced in the build phase before (BossNext).
-- A Daily or Weekly Challenge run (setup.challenge; ChallengeRules.roll) is a Survival run on its map and stage with
-- its Dares on top, everyone on its loadout at Config.CHALLENGE.level, and no swaps, Robux offers, Second Chance or
-- next stage.
-- Each build phase names what the coming wave brings in first (TutorialNew; TutorialHints shows the cards to
-- players below account level 10). Contextual
-- Robux offers are OfferService's. The team's Dares add
-- armor and auras to spawns and pay for their kills.
-- The match starts when the first party member arrives; others join as they arrive, and until then (or
-- Config.PARTY_JOIN_TIMEOUT) they count toward ready-up and surrender votes. A player who leaves mid-match
-- and comes back picks up their run (coins, loadout, perks, buffs, Speed Boots; kept by UserId). Characters and HP are
-- PlayerService's, loadouts LoadoutService's (swapped only in the build phase), shops ShopService's (restocked
-- each build phase). Wallets are EconomyService's (kills
-- pay everyone a share) and defenses DefenseService's (placed and sold only in the build phase; they fight
-- on their own).
-- The test range (mode "Range", RangeService) has no waves and no Core to lose: it stays in the build phase with
-- the sandbox's loadout and coins, and ends only by surrender. The Practice Yard (mode "Practice", PracticeService) is
-- the range on its own map with each player's own loadout and the sandbox's coins, one lane each; it never ends (players
-- come and go: the menu's Leave and the exit pad). The tutorial match (mode "Tutorial", TutorialService) plays
-- Config.TUTORIAL_MATCH's waves with the new player's loadout, free swaps, weak gates and no Robux offers; its beat
-- runner locks inputs (RemoteService's gate) and the Core never drops under TutorialService.coreFloor, but in its
-- scripted loss, which retries the wave.
-- State reaches clients as attributes (MatchRules.ATTR); intents arrive through RemoteService.
-- Analytics: each player's run is a "Run" funnel (1 = joined, then one step per wave reached), plus
-- RunEnded, Quit and the Second Chance offer's events.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local AccountLevel = require(ServerScriptService.Common.AccountLevel)
local Analytics = require(ServerScriptService.Common.Analytics)
local Onboarding = require(ServerScriptService.Common.Onboarding)
local Stock = require(ServerScriptService.Common.Stock)
local StockRules = require(ReplicatedStorage.Shared.StockRules)
local BossRules = require(ReplicatedStorage.Shared.BossRules)
local AuraService = require(script.Parent.AuraService)
local MatchClock = require(ReplicatedStorage.Shared.MatchClock)
local SummonService = require(script.Parent.SummonService)
local TipService = require(script.Parent.TipService)
local BossService = require(script.Parent.BossService)
local BuffService = require(script.Parent.BuffService)
local ChallengeRules = require(ReplicatedStorage.Shared.ChallengeRules)
local CheckpointService = require(script.Parent.CheckpointService)
local CodexService = require(script.Parent.CodexService)
local Config = require(ReplicatedStorage.Shared.Config)
local Cosmetics = require(ServerScriptService.Common.Cosmetics)
local CosmeticRules = require(ReplicatedStorage.Shared.CosmeticRules)
local DefenseService = require(script.Parent.DefenseService)
local EconomyService = require(script.Parent.EconomyService)
local EmblemRules = require(ReplicatedStorage.Shared.EmblemRules)
local EnemyRules = require(ReplicatedStorage.Shared.EnemyRules)
local EnemyService = require(script.Parent.EnemyService)
local FormLevels = require(ServerScriptService.Common.FormLevels)
local LoadoutRules = require(ReplicatedStorage.Shared.LoadoutRules)
local LoadoutService = require(script.Parent.LoadoutService)
local MapProgress = require(ServerScriptService.Common.MapProgress)
local MapRules = require(ReplicatedStorage.Shared.MapRules)
local MapService = require(script.Parent.MapService)
local Marketplace = require(ServerScriptService.Common.Marketplace)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local ModifierRules = require(ReplicatedStorage.Shared.ModifierRules)
local OfferService = require(script.Parent.OfferService)
local PerkRules = require(ReplicatedStorage.Shared.PerkRules)
local PerkService = require(script.Parent.PerkService)
local PlayerService = require(script.Parent.PlayerService)
local PracticeRules = require(ReplicatedStorage.Shared.PracticeRules)
local PracticeService = require(script.Parent.PracticeService)
local RangeService = require(script.Parent.RangeService)
local RouteService = require(script.Parent.RouteService)
local RangeRules = require(ReplicatedStorage.Shared.RangeRules)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local ShopRules = require(ReplicatedStorage.Shared.ShopRules)
local ShopService = require(script.Parent.ShopService)
local ProgressService = require(script.Parent.ProgressService)
local StatsService = require(script.Parent.StatsService)
local SubCoreService = require(script.Parent.SubCoreService)
local SurfaceService = require(script.Parent.SurfaceService)
local SurvivalWaves = require(script.Parent.Parent.SurvivalWaves)
local Teleport = require(ServerScriptService.Common.Teleport)
local TutorialFlag = require(ServerScriptService.Common.TutorialFlag)
local TutorialRules = require(ReplicatedStorage.Shared.TutorialRules)
local TutorialService = require(script.Parent.TutorialService)
local VariantRules = require(ReplicatedStorage.Shared.VariantRules)
local TestRules = require(ReplicatedStorage.Shared.TestRules)
local Types = require(ReplicatedStorage.Shared.Types)
local Validate = require(ReplicatedStorage.Shared.Validate)
local WaveRules = require(ReplicatedStorage.Shared.WaveRules)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)
local WeaponService = require(ServerScriptService.Common.WeaponService)

local ATTR = MatchRules.ATTR

-- What a player who left mid-match had, to pick back up if they return.
type Run = {
	coins: number,
	weapon: Types.WeaponId,
	slots: { [number]: Types.DefenseId },
	-- Their rented slots (LoadoutService.rentalsOf).
	rentals: { [number]: Types.DefenseId },
	perks: Types.PerkSet,
	buffs: { [string]: ModifierRules.Buff },
	boots: boolean,
	-- Their shop and the build phase it was stocked for (`buildKey`), kept if they come back in that phase.
	shop: ShopService.Shop?,
	shopFor: string,
}

type Match = {
	setup: Types.MatchSetup,
	arena: Model,
	players: { Player },
	phase: Types.MatchPhase,
	phaseEndsAt: number,
	waves: { Types.Wave },
	wave: number,
	-- The run's stage (Config.STAGES): its waves' counts, enemy HP and Dares.
	stage: number,
	-- The team's score: each kill adds EnemyRules.killScore, each player down takes Config.DOWN_SCORE (never below 0).
	score: number,
	-- What downs took off the score this run (MatchRules.afterDown).
	scoreLost: number,
	coreHp: number,
	-- The Core's HP when this wave's combat phase started.
	waveStartHp: number,
	-- Whether the buy-in was offered (once per match) and whether a purchase prompt has extended the offer.
	buyInOffered: boolean,
	buyInExtended: boolean,
	-- This combat phase's spawns, the next one to spawn, and when the phase started.
	spawns: { Types.WaveSpawn },
	nextSpawn: number,
	combatStartedAt: number,
	-- The running surrender vote's end (0 = none) and when the next one may start.
	surrenderEndsAt: number,
	surrenderReadyAt: number,
	-- UserIds of party members not here yet, counted as players until `awaitUntil` (0 = no longer).
	awaiting: { [number]: true },
	awaitUntil: number,
}

local MatchService = {}

local state = Instance.new("Folder")
state.Name = MatchRules.STATE_FOLDER

local match: Match
-- Groups this match's funnel steps (one match per server).
local session = HttpService:GenerateGUID(false)
-- A test match in Studio with Workspace TestSandbox true, or the Testing Range (MatchRules.ATTR.Sandbox): any loadout,
-- swaps free, Config.SANDBOX_COINS.
local sandbox = false
-- The test range (MatchRules.ATTR.Range): the Testing Range (a sandbox) or the Practice Yard.
local range = false
-- The Practice Yard (mode "Practice", PracticeService): the range's lanes with each player's own loadout, free, one
-- lane each, on a public server that never ends.
local practice = false
-- The tutorial match (mode "Tutorial", TutorialService): its own waves, no loss, no Robux offers, free swaps.
local tutorialMode = false
-- A Challenge run (setup.challenge, ChallengeRules): its map, stage, Dares and loadout at one form level for
-- everyone; no swaps, rentals, unlocks, Robux offers or Second Chance (a fair race); nil off one.
local challenge: Types.ChallengeRun? = nil

-- What kind of run this is, for analytics: Practice, Range, TutorialMatch, Challenge or Stage<n>.
local function runName(): string
	return if practice
		then "Practice"
		elseif range then "Range"
		elseif tutorialMode then "TutorialMatch"
		elseif challenge then "Challenge"
		else `Stage{match.stage}`
end

-- A run that counts as a player's first real one (Onboarding): not the tutorial, Practice Yard or Testing Range.
local function realRun(): boolean
	return not practice and not range and not tutorialMode
end
-- A Competitive run (MatchRules.kindOf; every Challenge run): no Robux in the run (no Robux offers, Second
-- Chance, VIP start coins, stock or Robux stall unlocks) and the only kind on the run boards. Off one, Casual.
local competitive = false
-- The spawns fallen sub-cores freed for this wave (SubCoreService.freed), the next of them in turn, and the extra
-- enemies owed to them so far (Config.SUB_CORE.extra a spawn; whole ones go out).
local freedSpawns: { number } = {}
local freedTurn = 0
local freedOwed = 0
-- Runs of players who left mid-match, by UserId.
local runs: { [number]: Run } = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

-- Players in the match, plus party members still on their way.
local function headcount(): number
	local count = #match.players
	if match.awaitUntil > 0 then
		for _ in match.awaiting do
			count += 1
		end
	end
	return count
end

local function refreshCounts()
	local ready = 0
	for _, player in match.players do
		if player:GetAttribute(ATTR.Ready) == true then
			ready += 1
		end
	end
	state:SetAttribute(ATTR.ReadyCount, ready)
	state:SetAttribute(ATTR.PlayerCount, headcount())
	if match.phase == "Build" then
		match.phaseEndsAt = MatchRules.buildEndsAt(
			match.phaseEndsAt,
			ready,
			headcount(),
			now(),
			Config.BUILD_READY_COUNTDOWN,
			Config.BUILD_ALL_READY_COUNTDOWN
		)
		state:SetAttribute(ATTR.PhaseEndsAt, match.phaseEndsAt)
	elseif match.phase == "BuyIn" then
		local declines = 0
		for _, player in match.players do
			if player:GetAttribute(ATTR.BuyInDeclined) == true then
				declines += 1
			end
		end
		local before = state:GetAttribute(ATTR.BuyInDeclines) :: number? or 0
		state:SetAttribute(ATTR.BuyInDeclines, declines)
		match.phaseEndsAt = MatchRules.buyInEndsAt(match.phaseEndsAt, before, declines, #match.players, now())
		state:SetAttribute(ATTR.PhaseEndsAt, match.phaseEndsAt)
	end
end

-- The week whose wave order a run plays (SurvivalWaves.order): a Challenge's own, else this one.
local function runWeek(): number
	return if challenge then ChallengeRules.waveWeek(challenge) else (ChallengeRules.week(os.time()))
end

-- Sets the run's waves: the tutorial match's own, else the map's for the stage (training runs dropped
-- 2026-11-07: every Survival run is a full run, so a new player's clear earns its emblem).
local function pickRun()
	if range then
		return
	end
	if tutorialMode then
		match.waves = Config.TUTORIAL_MATCH.waves
		state:SetAttribute(ATTR.WaveCount, #match.waves)
		state:SetAttribute(ATTR.Stage, nil)
		return
	end
	match.waves = SurvivalWaves.build(match.setup.map, match.stage, runWeek())
	state:SetAttribute(ATTR.WaveCount, #match.waves)
	state:SetAttribute(ATTR.Stage, match.stage)
end

-- The run's boss (the stage's, MatchRules.stageBoss; the tutorial's own), for its boss waves.
local function bossAt(_wave: number): Types.BossId
	if tutorialMode then
		return Config.TUTORIAL_MATCH.boss.id
	end
	return MatchRules.stageBoss(match.setup.map, match.stage)
end

-- The size of wave `wave`'s boss, or nil when it has none (BossRules.waveBoss; the tutorial's own,
-- TutorialService.bossSize).
local function waveBoss(wave: number): Types.BossSize?
	if tutorialMode then
		return TutorialService.bossSize(wave)
	end
	return BossRules.waveBoss(wave, #match.waves, nil)
end

-- The cards (Config.TUTORIAL_CARDS) for what wave `wave` brings in first this run; nil outside Survival runs.
local function tutorialCards(wave: number): string?
	if range or tutorialMode or not match.waves[wave] then
		return nil
	end
	local cards = {}
	for _, id in WaveRules.firstSeen(match.waves[wave], table.move(match.waves, 1, wave - 1, 1, {})) do
		if Config.TUTORIAL_CARDS[id] then
			table.insert(cards, id)
		end
	end
	return if #cards > 0 then table.concat(cards, ",") else nil
end

-- The Core wears the party leader's equipped Core skin, else a random player's, re-picked each new wave without
-- repeating (`reroll`; MatchRules.pickCoreSkin).
local coreWearer: number? = nil
local coreRandom = Random.new()
local function dressCore(reroll: boolean?)
	local worn = {}
	for _, player in Players:GetPlayers() do
		table.insert(worn, { userId = player.UserId, skin = Cosmetics.equipped(player, CosmeticRules.CORE) })
	end
	local party = match.setup.party
	local skin
	coreWearer, skin = MatchRules.pickCoreSkin(party and party[1], worn, coreWearer, coreRandom, reroll)
	state:SetAttribute(MatchRules.ATTR.CoreSkin, skin)
end

-- The build time before wave `wave` starts (its Build phase, or the Perk phase before it): players healed, defenses
-- restored, fresh shop offers, and the team warned of the wave's boss and new lane.
local function prepareWave(wave: number)
	PlayerService.healAll()
	DefenseService.restore()
	local size: Types.BossSize? = waveBoss(wave)
	state:SetAttribute(ATTR.BossNext, if size then BossRules.displayName(bossAt(wave), size) else nil)
	state:SetAttribute(ATTR.TutorialNew, tutorialCards(wave))
	state:SetAttribute(ATTR.NextEnemies, if range then nil else MatchRules.encodeNextEnemies(match.waves[wave]))
	state:SetAttribute(ATTR.BossNextMini, if size == "Mini" then true else nil)
	-- Lanes open with the build time, so the team sees the new route (and the warning) before its wave.
	if not range and not tutorialMode then
		local total = EnemyService.spawnCount()
		local holds = SubCoreService.holds()
		local open = MatchRules.openLanes(match.setup.map, wave, total, holds, holds - SubCoreService.held())
		local before = state:GetAttribute(ATTR.OpenLanes)
		EnemyService.setOpenSpawns(open)
		state:SetAttribute(ATTR.OpenLanes, open)
		local newLane = wave > 1 and typeof(before) == "number" and open > before
		state:SetAttribute(ATTR.NewLane, if newLane then true else nil)
		freedSpawns = SubCoreService.freed(total)
		if #freedSpawns == 0 then
			freedOwed = 0
		end
	end
	for _, player in match.players do
		ShopService.restock(player)
	end
	ShopService.newRound()
end

-- Auto Ready (ATTR.AutoReady): `player` is readied Config.AUTO_READY_GRACE from now in this build phase
-- (ATTR.AutoReadyAt; `step`) if it's on, or never (`off`). Not in the test range or the tutorial.
local function scheduleAutoReady(player: Player, off: boolean?)
	local on = player:GetAttribute(ATTR.AutoReady) == true and not off and not range and not tutorialMode
	player:SetAttribute(ATTR.AutoReadyAt, if on then now() + Config.AUTO_READY_GRACE else nil)
end

local function setPhase(phase: Types.MatchPhase, duration: number)
	-- A wave's combat is over: round-long buffs (shop potions) end.
	if match.phase == "Combat" and phase ~= "Combat" then
		BuffService.endRound()
		-- Also for players away now: theirs don't come back with them.
		for _, run in runs do
			for source, buff in run.buffs do
				if buff.round then
					run.buffs[source] = nil
				end
			end
		end
	end
	local fromPerk = match.phase == "Perk"
	match.phase = phase
	if phase ~= "Build" then
		for _, player in match.players do
			scheduleAutoReady(player, true)
		end
	end
	match.phaseEndsAt = if duration > 0 then now() + duration else 0
	for _, player in match.players do
		player:SetAttribute(ATTR.BuyInDeclined, nil)
	end
	if phase == "Build" or phase == "Perk" or phase == "Ended" then
		EconomyService.flush()
	end
	if phase == "Perk" then
		-- Building goes on while the thread pick waits (user 2026-11-11), so the coming wave's build time starts now.
		prepareWave(match.wave + 1)
	elseif phase == "Build" then
		match.wave += 1
		if match.wave == 1 then
			pickRun()
		else
			dressCore(true)
		end
		if not fromPerk then
			prepareWave(match.wave)
		end
		for _, player in match.players do
			player:SetAttribute(ATTR.Ready, false)
			-- Off at each run's start.
			if match.wave == 1 then
				player:SetAttribute(ATTR.AutoReady, nil)
			end
			scheduleAutoReady(player)
		end
		if not range and not tutorialMode then
			local size: Types.BossSize? = waveBoss(match.wave)
			OfferService.onBuild(match.players, match.wave, size ~= nil)
		end
	elseif phase == "Combat" then
		TipService.onCombat(match.players)
		DefenseService.settle()
		AuraService.newWave()
		if match.wave == 1 then
			pickRun()
			if realRun() then
				for _, player in match.players do
					Onboarding.step(player, "FirstRunStarted")
				end
			end
		end
		local players = #match.players
		-- The run's stage sets enemy HP.
		local hp = MatchRules.stageHp(match.setup.map, match.stage)
		local wave = match.waves[match.wave]
		local bossHp = hp
		if tutorialMode then
			-- Its own waves, HP and walking pace (TutorialService.waveOf, paceOf).
			wave, hp, bossHp = TutorialService.waveOf(match.wave)
			EnemyService.setPace(TutorialService.paceOf(match.wave))
		end
		match.spawns = WaveRules.schedule(wave, WaveRules.countScale(players))
		EnemyService.setToughness(
			WaveRules.hpScale(match.wave, players) * hp,
			WaveRules.bossHpScale(#match.waves, players) * bossHp
		)
		BossService.setCountScale(WaveRules.countScale(players))
		local size: Types.BossSize? = waveBoss(match.wave)
		if size then
			local kind: Types.EnemyKind = Config.BOSSES[bossAt(match.wave)].kind
			match.spawns = WaveRules.withBoss(match.spawns, kind, size, Config.BOSS_SPAWN_DELAY)
		end
		state:SetAttribute(ATTR.BossNext, nil)
		state:SetAttribute(ATTR.BossNextMini, nil)
		state:SetAttribute(ATTR.NewLane, nil)
		state:SetAttribute(ATTR.TutorialNew, nil)
		match.nextSpawn = 1
		match.combatStartedAt = MatchClock.now()
		StatsService.begin()
		match.waveStartHp = match.coreHp
		-- The tutorial's gates are weaker, so its few enemies don't stand at one for minutes.
		CheckpointService.scale(
			WaveRules.countScale(players) * (if tutorialMode then Config.TUTORIAL_MATCH.gateScale else 1)
		)
		CheckpointService.mark()
		SubCoreService.scale(WaveRules.countScale(players))
		SubCoreService.mark()
		state:SetAttribute(ATTR.EnemiesLeft, #match.spawns)
		for _, player in match.players do
			Analytics.funnel(player, "Run", session, match.wave + 1, `Wave {match.wave}`)
		end
	end
	-- The wave first: clients' Phase handlers read it (MatchHud's "WAVE N CLEARED").
	state:SetAttribute(ATTR.Wave, match.wave)
	state:SetAttribute(ATTR.Phase, phase)
	state:SetAttribute(ATTR.PhaseEndsAt, match.phaseEndsAt)
	refreshCounts()
	OfferService.onPhase(phase)
	-- After the phase reaches clients: TutorialHints drops what was queued when it changes.
	if phase == "Build" and not range and not tutorialMode then
		TipService.onBuild(match.players, match.wave, waveBoss(match.wave) ~= nil)
	end
end

-- Opens (endsAt > 0) or closes the surrender vote, clearing every vote.
local function setVote(endsAt: number, by: Player?)
	match.surrenderEndsAt = endsAt
	state:SetAttribute(ATTR.SurrenderBy, if by then by.UserId else nil)
	state:SetAttribute(ATTR.SurrenderEndsAt, endsAt)
	state:SetAttribute(ATTR.SurrenderReadyAt, match.surrenderReadyAt)
	for _, player in match.players do
		player:SetAttribute(ATTR.SurrenderVote, nil)
	end
end

-- Players leaving on their own by an end screen pick (the lobby, the tutorial again): here until their teleport
-- takes them, but no part of the team's next run.
local leavingAlone: { [Player]: true } = {}

-- The players the team's next run takes: everyone here but those leaving on their own.
local function staying(): { Player }
	local list = {}
	for _, player in match.players do
		if not leavingAlone[player] then
			table.insert(list, player)
		end
	end
	return list
end

-- Who picks the next stage: the first party member (in party order) still here and staying, else the first player
-- staying, else the first here. Needs at least one player.
local function nextLeader(): Player
	local party: { number } = match.setup.party or {}
	for _, userId in party do
		local member = Players:GetPlayerByUserId(userId)
		if member and table.find(match.players, member) and not leavingAlone[member] then
			return member
		end
	end
	return staying()[1] or match.players[1]
end

-- `players`' UserIds as the next match's party: the leader (`nextLeader`) first, as the lobby lists a party.
local function partyOf(players: { Player }): { number }
	local first = nextLeader()
	local userIds = { first.UserId }
	for _, player in players do
		if player ~= first then
			table.insert(userIds, player.UserId)
		end
	end
	return userIds
end

-- The weapon and traps each of `players` holds now, by tostring(userId), for the team's next match: swaps made here
-- kept, rentals back to what they replaced.
local function loadoutsOf(players: { Player }): ({ [string]: Types.WeaponId }, { [string]: { Types.DefenseId } })
	local weapons: { [string]: Types.WeaponId } = {}
	local traps: { [string]: { Types.DefenseId } } = {}
	for _, player in players do
		local key = tostring(player.UserId)
		weapons[key] = WeaponService.weaponOf(player) or Config.DEFAULT_WEAPON
		local slots = LoadoutService.slotsOf(player) or {}
		local rented = LoadoutService.rentalsOf(player) or {}
		local list: { Types.DefenseId } = {}
		for slot = 1, Config.LOADOUT_SLOTS do
			local id: string? = slots[slot]
			if rented[slot] ~= nil then
				id = if rented[slot] ~= "" then rented[slot] else nil
			end
			if id and not table.find(list, id) then
				table.insert(list, id)
			end
		end
		traps[key] = list
	end
	return weapons, traps
end

-- Whether this run has been one player's all along (the Solo boards, the solo emblem): a party of one.
local function soloRun(): boolean
	local party = match.setup.party
	return #match.players <= 1 and (party == nil or #party <= 1)
end

-- The Core damage each enemy kind dealt this run ("Other": a hit without a kind), for analytics.
local coreDamage: { [string]: number } = {}

-- A finished real run's detail for analytics (docs/analytics.md): once a run, the party size and the Core damage by
-- enemy kind (sent as the first player); and for each player their weapon, every form they placed and every thread
-- and Boon they hold, each with the result, so win rates can be read per pick. About 15 events a player, under
-- Roblox's 20 a player a minute.
local function logRunDetail(result: string)
	local first = match.players[1]
	if not first then
		return
	end
	local run, map = runName(), match.setup.map
	Analytics.event(first, "RunParty", #match.players, { result, run, `Party{#match.players}` })
	for kind, damage in coreDamage do
		Analytics.event(first, "CoreDamage", math.round(damage), { kind, run, map })
	end
	for _, player in match.players do
		local weapon = WeaponService.weaponOf(player)
		if weapon then
			Analytics.event(player, "RunWeapon", match.wave, { result, run, weapon })
		end
		for _, form in DefenseService.formsOf(player) do
			Analytics.event(player, "RunForm", match.wave, { result, run, form })
		end
		local set = PerkService.setOf(player)
		if set then
			local held: { string } = table.clone(set.threads)
			for _, threads in set.specs do
				table.move(threads, 1, #threads, #held + 1, held)
			end
			table.move(set.boons, 1, #set.boons, #held + 1, held)
			local seen = {}
			for _, perk in held do
				if not seen[perk] then
					seen[perk] = true
					Analytics.event(player, "RunThread", match.wave, { result, run, perk })
				end
			end
		end
	end
end

-- The end screen's time is up: everyone still here goes back to the lobby.
local function returnToLobby()
	PlayerService.removeAll()
	for _, player in match.players do
		player:SetAttribute(ATTR.InMatch, nil)
	end
	-- A team on its way to the next stage (sendNextStage) stays out of the lobby unless that teleport fails. Nor
	-- does a player whose own pick (the tutorial again) is taking them elsewhere.
	local rest = staying()
	if #rest > 0 and state:GetAttribute(ATTR.NextRun) == nil then
		Teleport.toLobby(rest)
	end
end

-- The end screen's pick passes on (its leader left, or chose the lobby): to the next party member staying. Needs at
-- least one player.
local function passLead()
	state:SetAttribute(ATTR.Leader, nextLeader().UserId)
end

-- Sends `player` back to the lobby alone: out of the team's next run from now, and the next stage's pick passes on.
local function leaveAlone(player: Player)
	leavingAlone[player] = true
	if match.phase == "Ended" and state:GetAttribute(ATTR.Leader) == player.UserId then
		passLead()
	end
	task.spawn(Teleport.toLobby, { player })
end

-- Ends the match. With a result, players see the end screen for Config.END_SCREEN_DURATION and then go
-- back to the lobby, unless it offers the next stage: then it stays until each player leaves or the leader picks
-- (playtest 2026-11-12: no forced return). `result` is nil when everyone left.
function MatchService.endMatch(result: Types.MatchResult?)
	if match.phase == "Ended" then
		return
	end
	print(`[MatchService] match ended: {result or "abandoned"} on wave {match.wave}`)
	for _, player in match.players do
		Analytics.event(
			player,
			"RunEnded",
			match.wave,
			{ (result or "Abandoned") :: string, runName(), match.setup.map }
		)
		if result and realRun() then
			Onboarding.step(player, "FirstRunEnded")
		end
	end
	if result and realRun() then
		logRunDetail(result)
	end
	state:SetAttribute(ATTR.Result, result)
	StatsService.finish()
	if result then
		-- A full run on a Survival map earns its emblem when won; solo: one player all along.
		local full = not range and match.setup.mode == "Survival"
		ProgressService.finish(
			match.players,
			result == "Won",
			if full
				then {
					map = match.setup.map,
					stage = match.stage,
					solo = soloRun(),
					challenge = if challenge then { kind = challenge.kind, period = challenge.period } else nil,
				}
				else nil
		)
		-- A won full run below the last stage offers its leader the next stage (RequestEndChoice). Not a Challenge,
		-- whose stage is its own.
		local nextStage = match.stage + 1
		if full and not challenge and result == "Won" and #match.players > 0 and MatchRules.isStage(nextStage) then
			state:SetAttribute(ATTR.Leader, nextLeader().UserId)
			state:SetAttribute(ATTR.NextStage, nextStage)
		end
		TutorialService.finish(match.players)
		-- A player's first real match after the tutorial: lost, the end screen offers it again (once).
		if match.setup.mode == "Survival" then
			for _, player in match.players do
				if TutorialFlag.of(player) == TutorialFlag.DONE then
					TutorialFlag.set(player, TutorialFlag.OFFERED)
					player:SetAttribute(TutorialRules.ATTR.Offer, if result ~= "Won" then true else nil)
				end
			end
		end
	end
	if range then
		RangeService.stop()
	end
	EnemyService.clear()
	BossService.clear()
	SurfaceService.clear()
	DefenseService.clear()
	for _, player in match.players do
		player:SetAttribute(ATTR.Ready, nil)
	end
	setVote(0)
	local offered = state:GetAttribute(ATTR.NextStage) ~= nil
	-- The tutorial's win celebration (TutorialWin) comes before the end screen's own time.
	local shown = Config.END_SCREEN_DURATION
		+ (if tutorialMode and result == "Won" then Config.TUTORIAL_MATCH.boss.show else 0)
	setPhase("Ended", if result and not offered then shown else 0)
	if result == "Lost" then
		TipService.onLost(match.players)
	end
	if not result or offered then
		return
	end
	task.delay(shown, returnToLobby)
end

-- Sends the team to a new match on the same map at stage `stage` (the end screen's next stage), with the
-- loadouts each holds now. Yields. Back to the end screen's choices when the teleport doesn't start (always in
-- Studio, which only logs it; live, a failed one also sends each player to the lobby: Main's Teleport.onFailed).
local function sendNextStage(stage: number)
	local players = staying()
	if #players == 0 then
		return
	end
	state:SetAttribute(ATTR.NextRun, stage)
	local weapons, traps = loadoutsOf(players)
	local setup: Types.MatchSetup = {
		mode = "Survival",
		map = match.setup.map,
		party = partyOf(players),
		weapons = weapons,
		traps = traps,
		stage = stage,
		competitive = if competitive then true else nil,
	}
	print(`[MatchService] sending the team to {match.setup.map} stage {stage}`)
	if not Teleport.toMatch(players, setup) then
		state:SetAttribute(ATTR.NextRun, nil)
	end
end

local function closeVote(passed: boolean)
	print(`[MatchService] surrender vote {if passed then "passed" else "failed"}`)
	match.surrenderReadyAt = now() + Config.SURRENDER_COOLDOWN
	setVote(0)
	if passed then
		MatchService.endMatch("Surrendered")
	end
end

-- Recounts the running vote and closes it once it is decided.
local function refreshVote()
	if match.surrenderEndsAt == 0 then
		return
	end
	local yes, no = 0, 0
	for _, player in match.players do
		local vote = player:GetAttribute(ATTR.SurrenderVote)
		if vote == true then
			yes += 1
		elseif vote == false then
			no += 1
		end
	end
	state:SetAttribute(ATTR.SurrenderYes, yes)
	state:SetAttribute(ATTR.SurrenderNo, no)
	local outcome = MatchRules.surrenderOutcome(yes, no, headcount())
	if outcome then
		closeVote(outcome == "Passed")
	end
end

-- Whether players may build, sell and shop now: the build phase, or the Perk phase before it (user 2026-11-11).
local function buildTime(): boolean
	return MatchRules.isBuildTime(match.phase)
end

-- The wave whose build time it is (the Perk phase belongs to the next one's), else the current wave.
local function buildWave(): number
	return MatchRules.buildWave(match.phase, match.wave)
end

-- Names the current round: a wave's build time and its combat, which share one stock of shop offers (prepareWave).
-- A bought buy-in (once a match) repeats a wave number, so the rounds after it are named apart.
local function buildKey(): string
	local retry = if state:GetAttribute(ATTR.BuyInBy) ~= nil then ":BuyIn" else ""
	return `{buildWave()}{retry}`
end

-- `player`'s run so far, or nil when they have no loadout.
local function saveRun(player: Player): Run?
	local weapon, slots, perks =
		WeaponService.weaponOf(player), LoadoutService.slotsOf(player), PerkService.setOf(player)
	if not weapon or not slots or not perks then
		return nil
	end
	return {
		coins = EconomyService.get(player),
		weapon = weapon,
		slots = slots,
		rentals = LoadoutService.rentalsOf(player) or {},
		perks = perks,
		buffs = BuffService.buffsOf(player),
		boots = OfferService.wearsBoots(player),
		shop = ShopService.saved(player),
		shopFor = buildKey(),
	}
end

local function addPlayer(player: Player)
	if table.find(match.players, player) then
		return
	end
	-- Someone coming back was let in before; anyone else has to be in the setup's party.
	local run = runs[player.UserId]
	local own = match.setup
	local allowed = run ~= nil or MatchRules.isInParty(own.party, player.UserId)
	if match.phase == "Ended" or not allowed then
		warn(`[MatchService] {player.Name} can't join this match; sending them to the lobby`)
		task.spawn(Teleport.toLobby, { player })
		return
	end
	runs[player.UserId] = nil
	table.insert(match.players, player)
	match.awaiting[player.UserId] = nil
	player:SetAttribute(ATTR.InMatch, true)
	if run then
		print(`[MatchService] {player.Name} rejoined on wave {match.wave}`)
		Analytics.event(player, "Rejoined", match.wave)
	else
		Analytics.funnel(player, "Run", session, 1, "Joined")
	end
	PlayerService.add(player)
	StatsService.join(player)
	EconomyService.add(player, if run then run.coins elseif sandbox or practice then Config.SANDBOX_COINS else nil)
	-- The tutorial starts from the starting weapon and the kit's first trap, whatever they brought; it hands out the
	-- rest one by one (TutorialService.add closes the other slots).
	local weapon = if run then run.weapon else WeaponRules.pick(own.weapons, player.UserId)
	local traps = if run then run.slots else LoadoutRules.startingTraps(own, player.UserId)
	if tutorialMode and not run then
		weapon, traps = Config.DEFAULT_WEAPON :: Types.WeaponId, { Config.DEFAULT_TRAPS[1] } :: { Types.DefenseId }
	end
	-- A Challenge: its loadout, every form at one level (FormLevels.pin), owned or not.
	if challenge then
		if not run then
			weapon, traps = challenge.weapon, table.clone(challenge.traps)
		end
		FormLevels.pin(player, Config.CHALLENGE.level)
	end
	LoadoutService.add(player, weapon, traps, run and run.rentals)
	-- A rejoin too: its saved slots may still be unchecked picks from before the first profile load. The Practice
	-- Yard has no lobby note of anyone's loadout: it takes their saved one.
	if practice then
		LoadoutService.useSaved(player)
	elseif not sandbox and not challenge then
		-- A solo Studio match starts on Config.TEST_TRAPS (LoadoutRules.startingTraps): locked ones are expected there.
		LoadoutService.checkUnlocks(player, RunService:IsStudio() and match.setup.party == nil)
	end
	-- Back in the same round (the stall is open in combat too): the same offers and reroll price.
	local sameShop = run ~= nil and run.shopFor == buildKey()
	ShopService.add(player, run and run.shop, sameShop)
	PerkService.add(player, if run then run.perks else nil)
	if run then
		BuffService.restore(player, run.buffs)
		OfferService.add(player, run.boots)
	end
	TutorialService.add(player)
	if match.phase == "Idle" then
		setPhase("Build", 0)
	else
		if MatchRules.isShopTime(match.phase) and not sameShop then
			ShopService.restock(player)
		end
		player:SetAttribute(ATTR.Ready, false)
		scheduleAutoReady(player, match.phase ~= "Build")
		refreshCounts()
		refreshVote()
	end
end

local function removePlayer(player: Player)
	local index = table.find(match.players, player)
	if not index then
		return
	end
	table.remove(match.players, index)
	leavingAlone[player] = nil
	if match.phase ~= "Ended" then
		Analytics.event(player, "Quit", match.wave, { match.phase :: string, match.setup.map :: string, runName() })
		local run = saveRun(player)
		if run then
			runs[player.UserId] = run
		end
	end
	player:SetAttribute(ATTR.SurrenderVote, nil)
	PlayerService.remove(player)
	EconomyService.remove(player)
	ShopService.remove(player)
	LoadoutService.remove(player)
	PerkService.remove(player)
	OfferService.remove(player)
	-- The next stage's pick passes on when its leader leaves for the lobby: to the next party member still here.
	if match.phase == "Ended" and state:GetAttribute(ATTR.Leader) == player.UserId and #match.players > 0 then
		passLead()
	end
	-- Not abandoned while party members are still on their way (`step` ends it if none of them makes it). The Practice
	-- Yard stays open for whoever comes next.
	if headcount() == 0 and not practice then
		MatchService.endMatch()
	else
		refreshCounts()
		refreshVote()
	end
end

-- Puts the sub-cores back as they were at the wave's start (a retried wave); their fall is forgotten if they stand.
local function restoreSubCores()
	SubCoreService.restore()
	if #SubCoreService.freed(EnemyService.spawnCount()) == 0 then
		state:SetAttribute(ATTR.SubCoreFell, nil)
	end
end

-- The tutorial's Core fell and the wave resets after TutorialService.fallDelay (the hook's grey screen): the fight
-- stands still meanwhile, nothing more hits the Core and the wave can't clear.
local falling = false

local function onReachedCore(damage: number, kind: string?)
	if match.phase ~= "Combat" or falling then
		return
	end
	if kind then
		TipService.onCoreHit(damage, kind)
	end
	-- The tutorial's Core never drops under its floor outside its scripted loss (TutorialService.coreFloor).
	local floor = if tutorialMode then math.ceil(Config.CORE_MAX_HP * TutorialService.coreFloor()) else 0
	if match.coreHp <= floor then
		return
	end
	local dealt = math.min(damage, match.coreHp - floor)
	StatsService.coreHit(dealt)
	coreDamage[kind or "Other"] = (coreDamage[kind or "Other"] or 0) + dealt
	match.coreHp = math.max(floor, match.coreHp - damage)
	state:SetAttribute(ATTR.CoreHp, match.coreHp)
	if match.coreHp > 0 then
		OfferService.onCoreHp(match.coreHp, Config.CORE_MAX_HP)
		return
	end
	if tutorialMode then
		-- Its scripted loss (a `mayLose` step): the Core comes back whole and the wave is retried after a fresh build
		-- phase, TutorialService.fallDelay seconds on.
		local wave = match.wave
		print(`[MatchService] the Core fell on tutorial wave {wave}; retrying it`)
		local function retry()
			falling = false
			if match.phase ~= "Combat" then
				return
			end
			EnemyService.clear()
			BossService.clear()
			SurfaceService.clear()
			setVote(0)
			state:SetAttribute(ATTR.EnemiesLeft, 0)
			match.coreHp = Config.CORE_MAX_HP
			state:SetAttribute(ATTR.CoreHp, match.coreHp)
			CheckpointService.restore()
			restoreSubCores()
			match.wave -= 1
			setPhase("Build", 0)
			TutorialService.coreFell(wave)
		end
		local delay = TutorialService.fallDelay()
		if delay > 0 then
			falling = true
			task.delay(delay, retry)
		else
			retry()
		end
		return
	end
	if realRun() and match.players[1] then
		Analytics.event(match.players[1], "CoreFell", match.wave, { kind or "Other", runName(), match.setup.map })
	end
	-- One buy-in a run, and none in a Competitive run (the Challenges among them).
	if match.buyInOffered or competitive or challenge then
		MatchService.endMatch("Lost")
		return
	end
	print(`[MatchService] the Core fell on wave {match.wave}; offering the buy-in`)
	match.buyInOffered = true
	for _, player in match.players do
		Analytics.event(player, "SecondChanceOffered", match.wave)
	end
	EnemyService.clear()
	BossService.clear()
	SurfaceService.clear()
	setVote(0)
	state:SetAttribute(ATTR.BuyInBy, nil)
	state:SetAttribute(ATTR.BuyInDeclines, 0)
	state:SetAttribute(ATTR.EnemiesLeft, 0)
	setPhase("BuyIn", Config.BUY_IN_MAX_TIME)
end

-- A BuyIn purchase by `player`: back to the wave's start with a fresh build phase. False once the offer is gone.
local function buyIn(player: Player): boolean
	if match.phase ~= "BuyIn" or not table.find(match.players, player) then
		return false
	end
	print(`[MatchService] {player.Name} bought the buy-in; retrying wave {match.wave}`)
	match.coreHp = match.waveStartHp
	state:SetAttribute(ATTR.CoreHp, match.coreHp)
	CheckpointService.restore()
	restoreSubCores()
	state:SetAttribute(ATTR.BuyInBy, player.DisplayName)
	-- The retried wave's build phase is a new one: the Core Patch is on offer again.
	state:SetAttribute(ShopRules.ATTR.PatchWave, nil)
	match.wave -= 1
	setPhase("Build", 0)
	return true
end

local function step()
	local time = now()
	if match.awaitUntil > 0 and time >= match.awaitUntil then
		match.awaitUntil = 0
		if #match.players == 0 and match.phase ~= "Ended" and not practice then
			MatchService.endMatch()
			return
		end
		refreshCounts()
		refreshVote()
	end
	if match.surrenderEndsAt > 0 and time >= match.surrenderEndsAt then
		closeVote(false)
	end
	if match.phase == "Build" and not range then
		local readied = false
		for _, player in match.players do
			local at = player:GetAttribute(ATTR.AutoReadyAt)
			if typeof(at) == "number" and time >= at then
				player:SetAttribute(ATTR.AutoReadyAt, nil)
				local on = player:GetAttribute(ATTR.AutoReady) == true
				if on and player:GetAttribute(ATTR.Ready) ~= true then
					player:SetAttribute(ATTR.Ready, true)
					readied = true
				end
			end
		end
		if readied then
			refreshCounts()
		end
		if match.phaseEndsAt > 0 and time >= match.phaseEndsAt then
			setPhase("Combat", 0)
		end
	elseif match.phase == "Combat" and not falling then
		local spawns = match.spawns
		-- Past the cap the rest wait for room, still counted in EnemiesLeft; bosses never wait.
		local fight = MatchClock.now()
		while match.nextSpawn <= #spawns and fight >= match.combatStartedAt + spawns[match.nextSpawn].at do
			local due = spawns[match.nextSpawn]
			if not due.boss and EnemyService.count() >= Config.MAX_LIVE_ENEMIES then
				break
			end
			if due.boss then
				BossService.spawn(bossAt(match.wave), due.boss)
			else
				for _ = 0, PerkService.dareExtra() do
					local armor, aura, elite, boost = PerkService.dareSpawn(due.armor, due.aura, due.elite)
					EnemyService.spawn(due.kind, armor, aura, boost, nil, elite)
				end
				-- Kinds the Dares bring forward (Sky Raid, Hexed), plain but for the Dares' own changes.
				for _, kind in PerkService.dareBrings() do
					local armor, aura, elite, boost = PerkService.dareSpawn(nil, nil, nil)
					EnemyService.spawn(kind :: Types.EnemyKind, armor, aura, boost, nil, elite)
				end
				-- A fallen sub-core's lanes bring extra, tougher enemies on top.
				if #freedSpawns > 0 then
					freedOwed += Config.SUB_CORE.extra
					while freedOwed >= 1 do
						freedOwed -= 1
						freedTurn = freedTurn % #freedSpawns + 1
						local armor, aura, elite, boost = PerkService.dareSpawn(due.armor, due.aura, due.elite)
						EnemyService.spawn(
							due.kind,
							armor,
							aura,
							{ speed = boost.speed, hp = boost.hp * Config.SUB_CORE.extraHp },
							nil,
							elite,
							nil,
							freedSpawns[freedTurn]
						)
					end
				end
			end
			match.nextSpawn += 1
		end
		local left = #spawns - match.nextSpawn + 1 + EnemyService.count()
		state:SetAttribute(ATTR.EnemiesLeft, left)
		-- The tutorial's fight lessons hold the wave until they're done (TutorialService.holdsWave).
		if left == 0 and not (tutorialMode and TutorialService.holdsWave()) then
			StatsService.waveCleared()
			ProgressService.waveCleared(match.players)
			local waveCoins = PerkService.dareWaveCoins()
			if waveCoins > 0 then
				for _, player in match.players do
					EconomyService.give(player, waveCoins, "DareWave")
				end
			end
			if match.wave < #match.waves then
				local clear = MatchRules.clearCoins(match.wave, match.stage)
				local held = Config.CHECKPOINT.holdCoins * CheckpointService.standing()
					+ Config.SUB_CORE.holdCoins * SubCoreService.standing()
				for _, player in match.players do
					EconomyService.give(player, clear, "WaveClear")
					if held > 0 then
						EconomyService.give(player, held, "CheckpointHold")
					end
				end
			end
			if match.wave >= #match.waves then
				MatchService.endMatch("Won")
			elseif tutorialMode and not TutorialService.perkAfter(match.wave) then
				setPhase("Build", 0)
			else
				setPhase("Perk", 0)
				PerkService.deal(match.players)
			end
		end
	elseif match.phase == "Perk" then
		local picked = PerkService.pickedCount(match.players)
		state:SetAttribute(PerkRules.ATTR.PerkPicks, picked)
		local endsAt = MatchRules.perkEndsAt(match.phaseEndsAt, picked, headcount(), time, Config.PERK_PICK_TIME)
		-- Everyone picked: a short countdown to change their minds before the picks are taken.
		local everyone = picked >= #match.players
		if not everyone and endsAt > 0 and time >= endsAt then
			-- The party timer ran out: the late ones get a random thread, then the same countdown to change it.
			PerkService.autoPick(match.players)
			everyone = true
			endsAt = time + Config.PERK_LOCK_TIME
		elseif everyone then
			endsAt = MatchRules.perkLockEndsAt(endsAt, time, Config.PERK_LOCK_TIME)
		end
		state:SetAttribute(PerkRules.ATTR.PerkLockAt, if everyone then endsAt else nil)
		if endsAt ~= match.phaseEndsAt then
			match.phaseEndsAt = endsAt
			state:SetAttribute(ATTR.PhaseEndsAt, endsAt)
		end
		if endsAt > 0 and time >= endsAt then
			state:SetAttribute(PerkRules.ATTR.PerkLockAt, nil)
			PerkService.finish(match.players)
			setPhase("Build", 0)
		end
	elseif match.phase == "BuyIn" and time >= match.phaseEndsAt and not Marketplace.pending("BuyIn") then
		MatchService.endMatch("Lost")
	end
end

-- Ends the match now with `result`, its run picked as at wave 1 (a test of what a result banks without playing every
-- wave). Not in the range, which has no result, nor once ended.
local function endNow(result: Types.MatchResult)
	if range or match.phase == "Ended" then
		return
	end
	pickRun()
	MatchService.endMatch(result)
end

-- A tester's test tool (TestTools, test builds only): ends the match now with `result` if `player` is in it.
function MatchService.testEnd(player: Player, result: Types.MatchResult)
	if table.find(match.players, player) then
		print(`[MatchService] {player.Name} ended the match with a test tool: {result}`)
		endNow(result)
	end
end

-- Loads the setup's arena and runs its match. Call once. Each player joins with their weapon and starter traps in
-- `setup`, and only if its party (if any) lists them.
function MatchService.start(setup: Types.MatchSetup)
	Cosmetics.onChanged(function()
		dressCore()
	end)
	Players.PlayerRemoving:Connect(function()
		task.defer(dressCore, false)
	end)
	tutorialMode = setup.mode == "Tutorial"
	practice = setup.mode == "Practice"
	range = setup.mode == "Range" or practice
	-- A Studio match plays like a real one unless Workspace TestSandbox is true (user 2026-11-16: cheats are opt-in,
	-- through Settings' cheat mode or this switch).
	sandbox = setup.mode == "Range"
		or (
			not tutorialMode
			and not practice
			and RunService:IsStudio()
			and setup.party == nil
			and workspace:GetAttribute("TestSandbox") == true
		)
	local ref = setup.challenge
	if setup.mode == "Survival" and ref then
		local run = ChallengeRules.roll(ref.kind, ref.period)
		challenge = run
		setup.map = run.map
		setup.stage = run.stage
	end
	-- No Robux in a Competitive run: no VIP start coins either (the Weekly's since user 2026-11-13).
	competitive = MatchRules.kindOf(setup) == "Competitive"
	if competitive then
		EconomyService.noVipCoins()
	end
	local stage = if MatchRules.isStage(setup.stage) then setup.stage :: number else Config.DEFAULT_STAGE
	local waves = if range
		then {}
		elseif tutorialMode then Config.TUTORIAL_MATCH.waves
		else SurvivalWaves.build(setup.map, stage, runWeek())
	match = {
		setup = setup,
		arena = MapService.loadArena(setup.map, Config.ARENA_ORIGIN),
		players = {},
		phase = "Idle",
		phaseEndsAt = 0,
		waves = waves,
		wave = 0,
		stage = stage,
		score = 0,
		scoreLost = 0,
		coreHp = Config.CORE_MAX_HP,
		waveStartHp = Config.CORE_MAX_HP,
		buyInOffered = false,
		buyInExtended = false,
		spawns = {},
		nextSpawn = 1,
		combatStartedAt = 0,
		surrenderEndsAt = 0,
		surrenderReadyAt = 0,
		awaiting = {},
		awaitUntil = 0,
	}
	-- Only a reserved server has a party, on its way; a test match is open to whoever is here.
	if setup.party then
		for _, userId in setup.party do
			match.awaiting[userId] = true
		end
		match.awaitUntil = now() + Config.PARTY_JOIN_TIMEOUT
	end
	setPhase("Idle", 0)
	setVote(0)
	state:SetAttribute(ATTR.CoreHp, match.coreHp)
	state:SetAttribute(ATTR.CoreMaxHp, Config.CORE_MAX_HP)
	state:SetAttribute(ATTR.Score, match.score)
	state:SetAttribute(ATTR.ScoreLost, match.scoreLost)
	state:SetAttribute(ATTR.WaveCount, #waves)
	state:SetAttribute(ATTR.Stage, if range or tutorialMode then nil else stage)
	state:SetAttribute(ATTR.Map, setup.map)
	state:SetAttribute(ChallengeRules.ATTR, if challenge then challenge.kind else nil)
	state:SetAttribute(ChallengeRules.PERIOD_ATTR, if challenge then challenge.period else nil)
	state:SetAttribute(ATTR.RunKind, MatchRules.kindOf(setup))
	state:SetAttribute(ATTR.Sandbox, sandbox)
	state:SetAttribute(ATTR.Range, range)
	state:SetAttribute(PracticeRules.ATTR.Practice, if practice then true else nil)
	state:SetAttribute(TutorialRules.MATCH_ATTR, if tutorialMode then true else nil)
	state:SetAttribute(ATTR.EnemiesLeft, 0)
	-- A Survival match rolls its look (VariantRules); the tutorial and the range keep the place's own. Studio:
	-- Workspace TestTime, TestWeather and TestSeason force a part (STUDIO_STATE).
	local variant = VariantRules.PLAIN
	if setup.mode == "Survival" then
		local force = if RunService:IsStudio()
			then {
				time = workspace:GetAttribute("TestTime"),
				weather = workspace:GetAttribute("TestWeather"),
				season = workspace:GetAttribute("TestSeason"),
			}
			else nil
		local month = os.date("!*t").month
		variant = VariantRules.pick(MapRules.get(setup.map), VariantRules.season(month), Random.new(), force)
	end
	MapService.applyVariant(match.arena, variant)
	local min, max = MapService.getBounds(match.arena)
	PlayerService.start(match.arena)
	StatsService.start()
	ProgressService.start(
		range,
		tutorialMode,
		if challenge then { kind = challenge.kind, period = challenge.period } else nil,
		competitive
	)
	CodexService.start(not range and not tutorialMode)
	-- Studio: ServerStorage.DebugEndMatch (result: "Won", "Lost" or "Surrendered") ends the match now, as testEnd.
	if RunService:IsStudio() then
		local debugEnd = Instance.new("BindableEvent")
		debugEnd.Name = "DebugEndMatch"
		debugEnd.Event:Connect(function(result: unknown)
			if result == "Won" or result == "Lost" or result == "Surrendered" then
				endNow(result :: Types.MatchResult)
			end
		end)
		debugEnd.Parent = game:GetService("ServerStorage")
		-- Studio: ServerStorage.DebugCoreHit (damage) hits the Core in combat as an enemy reaching it would (the
		-- defeat buy-in's test).
		local debugCore = Instance.new("BindableEvent")
		debugCore.Name = "DebugCoreHit"
		debugCore.Event:Connect(function(damage: unknown)
			if type(damage) == "number" and damage > 0 then
				onReachedCore(damage)
			end
		end)
		debugCore.Parent = game:GetService("ServerStorage")
	end
	local function canBuild(player: Player): boolean
		return buildTime() and table.find(match.players, player) ~= nil
	end
	local function canManage(player: Player): boolean
		return (buildTime() or match.phase == "Combat") and table.find(match.players, player) ~= nil
	end
	WeaponService.start({
		targets = {
			-- Enemies at the fight's time for the real time the weapon asks at (players are on real time), so lag
			-- rewinds and aim leads still see where enemies were.
			bodies = function(time)
				local bodies = {}
				for _, body in EnemyService.bodies(MatchClock.at(time)) do
					table.insert(bodies, {
						instance = body.instance,
						position = body.position,
						radius = body.radius,
						hp = body.hp,
						maxHp = body.maxHp,
					})
				end
				return bodies
			end,
			-- The Practice Yard: a private lane's enemies are its owner's alone.
			canHit = function(player, instance)
				return not practice or PracticeService.canHit(player, instance)
			end,
			hit = EnemyService.hit,
			applyStatus = EnemyService.applyStatus,
			hasStatus = EnemyService.hasStatus,
			isKnocked = EnemyService.isKnocked,
			showCrit = EnemyService.showCrit,
			showEcho = EnemyService.showEcho,
			mark = EnemyService.mark,
			primeKillbox = EnemyService.primeKillbox,
			interrupt = EnemyService.interrupt,
			delayAttack = EnemyService.delayAttack,
			knock = EnemyService.knock,
			pullSlam = EnemyService.pullSlam,
			armorPieces = EnemyService.armorPieces,
			leave = function(position, surface, radius, credit)
				local ground = Vector3.new(position.X, RouteService.groundAt(position), position.Z)
				SurfaceService.place(ground, radius, surface, credit)
			end,
		},
		threads = PerkService.threads,
		buff = BuffService.get,
		position = PlayerService.position,
	})
	PlayerService.onHit(WeaponService.hurt)
	-- Trap threads are dealt for forms the player has placed, then for the rest of their loadout bar to fill a hand.
	PerkService.start(state, function(player)
		local bar: { Types.DefenseId } = {}
		local slots = LoadoutService.slotsOf(player)
		if slots then
			for _, form in slots do
				table.insert(bar, form)
			end
		end
		return WeaponService.weaponOf(player), DefenseService.formsOf(player), bar, DefenseService.contractsOf(player)
	end, function()
		return match.wave
	end, function(player)
		return match.phase == "Perk" and table.find(match.players, player) ~= nil
	end)
	PerkService.setStageDares(
		if range or tutorialMode
			then {}
			elseif challenge then ChallengeRules.allDares(challenge)
			else MatchRules.stage(match.stage).dares
	)
	TipService.start(range or tutorialMode)
	OfferService.start({
		-- No Robux offers in the tutorial or a Competitive run (the Challenges among them) either.
		range = range or tutorialMode or competitive,
		players = function()
			return match.players
		end,
		phase = function()
			return match.phase
		end,
		wave = function()
			return match.wave
		end,
	}, state)
	-- Swaps happen in the shop's Loadout tab, which C opens anywhere (user 2026-11-16: was at a stall only); the
	-- sandbox's loadout menu is free, and so is the Practice Yard's, which saves them like the lobby's.
	-- Not in the Perk phase: its trap threads were dealt for the loadout as it stands.
	-- A Challenge's loadout is its own: no swaps (but with cheat mode's free swaps), nothing saved.
	LoadoutService.start(
		function(player)
			return match.phase == "Build"
				and canBuild(player)
				and (challenge == nil or TestRules.cheat(player, "Swaps"))
		end,
		function()
			return match.wave
		end,
		sandbox,
		sandbox or tutorialMode or practice,
		not sandbox and not tutorialMode and challenge == nil,
		challenge ~= nil
	)
	-- The shop is open all run (MatchRules.isShopTime): canManage's phases.
	ShopService.start(canManage, MapService.getShops(match.arena), state, {
		startWave = function()
			if match.phase == "Build" then
				setPhase("Combat", 0)
			end
		end,
		coreHp = function()
			return match.coreHp
		end,
		coreMaxHp = function()
			return Config.CORE_MAX_HP
		end,
		healCore = function(amount: number)
			match.coreHp = math.min(match.coreHp + amount, Config.CORE_MAX_HP)
			state:SetAttribute(ATTR.CoreHp, match.coreHp)
		end,
		wave = buildWave,
		canUse = canManage,
	})
	EnemyService.start(match.arena, MapService.getPits(match.arena), min, max, onReachedCore)
	RouteService.start(match.arena)
	CheckpointService.start(match.arena)
	SubCoreService.start(match.arena)
	SubCoreService.onFell(function()
		state:SetAttribute(ATTR.SubCoreFell, match.wave)
	end)
	BossService.start(match.arena)
	if range then
		local function inRange(player: Player): boolean
			return table.find(match.players, player) ~= nil
		end
		RangeService.start(state, match.arena, inRange, not practice)
		if not practice then
			PerkService.openThreads(inRange)
		end
	end
	EnemyService.setReachHelpers(DefenseService.reachHelpers)
	EnemyService.onDefeated(function(reward, armored, multiplier, enchanted, elite, bounty, kind)
		-- The range pays as on its picked stage (RangeService.payStage).
		local payStage = if range then RangeService.payStage() else match.stage
		local share = EconomyService.payKill(reward, armored, multiplier, payStage, match.players)
		if range then
			RangeService.paid(match.players, share)
		end
		if bounty > 0 then
			EconomyService.payShared(bounty, match.players, "Bounty")
		end
		local dareCoins, dareScore =
			PerkService.dareReward(armored > 0, enchanted, elite, kind, MatchRules.stage(payStage).killPay)
		if dareCoins > 0 then
			EconomyService.payShared(dareCoins, match.players, "Dare")
		end
		match.score += EnemyRules.killScore(multiplier) + dareScore
		state:SetAttribute(ATTR.Score, match.score)
	end)
	-- Death costs score (Config.DOWN_SCORE), in a real run only; ScoreLost lets the HUD pop the drop.
	if not range and not tutorialMode then
		PlayerService.onDown(function()
			if match.phase == "Ended" or match.phase == "Idle" then
				return
			end
			local lost
			match.score, lost = MatchRules.afterDown(match.score)
			if lost > 0 then
				match.scoreLost += lost
				state:SetAttribute(ATTR.Score, match.score)
				state:SetAttribute(ATTR.ScoreLost, match.scoreLost)
			end
		end)
	end
	EnemyService.onJuggle(function(coins)
		EconomyService.payShared(coins, match.players, "Juggle")
	end)
	SurfaceService.start(MapService.getFloors(match.arena))
	DefenseService.start(
		MapService.getGrids(match.arena),
		MapService.getNoBuild(match.arena),
		-- The test range's stations are laid out around its signs.
		if range then {} else MapService.getDecor(match.arena),
		MapService.getMountBlockers(match.arena),
		RouteService.groundAt,
		canBuild,
		canManage
	)
	if practice then
		PracticeService.start(state, match.arena)
	end
	AuraService.start()
	SummonService.start()
	TutorialService.start(tutorialMode, {
		phase = function()
			return match.phase
		end,
		wave = function()
			return match.wave
		end,
		players = function()
			return match.players
		end,
		setReady = function(player)
			if match.phase == "Build" and table.find(match.players, player) then
				player:SetAttribute(ATTR.Ready, true)
				refreshCounts()
			end
		end,
		startWave = function()
			if match.phase == "Build" then
				setPhase("Combat", 0)
			end
		end,
		coreHp = function()
			return match.coreHp
		end,
		hitCore = onReachedCore,
		enemiesLeft = function()
			local left = state:GetAttribute(ATTR.EnemiesLeft)
			return if typeof(left) == "number" then left else 0
		end,
	})
	if tutorialMode then
		-- Nothing left to chance in the tutorial: set shop offers and a safe perk pool.
		ShopService.curate(TutorialService.offers)
		EnemyService.setPace(Config.TUTORIAL_MATCH.pace)
		PerkService.curate(Config.TUTORIAL_MATCH.perks)
	end
	state.Parent = ReplicatedStorage

	RemoteService.listen("RequestSetReady", { Validate.boolean() }, function(player, ready)
		if match.phase ~= "Build" or not table.find(match.players, player) then
			return
		end
		player:SetAttribute(ATTR.Ready, ready :: boolean)
		-- Their own pick: Auto Ready leaves this build phase to them.
		scheduleAutoReady(player, true)
		refreshCounts()
	end)

	RemoteService.listen("RequestSetAutoReady", { Validate.boolean() }, function(player, on)
		if not table.find(match.players, player) or range or tutorialMode then
			return
		end
		player:SetAttribute(ATTR.AutoReady, if on then true else nil)
		-- Ticked in a build phase: readies them shortly, unless they're ready already.
		local waiting = on and match.phase == "Build" and player:GetAttribute(ATTR.Ready) ~= true
		scheduleAutoReady(player, not waiting)
		-- Unticked in a build phase: unready them too (user 2026-11-15).
		if not on and match.phase == "Build" and player:GetAttribute(ATTR.Ready) == true then
			player:SetAttribute(ATTR.Ready, false)
			refreshCounts()
		end
	end)

	-- Not in the Practice Yard, whose players leave on their own (RequestLeave).
	RemoteService.listen("RequestSurrender", { Validate.boolean() }, function(player, yes)
		local playing = match.phase == "Build" or match.phase == "Combat"
		if practice or not playing or not table.find(match.players, player) then
			return
		end
		if match.surrenderEndsAt == 0 then
			if yes ~= true or now() < match.surrenderReadyAt then
				return
			end
			print(`[MatchService] {player.Name} started a surrender vote`)
			setVote(now() + Config.SURRENDER_VOTE_TIME, player)
		elseif state:GetAttribute(ATTR.SurrenderBy) == player.UserId then
			-- Proposing counts as your yes and stays one.
			return
		end
		player:SetAttribute(ATTR.SurrenderVote, yes :: boolean)
		refreshVote()
	end)

	-- The match menu's Leave, any time: the team plays on without them. Their run's XP banks as the teleport marks them
	-- leaving (Profiles.setLeaving), as if they had quit the game.
	RemoteService.listen("RequestLeave", {}, function(player)
		if leavingAlone[player] or not table.find(match.players, player) then
			return
		end
		print(`[MatchService] {player.Name} left for the lobby on wave {match.wave}`)
		leaveAlone(player)
	end)

	RemoteService.listen(
		"RequestEndChoice",
		{ Validate.oneOf({ "Lobby", "NextStage", "Tutorial" }) },
		function(player, choice)
			if match.phase ~= "Ended" or not table.find(match.players, player) or state:GetAttribute(ATTR.NextRun) then
				return
			end
			if leavingAlone[player] then
				return
			end
			if choice == "Lobby" then
				leaveAlone(player)
				return
			end
			if choice == "Tutorial" then
				-- The end screen's offer after a first lost match: the tutorial again, alone.
				if player:GetAttribute(TutorialRules.ATTR.Offer) == true then
					player:SetAttribute(TutorialRules.ATTR.Offer, nil)
					-- The end screen's timed return to the lobby leaves them be meanwhile.
					leavingAlone[player] = true
					task.spawn(function()
						local tutorial: Types.MatchSetup =
							{ mode = "Tutorial", map = Config.TUTORIAL_MATCH.map, party = { player.UserId } }
						if not Teleport.toMatch({ player }, tutorial) then
							leavingAlone[player] = nil
							player:SetAttribute(TutorialRules.ATTR.Offer, true)
						end
					end)
				end
				return
			end
			local progress = MapProgress.of(player)
			local owned = MapProgress.owned(player)
			local nextStage = state:GetAttribute(ATTR.NextStage)
			if
				player.UserId ~= state:GetAttribute(ATTR.Leader)
				or not MatchRules.isStage(nextStage)
				or not progress
				or not owned
				or EmblemRules.maxStage(progress, owned, match.setup.map) < (nextStage :: number)
			then
				return
			end
			sendNextStage(nextStage :: number)
		end
	)

	RemoteService.listen("RequestBuyIn", { Validate.boolean() }, function(player, buy)
		if match.phase ~= "BuyIn" or not table.find(match.players, player) then
			return
		end
		if buy == true then
			-- One buyer at a time: a second purchase would find the offer gone.
			if Marketplace.pending("BuyIn") then
				return
			end
			player:SetAttribute(ATTR.BuyInDeclined, nil)
			-- Opening the purchase prompt buys its decider a little time, once per match.
			if Marketplace.prompt(player, "BuyIn") and not match.buyInExtended then
				match.buyInExtended = true
				match.phaseEndsAt += Config.BUY_IN_PROMPT_BONUS
				state:SetAttribute(ATTR.PhaseEndsAt, match.phaseEndsAt)
			end
		else
			player:SetAttribute(ATTR.BuyInDeclined, true)
			Analytics.event(player, "SecondChanceDeclined", match.wave)
		end
		refreshCounts()
	end)
	Marketplace.onPurchase("BuyIn", buyIn)
	-- The free path (user 2026-11-17): a Second Chance from the player's stock, or bought with its Cogs and used at once.
	RemoteService.listen("RequestSecondChance", {}, function(player)
		-- Not while someone's Robux prompt for it is open: one buyer at a time.
		if match.phase ~= "BuyIn" or not table.find(match.players, player) or Marketplace.pending("BuyIn") then
			return
		end
		local from = if Stock.consume(player, "SecondChance")
			then "Stock"
			elseif
				AccountLevel.spendCogs(player, StockRules.cogPrice("SecondChance") :: number, "Stock:SecondChance")
			then "Cogs"
			else nil
		if from then
			Analytics.event(player, "SecondChanceUsed", match.wave, { from })
			buyIn(player)
		end
	end)

	-- The Studio sandbox's Dummies tab (SandboxMenu).
	local ids = RangeRules.spawnIds()
	local spawnable = table.clone(ids.kinds)
	table.move(ids.bosses, 1, #ids.bosses, #spawnable + 1, spawnable)
	RemoteService.listen("RequestSandboxSpawn", {
		Validate.oneOf(spawnable),
		Validate.array(Validate.oneOf(ids.armor), #ids.armor),
		Validate.oneOf(ids.auras),
		Validate.boolean(),
		Validate.integer(1, Config.SANDBOX_SPAWN_MAX),
		Validate.oneOf({ "Mini", "Full" }),
	}, function(player, what, armor, aura, elite, count, size)
		if not (sandbox or TestRules.cheating(player)) or not table.find(match.players, player) then
			return
		end
		if (Config.BOSSES :: any)[what] then
			BossService.spawn(what :: Types.BossId, size :: Types.BossSize)
			return
		end
		local pieces = RangeRules.armorSet(armor :: { Types.ArmorId })
		for _ = 1, count :: number do
			EnemyService.spawn(
				what :: Types.EnemyKind,
				pieces,
				if aura ~= "" then aura :: Types.AuraId else nil,
				nil,
				nil,
				elite :: boolean
			)
		end
	end)

	Players.PlayerAdded:Connect(addPlayer)
	Players.PlayerRemoving:Connect(removePlayer)
	for _, player in Players:GetPlayers() do
		addPlayer(player)
	end

	task.spawn(function()
		while true do
			-- One bad tick must not stop the match for good.
			xpcall(step, function(message)
				warn(`[MatchService] step failed: {message}`, debug.traceback())
			end)
			task.wait(Config.MATCH_TICK)
		end
	end)
end

return MatchService

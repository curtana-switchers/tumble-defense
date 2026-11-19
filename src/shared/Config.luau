--!strict
-- Tunable numbers. Clients can read this, so nothing server-only goes here.
local Types = require(script.Parent.Types)

local Config = {}

-- Remotes not listed in REMOTE_RATE_LIMITS use the default.
Config.REMOTE_RATE_LIMIT_DEFAULT = { perSecond = 5, burst = 10 } :: Types.RateLimit
Config.REMOTE_RATE_LIMITS = {
	RequestTestTool = { perSecond = 2, burst = 4 },
	-- About one a minute, 3 at once (BugReportRules caps them a day too).
	RequestBugReport = { perSecond = 1 / 60, burst = 3 },
	RequestSetReady = { perSecond = 2, burst = 4 },
	RequestSetAutoReady = { perSecond = 2, burst = 4 },
	RequestEquipWeapon = { perSecond = 2, burst = 4 },
	RequestSetTrap = { perSecond = 3, burst = 5 },
	-- Above the fastest weapon's rate; the weapon cooldown is checked separately.
	RequestAttack = { perSecond = 15, burst = 15 },
	RequestPlaceDefense = { perSecond = 4, burst = 6 },
	RequestSetContract = { perSecond = 2, burst = 4 },
	RequestPlaceLine = { perSecond = 2, burst = 4 },
	RequestSellDefense = { perSecond = 4, burst = 6 },
	RequestUpgradeDefense = { perSecond = 4, burst = 6 },
	RequestRepairDefense = { perSecond = 4, burst = 6 },
	RequestSurrender = { perSecond = 2, burst = 4 },
	RequestLeave = { perSecond = 1, burst = 2 },
	RequestEmote = { perSecond = 2, burst = 4 },
	RequestRentOffer = { perSecond = 3, burst = 5 },
	RequestDiscardRental = { perSecond = 2, burst = 4 },
	RequestRerollShop = { perSecond = 2, burst = 3 },
	RequestBuyGood = { perSecond = 3, burst = 5 },
	RequestUseGood = { perSecond = 3, burst = 5 },
	RequestBuyStock = { perSecond = 3, burst = 5 },
	RequestBuyCrate = { perSecond = 1, burst = 2 },
	RequestPlaytimeActive = { perSecond = 0.2, burst = 3 },
	RequestClaimPlaytime = { perSecond = 1, burst = 3 },
	RequestOpenBox = { perSecond = 1, burst = 3 },
	RequestDj = { perSecond = 1, burst = 2 },
	RequestAcceptInvite = { perSecond = 1, burst = 2 },
	RequestWithdrawStock = { perSecond = 3, burst = 5 },
	RequestDepositStock = { perSecond = 3, burst = 5 },
	RequestPickPerk = { perSecond = 2, burst = 3 },
	RequestUnlockForm = { perSecond = 1, burst = 3 },
	RequestBuyMap = { perSecond = 1, burst = 3 },
	RequestBuyUnlock = { perSecond = 1, burst = 3 },
	RequestKeepIt = { perSecond = 1, burst = 3 },
	RequestRobuxUnlock = { perSecond = 1, burst = 3 },
	RequestEquipTitle = { perSecond = 2, burst = 4 },
	RequestBuyShelf = { perSecond = 1, burst = 3 },
	RequestLifetimeStats = { perSecond = 1, burst = 3 },
	RequestMapBoard = { perSecond = 2, burst = 6 },
	RequestFriendBests = { perSecond = 2, burst = 6 },
	RequestEndChoice = { perSecond = 1, burst = 3 },
	RequestParty = { perSecond = 3, burst = 6 },
	RequestMarkSeen = { perSecond = 2, burst = 6 },
} :: { [string]: Types.RateLimit }

-- Maps. Every GridSurface's X and Z size must be a multiple of the cell size.
Config.GRID_CELL_SIZE = 4
-- Seconds a placed defense takes to build, doing nothing until then (user 2026-11-08). Blockers block at once.
Config.BUILD_TIME = 3
-- Seconds a sold defense takes to come down (doing nothing, still in place; the refund comes at the end).
Config.SELL_TIME = 1.5
-- The map Studio Play runs (a Workspace TestMap attribute picks another, STUDIO_STATE).
Config.SURVIVAL_MAP = "TinkersKeep"
-- Every map a Survival match can be on (MapRules; ROBLOX.md, Maps, says how to add one). `id` names its model in
-- the match place's ServerStorage.Maps (a file in maps/ or a builder in MapBuilders) and its waves in SurvivalWaves;
-- `title` is its pad's sign and party card, `group` its MAP_GROUPS group (its runs: MAP_GROUP_RUNS), `color` its
-- pad's colour, `crowd` its waves' enemy counts times this (more lanes sharing them; default 1), `hp` every stage's
-- enemy HP times this (MatchRules.stageHp, on top of its group's trim; default 1).
-- A `test` map's pad stands in the Test Levels spoke's right bay; the others stand in their group's map spoke
-- (MAP_SPOKES, in MAP_GROUPS order, MAP_PADS each), in list order (the unlock order).
Config.SURVIVAL_MAPS = table.freeze({
	-- The tutorial's map too (Config.TUTORIAL_MATCH.map), an easy map since 0.9.42.0 (was a test level), and the
	-- free starting map since 0.9.48.0 (was Millbrook Farm; EmblemRules.free).
	table.freeze({
		id = "TinkersKeep",
		title = "TINKER'S KEEP",
		group = "Easy",
		color = "4DD966",
		scenery = "Sky",
		-- 0.9.56.0 (balance pass part 3): its stage 1 asked 11% more damage per coin than Millbrook's on a lane half
		-- as long (148 studs, about 60 trap slots against 314 and 128); x0.88 sets it just under Millbrook.
		hp = 0.88,
		leans = table.freeze({ "Orc", "Helmet" }),
	} :: Types.MapInfo),
	table.freeze({
		id = "MillbrookFarm",
		title = "MILLBROOK FARM",
		group = "Easy",
		color = "E6C34A",
		leans = table.freeze({ "Goblin", "GliderGoblin" }),
	} :: Types.MapInfo),
	table.freeze({
		id = "CastleKeep",
		title = "CASTLE KEEP",
		group = "Normal",
		color = "C84B4B",
		leans = table.freeze({ "Ogre", "Helmet", "Shield" }),
	} :: Types.MapInfo),
	table.freeze({
		id = "CathedralGardens",
		title = "CATHEDRAL GARDENS",
		group = "Hard",
		color = "6A8CD8",
		scenery = "Spooky",
		crowd = 1.25,
		leans = table.freeze({ "Swift", "Elite" }),
	} :: Types.MapInfo),
	table.freeze({
		id = "NightMarket",
		title = "NIGHT MARKET",
		group = "Normal",
		color = "E89A3C",
		time = "Night",
		crowd = 1.2,
		leans = table.freeze({ "GoblinArcher", "OrcShaman" }),
	} :: Types.MapInfo),
} :: { Types.MapInfo })
-- The map groups (user 2026-11-11, DESIGN: Maps and progression): 12 maps in 3 groups of 4 in time; easy maps have
-- one lane, normal several, hard ones are larger with sub-cores.
Config.MAP_GROUPS = table.freeze({ "Easy", "Normal", "Hard" } :: { Types.MapGroup })
-- The lobby's map spokes, one per MAP_GROUPS group in its order, and the pad slots in each (DESIGN: Maps and
-- progression).
Config.MAP_SPOKES = table.freeze({ "Map1", "Map2", "Map3" })
Config.MAP_PADS = 4
-- The test range's map (mode "Range", RangeService), and how long a lane's dummy takes to come back after dying.
Config.RANGE_MAP = "TestRange"
Config.RANGE_RESPAWN = 1
-- Seconds between a walking pack's dummies as they spawn, and how long a broken checkpoint gate stays down there.
Config.RANGE_PACK_GAP = 0.35
Config.RANGE_GATE_BACK = 5
-- The range's weapon readout (RangeRules.activeTime): a pause between hits longer than this stops the DPS clock.
Config.RANGE_IDLE = 2
-- The Practice Yard (mode "Practice", PracticeService; DESIGN: Practice Yard): its map, built in code, which any
-- public (unreserved) Match server runs. `lanes` trap lanes, one per player there. Each lane's menu picks what walks
-- it: one of `kinds` (those the player's Codex has found; the first always) in a pack of one of `packs`, wearing one
-- of `armor`'s sets, carrying one of `auras` ("" = none), Elite or not; or one of `presets` (user 2026-11-13: packs
-- to test counters against; armor is an index into `armor`). The lane starts as `kinds[1]` x `pack`, plain. No more
-- than `maxEnemies` are ever out on a server (user 2026-11-13: no player can lag the rest): choices that would plan
-- more are refused, lane spawns wait at the cap and Elite Splitters don't split past it.
Config.PRACTICE_MAP = "PracticeYard"
Config.PRACTICE = table.freeze({
	lanes = 6,
	maxEnemies = 100,
	kinds = table.freeze({ "Goblin", "Orc", "Ogre", "GoblinArcher", "GliderGoblin", "OrcShaman" }),
	packs = table.freeze({ 1, 3, 6, 10 }),
	pack = 3,
	-- Seconds after a weapon dummy's button turns it to the next of `kinds` (the boss dummy's, of `bosses`) before
	-- anyone can turn it again.
	dummyCooldown = 1,
	-- The boss dummy's turns (user 2026-11-13): each boss's first phase, as its Mini then Full.
	bosses = table.freeze({
		{ kind = "SiegeTroll", size = "Mini" },
		{ kind = "SiegeTroll", size = "Full" },
		{ kind = "WarBoar", size = "Mini" },
		{ kind = "WarBoar", size = "Full" },
		{ kind = "SiegeEngine", size = "Mini" },
		{ kind = "SiegeEngine", size = "Full" },
	} :: { { kind: string, size: Types.BossSize } }),
	armor = table.freeze({
		{ label = "None", pieces = {} },
		{ label = "Helmet", pieces = { "Helmet" } },
		{ label = "Shield", pieces = { "Shield", "Helmet" } },
		{ label = "Plate", pieces = { "Helmet", "Chestplate" } },
		{ label = "Full", pieces = { "Shield", "Helmet", "Chestplate" } },
	} :: { { label: string, pieces: { Types.ArmorId } } }),
	auras = table.freeze({ "", "Swift", "Jamming", "Mending", "Warding", "Gloom" }),
	presets = table.freeze({
		{ name = "Goblin Swarm", kind = "Goblin", pack = 10, armor = 1, aura = "", elite = false },
		{ name = "Shield Wall", kind = "Orc", pack = 6, armor = 3, aura = "", elite = false },
		{ name = "Iron Ogres", kind = "Ogre", pack = 3, armor = 5, aura = "", elite = false },
		{ name = "Warded Goblins", kind = "Goblin", pack = 6, armor = 1, aura = "Warding", elite = false },
		{ name = "Mending Orcs", kind = "Orc", pack = 6, armor = 1, aura = "Mending", elite = false },
		{ name = "Swift Rush", kind = "Goblin", pack = 10, armor = 1, aura = "Swift", elite = false },
		{ name = "Archer Line", kind = "GoblinArcher", pack = 6, armor = 1, aura = "", elite = false },
		{ name = "Glider Swarm", kind = "GliderGoblin", pack = 10, armor = 1, aura = "", elite = false },
		{ name = "Elite Ogre", kind = "Ogre", pack = 1, armor = 1, aura = "", elite = true },
	} :: {
		{
			name: string,
			kind: string,
			pack: number,
			armor: number,
			aura: string,
			elite: boolean,
		}
	}),
})
Config.ARENA_ORIGIN = CFrame.new()

-- Testers besides the experience's owner (UserIds), who get cheat mode (TestRules, TestTools). Everyone is a tester
-- in Studio.
Config.TESTERS = table.freeze({ 67852162, 15417396 } :: { number })

-- Place ids of the published game (Studio: Asset Manager > Places > right-click > Copy ID).
Config.PLACE_IDS = table.freeze({ Lobby = 121236392765023, Match = 113892069936240 })
-- A teleport that fails (reserving a server, starting it, or for one player on the way) is tried this many
-- times in all, waiting TELEPORT_RETRY_DELAY seconds times the attempt number in between.
Config.TELEPORT_ATTEMPTS = 3
Config.TELEPORT_RETRY_DELAY = 2
-- Seconds the note of a reserved match server's setup is kept (MemoryStore, Common.Teleport), for it to start.
Config.SETUP_NOTE_TIME = 600

-- Match flow. Times are in seconds.
Config.MATCH_TICK = 0.1
Config.SURVIVAL_MAX_PLAYERS = 6
-- Lobby pad parties (PartyRules): seconds a kicked player is kept out of the party that kicked them (a new
-- party starts with none).
Config.PARTY = table.freeze({ kickBan = 300 })
-- The party bonus (growth hooks, user 2026-11-18): a run's own account XP and Cogs (not its one-off bonuses) times
-- `xp` / `cogs` for a player who cleared a wave with at least `players` in the match (any party, friends or not;
-- stacks with VIP). BoostRules.run, ProgressService.
Config.PARTY_BONUS = table.freeze({ players = 2, xp = 1.05, cogs = 1.05 })
-- Roblox badges (growth hooks, user 2026-11-18): one per whole Codex tab found (Config.CODEX.titles), by tab. The
-- user creates them on the Creator dashboard; 0 = not created yet (nothing is awarded). Common.Badges.
Config.BADGES = table.freeze({
	Enemies = 0,
	Statuses = 0,
	Forms = 0,
	Combos = 0,
	Threads = 0,
}) :: { [string]: number }
-- How far above the pad's top a player's root part still counts as on the pad.
Config.QUEUE_PAD_HEIGHT = 8
-- The build phase waits for a ready player, then counts down this long; once everyone is ready, at most
-- BUILD_ALL_READY_COUNTDOWN more (3-2-1).
Config.BUILD_READY_COUNTDOWN = 10
Config.BUILD_ALL_READY_COUNTDOWN = 3
-- Auto Ready (the HUD's AUTO check, MatchRules.ATTR.AutoReady): seconds into each build phase (or after ticking it)
-- before it readies you. Pressing Ready or Unready yourself overrides it for that build phase.
Config.AUTO_READY_GRACE = 3
-- Party members still teleporting in count toward ready-up and surrender votes (as not ready, not voted)
-- until they arrive or this long after the match server started.
Config.PARTY_JOIN_TIMEOUT = 30
-- How long the end screen shows before players go back to the lobby.
Config.END_SCREEN_DURATION = 10
-- A surrender vote stays open this long; after one fails, a new one can start this long after it ended.
Config.SURRENDER_VOTE_TIME = 30
Config.SURRENDER_COOLDOWN = 60
-- Defeat buy-in offer (once per match, MatchRules.buyInEndsAt): open at most BUY_IN_MAX_TIME, cut to
-- BUY_IN_DECLINE_TIME by the first decline and to BUY_IN_ALL_DECLINED_TIME once everyone declined; the first
-- purchase prompt adds BUY_IN_PROMPT_BONUS once.
Config.BUY_IN_MAX_TIME = 60
Config.BUY_IN_DECLINE_TIME = 15
Config.BUY_IN_ALL_DECLINED_TIME = 3
Config.BUY_IN_PROMPT_BONUS = 5
-- A phase that sells a product (buy-in) waits while a player's
-- prompt for it is open, at most PURCHASE_HOLD_MAX after the prompt opened, and PURCHASE_RECEIPT_WAIT after a
-- purchase for its receipt (Marketplace.pending).
Config.PURCHASE_HOLD_MAX = 45
Config.PURCHASE_RECEIPT_WAIT = 10

-- Core and enemies.
Config.CORE_MAX_HP = 20
-- Survival toughness (WaveRules.hpScale/countScale): ordinary enemies spawned in wave i get WAVE_HP[i] times their
-- max HP (the last entry past the list). Each player past the first adds TEAM_SCALE.hp to every enemy's max HP
-- and TEAM_SCALE.count to every wave group's count. Bosses and Minis skip that (WaveRules.bossHpScale): they take
-- the run's last wave's WAVE_HP over BOSS_HP_WAVE's, never below 1 (a 12-wave easy run x1, normal 17 x1.21, hard 22
-- x1.44), and TEAM_SCALE.bossHp a player past the first (6 players x4.5, about a wave's HP times count; 0.9.55.0, M9
-- balance pass part 2: they had x2 and no run-length curve, so party and long-run bosses fell well behind their
-- waves). 0.9.56.0 (part 3, run flow): hp 0.3 (was 0.2) and bossHp 0.7 (was 0.5): a party's coins grow faster than
-- its enemies (start and clears per player, kills at least KILL_SHARE_MIN each), so 6 players faced 0.65x a solo
-- player's toughness per coin; now about 0.81x (3 players 0.89x, 2 about even), their extra weapons on top.
Config.WAVE_HP = table.freeze({
	1,
	1,
	1,
	1,
	1.1,
	1.3,
	1.35,
	1.4,
	1.45,
	1.5, -- 1-10
	1.57,
	1.64,
	1.71,
	1.78,
	1.85,
	1.92,
	1.99,
	2.06,
	2.13,
	2.2, -- 11-20 (0.5.49.0: steeper from 11, so late waves keep up with income)
	2.28,
	2.36,
	2.44,
	2.52,
	2.6,
	2.68,
	2.76,
	2.84,
	2.92,
	3, -- 21-30
})
Config.BOSS_HP_WAVE = 12
-- The things a run may bring in, one new per wave at most (user 2026-11-12; SurvivalWaves): each enemy kind, or what
-- its TUTORIAL_CARDS card stands for ("Helmet" armor, "Shield" shields and chestplates, "Swift" every aura, "Elite"
-- Elites). Spread by stage (user 2026-11-15, content evaluation E1): `stage` is the first stage it comes in on an easy
-- map, a normal map `ahead.Normal` stages sooner and a hard one `ahead.Hard`; a run brings in the ones its stage has,
-- in this order, at its group's pace (one WAVE_TYPES slot each, so a stage with fewer just brings in fewer). A map's
-- `leans` (MapInfo) come in right after the Goblins and in larger numbers (WAVE_BUILD `lean`); from stage `shuffleFrom`
-- the order after them is shuffled by the week (ChallengeRules.week), Helmets still before Shields.
Config.WAVE_TYPES = table.freeze({
	"Goblin",
	"Orc",
	"Ogre",
	"GoblinArcher",
	"Helmet",
	"Swift",
	"Elite",
	"Shield",
	"OrcShaman",
	"GliderGoblin",
})
Config.WAVE_SPREAD = table.freeze({
	stage = table.freeze({
		Goblin = 1,
		Orc = 1,
		Ogre = 2,
		GoblinArcher = 3,
		Helmet = 4,
		Swift = 5,
		Elite = 6,
		Shield = 7,
		OrcShaman = 8,
		GliderGoblin = 9,
	}),
	ahead = table.freeze({ Easy = 0, Normal = 2, Hard = 4 }),
	shuffleFrom = 6,
})
-- Each map group's runs (Types.GroupRun; user 2026-11-12, DESIGN: Maps and progression). Every stage of a map plays
-- its group's rounds: one wave per WAVE_TYPES entry, plus the boss's Mini and the boss (BossRules.waveBoss), plus
-- `extra` (easy maps bring everything in as fast as they can; normal ones 5 more waves, hard ones 10). Lanes are
-- EnemySpawn markers in name order (a map names them in the order they should open): the first from wave `lanes[1]`,
-- and so on; the last entry opens every spawn left. `bosses[stage]` ends each stage, its Mini 2 waves before: easy
-- maps and low stages lead with the Siege Troll, harder ones bring in the Warchief and the Siege Engine. `hp[stage]`
-- trims the stage's enemy HP for the group (MatchRules.stageHp; 0.9.44.0 Balance pass): groups bring kinds in at
-- different stages, so each needs its own nudge for its maps' curve to stay smooth (tests/StageCurve.luau).
local BOSS_T: Types.BossId, BOSS_W: Types.BossId, BOSS_E: Types.BossId =
	"SiegeTroll", "GoblinWarchief", "OgreSiegeEngine"
local GROUP_RUNS: { [Types.MapGroup]: Types.GroupRun } = {
	Easy = {
		extra = 0,
		rounds = 0,
		lanes = { 1 },
		bosses = { BOSS_T, BOSS_T, BOSS_T, BOSS_T, BOSS_W, BOSS_T, BOSS_W, BOSS_E, BOSS_W, BOSS_E },
		hp = { 1, 0.99, 1.03, 1, 0.99, 0.95, 0.9, 0.92, 0.92, 0.9 },
	},
	Normal = {
		extra = 5,
		rounds = 0,
		lanes = { 1, 6, 11 },
		bosses = { BOSS_T, BOSS_T, BOSS_W, BOSS_T, BOSS_W, BOSS_E, BOSS_T, BOSS_W, BOSS_E, BOSS_E },
		hp = { 1, 1, 0.98, 0.98, 0.94, 0.98, 1, 1.02, 1.01, 0.97 },
	},
	Hard = {
		extra = 10,
		rounds = 0,
		lanes = { 1, 6, 11, 16 },
		bosses = { BOSS_T, BOSS_W, BOSS_E, BOSS_T, BOSS_W, BOSS_E, BOSS_T, BOSS_W, BOSS_E, BOSS_E },
		hp = { 1, 1.01, 0.99, 1.02, 1.07, 1.07, 1.11, 1.06, 1.08, 1.14 },
	},
}
for _, run in GROUP_RUNS do
	run.rounds = #Config.WAVE_TYPES + 2 + run.extra
	table.freeze(run.lanes)
	table.freeze(run.bosses)
	table.freeze(run.hp)
	table.freeze(run)
end
Config.MAP_GROUP_RUNS = table.freeze(GROUP_RUNS)
-- How SurvivalWaves builds a wave (numbers provisional until the stage checkpoint). A wave sends `size.first` enemies
-- on wave 1 and `size.perWave` more each wave after (times the stage's `count`, the map's `crowd` and TEAM_SCALE;
-- flyers come on top, Config.FLYING), shared out by `mix` among the kinds brought in so far; a boss wave sends
-- `escort` of that besides its boss. A kind's first wave sends just `intro` of it. From the armor's first wave a
-- growing share of the armorable kinds' enemies (`armor.from` to `armor.to` by the run's end) wear it; from the
-- auras' first wave `auras.from` to `auras.to` enemies carry one, and from the Elites' `elites.from` to `elites.to`
-- are Elites. A group spreads its enemies over `spread.from` seconds on wave 1 to `spread.to` on the last.
Config.WAVE_BUILD = table.freeze({
	size = table.freeze({ first = 7, perWave = 2.4 }),
	escort = table.freeze({ Full = 0.6, Mini = 0.8 }),
	mix = table.freeze({ Goblin = 4, Orc = 3.5, Ogre = 1, GoblinArcher = 1.2, OrcShaman = 0.6 }),
	intro = table.freeze({ Ogre = 1, GoblinArcher = 2, OrcShaman = 1, GliderGoblin = 2 }),
	armorable = table.freeze({ "Goblin", "Orc", "Ogre", "GoblinArcher" }),
	armor = table.freeze({ from = 0.15, to = 0.6 }),
	auras = table.freeze({ from = 1, to = 4 }),
	elites = table.freeze({ from = 1, to = 3 }),
	spread = table.freeze({ from = 8, to = 16 }),
	-- A map's `leans` (MapInfo) have this times their `mix` share, armor share (up to `leanArmor`), aura and Elite
	-- counts and flyer share.
	lean = 1.6,
	leanArmor = 0.85,
})
-- The Survival stages, 1 to 10 per map (DESIGN: Maps and progression; MatchRules.stage, Types.StageInfo; user
-- 2026-11-11, replacing Easy/Normal/Hard; scaling user 2026-11-12: HP and Dares). Each multiplies every enemy's max
-- HP by `hp` (on top of WAVE_HP and TEAM_SCALE, bosses too) and its waves' counts by `count`, and from stage 4 some
-- Dares are always on (`dares`: they add their risk and score but no coins; picked ones stack on top). Old Easy,
-- Normal and Hard clears carry over as stages 1-3 (user 2026-11-12). Kills pay `killPay` times their coins and
-- wave clears `clearPay` times WAVE_CLEAR_COINS (playtest 2026-11-12: late pay was too much on hard stages). More
-- enemies and the stage's Dares (armor and Elites pay more a kill) raise a run's kill coins by about 65% from stage
-- 1 to 10, so `killPay` falls faster than that: stage 10's run pays about 85% of stage 1's kill coins, 80% of its
-- clear coins (0.6.19.0: the model had left the Dares' extra kill pay out, so stages 4 and 6-10 paid too much). 0.6.16.0 (stage curve,
-- tests/StageCurve.luau): a run's toughness per coin climbs smoothly to about 3.5x stage 1's at stage 10, stage 7
-- about +12% over stage 6 (a level 6 form) and stage 10 about 1.6x stage 6 (level 10 forms and good threads); HP
-- does a stage's climbing with light Dares, Hasty only at stage 9. Provisional until the stage 10 playtest. A party
-- (PartyRules) starts on its leader's newest open stage; a MatchSetup without one plays DEFAULT_STAGE.
local STAGES: { Types.StageInfo } = {
	{ hp = 0.8, count = 1, dares = {}, killPay = 1, clearPay = 1 },
	{ hp = 0.84, count = 1.05, dares = {}, killPay = 0.95, clearPay = 1 },
	{ hp = 0.91, count = 1.1, dares = {}, killPay = 0.9, clearPay = 0.95 },
	{ hp = 0.92, count = 1.15, dares = { "Ironclad" }, killPay = 0.8, clearPay = 0.95 },
	{ hp = 1.02, count = 1.2, dares = { "Glowing" }, killPay = 0.8, clearPay = 0.9 },
	{ hp = 1.06, count = 1.25, dares = { "Crowned", "Glowing" }, killPay = 0.7, clearPay = 0.9 },
	{ hp = 1.07, count = 1.3, dares = { "Ironclad", "Shieldwall" }, killPay = 0.65, clearPay = 0.85 },
	{ hp = 1.11, count = 1.35, dares = { "Ironclad", "Glowing", "Crowned" }, killPay = 0.6, clearPay = 0.85 },
	{ hp = 1.11, count = 1.4, dares = { "Shieldwall", "Hasty", "Glowing" }, killPay = 0.6, clearPay = 0.8 },
	{
		hp = 1.22,
		count = 1.45,
		dares = { "Ironclad", "Shieldwall", "Glowing", "Crowned" },
		killPay = 0.5,
		clearPay = 0.8,
	},
}
for _, info in STAGES do
	table.freeze(info.dares)
	table.freeze(info)
end
Config.STAGES = table.freeze(STAGES)
Config.DEFAULT_STAGE = 1
-- Map progress (DESIGN: Maps and progression; EmblemRules, Common.MapProgress): an owned map (the tutorial's one
-- free, the rest bought: MAP_PRICE) opens on stage 1, and each clear opens the next stage. `open`: the stage clear
-- that opened the next map before 0.8.2.0 (ProfileSchema's migration 7 turns those opens into owned maps). Each stage cleared is an emblem level
-- (EmblemRules: bronze 1-3, silver 4-6, gold 7-9, laurel 10; user 2026-11-12). The first clear of each stage pays
-- `bonus[stage]` Cogs, and the first solo clear (the crown) `crown[stage]` (user 2026-11-06). Kept by the 0.6.16.0
-- economy rerun (tests/Economy.luau).
Config.EMBLEMS = table.freeze({
	open = 1,
	bonus = table.freeze({ 100, 150, 200, 250, 300, 350, 400, 500, 600, 1000 }),
	crown = table.freeze({ 50, 75, 100, 125, 150, 175, 200, 250, 300, 500 }),
})
-- The Daily and Weekly Challenges (DESIGN: Challenges; ChallengeRules; user 2026-11-12, Daily and a hard Weekly
-- 2026-11-15/16): one run the same for everyone each UTC day (the Daily, normal) and each UTC week from Monday (the
-- Weekly, hard). The Daily is rolled from the day's number: a campaign map (in turn, so no map twice running), a
-- stage from `stages.from` to `stages.to`, a weapon (not the starting DEFAULT_WEAPON; nor in a Weekly) and `traps`
-- traps with a Tower, a Floor, a Wall and a Ceiling one among them, and `dares` Dares always on besides the stage's
-- own. The Weekly is the next of
-- WEEKLY_CHALLENGES. Every form plays at form level `level`, owned or not, and no form is rented, swapped or bought
-- there. Each is ranked by score on a solo and a team board per day or week; each player's first win of a day or
-- week pays `bonus[kind]` (Cogs and account XP) once. Provisional.
Config.CHALLENGE = table.freeze({
	stages = table.freeze({ from = 3, to = 5 }),
	traps = 6,
	dares = 2,
	level = 5,
	bonus = table.freeze({
		Daily = table.freeze({ cogs = 150, xp = 100 }),
		Weekly = table.freeze({ cogs = 800, xp = 600 }),
	}),
})
-- The Weekly Challenge's runs (user 2026-11-15: hard, curated), one a week in this order, starting over after the
-- last (ChallengeRules.roll). The campaign maps take turns. Each is a stage with a loadout (a weapon, then traps
-- in any order: a Tower and a Floor, Wall and Ceiling trap among them) and `dares` always on besides the stage's.
-- Rated with tests/StageCurve.luau (its Weekly table: about stage 8-9's toughness per coin on that map, at form
-- level CHALLENGE.level) and a short live run each. Adding, removing or reordering entries changes the current
-- week too: ship such changes near a Monday.
Config.WEEKLY_CHALLENGES = table.freeze({
	{
		title = "Sky Raid",
		map = "MillbrookFarm",
		stage = 7,
		weapon = "Longbow",
		traps = { "ArrowTower", "SpringPad", "RainCloud", "BatteringRam", "SpikeTiles", "TarPit" },
		dares = { "SkyRaid", "Hasty" },
	},
	{
		title = "Iron Tide",
		map = "CastleKeep",
		stage = 7,
		weapon = "WarHammer",
		traps = { "Ballista", "GnomeHut", "StoneCrusher", "IronClaw", "Snare", "RustGargoyle" },
		dares = { "Ironclad", "ThickHide" },
	},
	{
		title = "Hex Choir",
		map = "CathedralGardens",
		stage = 8,
		weapon = "SparkWand",
		traps = { "LightningSpire", "IcicleTiles", "FrostGargoyle", "DragonHead", "TarPit", "JinxSigil" },
		dares = { "Glowing", "Hexed" },
	},
	{
		title = "Cursed Bazaar",
		map = "NightMarket",
		stage = 8,
		weapon = "JinxBook",
		traps = { "WispOrb", "JinxSigil", "LavaCauldron", "ChakramLauncher", "HotCoals", "BrambleBed" },
		dares = { "Hexed", "Crowned" },
	},
	{
		title = "Thick Skulls",
		map = "MillbrookFarm",
		stage = 6,
		weapon = "Maul",
		traps = { "BoulderCannon", "SpringPad", "SwingingLog", "BatteringRam", "Snare", "SpikeTiles" },
		dares = { "ThickHide", "Horde", "Crowned" },
	},
	{
		title = "Crown Guard",
		map = "CastleKeep",
		stage = 8,
		weapon = "Halberd",
		traps = { "SunPrism", "LodestoneRune", "StoneCrusher", "Thornwheel", "SpikeTiles", "WarBanner" },
		dares = { "Crowned", "Ironclad" },
	},
	{
		title = "Swift Shadows",
		map = "CathedralGardens",
		stage = 7,
		weapon = "TwinDaggers",
		traps = { "ArrowTower", "TarPit", "FrostGargoyle", "IronClaw", "IcicleTiles", "Snare" },
		dares = { "Hasty", "Glowing" },
	},
	{
		title = "Arrow Storm",
		map = "NightMarket",
		stage = 7,
		weapon = "VolleyBow",
		traps = { "Ballista", "DecoyDummy", "RainCloud", "DragonHead", "HotCoals", "SpikeTiles" },
		dares = { "Horde", "SkyRaid" },
	},
	{
		title = "Boomerang Blitz",
		map = "MillbrookFarm",
		stage = 7,
		weapon = "Boomerang",
		traps = { "ArrowTower", "SpringPad", "LavaCauldron", "ChakramLauncher", "Thornwheel", "BountyBoard" },
		dares = { "Hasty", "Crowned" },
	},
	{
		title = "Siege Lines",
		map = "CastleKeep",
		stage = 6,
		weapon = "Arbalest",
		traps = { "BoulderCannon", "SpikeTiles", "StoneCrusher", "BatteringRam", "LodestoneRune", "HealingFlower" },
		dares = { "Shieldwall", "ThickHide", "Horde" },
	},
	{
		title = "Elite Vigil",
		map = "CathedralGardens",
		stage = 8,
		weapon = "Greatsword",
		traps = { "SunPrism", "BrambleBed", "SwingingLog", "IronClaw", "Snare", "WarBanner" },
		dares = { "Crowned" },
	},
	{
		title = "Market Brawl",
		map = "NightMarket",
		stage = 8,
		weapon = "Maul",
		traps = { "LightningSpire", "SpringPad", "StoneCrusher", "BatteringRam", "TarPit", "GnomeHut" },
		dares = { "Ironclad", "Hexed" },
	},
	{
		title = "Fire and Brimstone",
		map = "MillbrookFarm",
		stage = 7,
		weapon = "AlchemistBombs",
		traps = { "WispOrb", "HotCoals", "LavaCauldron", "DragonHead", "TarPit", "ManaCrystal" },
		dares = { "Hasty", "Glowing" },
	},
	{
		title = "Last Wall",
		map = "CastleKeep",
		stage = 7,
		weapon = "ShortSword",
		traps = { "ArrowTower", "SpikeTiles", "RainCloud", "IronClaw", "Snare", "ThornHedge" },
		dares = { "Shieldwall", "Hasty" },
	},
	{
		title = "Thorn Garden",
		map = "CathedralGardens",
		stage = 7,
		weapon = "Spear",
		traps = { "Ballista", "BrambleBed", "RustGargoyle", "Thornwheel", "SpikeTiles", "ThornHedge" },
		dares = { "Horde", "Ironclad", "Glowing" },
	},
	{
		title = "Sunbeam Night",
		map = "NightMarket",
		stage = 6,
		weapon = "SunbeamStaff",
		traps = { "SunPrism", "IcicleTiles", "FrostGargoyle", "ChakramLauncher", "Snare", "HealingFlower" },
		dares = { "Glowing", "Hasty", "Crowned" },
	},
	{
		title = "Hook and Pit",
		map = "MillbrookFarm",
		stage = 8,
		weapon = "HookCrossbow",
		traps = { "LightningSpire", "SpringPad", "StoneCrusher", "BatteringRam", "JinxSigil", "LodestoneRune" },
		dares = { "Horde", "Crowned" },
	},
	{
		title = "Bolt Rain",
		map = "CastleKeep",
		stage = 7,
		weapon = "RepeaterCrossbow",
		traps = { "ArrowTower", "TarPit", "LavaCauldron", "DragonHead", "HotCoals", "BountyBoard" },
		dares = { "ThickHide", "Glowing" },
	},
	{
		title = "Glider Graveyard",
		map = "CathedralGardens",
		stage = 7,
		weapon = "Shortbow",
		traps = { "WispOrb", "DecoyDummy", "SwingingLog", "ChakramLauncher", "IcicleTiles", "Snare" },
		dares = { "Shieldwall", "SkyRaid", "Crowned" },
	},
	{
		title = "Midnight Hunt",
		map = "NightMarket",
		stage = 8,
		weapon = "Longbow",
		traps = { "Ballista", "GnomeHut", "RainCloud", "IronClaw", "BrambleBed", "WarBanner" },
		dares = { "Hexed", "Shieldwall" },
	},
} :: { Types.ChallengeEntry })
for _, entry in Config.WEEKLY_CHALLENGES do
	table.freeze(entry.traps)
	table.freeze(entry.dares)
	table.freeze(entry)
end
Config.TEAM_SCALE = table.freeze({ hp = 0.3, count = 0.15, bossHp = 0.7 })
Config.ENEMIES = {
	Goblin = {
		maxHp = 40,
		speed = 18,
		coreDamage = 1,
		size = 2.5,
		knockback = 1.6,
		attackDamage = 5,
		attackReach = 2,
		attackCooldown = 1,
		buildUp = 1,
		reward = 12,
		color = Color3.fromRGB(140, 205, 70),
	},
	Orc = {
		maxHp = 100,
		speed = 10,
		coreDamage = 2,
		size = 4,
		knockback = 1,
		attackDamage = 10,
		attackReach = 2.5,
		attackCooldown = 1.5,
		buildUp = 1,
		reward = 22,
		color = Color3.fromRGB(80, 150, 135),
	},
	Ogre = {
		maxHp = 300,
		speed = 6,
		coreDamage = 5,
		size = 7,
		knockback = 0.25,
		attackDamage = 30,
		attackReach = 3.5,
		attackCooldown = 2.5,
		buildUp = 2,
		reward = 90,
		color = Color3.fromRGB(175, 125, 200),
		attacksDefenses = true,
		sparesFloorTraps = true,
	},
	-- Ranged: stops to shoot players it can see, a telegraphed draw, then an arrow they can sidestep.
	GoblinArcher = {
		maxHp = 45,
		speed = 15,
		coreDamage = 1,
		size = 2.6,
		knockback = 1.5,
		attackDamage = 4,
		attackReach = 2,
		attackCooldown = 1,
		buildUp = 1,
		reward = 16,
		color = Color3.fromRGB(165, 195, 80),
		bow = {
			range = 30,
			draw = 0.7,
			cooldown = 2.5,
			damage = 10,
			arrowSpeed = 50,
			arrowRadius = 1.6,
			reach = 45,
		},
	},
	-- Flying (DESIGN: Flying, user 2026-11-07): a goblin on a patched hang-glider. Airborne it flies its own air
	-- lane over Barricades, gates and floor traps; any direct hit or knock grounds it (FLYING).
	GliderGoblin = {
		maxHp = 35,
		speed = 16,
		coreDamage = 1,
		size = 2.5,
		knockback = 1.6,
		attackDamage = 5,
		attackReach = 2,
		attackCooldown = 1,
		buildUp = 1,
		reward = 16,
		color = Color3.fromRGB(150, 200, 85),
		flying = true,
	},
	-- Caster: a robed Orc with a staff; each rolls a school (SPELLS) shown by its robe colour and the staff's glowing
	-- orb. Paler sage skin than the Orc's teal, so the two read apart in a crowd.
	OrcShaman = {
		maxHp = 90,
		speed = 9,
		coreDamage = 2,
		size = 3.8,
		knockback = 1,
		attackDamage = 6,
		attackReach = 2.5,
		attackCooldown = 1.5,
		buildUp = 1,
		reward = 30,
		color = Color3.fromRGB(150, 180, 110),
		spells = { "Hex", "Ward", "Curse" },
	},
	-- Boss (BOSSES.SiegeTroll): a huge mossy troll with a tree-trunk club.
	SiegeTroll = {
		maxHp = 2500,
		speed = 5,
		coreDamage = 10,
		size = 9,
		knockback = 0.15,
		attackDamage = 25,
		attackReach = 4,
		attackCooldown = 2,
		buildUp = 4,
		reward = 300,
		color = Color3.fromRGB(105, 140, 85),
		ccResist = 0.75,
		boss = "SiegeTroll",
		smash = true,
		wallDamage = 150,
	},
	-- Boss (BOSSES.GoblinWarchief), first phase: a huge war boar with the Warchief riding it. When it falls the Warchief tumbles off and fights on foot.
	WarBoar = {
		maxHp = 1600,
		speed = 7,
		coreDamage = 10,
		size = 8,
		knockback = 0.15,
		attackDamage = 20,
		attackReach = 4,
		attackCooldown = 1.5,
		buildUp = 4,
		reward = 200,
		color = Color3.fromRGB(85, 75, 75),
		ccResist = 0.75,
		boss = "GoblinWarchief",
		smash = true,
		wallDamage = 150,
	},
	-- Boss (BOSSES.GoblinWarchief), second phase: the Warchief on foot, quick and easier to knock around.
	GoblinWarchief = {
		maxHp = 900,
		speed = 12,
		coreDamage = 6,
		size = 4.5,
		knockback = 0.5,
		attackDamage = 15,
		attackReach = 2.5,
		attackCooldown = 1.2,
		buildUp = 3,
		reward = 150,
		color = Color3.fromRGB(130, 190, 70),
		ccResist = 0.5,
		boss = "GoblinWarchief",
	},
	-- Boss (BOSSES.OgreSiegeEngine): a wheeled battering ram with a mortar on its roof, pushed by Ogres. A
	-- vehicle.
	SiegeEngine = {
		maxHp = 2600,
		speed = 4,
		coreDamage = 12,
		size = 9,
		knockback = 0,
		attackDamage = 25,
		attackReach = 4,
		attackCooldown = 2,
		buildUp = 5,
		reward = 300,
		color = Color3.fromRGB(140, 95, 55),
		ccResist = 0.6,
		boss = "OgreSiegeEngine",
		smash = true,
		wallDamage = 200,
		vehicle = true,
	},
} :: { [Types.EnemyKind]: Types.EnemyStats }
-- A vehicle's walking speed never drops below this share of its own from statuses (stuns and roots included).
Config.VEHICLE_MIN_SPEED = 0.35
-- Enemies at least this wide (studs) count as large: defenses with `largeStatuses` give them those instead.
Config.LARGE_ENEMY_SIZE = 6

-- Caster schools (Types.SpellStats). Hex's Daze lasts DEFENSE_DAZE_TIME.
Config.SPELLS = {
	Hex = {
		displayName = "Hexer",
		color = Color3.fromRGB(165, 85, 235),
		range = 28,
		cast = 0.9,
		cooldown = 5,
		boltSpeed = 40,
	},
	Ward = {
		displayName = "Warder",
		color = Color3.fromRGB(80, 175, 255),
		range = 12,
		cast = 0.9,
		cooldown = 7,
		radius = 12,
		shield = 0.3,
		shieldTime = 6,
	},
	Curse = {
		displayName = "Curser",
		color = Color3.fromRGB(235, 60, 160),
		range = 26,
		cast = 0.9,
		cooldown = 4,
		boltSpeed = 22,
		boltRadius = 1.8,
		reach = 40,
		damage = 4,
		slow = 0.7,
		weaken = 0.8,
		curseTime = 4,
	},
} :: { [Types.SpellId]: Types.SpellStats }

-- Armored (ArmorRules): pieces an enemy can wear. Damage goes to the pieces first, outermost (lowest `order`)
-- first, and carries over into the next piece and then HP. Heavy hits do ARMOR_HEAVY times damage to armor
-- (Rusted doubles it again). While any piece is left the enemy only takes ARMOR_STATUSES (Shock and Ice get
-- through the metal, and rust eats it). Each piece worn also takes `knockResist` off every knock (never below
-- KNOCK_MIN_SHARE of it with weight and size; user 2026-11-11).
Config.ARMOR = {
	Shield = { mount = "Front", hpShare = 0.4, order = 1, color = Color3.fromRGB(150, 110, 70), knockResist = 0.25 },
	Helmet = { mount = "Head", hpShare = 0.3, order = 2, color = Color3.fromRGB(175, 180, 190), knockResist = 0.15 },
	Chestplate = {
		mount = "Chest",
		hpShare = 0.5,
		order = 3,
		color = Color3.fromRGB(150, 155, 165),
		knockResist = 0.35,
	},
} :: { [Types.ArmorId]: Types.ArmorStats }
Config.ARMOR_HEAVY = 2
Config.ARMOR_STATUSES = { "Shocked", "Electrocuted", "Chilled", "Frozen", "Rusted" } :: { Types.StatusId }
-- Coins a kill pays on top of the enemy's reward, per piece it spawned with.
Config.ARMOR_REWARD = 0.25

-- Enchanted (AuraRules): auras an enemy can carry. Enemies that attack defenses Daze them (DEFENSE_DAZE_TIME).
Config.AURAS = {
	Swift = { displayName = "Swift", color = Color3.fromRGB(110, 255, 190), look = "Gust", radius = 12, speed = 1.4 },
	Jamming = {
		displayName = "Jamming",
		color = Color3.fromRGB(190, 90, 255),
		look = "Static",
		radius = 14,
		cooldown = 2,
		attacksDefenses = true,
	},
	Mending = {
		displayName = "Mending",
		color = Color3.fromRGB(255, 120, 170),
		look = "Mend",
		radius = 12,
		heal = 0.06,
	},
	Warding = { displayName = "Warding", color = Color3.fromRGB(150, 200, 255), look = "Ward", radius = 12, ward = 0.5 },
	Gloom = {
		displayName = "Gloom",
		color = Color3.fromRGB(90, 70, 140),
		look = "Gloom",
		radius = 14,
		playerSpeed = 0.75,
		playerDamage = 0.75,
	},
} :: { [Types.AuraId]: Types.AuraStats }
-- The most HP a second the auras heal any enemy (AuraRules.healRate), times the HP scale it spawned with (stage,
-- wave and team; Elite and Mini sizes left out). 0.6.25.0: a stage 10 Siege Troll in a Mending pack heals 35 HP/s
-- solo (52 uncapped at its 1.5%; 210 before at 6%), a stage 10 wave 20 Elite Ogre 77 (was 166); ordinary
-- enemies stay under it (docs/ttk-tables.md, Mending on big enemies).
Config.AURA_HEAL_CAP = 25
-- Seconds between aura updates (who is in which aura).
Config.AURA_TICK = 0.25
-- The dashed rim of an aura on other traps drawn on the ground (`showsArea` "Defenses", Mana Crystal), unlike
-- the solid rim in its own colour of one on players (War Banner).
Config.DEFENSE_AREA_COLOR = Color3.fromRGB(70, 225, 215)

-- Elite (EnemyRules.elite, any kind): its body is `size` times bigger, it has `hp` times the HP, pays `coins`
-- times the reward, deals `coreDamage` times the Core damage and resists `ccResist` of every crowd control
-- (shorter stuns, weaker knocks) on top of the short-term resistance. Shown with a crown and a glow in `color`.
Config.ELITE = table.freeze({
	size = 1.2,
	hp = 3,
	coins = 3,
	coreDamage = 2,
	ccResist = 0.5,
	color = Color3.fromRGB(255, 205, 70),
})

-- The trait each Elite rolls at spawn (Types.EliteTraitStats). Splitter's copies wear a crown in its color.
Config.ELITE_TRAITS = table.freeze({
	Enrage = { displayName = "Enrage", color = Color3.fromRGB(255, 70, 50), below = 0.5, speed = 1.2 },
	Splitter = {
		displayName = "Splitter",
		color = Color3.fromRGB(200, 210, 225),
		count = 2,
		size = 0.8,
		coins = 0.5,
	},
	Bouncer = { displayName = "Bouncer", color = Color3.fromRGB(90, 200, 255), knock = 0.5, speed = 2, time = 1 },
	Regenerating = {
		displayName = "Regenerating",
		color = Color3.fromRGB(110, 230, 110),
		delay = 3,
		heal = 0.03,
		steps = 4,
	},
	Rally = { displayName = "Rally", color = Color3.fromRGB(255, 160, 60), radius = 10, speed = 1.2 },
	Vampiric = { displayName = "Vampiric", color = Color3.fromRGB(190, 30, 70), drain = 0.5 },
} :: { [Types.EliteTrait]: Types.EliteTraitStats })

-- Bosses (BossRules, BossService; DESIGN: Bosses). A full boss leads a run's last wave and its Mini the wave 2 before
-- (BossRules.waveBoss), BOSS_SPAWN_DELAY seconds into the wave; which boss is the stage's (MAP_GROUP_RUNS `bosses`).
Config.BOSSES = table.freeze({
	SiegeTroll = {
		displayName = "Siege Troll",
		kind = "SiegeTroll",
		attacks = { "Summon", "Slam", "LogRoll", "Boulder", "Roar" },
		mini = {
			displayName = "Young Siege Troll",
			hp = 0.4,
			size = 0.8,
			coins = 0.5,
			coreDamage = 0.5,
			color = Color3.fromRGB(150, 150, 80),
			attacks = { "Slam", "LogRoll", "Boulder" },
		},
	},
	GoblinWarchief = {
		displayName = "Goblin Warchief",
		kind = "WarBoar",
		attacks = { "Summon", "Charge", "Slam", "Boulder", "Roar" },
		dismount = {
			kind = "GoblinWarchief",
			attacks = { "Slam", "Boulder", "Roar" },
			miniAttacks = { "Slam", "Boulder" },
		},
		mini = {
			displayName = "Goblin Boar Rider",
			hp = 0.4,
			size = 0.8,
			coins = 0.5,
			coreDamage = 0.5,
			color = Color3.fromRGB(140, 95, 60),
			attacks = { "Charge", "Slam", "Boulder" },
		},
	},
	OgreSiegeEngine = {
		displayName = "Ogre Siege Engine",
		kind = "SiegeEngine",
		attacks = { "Summon", "Mortar", "Slam", "Roar" },
		crew = { kind = "Ogre", count = 2, miniCount = 1 },
		mini = {
			displayName = "Ogre Battering Ram",
			hp = 0.4,
			size = 0.8,
			coins = 0.5,
			coreDamage = 0.5,
			color = Color3.fromRGB(175, 130, 85),
			attacks = { "Mortar", "Slam" },
		},
	},
} :: { [Types.BossId]: Types.BossStats })
Config.BOSS_ORDER = table.freeze({ "SiegeTroll" :: Types.BossId, "GoblinWarchief", "OgreSiegeEngine" })
-- A dismounting boss's next phase is thrown off this fast sideways and up (a tumble).
Config.BOSS_DISMOUNT_KNOCK = table.freeze({ out = 30, up = 45 })
Config.BOSS_SPAWN_DELAY = 4
-- A boss tries its first attack this long after spawning, and waits at least BOSS_ATTACK_GAP between attacks.
-- It stays still BOSS_RECOVER seconds after each strike. A stun or knock during a wind-up cuts the attack short
-- ("Interrupted!"), and it tries again BOSS_RETRY seconds later.
Config.BOSS_FIRST_ATTACK = 3
Config.BOSS_ATTACK_GAP = 2.5
Config.BOSS_RECOVER = 0.6
Config.BOSS_RETRY = 2
-- A boss knocked into a Tumble Pit climbs back out where it fell in, losing this share of its max HP.
Config.BOSS_PIT_DAMAGE = 0.15
-- Route cost of each Barricade cell for a smashing boss (cheap: it goes straight through). Only the tutorial hook's
-- troll smashes (EnemyService.setBossesSmash); every other boss walks the ordinary routes.
Config.BOSS_SMASH_COST = 1
-- The boss attacks (Types.BossAttackStats), each telegraphed in `color`.
Config.BOSS_ATTACKS = table.freeze({
	Slam = {
		displayName = "Ground Slam",
		windUp = 1.6,
		cooldown = 9,
		color = Color3.fromRGB(255, 70, 50),
		radius = 11,
		damage = 30,
		defenseDamage = 60,
		edge = 0.4,
		knock = 70,
	},
	Roar = {
		displayName = "War Roar",
		windUp = 0.9,
		cooldown = 16,
		color = Color3.fromRGB(255, 160, 60),
		radius = 16,
		speed = 1.4,
		time = 5,
		needs = 2,
	},
	Boulder = {
		displayName = "Boulder Toss",
		windUp = 1,
		cooldown = 7,
		color = Color3.fromRGB(255, 120, 60),
		range = 50,
		flight = 1.3,
		radius = 4.5,
		damage = 25,
		defenseDamage = 25,
	},
	Summon = {
		displayName = "Summon",
		windUp = 1.2,
		cooldown = 0,
		color = Color3.fromRGB(140, 205, 70),
		kind = "Goblin",
		count = 4,
		at = { 0.66, 0.33 },
	},
	Charge = {
		displayName = "Boar Charge",
		windUp = 1.6,
		cooldown = 11,
		color = Color3.fromRGB(255, 70, 50),
		range = 32,
		speed = 4,
		width = 2,
		damage = 30,
		defenseDamage = 50,
		knock = 60,
	},
	Mortar = {
		displayName = "Mortar Barrage",
		windUp = 1.2,
		cooldown = 9,
		color = Color3.fromRGB(255, 120, 60),
		range = 60,
		count = 3,
		spread = 9,
		flight = 0.9,
		radius = 4,
		damage = 25,
		defenseDamage = 30,
	},
	LogRoll = {
		displayName = "Log Roll",
		windUp = 1.6,
		cooldown = 13,
		color = Color3.fromRGB(255, 70, 50),
		range = 55,
		width = 5,
		speed = 28,
		damage = 35,
		defenseDamage = 50,
	},
} :: { [Types.BossAttack]: Types.BossAttackStats })

-- Economy and placement (BuildRules). Each player starts with START_COINS; kills pay Config.ENEMIES[kind].reward,
-- times the stage's `killPay` (STAGES), each player getting an equal share but at least KILL_SHARE_MIN of it
-- (BuildRules.share). Each cleared wave but the last pays every player WAVE_CLEAR_COINS: base + perWave times the
-- wave, times the stage's `clearPay` (MatchRules.clearCoins). Selling refunds SELL_REFUND of what
-- was spent. Defenses are placed within BUILD_RANGE studs, and upgraded and sold within it in combat (any distance
-- in the build phase). In combat the defense card waits MANAGE_ATTACK_PAUSE seconds after this player's last attack.
Config.START_COINS = 700
Config.KILL_SHARE_MIN = 0.5
Config.WAVE_CLEAR_COINS = table.freeze({ base = 150, perWave = 25 })
-- Checkpoints (map `Checkpoint` markers, CheckpointService; user 2026-11-06): gates across a lane that enemies
-- stop at and hit until they break, then walk on; gone for the rest of the run. HP: `hp` times
-- WaveRules.countScale (more players, more enemies). Each one standing when a wave is cleared pays every player
-- `holdCoins`.
Config.CHECKPOINT = table.freeze({ hp = 1500, holdCoins = 20 })
-- Sub-cores (a map's `SubCore` marker, SubCoreService; hard maps, user 2026-11-12, numbers provisional): a crystal
-- that holds the map's last `Holds` lanes closed. Melee enemies passing within their attack reach plus `reach`
-- studs stop and batter it (Ranged and Casters walk past) until it falls; then every lane opens from the next wave
-- and each ordinary spawn brings `extra` more on the freed lanes (fractions add up), with `extraHp` times the HP.
-- HP: `hp` times WaveRules.countScale, never healed (a buy-in puts it back as it was at the wave's start); standing
-- at a wave's clear it pays every player `holdCoins`.
Config.SUB_CORE = table.freeze({ hp = 6000, reach = 1.5, extra = 0.5, extraHp = 1.3, holdCoins = 40 })
-- Starting coins in the Studio sandbox (MatchRules.ATTR.Sandbox), enough to buy and upgrade anything.
Config.SANDBOX_COINS = 100000
-- The most ordinary enemies alive at once in a wave (MatchService); the rest of the wave waits for room.
Config.MAX_LIVE_ENEMIES = 60
-- The most enemies one press of the Sandbox menu's Dummies tab sends (RequestSandboxSpawn).
Config.SANDBOX_SPAWN_MAX = 10
Config.SELL_REFUND = 0.75
Config.BUILD_RANGE = 60
Config.MANAGE_ATTACK_PAUSE = 1

-- Defenses (Types.DefenseStats, DefenseRules). Footprints are `size` x `size` cells (2 for every form but the Barricade and the four
-- auras since 0.9.40.0, user 2026-11-16; models drawn at 1x1 grow, DefenseModel); `reach` = how far their effect
-- reaches sideways from the footprint's middle, in studs. `upgrades` = tiers I-III (UpgradeRules): each
-- one's cost and the stats it changes. `starter` = in the starter pool (LoadoutRules), else locked until unlocked.
-- `price` = the base of its Cog unlock price (UNLOCK_PRICE), apart from `cost` in coins to place it. A defense with no `upgrades` never upgrades.
-- `turns` = the player chooses which way it faces; only for forms whose facing changes what they hit. The rest
-- place at one fixed orientation (BuildRules.placedRotation).
Config.DEFENSES = {
	-- Always in the loadout (no slot). Blocks and reroutes enemies; never attacked (no upgrades).
	Barricade = {
		displayName = "Barricade",
		order = 0,
		starter = false,
		always = true,
		price = 0,
		family = "Barricade",
		surfaces = { "Floor" },
		kind = "Block",
		element = "Physical",
		cost = 20, -- 40 while it was 2x2 (0.9.40.0-0.9.44.3); 1x1 again (user 2026-11-16)
		size = 1,
		height = 4,
		reach = 0,
		color = Color3.fromRGB(160, 110, 60),
		cooldown = 0,
		windup = 0,
		damage = 0,
		knockback = 0,
		lift = 0,
		push = "None",
		sound = "PlaceSet",
		placeSound = "BarricadePlace",
		shot = "Striker",
		blocks = true,
		line = true,
		upgrades = {},
	},
	-- Mounts (user 2026-11-12): wall and ceiling surfaces where the map has none, on the Barricade's tile (G cycles).
	-- They take damage like any defense; while one is broken the traps on it are off. Numbers provisional.
	-- A 2x2 stone block, 2 cells tall, that blocks like a Barricade; each side is a 2x2 wall grid, its roof a 2x2
	-- grid for WALL_TOP_FAMILIES (user 2026-11-15). Flyers climb over it (FLYING `overClear`).
	WallBlock = {
		displayName = "Stone Wall",
		order = 0.1,
		starter = false,
		always = true,
		under = "Barricade",
		mount = "Wall",
		price = 0,
		family = "Barricade",
		surfaces = { "Floor" },
		kind = "Block",
		element = "Physical",
		cost = 60,
		size = 2,
		height = 8,
		reach = 0,
		hp = 300,
		color = Color3.fromRGB(150, 146, 138),
		cooldown = 0,
		windup = 0,
		damage = 0,
		knockback = 0,
		lift = 0,
		push = "None",
		sound = "PlaceSet",
		placeSound = "BarricadePlace",
		shot = "Striker",
		blocks = true,
		upgrades = {},
	},
	-- A 2x2 plank roof on four thin corner posts; enemies walk under it and floor traps fit beneath. Its underside
	-- (CANOPY_ROOF under `height`) is a 2x2 ceiling grid.
	Canopy = {
		displayName = "Canopy",
		order = 0.2,
		starter = false,
		always = true,
		under = "Barricade",
		mount = "Ceiling",
		price = 0,
		family = "Barricade",
		surfaces = { "Floor" },
		kind = "Block",
		element = "Physical",
		cost = 60,
		size = 2,
		height = 13,
		reach = 0,
		hp = 200,
		color = Color3.fromRGB(150, 100, 60),
		cooldown = 0,
		windup = 0,
		damage = 0,
		knockback = 0,
		lift = 0,
		push = "None",
		sound = "PlaceSet",
		placeSound = "BarricadePlace",
		shot = "Striker",
		upgrades = {},
	},
	SpringPad = {
		displayName = "Spring Pad",
		order = 1,
		starter = true,
		price = 120,
		family = "Kinetic",
		surfaces = { "Floor" },
		kind = "Trap",
		element = "Heavy",
		cost = 100,
		size = 2,
		height = 0.6,
		reach = 4,
		color = Color3.fromRGB(90, 200, 120),
		cooldown = 3,
		windup = 0.1,
		damage = 10,
		knockback = 30,
		lift = 50,
		push = "Facing",
		turns = true,
		sound = "SpringBoing",
		shot = "Striker",
		upgrades = {
			{ cost = 75, damage = 15, cooldown = 2.6 },
			{ cost = 125, knockback = 38, lift = 60, cooldown = 2.3 },
			{ cost = 200, damage = 25, cooldown = 2, reach = 5 },
		},
	},
	-- Rains on the area under it; every few showers lightning strikes a Wet enemy under it. 2x2 (0.6.26.0, was 1x1).
	RainCloud = {
		displayName = "Storm Cloud",
		order = 2,
		starter = true,
		price = 150,
		family = "Elemental",
		surfaces = { "Ceiling" },
		kind = "Trap",
		element = "Water",
		cost = 175,
		size = 2,
		height = 3.2,
		reach = 7,
		color = Color3.fromRGB(80, 170, 255),
		cooldown = 2.5,
		windup = 0.35,
		damage = 4,
		knockback = 0,
		lift = 0,
		push = "None",
		sound = "StormShower",
		shot = "Shower",
		leaves = "Puddle",
		leavesRadius = 6,
		boltEvery = 4,
		boltDamage = 20,
		upgrades = {
			{ cost = 100, damage = 6, boltDamage = 28 },
			{ cost = 150, reach = 8, leavesRadius = 7, cooldown = 2.1 },
			{ cost = 225, damage = 9, leavesRadius = 8, cooldown = 1.8, boltDamage = 40 },
		},
	},
	BatteringRam = {
		displayName = "Battering Ram",
		order = 3,
		starter = false,
		price = 130,
		family = "Kinetic",
		surfaces = { "Wall" },
		kind = "Trap",
		element = "Heavy",
		cost = 125,
		size = 2,
		height = 1.5,
		reach = 10,
		color = Color3.fromRGB(230, 70, 90),
		cooldown = 2.5,
		windup = 0.15,
		damage = 25,
		knockback = 60,
		lift = 20,
		push = "Outward",
		sound = "GlovePunch",
		shot = "Striker",
		upgrades = {
			{ cost = 90, damage = 35 },
			{ cost = 140, knockback = 75, cooldown = 2.1 },
			{ cost = 210, damage = 50, reach = 13, cooldown = 1.8 },
		},
	},
	LightningSpire = {
		displayName = "Lightning Spire",
		order = 4,
		starter = true,
		price = 250,
		family = "Sentry",
		surfaces = { "Floor", "Wall" },
		kind = "Tower",
		element = "Shock",
		cost = 200,
		size = 1, -- 2x2 0.9.40.0-0.10.14.0 (user 2026-11-17: 1x1 again)
		height = 2.5,
		reach = 20,
		color = Color3.fromRGB(255, 220, 60),
		cooldown = 1.5,
		windup = 0,
		damage = 12,
		knockback = 0,
		lift = 0,
		push = "None",
		target = "Strongest",
		sound = "ZapCrackle",
		shot = "Bolt",
		chain = 8,
		chainNeeds = "Wet",
		upgrades = {
			{ cost = 125, damage = 16 },
			{ cost = 175, chain = 11, cooldown = 1.25 },
			{ cost = 275, damage = 22, reach = 24 },
		},
	},
	StoneCrusher = {
		displayName = "Stone Crusher",
		order = 5,
		starter = true,
		price = 160,
		family = "Kinetic",
		surfaces = { "Ceiling" },
		kind = "Trap",
		element = "Heavy",
		cost = 175,
		size = 2,
		height = 2,
		reach = 6,
		color = Color3.fromRGB(80, 150, 135),
		cooldown = 4,
		windup = 0.35,
		damage = 40,
		knockback = 12,
		lift = 8,
		push = "Radial",
		status = "Staggered",
		sound = "BonkerThunk",
		shot = "Striker",
		upgrades = {
			{ cost = 110, damage = 55 },
			{ cost = 160, reach = 8, cooldown = 3.6 },
			{ cost = 250, damage = 75, cooldown = 3.2 },
		},
	},
	LavaCauldron = {
		displayName = "Lava Cauldron",
		order = 6,
		starter = false,
		price = 250,
		family = "Elemental",
		surfaces = { "Ceiling" },
		kind = "Trap",
		element = "Fire",
		cost = 175,
		size = 2,
		height = 3,
		reach = 4,
		color = Color3.fromRGB(255, 90, 30),
		cooldown = 5,
		windup = 0.5,
		damage = 40,
		knockback = 0,
		lift = 0,
		push = "None",
		sound = "MagmaGlob",
		shot = "Drop",
		leaves = "Lava",
		leavesRadius = 4,
		leavesFor = 3,
		upgrades = {
			{ cost = 110, damage = 55 },
			{ cost = 160, leavesRadius = 6, cooldown = 4.2 },
			{ cost = 250, damage = 75, reach = 5 },
		},
	},
	-- Spikes snap up out of the tile under whoever walks over it. Cheap, and placed in lines (dragging).
	SpikeTiles = {
		displayName = "Spike Tiles",
		order = 7,
		starter = false,
		price = 110,
		family = "Rune",
		surfaces = { "Floor" },
		kind = "Trap",
		element = "Physical",
		cost = 105, -- 70 until 0.9.40.0 (2x2: x1.5 cost and damage)
		size = 2,
		height = 0.4,
		reach = 4,
		color = Color3.fromRGB(150, 140, 200),
		cooldown = 1.5,
		windup = 0.05,
		damage = 33,
		knockback = 0,
		lift = 0,
		push = "None",
		sound = "SnapTilesPop",
		shot = "Striker",
		contact = true,
		line = true,
		upgrades = {
			{ cost = 75, damage = 45 },
			{ cost = 120, cooldown = 1.2 },
			{ cost = 195, damage = 63 },
		},
	},
	-- Spills sticky tar over the patch around it whenever an enemy steps on it: Tarred, a far stronger slow.
	TarPit = {
		displayName = "Tar Pit",
		setup = true,
		order = 8,
		starter = false,
		price = 120,
		family = "Rune",
		surfaces = { "Floor" },
		kind = "Trap",
		element = "Goo",
		cost = 90,
		size = 2,
		height = 0.3,
		reach = 4,
		color = Color3.fromRGB(110, 200, 80),
		cooldown = 3,
		windup = 0.15,
		damage = 2,
		knockback = 0,
		lift = 0,
		push = "None",
		sound = "GooSquelch",
		shot = "Flare",
		contact = true,
		leaves = "Goo",
		leavesRadius = 4,
		upgrades = {
			{ cost = 70, leavesRadius = 5 },
			{ cost = 110, cooldown = 2.5, reach = 5 },
			{ cost = 170, damage = 4, leavesRadius = 6 },
		},
	},
	-- The slow burn: hits each enemy on it every second, harder the longer it stays (`heat`).
	HotCoals = {
		displayName = "Hot Coals",
		order = 9,
		starter = false,
		price = 200,
		family = "Rune",
		surfaces = { "Floor" },
		kind = "Trap",
		element = "Fire",
		cost = 140,
		size = 2,
		height = 0.3,
		reach = 4,
		color = Color3.fromRGB(150, 50, 30),
		cooldown = 1,
		windup = 0.2,
		damage = 4,
		knockback = 0,
		lift = 0,
		push = "None",
		sound = "CoalsFlare",
		shot = "Flare",
		contact = true,
		heat = 0.5,
		heatMax = 3,
		upgrades = {
			{ cost = 100, damage = 6 },
			{ cost = 150, cooldown = 0.8 },
			{ cost = 225, damage = 9, reach = 5 },
		},
	},
	-- Snaps shut the instant an enemy steps on it, on the one nearest its middle, and Roots it longer than Bramble
	-- Bed does (the single-target hold for Elites); large ones only Stagger.
	Snare = {
		displayName = "Snare",
		order = 10,
		starter = false,
		price = 180,
		family = "Rune",
		surfaces = { "Floor" },
		kind = "Trap",
		element = "Physical",
		cost = 120,
		size = 2,
		height = 0.4,
		reach = 4,
		color = Color3.fromRGB(190, 150, 90),
		cooldown = 5,
		windup = 0,
		quick = true,
		damage = 25,
		knockback = 0,
		lift = 0,
		push = "None",
		status = "Rooted",
		largeStatuses = { "Staggered" },
		statusLength = 1.6,
		targets = 1,
		sound = "MouseTrapSnap",
		shot = "Striker",
		upgrades = {
			{ cost = 80, damage = 35 },
			{ cost = 120, cooldown = 4 },
			{ cost = 190, damage = 50, reach = 3 },
		},
	},
	-- Ice spikes snap up under whoever steps on it: damage and Chilled, so a line of them builds up to Frozen.
	IcicleTiles = {
		displayName = "Icicle Tiles",
		order = 10.1,
		starter = false,
		price = 180,
		family = "Rune",
		surfaces = { "Floor" },
		kind = "Trap",
		element = "Ice",
		cost = 135, -- 90 until 0.9.40.0 (2x2: x1.5 cost and damage)
		size = 2,
		height = 0.4,
		reach = 4,
		color = Color3.fromRGB(150, 210, 240),
		cooldown = 2,
		windup = 0.05,
		damage = 21,
		elementStacks = 2, -- 0.9.44.2: a 2x2 line is crossed in half as many tiles, so each fills Chilled twice as fast
		knockback = 0,
		lift = 0,
		push = "None",
		sound = "IcicleCrack",
		shot = "Striker",
		contact = true,
		line = true,
		upgrades = {
			{ cost = 100, damage = 30 },
			{ cost = 150, cooldown = 1.6 },
			{ cost = 240, damage = 42 },
		},
	},
	-- Brambles lash out across a wide patch and Root everyone in it; large ones only Stagger.
	BrambleBed = {
		displayName = "Bramble Bed",
		setup = true,
		order = 10.2,
		starter = false,
		price = 260,
		family = "Rune",
		surfaces = { "Floor" },
		kind = "Trap",
		element = "Physical",
		cost = 170,
		size = 2,
		height = 0.3,
		reach = 5,
		color = Color3.fromRGB(90, 130, 60),
		cooldown = 7,
		windup = 0.25,
		damage = 5,
		knockback = 0,
		lift = 0,
		push = "None",
		status = "Rooted",
		largeStatuses = { "Staggered" },
		sound = "BrambleSnag",
		shot = "Flare",
		upgrades = {
			{ cost = 120, damage = 8 },
			{ cost = 180, reach = 6, cooldown = 6 },
			{ cost = 270, damage = 12, cooldown = 5 },
		},
	},
	-- Drags everyone in reach toward its middle, where splash and other floor traps wait: the pull weakens with
	-- distance (`pullFalloff` of it lost at the edge of reach). Little damage, no slow.
	LodestoneRune = {
		displayName = "Lodestone Rune",
		setup = true,
		order = 10.3,
		starter = false,
		price = 240,
		family = "Rune",
		surfaces = { "Floor" },
		kind = "Trap",
		element = "Magic",
		cost = 150,
		size = 2,
		height = 0.4,
		reach = 8,
		color = Color3.fromRGB(140, 90, 215),
		cooldown = 3.5,
		windup = 0.25,
		damage = 4,
		knockback = 85,
		pullFalloff = 0.45,
		crunch = 0.75,
		lift = 0,
		push = "Inward",
		sound = "LodestoneHum",
		shot = "Flare",
		upgrades = {
			{ cost = 105, damage = 7 },
			{ cost = 160, reach = 10, knockback = 95 },
			{ cost = 240, damage = 10, cooldown = 2.8, knockback = 105 },
		},
	},
	-- Sends out gnomes for its Contract (SummonService).
	GnomeHut = {
		displayName = "Gnome Hut",
		order = 17.9,
		starter = false,
		price = 260,
		family = "Summoning",
		surfaces = { "Floor" },
		kind = "Summon",
		element = "Physical",
		cost = 250, -- 180 until 0.5.49.0 (user: strongest trap vs armor, so it costs more)
		size = 2,
		height = 6.5,
		reach = 18, -- 14 until 0.5.55.1 (user: a bigger zone)
		color = Color3.fromRGB(190, 75, 60),
		cooldown = 16,
		windup = 0,
		damage = 8, -- 10 until the M9 balance pass (with the gnome cap 16 -> 8)
		knockback = 0,
		lift = 0,
		push = "None",
		sound = "GnomeHorn",
		shot = "Pulse",
		contracts = true,
		gnomeHp = 80,
		gnomeLife = 18,
		upgrades = {
			{ cost = 175, damage = 10, gnomeHp = 105 },
			{ cost = 250, reach = 22, gnomeLife = 22 },
			{ cost = 375, damage = 14, gnomeHp = 140 },
		},
	},
	-- Enemies stop to hit it and archers aim at it until it breaks.
	DecoyDummy = {
		displayName = "Decoy Dummy",
		order = 17.95,
		starter = false,
		price = 160,
		family = "Summoning",
		surfaces = { "Floor" },
		kind = "Summon",
		element = "Physical",
		cost = 80,
		size = 2,
		height = 6.5,
		reach = 5,
		color = Color3.fromRGB(205, 170, 105),
		cooldown = 0,
		windup = 0,
		damage = 0,
		knockback = 0,
		lift = 0,
		push = "None",
		sound = "DecoyTaunt",
		shot = "Pulse",
		decoy = true,
		smashable = true,
		hp = 150,
		upgrades = {
			{ cost = 60, hp = 220 },
			{ cost = 90, hp = 320 },
			{ cost = 140, hp = 460 },
		},
	},
	-- Curses whoever is in reach: little damage, the three jinxes in turn. A Hex thread fixes it to one.
	JinxSigil = {
		displayName = "Jinx Sigil",
		setup = true,
		order = 10.4,
		starter = false,
		price = 220,
		family = "Rune",
		surfaces = { "Floor", "Wall", "Ceiling" },
		kind = "Trap",
		element = "Magic",
		cost = 140,
		size = 2,
		height = 0.3,
		reach = 5,
		color = Color3.fromRGB(235, 80, 170),
		cooldown = 5,
		windup = 0.25,
		damage = 6,
		knockback = 0,
		lift = 0,
		push = "None",
		statusCycle = { "Weakened", "Exposed", "Hushed" },
		sound = "JinxChime",
		shot = "Flare",
		upgrades = {
			{ cost = 100, damage = 9 },
			{ cost = 150, reach = 6, cooldown = 4.2 },
			{ cost = 230, damage = 13, cooldown = 3.5 },
		},
	},
	-- Blows freezing air down on the area under it: Chilled, stacking into Frozen.
	FrostGargoyle = {
		displayName = "Frost Gargoyle",
		setup = true,
		order = 11,
		starter = false,
		price = 220,
		family = "Elemental",
		surfaces = { "Ceiling" },
		kind = "Trap",
		element = "Ice",
		cost = 160,
		size = 2,
		height = 1.5,
		reach = 5,
		color = Color3.fromRGB(150, 210, 240),
		cooldown = 2.5,
		windup = 0.3,
		damage = 5,
		knockback = 0,
		lift = 0,
		push = "None",
		sound = "FrostWhoosh",
		shot = "Spray",
		upgrades = {
			{ cost = 110, damage = 8 },
			{ cost = 160, reach = 6, cooldown = 2.1 },
			{ cost = 240, damage = 12, cooldown = 1.8 },
		},
	},
	-- Spouts a gout of fire straight out of its wall: Burning.
	DragonHead = {
		displayName = "Dragon Head",
		order = 12,
		starter = false,
		price = 160,
		family = "Elemental",
		surfaces = { "Wall" },
		kind = "Trap",
		element = "Fire",
		cost = 140,
		size = 2,
		height = 1.2,
		reach = 9,
		color = Color3.fromRGB(200, 80, 40),
		cooldown = 2.5,
		windup = 0.2,
		damage = 12,
		knockback = 0,
		lift = 0,
		push = "None",
		sound = "FlameWhoosh",
		shot = "Spray",
		upgrades = {
			{ cost = 100, damage = 17 },
			{ cost = 150, reach = 11, cooldown = 2.1 },
			{ cost = 225, damage = 24, cooldown = 1.8 },
		},
	},
	-- Sprays rusty mist out of its wall or down from the ceiling: Rusted (armor and Physical/Heavy hits hurt more).
	RustGargoyle = {
		displayName = "Rust Gargoyle",
		setup = true,
		order = 13,
		starter = true,
		price = 140,
		family = "Elemental",
		surfaces = { "Wall", "Ceiling" },
		kind = "Trap",
		element = "Rust",
		cost = 110,
		size = 2,
		height = 1.5,
		reach = 6,
		color = Color3.fromRGB(150, 100, 70),
		cooldown = 3,
		windup = 0.25,
		damage = 4,
		knockback = 0,
		lift = 0,
		push = "None",
		sound = "RustHiss",
		shot = "Spray",
		upgrades = {
			{ cost = 80, damage = 6 },
			{ cost = 120, reach = 8, cooldown = 2.5 },
			{ cost = 180, damage = 9, cooldown = 2 },
		},
	},
	-- Shoots a claw out of its wall as far as the enemy it grabs (the biggest in reach) and drags it back to the
	-- wall's foot (across a pit, into it), Slowed; small ones take a third of the damage. Ogres and bigger are held
	-- still (`grip`), Staggered, then nudged toward the wall and let go (DefenseStats.grip). Flyers are left alone.
	IronClaw = {
		displayName = "Iron Claw",
		order = 14,
		starter = false,
		price = 230,
		family = "Kinetic",
		surfaces = { "Wall" },
		kind = "Trap",
		element = "Physical",
		cost = 170,
		size = 2,
		height = 1.5,
		-- Well past the widest pit (12 studs): from the wall behind one it grabs enemies across it and beyond.
		reach = 28,
		color = Color3.fromRGB(120, 130, 150),
		cooldown = 4,
		windup = 0.2,
		damage = 45,
		knockback = 0,
		lift = 0,
		push = "None",
		status = "Slowed",
		largeStatuses = { "Slowed", "Staggered" },
		smallDamage = 0.35,
		targets = 1,
		prefersLarge = true,
		grip = 1.2,
		nudge = 3,
		skipsFlyers = true,
		sound = "ClawClamp",
		shot = "Claw",
		upgrades = {
			{ cost = 120, damage = 65 },
			{ cost = 170, reach = 32, cooldown = 3.5 },
			{ cost = 260, damage = 90, cooldown = 3 },
		},
	},
	-- Looses a volley of arrows at the first few enemies in range: weak hits, but many of them.
	ArrowTower = {
		displayName = "Arrow Tower",
		order = 15,
		starter = true,
		price = 150,
		family = "Sentry",
		surfaces = { "Floor", "Wall" },
		kind = "Tower",
		element = "Physical",
		cost = 130,
		size = 1, -- 2x2 0.9.40.0-0.10.14.0 (user 2026-11-17: 1x1 again)
		height = 2,
		reach = 16,
		color = Color3.fromRGB(255, 140, 60),
		cooldown = 1.4,
		windup = 0.15,
		damage = 7,
		knockback = 0,
		lift = 0,
		push = "None",
		volley = 4,
		sound = "DartPop",
		shot = "Arrow",
		upgrades = {
			{ cost = 85, damage = 9 },
			{ cost = 130, volley = 5, cooldown = 1.15 },
			{ cost = 200, damage = 13, reach = 19 },
		},
	},
	-- Slow, long-range bolts at the strongest enemy that punch straight through armor and shove it back.
	Ballista = {
		displayName = "Ballista",
		order = 16,
		starter = false,
		price = 260,
		family = "Sentry",
		surfaces = { "Floor", "Wall" },
		kind = "Tower",
		element = "Physical",
		cost = 260,
		size = 2,
		height = 2,
		reach = 26,
		color = Color3.fromRGB(190, 150, 100),
		cooldown = 3.5,
		windup = 0.25,
		damage = 55,
		knockback = 10,
		lift = 4,
		push = "Radial",
		target = "Strongest",
		piercesArmor = true,
		sound = "CorkThunk",
		shot = "Arrow",
		upgrades = {
			{ cost = 150, damage = 75 },
			{ cost = 210, reach = 30, cooldown = 3 },
			{ cost = 320, damage = 100 },
		},
	},
	-- A steady beam at the strongest enemy in range: strong on big enemies, weak on small ones.
	SunPrism = {
		displayName = "Sun Prism",
		order = 16.1,
		starter = false,
		price = 270,
		family = "Sentry",
		surfaces = { "Floor", "Wall" },
		kind = "Tower",
		element = "Magic",
		cost = 240,
		size = 1, -- 2x2 0.9.40.0-0.10.14.0 (user 2026-11-17: 1x1 again)
		height = 2.5,
		reach = 20,
		color = Color3.fromRGB(255, 205, 90),
		cooldown = 0.5,
		windup = 0,
		damage = 11,
		knockback = 0,
		lift = 0,
		push = "None",
		target = "Strongest",
		smallDamage = 0.4,
		sound = "PrismHum",
		shot = "Beam",
		upgrades = {
			{ cost = 145, damage = 15 },
			{ cost = 200, reach = 23, cooldown = 0.42 },
			{ cost = 300, damage = 21 },
		},
	},
	-- An iron barrel on a wooden ball pivot swings to aim and fires a heavy boulder straight through every enemy in
	-- its way, knocking each along; it bounces off walls and Barricades and comes back in heavy, shrinking hops.
	BoulderCannon = {
		displayName = "Boulder Cannon",
		order = 16.2,
		starter = false,
		price = 280,
		family = "Ricochet",
		surfaces = { "Wall" },
		kind = "Tower",
		element = "Heavy",
		cost = 240,
		size = 2,
		height = 2,
		reach = 20,
		color = Color3.fromRGB(150, 140, 125),
		cooldown = 3,
		windup = 0.3,
		damage = 30,
		knockback = 8,
		lift = 5,
		push = "Radial",
		bounces = 2,
		bounceFalloff = 0.75,
		ballSpeed = 30,
		ballHop = 3,
		hopLength = 7,
		sound = "CannonBoom",
		shot = "Ball",
		upgrades = {
			{ cost = 145, damage = 40 },
			{ cost = 200, bounces = 3, cooldown = 2.6 },
			{ cost = 300, damage = 55, reach = 24 },
		},
	},
	-- Fires quick magic orbs out of its wall at the nearest enemy (led like the Boulder Cannon's), through enemies and
	-- back and forth across the gap, bouncing more often than a boulder but hitting softly.
	WispOrb = {
		displayName = "Wisp Orb",
		order = 16.3,
		starter = false,
		price = 220,
		family = "Ricochet",
		surfaces = { "Wall" },
		kind = "Tower",
		element = "Magic",
		cost = 170,
		size = 2,
		height = 2,
		reach = 18,
		color = Color3.fromRGB(150, 220, 255),
		cooldown = 1.6,
		windup = 0.15,
		damage = 9,
		knockback = 0,
		lift = 0,
		push = "None",
		bounces = 4,
		bounceFalloff = 0.9,
		ballSpeed = 45,
		target = "Closest",
		sound = "WispZip",
		shot = "Ball",
		upgrades = {
			{ cost = 105, damage = 12 },
			{ cost = 150, bounces = 5, cooldown = 1.35 },
			{ cost = 230, damage = 16, reach = 21 },
		},
	},
	-- A heavy ball on a rope that swings across the area under it along its arrow, bowling enemies over.
	SwingingLog = {
		displayName = "Swinging Log",
		order = 17,
		starter = false,
		price = 240,
		family = "Mechanical",
		surfaces = { "Ceiling" },
		kind = "Trap",
		element = "Heavy",
		cost = 190,
		size = 2,
		height = 1,
		reach = 5,
		color = Color3.fromRGB(95, 95, 110),
		cooldown = 4.5,
		windup = 0.4,
		damage = 40,
		knockback = 55,
		lift = 18,
		push = "Facing",
		turns = true,
		sound = "WreckingSwoosh",
		shot = "Swing",
		upgrades = {
			{ cost = 120, damage = 55 },
			{ cost = 170, knockback = 65, cooldown = 4 },
			{ cost = 260, damage = 75, reach = 6 },
		},
	},
	-- A thorny wheel spinning out of a wall: each enemy against it is torn at on its own, for as long as it stays.
	-- Its thorns catch a cell past the wheel on each side, so quick enemies stay in reach.
	Thornwheel = {
		displayName = "Thornwheel",
		order = 17.1,
		starter = false,
		price = 200,
		family = "Mechanical",
		surfaces = { "Wall" },
		kind = "Trap",
		element = "Physical",
		cost = 130,
		size = 2,
		height = 1.5,
		reach = 7,
		color = Color3.fromRGB(120, 90, 60),
		cooldown = 0.7,
		windup = 0.05,
		damage = 8,
		knockback = 0,
		lift = 0,
		push = "None",
		sound = "ThornwheelRasp",
		shot = "Wheel",
		contact = true,
		zonePad = 1,
		upgrades = {
			{ cost = 90, damage = 11 },
			{ cost = 140, cooldown = 0.55 },
			{ cost = 210, damage = 15 },
		},
	},
	-- Throws a blade straight out of a wall the instant an enemy enters its line: it cuts everyone in that long line
	-- going out and again coming back.
	-- No knockback, so the way back can land.
	ChakramLauncher = {
		displayName = "Chakram Launcher",
		order = 17.2,
		starter = false,
		price = 230,
		family = "Mechanical",
		surfaces = { "Wall" },
		kind = "Trap",
		element = "Physical",
		cost = 140, -- 210 in 0.9.44.2-0.9.53 (x1.5 for its 8-stud line); the M9 balance pass found it the weakest damage trap per coin
		size = 2,
		height = 1.5,
		reach = 12,
		color = Color3.fromRGB(190, 195, 210),
		cooldown = 3.5,
		windup = 0.15,
		quick = true,
		damage = 16,
		knockback = 0,
		lift = 0,
		push = "None",
		sound = "ChakramWhirr",
		shot = "Chakram",
		returns = true,
		upgrades = {
			{ cost = 100, damage = 22 },
			{ cost = 150, cooldown = 3, reach = 15 },
			{ cost = 230, damage = 30 },
		},
	},
	-- Support: auras (AuraService). Heals players standing near it; the best Flower in reach counts, no revive.
	HealingFlower = {
		displayName = "Healing Flower",
		order = 17.5,
		starter = false,
		price = 180,
		family = "Support",
		surfaces = { "Floor" },
		kind = "Aura",
		element = "Physical",
		cost = 110,
		size = 1,
		height = 3,
		reach = 10,
		color = Color3.fromRGB(240, 130, 190),
		cooldown = 2,
		windup = 0,
		damage = 0,
		knockback = 0,
		lift = 0,
		push = "None",
		sound = "FlowerChime",
		shot = "Pulse",
		heal = 3,
		upgrades = {
			{ cost = 80, heal = 4 },
			{ cost = 120, reach = 13 },
			{ cost = 180, heal = 6 },
		},
	},
	-- Players near it move faster and take less damage; the best Banner in reach counts.
	WarBanner = {
		displayName = "War Banner",
		order = 17.6,
		starter = false,
		price = 200,
		family = "Support",
		surfaces = { "Floor" },
		kind = "Aura",
		element = "Physical",
		cost = 130,
		size = 1,
		height = 5,
		reach = 11,
		color = Color3.fromRGB(200, 60, 60),
		cooldown = 3,
		windup = 0,
		damage = 0,
		knockback = 0,
		lift = 0,
		push = "None",
		sound = "BannerFlap",
		shot = "Pulse",
		speedBuff = 1.2,
		resistBuff = 0.15,
		showsArea = "Players",
		upgrades = {
			{ cost = 90, speedBuff = 1.25, reach = 12.5 },
			{ cost = 130, resistBuff = 0.2, reach = 14 },
			{ cost = 190, speedBuff = 1.3, resistBuff = 0.25, reach = 16 },
		},
	},
	-- Tags the first enemies to pass it each wave: killing one pays extra coins (elites more, Config.SUPPORT).
	BountyBoard = {
		displayName = "Bounty Board",
		order = 17.7,
		starter = false,
		price = 220,
		family = "Support",
		surfaces = { "Floor" },
		kind = "Aura",
		element = "Physical",
		cost = 150,
		size = 1,
		height = 4,
		reach = 14,
		color = Color3.fromRGB(150, 105, 60),
		cooldown = 0.5,
		windup = 0,
		damage = 0,
		knockback = 0,
		lift = 0,
		push = "None",
		sound = "BountyTag",
		shot = "Pulse",
		bounties = 3,
		bountyCoins = 8,
		upgrades = {
			{ cost = 100, bounties = 4 },
			{ cost = 150, bountyCoins = 12 },
			{ cost = 220, bounties = 5, bountyCoins = 15 },
		},
	},
	-- Shortens the cooldown of traps and towers near it. Reaches ceiling traps (`headroom`); more Crystals add less.
	ManaCrystal = {
		displayName = "Mana Crystal",
		order = 17.8,
		starter = false,
		price = 240,
		family = "Support",
		surfaces = { "Floor" },
		kind = "Aura",
		element = "Physical",
		cost = 140,
		size = 1,
		height = 3.5,
		reach = 12, -- 10 until 0.9.44.2: 2x2 traps put about a quarter as many in reach
		color = Color3.fromRGB(90, 150, 255),
		cooldown = 3,
		windup = 0,
		damage = 0,
		knockback = 0,
		lift = 0,
		push = "None",
		sound = "CrystalHum",
		shot = "Pulse",
		headroom = 12,
		cooldownCut = 0.1,
		showsArea = "Defenses",
		upgrades = {
			{ cost = 100, cooldownCut = 0.13 },
			{ cost = 150, reach = 16 },
			{ cost = 220, cooldownCut = 0.17 },
		},
	},
	-- A wall meant to be attacked: it may close a path, and enemies smash through it when every way around is
	-- more than HEDGE_ROUTE_COST cells longer. Every second it pricks each enemy touching it (Slowed): its zone
	-- reaches 2 studs past its sides, as enemies attacking it stop up to about 1.5 studs short (WALL_LOOKAHEAD).
	ThornHedge = {
		displayName = "Thorn Hedge",
		order = 18,
		starter = false,
		price = 100,
		family = "Barricade",
		surfaces = { "Floor" },
		kind = "Block",
		element = "Physical",
		cost = 40, -- 80 while it was 2x2 (0.9.40.0-0.10.14.0); 1x1 again (user 2026-11-17)
		size = 1,
		height = 4,
		reach = 4, -- 2 studs past its body
		color = Color3.fromRGB(60, 120, 50),
		cooldown = 1,
		windup = 0,
		damage = 3,
		knockback = 0,
		lift = 0,
		push = "None",
		status = "Slowed",
		sound = "HedgePrick",
		placeSound = "BarricadePlace",
		shot = "Striker",
		blocks = true,
		smashable = true,
		hp = 250,
		line = true,
		upgrades = {
			{ cost = 40, hp = 400 },
			{ cost = 60, damage = 5 },
			{ cost = 90, hp = 600, damage = 7 },
		},
	},
} :: { [Types.DefenseId]: Types.DefenseStats }

-- Trap zones (DefenseRules.zone): a floor trap's zone reaches this far up, so enemies flying over don't set it
-- off. A tower's range reaches this far above it.
Config.TRAP_FLOOR_ZONE_HEIGHT = 2
Config.TOWER_ZONE_HEADROOM = 8
-- The families that may stand on a Stone Wall's roof (user 2026-11-15: towers; Support too), whatever their
-- surfaces: a wall-mounted Ricochet tower stands up on it, its barrel swinging down at targets.
Config.WALL_TOP_FAMILIES = table.freeze({ "Sentry", "Ricochet", "Support" } :: { Types.DefenseFamily })
-- Support auras (AuraService): each further Mana Crystal over a defense counts this much of the one before; a Bounty
-- on an elite pays `bountyElite` times its coins; at most `bountyWaveCap` enemies carry a Bounty per wave, team-wide.
-- A Healing Flower also mends damaged defenses in reach at `flowerDefenses` times its `heal` (HP a second; 0.9.44.2
-- Balance pass, user 2026-11-16: players regen on their own, so it often had little to heal).
Config.SUPPORT = table.freeze({ crystalFalloff = 0.5, bountyElite = 3, bountyWaveCap = 12, flowerDefenses = 1.5 })
-- Summons: `tick` seconds per step, `playerCap` gnomes out per player (from their own Huts; 8 for the team until
-- 0.8.17.2, when a few Huts could keep the rest from ever sending theirs; 16 a player until the M9 balance pass), `contractWait` seconds to pick before
-- `defaultContract`, gnome `speed` and `gnomeRadius`, `spawnGap` studs from the Hut's side, `jinxedAfter` how much
-- further a Jinxer looks for an enemy without its status. A boss stands for a Lure `bossHold` seconds, then ignores
-- Lures for `bossGap`. Every blow on a gnome loses `block` damage (at least `blockFloor` gets through), so the
-- small, quick hitters (Goblins) barely scratch them while Ogres still crush them (user 2026-11-09).
Config.SUMMON = table.freeze({
	tick = 0.25,
	playerCap = 8,
	contractWait = 12,
	defaultContract = "Brawlers" :: Types.ContractId,
	contractIds = table.freeze({ "Brawlers", "Slingshot", "Jinxer" }) :: { string },
	speed = 13,
	gnomeRadius = 1,
	spawnGap = 2,
	jinxedAfter = 1000,
	block = 3,
	blockFloor = 1,
	bossHold = 2.5,
	bossGap = 10,
})
local CONTRACTS: { [string]: Types.ContractStats } = {
	Brawlers = {
		displayName = "Brawlers",
		color = Color3.fromRGB(190, 70, 60),
		line = "2 melee gnomes, hold and bonk enemies back",
		count = 2,
		hp = 1,
		damage = 1,
		interval = 1,
		reach = 3,
		walks = true,
		stops = true,
		bonk = { every = 3, speed = 26, lift = 16, most = 3 },
	},
	Slingshot = {
		displayName = "Slingshot",
		color = Color3.fromRGB(70, 140, 80),
		line = "1 fragile gnome, steady shots",
		count = 1,
		hp = 0.6,
		damage = 2,
		interval = 1.1,
		walks = false,
		stops = false,
	},
	Jinxer = {
		displayName = "Jinxer",
		color = Color3.fromRGB(120, 70, 190),
		line = "1 caster, curses enemies",
		count = 1,
		hp = 0.7,
		damage = 0.3,
		interval = 4,
		walks = false,
		stops = false,
		statuses = { "Exposed", "Hushed" },
	},
}
Config.CONTRACTS = table.freeze(CONTRACTS)
-- Studs past its target a piercing tower shot (Piercing) goes on, hitting enemies on that line.
Config.PIERCE_REACH = 10
-- Ricochet towers' balls (DefenseRules.ricochetLegs): `speed` = studs per second unless the form sets `ballSpeed`,
-- `reach` = the longest leg before it fades, `ballSize` = its width per footprint cell; a hopping ball (`ballHop`)
-- follows the floor, each bounce `hopDecay` of the height it fell until one would be under `hopMin` studs, then it
-- rolls (DefenseRules.ballTracks). Split Shot's fragments fan `splitSpread` degrees, fly `splitReach` studs and do
-- `splitDamage` of the last leg, `magnetRadius` = studs round a wall bounce Magnet Core pulls from.
Config.RICOCHET = table.freeze({
	speed = 36,
	reach = 160,
	ballSize = 0.8,
	hopDecay = 0.55,
	hopMin = 0.3,
	splitSpread = 60,
	splitReach = 20,
	splitDamage = 0.5,
	magnetRadius = 8,
})
-- An enemy that attacks defenses (Ogres, Jamming carriers) Dazes the one it hits, switching it off for this many
-- seconds (a new hit restarts it); `smashable` ones (the Thorn Hedge) take the attack's damage instead.
Config.DEFENSE_DAZE_TIME = 4
-- Durability: every defense without its own `hp` has DEFENSE_HP, DEFENSE_HP_TIER more of it per upgrade tier.
-- At 0 it is Broken (off, no route block) until repaired. When a build phase starts, every standing one below
-- DEFENSE_RESTORE of its max HP is raised to it.
Config.DEFENSE_HP = 100
Config.DEFENSE_HP_TIER = 0.5
Config.DEFENSE_RESTORE = 0.5
-- Repair (DefenseRules.repairCost/repairTime): costs the missing HP share times the coins spent on it times
-- REPAIR_RATE, and a full repair (from Broken) takes REPAIR_TIME seconds. Selling refunds SELL_REFUND of the coins
-- spent minus that repair cost, never below SELL_MIN_REFUND of them.
Config.REPAIR_RATE = 0.5
Config.REPAIR_TIME = 10
Config.SELL_MIN_REFUND = 0.1
-- Route cost (FlowField, in plain cells walked) of going through one cell of a standing breakable wall (Thorn
-- Hedge) instead of around it: a detour costing more than this goes through, and the enemies on it smash their
-- way past. With no way around, routes always go through.
Config.HEDGE_ROUTE_COST = 30
-- Most copies one drag places (RequestPlaceLine).
Config.LINE_MAX = 12
-- A Canopy's roof slab, in studs (Config.DEFENSES.Canopy): its underside is the ceiling grid.
Config.CANOPY_ROOF = 1
-- A walking enemy stops at a wall on its lane when one is this many studs past where it will be at its next check.
Config.WALL_LOOKAHEAD = 0.5
-- Seconds between a defense's checks for enemies in its zone.
Config.DEFENSE_TICK = 0.1
-- Seconds from a Storm Cloud's shower landing to its lightning bolt (DefenseStats.boltEvery).
Config.BOLT_DELAY = 0.3
-- Seconds between the server's checks for players and defenses in reach of walking enemies.
Config.ENEMY_ATTACK_TICK = 0.1
-- Clients pose enemies within ENEMY_NEAR_ANIM_DISTANCE studs of the camera every frame, those up to
-- ENEMY_FAR_ANIM_DISTANCE every ENEMY_MID_ANIM_INTERVAL seconds, further ones every ENEMY_FAR_ANIM_INTERVAL, and
-- don't pose off-screen ones. In low detail the distances are halved.
Config.ENEMY_NEAR_ANIM_DISTANCE = 50
Config.ENEMY_FAR_ANIM_DISTANCE = 120
Config.ENEMY_MID_ANIM_INTERVAL = 1 / 30
Config.ENEMY_FAR_ANIM_INTERVAL = 0.1
-- Low detail (client Detail module): on at this graphics quality (1-10) or lower, or on Automatic once the frame
-- rate stays under LOW_DETAIL_FPS for LOW_DETAIL_AFTER seconds. Low detail shows at most LOW_DETAIL_NUMBERS
-- pop-up numbers at once (DETAIL_NUMBERS otherwise) and LOW_DETAIL_BURST of each burst's particles.
Config.LOW_DETAIL_QUALITY = 3
Config.LOW_DETAIL_FPS = 40
Config.LOW_DETAIL_AFTER = 3
Config.DETAIL_NUMBERS = 40
Config.LOW_DETAIL_NUMBERS = 12
Config.LOW_DETAIL_BURST = 0.5
-- Low detail keeps at most this many debris chunks (Scatter) in the air; an enemy defeated past it poofs instead of
-- popping (performance pass, user 2026-11-18; a pop is about 6 chunks).
Config.LOW_DETAIL_CHUNKS = 30
-- Cheap motion in low detail (LowMotion, user 2026-11-18: every visible moving part moves a little, slowly): cogs,
-- trap idle life, map and lobby spinners on screen within LOW_MOTION_RANGE studs of the camera (or a spinner's own
-- reach), each moved at most LOW_MOTION_RATE times a second, all of them together at most LOW_MOTION_STEPS times a
-- second (spread over frames; with many in view each moves less often); scenery (clouds, leaves, wisps) moved
-- LOW_MOTION_RATE times a second; wave-clear reactions on the first LOW_MOTION_REACTIONS in range. A cog clicks a
-- tooth every LOW_MOTION_CLICK seconds. Nothing moves while the smoothed frame rate is under LOW_MOTION_FPS.
Config.LOW_MOTION_RANGE = 150
Config.LOW_MOTION_RATE = 10
Config.LOW_MOTION_STEPS = 240
Config.LOW_MOTION_REACTIONS = 12
Config.LOW_MOTION_CLICK = 1.5
Config.LOW_MOTION_FPS = 25

-- Studs an enemy's lane may sit to either side of its route, so crowds spread across the path. Bigger enemies
-- get less, so their bodies stay within ENEMY_LANE_HALF_WIDTH of the route (maps keep that much clear).
Config.ENEMY_LANE_OFFSET = 4
Config.ENEMY_LANE_HALF_WIDTH = 6

-- Enemy pathfinding (FlowField). A walk-grid cell closer than ROUTE_CLEARANCE cells to anything solid costs
-- ROUTE_WALL_COST more per missing cell, so routes keep to the middle of corridors. Each spawn gets
-- ROUTES_PER_SPAWN routes, taken in turn; each next one pays ROUTE_ALT_COST more on the cells of those before it.
Config.ROUTE_CLEARANCE = 3
Config.ROUTE_WALL_COST = 2
Config.ROUTE_ALT_COST = 1.5
Config.ROUTES_PER_SPAWN = 2

-- Route ghosts (client, build phase): see-through enemies of random kinds walking each route from its spawn to
-- the Core, one every ROUTE_GHOST_SPACING studs, at ROUTE_GHOST_SPEED, fading in and out over ROUTE_GHOST_FADE
-- studs at the ends.
Config.ROUTE_GHOST_SPEED = 12
Config.ROUTE_GHOST_SPACING = 40
Config.ROUTE_GHOST_FADE = 4
Config.ROUTE_GHOST_TRANSPARENCY = 0.65
Config.ROUTE_GHOST_COLOR = Color3.fromRGB(190, 225, 255)
-- Flyers' air lanes show as ghosts in this colour, one every ROUTE_GHOST_AIR_SPACING studs.
Config.ROUTE_GHOST_AIR_COLOR = Color3.fromRGB(255, 225, 150)
Config.ROUTE_GHOST_AIR_SPACING = 60
-- Flying enemies (DESIGN: Flying; EnemyService, EnemyRules.lift). Airborne, a flyer's body floats `height` studs
-- over its air lane (the walk grid's routes with nothing blocking: over Barricades, hedges and gates). A direct
-- hit or a knock grounds it: it drops, walks the ground routes like any enemy and flies again once it has walked
-- `grounded` seconds unhurt, rising over `rise` seconds onto the nearest air lane. Waves (SurvivalWaves) add
-- flyers after the wave they come in (WAVE_TYPES, WAVE_BUILD `intro`): `shareFrom` of the wave's other enemies,
-- growing to `shareTo` by the run's last wave, at least `least`, spread over the wave from `delay` seconds.
-- Airborne, a flyer climbs over each Stone Wall (EnemyRules.overflyAt): its feet `overClear` studs over the roof,
-- starting `overRamp` studs before the wall.
Config.FLYING = table.freeze({
	height = 6,
	overClear = 1.5,
	overRamp = 6,
	rise = 0.8,
	grounded = 4,
	shareFrom = 0.06,
	shareTo = 0.15,
	least = 2,
	delay = 4,
})

-- Players.
Config.PLAYER_MAX_HP = 100
-- After PLAYER_REGEN_DELAY seconds without taking damage, players heal PLAYER_REGEN share of max HP per second,
-- times their Regen buff (products speed it up).
Config.PLAYER_REGEN_DELAY = 5
Config.PLAYER_REGEN = 0.04
-- The melee shield (playtest 2026-11-12, WeaponRules.shieldStep): while a melee weapon is in hand, `max` shield HP
-- over the player's HP soaks damage first; after `delay` seconds unhurt (or since a melee weapon came out) it refills
-- from empty in `refill` seconds. Spawning and each wave's heal fill it.
Config.MELEE_SHIELD = table.freeze({ max = 40, delay = 3, refill = 1.5 })
-- Above the fastest enemy's speed, so melee players can catch Goblins.
Config.PLAYER_WALK_SPEED = 20
-- Player buffs (ModifierRules): a Resistance buff takes off at most this share of incoming damage.
Config.BUFF_MAX_RESISTANCE = 0.8
-- A character's body around its root part, for solid defenses (Barricades) that can't be placed on a player:
-- PLAYER_BODY_RADIUS studs to the sides, PLAYER_BODY_BELOW down to the feet and PLAYER_BODY_ABOVE up to the head.
Config.PLAYER_BODY_RADIUS = 1
Config.PLAYER_BODY_BELOW = 3
Config.PLAYER_BODY_ABOVE = 2
-- The server-trusted position (MoveRules) follows a player's root part at up to MOVE_SPEED_SLACK times their
-- walk speed sideways, plus a catch-up budget of up to MOVE_BURST_TIME seconds of walk speed saved from slower
-- movement (packet bursts after lag), and MOVE_RISE_SPEED studs/s upward (a jump starts near 53).
Config.MOVE_SPEED_SLACK = 1.1
Config.MOVE_BURST_TIME = 1
Config.MOVE_RISE_SPEED = 60
-- Solid walls stop it MOVE_WALL_GAP studs short, unless they are low enough to jump: MOVE_HOP_HEIGHT studs
-- over the root part (a jump peaks near 7). It rises no higher than MOVE_FLOOR_DISTANCE + MOVE_HOP_HEIGHT over
-- the last floor it stood on.
Config.MOVE_WALL_GAP = 1
Config.MOVE_HOP_HEIGHT = 8
-- With no floor within MOVE_FLOOR_DISTANCE studs below it (the root part stands about 3 up) for MOVE_AIR_TIME
-- seconds (a jump lasts about 0.55), it stops rising and sinks at MOVE_FALL_SPEED studs/s.
Config.MOVE_FLOOR_DISTANCE = 4.5
Config.MOVE_AIR_TIME = 1.5
Config.MOVE_FALL_SPEED = 40
-- A root part that stays over MOVE_SNAP_DISTANCE studs from it for MOVE_SNAP_TIME seconds is snapped back to it.
Config.MOVE_SNAP_DISTANCE = 8
Config.MOVE_SNAP_TIME = 0.75
-- Instead of snapping, the shadow rejoins a root part standing on a floor right above it, up to this many studs: the
-- shadow can't pass through a floor, so a launch or lag can leave it on the storey below (snapping would drop the
-- player under the floor).
Config.MOVE_REJOIN_RISE = 40
-- How far off to the side that may be, for a shadow at least a storey (MOVE_FLOOR_DISTANCE) below; on one floor it's
-- MOVE_SNAP_DISTANCE, so speed cheats still snap.
Config.MOVE_REJOIN_SIDE = 40
-- How far round its middle the shadow looks for a floor: a body stands on a ledge with its root past the edge.
Config.MOVE_FOOT_RADIUS = 2
-- A snap back puts the root at least this high over the floor (its standing height), so legs stay out of thin floors.
Config.MOVE_STAND_HEIGHT = 3
-- Seconds from a player going down to their respawn.
Config.PLAYER_RESPAWN_TIME = 5
-- Studs under the arena's lowest floor a falling player goes down (PlayerService: off a flying island's edge).
Config.PLAYER_FALL_DEPTH = 30

-- Weapon frameworks (DESIGN: Weapons): the systems their forms share. More arrive with their forms.
Config.WEAPON_FRAMEWORKS = {
	Blade = { displayName = "Blade", hit = "Arc", model = "Sword", motion = "Slash" },
	Polearm = { displayName = "Polearm", hit = "Arc", model = "Spear", motion = "Thrust" },
	Blunt = { displayName = "Blunt", hit = "Arc", model = "Hammer", motion = "Overhead" },
	Bow = { displayName = "Bow", hit = "Arrow", model = "Bow", motion = "Draw" },
	Crossbow = { displayName = "Crossbow", hit = "Ray", model = "Crossbow", motion = "Shoot" },
	Wand = { displayName = "Wand", hit = "Missile", model = "Wand", motion = "Cast" },
	Thrown = { displayName = "Thrown", hit = "Thrown", model = "Boomerang", motion = "Throw" },
	Unarmed = { displayName = "Unarmed", hit = "Arc", model = "Fists", motion = "Punch" },
} :: { [Types.WeaponFramework]: Types.FrameworkStats }

-- Alchemist's Bombs (WeaponRules.bombPoint, bombAt): studs a resting bomb's middle sits above the floor, how far
-- above a spot its floor search starts, and how far down it looks with no target; the arc's height as a share of
-- the throw (capped, studs); seconds between fuse blinks, the blast's visual and the hand being empty.
-- Studs back along its flight a bursting missile explodes from when it hits a wall, so the wall doesn't shelter its own side.
Config.MISSILE_BURST_BACK = 0.5
Config.BOMB_REST = 0.75
Config.BOMB_FLOOR_GAP = 3
Config.BOMB_DROP = 60
Config.BOMB_PEAK = 0.3
Config.BOMB_PEAK_MAX = 14
Config.BOMB_BLINK = 0.07
Config.BOMB_BLAST_TIME = 0.3
Config.BOMB_REGROW = 0.35

-- Weapon forms (Types.WeaponStats, WeaponRules). `starter` and `price` as for defenses.
Config.WEAPONS = {
	-- A 3-shot burst; the last shot of each burst adds a stack of Rusted.
	RepeaterCrossbow = {
		displayName = "Repeater Crossbow",
		order = 1,
		starter = false,
		price = 200,
		framework = "Crossbow",
		element = "Physical",
		damage = 7,
		interval = 0.45,
		range = 120,
		arc = 0,
		knockback = 0,
		lift = 0,
		strikes = { { at = 0 }, { at = 0.08 }, { at = 0.16, status = "Rusted" } },
		color = Color3.fromRGB(255, 140, 40),
		recoil = 0.5,
		strikeSound = "BlasterShot",
		hitSound = "BoltHit",
	},
	-- One slow, heavy bolt through a line of enemies. Heavy breaks armor fast, and Rusted makes it hurt more.
	Arbalest = {
		displayName = "Arbalest",
		order = 1.3,
		starter = false,
		price = 250,
		framework = "Crossbow",
		element = "Heavy",
		damage = 120,
		interval = 2.2,
		range = 140,
		arc = 0,
		knockback = 0,
		lift = 0,
		strikes = { { at = 0 } },
		pierce = 2,
		crossbowKit = "Arbalest",
		tracerWidth = 0.5,
		color = Color3.fromRGB(170, 175, 195),
		recoil = 2,
		strikeSound = "ArbalestShot",
		hitSound = "ArbalestHit",
	},
	-- A hook on a line: Slows, and yanks enemies toward the player (over floor traps). Heavy ones come a shorter way
	-- (their `knockback`), and a pull on a large one adds `largePullReload` seconds to the next shot. One pulled into
	-- a wall or another enemy takes a slam (`pullSlam`).
	HookCrossbow = {
		displayName = "Hook Crossbow",
		order = 1.6,
		starter = false,
		price = 250,
		framework = "Crossbow",
		element = "Physical",
		damage = 18,
		interval = 1.3,
		range = 55,
		arc = 0,
		knockback = -40,
		lift = 8,
		strikes = { { at = 0, status = "Slowed" } },
		pullStop = 10,
		largePullReload = 1,
		pullSlam = 1,
		crossbowKit = "Hook",
		tracerWidth = 0.1,
		color = Color3.fromRGB(90, 190, 170),
		recoil = 0.8,
		strikeSound = "HookShot",
		hitSound = "HookHit",
	},
	-- Two quick blows, then a wound-up hard blow that Staggers.
	WarHammer = {
		displayName = "War Hammer",
		order = 2,
		starter = false,
		price = 200,
		framework = "Blunt",
		element = "Heavy",
		damage = 25,
		interval = 0.45,
		range = 8,
		arc = 120,
		knockback = 15,
		lift = 10,
		strikes = { { at = 0.15 } },
		chain = {
			{},
			{},
			{
				interval = 0.9,
				strikes = { { at = 0.4, status = "Staggered" } },
				damage = 55,
				knockback = 40,
				lift = 35,
			},
		},
		color = Color3.fromRGB(230, 70, 90),
		recoil = 1.5,
		strikeSound = "HammerSlam", -- no swing whoosh (playtest 2026-11-05)
		hitSound = "HammerHit",
	},
	-- One slow two-handed slam on the nearest enemy, Heavy so it breaks armor: the Elite killer.
	Maul = {
		displayName = "Maul",
		order = 2.3,
		starter = false,
		price = 250,
		framework = "Blunt",
		model = "Maul",
		motion = "Slam",
		element = "Heavy",
		damage = 150,
		interval = 1.8,
		range = 8,
		arc = 90,
		knockback = 10,
		lift = 6,
		single = true,
		strikes = { { at = 0.9, status = "Staggered" } },
		chain = { {}, {} }, -- each swing the other way
		color = Color3.fromRGB(150, 120, 200),
		recoil = 2.5,
		strikeSound = "MaulSlam",
		hitSound = "MaulHit",
	},
	-- Wide sweeps whose ball lands just after the arm has swung, throwing groups (into hazards); the third hits hardest.
	Flail = {
		displayName = "Flail",
		order = 2.6,
		starter = true,
		price = 250,
		framework = "Blunt",
		model = "Flail",
		motion = "Sweep",
		element = "Heavy",
		damage = 28,
		interval = 0.9,
		range = 9,
		arc = 200,
		knockback = 34,
		lift = 12,
		strikes = { { at = 0.55 } },
		strikeLag = 0.12,
		chain = {
			{},
			{},
			{
				interval = 1.3,
				strikes = { { at = 0.8, status = "Staggered" } },
				damage = 48,
				arc = 240,
				knockback = 55,
				lift = 18,
			},
		},
		color = Color3.fromRGB(120, 200, 170),
		recoil = 1.2,
		strikeSound = "FlailWhoosh",
		hitSound = "FlailHit",
	},
	-- Weak, quick punches and a sweep kick with a big knock, for fun.
	Unarmed = {
		displayName = "Unarmed",
		order = 8,
		starter = true,
		price = 50,
		framework = "Unarmed",
		element = "Physical",
		damage = 12,
		interval = 0.55,
		range = 5,
		arc = 90,
		knockback = 30,
		lift = 15,
		strikes = { { at = 0.2 } },
		-- Jab, cross, then a slower low sweep kick that knocks harder and wider.
		chain = {
			{},
			{},
			{ interval = 0.8, strikes = { { at = 0.35 } }, knockback = 55, lift = 25, arc = 160, range = 6 },
		},
		color = Color3.fromRGB(255, 205, 160),
		recoil = 1,
		startSound = "PunchSwing", -- a whoosh only, no bonk on a miss (playtest 2026-11-05)
		hitSound = "PunchHit",
	},
	-- Two quick slashes, then a wider, harder third that Bruises.
	ShortSword = {
		displayName = "Short Sword",
		order = 4,
		starter = false,
		price = 200,
		framework = "Blade",
		element = "Physical",
		damage = 20,
		interval = 0.45,
		range = 7,
		arc = 110,
		knockback = 12,
		lift = 6,
		strikes = { { at = 0.15 } },
		chain = {
			{},
			{},
			{
				interval = 0.7,
				strikes = { { at = 0.25, status = "Bruised" } },
				damage = 28,
				arc = 140,
				knockback = 30,
				lift = 15,
			},
		},
		color = Color3.fromRGB(90, 200, 255),
		recoil = 0.8,
		strikeSound = "SwordSwish", -- a swish only, no ring (playtest 2026-11-05)
		hitSound = "SwordHit",
	},
	-- Slow wide cleaves, held in both hands, that build Momentum (W1, 2026-11-15): each swing in a row that hits
	-- adds 10% damage, up to +50%; a swing that hits nothing or 3 s without a hit starts it over. The third hits
	-- hardest.
	Greatsword = {
		displayName = "Greatsword",
		order = 4.2,
		starter = false,
		price = 250,
		framework = "Blade",
		model = "Greatsword",
		motion = "GreatSweep",
		element = "Physical",
		damage = 38,
		interval = 0.95,
		range = 9,
		arc = 150,
		-- A short shove, so the next swing still reaches (was 38 / 62 when it threw enemies away; the Flail throws).
		knockback = 12,
		lift = 4,
		strikes = { { at = 0.42 } },
		chain = {
			{},
			{},
			{ interval = 1.4, strikes = { { at = 0.6 } }, damage = 60, arc = 180, knockback = 24, lift = 8 },
		},
		streak = { per = 0.1, max = 5, lapse = 3 },
		color = Color3.fromRGB(255, 170, 90),
		recoil = 1.5,
		strikeSound = "GreatswordSwing",
		hitSound = "GreatswordHit",
	},
	-- A blur of short stabs, one blade in each hand, and no knockback so enemies stay in reach; the third Exposes.
	TwinDaggers = {
		displayName = "Twin Daggers",
		order = 4.5,
		starter = false,
		price = 250,
		framework = "Blade",
		model = "Daggers",
		motion = "Stab",
		element = "Physical",
		damage = 9,
		interval = 0.25,
		range = 5,
		arc = 90,
		knockback = 0,
		lift = 0,
		strikes = { { at = 0.12 } },
		chain = {
			{},
			{},
			{ interval = 0.42, strikes = { { at = 0.18, status = "Exposed" } }, damage = 15 },
		},
		color = Color3.fromRGB(255, 110, 150),
		recoil = 0.3,
		strikeSound = "DaggerStab",
		hitSound = "DaggerHit",
	},
	-- Quick long thrusts through every enemy on a line; the third reaches further. Pushes small enemies back.
	Spear = {
		displayName = "Spear",
		order = 3,
		starter = false,
		price = 250,
		framework = "Polearm",
		element = "Physical",
		damage = 15,
		interval = 0.4,
		range = 12,
		thrust = 1.5,
		arc = 0,
		knockback = 22,
		lift = 4,
		knocksSmallOnly = true,
		strikes = { { at = 0.12 } },
		chain = {
			{},
			{},
			{ interval = 0.65, strikes = { { at = 0.22 } }, damage = 26, range = 14, knockback = 40, lift = 8 },
		},
		color = Color3.fromRGB(120, 230, 170),
		recoil = 0.7,
		strikeSound = "SpearThrust",
		hitSound = "SpearHit",
	},
	-- Slow wide sweeps that cut; the third lands as a Heavy hook that pulls the group in to the player's feet,
	-- onto floor traps there (W1, 2026-11-15), stopping `pullStop` studs out.
	Halberd = {
		displayName = "Halberd",
		order = 3.5,
		starter = false,
		price = 250,
		framework = "Polearm",
		model = "Halberd",
		motion = "HalberdSweep",
		element = "Physical",
		damage = 32,
		interval = 0.9,
		range = 10,
		arc = 170,
		knockback = 28,
		lift = 8,
		strikes = { { at = 0.4 } },
		chain = {
			{},
			{},
			{
				interval = 1.3,
				strikes = { { at = 0.55 } },
				damage = 50,
				element = "Heavy" :: Types.Element,
				arc = 200,
				knockback = -35,
				lift = 8,
				pullStop = 4,
			},
		},
		color = Color3.fromRGB(205, 130, 255),
		recoil = 1.4,
		strikeSound = "HalberdSweep",
		hitSound = "HalberdHit",
	},
	-- Quick homing magic missiles that forgive a shaky aim: every bolt carries an Infusion, so statuses build fast.
	SparkWand = {
		displayName = "Spark Wand",
		order = 5,
		starter = false,
		price = 200,
		framework = "Wand",
		element = "Magic",
		damage = 12,
		interval = 0.3,
		range = 90,
		width = 1,
		speed = 55,
		arc = 0,
		knockback = 0,
		lift = 0,
		-- Released at the flick.
		strikes = { { at = 0.08 } },
		color = Color3.fromRGB(255, 120, 230),
		recoil = 0.2,
		strikeSound = "WandZap",
		hitSound = "WandHit",
	},
	-- A steady beam while held, reaching far; each tick bursts on a few enemies around what it hits, and hits
	-- harder the more statuses the enemy has. Barely homes.
	SunbeamStaff = {
		displayName = "Sunbeam Staff",
		order = 5.3,
		starter = false,
		price = 250,
		framework = "Wand",
		model = "Staff",
		motion = "Channel",
		element = "Magic",
		damage = 6,
		interval = 0.16,
		range = 150,
		width = 0.5,
		speed = 200,
		arc = 0,
		knockback = 0,
		lift = 0,
		strikes = { { at = 0 } },
		beam = true,
		burst = { radius = 6, share = 0.5, max = 3 },
		debuffBonus = { per = 0.2, cap = 0.6 },
		color = Color3.fromRGB(255, 225, 110),
		recoil = 0.04,
		strikeSound = "SunbeamPulse",
		hitSound = "SunbeamHit",
	},
	-- Big slow runes that drift toward their target for little damage and explode on impact, Exposing all they hit.
	-- A rune landing on an enemy already Exposed deals double (`statusBonus`).
	JinxBook = {
		displayName = "Jinx Book",
		order = 5.6,
		starter = false,
		price = 250,
		framework = "Wand",
		model = "Book",
		element = "Magic",
		damage = 14,
		interval = 0.9,
		range = 70,
		width = 1.5,
		speed = 28,
		arc = 0,
		knockback = 0,
		lift = 0,
		strikes = { { at = 0.08, status = "Exposed" } },
		turnRate = 70,
		boltSize = 1.3,
		burst = { radius = 10, share = 1, max = 6, sound = "JinxBlast" },
		statusBonus = { status = "Exposed", multiplier = 2 },
		color = Color3.fromRGB(170, 90, 235),
		recoil = 0.5,
		strikeSound = "JinxCast",
		hitSound = "JinxHit",
	},
	-- Slow, accurate, long arcing shots that Mark: towers shoot Marked enemies first.
	Longbow = {
		displayName = "Longbow",
		order = 6,
		starter = false,
		price = 250,
		framework = "Bow",
		element = "Physical",
		damage = 40,
		interval = 0.85,
		range = 180,
		speed = 150,
		arc = 0,
		knockback = 8,
		lift = 0,
		strikes = { { at = 0 } },
		marks = 8,
		color = Color3.fromRGB(255, 80, 70),
		recoil = 1.2,
		strikeSound = "BowLoose",
		hitSound = "ArrowHit",
	},
	-- Fast light arrows for little damage: each one carries an Infusion or strike status, so statuses build fast.
	Shortbow = {
		displayName = "Shortbow",
		order = 6.3,
		starter = false,
		price = 250,
		framework = "Bow",
		element = "Physical",
		damage = 12,
		interval = 0.32,
		range = 90,
		speed = 130,
		arc = 0,
		knockback = 0,
		lift = 0,
		strikes = { { at = 0 } },
		bowLimb = 1.25,
		color = Color3.fromRGB(120, 215, 110),
		recoil = 0.25,
		strikeSound = "ShortbowLoose",
		hitSound = "ShortbowHit",
	},
	-- A fan of arrows: a close enemy or a packed group (a Lodestone Rune's) takes most of it, far away it spreads out.
	-- No knockback, so a pulled group stays packed.
	VolleyBow = {
		displayName = "Volley Bow",
		order = 6.6,
		starter = false,
		price = 250,
		framework = "Bow",
		element = "Physical",
		damage = 13,
		interval = 1.1,
		range = 60,
		speed = 110,
		arc = 0,
		knockback = 0,
		lift = 0,
		strikes = { { at = 0 } },
		fan = { count = 5, spread = 36 },
		color = Color3.fromRGB(255, 170, 60),
		recoil = 1,
		strikeSound = "VolleyLoose",
		hitSound = "VolleyHit",
	},
	-- Flies out, bounces from enemy to enemy, then back; thrown again once it is back. No knockback.
	Boomerang = {
		displayName = "Boomerang",
		order = 7,
		starter = false,
		price = 250,
		framework = "Thrown",
		element = "Physical",
		damage = 22,
		interval = 0.6,
		range = 30,
		width = 2,
		speed = 60,
		bounces = 3,
		bounceReach = 15,
		arc = 0,
		knockback = 0,
		lift = 0,
		strikes = { { at = 0.15 } },
		color = Color3.fromRGB(250, 200, 60),
		recoil = 0.6,
		startSound = "BoomerangThrow",
		strikeSound = "BoomerangWhirr",
		hitSound = "BoomerangHit",
	},
	-- Lobbed onto the enemy nearest the aim; a short fuse, then a blast that throws everything near it. Never waits
	-- to come back.
	AlchemistBombs = {
		displayName = "Alchemist's Bombs",
		order = 7.5,
		starter = false,
		price = 250,
		framework = "Thrown",
		model = "Bomb",
		element = "Physical",
		damage = 34,
		interval = 0.85,
		range = 45,
		arc = 0,
		knockback = 45,
		lift = 20,
		strikes = { { at = 0.2 } },
		bomb = { flight = 0.55, fuse = 0.3, radius = 10, sound = "BombBlast" },
		color = Color3.fromRGB(235, 110, 40),
		recoil = 0.5,
		startSound = "BombToss",
		hitSound = "BombHit",
	},
} :: { [string]: Types.WeaponStats }
-- The starting kit (user 2026-11-13): the Flail and the 6 traps of DEFAULT_TRAPS, owned by every account.
Config.DEFAULT_WEAPON = "Flail"

-- Loadouts (LoadoutRules): a weapon and LOADOUT_SLOTS trap slots, each a pick from the player's pool (starter forms
-- plus unlocks), all open (only the tutorial closes some: LoadoutRules.openSlots). DEFAULT_TRAPS fill them when no
-- picks came from the lobby; a test match (no party) gets TEST_TRAPS, which leaves slots free so the shop can fill
-- them.
Config.LOADOUT_SLOTS = 6
Config.DEFAULT_TRAPS =
	table.freeze({ "ArrowTower", "SpringPad", "RainCloud", "LightningSpire", "StoneCrusher", "RustGargoyle" })
Config.TEST_TRAPS = table.freeze({ "ThornHedge", "ArrowTower", "StoneCrusher", "BatteringRam", "RainCloud" })
-- Form levels (LevelRules, DESIGN: Saved progression): every weapon and trap form (Unarmed too) earns saved XP from
-- the kills credited to it (an Elite or a boss pays its bonus on top) and `assist` for each enemy it damaged,
-- knocked or statused that another form killed (user 2026-11-03, so support forms level), banked at the end of a
-- run or on leaving.
-- Level n costs `first + step * (n - 1)` XP after level n - 1; each level adds `damage` to the form's damage, up to
-- `cap` levels. Tuned so a form used every run maxes in about 15 runs (0.4.7.1 checks it). XP past the cap earns
-- mastery stars, one per `starCost` XP, up to `stars` (user 2026-11-03: about 3-4 runs a star).
-- Reach assists (C2, 2026-11-15): these forms never hurt enemies themselves, so each earns an assist for every enemy
-- that dies within its reach (at least `radius` studs past its sides; DefenseService.reachHelpers). That levels them,
-- earns their stars, and their Champion skin counts those assists with their kills (CosmeticRules.championCount).
Config.REACH_ASSIST = table.freeze({
	radius = 10,
	forms = table.freeze({
		"Barricade",
		"WallBlock",
		"Canopy",
		"DecoyDummy",
		"HealingFlower",
		"WarBanner",
		"BountyBoard",
		"ManaCrystal",
	}) :: { string },
})
Config.FORM_LEVEL = table.freeze({
	cap = 10,
	stars = 5,
	starCost = 1500,
	damage = 0.02,
	first = 400,
	step = 60,
	kill = 10,
	eliteKill = 20,
	bossKill = 100,
	assist = 4,
})
-- Account level (AccountRules, DESIGN: Saved progression): a won run earns account XP, `wave` for each wave the
-- player was there to clear and `win` more; a run that isn't won (lost or left) pays its waves without the win
-- (user 2026-11-13; a flat 50 before) once the player was there to clear `lossWaves` waves, else nothing (user
-- 2026-11-03: no farming quick losses). Banked at the end
-- of a run or on leaving. A new account is level 1. Levels 2 to `earlyLevels` cost `early` XP each and come one
-- per finished run (2026-11-04 review): below `earlyLevels`, a run that pays any XP (a win, or `lossWaves` waves)
-- pays exactly what is left of the bar, and any other XP (daily goals) fills it to just short. Past that, level n
-- costs `first + step * (n - 1)` XP after level n - 1, with no cap. Each level pays its REWARD_TRACK entry, or
-- `pastTrack` Cogs past the track's end. Provisional: level 10 after 9 finished runs, then a 10-wave win (300 XP)
-- is about a third of a level.
Config.ACCOUNT_LEVEL = table.freeze({
	earlyLevels = 10,
	early = 100,
	wave = 15,
	win = 150,
	lossWaves = 3,
	first = 300,
	step = 50,
	pastTrack = 100,
})
-- New player hints (DESIGN: New player hints; user 2026-11-04; 0.7.16.0 kept only what the tutorial doesn't teach):
-- below account level ACCOUNT_LEVEL.earlyLevels each player sees their own level's `hints`, each in the build,
-- combat or perk phase of wave `wave`, in order (TutorialHints). The tutorial's win or Skip leaves a player at
-- level 2, so their first run starts there. A hint `only` "Skipped" is the tutorial's own lesson, for players who
-- never won it (user 2026-11-14); one `only` "Taught" builds on the tutorial, for those who did.
Config.NEW_PLAYER_HINTS = table.freeze({
	[2] = {
		hints = {
			{
				wave = 1,
				phase = "Build",
				icon = "Place",
				text = "Pick a trap below, then place it beside the path",
				only = "Skipped",
			},
			{
				wave = 1,
				phase = "Build",
				icon = "Core",
				text = "Enemies walk to your Core: the run is lost if it breaks",
				only = "Skipped",
			},
			{
				wave = 1,
				phase = "Build",
				icon = "Clock",
				text = "Done building? Press Ready to start the wave",
				only = "Skipped",
			},
			{
				wave = 1,
				phase = "Build",
				icon = "Combo",
				text = "Other status pairs set off combos too: try new trap pairs",
				only = "Taught",
			},
			{
				wave = 1,
				phase = "Combat",
				icon = "Knockback",
				text = "Hit enemies with your weapon to knock them back",
				only = "Skipped",
			},
			{ wave = 1, phase = "Perk", icon = "Boon", text = "Pick a perk: it lasts the whole run", only = "Skipped" },
			{
				wave = 2,
				phase = "Build",
				icon = "Coin",
				text = "Kills pay coins: spend them on more traps",
				only = "Skipped",
			},
			{
				wave = 2,
				phase = "Build",
				icon = "Trap",
				text = "The shop stall rents traps you don't own: one goes in a slot for the run",
			},
			{
				wave = 3,
				phase = "Build",
				icon = "Upgrade",
				text = "Select a trap you placed to upgrade or sell it",
				only = "Skipped",
			},
			{ wave = 3, phase = "Build", icon = "Dice", text = "Nothing you like in the shop? Reroll it for coins" },
			{
				wave = 4,
				phase = "Build",
				icon = "Barricade",
				text = "Barricades turn the path: make enemies walk past your traps",
				only = "Skipped",
			},
			{
				wave = 5,
				phase = "Build",
				icon = "Pit",
				text = "Knock enemies into pits and walls for big damage",
				only = "Skipped",
			},
		},
	},
	[3] = {
		hints = {
			{
				wave = 1,
				phase = "Build",
				icon = "Combo",
				text = "Two statuses together set off a combo: Wet + Shock, Wet + Ice",
				only = "Skipped",
			},
			{
				wave = 1,
				phase = "Build",
				icon = "Tier",
				text = "Upgrade your best traps instead of spreading coins thin",
			},
			{ wave = 1, phase = "Perk", icon = "Synergy", text = "Perks that match your traps and weapon count most" },
			{
				wave = 2,
				phase = "Build",
				icon = "Rusted",
				text = "Heavy hits and Rusted enemies break armor fast",
				only = "Skipped",
			},
			{
				wave = 3,
				phase = "Build",
				icon = "Trophy",
				text = "Clear a map to earn its emblem and open the next one",
				only = "Skipped",
			},
		},
	},
	[4] = {
		hints = {
			{
				wave = 1,
				phase = "Build",
				icon = "Synergy",
				text = "Your weapon sets statuses too: pair it with your traps",
			},
		},
	},
} :: { [number]: Types.NewPlayerHints })
-- The cards for things a run brings in: the build phase before the wave a thing first comes in (WaveRules.firstSeen),
-- players below ACCOUNT_LEVEL.earlyLevels see its card (TutorialHints): an Icons kind and a short line. What the
-- tutorial teaches (Ogres, armor, Glider Goblins) only for players who never won it (`only`, as NEW_PLAYER_HINTS).
Config.TUTORIAL_CARDS = table.freeze({
	Ogre = { icon = "Big", text = "New: Ogres · big, tough and hard to knock", only = "Skipped" },
	Helmet = { icon = "Armor", text = "New: armor · takes hits before the enemy does", only = "Skipped" },
	GliderGoblin = {
		icon = "Flying",
		text = "New: Glider Goblins · they fly over Barricades. Hit one to ground it",
		only = "Skipped",
	},
	GoblinArcher = { icon = "Ranged", text = "New: Goblin Archers · they shoot you from afar" },
	Shield = { icon = "Armor", text = "New: shields and chestplates · more armor to break" },
	Swift = { icon = "Aura", text = "New: auras · they help the enemies near them, so kill them first" },
	OrcShaman = { icon = "Caster", text = "New: Orc Shamans · they cast spells" },
	Elite = { icon = "Elite", text = "New: Elites · bigger and tougher, each with a trait" },
} :: { [string]: Types.TutorialCard })
-- Game tips (DESIGN: Game tips, TipRules, TipService; user 2026-11-15; texts and numbers provisional): one icon card
-- at most per build phase for what the last wave showed, and one on a lost run's end screen. `tips` are each tip's
-- icon and text; `coins` the unspent coins at a wave's start that count as piled up; `idleWaves` the waves in a row a
-- trap or tower must hit nothing; `trayWaves` the build phases in a row the satchel must hold the same goods.
-- `counters`: what got through (or broke the Core) by Codex enemy id (bosses share Boss): its icon, its name for
-- many of them and the counter, as `{many} got through · {text}`.
Config.GAME_TIPS = table.freeze({
	coins = 400,
	idleWaves = 2,
	trayWaves = 3,
	tips = table.freeze({
		Broken = { icon = "Broken", text = "Broken defenses don't fight: select one and Repair it" },
		Boss = { icon = "Boss", text = "Boss next: step out of its red rings. Knocks barely move it" },
		Idle = { icon = "Trap", text = "{name} hit nothing for 2 waves: move it beside the path" },
		Coins = { icon = "Coin", text = "Saved coins don't fight: spend them on traps and upgrades" },
		Tray = { icon = "Satchel", text = "Goods wait in your satchel: open it and use them" },
	} :: { [string]: { icon: string, text: string } }),
	counters = table.freeze({
		Goblin = { icon = "Pit", many = "Goblins", text = "knock them into pits" },
		Orc = { icon = "Combo", many = "Orcs", text = "pair statuses for combos" },
		Ogre = { icon = "Big", many = "Ogres", text = "use damage, not knocks" },
		GoblinArcher = { icon = "Ranged", many = "Goblin Archers", text = "hunt them with your weapon" },
		GliderGoblin = { icon = "Flying", many = "Glider Goblins", text = "hit them to ground them" },
		OrcShaman = { icon = "Caster", many = "Orc Shamans", text = "kill them first" },
		Boss = { icon = "Boss", many = "The boss", text = "stack damage on its path" },
	} :: { [string]: { icon: string, many: string, text: string } }),
})
-- The lobby after the tutorial (LobbyGuide; DESIGN: Tutorial match; numbers provisional). The emblem shot plays
-- `delay` seconds after the lobby loads: `build` seconds building the emblem mid-screen (`pieceGap` between pieces),
-- `fly` flying it onto Tinker's Keep's sign, `keep` on that sign, then `next` on the next map's pad; each cut a dip to
-- black (`dip` seconds down and up). The camera sits `back` studs in front of a sign, `drop` under it. The next map's
-- arrow goes once the player is within `reach` studs of its pad. The Rewards tile is pointed at while rewards wait
-- and the player has played at most `rewardRuns` runs (the tutorial counts none).
Config.LOBBY_GUIDE = table.freeze({
	delay = 1.5,
	build = 1.6,
	pieceGap = 0.16,
	fly = 0.7,
	keep = 2,
	next = 2.5,
	dip = 0.25,
	back = 17,
	drop = 2.5,
	reach = 8,
	rewardRuns = 3,
})

-- The tutorial match (DESIGN: Tutorial match, TutorialRules; M7, numbers provisional): a new player's first game,
-- solo on `map`, its `waves`, enemy HP x`toughness`. Its beat runner (TutorialService): the cue grows after a step
-- has been up `cueGrow` seconds (no step is done for the player: user 2026-11-13), and the Core never drops under
-- `coreFloor` of its HP outside the scripted loss. Skip's confirm stays up `skipConfirm`
-- seconds.
Config.TUTORIAL_MATCH = table.freeze({
	map = "TinkersKeep",
	-- Seconds after a new player's profile loads in the lobby before they are sent to the tutorial.
	sendDelay = 2,
	toughness = 0.6,
	-- Following the tutorial never comes close to losing (user 2026-11-14): after the hook every wave but the
	-- funnel's (its goblins must live through a knock) has HP x`hp` on top of `toughness`, and every enemy attack
	-- (on players and defenses) does x`hits` damage.
	gentle = { hp = 0.7, hits = 0.5 },
	cueGrow = 6,
	-- Slow motion on a key moment (TutorialActions Slow, MatchClock): the fight at this speed for this long (real
	-- seconds; storyboard: about 1.5 s).
	slow = { scale = 0.25, seconds = 1.5 },
	-- How long an icon card stays up, in seconds (storyboard: 2-3 s).
	card = 2.5,
	coreFloor = 0.3,
	skipConfirm = 3,
	-- Checkpoint gate HP x this (Config.CHECKPOINT.hp), so a few goblins break one in seconds, not minutes.
	gateScale = 0.1,
	-- Enemies walk this much faster (EnemyService.setPace), so waves stay short.
	pace = 1.5,
	-- Nothing left to chance (user 2026-11-07): the only perks dealt (each always helps, none changes the rules),
	-- and the shop's set offers (TutorialService.offers).
	perks = { "Sharpened", "Quickened", "ThickSkin", "SpringStep", "CoinPurse" } :: { Types.PerkId },
	-- The hook (TutorialHook; storyboard beat 1): the island staged as a top-tier kill box, the player at its exit
	-- with their Flail boosted by lent threads, a horde through it, then a Siege Troll down the Short-cut slams the Core.
	hook = {
		-- Its horde, played as wave 1 until the Core falls (then wave 1 is `waves[1]`).
		wave = {
			{ kind = "Goblin", count = 16, interval = 0.5 },
			{ kind = "Orc", count = 6, interval = 1.2, delay = 3 },
		} :: Types.Wave,
		-- Already in the Hall's exit as the fight starts (TutorialHook.fight): `count` of `kind` on the lane, the
		-- first `from` studs before the player's stand, `gap` studs apart, so the first swing hits a group.
		opening = { kind = "Goblin" :: Types.EnemyKind, count = 10, from = 12, gap = 2.5 },
		-- Then `count` packs of `size`, one every `every` seconds, entering the Hall `back` studs before the stand
		-- (`gap` apart; kinds in turn), so the Flail stays busy while the wave walks from the Dock.
		packs = {
			count = 7,
			size = 5,
			every = 1.6,
			back = 30,
			gap = 2.5,
			kinds = { "Goblin", "Goblin", "Orc" } :: { Types.EnemyKind },
		},
		-- While the horde comes, enemies this close to the player (studs past their own reach and its radius) stop
		-- and fight them (a stopping Lure on the stand), so the horde piles up on the Flail.
		lure = { radius = 1.5, reach = 1 },
		-- The horde's HP x this, so the kill box softens it and leaves plenty for the Flail; boss HP x `bossHp`, so
		-- nothing fells the troll before its slams.
		hp = 3,
		bossHp = 50,
		troll = "SiegeTroll" :: Types.BossId,
		-- Seconds into the fight it leaves the Dock (it walks the Short-cut, smashing the Barricade line).
		trollDelay = 0,
		-- It stops this many studs (flat) from the Core and slams `slams` times, each taking an even share of
		-- what HP is left; the last in slow motion, starting `slowLead` fight seconds before it lands.
		slamRange = 14,
		slams = 3,
		slowLead = 0.3,
		-- Seconds from the Core's fall to the rewind (the grey screen and YOU LOST! banner set in; 2.5 so the banner
		-- can be read, user 2026-11-13), the rewind's length, and how long a trap takes to shrink away in it.
		fall = 2.5,
		rewind = 2,
		shrink = 0.3,
		-- The player's own starting weapon with lent threads (user 2026-11-13: one weapon all the way through); a
		-- stepped thread is listed once per step, so Quickened three times is its full step III.
		weapon = "Flail" :: Types.WeaponId,
		threads = { "ChainReaction", "SpikedBall", "Quickened", "Quickened", "Quickened" } :: { Types.PerkId },
		-- Seconds the player stands at the stand before the fight starts (playtest 2026-11-13: no start mid-combat).
		calm = 2,
		-- The troll waits at the Dock until the player has attacked this many times (user 2026-11-13: so they notice
		-- they can), packs of the horde coming meanwhile while fewer than `packCap` enemies are out.
		attacks = 3,
		packCap = 40,
		-- Safety nets (TutorialRules.Step `after`): the horde step checks every `netEvery` seconds and forces the
		-- slams once the troll has had `watchdog` seconds since its release without reaching the Core (stuck), and the
		-- troll step drops the Core itself every `fallWatchdog` seconds it hasn't fallen.
		netEvery = 10,
		watchdog = 40,
		fallWatchdog = 12,
		-- The player stands at this spot (TutorialRules.SPOT_TAG), facing its look.
		stand = "Stand",
		-- The kill box, placed in this order: each form on its spot at `tier`, a Spring Pad facing `face` (world).
		killBox = {
			{ form = "SpringPad", spot = "PadNorth", tier = 3, face = Vector3.new(-1, 0, 0) },
			{ form = "SpringPad", spot = "PadSouth", tier = 3, face = Vector3.new(-1, 0, 0) },
			{ form = "RainCloud", spot = "Cloud", tier = 3 },
			{ form = "LightningSpire", spot = "Spire", tier = 3 },
			{ form = "StoneCrusher", spot = "Crusher", tier = 3 },
			{ form = "Ballista", spot = "Ballista", tier = 3 },
		} :: { { form: Types.DefenseId, spot: string, tier: number, face: Vector3? } },
		-- The Barricade line across the Short-cut, from one spot's cell to the other's.
		barricade = { "CutWest", "CutEast" },
	},
	-- The waves whose end brings the perk pick (storyboard: the first is the kill box beat's); the others go
	-- straight to the next build.
	perkWaves = { 4 },
	-- A fight lesson not done yet with no enemy out (TutorialRules.Step `lesson`): `count` of `kind` come down the lane
	-- `back` studs before the step's spot (`gap` apart), at most every `every` seconds.
	reinforce = { kind = "Goblin" :: Types.EnemyKind, count = 2, back = 40, gap = 3, every = 4 },
	-- A fight step checks every `every` seconds for stuck enemies (TutorialActions Unstick): one that moved under
	-- `moved` studs since the last check, farther than `reach` studs from the player, is defeated. A step holding the
	-- player on a spot checks every `heldEvery` seconds with `held` studs, the Flail's reach (timing pass 2026-11-14:
	-- wave 3's goblins bashing the Ledge gate 10.6 studs from the held player stalled it for minutes).
	stuck = { every = 20, moved = 1, reach = 15, heldEvery = 10, held = 10 },
	-- The basics (storyboard beat 2): the walk passes within `near` studs (flat) of the Mouth tile; through wave 1 enemies
	-- stop at the Brawl spot and fight the player there (a Lure on it, `brawl`'s radius and reach: a little inside
	-- it), at most `most` at a time (the rest walk on), so the punch lesson has a target without a swarm; wave 1 walks
	-- at `pace` (not the tutorial's quick one), so the Arrow Tower gets its shots in and goblins are easy to hit.
	-- Wave 1 can't end before the player's punches land `hits` times (its lesson; user 2026-11-14: swings at the air
	-- passed it).
	basics = { near = 8, pace = 0.8, hits = 3, brawl = { radius = 0, reach = -0.3, most = 2 } },
	-- A step's spot to stay on (TutorialRules.Step `hold`): within this many studs (flat) the player is stood on it
	-- and held there (user 2026-11-14).
	hold = 6,
	-- The shop lesson after wave 1 (user 2026-11-14, staged: the save is untouched): `forms` (the Flail and the next
	-- beat's trap) show locked in the tutorial until the player unlocks them at the stall with Cogs the tutorial
	-- hands out, exactly their price (TutorialRules.stagedPrice); until then the player fights with `start`.
	shop = { forms = { "Flail", "SpringPad" } :: { string }, start = "Unarmed" :: Types.WeaponId },
	-- Funnel and knock (storyboard beat 3): the ghost Barricade line across the Short-cut (`line`, two map spots),
	-- then a walk into the Hall (`door`), to its west end (`hall`) and on over the Ledge gate to the `ring` (each within
	-- `near` studs, flat). Wave 2 walks at `pace`, and its goblins stop to fight the player, `most` at a time; the
	-- Flail's knocks on an enemy within `bend.reach` studs of the ring go `bend.toward` (the drop) at `bend.speed`
	-- studs/s at least, so the first punches send goblins over the edge (the trick, before the lesson asks). The
	-- Spring Pad's tile is `spring`, facing `face` (the drop). Wave 2's HP x `hp`, so a Flail hit knocks a goblin
	-- before it kills one (a dead one isn't knocked).
	funnel = {
		line = { "CutWest", "CutEast" },
		door = "HallDoor",
		hall = "HallWest",
		ring = "Ring",
		near = 5,
		pace = 0.8,
		hp = 2.5,
		most = 3,
		bend = { reach = 14, toward = Vector3.new(-1, 0, 0), speed = 40 },
		spring = "PadNorth",
		face = Vector3.new(-1, 0, 0),
		-- Wave 3 (user 2026-11-14: the pad could go unused): its enemies walk lanes within `padLane` studs of the
		-- pad's middle (TutorialActions OverPad), and as the first comes within `shot.lead` studs every camera cuts to
		-- a fixed shot of the pad; its fling (`padForm`'s) gets slow motion, the shot ends `shot.after` real seconds
		-- later (`shot.most` after the cut without one).
		padLane = 1,
		padForm = "SpringPad" :: Types.DefenseId,
		shot = { lead = 24, after = 2, most = 6 },
	},
	-- The kill box (storyboard beat 4): the Storm Cloud handed out onto its ceiling tile `cloud` in the Hall and the
	-- Lightning Spire onto its wall tile `spire` under it, a Canopy (G stepped past the Barricade and the Stone Wall:
	-- the mount lesson) onto its tile `canopy` over the lane outside the Hall's exit, then a walk to the exit (`stand`,
	-- within `near` studs, flat), where the player stays through wave 4 and sees what the kill box leaves walk into them. The
	-- first reaction gets slow motion and its icon card. The perk pick after it deals `threads`, one for each trap
	-- placed (user 2026-11-14: any pick passes, so every card teaches that threads go on traps); the glyph points at
	-- card `card`, the Spire's.
	killBox = {
		cloud = "Cloud",
		spire = "Spire",
		canopy = "Canopy",
		stand = "Stand",
		near = 5,
		threads = {
			{ perk = "StormFront", form = "RainCloud" },
			{ perk = "TeslaCoil", form = "LightningSpire" },
			{ perk = "CrashLanding", form = "SpringPad" },
		} :: { Types.PerkCard },
		card = 2,
	},
	-- Counters (storyboard beat 5): wave 5's Ogre walks over the Spring Pad (a shot of it barely moving, slow motion
	-- and a card) while the player waits at the Hall's exit (`stand`), and on to hurt the Core; its wave's HP is x`hp`
	-- (on top of `toughness`) so it gets there. The coins lesson (user 2026-11-14): the Stone Crusher is handed out
	-- with exactly `purse` coins (short of it), the player tries to place it and is told to sell, sells their `sell`
	-- trap, then places it on its ceiling tile (`crusher`). The Core Patch at the stall. Wave 6 at the `yard` spot in
	-- the Core yard: an Ogre the Crusher flattens (slow motion), a Glider the player must ground with a hit, orcs in
	-- `armor` the player must hit. Then the Rust Gargoyle on its ceiling tile over the lane at the Hall's west end
	-- (`gargoyle`).
	counters = {
		stand = "Stand",
		hp = 2,
		crusher = "Crusher",
		purse = 125,
		sell = "ArrowTower" :: Types.DefenseId,
		yard = "Brawl",
		gargoyle = "Gargoyle",
		armor = { "Helmet", "Chestplate" } :: { Types.ArmorId },
		-- The armor lesson's reinforcements come this many studs up the lane from the `yard` spot: past the Crusher,
		-- whose Heavy slams break armor before the player can hit it.
		armorBack = 14,
		-- Wave 6's Glider flies at this pace, not the tutorial's quick one, so it's easy to hit as it passes; its
		-- walkers keep the quick one (timing pass 2026-11-14: at this pace the Ogre's walk made the wave 42 s).
		airPace = 0.8,
	},
	-- Boss and win (storyboard beat 6): wave `wave` brings boss `id` (Full), announced in the build phase before it
	-- like any boss wave; it walks the long way through the kill box (it doesn't smash: the Barricade line holds),
	-- with HP x`hp` on top of `toughness`. It only rolls logs (scripted): once it is within `logRange` studs (flat) of
	-- the player it winds one up at them (slow motion, the Move glyph), and again `retry` seconds after one that hit
	-- them, until one misses them (the dodge); a wind-up that comes to nothing frees it to try again after `stale`
	-- seconds. On the win the end screen waits `show` seconds for the celebration (confetti, a trophy, Tinker's Keep's
	-- emblem built up; TutorialWin).
	boss = {
		id = "SiegeTroll" :: Types.BossId,
		wave = 7,
		-- Where the player waits for the wave (the Hall's exit), free to move once it starts.
		stand = "Stand",
		hp = 0.25,
		logRange = 32,
		-- Until a log has missed the player it can't fall (1 HP at worst) and waits once within `waitRadius` studs
		-- (flat) of the stand, or `waitLeft` studs before the Core's end, so a player who walked off finds it
		-- (TutorialActions LogLesson).
		waitRadius = 14,
		waitLeft = 12,
		retry = 3,
		stale = 6,
		show = 6,
	},
	waves = {
		-- Basics: 6 goblins down the Short-cut past the Arrow Tower.
		{ { kind = "Goblin", count = 6, interval = 1 } },
		-- Funnel: 8 goblins down the Ledge to the player, who knocks them over the edge.
		{ { kind = "Goblin", count = 8, interval = 1.2 } },
		-- 6 goblins and 2 orcs over the Spring Pad, spaced near its 3 s recharge so most get flung.
		{
			{ kind = "Goblin", count = 6, interval = 1.8 },
			{ kind = "Orc", count = 2, interval = 2.5, delay = 5 },
		},
		-- Kill box: 12 goblins and orcs through the Hall under the Storm Cloud and Lightning Spire.
		{
			{ kind = "Goblin", count = 8, interval = 0.8 },
			{ kind = "Orc", count = 4, interval = 1.2, delay = 2 },
		},
		-- Counters: 4 goblins over the Spring Pad, then an Ogre it barely moves, on to the Core.
		{
			{ kind = "Goblin", count = 4, interval = 1.5 },
			{ kind = "Ogre", count = 1, interval = 0, delay = 3 },
		},
		-- An Ogre for the Stone Crusher, a Glider at the player in the Core yard, then armored orcs.
		{
			{ kind = "Ogre", count = 1, interval = 0 },
			{ kind = "GliderGoblin", count = 1, interval = 0, delay = 5 },
			{ kind = "Orc", count = 3, interval = 1.5, delay = 9, armor = { "Helmet", "Chestplate" } },
		},
		-- Boss: goblins and armored orcs the Rust Gargoyle rusts, then the Siege Troll (Config.TUTORIAL_MATCH.boss).
		{
			{ kind = "Goblin", count = 4, interval = 1 },
			{ kind = "Orc", count = 3, interval = 1.5, delay = 3, armor = { "Helmet", "Chestplate" } },
		},
	} :: { Types.Wave },
})
-- Titles, by TitleId: their text. One equipped title shows over your head (Common.Titles). Earned from the reward
-- track and achievements (Config.ACHIEVEMENTS); pass titles come later.
Config.TITLES = table.freeze({
	Apprentice = "Apprentice Tinker",
	Defender = "Keep Defender",
	Tumbler = "Master Tumbler",
	Veteran = "Siege Veteran",
	Tinker = "Grand Tinker",
	Victor = "Victor",
	Warden = "Keep Warden",
	Bulwark = "Unbreakable",
	TumbleLord = "Tumble Lord",
	EliteHunter = "Elite Hunter",
	GiantSlayer = "Giant Slayer",
	PitBoss = "Pit Boss",
	SlamArtist = "Slam Artist",
	Juggler = "Juggler",
	Alchemist = "Alchemist",
	Flawless = "Flawless",
	Collector = "Collector",
	Craftsman = "Craftsman",
	Starsmith = "Starsmith",
	Climber = "Stage Climber",
	PeakKeeper = "Peak Keeper",
	LoneWarden = "Lone Warden",
	-- Top tiers of the achievement tracks (2026-11-12).
	Legend = "Keep Legend",
	Untouchable = "Untouchable",
	TideTurner = "Tide Turner",
	Unstoppable = "Unstoppable",
	EliteBane = "Elite Bane",
	TitanToppler = "Titan Toppler",
	Bottomless = "Bottomless",
	WreckingBall = "Wrecking Ball",
	Ringmaster = "Ringmaster",
	Stormcaller = "Stormcaller",
	ArmyOfOne = "Army of One",
	EmblemKeeper = "Emblem Keeper",
	Curator = "Curator",
	OldHand = "Old Hand",
	Mastersmith = "Mastersmith",
	StarForger = "Star Forger",
	-- The Tumble Pass's tracks (Config.TUMBLE_PASS).
	QuietKeeper = "Quiet Keeper",
	Hushbringer = "Hushbringer",
	-- A whole Codex tab found (Config.CODEX, 2026-11-12).
	MonsterHunter = "Monster Hunter",
	Hexmaster = "Hexmaster",
	Armsmaster = "Armsmaster",
	Elementalist = "Elementalist",
	Threadweaver = "Threadweaver",
	-- The Starter Pack's (Config.STARTER_PACK).
	Starter = "Starter",
} :: { [string]: string })
-- Codex discovery (CodexRules, user 2026-11-12): each entry found pays `cogs` once; finding a whole tab earns its
-- title (TitleIds). Provisional (flagged on the economy rerun task). A thread (the Threads tab, user 2026-11-18)
-- pays `threadCogs`: there are some 160, dealt often.
Config.CODEX = table.freeze({
	cogs = 25,
	threadCogs = 10,
	titles = table.freeze({
		Enemies = "MonsterHunter",
		Statuses = "Hexmaster",
		Forms = "Armsmaster",
		Combos = "Elementalist",
		Threads = "Threadweaver",
	}) :: { [string]: string },
})
-- The equipped title over a player's head (Common.Titles): its height above the head's middle and its size in
-- studs, and how far away it still shows.
Config.TITLE_TAG = table.freeze({ height = 3.4, width = 8, tall = 0.8, range = 80 })
-- Achievements (AchievementRules) in tracks (user 2026-11-12: about 60 in tiers, 100+ hours): each track counts one
-- counter (`stat`, AchievementRules.RUN_STATS or PROFILE_STATS) and climbs tiers in order, each tier its own
-- achievement: reach `goal` to earn `cogs` and maybe a TitleId. `text` is the track's ask with `{n}` for the goal
-- (a tier's own `text` replaces it). Run counters add up over every run (banked with the run's XP); the rest are
-- read from the profile. Ids are saved (the profile's `achievements`): never rename one. Goals and rewards
-- provisional (2026-11-12, aimed at about 300 runs in 100 hours).
Config.ACHIEVEMENT_TRACKS = table.freeze({
	{
		id = "Wins",
		stat = "wins",
		text = "Win {n} runs",
		tiers = {
			{ id = "FirstWin", name = "First Victory", goal = 1, cogs = 100, title = "Victor", text = "Win a run" },
			{ id = "Wins10", name = "Seasoned Keeper", goal = 10, cogs = 250, title = "Warden" },
			{ id = "Wins50", name = "Unbreakable Keep", goal = 50, cogs = 500, title = "Bulwark" },
			{ id = "Wins150", name = "Keep Legend", goal = 150, cogs = 1000, title = "Legend" },
		},
	},
	{
		id = "Flawless",
		stat = "flawless",
		text = "Win {n} runs without the Core taking damage",
		tiers = {
			{
				id = "Flawless",
				name = "Not a Scratch",
				goal = 1,
				cogs = 300,
				title = "Flawless",
				text = "Win a run without the Core taking damage",
			},
			{ id = "Flawless10", name = "Spotless", goal = 10, cogs = 500 },
			{ id = "Flawless50", name = "Untouchable", goal = 50, cogs = 1000, title = "Untouchable" },
		},
	},
	{
		id = "Waves",
		stat = "waves",
		text = "Clear {n} waves",
		tiers = {
			{ id = "Waves100", name = "Wave Breaker", goal = 100, cogs = 150 },
			{ id = "Waves500", name = "Breakwater", goal = 500, cogs = 300 },
			{ id = "Waves1500", name = "Sea Wall", goal = 1500, cogs = 600 },
			{ id = "Waves3000", name = "Tide Turner", goal = 3000, cogs = 1000, title = "TideTurner" },
		},
	},
	{
		id = "Kills",
		stat = "kills",
		text = "Defeat {n} enemies",
		tiers = {
			{ id = "Kills100", name = "First Tumbles", goal = 100, cogs = 50 },
			{ id = "Kills1000", name = "Thousand Tumbles", goal = 1000, cogs = 150 },
			{ id = "Kills10000", name = "Endless Tumbles", goal = 10000, cogs = 400, title = "TumbleLord" },
			{ id = "Kills25000", name = "Tumble Storm", goal = 25000, cogs = 600 },
			{ id = "Kills50000", name = "Unstoppable", goal = 50000, cogs = 1000, title = "Unstoppable" },
		},
	},
	{
		id = "Elites",
		stat = "eliteKills",
		text = "Defeat {n} Elites",
		tiers = {
			{ id = "Elites10", name = "Elite Spotter", goal = 10, cogs = 75 },
			{ id = "Elites100", name = "Elite Hunter", goal = 100, cogs = 200, title = "EliteHunter" },
			{ id = "Elites500", name = "Elite Tracker", goal = 500, cogs = 400 },
			{ id = "Elites1500", name = "Elite Bane", goal = 1500, cogs = 800, title = "EliteBane" },
		},
	},
	{
		id = "Bosses",
		stat = "bossKills",
		text = "Defeat {n} bosses",
		tiers = {
			{ id = "Bosses1", name = "Big One Down", goal = 1, cogs = 75, text = "Defeat a boss" },
			{ id = "Bosses10", name = "Giant Slayer", goal = 10, cogs = 250, title = "GiantSlayer" },
			{ id = "Bosses50", name = "Giant Feller", goal = 50, cogs = 500 },
			{ id = "Bosses150", name = "Titan Toppler", goal = 150, cogs = 900, title = "TitanToppler" },
		},
	},
	{
		id = "Pits",
		stat = "pitKills",
		text = "Knock {n} enemies into pits",
		tiers = {
			{ id = "Pits25", name = "Mind the Gap", goal = 25, cogs = 75 },
			{ id = "Pits250", name = "Down the Hole", goal = 250, cogs = 200, title = "PitBoss" },
			{ id = "Pits1000", name = "Long Way Down", goal = 1000, cogs = 400 },
			{ id = "Pits5000", name = "Bottomless", goal = 5000, cogs = 800, title = "Bottomless" },
		},
	},
	{
		id = "Slams",
		stat = "slams",
		text = "Slam enemies into walls {n} times",
		tiers = {
			{ id = "Slams50", name = "Splat", goal = 50, cogs = 75 },
			{ id = "Slams500", name = "Wall Smasher", goal = 500, cogs = 200, title = "SlamArtist" },
			{ id = "Slams2500", name = "Brick Breaker", goal = 2500, cogs = 400 },
			{ id = "Slams10000", name = "Wrecking Ball", goal = 10000, cogs = 800, title = "WreckingBall" },
		},
	},
	{
		id = "Juggles",
		stat = "juggles",
		text = "Juggle enemies {n} times",
		tiers = {
			{ id = "Juggles10", name = "Up We Go", goal = 10, cogs = 75 },
			{ id = "Juggles100", name = "Keep It Up", goal = 100, cogs = 200, title = "Juggler" },
			{ id = "Juggles500", name = "Sky Circus", goal = 500, cogs = 400 },
			{ id = "Juggles2000", name = "Ringmaster", goal = 2000, cogs = 800, title = "Ringmaster" },
		},
	},
	{
		id = "Combos",
		stat = "combos",
		text = "Set off {n} element reactions",
		tiers = {
			{ id = "Combos50", name = "Spark", goal = 50, cogs = 75 },
			{ id = "Combos500", name = "Chain Reaction", goal = 500, cogs = 200, title = "Alchemist" },
			{ id = "Combos2500", name = "Elemental", goal = 2500, cogs = 400 },
			{ id = "Combos10000", name = "Stormcaller", goal = 10000, cogs = 800, title = "Stormcaller" },
		},
	},
	-- Stages (map progress): the highest stage on any map, the highest solo, and every map's stages added up.
	{
		id = "Stage",
		stat = "topStage",
		text = "Clear stage {n} on any map",
		tiers = {
			{ id = "Stage3", name = "Getting Harder", goal = 3, cogs = 150 },
			{ id = "Stage5", name = "Halfway Up", goal = 5, cogs = 250, title = "Climber" },
			{ id = "Stage10", name = "Top of the Keep", goal = 10, cogs = 600, title = "PeakKeeper" },
		},
	},
	{
		id = "Solo",
		stat = "topSolo",
		text = "Clear stage {n} on any map alone",
		tiers = {
			{ id = "Solo3", name = "Going It Alone", goal = 3, cogs = 150 },
			{ id = "Solo5", name = "On My Own", goal = 5, cogs = 300, title = "LoneWarden" },
			{ id = "Solo10", name = "Army of One", goal = 10, cogs = 800, title = "ArmyOfOne" },
		},
	},
	{
		id = "Stages",
		stat = "stages",
		text = "Clear {n} stages, adding up every map",
		tiers = {
			{ id = "Stages15", name = "Map Hopper", goal = 15, cogs = 300 },
			{ id = "Stages25", name = "Globetrotter", goal = 25, cogs = 500 },
			{ id = "Stages40", name = "Every Emblem", goal = 40, cogs = 1000, title = "EmblemKeeper" },
		},
	},
	-- The profile: forms unlocked with Cogs, account level, forms at the level cap, mastery stars.
	{
		id = "Unlocks",
		stat = "unlocks",
		text = "Unlock {n} forms with Cogs",
		tiers = {
			{ id = "Unlocks1", name = "First Find", goal = 1, cogs = 50, text = "Unlock a form with Cogs" },
			{ id = "Unlocks5", name = "Collector", goal = 5, cogs = 150, title = "Collector" },
			{ id = "Unlocks15", name = "Hoarder", goal = 15, cogs = 300 },
			{ id = "Unlocks30", name = "Curator", goal = 30, cogs = 600, title = "Curator" },
		},
	},
	{
		id = "Level",
		stat = "level",
		text = "Reach account level {n}",
		tiers = {
			{ id = "Level5", name = "Finding Your Feet", goal = 5, cogs = 100 },
			{ id = "Level10", name = "Settling In", goal = 10, cogs = 200 },
			{ id = "Level20", name = "Regular", goal = 20, cogs = 400 },
			{ id = "Level30", name = "Old Hand", goal = 30, cogs = 600, title = "OldHand" },
		},
	},
	{
		id = "Mastered",
		stat = "mastered",
		text = "Take {n} weapons or traps to level 10",
		tiers = {
			{
				id = "Mastered1",
				name = "Craftsman",
				goal = 1,
				cogs = 250,
				title = "Craftsman",
				text = "Take a weapon or trap to level 10",
			},
			{ id = "Mastered5", name = "Artisan", goal = 5, cogs = 500 },
			{ id = "Mastered15", name = "Mastersmith", goal = 15, cogs = 900, title = "Mastersmith" },
		},
	},
	{
		id = "Stars",
		stat = "stars",
		text = "Earn {n} mastery stars",
		tiers = {
			{ id = "Stars5", name = "Starsmith", goal = 5, cogs = 300, title = "Starsmith" },
			{ id = "Stars25", name = "Starry Eyed", goal = 25, cogs = 500 },
			{ id = "Stars75", name = "Constellation", goal = 75, cogs = 800 },
			{ id = "Stars150", name = "Star Forger", goal = 150, cogs = 1200, title = "StarForger" },
		},
	},
} :: {
	{
		id: string,
		stat: string,
		text: string,
		tiers: { { id: string, name: string, goal: number, cogs: number, title: string?, text: string? } },
	}
})
-- Every tier of Config.ACHIEVEMENT_TRACKS as its own achievement, in menu order (track by track, tiers in order):
-- its `track` id and `tier` number, and the ask with the goal filled in ("Defeat 10,000 enemies").
do
	local function grouped(n: number): string
		local text = tostring(n)
		while true do
			local changed
			text, changed = string.gsub(text, "^(%d+)(%d%d%d)", "%1,%2")
			if changed == 0 then
				return text
			end
		end
	end
	local list = {}
	for _, track in Config.ACHIEVEMENT_TRACKS do
		for tier, entry in track.tiers do
			table.insert(
				list,
				table.freeze({
					id = entry.id,
					name = entry.name,
					text = entry.text or (string.gsub(track.text, "{n}", grouped(entry.goal))),
					stat = track.stat,
					goal = entry.goal,
					cogs = entry.cogs,
					title = entry.title,
					track = track.id,
					tier = tier,
				})
			)
		end
	end
	Config.ACHIEVEMENTS = table.freeze(list) :: {
		{
			id: string,
			name: string,
			text: string,
			stat: string,
			goal: number,
			cogs: number,
			title: string?,
			track: string,
			tier: number,
		}
	}
end
-- Cosmetic kinds (Types.CosmeticKind): their name in menus and the equip slot (CosmeticRules.slotOf; a skin's
-- slot is its form), in menu order.
Config.COSMETIC_KINDS = table.freeze({
	Confetti = { name = "Confetti", order = 1 },
	CoreSkin = { name = "Core skin", order = 2 },
	WeaponSkin = { name = "Weapon skin", order = 3 },
	TrapSkin = { name = "Trap skin", order = 4 },
	Emote = { name = "Emote", order = 5 },
	TitleLook = { name = "Title effect", order = 6 },
} :: { [string]: { name: string, order: number } })
-- Emotes (0.4.17.3; user 2026-11-04: code poses in EmoteMoves, played in the lobby and in matches, 8 on the wheel,
-- 2 free), in wheel order. Each is the cosmetic "Emote<id>" (kind Emote, not equipped: every owned one is on the
-- wheel); a sold one is also the Robux product "Emote<id>" (Config.PRODUCTS). `loop` ones repeat until you move.
-- EMOTES_ON (user 2026-11-15: out for now, back After launch): off, there's no emote wheel (nor its key, button or
-- hint), no Emotes tab in the Shop or section in Cosmetics, no lobby emote NPCs (LobbyEmoters), and the Tumble
-- Pass's paid tier 15 gives EMOTES_OFF_SALUTE_COGS Cogs in place of the Salute emote.
Config.EMOTES_ON = false
Config.EMOTES_OFF_SALUTE_COGS = 150
Config.EMOTES = table.freeze({
	{ id = "Wave", name = "Wave", free = true },
	{ id = "Cheer", name = "Cheer", free = true },
	{ id = "Dance", name = "Dance", loop = true },
	{ id = "Bow", name = "Bow" },
	{ id = "Flex", name = "Flex" },
	{ id = "Tumble", name = "Tumble" },
	{ id = "Shrug", name = "Shrug" },
	{ id = "Laugh", name = "Laugh" },
	-- The Tumble Pass's paid track (Config.TUMBLE_PASS), not sold.
	{ id = "Salute", name = "Salute", tumblePass = true },
} :: { { id: string, name: string, free: boolean?, loop: boolean?, tumblePass: boolean? } })
-- The builders' shared trim colours (DefenseModel, WeaponModel), for skins' swaps.
local TRIM = table.freeze({
	brass = Color3.fromRGB(230, 190, 70),
	wood = Color3.fromRGB(140, 95, 55),
	darkWood = Color3.fromRGB(90, 60, 40),
	iron = Color3.fromRGB(70, 70, 80),
	steel = Color3.fromRGB(190, 195, 200),
	-- The clockwork cogs (DefenseModel/WeaponModel GEAR; pinions and pawls are it darkened 0.3). Skins don't swap it
	-- by hand: Skins.paint derives it from the brass swap (Cosmetic review, user 2026-11-18).
	gear = Color3.fromRGB(170, 125, 45),
})
Config.SKIN_TRIM = TRIM
-- A themed weapon skin's effects (Skins.weaponLook, 0.10.16.0): its projectiles, tracers, beams and the melee swing
-- arc take the theme's brass swap colour, and its hits burst `hitCount` of the theme's particles (in place of the
-- enemy's spark) at up to `hitSpeed` studs a second. The arc trails the blade for `arcTime` seconds after each strike.
Config.THEME_WEAPON = table.freeze({ hitCount = 8, hitSpeed = 14, hitSize = 2.4, arcLifetime = 0.16, arcTime = 0.18 })
-- Mastery skins (0.4.13.0, provisional, for the user's review): every form with a model gets a Silver skin at
-- `stars` 3 and a Gold one at 5: its trims turned silver or gold and every other part tinted toward it.
Config.MASTERY_SKINS = table.freeze({
	{
		prefix = "Silver",
		stars = 3,
		tint = { color = Color3.fromRGB(215, 225, 240), amount = 0.35 },
		-- Forms whose own colour is no trim colour and already near the recipe's (Cosmetic review 3/4, user
		-- 2026-11-18: the yellow Boomerang looked unskinned): their body takes `main`.
		forms = { Boomerang = { main = Color3.fromRGB(200, 205, 215), mainMaterial = Enum.Material.Metal } },
		swaps = {
			{ from = TRIM.brass, to = Color3.fromRGB(205, 210, 220), material = Enum.Material.Metal },
			{ from = TRIM.wood, to = Color3.fromRGB(200, 180, 150) },
			{ from = TRIM.darkWood, to = Color3.fromRGB(120, 105, 95) },
		},
	},
	{
		prefix = "Gold",
		stars = 5,
		tint = { color = Color3.fromRGB(255, 200, 70), amount = 0.4 },
		forms = { Boomerang = { main = Color3.fromRGB(190, 120, 20), mainMaterial = Enum.Material.Foil } },
		swaps = {
			{ from = TRIM.brass, to = Color3.fromRGB(255, 205, 60), material = Enum.Material.Foil },
			{ from = TRIM.iron, to = Color3.fromRGB(200, 150, 40), material = Enum.Material.Metal },
			{ from = TRIM.steel, to = Color3.fromRGB(255, 225, 120), material = Enum.Material.Metal },
			{ from = TRIM.wood, to = Color3.fromRGB(245, 240, 225), material = Enum.Material.Marble },
			{ from = TRIM.darkWood, to = Color3.fromRGB(215, 205, 185), material = Enum.Material.Marble },
		},
	},
} :: {
	{
		prefix: string,
		stars: number,
		tint: Types.SkinTint,
		forms: { [string]: { main: Color3, mainMaterial: Enum.Material } }?,
		swaps: { Types.ColorSwap },
	}
})
-- Cosmetic particles (Types.SkinParticle; Skins, Effects, the Core), looks provisional (0.4.17.0). Kept sparse:
-- every placed trap may give them off.
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
Config.SKIN_PARTICLES = table.freeze({
	Snow = {
		texture = SPARKLE,
		colors = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(190, 230, 255) },
		size = 0.3,
		rate = 4,
		lifetime = 1.6,
		speed = 0.5,
		rise = -1.5,
		light = 0.6,
	},
	Embers = {
		texture = "rbxasset://textures/particles/fire_main.dds",
		colors = { Color3.fromRGB(255, 170, 60), Color3.fromRGB(255, 90, 30) },
		size = 0.25,
		rate = 5,
		lifetime = 1.2,
		speed = 0.6,
		rise = 3,
		light = 1,
	},
	-- Storm's falling rain (C3, 2026-11-15: was electric sparks, too close to Shock's Static).
	Rain = {
		texture = SPARKLE,
		colors = { Color3.fromRGB(150, 185, 230), Color3.fromRGB(215, 225, 240) },
		size = 0.2,
		rate = 6,
		lifetime = 0.6,
		speed = 0.2,
		rise = -5,
		light = 0.3,
	},
	Wisps = {
		texture = SPARKLE,
		colors = { Color3.fromRGB(200, 220, 255), Color3.fromRGB(150, 140, 230) },
		size = 0.35,
		rate = 3,
		lifetime = 2,
		speed = 0.2,
		rise = 0.8,
		light = 0.8,
	},
	-- Champion's: a pixie dust of gold glitter drifting down off it (Cosmetic review, user 2026-11-18: evident).
	Sparkle = {
		texture = SPARKLE,
		surface = true,
		colors = { Color3.fromRGB(255, 220, 110), Color3.fromRGB(255, 255, 235) },
		size = 0.7,
		rate = 14,
		lifetime = 2,
		speed = 1,
		rise = -1.5,
		light = 1,
	},
	-- Starforged's (the daily box set): slow twinkling star-white and pale blue stars.
	Stars = {
		texture = SPARKLE,
		surface = true,
		colors = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(160, 195, 255) },
		size = 0.5,
		rate = 8,
		lifetime = 2.2,
		speed = 0.15,
		rise = 0.3,
		light = 1,
	},
	Leaves = {
		texture = SPARKLE,
		colors = { Color3.fromRGB(140, 210, 80), Color3.fromRGB(70, 140, 50) },
		size = 0.3,
		rate = 3,
		lifetime = 1.8,
		speed = 0.4,
		rise = -0.8,
		light = 0.2,
	},
	Bubbles = {
		texture = SPARKLE,
		colors = { Color3.fromRGB(200, 240, 255), Color3.fromRGB(90, 180, 240) },
		size = 0.3,
		rate = 4,
		lifetime = 1.4,
		speed = 0.3,
		rise = 1.5,
		light = 0.3,
	},
	Drips = {
		texture = SPARKLE,
		colors = { Color3.fromRGB(40, 35, 35), Color3.fromRGB(15, 12, 12) },
		size = 0.25,
		rate = 3,
		lifetime = 0.8,
		speed = 0.2,
		rise = -3,
		light = 0,
	},
	Flakes = {
		texture = SPARKLE,
		colors = { Color3.fromRGB(200, 110, 50), Color3.fromRGB(120, 60, 35) },
		size = 0.25,
		rate = 3,
		lifetime = 1.4,
		speed = 0.4,
		rise = -1,
		light = 0,
	},
	Static = {
		texture = SPARKLE,
		colors = { Color3.fromRGB(140, 245, 255), Color3.fromRGB(240, 255, 255) },
		size = 0.3,
		rate = 6,
		lifetime = 0.25,
		speed = 5,
		rise = 0,
		light = 1,
	},
	Steam = {
		texture = "rbxasset://textures/particles/smoke_main.dds",
		colors = { Color3.fromRGB(255, 245, 240), Color3.fromRGB(255, 210, 200) },
		size = 0.6,
		rate = 3,
		lifetime = 1.5,
		speed = 0.4,
		rise = 2,
		light = 0.2,
	},
} :: { [string]: Types.SkinParticle })
-- Cosmetic themes (user 2026-11-04), each after a status, sold in the Shop (Config.PRODUCTS): every weapon and trap
-- with a model gets a skin ("FrostArrowTower"), plus a confetti ("FrostConfetti") and a Core skin ("FrostCore").
-- Looks provisional. Thorn, Tide, Tar, Rust, Shock and Scald added in 0.4.17.2.
Config.COSMETIC_THEMES = table.freeze({
	Frost = {
		name = "Frost",
		status = "Frozen",
		order = 1,
		main = Color3.fromRGB(170, 215, 240),
		mainMaterial = Enum.Material.Ice,
		swaps = {
			{ from = TRIM.brass, to = Color3.fromRGB(225, 245, 255), material = Enum.Material.Glass },
			{ from = TRIM.iron, to = Color3.fromRGB(90, 130, 175), material = Enum.Material.Metal },
			{ from = TRIM.steel, to = Color3.fromRGB(235, 250, 255), material = Enum.Material.Ice },
			{ from = TRIM.wood, to = Color3.fromRGB(195, 225, 245), material = Enum.Material.Ice },
			{ from = TRIM.darkWood, to = Color3.fromRGB(120, 160, 200) },
		},
		tint = { color = Color3.fromRGB(190, 230, 255), amount = 0.45 },
		particle = "Snow",
		confetti = {
			Color3.fromRGB(255, 255, 255),
			Color3.fromRGB(170, 225, 255),
			Color3.fromRGB(110, 180, 240),
			Color3.fromRGB(215, 240, 255),
		},
		core = { color = Color3.fromRGB(160, 220, 255), material = Enum.Material.Ice },
	},
	Ember = {
		name = "Ember",
		status = "Burning",
		order = 2,
		main = Color3.fromRGB(60, 45, 40),
		mainMaterial = Enum.Material.Basalt,
		swaps = {
			{ from = TRIM.brass, to = Color3.fromRGB(255, 120, 30), material = Enum.Material.Neon },
			{ from = TRIM.iron, to = Color3.fromRGB(45, 35, 35), material = Enum.Material.Basalt },
			{ from = TRIM.steel, to = Color3.fromRGB(255, 170, 80), material = Enum.Material.Metal },
			{ from = TRIM.wood, to = Color3.fromRGB(95, 50, 35), material = Enum.Material.CrackedLava },
			{ from = TRIM.darkWood, to = Color3.fromRGB(45, 30, 25) },
		},
		tint = { color = Color3.fromRGB(255, 110, 40), amount = 0.25 },
		particle = "Embers",
		confetti = {
			Color3.fromRGB(255, 200, 60),
			Color3.fromRGB(255, 120, 30),
			Color3.fromRGB(220, 50, 30),
			Color3.fromRGB(90, 50, 40),
		},
		core = { color = Color3.fromRGB(255, 110, 30), material = Enum.Material.CrackedLava },
	},
	-- Rain blue and storm-cloud grey (C3, 2026-11-15), so it reads apart from Shock's cyan.
	Storm = {
		name = "Storm",
		status = "Electrocuted",
		order = 3,
		main = Color3.fromRGB(95, 105, 120),
		mainMaterial = Enum.Material.Slate,
		swaps = {
			{ from = TRIM.brass, to = Color3.fromRGB(110, 160, 220), material = Enum.Material.Glass },
			{ from = TRIM.iron, to = Color3.fromRGB(60, 65, 75), material = Enum.Material.Metal },
			{ from = TRIM.steel, to = Color3.fromRGB(205, 212, 222), material = Enum.Material.Metal },
			{ from = TRIM.wood, to = Color3.fromRGB(120, 128, 140), material = Enum.Material.Slate },
			{ from = TRIM.darkWood, to = Color3.fromRGB(72, 78, 90) },
		},
		-- 0.45 (Cosmetic review 3/4): at 0.3 it barely changed forms not in the form colour (Rain Cloud, Tiles).
		tint = { color = Color3.fromRGB(130, 145, 170), amount = 0.45 },
		particle = "Rain",
		confetti = {
			Color3.fromRGB(110, 160, 220),
			Color3.fromRGB(215, 225, 240),
			Color3.fromRGB(140, 150, 165),
			Color3.fromRGB(70, 78, 92),
		},
		core = { color = Color3.fromRGB(95, 110, 140), material = Enum.Material.Slate },
	},
	Thorn = {
		name = "Thorn",
		status = "Rooted",
		order = 4,
		main = Color3.fromRGB(95, 70, 45),
		mainMaterial = Enum.Material.Wood,
		swaps = {
			{ from = TRIM.brass, to = Color3.fromRGB(120, 200, 70), material = Enum.Material.Grass },
			{ from = TRIM.iron, to = Color3.fromRGB(60, 45, 30), material = Enum.Material.Wood },
			{ from = TRIM.steel, to = Color3.fromRGB(210, 220, 160), material = Enum.Material.Wood },
			{ from = TRIM.wood, to = Color3.fromRGB(90, 120, 55), material = Enum.Material.Grass },
			{ from = TRIM.darkWood, to = Color3.fromRGB(55, 70, 35) },
		},
		tint = { color = Color3.fromRGB(105, 75, 45), amount = 0.35 },
		particle = "Leaves",
		confetti = {
			Color3.fromRGB(140, 210, 80),
			Color3.fromRGB(70, 140, 50),
			Color3.fromRGB(110, 80, 45),
			Color3.fromRGB(200, 230, 120),
		},
		core = { color = Color3.fromRGB(90, 170, 60), material = Enum.Material.Grass },
	},
	Tide = {
		name = "Tide",
		status = "Wet",
		order = 5,
		main = Color3.fromRGB(40, 110, 160),
		mainMaterial = Enum.Material.SmoothPlastic,
		swaps = {
			{ from = TRIM.brass, to = Color3.fromRGB(120, 230, 255), material = Enum.Material.Glass },
			{ from = TRIM.iron, to = Color3.fromRGB(25, 60, 100), material = Enum.Material.Metal },
			{ from = TRIM.steel, to = Color3.fromRGB(220, 245, 255), material = Enum.Material.Glass },
			{ from = TRIM.wood, to = Color3.fromRGB(60, 140, 180), material = Enum.Material.SmoothPlastic },
			{ from = TRIM.darkWood, to = Color3.fromRGB(30, 80, 120) },
		},
		tint = { color = Color3.fromRGB(60, 160, 230), amount = 0.35 },
		particle = "Bubbles",
		confetti = {
			Color3.fromRGB(220, 245, 255),
			Color3.fromRGB(120, 210, 250),
			Color3.fromRGB(40, 130, 200),
			Color3.fromRGB(20, 70, 130),
		},
		core = { color = Color3.fromRGB(20, 75, 160), material = Enum.Material.Glass },
	},
	Tar = {
		name = "Tar",
		status = "Tarred",
		order = 6,
		main = Color3.fromRGB(35, 32, 32),
		mainMaterial = Enum.Material.Asphalt,
		swaps = {
			{ from = TRIM.brass, to = Color3.fromRGB(210, 140, 45), material = Enum.Material.Glass },
			{ from = TRIM.iron, to = Color3.fromRGB(20, 20, 22), material = Enum.Material.Asphalt },
			{ from = TRIM.steel, to = Color3.fromRGB(110, 100, 90), material = Enum.Material.Metal },
			{ from = TRIM.wood, to = Color3.fromRGB(50, 42, 38), material = Enum.Material.Asphalt },
			{ from = TRIM.darkWood, to = Color3.fromRGB(28, 24, 24) },
		},
		tint = { color = Color3.fromRGB(30, 25, 25), amount = 0.4 },
		particle = "Drips",
		confetti = {
			Color3.fromRGB(30, 28, 28),
			Color3.fromRGB(70, 60, 55),
			Color3.fromRGB(210, 140, 45),
			Color3.fromRGB(15, 12, 12),
		},
		core = { color = Color3.fromRGB(60, 45, 35), material = Enum.Material.Glass },
	},
	Rust = {
		name = "Rust",
		status = "Rusted",
		order = 7,
		main = Color3.fromRGB(150, 75, 40),
		mainMaterial = Enum.Material.CorrodedMetal,
		swaps = {
			{ from = TRIM.brass, to = Color3.fromRGB(200, 110, 50), material = Enum.Material.CorrodedMetal },
			{ from = TRIM.iron, to = Color3.fromRGB(95, 55, 40), material = Enum.Material.CorrodedMetal },
			{ from = TRIM.steel, to = Color3.fromRGB(170, 120, 90), material = Enum.Material.Metal },
			{ from = TRIM.wood, to = Color3.fromRGB(120, 70, 45), material = Enum.Material.CorrodedMetal },
			{ from = TRIM.darkWood, to = Color3.fromRGB(80, 45, 30) },
		},
		tint = { color = Color3.fromRGB(180, 90, 40), amount = 0.35 },
		particle = "Flakes",
		confetti = {
			Color3.fromRGB(200, 110, 50),
			Color3.fromRGB(150, 75, 40),
			Color3.fromRGB(95, 55, 40),
			Color3.fromRGB(220, 160, 110),
		},
		core = { color = Color3.fromRGB(170, 85, 40), material = Enum.Material.CorrodedMetal },
	},
	Shock = {
		name = "Shock",
		status = "Shocked",
		order = 8,
		main = Color3.fromRGB(40, 50, 70),
		mainMaterial = Enum.Material.Metal,
		swaps = {
			{ from = TRIM.brass, to = Color3.fromRGB(90, 240, 255), material = Enum.Material.Neon },
			{ from = TRIM.iron, to = Color3.fromRGB(35, 40, 55), material = Enum.Material.DiamondPlate },
			{ from = TRIM.steel, to = Color3.fromRGB(220, 250, 255), material = Enum.Material.Metal },
			{ from = TRIM.wood, to = Color3.fromRGB(60, 75, 100), material = Enum.Material.Metal },
			{ from = TRIM.darkWood, to = Color3.fromRGB(40, 50, 70) },
		},
		tint = { color = Color3.fromRGB(90, 200, 255), amount = 0.25 },
		particle = "Static",
		confetti = {
			Color3.fromRGB(140, 245, 255),
			Color3.fromRGB(240, 255, 255),
			Color3.fromRGB(60, 170, 230),
			Color3.fromRGB(40, 50, 70),
		},
		core = { color = Color3.fromRGB(100, 240, 255), material = Enum.Material.Neon },
	},
	-- Pink and cream, scalded skin and steam (Cosmetic review 2/4), so it reads apart from Rust.
	Scald = {
		name = "Scald",
		status = "Scalded",
		order = 9,
		main = Color3.fromRGB(225, 135, 135),
		mainMaterial = Enum.Material.SmoothPlastic,
		swaps = {
			{ from = TRIM.brass, to = Color3.fromRGB(255, 225, 205), material = Enum.Material.SmoothPlastic },
			{ from = TRIM.iron, to = Color3.fromRGB(165, 75, 90), material = Enum.Material.Metal },
			{ from = TRIM.steel, to = Color3.fromRGB(255, 230, 220), material = Enum.Material.SmoothPlastic },
			{ from = TRIM.wood, to = Color3.fromRGB(235, 165, 160), material = Enum.Material.SmoothPlastic },
			{ from = TRIM.darkWood, to = Color3.fromRGB(150, 75, 85) },
		},
		tint = { color = Color3.fromRGB(255, 150, 150), amount = 0.25 },
		particle = "Steam",
		confetti = {
			Color3.fromRGB(255, 240, 235),
			Color3.fromRGB(255, 165, 160),
			Color3.fromRGB(225, 95, 115),
			Color3.fromRGB(255, 215, 190),
		},
		core = { color = Color3.fromRGB(255, 165, 165), material = Enum.Material.Glass },
	},
	-- The Tumble Pass's (Config.TUMBLE_PASS): not sold, earned on its paid track (and its confetti on the free one).
	Hush = {
		name = "Hush",
		status = "Hushed",
		order = 101,
		tumblePass = true,
		main = Color3.fromRGB(70, 60, 110),
		mainMaterial = Enum.Material.Slate,
		swaps = {
			{ from = TRIM.brass, to = Color3.fromRGB(85, 80, 215), material = Enum.Material.Neon },
			{ from = TRIM.iron, to = Color3.fromRGB(45, 40, 70), material = Enum.Material.Metal },
			{ from = TRIM.steel, to = Color3.fromRGB(170, 160, 220), material = Enum.Material.Metal },
			{ from = TRIM.wood, to = Color3.fromRGB(95, 85, 140), material = Enum.Material.Slate },
			{ from = TRIM.darkWood, to = Color3.fromRGB(55, 50, 85) },
		},
		tint = { color = Color3.fromRGB(150, 140, 220), amount = 0.3 },
		particle = "Wisps",
		confetti = {
			Color3.fromRGB(200, 220, 255),
			Color3.fromRGB(150, 140, 220),
			Color3.fromRGB(90, 80, 150),
			Color3.fromRGB(245, 245, 255),
		},
		core = { color = Color3.fromRGB(80, 75, 205), material = Enum.Material.Neon },
	},
} :: { [string]: Types.CosmeticTheme })
-- What each theme sells (Config.PRODUCTS "<Theme><suffix>", CosmeticRules.productItems): the theme's cosmetics of
-- `kinds`, in Shop order. The Bundle is all of them; the Core and Trap Skins sell only in it (launch manifest, 2026-11-17).
Config.THEME_PRODUCTS = table.freeze({
	{ suffix = "Bundle", name = "Bundle", kinds = { "Confetti", "CoreSkin", "WeaponSkin", "TrapSkin" } },
	{ suffix = "Confetti", name = "Confetti", kinds = { "Confetti" } },
	{ suffix = "Weapons", name = "Weapon Skins", kinds = { "WeaponSkin" } },
} :: { { suffix: string, name: string, kinds: { Types.CosmeticKind } } })
-- Champion skins (user 2026-11-04): every form with a model gets one, its trims glowing gold and a sparkle, owned
-- once that form has `kills` lifetime kills. Looks provisional.
Config.CHAMPION = table.freeze({
	kills = 1000,
	particle = "Sparkle",
	swaps = {
		{ from = TRIM.brass, to = Color3.fromRGB(255, 215, 90), material = Enum.Material.Neon },
		{ from = TRIM.steel, to = Color3.fromRGB(255, 250, 235), material = Enum.Material.Metal },
	} :: { Types.ColorSwap },
})
-- Cosmetics, by CosmeticId (Types.Cosmetic). The reward track's (looks provisional, 0.4.13.0), the achievements'
-- plus the generated mastery, Champion and theme skins ("SilverArrowTower", "ChampionWarHammer",
-- "FrostSpringPad") and theme confetti and Core skins. The Unarmed fists have no model, so no skins.
-- The Cog Shelf (C1, user 2026-11-16; Common.CogShelf): the Shop's tab selling cosmetics for Cogs, a lasting Cog sink.
-- Hidden since 0.10.19.0 (`on` false; user 2026-11-17: sold cosmetics are Robux only, the stock is Cogs' late sink;
-- the code stays so it can reopen): the tab shows only the title effects, and nothing has a Cog price. When on, every
-- sold theme's Confetti and Core skin (also sold for Robux, Config.THEME_PRODUCTS) at these prices, set with the
-- economy sim (tests/Economy.luau, 0.9.36.0: a Confetti about 20 late runs, a Core about 33); weapon and trap skins
-- stay Robux. Provisional.
Config.COG_SHELF = table.freeze({ on = false, confetti = 3000, core = 5000 })
-- Title effects (user 2026-11-16): how the worn title is drawn over your head (TitleLook), any owned title. Titles
-- stay earned, their look is earned or bought: each is the cosmetic "Title<id>" (kind TitleLook, slot Title). The
-- four plain colours are account level track rewards (Config.REWARD_TRACK, 2026-11-18), the rest are sold for Robux
-- as the product "Title<id>" (`robux`: Config.PRODUCTS), in the Shop's Title Effects tab. Prices in PENDING.
Config.TITLE_LOOKS =
	table.freeze({
		{ id = "Crimson", name = "Crimson", look = { color = Color3.fromRGB(240, 80, 70) } },
		{ id = "Sky", name = "Sky", look = { color = Color3.fromRGB(120, 195, 255) } },
		{ id = "Mint", name = "Mint", look = { color = Color3.fromRGB(110, 230, 150) } },
		{ id = "Violet", name = "Violet", look = { color = Color3.fromRGB(190, 130, 255) } },
		{
			id = "Sunset",
			name = "Sunset",
			robux = true,
			look = {
				gradient = { Color3.fromRGB(255, 205, 70), Color3.fromRGB(255, 120, 60), Color3.fromRGB(240, 80, 160) },
			},
		},
		{
			id = "Lagoon",
			name = "Lagoon",
			robux = true,
			look = { gradient = { Color3.fromRGB(90, 245, 210), Color3.fromRGB(70, 145, 255) } },
		},
		{
			id = "Royal",
			name = "Royal",
			robux = true,
			look = { gradient = { Color3.fromRGB(255, 220, 100), Color3.fromRGB(175, 95, 255) } },
		},
		{
			id = "Lantern",
			name = "Lantern Glow",
			robux = true,
			look = { color = Color3.fromRGB(255, 248, 225), glow = Color3.fromRGB(255, 160, 50) },
		},
		{
			id = "Shimmer",
			name = "Shimmer",
			robux = true,
			-- Champagne, so it isn't the default brass between glints (Cosmetic review 3/4).
			look = { color = Color3.fromRGB(255, 240, 175), motion = "Shimmer" },
		},
		{ id = "Rainbow", name = "Rainbow", robux = true, look = { motion = "Rainbow" } },
	} :: { { id: string, name: string, cogs: number?, robux: boolean?, look: Types.TitleStyle } })
Config.COSMETICS = table.freeze((function()
	local cosmetics: { [string]: Types.Cosmetic } = {
		BrassConfetti = {
			name = "Brass Confetti",
			kind = "Confetti",
			colors = {
				Color3.fromRGB(230, 190, 70),
				Color3.fromRGB(200, 120, 60),
				Color3.fromRGB(160, 100, 45),
				Color3.fromRGB(245, 230, 190),
			},
		},
		StarConfetti = {
			name = "Star Confetti",
			kind = "Confetti",
			glow = true,
			colors = { Color3.fromRGB(255, 255, 245), Color3.fromRGB(255, 230, 140), Color3.fromRGB(140, 210, 255) },
		},
		CopperCrossbow = {
			name = "Copper Crossbow",
			kind = "WeaponSkin",
			form = "RepeaterCrossbow",
			main = Color3.fromRGB(200, 120, 60),
			mainMaterial = Enum.Material.Metal,
			swaps = {
				{ from = TRIM.brass, to = Color3.fromRGB(90, 175, 150), material = Enum.Material.Metal },
				{ from = TRIM.wood, to = Color3.fromRGB(70, 45, 35) },
				{ from = TRIM.darkWood, to = Color3.fromRGB(45, 30, 25) },
			} :: { Types.ColorSwap },
		},
		RunicHammer = {
			name = "Runic Hammer",
			kind = "WeaponSkin",
			form = "WarHammer",
			main = Color3.fromRGB(80, 60, 150),
			swaps = { { from = TRIM.brass, to = Color3.fromRGB(40, 170, 255), material = Enum.Material.Neon } },
		},
		MossySpringPad = {
			name = "Mossy Spring Pad",
			kind = "TrapSkin",
			form = "SpringPad",
			main = Color3.fromRGB(110, 155, 60),
			mainMaterial = Enum.Material.Grass,
			swaps = {
				{ from = TRIM.darkWood, to = Color3.fromRGB(75, 90, 50), material = Enum.Material.Wood },
				{ from = TRIM.brass, to = Color3.fromRGB(160, 160, 140), material = Enum.Material.Slate },
			} :: { Types.ColorSwap },
		},
		VipConfetti = {
			name = "VIP Confetti",
			kind = "Confetti",
			pass = "Vip",
			glow = true,
			colors = {
				Color3.fromRGB(255, 200, 40),
				Color3.fromRGB(255, 235, 130),
				Color3.fromRGB(190, 140, 20),
				Color3.fromRGB(255, 250, 225),
			},
		},
		GildedCore = {
			name = "Gilded Core",
			kind = "CoreSkin",
			core = { color = Color3.fromRGB(255, 205, 80), material = Enum.Material.Neon },
		},
		-- The Starter Pack's (Config.STARTER_PACK; `product` keeps it through a test wipe).
		StarterConfetti = {
			name = "Starter Confetti",
			kind = "Confetti",
			product = "StarterPack",
			colors = {
				Color3.fromRGB(90, 200, 120),
				Color3.fromRGB(240, 200, 80),
				Color3.fromRGB(70, 160, 220),
				Color3.fromRGB(250, 245, 230),
			},
		},
		-- The big achievements' (user 2026-11-04: free ones to aim for).
		ChampionConfetti = {
			name = "Champion Confetti",
			kind = "Confetti",
			achievement = "Kills10000",
			glow = true,
			particle = "Sparkle",
			colors = {
				Color3.fromRGB(255, 215, 90),
				Color3.fromRGB(255, 255, 240),
				Color3.fromRGB(200, 60, 60),
				Color3.fromRGB(60, 90, 200),
			},
		},
		ChampionCore = {
			name = "Champion Core",
			kind = "CoreSkin",
			achievement = "Wins50",
			particle = "Sparkle",
			-- Glass, not Neon: Neon cream rendered plain white and hid the pixie dust (Cosmetic review 3/4).
			core = { color = Color3.fromRGB(255, 240, 205), material = Enum.Material.Glass },
		},
		-- The daily box's (Config.DAILY_BOX.set, user 2026-11-15): box-only, finished piece by piece (`box` pieces).
		-- Starforged (Cosmetic review, user 2026-11-18; was Clockwork, too close to the clockwork default look; the ids
		-- stay so saves keep them): midnight blue metal, silver trim, star-white glow, twinkling stars.
		ClockworkConfetti = {
			name = "Starforged Confetti",
			kind = "Confetti",
			box = 5,
			-- Not glowing, so the midnight blue reads (glow washes it pale); its stars give the shine.
			particle = "Stars",
			colors = {
				Color3.fromRGB(30, 40, 110),
				Color3.fromRGB(60, 85, 200),
				Color3.fromRGB(200, 210, 225),
				Color3.fromRGB(250, 252, 255),
			},
		},
		ClockworkCore = {
			name = "Starforged Core",
			kind = "CoreSkin",
			box = 8,
			particle = "Stars",
			core = { color = Color3.fromRGB(30, 35, 85), material = Enum.Material.Glass },
		},
		ClockworkFlail = {
			name = "Starforged Flail",
			kind = "WeaponSkin",
			form = "Flail",
			box = 12,
			particle = "Stars",
			main = Color3.fromRGB(35, 45, 100),
			mainMaterial = Enum.Material.Metal,
			swaps = {
				{ from = TRIM.brass, to = Color3.fromRGB(230, 240, 255), material = Enum.Material.Neon },
				{ from = TRIM.steel, to = Color3.fromRGB(200, 210, 225), material = Enum.Material.Metal },
				{ from = TRIM.iron, to = Color3.fromRGB(45, 50, 80), material = Enum.Material.Metal },
				{ from = TRIM.wood, to = Color3.fromRGB(30, 30, 60) },
				{ from = TRIM.darkWood, to = Color3.fromRGB(20, 20, 45) },
			} :: { Types.ColorSwap },
		},
	}
	local function addSkins(form: string, stats: { displayName: string }, kind: Types.CosmeticKind)
		for _, skin in Config.MASTERY_SKINS do
			local own = skin.forms and skin.forms[form]
			cosmetics[skin.prefix .. form] = {
				name = `{skin.prefix} {stats.displayName}`,
				kind = kind,
				form = form,
				stars = skin.stars,
				main = own and own.main,
				mainMaterial = own and own.mainMaterial,
				swaps = skin.swaps,
				tint = skin.tint,
			}
		end
		cosmetics[`Champion{form}`] = {
			name = `Champion {stats.displayName}`,
			kind = kind,
			form = form,
			kills = Config.CHAMPION.kills,
			swaps = Config.CHAMPION.swaps,
			particle = Config.CHAMPION.particle,
		}
		for themeId, theme in Config.COSMETIC_THEMES do
			cosmetics[themeId .. form] = {
				-- "Frost Arrow Tower", but "Frost Gargoyle (Frost)" where the form already has the theme's name.
				name = if string.find(stats.displayName, theme.name, 1, true) == 1
					then `{stats.displayName} ({theme.name})`
					else `{theme.name} {stats.displayName}`,
				kind = kind,
				form = form,
				theme = themeId,
				tumblePass = theme.tumblePass,
				main = theme.main,
				mainMaterial = theme.mainMaterial,
				swaps = theme.swaps,
				tint = theme.tint,
				particle = theme.particle,
			}
		end
	end
	for themeId, theme in Config.COSMETIC_THEMES do
		cosmetics[`{themeId}Confetti`] = {
			name = `{theme.name} Confetti`,
			kind = "Confetti",
			theme = themeId,
			tumblePass = theme.tumblePass,
			cogs = if theme.tumblePass or not Config.COG_SHELF.on then nil else Config.COG_SHELF.confetti,
			glow = true,
			particle = theme.particle,
			colors = theme.confetti,
		}
		cosmetics[`{themeId}Core`] = {
			name = `{theme.name} Core`,
			kind = "CoreSkin",
			theme = themeId,
			tumblePass = theme.tumblePass,
			cogs = if theme.tumblePass or not Config.COG_SHELF.on then nil else Config.COG_SHELF.core,
			particle = theme.particle,
			core = theme.core,
		}
	end
	for _, entry in Config.TITLE_LOOKS do
		local id = `Title{entry.id}`
		cosmetics[id] = {
			name = entry.name,
			kind = "TitleLook",
			cogs = if Config.COG_SHELF.on then entry.cogs else nil,
			product = if entry.robux then id else nil,
			look = entry.look,
		}
	end
	for id, stats in Config.DEFENSES do
		addSkins(id, stats, "TrapSkin")
	end
	for id, stats in Config.WEAPONS do
		if Config.WEAPON_FRAMEWORKS[stats.framework].model ~= "Fists" then
			addSkins(id, stats, "WeaponSkin")
		end
	end
	for _, emote in Config.EMOTES do
		cosmetics[`Emote{emote.id}`] = {
			name = emote.name,
			kind = "Emote",
			emote = emote.id,
			free = emote.free,
			tumblePass = emote.tumblePass,
			product = if emote.free or emote.tumblePass then nil else `Emote{emote.id}`,
		}
	end
	for _, cosmetic in cosmetics do
		table.freeze(cosmetic)
	end
	return cosmetics
end)() :: { [string]: Types.Cosmetic })
-- The account level reward track: what reaching each level pays (Cogs, a TitleId, a CosmeticId). Provisional
-- (2026-11-03, for the user's review): 50 Cogs a level, 150 every 5th, a title or cosmetic every few levels; the four
-- plain title effects (Config.TITLE_LOOKS) on 7, 12, 17 and 23 (user 2026-11-18).
Config.REWARD_TRACK = table.freeze((function()
	local special: { [number]: { title: string?, cosmetic: string? } } = {
		[3] = { cosmetic = "BrassConfetti" },
		[5] = { title = "Apprentice" },
		[7] = { cosmetic = "TitleCrimson" },
		[8] = { cosmetic = "CopperCrossbow" },
		[10] = { title = "Defender" },
		[12] = { cosmetic = "TitleSky" },
		[13] = { cosmetic = "MossySpringPad" },
		[15] = { title = "Tumbler" },
		[17] = { cosmetic = "TitleMint" },
		[18] = { cosmetic = "StarConfetti" },
		[20] = { title = "Veteran" },
		[23] = { cosmetic = "TitleViolet" },
		[25] = { cosmetic = "GildedCore" },
		[28] = { cosmetic = "RunicHammer" },
		[30] = { title = "Tinker" },
	}
	local track = {}
	for level = 1, 30 do
		local extra = special[level]
		track[level] = table.freeze({
			cogs = if level % 5 == 0 then 150 else 50,
			title = extra and extra.title,
			cosmetic = extra and extra.cosmetic,
		})
	end
	return track
end)() :: { { cogs: number, title: string?, cosmetic: string? } })
-- Cogs each run pays (AccountRules.cogs), banked with the account XP: a won run `wave` for each wave the player was
-- there to clear and `win` more; any other a flat `loss` from ACCOUNT_LEVEL.lossWaves waves (Cogs stay flat; account
-- XP pays a lost run's waves since 0.6.20.0). Provisional: a 10-wave
-- win is 100 Cogs.
Config.RUN_COGS = table.freeze({ wave = 5, win = 50, loss = 25 })
-- Daily goals and the login streak (DailyRules, DESIGN: Saved progression): each UTC day each player gets their own
-- `goals` goals from DAILY_GOALS, and playing on consecutive days pays `streak`, by the streak's day, cycling after
-- the last. When a player reaches a goal, each teammate in the match gets `helper`, up to `perDay` a day (user
-- 2026-11-03: a reason to help). Provisional: the 3 goals take about 2 runs and pay about one win's Cogs; a full
-- week's streak pays 450 Cogs.
Config.DAILY = table.freeze({
	goals = 3,
	-- What the day's form goal (DailyRules.formGoal: win a run with a kill by a form) pays (user 2026-11-12).
	formGoal = table.freeze({ cogs = 70, xp = 140 }),
	helper = table.freeze({ cogs = 15, xp = 25, perDay = 5 }),
	streak = table.freeze({
		table.freeze({ cogs = 25, xp = 50 }),
		table.freeze({ cogs = 25, xp = 50 }),
		table.freeze({ cogs = 50, xp = 75 }),
		table.freeze({ cogs = 50, xp = 75 }),
		table.freeze({ cogs = 75, xp = 100 }),
		table.freeze({ cogs = 75, xp = 100 }),
		table.freeze({ cogs = 150, xp = 200 }),
	}) :: { { cogs: number, xp: number } },
})
-- The daily goal pool: reach `goal` on run counter `stat` (AchievementRules.RUN_STATS) over the day's runs to earn
-- `cogs` and `xp` account XP. Provisional (2026-11-03, for the user's review). A goal with `needs` is dealt only to
-- a player whose forms can do it (2026-11-04 review): `needs` lists ways, and a way is met when the player owns at
-- least one form of each of its lists (DailyRules.canDo). A `climb` goal (new stages) is dealt only while the player
-- has as many stages left to clear as it asks for (EmblemRules.stagesLeft).
local KNOCKERS = { "SpringPad", "BatteringRam", "SwingingLog", "WarHammer", "Spear", "Halberd", "Greatsword", "Flail" }
-- Juggles count hits from different defenses while an enemy flies, so they need a knocking trap.
local LAUNCHERS = { "SpringPad", "BatteringRam", "SwingingLog" }
-- Reactions (STATUS_COMBOS): the Storm Cloud's rain and lightning alone, or a Frozen maker with a Heavy, Fire or
-- Shock hit.
local REACTIONS = {
	{ { "RainCloud" } },
	{
		{ "FrostGargoyle", "IcicleTiles" },
		{
			"LightningSpire",
			"SpringPad",
			"BatteringRam",
			"StoneCrusher",
			"SwingingLog",
			"WarHammer",
			"Maul",
			"Flail",
			"Halberd",
			"DragonHead",
			"HotCoals",
			"LavaCauldron",
		},
	},
}
Config.DAILY_GOALS = table.freeze({
	table.freeze({ id = "Kills", text = "Defeat 200 enemies", stat = "kills", goal = 200, cogs = 40, xp = 75 }),
	table.freeze({ id = "Waves", text = "Clear 12 waves", stat = "waves", goal = 12, cogs = 40, xp = 75 }),
	table.freeze({ id = "Win", text = "Win a run", stat = "wins", goal = 1, cogs = 60, xp = 120 }),
	table.freeze({ id = "Elites", text = "Defeat 8 Elites", stat = "eliteKills", goal = 8, cogs = 40, xp = 75 }),
	table.freeze({ id = "Boss", text = "Defeat a boss", stat = "bossKills", goal = 1, cogs = 50, xp = 100 }),
	table.freeze({
		id = "Stage",
		text = "Clear a stage you haven't cleared before",
		stat = "newStages",
		goal = 1,
		cogs = 60,
		xp = 120,
		climb = true,
	}),
	table.freeze({
		id = "Pits",
		text = "Knock 30 enemies into pits",
		stat = "pitKills",
		goal = 30,
		cogs = 40,
		xp = 75,
		needs = { { KNOCKERS } },
	}),
	table.freeze({
		id = "Slams",
		text = "Slam enemies into walls 40 times",
		stat = "slams",
		goal = 40,
		cogs = 40,
		xp = 75,
		needs = { { KNOCKERS } },
	}),
	table.freeze({
		id = "Juggles",
		text = "Juggle enemies 10 times",
		stat = "juggles",
		goal = 10,
		cogs = 40,
		xp = 75,
		needs = { { LAUNCHERS } },
	}),
	table.freeze({
		id = "Combos",
		text = "Set off 30 element reactions",
		stat = "combos",
		goal = 30,
		cogs = 40,
		xp = 75,
		needs = REACTIONS,
	}),
}) :: {
	{
		id: string,
		text: string,
		stat: string,
		goal: number,
		cogs: number,
		xp: number,
		needs: { { { string } } }?,
		climb: boolean?,
	}
}
-- The Tumble Pass (TumblePassRules, Common.TumblePass, DESIGN: Monetization, Permanent pass; user 2026-11-14): one
-- permanent track, no timer and no weekly goals. Pass XP is every account XP point banked (runs, daily goals,
-- streaks); each `tierXp` of it is a tier. Reaching a tier pays its free reward, and its paid one to owners of the
-- pass (Config.PASSES.TumblePass; bought later, every tier reached pays then). Past the last tier each `tierXp` more
-- pays `bonusCogs`. New tiers are appended to the tracks later: a player already past the old end gets their rewards
-- at once (bonus Cogs already paid are kept, and the bonus starts again past the new end). Its items are
-- the Hush theme's (Season 1's track until 0.8.7.0), never sold on their own. Provisional: tier 30 after about 45
-- days of 2 runs a day.
Config.TUMBLE_PASS = table.freeze((function()
	type Tier = { cogs: number, title: string?, cosmetics: { string } }
	-- Free 50 Cogs a tier, the confetti at 10, a title at 20, 300 Cogs at 30; paid 25 Cogs a tier, the Core at 1,
	-- the Salute emote at 15, a title at 30 and every Hush weapon and trap skin spread over the rest.
	local free: { Tier } = {}
	local paid: { Tier } = {}
	for tier = 1, 30 do
		free[tier] = { cogs = if tier == 30 then 300 else 50, cosmetics = {} }
		paid[tier] = { cogs = if tier == 30 then 250 else 25, cosmetics = {} }
	end
	table.insert(free[10].cosmetics, "HushConfetti")
	free[20].title = "QuietKeeper"
	table.insert(paid[1].cosmetics, "HushCore")
	if Config.EMOTES_ON then
		table.insert(paid[15].cosmetics, "EmoteSalute")
	else
		paid[15].cogs = Config.EMOTES_OFF_SALUTE_COGS
	end
	paid[30].title = "Hushbringer"
	local skins = {}
	for id, cosmetic in Config.COSMETICS do
		if cosmetic.theme == "Hush" and (cosmetic.kind == "WeaponSkin" or cosmetic.kind == "TrapSkin") then
			table.insert(skins, id)
		end
	end
	table.sort(skins, function(a, b)
		return Config.COSMETICS[a].name < Config.COSMETICS[b].name
	end)
	local slots = {}
	for tier = 2, 29 do
		if tier ~= 15 then
			table.insert(slots, tier)
		end
	end
	for i, id in skins do
		table.insert(paid[slots[(i - 1) % #slots + 1]].cosmetics, id)
	end
	local function freeze(tiers: { Tier }): { Tier }
		for _, tier in tiers do
			table.freeze(tier.cosmetics)
			table.freeze(tier)
		end
		return table.freeze(tiers)
	end
	return {
		name = "Tumble Pass",
		theme = "Hush",
		tierXp = 1500,
		bonusCogs = 50,
		free = freeze(free),
		paid = freeze(paid),
	}
end)() :: {
	name: string,
	theme: string,
	tierXp: number,
	bonusCogs: number,
	free: { Types.PassTier },
	paid: { Types.PassTier },
})
-- Global leaderboards (Common.Leaderboards, LeaderboardRules; user 2026-11-03: data-driven, the final set picked
-- after a player survey). Each ranks one number a player's profile gives (`source`, a LeaderboardRules.SOURCES
-- key) and sits in a `category` (LEADERBOARD_CATEGORIES, the lobby board's tabs, in this order; user 2026-11-16:
-- Overall, Maps, Challenges, the last two built by the board itself). `id` names its OrderedDataStore, so renaming
-- one starts it over (the tabs' 0.9.39.0 regroup kept every id; only `name`, the tab's text, got shorter). Run boards are kept per section (LeaderboardRules.SECTIONS, a
-- run's kind; DESIGN: Board sections and friends); `allRuns` boards count every run, the same in both sections.
Config.LEADERBOARD_CATEGORIES = table.freeze({ "Overall", "Maps", "Challenges" }) :: { string }
-- The "Maps" tab's boards (LeaderboardRules.mapBoard): one set per campaign map and stage, each ranking a
-- player's best single run there by `stat` (a run's score, their own kills and damage, or a won run's seconds,
-- `lowest` first). `id` names its OrderedDataStore with the map and stage, so renaming one starts it over.
-- Read when someone shows them, at most once per LEADERBOARD.refresh.
Config.MAP_BOARDS = table.freeze({
	table.freeze({ id = "Score", name = "Best Score", stat = "score" }),
	table.freeze({ id = "Kills", name = "Kills", stat = "kills" }),
	table.freeze({ id = "Damage", name = "Damage", stat = "damage" }),
	table.freeze({ id = "Time", name = "Fastest Clear", stat = "time", lowest = true }),
}) :: { { id: string, name: string, stat: string, lowest: boolean? } }
Config.LEADERBOARDS = table.freeze({
	table.freeze({ id = "BestScore", name = "Best Score", category = "Overall", source = "bestScore" }),
	table.freeze({ id = "Wins", name = "Wins", category = "Overall", source = "wins", allRuns = true }),
	table.freeze({ id = "Kills", name = "Kills", category = "Overall", source = "kills", allRuns = true }),
	table.freeze({ id = "AccountLevel", name = "Level", category = "Overall", source = "accountLevel", allRuns = true }),
}) :: { { id: string, name: string, category: string, source: string, allRuns: boolean? } }
-- Entries each board shows, and seconds between the lobby's reads of the boards. The Friends view (Common.Leaderboards)
-- reads at most `friends` of a player's friends (those in the server, then online, then the rest), each friend's
-- bests cached `friendCache` seconds for the whole server, only while more than `readReserve` GetAsync reads are left.
Config.LEADERBOARD = table.freeze({ size = 10, refresh = 120, friends = 50, friendCache = 300, readReserve = 20 })
-- Unlocks (UnlockRules, DESIGN: Saved progression): a form that isn't `starter` is locked until bought with Cogs in
-- the lobby's unlock viewer, then it joins that player's starter pool for good. Its Cog price is its shop `price`
-- times a scale that grows with the unlocks the player already has (user 2026-11-03: quick first unlocks, then a
-- longer chase): `scales[n + 1]` with n owned (the last one past the list), rounded to the nearest `round`.
-- 0.8.1.0 (user 2026-11-14): with MAP_PRICE, owning every form and map takes about 300 runs, the top achievement
-- tiers' length (tests/Economy.luau). 0.8.2.0: the first-buy discounts (FIRST_BUY) cut about 13,000 Cogs, so the late
-- scales rose (unlocks 10-19 x6, 20 on x7, were x5) to keep everything at 245-348 runs (was 236-337). Provisional.
Config.UNLOCK_PRICE = table.freeze({
	scales = table.freeze({ 2, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 7 }) :: { number },
	round = 50,
})
-- Map prices in Cogs, one per MAP_GROUPS group (user 2026-11-14, DESIGN: Maps and progression): every campaign map
-- but the first easy one (SURVIVAL_MAPS order), which is free, is bought at its group's price, in any order. A
-- player saving for one affords a normal map after about 15-18 runs. Provisional, with UNLOCK_PRICE.
Config.MAP_PRICE = table.freeze({ Easy = 5000, Normal = 10000, Hard = 15000 }) :: { [Types.MapGroup]: number }
-- First-buy discounts (user 2026-11-14), worked out from what the player owns (no saved data): the first map bought
-- in each group (EmblemRules.mapPrice; the free easy map doesn't count) and the first weapon and the first trap
-- bought with Cogs (UnlockRules.price) cost `FIRST_BUY` of their price, rounded to UNLOCK_PRICE.round.
Config.FIRST_BUY = 0.5
-- Daily deals (user 2026-11-14; 6 at -15% and VIP +2 since 0.9.43.0, user 2026-11-16, were 2 at -30% and +1): each
-- UTC day every player gets `count` forms they don't own at `share` of their price (UnlockRules.deals: 1 weapon, then
-- traps, then more weapons once traps run short; every form left once fewer are left than that), rolled from the day
-- and their user id; the ones bought that day are saved (profile `deals`) so the roll stays put. A form shows its best
-- discount (FIRST_BUY or this); discounts never stack. VIP owners get `vip` more, any form they don't own (so it may
-- be another weapon).
Config.DEAL = table.freeze({ share = 0.85, count = 6, vip = 2 })
-- Holding the repair or upgrade key (or a card's button) while sweeping over defenses (BuildController). `access`:
-- "Free" for everyone, "Off" for no one; DefenseService.holdAccess is the one place a future product or pass plugs
-- in. `delay` seconds before a held key starts acting, `gap` between two defenses swept over, `sameGap` between two
-- actions on one defense.
Config.HOLD_MANAGE = table.freeze({ access = "Free" :: "Free" | "Off", delay = 0.3, gap = 0.25, sameGap = 0.6 })
-- Coins for each weapon or starter trap swap in the loadout menu (C) once wave 1 has started.
Config.LOADOUT_SWAP_COST = 75
-- How far (studs) a lobby player may walk from a loadout stall before its menu closes.
Config.LOADOUT_STALL_RANGE = 14

-- The shop (ShopRules; trap rentals, user 2026-11-11): a stall on the map, open in the build phase. Each build phase
-- every player gets SHOP_OFFERS trap rentals (forms they don't own and don't have in a slot) and any number of
-- rerolls: SHOP_REROLL_COST coins, plus SHOP_REROLL_STEP for each one already used that build phase. Renting one puts
-- it in a loadout slot the player picks for the rest of the run, for what placing that trap costs, at least
-- SHOP_RENT_COST coins (ShopRules.rentCost; 0.6.16.0, was a flat 100). CORE_PATCH: the team
-- may buy one a build phase, restoring `hp` Core HP for `cost` coins plus `step` for each one bought this run.
-- Buying needs the player's trusted position within SHOP_RANGE studs of the stall marker's middle (the menu closes
-- past it too).
Config.SHOP_OFFERS = 3
Config.SHOP_RENT_COST = 100
Config.SHOP_REROLL_COST = 50
Config.SHOP_REROLL_STEP = 25
Config.SHOP_RANGE = 14
Config.CORE_PATCH = table.freeze({ hp = 5, cost = 100, step = 75 })
-- Goods (ShopRules, user 2026-11-11): any of the shop's SHOP_OFFERS cards may be a good instead of a trap rental,
-- each with SHOP_GOOD_CHANCE (different goods on one roll; the Core Patch only while the Core is hurt). Potions and
-- kits go into the player's tray (TRAY_SLOTS slots, keys 7-8, tappable on the trap bar) and are used from there any
-- time in the run, also in combat. The Core Patch is used on buying, for the whole team (CORE_PATCH). A potion's
-- `heal` restores HP; its `buff` (BuffService) `lasts` one "Round" (until the current wave ends, or the next one when
-- drunk in a build phase) or the whole "Run" (the mild Enduring ones, user 2026-11-11: about 10%; once bought, the
-- shop never offers that one to the player again this run). One Round and one Run potion of a kind stack
-- (ModifierRules.groupOf), with gear and trap buffs too; a potion isn't drunk while one of its own group at least
-- as strong is active (ShopRules.useProblem). A kit's `repair` fixes
-- every damaged or broken defense of the player's ("Own") or everyone's ("Team") at once, for nothing; `barricades`
-- makes their next that many Barricades free; `autoRepair` (Auto Repair) switches AUTO_REPAIR on for the user's run.
-- `cost` in coins (CorePatch's comes from CORE_PATCH). `cogs`: the price of one for the saved stock (StockRules; nil:
-- never stocked); `stockOnly` goods come from the stock alone, never the shop's offers. Provisional.
-- The tray (user 2026-11-14): TRAY_SLOTS slots behind a toggle on the trap bar (BuildController).
Config.SHOP_GOOD_CHANCE = 0.4
Config.TRAY_SLOTS = 4
Config.GOODS = table.freeze((function()
	local goods: { [string]: Types.Good } = {
		HealingDraught = {
			displayName = "Healing Draught",
			kind = "Potion",
			order = 1,
			icon = "Draught",
			color = Color3.fromRGB(215, 70, 70),
			cost = 50,
			cogs = 50,
			heal = 50,
			text = "Restores 50 HP",
		},
		GreaterHealingDraught = {
			displayName = "Greater Healing Draught",
			kind = "Potion",
			order = 2,
			icon = "GreaterDraught",
			color = Color3.fromRGB(215, 70, 70),
			cost = 90,
			cogs = 90,
			heal = 100,
			text = "Restores all your HP",
		},
		Swiftness = {
			displayName = "Swiftness",
			kind = "Potion",
			order = 3,
			icon = "Swiftness",
			color = Color3.fromRGB(90, 190, 110),
			cost = 50,
			cogs = 50,
			buff = { kind = "Speed", value = 1.3, lasts = "Round" },
			text = "30% faster until the wave ends",
		},
		EnduringSwiftness = {
			displayName = "Enduring Swiftness",
			kind = "Potion",
			order = 4,
			icon = "EnduringSwiftness",
			color = Color3.fromRGB(90, 190, 110),
			cost = 150,
			cogs = 150,
			buff = { kind = "Speed", value = 1.1, lasts = "Run" },
			text = "10% faster for the rest of the run",
		},
		Strength = {
			displayName = "Strength",
			kind = "Potion",
			order = 5,
			icon = "Strength",
			color = Color3.fromRGB(235, 140, 50),
			cost = 70,
			cogs = 70,
			buff = { kind = "Damage", value = 1.3, lasts = "Round" },
			text = "30% more weapon damage until the wave ends",
		},
		EnduringStrength = {
			displayName = "Enduring Strength",
			kind = "Potion",
			order = 6,
			icon = "EnduringStrength",
			color = Color3.fromRGB(235, 140, 50),
			cost = 200,
			cogs = 200,
			buff = { kind = "Damage", value = 1.1, lasts = "Run" },
			text = "10% more weapon damage for the rest of the run",
		},
		IronSkin = {
			displayName = "Iron Skin",
			kind = "Potion",
			order = 7,
			icon = "IronSkin",
			color = Color3.fromRGB(150, 165, 185),
			cost = 50,
			cogs = 50,
			buff = { kind = "Resistance", value = 0.4, lasts = "Round" },
			text = "Take 40% less damage until the wave ends",
		},
		EnduringIronSkin = {
			displayName = "Enduring Iron Skin",
			kind = "Potion",
			order = 8,
			icon = "EnduringIronSkin",
			color = Color3.fromRGB(150, 165, 185),
			cost = 150,
			cogs = 150,
			buff = { kind = "Resistance", value = 0.1, lasts = "Run" },
			text = "Take 10% less damage for the rest of the run",
		},
		RepairKit = {
			displayName = "Repair Kit",
			kind = "Kit",
			order = 9,
			icon = "RepairKit",
			color = Color3.fromRGB(190, 70, 55),
			cost = 90,
			cogs = 90,
			repair = "Own",
			text = "Repairs all your damaged and broken defenses at once, free",
		},
		TeamRepairKit = {
			displayName = "Team Repair Kit",
			kind = "Kit",
			order = 10,
			icon = "TeamRepairKit",
			color = Color3.fromRGB(190, 70, 55),
			cost = 160,
			cogs = 160,
			repair = "Team",
			text = "Repairs every damaged and broken defense of the team at once, free",
		},
		BarricadeBundle = {
			displayName = "Barricade Bundle",
			kind = "Kit",
			order = 11,
			icon = "BarricadeBundle",
			color = Color3.fromRGB(196, 140, 84),
			cost = 60,
			cogs = 60,
			barricades = 5, -- 3 while Barricades were 2x2 (0.9.40.0-0.9.44.3)
			text = "Your next 5 Barricades are free",
		},
		BarricadeCrate = {
			displayName = "Barricade Crate",
			kind = "Kit",
			order = 12,
			icon = "BarricadeCrate",
			color = Color3.fromRGB(196, 140, 84),
			cost = 110,
			cogs = 110,
			barricades = 12, -- 6 while Barricades were 2x2 (0.9.40.0-0.9.44.3)
			text = "Your next 12 Barricades are free",
		},
		AutoRepair = {
			displayName = "Auto Repair",
			kind = "Kit",
			order = 13,
			icon = "AutoRepair",
			color = Color3.fromRGB(90, 160, 230),
			cost = 0,
			cogs = 150,
			stockOnly = true,
			autoRepair = true,
			text = "For the rest of the run, your defenses repair themselves as each build phase starts (repair coins still paid)",
		},
		-- The Robux helpers' free path (user 2026-11-17): `helper` gives that product's effect when used from the
		-- tray (OfferService); Second Chance is used on the defeat screen only, never from the tray.
		SpeedBoots = {
			displayName = "Speed Boots",
			kind = "Kit",
			order = 14,
			icon = "Speed",
			color = Color3.fromRGB(90, 190, 110),
			cost = 0,
			cogs = 300,
			stockOnly = true,
			helper = "SpeedBoots",
			text = "20% faster for the rest of the run",
		},
		RegenTonic = {
			displayName = "Regen Tonic",
			kind = "Kit",
			order = 15,
			icon = "Heart",
			color = Color3.fromRGB(215, 70, 70),
			cost = 0,
			cogs = 250,
			stockOnly = true,
			helper = "RegenTonic",
			text = "You heal twice as fast for the rest of the run",
		},
		Overclock = {
			displayName = "Overclock",
			kind = "Kit",
			order = 16,
			icon = "Clock",
			color = Color3.fromRGB(235, 190, 70),
			cost = 0,
			cogs = 350,
			stockOnly = true,
			helper = "Overclock",
			text = "All the team's defenses fire 43% faster for 90 s of combat",
		},
		SecondChance = {
			displayName = "Second Chance",
			kind = "Kit",
			order = 17,
			icon = "Heart",
			color = Color3.fromRGB(240, 200, 90),
			cost = 0,
			cogs = 1000,
			stockOnly = true,
			secondChance = true,
			text = "Used on the defeat screen: the whole team retries the wave",
		},
		CorePatch = {
			displayName = "Core Patch",
			kind = "Patch",
			order = 18,
			icon = "Core",
			color = Color3.fromRGB(90, 225, 245),
			cost = 0,
			text = `Restores {Config.CORE_PATCH.hp} Core HP for the whole team, once a build phase`,
		},
	}
	return goods
end)())

-- Robux developer products and game passes (Marketplace): ids only, since Managed Pricing sets the prices
-- (Products reads them). id 0 = not created yet: faked as bought in Studio, refused live. Nothing random is sold
-- for Robux (2026-11-04 review). BuyIn: Second Chance, the defeat buy-in. CoinPouch / TeamPouch: COIN_POUCH coins for the buyer / every player
-- (OfferService). SpeedBoots: SPEED_BOOTS walk speed for the run. Overclock: OVERCLOCK for the
-- team's defenses (OfferService). RegenTonic: REGEN_TONIC regen for the run. AutoRepair: AUTO_REPAIR for the buyer's
-- run, repairing at once too (OfferService, ShopService). XpBoost / PartyXpBoost: XP_BOOST for the buyer / every
-- player in the server (Common.XpBoosts). AdXpRun: a rewarded ad's reward in the lobby, AD_XP_RUN on the next run.
-- AdDailyBox: a rewarded ad's reward in the lobby, a second daily box roll (Common.DailyBox). UnlockSmall / UnlockMedium / UnlockLarge: Robux unlocks (ROBUX_UNLOCK), a locked form for good, picked just
-- before the prompt (Common.RobuxUnlocks): from the loadout menu, a stall or the end screen's Keep It.
-- StarterPack: once per player, STARTER_PACK (Common.StarterPack), its picks saved just before the prompt.
-- SupplySmall / SupplyMedium / SupplyLarge: a SUPPLY_CRATES crate's goods into the saved stock (Common.Stock).
-- The theme products (Config.THEME_PRODUCTS) are added after these, as "<Theme><suffix>" ("FrostBundle"), and the
-- sold emotes (Config.EMOTES) as "Emote<id>" and the Robux title effects (Config.TITLE_LOOKS) as "Title<id>".
Config.PRODUCTS = table.freeze((function()
	local products: { [string]: Types.Product } = {
		BuyIn = { id = 3733295553, name = "Second Chance" },
		CoinPouch = { id = 3733295558, name = "Coin Pouch" },
		TeamPouch = { id = 3733295565, name = "Team Pouch" },
		SpeedBoots = { id = 3733295579, name = "Speed Boots" },
		Overclock = { id = 3733295571, name = "Overclock" },
		RegenTonic = { id = 3733295583, name = "Regen Tonic" },
		AutoRepair = { id = 3733295588, name = "Auto Repair" },
		XpBoost = { id = 3733295597, name = "XP Boost" },
		PartyXpBoost = { id = 3733295600, name = "Party XP Boost" },
		AdXpRun = { id = 0, name = "Double XP Run" },
		AdDailyBox = { id = 0, name = "Daily Box Roll" },
		UnlockSmall = { id = 3733295512, name = "Unlock" },
		UnlockMedium = { id = 3733295519, name = "Unlock" },
		UnlockLarge = { id = 3733295526, name = "Unlock" },
		StarterPack = { id = 3733295507, name = "Starter Pack" },
		SupplySmall = { id = 3733295533, name = "Small Supply Crate" },
		SupplyMedium = { id = 3733295537, name = "Supply Crate" },
		SupplyLarge = { id = 3733295547, name = "Large Supply Crate" },
		-- Unlock Everything (Config.UNLOCK_EVERYTHING), one product per tier, falling prices.
		EverythingFull = { id = 3733295486, name = "Unlock Everything" },
		EverythingMid = { id = 3733295496, name = "Unlock Everything" },
		EverythingLow = { id = 3733295500, name = "Unlock Everything" },
	}
	-- Product ids for the sold emotes, by key ("EmoteDance"); 0 until made on the dashboard.
	local emoteIds: { [string]: number } = {}
	for _, emote in Config.EMOTES do
		if not emote.free and not emote.tumblePass then
			local key = `Emote{emote.id}`
			products[key] = { id = emoteIds[key] or 0, name = `{emote.name} Emote` }
		end
	end
	-- Product ids for the Robux title effects, by key ("TitleShimmer"); 0 until made on the dashboard.
	local titleIds: { [string]: number } = {
		TitleSunset = 3733295607,
		TitleLagoon = 3733295612,
		TitleRoyal = 3733295618,
		TitleLantern = 3733295625,
		TitleShimmer = 3733295636,
		TitleRainbow = 3733295645,
	}
	for _, entry in Config.TITLE_LOOKS do
		if entry.robux then
			local key = `Title{entry.id}`
			products[key] = { id = titleIds[key] or 0, name = `{entry.name} Title Effect` }
		end
	end
	-- Product ids for the theme products, by key ("FrostBundle"); 0 until made on the dashboard.
	local themeIds: { [string]: number } = {
		FrostBundle = 3733295649,
		FrostConfetti = 3733295658,
		FrostWeapons = 3733295663,
		EmberBundle = 3733295670,
		EmberConfetti = 3733295675,
		EmberWeapons = 3733295684,
		StormBundle = 3733295687,
		StormConfetti = 3733295695,
		StormWeapons = 3733295702,
		ThornBundle = 3733295708,
		ThornConfetti = 3733295716,
		ThornWeapons = 3733295725,
		TideBundle = 3733295733,
		TideConfetti = 3733295742,
		TideWeapons = 3733295749,
		TarBundle = 3733295754,
		TarConfetti = 3733295760,
		TarWeapons = 3733295767,
		RustBundle = 3733295773,
		RustConfetti = 3733295777,
		RustWeapons = 3733295783,
		ShockBundle = 3733295791,
		ShockConfetti = 3733295799,
		ShockWeapons = 3733295808,
		ScaldBundle = 3733295812,
		ScaldConfetti = 3733295818,
		ScaldWeapons = 3733295826,
	}
	for themeId, theme in Config.COSMETIC_THEMES do
		for _, part in Config.THEME_PRODUCTS do
			local key = themeId .. part.suffix
			if theme.tumblePass then
				continue
			end
			products[key] = { id = themeIds[key] or 0, name = `{theme.name} {part.name}` }
		end
	end
	return products
end)() :: { [string]: Types.Product })
-- Regen Tonic: the Regen buff (BuffService) for the rest of the run; offered the first time in a run a player's HP
-- falls to `low` of its max or they go down.
Config.REGEN_TONIC = table.freeze({ regen = 2, low = 0.35 })
-- Auto Repair (user 2026-11-14; replaced Repair All): for the rest of the run, as each build phase starts, every
-- damaged or broken defense of the player's is repaired at once, repair coins still paid, cheapest first while the
-- coins last (DefenseService.repairAll). From the stock (the AutoRepair good) or the offer, shown at a build phase's
-- start to a player without it, with at least `minDefenses` of their own defenses damaged or broken and the coins to
-- repair them all.
Config.AUTO_REPAIR = table.freeze({ minDefenses = 2 })
-- Supply crates (user 2026-11-14): Robux products with fixed contents (nothing random is sold for Robux), each good's
-- count added to the saved stock (Common.Stock). Their Robux prices are set on the dashboard (suggested 49 / 99 /
-- 199 R$). Provisional.
Config.SUPPLY_CRATES = table.freeze({
	table.freeze({
		key = "SupplySmall",
		goods = table.freeze({ HealingDraught = 2, Swiftness = 1, Strength = 1, RepairKit = 1 }),
	}),
	table.freeze({
		key = "SupplyMedium",
		goods = table.freeze({
			HealingDraught = 3,
			GreaterHealingDraught = 1,
			Swiftness = 2,
			Strength = 2,
			IronSkin = 2,
			RepairKit = 1,
			BarricadeBundle = 1,
			AutoRepair = 1,
		}),
	}),
	table.freeze({
		key = "SupplyLarge",
		goods = table.freeze({
			HealingDraught = 5,
			GreaterHealingDraught = 3,
			Swiftness = 3,
			EnduringSwiftness = 1,
			Strength = 3,
			EnduringStrength = 1,
			IronSkin = 3,
			EnduringIronSkin = 1,
			RepairKit = 2,
			TeamRepairKit = 1,
			BarricadeBundle = 2,
			BarricadeCrate = 1,
			AutoRepair = 2,
		}),
	}),
}) :: { { key: string, goods: { [string]: number } } }
-- XP Boost: form XP times `multiplier` for `seconds` of real time (each purchase adds `seconds`); a run it was on
-- for at any point after its combat began keeps it to the end. Bought on the end screen, it also counts for the run
-- just ended.
Config.XP_BOOST = table.freeze({ multiplier = 2, seconds = 1800 })
-- The lobby's rewarded ad: the player's next run's form XP times this (multiplies with the other boosts).
Config.AD_XP_RUN = 2
-- Playtime rewards (user 2026-11-15; PlaytimeRules, Common.Playtime): a gift for active play at `steps` seconds,
-- then every `every` seconds after the last, claimed with a tap on the top right bar's gift. Play counts while the
-- player gave input in the last `idle` seconds; the clock carries across teleports and rejoins, and starts over after
-- `away` seconds out of the game. Gifts on the `ladder` in turn, then `repeats` each time: `boost` seconds of the
-- Playtime Boost (form XP times `boost`, minor, multiplying with the other boosts like the XP Boost) and `potions`
-- random potions into the stock, each an Enduring one with chance `enduring`; with chance `helper` one of them is a
-- random helper good instead (Speed Boots, Regen Tonic or Overclock; never Second Chance; user 2026-11-17). No Cogs
-- (M8: they pile up). Provisional.
Config.PLAYTIME = table.freeze({
	steps = table.freeze({ 300, 600, 900 }),
	every = 1800,
	idle = 120,
	away = 900,
	boost = 1.25,
	ladder = table.freeze({
		table.freeze({ goods = table.freeze({ HealingDraught = 1 }) :: { [string]: number }, boost = 0 }),
		table.freeze({ goods = table.freeze({}) :: { [string]: number }, boost = 600 }),
		table.freeze({ goods = table.freeze({ RepairKit = 1, Swiftness = 1 }) :: { [string]: number }, boost = 0 }),
	}),
	repeats = table.freeze({ boost = 900, potions = 2, enduring = 0.1, helper = 0.2 }),
}) :: {
	steps: { number },
	every: number,
	idle: number,
	away: number,
	boost: number,
	ladder: { { goods: { [string]: number }, boost: number } },
	repeats: { boost: number, potions: number, enduring: number, helper: number },
}
-- The daily box (user 2026-11-15; DailyBoxRules, Common.DailyBox): each UTC day everyone opens the free box (the hub's
-- chest) and, once Roblox serves them rewarded ads, a second roll from an ad (AdDailyBox; the VIP chest went in the
-- free/paid audit, user 2026-11-17: a paid pass's random roll is a paid random item). A roll pays one reward, picked
-- by `weight` from `rolls`: a potion into the stock (an Enduring one with chance `enduring`), a kit (or Auto Repair), `xpBoost` seconds of the XP Boost, a
-- piece of the next box-only cosmetic (`set`, in order: `box` pieces finish each; once all are finished the piece
-- roll drops out) or Cogs from `cogs.min` to `cogs.max` in steps of `cogs.step` (only a little: they pile up). The
-- odds are shown at the chest. Settled in the 0.9.44.3 Balance pass (were 45/20/15/12/8; potions 40 until the Theme roll): with one roll a day the
-- first box cosmetic (5 pieces) takes about 33 days and all three (25) about 5-6 months, half that with a second
-- roll (an ad); Cogs average 10 a roll (tests/Economy.luau counts them). A Kit roll picks a kit by its `kits` weight
-- (every stockable kit needs one): the helpers a quarter of them (about 5% of rolls; Second Chance about 1%; user
-- 2026-11-17). Rare drops (user 2026-11-18): a Theme roll (3%, taken from the potions; odds only go up after launch)
-- pays a theme cosmetic the player doesn't own from a theme on sale (CosmeticRules.onSale): a weapon or trap skin for
-- a form they own, or the theme's Confetti or Core, each equally likely; it drops out when none is left. Extra rolls
-- are earned by play only, never bought: each Daily and Weekly Challenge win bonus (Common.ChallengeBonus) banks one,
-- at most `banked` held, opened at the chest.
Config.DAILY_BOX = table.freeze({
	rolls = table.freeze({
		table.freeze({ kind = "Potion", weight = 37 }),
		table.freeze({ kind = "Kit", weight = 20 }),
		table.freeze({ kind = "XpBoost", weight = 15 }),
		table.freeze({ kind = "Piece", weight = 15 }),
		table.freeze({ kind = "Cogs", weight = 10 }),
		table.freeze({ kind = "Theme", weight = 3 }),
	}),
	kits = table.freeze({
		RepairKit = 15,
		TeamRepairKit = 15,
		BarricadeBundle = 15,
		BarricadeCrate = 15,
		AutoRepair = 15,
		SpeedBoots = 7,
		RegenTonic = 7,
		Overclock = 6,
		SecondChance = 5,
	}),
	enduring = 0.1,
	xpBoost = 900,
	cogs = table.freeze({ min = 50, max = 150, step = 10 }),
	set = table.freeze({ "ClockworkConfetti", "ClockworkCore", "ClockworkFlail" }),
	banked = 3,
}) :: {
	rolls: { { kind: string, weight: number } },
	kits: { [string]: number },
	enduring: number,
	xpBoost: number,
	cogs: { min: number, max: number, step: number },
	set: { string },
	banked: number,
}
-- Sold themes held back from launch (CosmeticRules.onSale; the Cosmetic review's pick, user 2026-11-17): hidden for
-- After launch and never a daily box Theme roll. Empty: all 9 sell at launch (user 2026-11-18).
Config.THEMES_HELD = table.freeze({} :: { string })
-- The VIP lounge's DJ booth (DjRules, DjService, DjMenu; user 2026-11-11): a VIP picks the lobby's music for everyone
-- from `tracks` (the first is the lobby's own), at most once every `cooldown` seconds per server. The pick stays until
-- another VIP changes it. Each pick plays its `songs` (Config.SONGS, every layer: Music.songs) one after another; while
-- none of them has ids yet the lobby plays the old LobbyMusic. The map picks play the map's songs whole (user
-- 2026-11-17); the Lounge songs are VIP-only (the friend's note: "only on the VIP jukebox").
type DjTrack = { name: string, songs: { string }?, map: string? }
Config.DJ = table.freeze({
	cooldown = 20,
	tracks = table.freeze({
		{ name = "Lobby Mix", songs = { "Lobby1", "Lobby2", "Lobby3", "Lobby4", "Lobby5" } },
		{ name = "Lounge 1", songs = { "Vip1" } },
		{ name = "Lounge 2", songs = { "Vip3" } },
		{ name = "Lounge 3", songs = { "Vip4" } },
		{ name = "Lounge 4", songs = { "Vip5" } },
		{ name = "Lounge 5", songs = { "Vip6" } },
		{ name = "Millbrook Farm", map = "MillbrookFarm" },
		{ name = "Castle Keep", map = "CastleKeep" },
		{ name = "Cathedral Gardens", map = "CathedralGardens" },
		{ name = "Night Market", map = "NightMarket" },
	} :: { DjTrack }),
})
-- The VIP pad (user 2026-11-11; QueueService, PartyRules): in the VIP lounge, one pad holding every mode (each map,
-- the Daily and Weekly Challenges; the VIP leader picks), whose VIP leader may invite anyone in the lobby: the invite
-- lasts `inviteFor` seconds, a player can be invited by the same leader again after `reinvite` seconds, and taking
-- it moves them onto the pad into the party.
Config.VIP_PAD = table.freeze({ inviteFor = 30, reinvite = 20 })
-- End screen: Keep It offers this many locked forms used this run, most used first (its pop-up shows one).
Config.KEEP_IT_SHOWN = 1
-- Seconds the result shows before the Keep It pop-up comes up over it (user 2026-11-15).
Config.KEEP_IT_DELAY = 1.5
-- Robux unlocks (user 2026-11-14, DESIGN: Monetization, Plan): 3 products by a locked form's base `price` (UnlockRules
-- .robuxProduct): the first tier whose `max` it doesn't pass. Their Robux prices are set on the dashboard (suggested
-- 75 / 100 / 150 R$; Managed Pricing), never here. Today's 45 locked forms: 4 small, 16 medium, 25 large.
Config.ROBUX_UNLOCK = table.freeze({
	table.freeze({ key = "UnlockSmall", max = 150 }),
	table.freeze({ key = "UnlockMedium", max = 220 }),
	table.freeze({ key = "UnlockLarge", max = math.huge }),
})
-- The Starter Pack (DESIGN: Monetization, Products; user 2026-11-14), once per player (suggested 99 R$, set on the
-- dashboard): 1 locked weapon and 1 locked trap the player picks, each of base price `maxPrice` at most
-- (StarterPackRules.choices), `cogs` Cogs, title `title` and cosmetic `confetti`.
Config.STARTER_PACK = table.freeze({ maxPrice = 200, cogs = 1000, title = "Starter", confetti = "StarterConfetti" })
-- Coins a Coin Pouch (or each player's Team Pouch share) pays: base + perWave times the match's wave.
Config.COIN_POUCH = table.freeze({ base = 100, perWave = 50 })
-- Speed Boots: the Speed buff (BuffService) they give for the rest of the run.
Config.SPEED_BOOTS = 1.2
-- Overclock: every defense's cooldown times `cooldown` for `seconds` of combat (the timer pauses outside combat;
-- each purchase adds `seconds`). Offered in the build phase before a boss wave, and once per run in combat when
-- the Core falls to `coreLow` of its max HP or less.
Config.OVERCLOCK = table.freeze({ cooldown = 0.7, seconds = 90, coreLow = 0.35 })
-- Passes from DESIGN (Monetization). VIP, the headline pass (0.8.4.0, user 2026-11-14; Double XP and Extra Starter
-- Pick retired into it): VIP_COINS more coins at a run's start (the Testing Range excepted), a gold VIP line over the
-- head (TitleTags) and [VIP] in chat (ChatTags), the VIP lounge (VipGate), VIP Confetti, a run's Cogs times
-- VIP_BOOST.cogs and its form and account XP times VIP_BOOST.xp (ProgressService; other XP boosts multiply with it;
-- one-off bonuses such as emblems and the Challenges' are left out) and Config.DEAL.vip more daily deals.
-- Loadout Presets: LOADOUT_PRESETS saved loadouts at the lobby's loadout menu (PresetRules). Provisional.
Config.VIP_COINS = 100
Config.VIP_BOOST = table.freeze({ cogs = 1.25, xp = 1.5 })
Config.LOADOUT_PRESETS = 5
Config.PASSES = table.freeze({
	Vip = { id = 2093511526, name = "VIP" },
	LoadoutPresets = { id = 2092635579, name = "Loadout Presets" },
	-- The Tumble Pass's paid track (Config.TUMBLE_PASS), sold for good.
	TumblePass = { id = 2093169567, name = "Tumble Pass" },
	-- Shortcut packs (PackRules): each counts as owning every one of its kind, later ones included.
	AllWeapons = { id = 2092269611, name = "All Weapons" },
	AllTraps = { id = 2094117529, name = "All Traps" },
	AllMaps = { id = 2092869600, name = "All Maps" },
} :: { [string]: Types.Product })
-- Unlock Everything (user 2026-11-17, profile decided 2026-11-18; EverythingRules, Common.Everything): one purchase
-- owns everything sold but consumables. The saved `everything` flag counts as owning `passes` (the shortcut packs'
-- later weapons, traps and maps included); the launch catalog's cosmetics (`themes`' every theme product, `titles`'
-- title effects; frozen here, so themes added later are sold apart) are granted into the profile. Three products at
-- falling prices (`tiers`, set on the dashboard, suggested 4,500 / 3,000 / 1,500 R$, never here): the first tier whose
-- `below` the share the player already owns is under, the share weighed by `worth` (suggested Robux prices, used only
-- as weights: a theme by its Bundle, a pack or theme by the part of it owned). Hidden while its price isn't under what
-- the player is missing. Emotes are held back (Config.EMOTES_ON), so not in it. Provisional.
Config.UNLOCK_EVERYTHING = table.freeze({
	passes = table.freeze({ "AllWeapons", "AllTraps", "AllMaps", "Vip", "TumblePass", "LoadoutPresets" }),
	themes = table.freeze({ "Frost", "Ember", "Storm", "Thorn", "Tide", "Tar", "Rust", "Shock", "Scald" }),
	titles = table.freeze({ "Sunset", "Lagoon", "Royal", "Lantern", "Shimmer", "Rainbow" }),
	tiers = table.freeze({
		table.freeze({ key = "EverythingFull", below = 0.25 }),
		table.freeze({ key = "EverythingMid", below = 0.55 }),
		table.freeze({ key = "EverythingLow", below = math.huge }),
	}),
	worth = table.freeze({
		AllWeapons = 999,
		AllTraps = 1499,
		AllMaps = 1499,
		Vip = 399,
		TumblePass = 399,
		LoadoutPresets = 99,
		theme = 299,
		Sunset = 79,
		Lagoon = 79,
		Royal = 99,
		Lantern = 99,
		Shimmer = 99,
		Rainbow = 149,
	} :: { [string]: number }),
})
-- Seconds before a failed price lookup (Products) is tried again.
Config.PRICE_RETRY_TIME = 30

-- Contextual offers (Offers, OfferRules): one per player at a time, its badge shown for `duration` seconds (long
-- enough to walk to a stall; it also goes when combat starts) and then not again for `cooldown` seconds; it
-- highlights its `products` (default: the offer's own key). Products not listed use OFFER_DEFAULT.
Config.OFFER_DEFAULT = { duration = 45, cooldown = 180 } :: Types.OfferTiming
Config.OFFERS = table.freeze({
	CoinPouch = { duration = 45, cooldown = 180, products = { "CoinPouch", "TeamPouch" } },
	SpeedBoots = { duration = 45, cooldown = 300 },
	Overclock = { duration = 45, cooldown = 60 },
	RegenTonic = { duration = 45, cooldown = 600 },
	AutoRepair = { duration = 45, cooldown = 120 },
} :: { [string]: Types.OfferTiming })

-- Rewarded video ads (AdService, AdAvailability): seconds between the client's availability checks, and
-- between two ads for one player.
Config.AD_CHECK_INTERVAL = 30
Config.AD_COOLDOWN = 60

-- Analytics prints each event in Studio when this is true (nothing is sent from Studio either way).
Config.ANALYTICS_STUDIO_LOG = false
-- Seconds after a shop menu closes that a buy or Robux prompt still counts toward that visit (Common.ShopFunnel).
Config.SHOP_FUNNEL_AFTER = 60

-- Music and ambience loops (Music.play), our own from scripts/gen_sounds.py (batch 0.4.18.5); "" = silent.
-- Volumes sit under the effects so music never covers them.
Config.MUSIC = {
	LobbyMusic = { id = "116965490618868", volume = 0.3 }, -- lo-fi, the lobby
	MatchAmbience = { id = "76197063670891", volume = 0.35 }, -- breeze and birds (MatchBreeze), the whole match
	CombatMusic = { id = "126576815637679", volume = 0.28 }, -- cheerful, over the ambience in combat
	-- Map variant ambiences in place of MatchAmbience (VariantRules.ambience): free Pro Sound Effects loops.
	RainAmbience = { id = "9112854469", volume = 0.3 }, -- rain on water
	SnowAmbience = { id = "9113286969", volume = 0.3 }, -- a low howling wind
	WinterAmbience = { id = "9113286969", volume = 0.14 }, -- the same wind, faint: a clear winter day
	FogAmbience = { id = "9112832297", volume = 0.35 }, -- distant birds in heavy air
	NightAmbience = { id = "9112764573", volume = 0.3 }, -- crickets
	EveningAmbience = { id = "9112777807", volume = 0.35 }, -- wind through vines, light insects: dusk and autumn
} :: { [string]: { id: string, volume: number } }
-- Seconds a track takes to fade fully in or out.
Config.MUSIC_FADE = 2.5

-- Songs (MusicRules, Music.songs; layered music, M10): AI-made songs from the user's friend (sources in
-- `assets/ai music/`, made into these as docs/music.md says). A map song is split into stems that play in sync:
-- Melody (the tune and voice) and Beat (drums and bass); any other song is one Full layer. Each layer is an asset id
-- ("" until uploaded: a song missing any id is skipped). A song plays to its end, then the next of its list starts.
-- Vip2 and CathedralGardens5 are left out: Roblox's moderation didn't approve one upload of each (user 2026-11-17).
Config.SONG_VOLUME = 0.3
Config.SONGS = {
	MillbrookFarm1 = { Melody = "108882883315694", Beat = "116872859604686" },
	MillbrookFarm2 = { Melody = "119190846886332", Beat = "90653220164913" },
	MillbrookFarm3 = { Melody = "94091470915498", Beat = "132168298731459" },
	MillbrookFarm4 = { Melody = "98340809511641", Beat = "78041339535362" },
	MillbrookFarm5 = { Melody = "132221827750931", Beat = "133508265660059" },
	MillbrookFarmBoss1 = { Full = "101885975585206" },
	MillbrookFarmBoss2 = { Full = "79338481759185" },
	MillbrookFarmBoss3 = { Full = "111893390308038" },
	CastleKeep1 = { Melody = "136187004489633", Beat = "117062369518424" },
	CastleKeep2 = { Melody = "72033999987480", Beat = "110648067987278" },
	CathedralGardens1 = { Melody = "138220106072184", Beat = "106291931057630" },
	CathedralGardens2 = { Melody = "113751229256004", Beat = "134609292823491" },
	CathedralGardens3 = { Melody = "73722787142775", Beat = "116273762163218" },
	CathedralGardens4 = { Melody = "127717628072354", Beat = "110907381832190" },
	NightMarket1 = { Melody = "80053706740425", Beat = "106430994508662" },
	NightMarket2 = { Melody = "103340086795170", Beat = "137926984978488" },
	NightMarket3 = { Melody = "119579983218290", Beat = "87399006722543" },
	NightMarket4 = { Melody = "99418466803968", Beat = "125664424093800" },
	NightMarketBoss1 = { Full = "83134805653248" },
	NightMarketBoss2 = { Full = "118982568570253" },
	Boss1 = { Full = "127215529639922" },
	Boss2 = { Full = "131297608700408" },
	Lobby1 = { Full = "112113180513436" },
	Lobby2 = { Full = "111637749195147" },
	Lobby3 = { Full = "99706481962205" },
	Lobby4 = { Full = "90369630847640" },
	Lobby5 = { Full = "84332473625935" },
	Vip1 = { Full = "80326121914176" },
	Vip3 = { Full = "95504647880677" },
	Vip4 = { Full = "121934409842601" },
	Vip5 = { Full = "134480817326297" },
	Vip6 = { Full = "101504765593692" },
} :: { [string]: { [string]: string } }
-- Each map's songs (build and combat) and boss songs (while a boss lives). A map not listed, or whose songs have no
-- ids yet, keeps the old music (CombatMusic in combat): Tinker's Keep keeps it (user 2026-11-17).
Config.MAP_MUSIC = {
	MillbrookFarm = {
		songs = { "MillbrookFarm1", "MillbrookFarm2", "MillbrookFarm3", "MillbrookFarm4", "MillbrookFarm5" },
		bosses = { "MillbrookFarmBoss1", "MillbrookFarmBoss2", "MillbrookFarmBoss3" },
	},
	CastleKeep = { songs = { "CastleKeep1", "CastleKeep2" }, bosses = { "Boss1", "Boss2" } },
	CathedralGardens = {
		songs = {
			"CathedralGardens1",
			"CathedralGardens2",
			"CathedralGardens3",
			"CathedralGardens4",
		},
		bosses = { "Boss1", "Boss2" },
	},
	NightMarket = {
		songs = { "NightMarket1", "NightMarket2", "NightMarket3", "NightMarket4" },
		bosses = { "NightMarketBoss1", "NightMarketBoss2" },
	},
} :: { [string]: { songs: { string }, bosses: { string } } }
-- How loud each layer plays (0-1, times SONG_VOLUME): the build phase is mostly the map's ambience with the tune soft
-- under it; combat brings the beat in; Whole plays every layer (boss songs, the lobby).
Config.SONG_LEVELS = table.freeze({
	Build = table.freeze({ Melody = 0.45, Beat = 0 }),
	Combat = table.freeze({ Melody = 1, Beat = 1 }),
	Whole = table.freeze({ Melody = 1, Beat = 1, Full = 1 }),
})

-- Map variants (VariantRules, 0.5.14.2, user 2026-11-07): each Survival match rolls a time of day and a weather by
-- weight, the season follows the calendar (UTC months) unless `season` forces one. Look only, the waves never change.
-- Each part sets Lighting properties over the place's own (the project file), then the season, then the weather.
Config.MAP_VARIANTS = {
	season = nil :: Types.MapSeason?, -- forces a season everywhere (nil: the calendar)
	months = { [9] = "Autumn", [10] = "Autumn", [11] = "Autumn", [12] = "Winter", [1] = "Winter", [2] = "Winter" } :: {
		[number]: Types.MapSeason,
	}, -- the rest are Summer
	times = {
		Morning = {
			weight = 25,
			look = {
				lighting = {
					ClockTime = 9.3,
					Brightness = 2.4,
					ColorShift_Top = Color3.new(1, 0.93, 0.82),
					OutdoorAmbient = Color3.new(0.56, 0.54, 0.52),
				},
			},
		},
		Afternoon = { weight = 40, look = {} }, -- the place's own light
		Dusk = {
			weight = 25,
			look = {
				lighting = {
					ClockTime = 17.6,
					Brightness = 2,
					ColorShift_Top = Color3.new(1, 0.68, 0.42),
					Ambient = Color3.new(0.47, 0.4, 0.38),
					OutdoorAmbient = Color3.new(0.58, 0.47, 0.44),
				},
				atmosphere = { Color = Color3.new(0.94, 0.7, 0.55), Glare = 0.4 },
			},
		},
		-- Moonlight bright enough to read lanes on maps without lanterns.
		Night = {
			weight = 10,
			look = {
				lighting = {
					ClockTime = 21,
					Brightness = 1.4,
					ColorShift_Top = Color3.new(0.62, 0.7, 0.9),
					Ambient = Color3.new(0.36, 0.36, 0.44),
					OutdoorAmbient = Color3.new(0.45, 0.48, 0.6),
					ExposureCompensation = 0.25,
				},
				atmosphere = { Color = Color3.new(0.4, 0.44, 0.56), Decay = Color3.new(0.2, 0.22, 0.3), Glare = 0 },
			},
		},
	} :: { [Types.MapTime]: { weight: number, look: Types.VariantLook } },
	-- Weights per season.
	weathers = {
		Clear = { weights = { Summer = 60, Autumn = 50, Winter = 40 }, look = {} },
		Rain = {
			weights = { Summer = 22, Autumn = 30, Winter = 0 },
			look = {
				brightness = 0.7,
				atmosphere = { Density = 0.36, Color = Color3.new(0.62, 0.66, 0.72), Haze = 1.8, Glare = 0 },
				correction = { Saturation = 0 },
			},
		},
		Fog = {
			weights = { Summer = 18, Autumn = 20, Winter = 15 },
			look = {
				brightness = 0.85,
				atmosphere = { Density = 0.42, Color = Color3.new(0.8, 0.81, 0.82), Haze = 2.4, Glare = 0 },
			},
		},
		Snow = {
			weights = { Summer = 0, Autumn = 0, Winter = 45 },
			look = {
				brightness = 0.85,
				atmosphere = { Density = 0.34, Color = Color3.new(0.86, 0.9, 0.96), Haze = 1.6, Glare = 0 },
			},
		},
	} :: { [Types.MapWeather]: { weights: { [Types.MapSeason]: number }, look: Types.VariantLook } },
	seasons = {
		Summer = {},
		Autumn = { correction = { TintColor = Color3.new(1, 0.94, 0.86), Saturation = 0.16 } },
		Winter = {
			lighting = { ColorShift_Top = Color3.new(0.86, 0.92, 1) },
			atmosphere = { Color = Color3.new(0.84, 0.88, 0.94) },
			correction = { TintColor = Color3.new(0.95, 0.98, 1) },
		},
	} :: { [Types.MapSeason]: Types.VariantLook },
	-- Grass-material parts (ground, leaves, hedges) per season (SeasonLook): Winter turns them to snow, Autumn turns green
	-- foliage to these colours and green ground to `autumnGround`.
	snow = Color3.fromRGB(236, 241, 248),
	snowShare = 0.82, -- how far a grass colour moves toward `snow`
	autumnLeaves = {
		Color3.fromRGB(201, 130, 46),
		Color3.fromRGB(181, 86, 42),
		Color3.fromRGB(217, 169, 58),
		Color3.fromRGB(150, 110, 52),
	},
	autumnGround = Color3.fromRGB(168, 140, 68),
	autumnGroundShare = 0.75,
	-- Weather particles round the camera (WeatherView): per second (half in low detail), studs, studs/s.
	rain = { rate = 700, area = 70, height = 34, speed = 75 },
	snowfall = { rate = 260, area = 70, height = 30, speed = 7 },
}

-- Decoration around the maps and the lobby, client-side (Scenery). Studs unless noted.
Config.SCENERY = {
	margin = 7, -- clear ground between a map's footprint and the first tree
	band = 40, -- how deep the tree band runs past that
	spacing = 15, -- least distance between two trees
	perTree = 13, -- one tree per this many studs of the band's inner edge
	treeScale = { 1.8, 2.5 }, -- trees' size range, so they show over a map's walls
	overhang = 2, -- no tree part comes nearer than this to a map's footprint
	maxTrees = 90,
	lowShare = 0.5, -- share of trees kept in low detail
	limitInset = 6, -- trees stay this far inside a given limit (e.g. the lobby's grass edge)
	groundDrop = 0.3, -- an arena's grass top sits this far under its floor
	fieldTuck = 1.2, -- the arena grass reaches this far under the outer walls
	fieldReach = 300, -- and this far out
	perched = 6, -- birds sitting on treetops
	yardPerched = 4, -- more on yard trees (a map's TreeSpot parts, e.g. between the lobby's wings)
	leaves = 14, -- drifting leaves (none in low detail)
	leafFall = { 1.2, 2.2 }, -- leaf fall speed range, studs/s
	wind = Vector2.new(0.9, 0.4), -- leaf drift, studs/s (X, Z)
	flockEvery = { 20, 45 }, -- seconds between flocks (doubled in low detail)
	flock = { 2, 5 }, -- birds per flock
	flockHeight = { 32, 52 }, -- above the ground
	lobbyFlockHeight = { 68, 88 }, -- the lobby's, over its dome (top about 61)
	flockSpeed = 24, -- studs/s
	-- The "Spooky" style (a map's `scenery`, Cathedral Gardens): a deeper, denser wood of dead trees and dark pines,
	-- crows for birds, and will-o'-wisps.
	spooky = {
		band = 70,
		spacing = 10,
		perTree = 6,
		maxTrees = 170,
		treeScale = { 2, 3 },
		wisps = 12,
		wispHeight = { 3, 9 },
		-- A wall of big dark pines just past the band, so the view out ends in trees (user 2026-11-10): `rows`
		-- staggered rows `rowGap` apart, starting `gap` past the band, a tree every `step` studs (jittered by up to
		-- `jitter`), `deadShare` of them dead trees, scaled within `scale`.
		-- Behind its last row, a black backing `backing` studs further out and `backingHeight` tall: over the trunks,
		-- under the crowns, so no light shows between them (user 2026-11-10).
		wall = {
			gap = 4,
			rows = 3,
			rowGap = 9,
			step = 11,
			jitter = 3,
			deadShare = 0.15,
			scale = { 3, 4 },
			backing = 6,
			backingHeight = 10,
		},
	},
	-- The "Sky" style (a flying island, Tinker's Keep): no grass or trees. A sea of heaped clouds `seaDrop` under the
	-- ground over a flat cloud layer a little lower still (so the view down ends in white): `puffs` clouds of
	-- `puffBalls` balls `puffSize` across (up to 1.6x that far out) out to `seaReach` past the footprint; `towers`
	-- tall clouds `towerReach` out; `drifters` small clouds `driftSize` across at `driftHeight` off the ground,
	-- `driftGap` beside the island and up to `driftReach` past it, drifting downwind at `driftSpeed` studs/s (not in
	-- low detail); `islets` small floating rocks `isletReach` out, `isletHeight` off the ground.
	sky = {
		seaDrop = 30,
		layerDrop = 34,
		seaReach = 260,
		puffs = 105,
		puffBalls = { 4, 6 },
		puffSize = { 12, 22 },
		towers = 5,
		towerReach = { 200, 300 },
		towerSize = { 60, 90 },
		towerBalls = 11,
		towerTall = 1.1,
		drifters = 6,
		driftSize = { 10, 18 },
		driftHeight = { -8, 30 },
		driftGap = { 30, 120 },
		driftReach = 160,
		driftSpeed = 3,
		islets = 6,
		isletReach = { 70, 190 },
		isletHeight = { -16, 22 },
	},
}

-- The lobby's toys (LobbyPlay). Studs.
Config.LOBBY_PLAY = {
	-- Seats (LobbySeat).
	seatReach = 7, -- studs from a seat its Sit prompt shows
	fireSize = 4, -- the campfire's flames
}

-- The hub's goblin sweepers (SweeperRules, 0.5.4.7). Studs and seconds.
Config.LOBBY_LIFE = {
	sweepSpeed = 2.5, -- studs/s along its arc
	sweepTurn = 1.4, -- seconds turning round at each end
	stride = 2.2, -- steps a second
	sweepStroke = 1.1, -- broom strokes (there and back) a second
	bumpReach = 2.8, -- a player's root this near (flat) knocks it over, checked along its path since the last frame
	bumpHeight = 5, -- and no further above or below
	-- A player's root is led by its velocity x (ping + bumpLag), at most bumpLead s: where their client sees it
	-- (the server gets a moving root about 0.1 s late even at no ping).
	bumpLag = 0.1,
	bumpLead = 0.35,
	-- Punts (LobbyGoblinRules): launch speeds out and up (studs/s), knocked as in a match (Config.KNOCK_*).
	punt = { out = 35, up = 22 },
	puntHard = { out = 70, up = 30 }, -- a player whose last run was lost, or a running jump kick
	-- Goblin kinds (user 2026-11-12; LobbyGoblinRules.kind): a punt's launch is divided by `weight`; `radius` is
	-- its size (studs) and `girth` how round its belly is (1 = the match Goblin's). bumpReach is for a Normal one
	-- and grows with the radius.
	kinds = {
		Normal = { radius = 1.3, weight = 1, girth = 1 },
		Fat = { radius = 1.75, weight = 1.8, girth = 1.35 }, -- flies about half as far (3.5 barely moved: playtest 2026-11-12)
		Tiny = { radius = 0.8, weight = 0.55, girth = 1 }, -- flies far
	},
	-- A running jump kick (user 2026-11-12): the kicker moving at least runKickSpeed (flat studs/s) with their feet
	-- more than airGap over whatever is under them.
	runKickSpeed = 10,
	airGap = 1,
	runKickHeight = 8, -- bumpHeight in a running jump: one over a goblin's head still kicks it (a jump peaks ~7 up)
	-- A running kicker's jump reaches the server late: one seen within ping + runKickGrace of a light kick kicks
	-- the goblin on, hard.
	runKickGrace = 0.3,
	returnSpeed = 6, -- studs/s walking back after a knock
	-- Kicked into a wall (a solid reaching wallTop or more over the hub floor: walls, windows, pillars, gates) a
	-- goblin slams as in a match at slamSpeed or more; anything lower is a prop it bounces off like a kickball,
	-- keeping propKeep of its speed (user 2026-11-11).
	wallTop = 12,
	slamSpeed = 6,
	propKeep = 0.8,
	slamSlide = 0.6, -- seconds a goblin slammed in the air sticks to the wall, sliding down it
	-- The hub's knock grid's cell (studs): fine, so a kicked goblin meets the wall itself, not the edge of a coarse
	-- cell a wall only clips (playtest 2026-11-12: they stopped short of the walls).
	knockCell = 1,
	juggleGap = 0.12, -- seconds after a punt before another knocks it on (only so one contact isn't two kicks)
	-- The same player kicks a goblin again once it has got clear of them and rearmMin has passed, or after rearmMax
	-- anyway (user 2026-11-11: not over and over while it's pinned or bounces straight back).
	rearmMin = 0.4,
	rearmMax = 1.2,
	spacing = 1, -- goblins keep their middles at least this x their two radii apart (LobbyGoblinRules.spread)
	puntedMinRadius = 14, -- a punted sweeper's new arc stays at least this far from the hub's centre
	soundReach = 25, -- the camera this near hears its broom
}

-- The lobby's emote NPCs (EmoteNpcRules, 0.8.15.0; user 2026-11-14). Seconds and studs.
Config.EMOTE_NPCS = table.freeze({
	gap = 1.2, -- standing still between two emotes
	loops = 3, -- a looping emote's plays before the next
	paidCopies = 2, -- a paid emote's entries in each playlist (free ones get 1)
	near = 90, -- only animated with the camera this near (phones)
	promptReach = 10, -- its Shop prompt (E) shows this near, as a kiosk's
	tapReach = 40, -- a tap or click on it opens the Shop from this near
})

-- Sound effects (Sounds.play). Our own, made by scripts/gen_sounds.py into assets/sounds/ and uploaded;
-- "" = silent. Frequent sounds sit quieter.
-- Every sound effect's volume is scaled by this (playtest 2026-11-05: all effects a little loud).
Config.SOUND_GAIN = 0.7
-- A critical weapon hit plays that weapon's hit sound this much higher and louder (playtest 2026-11-05: not a gong).
Config.CRIT_SOUND = { pitch = 1.4, loudness = 1.4 }
-- An Echo thread's second landing plays the hit sound again this much lower and quieter.
Config.ECHO_SOUND = { pitch = 0.8, loudness = 0.6 }
Config.SOUNDS = {
	BlasterShot = { id = "136608060616332", volume = 0.4, pitch = 1 },
	HammerSwing = { id = "115856850294499", volume = 0.25, pitch = 1 },
	HammerSlam = { id = "70986592231160", volume = 0.7, pitch = 1 },
	PunchSwing = { id = "77729472078011", volume = 0.5, pitch = 1 },
	Punch = { id = "77164777909556", volume = 0.7, pitch = 1 },
	EnemyHit = { id = "85807721571832", volume = 0.4, pitch = 1 },
	ArmorClank = { id = "87531536490471", volume = 0.5, pitch = 1 },
	ArmorBreak = { id = "114019737159822", volume = 0.6, pitch = 1 },
	EnemyPop = { id = "109194899593753", volume = 0.6, pitch = 1 },
	CoreHit = { id = "100963425303025", volume = 0.8, pitch = 1 },
	SpringBoing = { id = "112438839633054", volume = 0.7, pitch = 1 },
	GlovePunch = { id = "104789367343768", volume = 0.7, pitch = 1 },
	BonkerThunk = { id = "104998784598864", volume = 0.8, pitch = 1 },
	SprinklerSplash = { id = "125644738034888", volume = 0.4, pitch = 1 },
	-- Storm Cloud.
	StormShower = { id = "137605914793029", volume = 0.45, pitch = 1 },
	ThunderCrack = { id = "83348860916428", volume = 0.8, pitch = 1 },
	ZapCrackle = { id = "107689883603961", volume = 0.5, pitch = 1 },
	MagmaGlob = { id = "129181690098399", volume = 0.6, pitch = 1 },
	-- Rune traps.
	SnapTilesPop = { id = "121506798540086", volume = 0.5, pitch = 1 },
	GooSquelch = { id = "115488568861793", volume = 0.5, pitch = 1 },
	CoalsFlare = { id = "115493668763851", volume = 0.5, pitch = 1 },
	MouseTrapSnap = { id = "96027629777632", volume = 0.6, pitch = 1 },
	-- Icicle Tiles, Bramble Bed, Lodestone Rune and Jinx Sigil.
	IcicleCrack = { id = "105429581905989", volume = 0.5, pitch = 1 },
	BrambleSnag = { id = "105774161121756", volume = 0.5, pitch = 1 },
	LodestoneHum = { id = "74531380870764", volume = 0.4, pitch = 1 },
	JinxChime = { id = "97946251432520", volume = 0.4, pitch = 1 },
	-- Elemental and Kinetic traps.
	FrostWhoosh = { id = "139117173131230", volume = 0.4, pitch = 1 },
	FlameWhoosh = { id = "135999348021850", volume = 0.5, pitch = 1 },
	RustHiss = { id = "114506586028517", volume = 0.35, pitch = 1 },
	ClawClamp = { id = "113501244884520", volume = 0.6, pitch = 1 },
	-- Sentry and Mechanical.
	DartPop = { id = "134857557009958", volume = 0.35, pitch = 1 },
	-- The Sun Prism fires twice a second, so it is quiet.
	PrismHum = { id = "134416523135523", volume = 0.15, pitch = 1 },
	WispZip = { id = "126330324468511", volume = 0.25, pitch = 1 },
	CorkThunk = { id = "105514926543472", volume = 0.6, pitch = 1 },
	-- Boulder Cannon, Gnome Hut and Decoy Dummy.
	CannonBoom = { id = "136292660295682", volume = 0.8, pitch = 1 },
	GnomeHorn = { id = "116386466349850", volume = 0.4, pitch = 1 },
	DecoyTaunt = { id = "137276364065488", volume = 0.4, pitch = 1 },
	WreckingSwoosh = { id = "84382457044318", volume = 0.7, pitch = 1 },
	-- Short Sword, Spark Wand, Longbow and Boomerang.
	SwordSwish = { id = "90698378197792", volume = 0.45, pitch = 1 },
	-- Polearms.
	SpearThrust = { id = "96918617233420", volume = 0.45, pitch = 1 },
	HalberdSweep = { id = "126379491818423", volume = 0.6, pitch = 1 },
	-- Greatsword and Twin Daggers.
	GreatswordSwing = { id = "88362518046894", volume = 0.65, pitch = 1 },
	DaggerStab = { id = "70520646326558", volume = 0.25, pitch = 1 },
	-- Maul and Flail.
	MaulSlam = { id = "89871010776754", volume = 0.85, pitch = 1 },
	FlailWhoosh = { id = "83023215661424", volume = 0.55, pitch = 1 },
	SwordWhack = { id = "116848640384306", volume = 0.6, pitch = 1 },
	WandZap = { id = "131769328240982", volume = 0.25, pitch = 1 },
	-- Sunbeam Staff and Jinx Book.
	SunbeamPulse = { id = "88296594765476", volume = 0.1, pitch = 1 },
	JinxCast = { id = "96976834851406", volume = 0.35, pitch = 1 },
	BowTwang = { id = "90381682846702", volume = 0.5, pitch = 1 },
	-- Longbow loosing: an airy whoosh only.
	BowLoose = { id = "123227635779639", volume = 0.45, pitch = 1 },
	-- Arbalest and Hook Crossbow.
	ArbalestShot = { id = "98681493006131", volume = 0.7, pitch = 1 },
	HookShot = { id = "102289449394527", volume = 0.35, pitch = 1 },
	-- Shortbow and Volley Bow.
	ShortbowLoose = { id = "140272399484692", volume = 0.25, pitch = 1 },
	VolleyLoose = { id = "138256024146951", volume = 0.6, pitch = 1 },
	-- Goblin Archer arrows: the loose and where one lands.
	ArcherLoose = { id = "99105433310120", volume = 0.45, pitch = 1 },
	ArrowThunk = { id = "112333301067766", volume = 0.35, pitch = 1 },
	-- Orc Shaman spells: the cast and where a bolt lands.
	ShamanCast = { id = "119882855255316", volume = 0.45, pitch = 1 },
	SpellLand = { id = "122692257847434", volume = 0.4, pitch = 1 },
	BoomerangThrow = { id = "126113097588570", volume = 0.5, pitch = 1 },
	BoomerangWhirr = { id = "108798518589868", volume = 0.3, pitch = 1 },
	BoomerangHit = { id = "124943164372567", volume = 1, pitch = 1 },
	-- The lobby hub (stand-ins): a sweeper's broom stroke (the frost whoosh, quiet and high), a sweeper bumped (the
	-- punch, a little high and quiet) and landing (the wall thud, high), and the campfire crackling (the zap crackle, low).
	BroomSwish = { id = "139117173131230", volume = 0.1, pitch = 1.6 },
	GoblinBump = { id = "77164777909556", volume = 0.22, pitch = 1.1 }, -- softened (user 2026-11-11: too harsh)
	GoblinLand = { id = "116448031856969", volume = 0.4, pitch = 1.3 },
	FireCrackle = { id = "107689883603961", volume = 0.15, pitch = 0.55 },
	-- A knocked enemy hitting a wall.
	WallThud = { id = "116448031856969", volume = 0.5, pitch = 1 },
	WallSlam = { id = "89439342676707", volume = 0.9, pitch = 1 },
	-- Bosses: a wind-up warning (also the new-lane warning), the slam, a roar, a throw, a boulder landing and a
	-- rolling log.
	BossWarn = { id = "134109582599676", volume = 0.6, pitch = 1 },
	BossSlam = { id = "135985172651187", volume = 1, pitch = 1 },
	BossRoar = { id = "76111630634717", volume = 0.9, pitch = 1 },
	BossThrow = { id = "135695293682477", volume = 0.7, pitch = 1 },
	BoulderLand = { id = "136858860953057", volume = 0.9, pitch = 1 },
	LogRoll = { id = "76871020017278", volume = 0.8, pitch = 1 },
	-- A mortar firing.
	MortarFire = { id = "120592103804892", volume = 0.9, pitch = 1 },
	-- A boar charging off.
	BoarCharge = { id = "138232616487734", volume = 0.9, pitch = 1 },
	-- Each weapon's hit on an enemy (WeaponStats.hitSound), loud enough to hear from the camera (playtest 2026-11-05).
	BoltHit = { id = "123489878733814", volume = 0.8, pitch = 1 },
	HammerHit = { id = "127350242225570", volume = 1.1, pitch = 1 },
	PunchHit = { id = "121894426907548", volume = 1, pitch = 1 },
	SwordHit = { id = "116597204661969", volume = 1.1, pitch = 1 },
	SpearHit = { id = "77438833977889", volume = 1, pitch = 1 },
	HalberdHit = { id = "120470429939496", volume = 1.2, pitch = 1 },
	MaulHit = { id = "113404931345712", volume = 1.3, pitch = 1 },
	FlailHit = { id = "135390457592112", volume = 1, pitch = 1 },
	GreatswordHit = { id = "123840179387258", volume = 1.25, pitch = 1 },
	DaggerHit = { id = "76162870063205", volume = 0.5, pitch = 1 },
	WandHit = { id = "102484375402560", volume = 0.7, pitch = 1 },
	SunbeamHit = { id = "98461633535130", volume = 0.25, pitch = 1 },
	JinxHit = { id = "132596650874639", volume = 0.7, pitch = 1 },
	-- Alchemist's Bombs: the blast, and a quiet thump per enemy.
	-- Alchemist's Bombs thrown.
	BombToss = { id = "106609271510837", volume = 0.5, pitch = 1 },
	BombBlast = { id = "82290374382476", volume = 1, pitch = 1 },
	-- Jinx Book's rune exploding.
	JinxBlast = { id = "96285864850884", volume = 0.5, pitch = 1 },
	BombHit = { id = "88177324568142", volume = 0.25, pitch = 1 },
	ArrowHit = { id = "82176100394455", volume = 1, pitch = 1 },
	ArbalestHit = { id = "115750268144402", volume = 1, pitch = 1 },
	HookHit = { id = "103863703992382", volume = 0.6, pitch = 1 },
	ShortbowHit = { id = "90517069873280", volume = 0.5, pitch = 1 },
	VolleyHit = { id = "77186607316716", volume = 0.4, pitch = 1 },
	-- Build mode: picking a trap (the ghost shows), putting it away, and the ghost moving onto another tile.
	BuildOn = { id = "115415095520858", volume = 0.25, pitch = 1 },
	BuildOff = { id = "112710616369164", volume = 0.2, pitch = 1 },
	BuildTick = { id = "119016921202976", volume = 0.04, pitch = 1 },
	-- Build stages (BuildStages): the frame going up and the trap finished.
	BuildFrame = { id = "96798334054495", volume = 0.5, pitch = 1 },
	BuildDone = { id = "105546907385022", volume = 0.5, pitch = 1 },
	-- Thorn Hedge pricks.
	HedgePrick = { id = "76327922661293", volume = 0.4, pitch = 1 },
	-- Thornwheel, Chakram Launcher and the support traps.
	ThornwheelRasp = { id = "75544349860016", volume = 0.35, pitch = 1 },
	ChakramWhirr = { id = "100425099261948", volume = 0.45, pitch = 1 },
	FlowerChime = { id = "124683773224301", volume = 0.25, pitch = 1 },
	BannerFlap = { id = "126609825329977", volume = 0.25, pitch = 1 },
	BountyTag = { id = "95119092734589", volume = 0.3, pitch = 1 },
	CrystalHum = { id = "138707582283084", volume = 0.15, pitch = 1 },
	-- A defense placed.
	PlaceSet = { id = "137344078673622", volume = 1.3, pitch = 1 },
	SellDefense = { id = "117629454577820", volume = 0.6, pitch = 1 },
	UpgradeDefense = { id = "93901473406128", volume = 0.7, pitch = 1 },
	PlaceDenied = { id = "77367358303931", volume = 0.5, pitch = 1 },
	DefenseDazed = { id = "105943572312911", volume = 0.6, pitch = 1 },
	-- Phase banners.
	WaveStart = { id = "126284508896700", volume = 0.6, pitch = 1 },
	WaveCleared = { id = "121940693203278", volume = 0.6, pitch = 1 },
	-- The shop stall's shutter and buying.
	ShutterLift = { id = "79651879584275", volume = 0.5, pitch = 1 },
	ShutterClang = { id = "86486480366295", volume = 0.9, pitch = 1 },
	ShopBuy = { id = "114892929105498", volume = 0.7, pitch = 1 },
	BarricadePlace = { id = "132375647770790", volume = 1.1, pitch = 1 },
	BarricadeHit = { id = "76379580176167", volume = 0.6, pitch = 1 },
	BarricadeBreak = { id = "101174923832082", volume = 0.8, pitch = 1 },
	-- Repair: starting and finishing.
	RepairStart = { id = "126956372469141", volume = 0.5, pitch = 1 },
	RepairDone = { id = "129973884481865", volume = 0.6, pitch = 1 },
	PerkDeal = { id = "112354439730834", volume = 0.6, pitch = 1 },
	PerkPick = { id = "104418602121798", volume = 0.6, pitch = 1 },
	ComboMultiplier = { id = "100039314718080", volume = 0.6, pitch = 1 },
	-- Juice (reusing ids): a crit's sting over its hit, an elite's defeat, a boss's defeat, a multi-kill (pitched up per kill).
	CritSting = { id = "95119092734589", volume = 0.35, pitch = 1.35 },
	EliteDefeat = { id = "124683773224301", volume = 0.5, pitch = 1.2 },
	BossDefeat = { id = "135985172651187", volume = 1, pitch = 0.8 },
	MultiKill = { id = "100039314718080", volume = 0.4, pitch = 1.1 },
	-- Progress and lobby: an account level-up and a form level-up on the end screen, a form unlocked, an
	-- achievement toast, a daily goal or streak toast, a lobby menu opening and closing, someone joining your party
	-- and a button press.
	LevelUp = { id = "84746174239559", volume = 0.7, pitch = 1 },
	FormLevelUp = { id = "126671274003776", volume = 0.55, pitch = 1 },
	Unlock = { id = "124890851540662", volume = 0.65, pitch = 1 },
	Achievement = { id = "82704509168773", volume = 0.6, pitch = 1 },
	GoalDone = { id = "131876460317635", volume = 0.55, pitch = 1 },
	MenuOpen = { id = "93166044540962", volume = 0.13, pitch = 1 },
	MenuClose = { id = "78870237814475", volume = 0.11, pitch = 1 },
	PartyJoin = { id = "116644296377773", volume = 0.5, pitch = 1 },
	UiClick = { id = "72069736832767", volume = 0.22, pitch = 1 },
	-- UiSounds: the pointer reaching a button, and a click on something that does nothing.
	UiHover = { id = "86401212317505", volume = 0.06, pitch = 1 },
	UiTap = { id = "99284005994838", volume = 0.08, pitch = 1 },
	-- A number ticking up on the end screen (UiJuice.tally; its pitch rises as it counts).
	TallyTick = { id = "72069736832767", volume = 0.12, pitch = 1.1 },
	-- A Tumble Pass tier reached (TumblePassToasts).
	PassTier = { id = "80046877094119", volume = 0.6, pitch = 1 },
	StatusRooted = { id = "115787760852568", volume = 0.4, pitch = 1 },
	StatusStaggered = { id = "120568094346034", volume = 0.35, pitch = 1 },
	StatusSlowed = { id = "77812710200477", volume = 0.4, pitch = 1 },
	StatusRusted = { id = "135246654596086", volume = 0.35, pitch = 1 },
	PurchaseGranted = { id = "117539850088667", volume = 0.7, pitch = 1 },
} :: { [string]: Types.SoundEffect }

-- Damage number colors.
Config.ELEMENT_COLORS = {
	Physical = Color3.fromRGB(255, 255, 255),
	Heavy = Color3.fromRGB(255, 170, 60),
	Water = Color3.fromRGB(80, 170, 255),
	Fire = Color3.fromRGB(255, 90, 40),
	Ice = Color3.fromRGB(170, 235, 255),
	Shock = Color3.fromRGB(255, 240, 80),
	Goo = Color3.fromRGB(130, 230, 90),
	Rust = Color3.fromRGB(200, 110, 50),
	Magic = Color3.fromRGB(220, 120, 255),
} :: { [Types.Element]: Color3 }

-- Statuses (StatusRules). Durations in seconds, damage over time in damage per second.
Config.STATUSES = {
	Frozen = {
		displayName = "Frozen",
		order = 1,
		color = Color3.fromRGB(150, 220, 255),
		duration = 3,
		stacks = 1,
		stun = true,
		cc = "Frozen",
		removes = { "Chilled", "Burning" },
		material = Enum.Material.Ice,
		pose = "Frozen",
	},
	Electrocuted = {
		displayName = "Electrocuted",
		order = 2,
		color = Color3.fromRGB(255, 255, 150),
		duration = 3,
		stacks = 1,
		stun = true,
		cc = "Shocked",
		removes = { "Shocked" },
		material = Enum.Material.Neon,
		pose = "Jitter",
	},
	Shocked = {
		displayName = "Shocked",
		order = 3,
		color = Color3.fromRGB(255, 240, 80),
		duration = 0.6,
		stacks = 1,
		stun = true,
		cc = "Shocked",
		pose = "Jitter",
	},
	Rooted = {
		displayName = "Rooted",
		order = 4,
		color = Color3.fromRGB(120, 160, 60),
		duration = 2.5,
		stacks = 1,
		root = true,
		cc = "Rooted",
		pose = "Struggle",
		sound = "StatusRooted",
	},
	-- Interrupts the enemy's attack; not a stun, it keeps walking.
	Staggered = {
		displayName = "Staggered",
		order = 5,
		color = Color3.fromRGB(255, 230, 140),
		duration = 1.2,
		stacks = 1,
		interrupts = true,
		cc = "Staggered",
		pose = "Wobble",
		sound = "StatusStaggered",
	},
	Burning = {
		displayName = "Burning",
		order = 6,
		color = Color3.fromRGB(255, 120, 40),
		duration = 4,
		stacks = 3,
		dot = 6,
		dotElement = "Fire",
		removes = { "Chilled" },
		blockedBy = { "Wet" },
	},
	Chilled = {
		displayName = "Chilled",
		order = 7,
		color = Color3.fromRGB(170, 235, 255),
		duration = 4,
		stacks = 4,
		speed = 0.5,
		becomes = "Frozen",
		removes = { "Burning" },
		pose = "Slowed",
	},
	Slowed = {
		displayName = "Slowed",
		order = 8,
		color = Color3.fromRGB(130, 230, 90),
		duration = 3,
		stacks = 1,
		speed = 0.6,
		pose = "Slowed",
		sound = "StatusSlowed",
	},
	-- Tar Pit's much stronger slow; short, so it wears off soon after the enemy gets out of the tar.
	Tarred = {
		displayName = "Tarred",
		order = 9,
		color = Color3.fromRGB(70, 60, 45),
		duration = 2,
		stacks = 1,
		speed = 0.3,
		pose = "Slowed",
		sound = "StatusSlowed",
	},
	-- Stacks; its armor takes more damage and Physical and Heavy hits hurt it more.
	Rusted = {
		displayName = "Rusted",
		order = 10,
		color = Color3.fromRGB(200, 110, 50),
		duration = 6,
		stacks = 5,
		damageTaken = 1.25,
		damageTakenFrom = { "Physical", "Heavy" } :: { Types.Element },
		armorDamage = 2,
		material = Enum.Material.CorrodedMetal,
		sound = "StatusRusted",
	},
	Exposed = {
		displayName = "Exposed",
		order = 11,
		color = Color3.fromRGB(255, 80, 120),
		duration = 5,
		stacks = 1,
		damageTaken = 1.3,
	},
	Weakened = {
		displayName = "Weakened",
		order = 12,
		color = Color3.fromRGB(150, 140, 180),
		duration = 5,
		stacks = 1,
		damageDealt = 0.6,
	},
	-- No aura while it lasts.
	Hushed = {
		displayName = "Hushed",
		order = 13,
		color = Color3.fromRGB(200, 220, 255),
		duration = 5,
		stacks = 1,
		hushes = true,
	},
	Bruised = {
		displayName = "Bruised",
		order = 14,
		color = Color3.fromRGB(120, 90, 200),
		duration = 4,
		stacks = 1,
		dot = 6,
		dotElement = "Physical",
	},
	Wet = {
		displayName = "Wet",
		order = 15,
		color = Color3.fromRGB(80, 170, 255),
		duration = 6,
		stacks = 1,
		removes = { "Burning" },
	},
	-- Steam's light burn, which Wet does not put out.
	Scalded = {
		displayName = "Scalded",
		order = 16,
		color = Color3.fromRGB(230, 230, 230),
		duration = 2,
		stacks = 1,
		dot = 4,
		dotElement = "Fire",
	},
	-- From Ice Patches: knocks send it further, as it slides.
	Slippery = {
		displayName = "Slippery",
		order = 17,
		color = Color3.fromRGB(200, 245, 255),
		duration = 1.5,
		stacks = 1,
		knockback = 1.4,
	},
} :: { [Types.StatusId]: Types.StatusStats }

-- All statuses together multiply the damage an enemy takes by at most this much.
Config.DAMAGE_TAKEN_MAX = 1.6

-- Crowd-control diminishing returns (StatusRules.resist): from any source, each effect builds short-term
-- resistance to itself. Heavy enemies also resist knocks through their `knockback`.
Config.CC = {
	Frozen = { step = 0.5, decay = 0.1 },
	Shocked = { step = 0.3, decay = 0.1 },
	Rooted = { step = 0.5, decay = 0.1 },
	Staggered = { step = 0.3, decay = 0.15 },
	Knockback = { step = 0.2, decay = 0.4 },
	Launch = { step = 0.25, decay = 0.4 },
} :: { [Types.CcKind]: Types.CcStats }

-- The status each element's hits add, one stack per hit. Physical, Heavy and Magic add none.
Config.ELEMENT_STATUS = {
	Water = "Wet",
	Fire = "Burning",
	Ice = "Chilled",
	Shock = "Shocked",
	Goo = "Tarred",
	Rust = "Rusted",
} :: { [Types.Element]: Types.StatusId }

-- Status combos, checked in order; the first match replaces the hit's own status.
Config.STATUS_COMBOS = {
	{
		displayName = "Electrocuted",
		status = "Wet",
		element = "Shock",
		damage = 10,
		apply = "Electrocuted",
		spread = 10,
		spreadNeeds = "Wet",
	},
	{ displayName = "Flash Freeze", status = "Wet", element = "Ice", damage = 0, apply = "Frozen" },
	-- Also knocks off the outermost armor piece (ArmorRules.knockOff).
	{ displayName = "Shatter", status = "Frozen", element = "Heavy", damage = 80, knocksArmor = true },
	{ displayName = "Thaw Burst", status = "Frozen", element = "Fire", damage = 50, apply = "Wet" },
	-- The next two make every level 3 pick react with every level 4 pick (user 2026-11-13). Shock through the
	-- ice: ends Frozen. After Electrocuted, so a Wet and Frozen enemy is stunned.
	{ displayName = "Frost Crack", status = "Frozen", element = "Shock", damage = 60 },
	-- Fire on the soaked: a light burn that Wet doesn't put out. After Thaw Burst, the bigger one.
	{ displayName = "Steam Burst", status = "Wet", element = "Fire", damage = 30, apply = "Scalded" },
	-- Fire on the tarred (T4, content evaluation): the tar goes up, a full Burning that Tar Pit's slow holds in the
	-- flames. After Steam Burst, so a Wet and Tarred enemy steams (Wet would put the fire out).
	{ displayName = "Tar Blaze", status = "Tarred", element = "Fire", damage = 25, apply = "Burning", applyStacks = 3 },
} :: { Types.StatusCombo }

-- Seconds between status ticks (expiry and damage over time).
Config.STATUS_TICK = 0.5

-- Floor-cell surfaces (SurfaceRules). Durations in seconds.
Config.SURFACES = {
	Puddle = {
		displayName = "Puddle",
		statuses = { "Wet" },
		duration = 15,
		color = Color3.fromRGB(80, 170, 255),
		material = Enum.Material.Glass,
		transparency = 0.35,
		particles = 0,
	},
	Lava = {
		displayName = "Lava",
		statuses = { "Burning" },
		duration = 8,
		color = Color3.fromRGB(255, 90, 30),
		material = Enum.Material.Neon,
		transparency = 0.1,
		particles = 3,
	},
	IcePatch = {
		displayName = "Ice Patch",
		statuses = { "Chilled", "Slippery" },
		duration = 12,
		color = Color3.fromRGB(190, 240, 255),
		material = Enum.Material.Ice,
		transparency = 0.15,
		particles = 0,
	},
	Goo = {
		displayName = "Goo",
		statuses = { "Tarred" },
		duration = 12,
		color = Color3.fromRGB(130, 230, 90),
		material = Enum.Material.SmoothPlastic,
		transparency = 0.1,
		particles = 0,
	},
	ChargedPuddle = {
		displayName = "Charged Puddle",
		statuses = { "Shocked" },
		duration = 5,
		color = Color3.fromRGB(255, 240, 80),
		material = Enum.Material.Neon,
		transparency = 0.3,
		particles = 4,
	},
	Steam = {
		displayName = "Steam",
		statuses = { "Scalded", "Wet" },
		duration = 5,
		color = Color3.fromRGB(235, 235, 235),
		material = Enum.Material.SmoothPlastic,
		transparency = 0.5,
		particles = 6,
	},
} :: { [Types.SurfaceKind]: Types.SurfaceStats }

-- Surface combos, checked in order; the first match changes the cell. `displayName`: its Codex entry (CodexRules).
Config.SURFACE_COMBOS = {
	{ displayName = "Freeze Over", surface = "Puddle", element = "Ice", becomes = "IcePatch" },
	{ displayName = "Charge Up", surface = "Puddle", element = "Shock", becomes = "ChargedPuddle" },
	{ displayName = "Boil", surface = "Puddle", placed = "Lava", becomes = "Steam" },
	{ displayName = "Quench", surface = "Lava", placed = "Puddle", becomes = "Steam" },
	{ displayName = "Thaw", surface = "IcePatch", element = "Fire", becomes = "Puddle" },
	{ displayName = "Melt", surface = "IcePatch", placed = "Lava", becomes = "Puddle" },
} :: { Types.SurfaceCombo }

-- Seconds between surface ticks (statuses for enemies on them, and expiry).
Config.SURFACE_TICK = 1
-- Seconds a surface fades out over before it ends.
Config.SURFACE_FADE = 2
-- An enemy counts as on a cell up to this far above its top (higher = in the air).
Config.SURFACE_REACH = 1.5
-- Seconds between each step of a spreading combo.
Config.SURFACE_SPREAD_DELAY = 0.12

-- Critical hits (DESIGN: Critical hits): every weapon hit (not arcs, Infusion follow-ups or traps) has `chance` to
-- deal `damage` times as much; an enemy that is Knocked or has one of `primedStatuses` adds `primedChance`.
Config.CRIT = table.freeze({
	chance = 0.1,
	damage = 1.5,
	primedChance = 0.15,
	primedStatuses = { "Exposed", "Staggered" } :: { Types.StatusId },
})

-- How far back the server rewinds enemies to match what a lagging player saw, at most.
Config.HIT_REWIND_MAX = 0.2
-- How early an attack may arrive and still count, for network jitter. It never raises the attack rate.
Config.ATTACK_SLACK = 0.05

-- Seconds an attack sent while a thrown weapon is still out waits for it to come back (the thrower's client
-- sees its own copy land a little sooner or later).
Config.THROWN_QUEUE = 0.4

-- Thrown weapons (boomerangStep): how much faster than `speed` one flies home, how near (studs) the thrower's
-- shoulders it is caught, and the most seconds a throw lasts (it is caught wherever it is then).
Config.THROWN_HOME_SPEED = 2
Config.THROWN_CATCH = 2
Config.THROWN_MAX_TIME = 4
-- Degrees each side of its aim (across the ground) a thrown weapon on its way out curves onto an enemy it hasn't
-- hit, within the rest of its range (user 2026-11-05: chasing a goblin needed a precise crosshair).
Config.THROWN_SEEK_ANGLE = 25

-- Magic missiles: seconds a missile takes to curve from its launch onto its target, the degrees each side of the
-- aim it locks onto an enemy within, and how near (studs) the next target must be once its own is gone.
Config.MISSILE_TURN_TIME = 0.5
Config.MISSILE_LOCK_CONE = 20
Config.MISSILE_RETARGET = 15

-- Random launch tries before a missile launches straight along the aim, and the studs ahead each must be clear.
Config.MISSILE_LAUNCH_TRIES = 4
Config.MISSILE_LAUNCH_CLEAR = 12

-- Arrows: studs flown straight before falling, the fall's acceleration (studs/s^2), and studs past `range` an
-- arrow still flies (a shot at a point `range` away arcs a little longer than that).
Config.ARROW_STRAIGHT = 5
Config.ARROW_GRAVITY = 40
Config.ARROW_OVERFLY = 20
-- Seconds back a target's velocity is measured over for leading, and the most seconds ahead a shot leads it.
Config.ARROW_LEAD_SAMPLE = 0.1
Config.ARROW_LEAD_MAX = 1.5
-- A tap this many seconds before the next attack is ready still attacks once it is (WeaponRules.wantsAttack).
Config.ATTACK_BUFFER = 0.25
-- Attacks chain (jab, hook, kick) while each starts within this many seconds after the last one's interval.
Config.CHAIN_RESET = 0.5

-- Camera. Studs and degrees.
Config.CAMERA_SHOULDER = Vector3.new(2, 0.5, 0)
Config.CAMERA_AIM_SHOULDER = Vector3.new(2.5, 0.75, -4)
Config.CAMERA_FOV = 70
Config.CAMERA_AIM_FOV = 50
Config.CAMERA_MIN_ZOOM = 8
Config.CAMERA_MAX_ZOOM = 24
-- Attacks go where the character faces, turning at most this many degrees toward the crosshair so far
-- shots still land on it (the camera sits beside the character), and pitching at most AIM_MAX_PITCH.
Config.AIM_MAX_YAW = 10
Config.AIM_MAX_PITCH = 80
-- The server allows this many degrees more yaw, since the facing it sees lags the client's (ping plus
-- replication, so a quick camera flick can be far ahead of it).
Config.AIM_SERVER_YAW_SLACK = 90
-- An attack starts where the attacker's client says it did (the server's trusted position runs behind a moving
-- player, so its shots would start a few studs back and miss enemies beside them), when that is at most
-- ATTACK_ORIGIN_TIME seconds of the player's walking plus ATTACK_ORIGIN_SLACK studs from the trusted position
-- and no wall is in between (WeaponRules.originOffset).
Config.ATTACK_ORIGIN_TIME = 0.35
Config.ATTACK_ORIGIN_SLACK = 1.5
-- A burst's later shots follow the enemy its first shot hit while it stays within this many degrees of the
-- burst's aim (WeaponRules.track), so a fast enemy up close can't slip out of the line between shots.
Config.AIM_TRACK_MAX = 30
-- Aim assist (WeaponRules.assist, client-side; the server still checks every hit): an attack turns toward the
-- enemy nearest the crosshair line within a cone of `near` degrees each side at AIM_ASSIST_NEAR studs or
-- closer, narrowing to `far` at AIM_ASSIST_FAR, wider on touch screens. At most AIM_ASSIST_MAX_YAW from facing.
Config.AIM_ASSIST_NEAR = 6
Config.AIM_ASSIST_FAR = 40
Config.AIM_ASSIST_MOUSE = table.freeze({ near = 15, far = 2 })
Config.AIM_ASSIST_TOUCH = table.freeze({ near = 25, far = 5 })
Config.AIM_ASSIST_MAX_YAW = 45
-- Studs of extra reach melee (Arc) swings get, so enemies at the very edge still count.
Config.MELEE_REACH_FORGIVE = 0.5
-- A melee (Arc) hit puts off the enemy's next attack by this many seconds (less its `ccResist`), once per attack, so
-- the player who hits first takes fewer blows (playtest 2026-11-09: melee was too punishing).
Config.MELEE_HIT_DELAY = 0.75

-- Fake physics (EnemyRules.plan). Studs and seconds.
Config.KNOCK_GRAVITY = 120
-- Share of horizontal speed an enemy keeps as a skid when it lands.
Config.KNOCK_SLIDE_KEEP = 0.5
-- How fast a skid slows down, in studs per second per second.
Config.KNOCK_FRICTION = 60
-- Launch speed cap, after knockback scaling.
Config.KNOCK_MAX_SPEED = 160
-- Every enemy can be knocked (user 2026-11-11): its weight and size (`knockback`) and armor only shorten a knock,
-- never below this share of it, so heavy enemies still move a little. Bosses take a Stagger instead
-- (EnemyService.knock), cut short by their ccResist.
Config.KNOCK_MIN_SHARE = 0.12
-- Knocked enemies bounce off walls and floor edges, keeping this share of horizontal speed each time, up to
-- KNOCK_BOUNCES times; after that a wall stops them dead.
Config.KNOCK_BOUNCE_KEEP = 0.6
Config.KNOCK_BOUNCES = 3
-- A wall slam (EnemyRules.plan): hitting a wall head-on at this speed or more stops the enemy against it, pinned
-- for KNOCK_SLAM_PIN seconds, Staggered and hurt (Physical, `perSpeed` per stud per second, at most `max`).
Config.KNOCK_SLAM_SPEED = 30
Config.KNOCK_SLAM_PIN = 0.5
Config.KNOCK_SLAM_DAMAGE = { perSpeed = 1 / 3, max = 25 }

-- Juggle (EnemyRules.juggleCount): hits from different defenses while an enemy is still flying or skidding.
-- Each step past the first adds JUGGLE_DAMAGE of the hit's damage and pays JUGGLE_COINS, split like kill
-- rewards; both stop growing at JUGGLE_MAX. A trap re-arms after JUGGLE_REARM of its cooldown when an enemy
-- another defense hit mid-juggle comes into its zone.
Config.JUGGLE_DAMAGE = 0.25
Config.JUGGLE_COINS = 3
Config.JUGGLE_MAX = 5
Config.JUGGLE_REARM = 0.5

-- Combo Multiplier (EnemyRules.comboMultiplier): a kill's coins and score are multiplied by the entry for the
-- number of distinct statuses on the enemy when it died (first entry = none, the last one from there up).
-- Each kill scores KILL_SCORE times its multiplier, rounded.
Config.COMBO_MULTIPLIER = { 1, 1, 1.5, 2, 2.5, 3 }
Config.KILL_SCORE = 10
-- Death costs score (user 2026-11-16): each time a player goes down the team's run score drops by this much, never
-- below 0 (MatchRules.afterDown). About 5% of a normal run: a 17-wave map at stages 1-5 is some 420-650 kills solo at
-- about 10-16 score each (combos, the stage's Dares), so 5,000-9,000 score.
Config.DOWN_SCORE = 300

-- Threads and perk cards (PerkRules, PerkService; DESIGN: Threads and perk cards). After each won round but the last,
-- every player is dealt PERK_CARDS threads, each with a random Dare on its back, and picks one side of one card.
-- A hand short of threads for the weapon and placed traps is filled with threads for loadout-bar traps not placed yet,
-- then with `repeats` cards (Coin Purse), so it always has PERK_CARDS.
-- Solo there is no timer; in a party the rest have PERK_PICK_TIME seconds from the first pick (then a random thread
-- of theirs is taken, never a Dare; MatchRules.perkEndsAt). A card is Rare with chance THREAD_RARE_CHANCE.
-- Every trap form and the held weapon hold THREAD_SLOTS threads, Common or Rare; no thread twice on one item.
-- Commons and Rares never have a downside. Only Dares trade risk for reward. Fields: Types.PerkStats.
Config.PERK_CARDS = 3
-- A Dare can be taken this many times per team; each time adds its risk and its pay again.
Config.DARE_STACKS = 3
Config.PERK_PICK_TIME = 25
-- Seconds after everyone (solo too) has picked before the picks are taken; a pick can still change (PerkLockAt).
Config.PERK_LOCK_TIME = 3
Config.THREAD_SLOTS = 3
-- Thread tiers (user 2026-11-16): a thread with `steps` is taken in steps I, II, III, each its full value times this
-- share; taking it again raises it in its own slot, and its next step is dealt like any other thread (PerkRules.stepped).
-- 0.9.44.0 Balance pass: 60/80/100% (were 50/75/100%): a run fills few slots twice, so most picks stay at step I.
Config.THREAD_STEPS = { 0.6, 0.8, 1 }
Config.THREAD_RARE_CHANCE = 0.3
-- Kill blasts and hit blasts hit at most this many other enemies.
Config.THREAD_BLAST_MAX = 8
-- A pull's crunch (DefenseStats.crunch): seconds after the pull that the pulled enemies bump together, the most
-- other enemies that add to each one's crunch, and the radius of the blast shown at the trap's middle.
Config.CRUNCH = { delay = 0.35, max = 3, radius = 3 }
-- Seconds between a decoy's pulses (its `decoyPulse`), and most HP a gnome's armor can take off a blow.
Config.THREAD_DECOY_PULSE = 1
-- War Drums: how close (studs) another gnome must be to boost one; grows with the Hut's reach (14 until 0.5.55.1).
Config.THREAD_GNOME_AURA_RADIUS = 17

-- The status bonus shared by the Commons below.
local function against(value: number, statuses: { Types.StatusId }): Types.PerkBonus
	return { against = "Status", value = value, statuses = statuses }
end

Config.PERKS = {
	-- Commons: for any trap or weapon they can change (PerkRules.fitsForm, fitsWeapon).
	Sharpened = {
		displayName = "Sharpened",
		kind = "Common",
		steps = true,
		applies = "Both",
		damage = 1.2,
		big = "+20%",
		line = "More damage on every hit",
	},
	Quickened = {
		displayName = "Quickened",
		kind = "Common",
		steps = true,
		applies = "Both",
		cooldown = 0.88,
		big = "-12%",
		line = "Shorter wait between attacks",
	},
	LongReach = {
		displayName = "Long Reach",
		kind = "Common",
		steps = true,
		applies = "Both",
		reach = 1.2,
		big = "+20%",
		line = "Hits and shots reach further",
	},
	HeavyHands = {
		displayName = "Heavy Hands",
		kind = "Common",
		steps = true,
		applies = "Both",
		knockback = 1.4,
		big = "+40%",
		line = "Hits knock enemies further",
	},
	BigGame = {
		displayName = "Big Game",
		kind = "Common",
		steps = true,
		applies = "Both",
		bonus = { against = "Large", value = 1.4 },
		big = "+40%",
		line = "More damage to big enemies",
	},
	Executioner = {
		displayName = "Executioner",
		kind = "Common",
		steps = true,
		applies = "Both",
		bonus = { against = "LowHp", value = 1.6, threshold = 0.35 },
		big = "+60%",
		line = "More damage to enemies under 35% HP",
	},
	Shatterpoint = {
		displayName = "Shatterpoint",
		kind = "Common",
		steps = true,
		applies = "Both",
		bonus = against(1.48, { "Chilled", "Frozen" }),
		big = "+48%",
		line = "More damage to Chilled or Frozen enemies",
	},
	Scorcher = {
		displayName = "Scorcher",
		kind = "Common",
		steps = true,
		applies = "Both",
		bonus = against(1.4, { "Burning" }),
		big = "+40%",
		line = "More damage to Burning enemies",
	},
	RustBuster = {
		displayName = "Rust Buster",
		kind = "Common",
		steps = true,
		applies = "Both",
		bonus = against(1.48, { "Rusted" }),
		big = "+48%",
		line = "More damage to Rusted enemies",
	},
	SnareHunter = {
		displayName = "Snare Hunter",
		kind = "Common",
		steps = true,
		applies = "Both",
		bonus = against(1.48, { "Rooted" }),
		big = "+48%",
		line = "More damage to Rooted enemies",
	},
	HexHunter = {
		displayName = "Hex Hunter",
		kind = "Common",
		steps = true,
		applies = "Both",
		bonus = against(1.4, { "Exposed", "Weakened", "Hushed" }),
		big = "+40%",
		line = "More damage to Exposed, Weakened or Hushed enemies",
	},
	StormChaser = {
		displayName = "Storm Chaser",
		kind = "Common",
		steps = true,
		applies = "Both",
		bonus = against(1.4, { "Wet", "Shocked" }),
		big = "+40%",
		line = "More damage to Wet or Shocked enemies",
	},
	Bully = {
		displayName = "Bully",
		kind = "Common",
		steps = true,
		applies = "Both",
		bonus = against(1.4, { "Staggered" }),
		big = "+40%",
		line = "More damage to Staggered enemies",
	},
	Pinball = {
		displayName = "Pinball",
		kind = "Common",
		steps = true,
		applies = "Both",
		bonus = { against = "Knocked", value = 1.48 },
		big = "+48%",
		line = "More damage to enemies in the air or sliding from a knock",
	},
	-- Commons for traps only.
	Reinforced = {
		displayName = "Reinforced",
		kind = "Common",
		steps = true,
		applies = "Trap",
		hp = 1.48,
		big = "+48%",
		line = "More HP before it breaks",
	},
	Spillover = {
		displayName = "Spillover",
		kind = "Common",
		applies = "Trap",
		leavesRadius = 2,
		big = "+2 studs",
		line = "Its puddles and patches spread 2 studs further",
	},
	DeepWounds = {
		displayName = "Deep Wounds",
		kind = "Common",
		applies = "Trap",
		stacks = 1,
		big = "+1 stack",
		line = "One more stack of every status it gives",
	},
	Piercing = {
		displayName = "Piercing",
		kind = "Common",
		applies = "Trap",
		pierce = 1,
		big = "+1 enemy",
		line = "Each shot goes through one more enemy",
	},
	MageHunter = {
		displayName = "Mage Hunter",
		kind = "Common",
		steps = true,
		applies = "Trap",
		prey = { tags = { "Caster", "Ranged" } :: { Types.EnemyTag }, damage = 1.28, otherwise = 1 },
		big = "+28%",
		line = "Aims at Casters and Ranged enemies first, and hits them harder",
	},
	BossHunter = {
		displayName = "Boss Hunter",
		kind = "Common",
		steps = true,
		applies = "Trap",
		prey = { tags = { "Elite", "Boss" } :: { Types.EnemyTag }, damage = 1.28, otherwise = 1 },
		big = "+28%",
		line = "Aims at Elites and bosses first, and hits them harder",
	},
	Skyhunter = {
		displayName = "Skyhunter",
		kind = "Common",
		steps = true,
		applies = "Trap",
		prey = { tags = { "Flying" } :: { Types.EnemyTag }, damage = 1.4, otherwise = 1 },
		headroom = 8,
		big = "+40%",
		line = "Aims at flyers first, reaches higher, and hits them harder",
	},
	-- Commons for weapons only.
	WideSwing = {
		displayName = "Wide Swing",
		kind = "Common",
		steps = true,
		applies = "Weapon",
		arc = 40,
		big = "+40°",
		line = "Swings cover a wider arc",
	},
	KeenEye = {
		displayName = "Keen Eye",
		kind = "Common",
		steps = true,
		applies = "Weapon",
		crit = { chance = 0.12, damage = 0, otherwise = 1 },
		big = "+12%",
		line = "Your hits crit more often",
	},
	Deadly = {
		displayName = "Deadly",
		kind = "Common",
		steps = true,
		applies = "Weapon",
		crit = { chance = 0, damage = 3.5, otherwise = 1 },
		big = "×3.5",
		line = "Your crits deal more damage",
	},
	Concussive = {
		displayName = "Concussive",
		kind = "Common",
		applies = "Weapon",
		knockback = 1.5,
		knockbackAdd = 15,
		lift = 10,
		status = "Staggered",
		big = "+50%",
		line = "Hits throw enemies further and Stagger them",
	},
	Bruiser = {
		displayName = "Bruiser",
		kind = "Common",
		applies = "Weapon",
		status = "Bruised",
		big = "Bruises",
		line = "Every hit Bruises the enemy",
	},
	Cinder = {
		displayName = "Cinder",
		kind = "Common",
		applies = "Weapon",
		element = "Fire",
		big = "Fire",
		line = "Each attack's final strike also sets enemies Burning",
	},
	Frost = {
		displayName = "Frost",
		kind = "Common",
		applies = "Weapon",
		element = "Ice",
		big = "Ice",
		line = "Each attack's final strike also Chills enemies",
	},
	Storm = {
		displayName = "Storm",
		kind = "Common",
		applies = "Weapon",
		element = "Shock",
		big = "Shock",
		line = "Each attack's final strike also Shocks enemies",
	},
	Corrode = {
		displayName = "Corrode",
		kind = "Common",
		applies = "Weapon",
		element = "Rust",
		big = "Rust",
		line = "Each attack's final strike also Rusts enemies",
	},
	Ricochet = {
		displayName = "Ricochet",
		kind = "Common",
		applies = "Weapon",
		frameworks = { "Bow", "Crossbow", "Wand" } :: { Types.WeaponFramework },
		arcs = { share = 0.6, radius = 10, cooldown = 0 },
		big = "60%",
		line = "Each hit also jumps to the nearest enemy for 60% damage",
	},
	Rebound = {
		displayName = "Rebound",
		kind = "Common",
		applies = "Weapon",
		frameworks = { "Thrown" } :: { Types.WeaponFramework },
		bounces = 2,
		big = "+2",
		line = "Your throw bounces to 2 more enemies",
	},
	Penetration = {
		displayName = "Penetration",
		kind = "Common",
		applies = "Weapon",
		frameworks = { "Bow", "Crossbow", "Wand" } :: { Types.WeaponFramework },
		pierce = 1,
		big = "+1 enemy",
		line = "Your shots go through one more enemy",
	},
	Livewire = {
		displayName = "Livewire",
		kind = "Common",
		applies = "Weapon",
		arcs = { needs = "Wet", share = 0.5, radius = 12, cooldown = 1, element = "Shock" },
		big = "50%",
		line = "Hitting a Wet enemy arcs Shock to another, once a second",
	},
	Bloodthirst = {
		displayName = "Bloodthirst",
		kind = "Common",
		steps = true,
		applies = "Weapon",
		frameworks = { "Blade", "Blunt", "Polearm", "Unarmed" } :: { Types.WeaponFramework },
		lifesteal = 0.12,
		big = "12%",
		line = "Your hits heal you for part of the damage they deal",
	},
	Spellbreaker = {
		displayName = "Spellbreaker",
		kind = "Common",
		applies = "Weapon",
		spellbreak = { cooldown = 3 },
		big = "Stops casts",
		line = "Hitting an enemy as it casts or draws a shot stops it",
	},
	KillboxMark = {
		displayName = "Killbox Mark",
		kind = "Common",
		steps = true,
		applies = "Weapon",
		killbox = { seconds = 4, bonus = 1.28 },
		big = "+28%",
		line = "Your hits Mark enemies: the next trap hit on them deals more damage",
	},
	FinishersMomentum = {
		displayName = "Finisher's Momentum",
		kind = "Common",
		applies = "Weapon",
		momentum = { radius = 12, interval = 0.8, seconds = 3 },
		big = "-20%",
		line = "A kill near one of your traps speeds your attacks for 3s",
	},
	-- Commons for the player.
	SpringStep = {
		displayName = "Spring Step",
		kind = "Common",
		steps = true,
		applies = "You",
		buff = { kind = "Speed", value = 1.12 },
		big = "+12%",
		line = "You move faster for the whole run",
	},
	ThickSkin = {
		displayName = "Thick Skin",
		kind = "Common",
		steps = true,
		applies = "You",
		buff = { kind = "Resistance", value = 0.12 },
		big = "-12%",
		line = "You take less damage for the whole run",
	},
	CoinPurse = {
		displayName = "Coin Purse",
		kind = "Common",
		applies = "You",
		coins = 150,
		big = "+150",
		line = "Get 150 coins now",
		repeats = true,
	},
	Whetstone = {
		displayName = "Whetstone",
		kind = "Common",
		steps = true,
		applies = "You",
		buff = { kind = "Damage", value = 1.08 },
		big = "+8%",
		line = "Your weapon hits harder for the whole run",
	},
	HeartyStew = {
		displayName = "Hearty Stew",
		kind = "Common",
		steps = true,
		applies = "You",
		buff = { kind = "Regen", value = 1 },
		big = "+1/s",
		line = "You heal over time for the whole run",
	},

	-- Rares: each changes how one item plays. Traps.
	CrashLanding = {
		displayName = "Crash Landing",
		kind = "Rare",
		forms = { "SpringPad" },
		crash = { radius = 5, damage = 2 },
		big = "5 studs",
		line = "Enemies it launches crash into those where they land, hitting and Staggering them",
	},
	StickyLanding = {
		displayName = "Sticky Landing",
		kind = "Rare",
		forms = { "SpringPad" },
		leaves = "Goo",
		leavesRadius = 4,
		big = "Goo",
		line = "Leaves a slowing patch of Goo where it fires",
	},
	WallSlam = {
		displayName = "Wall Slam",
		kind = "Rare",
		forms = { "BatteringRam" },
		wallSlam = 3,
		big = "×3",
		line = "Enemies it rams into a wall take triple slam damage",
	},
	RamSpikes = {
		displayName = "Ram Spikes",
		kind = "Rare",
		forms = { "BatteringRam" },
		extraStatus = "Bruised",
		stacks = 1,
		big = "Bruises",
		line = "Every slam Bruises enemies, 2 stacks at a time",
	},
	RubbleBurst = {
		displayName = "Rubble Burst",
		kind = "Rare",
		forms = { "StoneCrusher" },
		killBlast = { radius = 10, share = 0.6 },
		big = "60%",
		line = "Enemies it kills burst, hitting those around them",
	},
	Pinned = {
		displayName = "Pinned",
		kind = "Rare",
		forms = { "StoneCrusher" },
		pin = 1.5,
		big = "1.5s",
		line = "Enemies it crushes are pinned under the rubble (Rooted); big enemies are only Staggered",
	},
	TwinClaws = {
		displayName = "Twin Claws",
		kind = "Rare",
		forms = { "IronClaw" },
		targets = 1,
		big = "+1 grab",
		line = "Grabs and drags a second enemy each time",
	},
	ScrapClaw = {
		displayName = "Scrap Claw",
		kind = "Rare",
		forms = { "IronClaw" },
		fullSmall = true,
		big = "100%",
		line = "Full damage to the small enemies it drags",
	},
	SkyClaw = {
		displayName = "Sky Claw",
		kind = "Rare",
		forms = { "IronClaw" },
		grabsFlyers = true,
		big = "Flyers",
		line = "Also grabs flyers out of the air and drags them down",
	},
	HeavyHaul = {
		displayName = "Heavy Haul",
		kind = "Rare",
		forms = { "IronClaw" },
		dragsLarge = true,
		dealChance = 0.35,
		big = "Ogres",
		line = "Drags Ogres to the wall too, not just holds them; bosses are still only held",
	},
	Backswing = {
		displayName = "Backswing",
		kind = "Rare",
		forms = { "SwingingLog" },
		returns = true,
		big = "×2",
		line = "Hits again on the way back",
	},
	SpikedLog = {
		displayName = "Spiked Log",
		kind = "Rare",
		forms = { "SwingingLog" },
		extraStatus = "Bruised",
		stacks = 1,
		big = "Bruises",
		line = "Every swing Bruises enemies, 2 stacks at a time",
	},
	Serrated = {
		displayName = "Serrated",
		kind = "Rare",
		forms = { "Thornwheel" },
		extraStatus = "Bruised",
		big = "Bruises",
		line = "Every cut Bruises enemies",
	},
	Buzzsaw = {
		displayName = "Buzzsaw",
		kind = "Rare",
		forms = { "Thornwheel" },
		killBlast = { radius = 8, share = 0.8 },
		big = "80%",
		line = "Enemies it kills burst, hitting those around them",
	},
	IceEdge = {
		displayName = "Ice Edge",
		kind = "Rare",
		forms = { "ChakramLauncher" },
		element = "Ice",
		big = "Ice",
		line = "Its blade Chills everything it cuts",
	},
	HoverBlade = {
		displayName = "Hover Blade",
		kind = "Rare",
		forms = { "ChakramLauncher" },
		hover = { seconds = 1, radius = 3.5, ticks = 4, share = 0.5 },
		big = "1s",
		line = "The blade stops at the end of its flight and spins for a second, cutting everything around it",
	},
	StormFront = {
		displayName = "Storm Front",
		kind = "Rare",
		forms = { "RainCloud" },
		boltEvery = -2,
		boltDamage = 1.5,
		big = "2× bolts",
		line = "Lightning strikes twice as often and 50% harder",
	},
	FlashFlood = {
		displayName = "Flash Flood",
		kind = "Rare",
		forms = { "RainCloud" },
		leavesRadius = 4,
		stacks = 1,
		big = "+4 studs",
		line = "Puddles 4 studs wider, and each hit adds 2 Wet stacks",
	},
	MagmaSpill = {
		displayName = "Magma Spill",
		kind = "Rare",
		forms = { "LavaCauldron" },
		leavesRadius = 4,
		big = "+4 studs",
		line = "Its Lava pool is 4 studs wider",
	},
	BoilOver = {
		displayName = "Boil Over",
		kind = "Rare",
		forms = { "LavaCauldron" },
		returns = true,
		big = "×2",
		line = "Pours twice each time it triggers",
	},
	Inferno = {
		displayName = "Inferno",
		kind = "Rare",
		forms = { "DragonHead" },
		stacks = 2,
		big = "+2 stacks",
		line = "Each breath adds 3 Burning stacks instead of 1",
	},
	FrostBreath = {
		displayName = "Frost Breath",
		kind = "Rare",
		forms = { "DragonHead" },
		element = "Ice",
		big = "Ice",
		line = "Breathes ice: Chills and Freezes instead of burning",
	},
	DeepFreeze = {
		displayName = "Deep Freeze",
		kind = "Rare",
		forms = { "FrostGargoyle" },
		stacks = 2,
		big = "+2 stacks",
		line = "Each spray adds 3 Chilled stacks instead of 1",
	},
	IceSlick = {
		displayName = "Ice Slick",
		kind = "Rare",
		forms = { "FrostGargoyle" },
		leaves = "IcePatch",
		leavesRadius = 4,
		big = "Ice Patch",
		line = "Leaves a patch of ice where it sprays",
	},
	Corrosion = {
		displayName = "Corrosion",
		kind = "Rare",
		forms = { "RustGargoyle" },
		stacks = 2,
		big = "+2 stacks",
		line = "Each spray adds 3 Rusted stacks instead of 1",
	},
	AcidPool = {
		displayName = "Acid Pool",
		kind = "Rare",
		forms = { "RustGargoyle" },
		leaves = "Goo",
		leavesRadius = 4,
		big = "Goo",
		line = "Leaves a pool of slowing Goo where it sprays",
	},
	Skewer = {
		displayName = "Skewer",
		kind = "Rare",
		forms = { "SpikeTiles" },
		pin = 0.8,
		big = "0.8s",
		line = "Spikes Root enemies for 0.8s, so the next jab hits them too; not big enemies",
	},
	Caltrops = {
		displayName = "Caltrops",
		kind = "Rare",
		forms = { "SpikeTiles" },
		extraStatus = "Slowed",
		big = "Slows",
		line = "Spikes Slow every enemy that steps on them",
	},
	BurningTar = {
		displayName = "Burning Tar",
		kind = "Rare",
		forms = { "TarPit" },
		extraStatus = "Burning",
		big = "Burns",
		line = "Tar sets enemies Burning too",
	},
	DeepTar = {
		displayName = "Deep Tar",
		kind = "Rare",
		forms = { "TarPit" },
		leavesRadius = 4,
		big = "+4 studs",
		line = "Its Goo pool is 4 studs wider",
	},
	HotFeet = {
		displayName = "Hot Feet",
		kind = "Rare",
		forms = { "HotCoals" },
		hotFeet = { seconds = 3, every = 0.5, lasts = 2 },
		big = "3s",
		line = "Enemies leave burning footprints of Lava for 3 seconds after they step off",
	},
	Wildfire = {
		displayName = "Wildfire",
		kind = "Rare",
		forms = { "HotCoals" },
		wildfire = 4,
		big = "4 studs",
		line = "At full heat, its hits set enemies within 4 studs of the target Burning too",
	},
	Snapback = {
		displayName = "Snapback",
		kind = "Rare",
		forms = { "Snare" },
		snapback = 8,
		big = "8 studs",
		line = "Its snap yanks the enemy 8 studs back the way it came",
	},
	StickySnare = {
		displayName = "Sticky Snare",
		kind = "Rare",
		forms = { "Snare" },
		leaves = "Goo",
		leavesRadius = 4,
		big = "Goo",
		line = "Leaves a slowing patch of Goo when it snaps",
	},
	ShardBurst = {
		displayName = "Shard Burst",
		kind = "Rare",
		forms = { "IcicleTiles" },
		shardBurst = { radius = 4, stacks = 2 },
		big = "4 studs",
		line = "When an enemy freezes on it, the ice bursts and Chills the enemies around it",
	},
	IceField = {
		displayName = "Ice Field",
		kind = "Rare",
		forms = { "IcicleTiles" },
		leaves = "IcePatch",
		leavesRadius = 4,
		big = "Ice Patch",
		line = "Leaves a patch of ice under enemies",
	},
	Overgrowth = {
		displayName = "Overgrowth",
		kind = "Rare",
		forms = { "BrambleBed" },
		rootsLarge = true,
		big = "Big",
		line = "Roots big enemies too, not just Staggers them; bosses are still only Staggered",
	},
	Bog = {
		displayName = "Bog",
		kind = "Rare",
		forms = { "BrambleBed" },
		leaves = "Goo",
		leavesRadius = 6,
		big = "Goo",
		line = "Turns the whole patch into slowing Goo",
	},
	CrushingPull = {
		displayName = "Crushing Pull",
		kind = "Rare",
		forms = { "LodestoneRune" },
		damage = 4,
		big = "×4",
		line = "Pulled enemies take four times the damage",
	},
	StasisField = {
		displayName = "Stasis Field",
		kind = "Rare",
		forms = { "LodestoneRune" },
		extraStatus = "Slowed",
		big = "Slows",
		line = "Everyone it pulls is Slowed too",
	},
	HexOfFrailty = {
		displayName = "Hex of Frailty",
		kind = "Rare",
		forms = { "JinxSigil" },
		status = "Exposed",
		big = "Exposed",
		line = "Always Exposes: enemies take more from everything",
	},
	HexOfSilence = {
		displayName = "Hex of Silence",
		kind = "Rare",
		forms = { "JinxSigil" },
		status = "Hushed",
		big = "Hushed",
		line = "Always Hushes: enemy casters can't cast",
	},
	HexOfWobbles = {
		displayName = "Hex of Wobbles",
		kind = "Rare",
		forms = { "JinxSigil" },
		status = "Weakened",
		big = "Weakened",
		line = "Always Weakens: enemies deal less damage",
	},
	VolleyFire = {
		displayName = "Volley Fire",
		kind = "Rare",
		forms = { "ArrowTower" },
		volley = 2,
		big = "+2 arrows",
		line = "Fires at 2 more enemies each shot",
	},
	BarbedArrows = {
		displayName = "Barbed Arrows",
		kind = "Rare",
		forms = { "ArrowTower" },
		extraStatus = "Bruised",
		big = "Bruises",
		line = "Every arrow Bruises its target",
	},
	BoltThrower = {
		displayName = "Bolt Thrower",
		kind = "Rare",
		forms = { "Ballista" },
		pierce = 2,
		big = "+2 enemies",
		line = "Each bolt goes through 2 more enemies",
	},
	ExplosiveBolts = {
		displayName = "Explosive Bolts",
		kind = "Rare",
		forms = { "Ballista" },
		splash = 8,
		big = "8 studs",
		line = "Bolts explode, hitting everyone around the target",
	},
	WildArc = {
		displayName = "Wild Arc",
		kind = "Rare",
		forms = { "LightningSpire" },
		chainAny = true,
		big = "All",
		line = "Lightning chains to any enemy, Wet or not",
	},
	TeslaCoil = {
		displayName = "Tesla Coil",
		kind = "Rare",
		forms = { "LightningSpire" },
		volley = 2,
		big = "+2 targets",
		line = "Zaps 2 more enemies each shot",
	},
	FocusedBeam = {
		displayName = "Focused Beam",
		kind = "Rare",
		forms = { "SunPrism" },
		extraStatus = "Exposed",
		big = "Exposes",
		line = "Exposes its target: it takes more damage from everything",
	},
	Refraction = {
		displayName = "Refraction",
		kind = "Rare",
		forms = { "SunPrism" },
		chain = 10,
		big = "10 studs",
		line = "Its beam jumps between enemies within 10 studs",
	},
	MagnetCore = {
		displayName = "Magnet Core",
		kind = "Rare",
		forms = { "BoulderCannon", "WispOrb" },
		magnet = 16,
		big = "Pulls",
		line = "Each wall bounce pulls nearby enemies in",
	},
	SplitShot = {
		displayName = "Split Shot",
		kind = "Rare",
		forms = { "BoulderCannon", "WispOrb" },
		split = 3,
		big = "+3 shots",
		line = "Shots split into 3 after their last bounce",
	},
	HungryWisps = {
		displayName = "Hungry Wisps",
		kind = "Rare",
		forms = { "WispOrb" },
		bounces = 3,
		big = "+3",
		line = "Wisps bounce off walls 3 more times",
	},
	SprayShot = {
		displayName = "Spray Shot",
		kind = "Rare",
		forms = { "BoulderCannon" },
		splash = 6,
		ballHop = 1.6,
		big = "6 studs",
		line = "Boulders burst at each wall and hop high, over small enemies",
	},
	SkippingStone = {
		displayName = "Skipping Stone",
		kind = "Rare",
		forms = { "BoulderCannon" },
		ballHop = 0.4,
		hopLength = 1.8,
		big = "Skips",
		line = "Boulders skip low and far, hitting nearly everything",
	},
	RubberCore = {
		displayName = "Rubber Core",
		kind = "Rare",
		forms = { "BoulderCannon" },
		bounces = 2,
		big = "+2",
		line = "Boulders bounce off walls 2 more times",
	},
	RustingBriars = {
		displayName = "Rusting Briars",
		kind = "Rare",
		forms = { "ThornHedge" },
		extraStatus = "Rusted",
		big = "Rusts",
		line = "Its thorns Rust everything touching it",
	},
	Bloodbriar = {
		displayName = "Bloodbriar",
		kind = "Rare",
		forms = { "ThornHedge" },
		damage = 2.5,
		big = "×2.5",
		line = "Its thorns deal 2.5× damage",
	},

	-- Rares for minions: enough for a summon build of its own.
	IronCaps = {
		displayName = "Iron Caps",
		kind = "Rare",
		forms = { "GnomeHut" },
		gnomeArmor = 0.4,
		big = "-40%",
		line = "Gnomes take 40% less damage",
	},
	WarDrums = {
		displayName = "War Drums",
		kind = "Rare",
		forms = { "GnomeHut" },
		gnomeAura = 0.15,
		big = "+15%",
		line = "Each gnome near another deals more damage (up to +60%)",
	},
	Recruiter = {
		displayName = "Recruiter",
		kind = "Rare",
		forms = { "GnomeHut" },
		gnomeExtra = 1,
		big = "+1",
		line = "One more gnome in every batch",
	},
	LongService = {
		displayName = "Long Service",
		kind = "Rare",
		forms = { "GnomeHut" },
		gnomeLife = 8,
		cooldown = 0.75,
		big = "+8s",
		line = "Gnomes last 8s longer and new ones arrive 25% sooner",
	},
	BurningClubs = {
		displayName = "Burning Clubs",
		kind = "Rare",
		forms = { "GnomeHut" },
		gnomeStatus = "Burning",
		big = "Burns",
		line = "Every gnome hit sets enemies Burning",
	},
	LastLaugh = {
		displayName = "Last Laugh",
		kind = "Rare",
		forms = { "GnomeHut" },
		gnomeBlast = { radius = 10, damage = 3 },
		big = "×3",
		line = "A gnome that falls blows up around itself",
	},
	-- Contract Rares: each works only for that contract's gnomes (`contract`), so it's dealt only once the player has a
	-- Hut on it.
	LuckyCharm = {
		displayName = "Lucky Charm",
		kind = "Rare",
		forms = { "GnomeHut" },
		gnomeCharm = { radius = 12, heal = 0.25, ward = 0.3, time = 4 },
		contract = "Jinxer",
		big = "-30%",
		line = "Jinxers bless nearby gnomes: heal them and cut damage they take",
	},
	ScatterShot = {
		displayName = "Scatter Shot",
		kind = "Rare",
		forms = { "GnomeHut" },
		gnomeScatter = { count = 2, radius = 6, damage = 0.6 },
		contract = "Slingshot",
		big = "+2",
		line = "Slingshot pebbles shatter into 2 more enemies nearby",
	},
	SharpStones = {
		displayName = "Sharp Stones",
		kind = "Rare",
		forms = { "GnomeHut" },
		gnomeCrit = { count = 3, damage = 3 },
		contract = "Slingshot",
		big = "×3",
		line = "Every 3rd Slingshot pebble hits ×3 through armor",
	},
	SpikedDummy = {
		displayName = "Spiked Dummy",
		kind = "Rare",
		forms = { "DecoyDummy" },
		decoyPulse = { radius = 8, damage = 12 },
		big = "12 / s",
		line = "Hurts every enemy within 8 studs each second",
	},
	JinxedDoll = {
		displayName = "Jinxed Doll",
		kind = "Rare",
		forms = { "DecoyDummy" },
		decoyPulse = { radius = 10, damage = 0, status = "Exposed" },
		big = "Exposes",
		line = "Exposes every enemy within 10 studs",
	},
	BoomDummy = {
		displayName = "Boom Dummy",
		kind = "Rare",
		forms = { "DecoyDummy" },
		decoyBlast = { radius = 14, damage = 120 },
		big = "120",
		line = "Blows up when it breaks, hitting everyone around it",
	},

	-- Rares for support traps.
	FullBloom = {
		displayName = "Full Bloom",
		kind = "Rare",
		forms = { "HealingFlower" },
		heal = 2,
		big = "×2",
		line = "Heals twice as fast",
	},
	Thornguard = {
		displayName = "Thornguard",
		kind = "Rare",
		forms = { "HealingFlower" },
		resistBuff = 0.2,
		big = "-20%",
		line = "Players in it also take less damage",
	},
	WarCry = {
		displayName = "War Cry",
		kind = "Rare",
		forms = { "WarBanner" },
		damageBuff = 1.25,
		big = "+25%",
		line = "Players in it also deal more damage",
	},
	IronStandard = {
		displayName = "Iron Standard",
		kind = "Rare",
		forms = { "WarBanner" },
		resistBuff = 0.15,
		big = "-15%",
		line = "Players in it take even less damage",
	},
	BigBounty = {
		displayName = "Big Bounty",
		kind = "Rare",
		forms = { "BountyBoard" },
		bountyCoins = 2,
		big = "×2",
		line = "Bounties pay twice the coins",
	},
	WantedPosters = {
		displayName = "Wanted Posters",
		kind = "Rare",
		forms = { "BountyBoard" },
		bounties = 3,
		big = "+3",
		line = "Puts up 3 more Bounties each wave",
	},
	Overflow = {
		displayName = "Overflow",
		kind = "Rare",
		forms = { "ManaCrystal" },
		cooldownCut = 0.1,
		big = "-10%",
		line = "Traps in it fire even sooner",
	},
	PowerSurge = {
		displayName = "Power Surge",
		kind = "Rare",
		forms = { "ManaCrystal" },
		crystalPower = 1.2,
		big = "+20%",
		line = "Traps in it also deal more damage",
	},

	-- Rares: weapons.
	ChainBolts = {
		displayName = "Chain Bolts",
		kind = "Rare",
		weapons = { "RepeaterCrossbow" },
		arcs = { share = 0.6, radius = 10, cooldown = 0, count = 2 },
		big = "+2 hits",
		line = "Each bolt also jumps to 2 nearby enemies",
	},
	HailOfBolts = {
		displayName = "Hail of Bolts",
		kind = "Rare",
		weapons = { "RepeaterCrossbow" },
		everyNth = { count = 5, damage = 4 },
		big = "×4",
		line = "Every 5th bolt deals four times the damage",
	},
	BoltBurst = {
		displayName = "Bolt Burst",
		kind = "Rare",
		weapons = { "Arbalest" },
		blast = { radius = 8, share = 0.5, cooldown = 0 },
		big = "50%",
		line = "Bolts explode, hitting everyone around the target",
	},
	Penetrator = {
		displayName = "Penetrator",
		kind = "Rare",
		weapons = { "Arbalest" },
		pierce = 3,
		big = "+3 enemies",
		line = "Bolts go through 3 more enemies",
	},
	Snag = {
		displayName = "Snag",
		kind = "Rare",
		weapons = { "HookCrossbow" },
		status = "Rooted",
		big = "Roots",
		line = "Hooked enemies are Rooted in place",
	},
	BarbedHook = {
		displayName = "Barbed Hook",
		kind = "Rare",
		weapons = { "HookCrossbow" },
		status = "Bruised",
		damage = 1.5,
		big = "+50%",
		line = "Stronger hook, and every hit Bruises",
	},
	Shockwave = {
		displayName = "Shockwave",
		kind = "Rare",
		weapons = { "WarHammer" },
		blast = { radius = 8, share = 0.5, cooldown = 0 },
		big = "50%",
		line = "Each hit also hits everyone near the target for 50% damage",
	},
	BowlingBlow = {
		displayName = "Bowling Blow",
		kind = "Rare",
		weapons = { "WarHammer" },
		bowl = { length = 10, share = 0.5 },
		big = "50%",
		line = "The hard third blow bowls its target through the enemies behind it, hitting and Staggering them",
	},
	Crater = {
		displayName = "Crater",
		kind = "Rare",
		weapons = { "Maul" },
		trail = { surface = "Goo", radius = 8, cooldown = 1 },
		big = "Goo",
		line = "Every blow leaves a slowing crater of Goo",
	},
	Shrapnel = {
		displayName = "Shrapnel",
		kind = "Rare",
		weapons = { "Maul" },
		shrapnel = { radius = 6, share = 0.3, armorShare = 1 },
		big = "100%",
		line = "Every blow sprays shrapnel at the enemies around; armor it breaks flies off at full damage",
	},
	ChainReaction = {
		displayName = "Chain Reaction",
		kind = "Rare",
		weapons = { "Flail" },
		arcs = { share = 0.5, radius = 12, cooldown = 0, count = 2 },
		big = "+2 hits",
		line = "Each hit also jumps to 2 nearby enemies",
	},
	SpikedBall = {
		displayName = "Spiked Ball",
		kind = "Rare",
		weapons = { "Flail" },
		status = "Bruised",
		knockback = 1.3,
		big = "Bruises",
		line = "Every hit Bruises and throws enemies further",
	},
	Flurry = {
		displayName = "Flurry",
		kind = "Rare",
		weapons = { "Unarmed" },
		everyNth = { count = 3, damage = 3 },
		big = "×3",
		line = "Every 3rd punch deals triple damage",
	},
	VampiricFists = {
		displayName = "Vampiric Fists",
		kind = "Rare",
		weapons = { "Unarmed" },
		killHeal = 10,
		big = "+10 HP",
		line = "Each kill heals you 10 HP",
	},
	Riposte = {
		displayName = "Riposte",
		kind = "Rare",
		weapons = { "ShortSword" },
		riposte = 3,
		big = "×3",
		line = "After an enemy hits you, your next hit deals triple damage",
	},
	BloodDrinker = {
		displayName = "Blood Drinker",
		kind = "Rare",
		weapons = { "ShortSword" },
		killHeal = 8,
		big = "+8 HP",
		line = "Each kill heals you 8 HP",
	},
	SweepingWave = {
		displayName = "Sweeping Wave",
		kind = "Rare",
		weapons = { "Greatsword" },
		blast = { radius = 8, share = 0.4, cooldown = 0 },
		big = "40%",
		line = "Each hit also hits everyone near the target for 40% damage",
	},
	FullSwing = {
		displayName = "Full Swing",
		kind = "Rare",
		weapons = { "Greatsword" },
		fullSwing = { length = 8, width = 3, share = 0.6 },
		big = "+8 studs",
		line = "At full Momentum, each swing sends a wave on ahead, hitting enemies up to 8 studs further",
	},
	TwinBite = {
		displayName = "Twin Bite",
		kind = "Rare",
		weapons = { "TwinDaggers" },
		echo = { share = 0.5, delay = 0.15 },
		big = "+50%",
		line = "Each hit lands again a moment later for 50% damage",
	},
	KillingSpree = {
		displayName = "Killing Spree",
		kind = "Rare",
		weapons = { "TwinDaggers" },
		momentum = { radius = 1000, interval = 0.7, seconds = 3 },
		big = "-30%",
		line = "A kill speeds up your attacks for 3 seconds",
	},
	Impale = {
		displayName = "Impale",
		kind = "Rare",
		weapons = { "Spear" },
		status = "Rooted",
		big = "Roots",
		line = "Thrusts Root enemies in place",
	},
	Piston = {
		displayName = "Piston",
		kind = "Rare",
		weapons = { "Spear" },
		everyNth = { count = 3, damage = 3 },
		big = "×3",
		line = "Every 3rd thrust deals triple damage",
	},
	ReapingArc = {
		displayName = "Reaping Arc",
		kind = "Rare",
		weapons = { "Halberd" },
		killBlast = { radius = 10, share = 0.75 },
		big = "75%",
		line = "Enemies it kills burst, hitting those around them",
	},
	GuardBreaker = {
		displayName = "Guard Breaker",
		kind = "Rare",
		weapons = { "Halberd" },
		status = "Rusted",
		big = "Rusts",
		line = "Every hit Rusts armor away",
	},
	ForkedSpark = {
		displayName = "Forked Spark",
		kind = "Rare",
		weapons = { "SparkWand" },
		arcs = { share = 0.6, radius = 12, cooldown = 0, count = 2 },
		big = "+2 hits",
		line = "Each bolt also jumps to 2 nearby enemies",
	},
	StaticBurst = {
		displayName = "Static Burst",
		kind = "Rare",
		weapons = { "SparkWand" },
		blast = { radius = 8, share = 0.5, cooldown = 0 },
		big = "50%",
		line = "Bolts burst, hitting everyone around the target",
	},
	SearingBeam = {
		displayName = "Searing Beam",
		kind = "Rare",
		weapons = { "SunbeamStaff" },
		status = "Burning",
		big = "Burns",
		line = "The beam sets enemies Burning",
	},
	PrismBeam = {
		displayName = "Prism Beam",
		kind = "Rare",
		weapons = { "SunbeamStaff" },
		arcs = { share = 0.5, radius = 12, cooldown = 0, count = 2 },
		big = "+2 hits",
		line = "The beam also jumps to 2 nearby enemies",
	},
	CurseChain = {
		displayName = "Curse Chain",
		kind = "Rare",
		weapons = { "JinxBook" },
		status = "Weakened",
		arcs = { share = 0.5, radius = 12, cooldown = 0 },
		big = "Weakens",
		line = "Runes Weaken enemies and jump to another",
	},
	SoulHarvest = {
		displayName = "Soul Harvest",
		kind = "Rare",
		weapons = { "JinxBook" },
		killHeal = 8,
		big = "+8 HP",
		line = "Each kill heals you 8 HP",
	},
	SplitArrow = {
		displayName = "Split Arrow",
		kind = "Rare",
		weapons = { "Longbow" },
		arcs = { share = 0.5, radius = 12, cooldown = 0, count = 3 },
		big = "+3 hits",
		line = "Each arrow splits, hitting 3 nearby enemies too",
	},
	PiercingShot = {
		displayName = "Piercing Shot",
		kind = "Rare",
		weapons = { "Longbow" },
		pierce = 2,
		big = "+2 enemies",
		line = "Arrows go through 2 more enemies",
	},
	Barrage = {
		displayName = "Barrage",
		kind = "Rare",
		weapons = { "Shortbow" },
		everyNth = { count = 4, damage = 3 },
		big = "×3",
		line = "Every 4th arrow deals triple damage",
	},
	FireArrows = {
		displayName = "Fire Arrows",
		kind = "Rare",
		weapons = { "Shortbow" },
		trail = { surface = "Lava", radius = 4, cooldown = 1.5 },
		big = "Lava",
		line = "Arrows leave a patch of Lava where they hit",
	},
	ExplosiveTips = {
		displayName = "Explosive Tips",
		kind = "Rare",
		weapons = { "VolleyBow" },
		blast = { radius = 6, share = 0.4, cooldown = 0 },
		big = "40%",
		line = "Arrows burst, hitting everyone around the target",
	},
	PoisonCloud = {
		displayName = "Poison Cloud",
		kind = "Rare",
		weapons = { "VolleyBow" },
		trail = { surface = "Goo", radius = 4, cooldown = 1 },
		big = "Goo",
		line = "Arrows leave slowing Goo where they hit",
	},
	ReturningEdge = {
		displayName = "Returning Edge",
		kind = "Rare",
		weapons = { "Boomerang" },
		bounces = 3,
		big = "+3",
		line = "Bounces to 3 more enemies",
	},
	Firebrand = {
		displayName = "Firebrand",
		kind = "Rare",
		weapons = { "Boomerang" },
		trail = { surface = "Lava", radius = 4, cooldown = 1 },
		big = "Lava",
		line = "Leaves a patch of Lava where it hits",
	},
	ClusterBomb = {
		displayName = "Cluster Bomb",
		kind = "Rare",
		weapons = { "AlchemistBombs" },
		killBlast = { radius = 12, share = 0.75 },
		big = "75%",
		line = "Enemies it kills burst, hitting those around them",
	},
	Incendiary = {
		displayName = "Incendiary",
		kind = "Rare",
		weapons = { "AlchemistBombs" },
		trail = { surface = "Lava", radius = 8, cooldown = 0.5 },
		big = "Lava",
		line = "Bombs leave a wide patch of Lava where they hit",
	},

	-- Dares: the only cards with a downside.
	Ironclad = {
		displayName = "Ironclad",
		kind = "Dare",
		armor = { "Helmet" },
		armorChance = 0.35,
		coins = 8,
		score = 10,
		line = "More enemies wear armor, and pay for it",
	},
	Glowing = {
		displayName = "Glowing",
		kind = "Dare",
		auras = { "Swift", "Jamming", "Mending", "Warding", "Gloom" },
		auraChance = 0.2,
		coins = 10,
		score = 15,
		line = "More enemies carry auras, and pay for it",
	},
	Horde = {
		displayName = "Horde",
		kind = "Dare",
		extraChance = 0.25,
		waveCoins = 40,
		score = 12,
		line = "More enemies each wave, more coins per wave",
	},
	Hasty = {
		displayName = "Hasty",
		kind = "Dare",
		speed = 1.15,
		coins = 5,
		score = 8,
		line = "Every enemy is faster, and pays for it",
	},
	ThickHide = {
		displayName = "Thick Hide",
		kind = "Dare",
		hp = 1.25,
		coins = 6,
		score = 10,
		line = "Every enemy is tougher, and pays for it",
	},
	Crowned = {
		displayName = "Crowned",
		kind = "Dare",
		eliteChance = 0.06,
		coins = 15,
		score = 20,
		line = "More Elites appear, and pay for it",
	},
	Shieldwall = {
		displayName = "Shieldwall",
		kind = "Dare",
		armor = { "Shield" },
		armorChance = 0.3,
		coins = 8,
		score = 10,
		line = "More enemies carry shields, and pay for it",
	},
	-- Dares that bring a kind forward (content evaluation D2): more of it from the first wave, and its kills pay.
	SkyRaid = {
		displayName = "Sky Raid",
		kind = "Dare",
		brings = { kind = "GliderGoblin", chance = 0.15, icon = "Flying" },
		coins = 6,
		score = 10,
		line = "More Glider Goblins each wave, and they pay for it",
	},
	Hexed = {
		displayName = "Hexed",
		kind = "Dare",
		brings = { kind = "OrcShaman", chance = 0.08, icon = "Caster" },
		coins = 10,
		score = 15,
		line = "More Orc Shamans each wave, and they pay for it",
	},
} :: { [Types.PerkId]: Types.PerkStats }

return Config

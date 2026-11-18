--!strict
-- What a saved profile holds (Profiles) and the migrations that bring older saves up to date. Pure logic, no
-- Instances, so it can be tested through MCP. Whenever the shape changes: bump VERSION, change the template and
-- Data, and add MIGRATIONS[old version] turning a save of that version into the next one. Keys a migration
-- doesn't touch are filled from the template afterwards (Profile:Reconcile), so adding a key needs no migration.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local DailyBoxRules = require(ReplicatedStorage.Shared.DailyBoxRules)
local PlaytimeRules = require(ReplicatedStorage.Shared.PlaytimeRules)
local RewardRules = require(ReplicatedStorage.Shared.RewardRules)
local StatsRules = require(ReplicatedStorage.Shared.StatsRules)
local UnlockRules = require(ReplicatedStorage.Shared.UnlockRules)

export type Data = {
	version: number,
	-- PurchaseIds of the latest developer product receipts granted to this player, oldest first.
	receipts: { string },
	-- Each form's saved XP (FormLevels), by WeaponId or DefenseId.
	forms: { [string]: number },
	-- Account XP (AccountLevel) and the level whose reward track entry was paid last (1, a new account's level, for
	-- none).
	accountXp: number,
	trackPaid: number,
	-- Saved currency (DESIGN: Cogs).
	cogs: number,
	-- Owned TitleIds and CosmeticIds (Config.TITLES, Config.COSMETICS), first earned first, and the equipped title
	-- ("" for none). Mastery skins aren't saved (CosmeticRules.owned). `equipped`: the cosmetic in each slot
	-- (CosmeticRules.SLOTS), empty slots left out.
	titles: { string },
	cosmetics: { string },
	-- The `cosmetics` bought with Cogs on the Cog Shelf (CogShelf), first first: not Robux-bought, so a wipe drops them.
	cogBought: { string },
	equipped: { [string]: string },
	title: string,
	-- Earned achievements (Config.ACHIEVEMENTS), first earned first, and the run counters they count
	-- (AchievementRules.RUN_STATS), added up over every run.
	achievements: { string },
	counters: { [string]: number },
	-- Owned forms past the starter pool (Common.Unlocks, UnlockRules), first first: bought with Cogs, or given (Keep It; level picks before 0.7.8.0).
	-- `bought` counts the Cog ones (their price scale).
	unlocks: { string },
	bought: number,
	-- The daily deal forms bought on UTC day `day` (UnlockRules.deals), so that day's roll stays put.
	deals: { day: number, taken: { string } },
	-- Today's daily goals (Common.DailyGoals, DailyRules): the UTC day they're for, the goal ids dealt that day (nil
	-- until dealt), each one's progress by id, and the helper bonuses paid that day (nil for none).
	daily: { day: number, goals: { string }?, progress: { [string]: number }, helped: number? },
	-- The login streak in days and the last UTC day it counted (0 for never).
	streak: number,
	streakDay: number,
	-- Lifetime match stats (Common.LifetimeStats): every run's stats added up, the best single run, the runs
	-- played (ones whose combat began) and the last run (StatsRules.Run, result "" for none yet).
	lifetime: StatsRules.PlayerRecord,
	best: StatsRules.Best,
	-- The best single run of each kind (Types.RunKind): the board sections' Best Run Score (LeaderboardRules).
	kindBest: { [string]: StatsRules.Best },
	runs: number,
	lastRun: StatsRules.Run,
	-- A tester's cheat mode (TestRules.MODES; "" off). While it is on they play on a throwaway copy (Profiles.useCopy)
	-- and only this field of the real profile changes.
	cheats: string,
	-- The Settings menu's choices that differ from the defaults, by SettingsRules id (Common.Settings).
	settings: { [string]: string },
	-- What each lobby tile showed when last opened, by BadgeRules tile (Common.Seen).
	seen: { [string]: number },
	-- Times each game tip showed, by TipRules id (TipService).
	tips: { [string]: number },
	-- Saved loadouts (the Loadout Presets pass, PresetRules), by index as a string; empty ones left out.
	presets: { [string]: { weapon: string, traps: { string } } },
	-- The current loadout (Common.SavedLoadout): the weapon and the traps in slot order, no gaps; checked against the
	-- pool and open slots wherever it's used (PresetRules.apply).
	loadout: { weapon: string, traps: { string } },
	-- The XP Boost's end (os.time(); 0 for none) and whether a watched ad doubles the next run (Common.XpBoosts).
	xpBoostUntil: number,
	adXpRun: boolean,
	-- The locked forms Robux unlock purchases unlock, by product, oldest first (UnlockRules.RobuxPicks; Common.RobuxUnlocks),
	-- each added just before its prompt and taken by its receipt.
	robuxPicks: UnlockRules.RobuxPicks,
	-- The forms Robux unlocks (Keep It too) unlocked: Robux-bought, so a wipe keeps them (and their unlocks).
	kept: { string },
	-- The Starter Pack (Common.StarterPack, Config.STARTER_PACK): bought (once ever, kept by a test wipe), and the
	-- weapon and trap picked for it ("" for none), set just before its prompt.
	starterPack: boolean,
	starterPick: { weapon: string, trap: string },
	-- Unlock Everything (Common.Everything, EverythingRules; 0.10.21.0): bought, so its covered passes count as owned
	-- (Marketplace.ownsPass) and its launch cosmetics are in `cosmetics`. Robux-bought: a wipe keeps it.
	everything: boolean,
	-- The Unlock Everything tier (EverythingRules.PRODUCTS key) offered by the latest prompt still open or bought, ""
	-- for none: a receipt grants only for that tier or a dearer one (Common.Everything).
	everythingAsked: string,
	-- Cheat mode New player's copy (TestTools; a profile without `cheatCopy`), saved as the tester leaves a place so
	-- the next one picks it up; {} for none. Only while `cheats` is "Fresh".
	cheatCopy: { [string]: any },
	-- The Tumble Pass (Common.TumblePass, TumblePassRules): its pass XP, the last track tier paid on each track and
	-- the last tier paid as bonus Cogs past the track's end.
	tumblePass: { xp: number, freePaid: number, paidPaid: number, bonusPaid: number },
	-- Banked run rewards not accepted yet (Common.RewardInbox, RewardRules), shown on the end screen or in the lobby.
	rewards: RewardRules.Inbox,
	-- Map progress (Common.MapProgress, EmblemRules): per campaign map, the highest stage cleared and cleared solo
	-- (Config.STAGES; before 0.6 these were Easy/Normal/Hard as 1-3, which are stages 1-3 now); maps with no clear
	-- left out.
	maps: { [string]: { cleared: number, solo: number } },
	-- Campaign maps bought with Cogs (Common.MapProgress, EmblemRules.mapPrice; the free map left out), sorted.
	ownedMaps: { string },
	-- The tutorial match (TutorialRules, Common.TutorialFlag): 0 = not played (the lobby sends them to it), 1 =
	-- finished or skipped, 2 = their first match after it is done (the end screen's offer to replay it is used up).
	tutorial: number,
	-- Codex entries found (Common.Codex, CodexRules keys), first found first.
	codex: { string },
	-- The last Weekly Challenge week (ChallengeRules.week) whose win bonus was paid (Common.ChallengeBonus; 0 none).
	challengeWeek: number,
	-- The last Daily Challenge day (ChallengeRules.day) whose win bonus was paid (Common.ChallengeBonus; 0 none).
	challengeDay: number,
	-- The consumable stock (Common.Stock, StockRules): how many of each good, by good id; none left out.
	stock: { [string]: number },
	-- Playtime rewards (Common.Playtime, PlaytimeRules): the session's clock, and the Playtime Boost's end
	-- (server time, like `xpBoostUntil`; 0 for none).
	playtime: PlaytimeRules.Clock,
	playBoostUntil: number,
	-- The daily box (Common.DailyBox, DailyBoxRules): the last UTC day each box was opened, and the pieces of each
	-- box-only cosmetic so far (kept once it's finished).
	dailyBox: DailyBoxRules.State,
	boxPieces: DailyBoxRules.Pieces,
	-- The first-session funnel (Common.Onboarding): the last step logged (0 none), and the visits so far (joins
	-- not from a teleport).
	onboard: number,
	sessions: number,
}

local ProfileSchema = {}

ProfileSchema.VERSION = 13
-- Receipt ids a profile keeps; Roblox only retries a player's few latest unfinished receipts.
ProfileSchema.RECEIPTS_KEPT = 100

function ProfileSchema.template(): Data
	return {
		version = ProfileSchema.VERSION,
		receipts = {},
		forms = {},
		accountXp = 0,
		trackPaid = 1,
		cogs = 0,
		titles = {},
		cosmetics = {},
		cogBought = {},
		equipped = {},
		title = "",
		achievements = {},
		counters = {},
		unlocks = {},
		bought = 0,
		deals = { day = 0, taken = {} },
		daily = { day = 0, progress = {} },
		streak = 0,
		streakDay = 0,
		lifetime = StatsRules.newPlayer(),
		best = StatsRules.newBest(),
		kindBest = { Competitive = StatsRules.newBest(), Casual = StatsRules.newBest() },
		runs = 0,
		lastRun = StatsRules.newRun(),
		cheats = "",
		settings = {},
		seen = {},
		tips = {},
		presets = {},
		loadout = { weapon = Config.DEFAULT_WEAPON, traps = table.clone(Config.DEFAULT_TRAPS) :: { string } },
		xpBoostUntil = 0,
		adXpRun = false,
		robuxPicks = {},
		kept = {},
		starterPack = false,
		starterPick = { weapon = "", trap = "" },
		everything = false,
		everythingAsked = "",
		cheatCopy = {},
		tumblePass = { xp = 0, freePaid = 0, paidPaid = 0, bonusPaid = 0 },
		rewards = RewardRules.empty(),
		maps = {},
		ownedMaps = {},
		tutorial = 0,
		codex = {},
		challengeWeek = 0,
		challengeDay = 0,
		stock = {},
		playtime = PlaytimeRules.newClock(),
		playBoostUntil = 0,
		dailyBox = DailyBoxRules.newState(),
		boxPieces = {},
		onboard = 0,
		sessions = 0,
	}
end

-- MIGRATIONS[n] changes a version n save, in place, into version n + 1. Saves older than RELEASE never get here.
local MIGRATIONS: { [number]: (save: { [string]: any }) -> () } = {}

-- The release (0.10.37.0, user 2026-11-18): every save older than this version, all made by test builds, starts
-- over as a new player's, purchases and settings too (nobody had bought anything for real yet).
ProfileSchema.RELEASE = 13

-- Brings `save` up to VERSION in place (a save without a version counts as version 1; one older than RELEASE
-- becomes a new player's). Returns false, leaving it untouched, when it was written by a newer version of the
-- game than this server's.
function ProfileSchema.migrate(save: { [string]: any }): boolean
	local version = if typeof(save.version) == "number" then save.version else 1
	if version > ProfileSchema.VERSION then
		return false
	end
	if version < ProfileSchema.RELEASE then
		for key in table.clone(save) do
			save[key] = nil
		end
		for key, value in ProfileSchema.template() :: { [string]: any } do
			save[key] = value
		end
		return true
	end
	while version < ProfileSchema.VERSION do
		local migration = MIGRATIONS[version]
		assert(migration, `No profile migration from version {version}`)
		migration(save)
		version += 1
	end
	save.version = version
	return true
end

-- Resets `data` in place to a fresh profile, keeping nothing but its purchase receipts.
function ProfileSchema.reset(data: Data)
	local save = data :: { [string]: any }
	local receipts = if type(save.receipts) == "table" then save.receipts else {}
	for key in table.clone(save) do
		save[key] = nil
	end
	for key, value in ProfileSchema.template() :: { [string]: any } do
		save[key] = value
	end
	save.receipts = receipts
end

-- Records receipt `purchaseId` in `data`, dropping the oldest past RECEIPTS_KEPT.
function ProfileSchema.addReceipt(data: Data, purchaseId: string)
	if table.find(data.receipts, purchaseId) then
		return
	end
	table.insert(data.receipts, purchaseId)
	while #data.receipts > ProfileSchema.RECEIPTS_KEPT do
		table.remove(data.receipts, 1)
	end
end

return ProfileSchema

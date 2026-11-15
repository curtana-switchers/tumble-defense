--!strict
-- Banks what each player's run earned into their profile: the form XP (LevelRules.xp) of their match stats
-- (StatsService, FormLevels.bank) and the account XP (AccountRules.xp) of the waves cleared while they were in the
-- match, plus the win, with the run's Cogs (AccountRules.cogs, AccountLevel.bank), and the run's achievement
-- counters (AchievementRules.RUN_STATS, Achievements.record, also today's goals: DailyGoals.record), and the run's
-- stats into their lifetime ones with the run itself as their last run (LifetimeStats.bank). Banked at the end of
-- the match, and when they leave or are teleported mid-run (Profiles.onLeaving). Every bank also goes into the
-- player's rewards inbox (RewardInbox) with the Tumble Pass XP it gave, which the end screen and the lobby show. Only what wasn't banked yet is added, so a player who leaves and rejoins banks the rest
-- later. The test range banks nothing. Form XP is multiplied (BoostRules.multiplier: the Double XP pass, the XP Boost
-- and the Playtime Boost (Common.Playtime) while on or on at any point since the run's combat began, and a lobby
-- ad's doubled run, taken at the first bank
-- after combat began), each bank topping the run up to its whole XP times the multiplier, so an XP Boost bought on
-- the end screen (XpBoosts.onGranted) banks the rest of the ended run into the inbox. At
-- the end each player gets the locked forms they may keep (BoostRules.ATTR.KeepIt, Common.RobuxUnlocks). A won full run
-- (not a tutorial one; the tutorial's first win earns Tinker's Keep's, `finish`) earns each player its map's emblem
-- pieces (Common.MapProgress), their one-off Cogs banked
-- with the run's and named in the player attribute EMBLEM_ATTR for the end screen; every full run's numbers go to
-- its map and stage's "Maps" leaderboards (Leaderboards.submitRun). A Weekly Challenge run (`start`'s `week`) earns no
-- emblems and goes on the week's board instead (Leaderboards.submitChallenge, solo or team); a player's first win of
-- the week pays Config.CHALLENGE.bonus once (Common.ChallengeBonus), named in EMBLEM_ATTR like an emblem's Cogs. Its
-- forms play at a pinned level, so only forms the player owns bank XP there. An Endless run's waves go on the Endless
-- boards (Leaderboards.submitEndless) at each leg's end and the run's, never emblems or map boards. Each run goes on
-- its kind's section of these run boards (`start`'s `competitive`; the Weekly's are Competitive only).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local AccountLevel = require(ServerScriptService.Common.AccountLevel)
local AccountRules = require(ReplicatedStorage.Shared.AccountRules)
local AchievementRules = require(ReplicatedStorage.Shared.AchievementRules)
local BoostRules = require(ReplicatedStorage.Shared.BoostRules)
local Achievements = require(ServerScriptService.Common.Achievements)
local ChallengeBonus = require(ServerScriptService.Common.ChallengeBonus)
local Config = require(ReplicatedStorage.Shared.Config)
local Cosmetics = require(ServerScriptService.Common.Cosmetics)
local EmblemRules = require(ReplicatedStorage.Shared.EmblemRules)
local Leaderboards = require(ServerScriptService.Common.Leaderboards)
local LeaderboardRules = require(ReplicatedStorage.Shared.LeaderboardRules)
local MapProgress = require(ServerScriptService.Common.MapProgress)
local DailyGoals = require(ServerScriptService.Common.DailyGoals)
local DailyRules = require(ReplicatedStorage.Shared.DailyRules)
local FormLevels = require(ServerScriptService.Common.FormLevels)
local RobuxUnlocks = require(ServerScriptService.Common.RobuxUnlocks)
local StarterPack = require(ServerScriptService.Common.StarterPack)
local Stock = require(ServerScriptService.Common.Stock)
local LevelRules = require(ReplicatedStorage.Shared.LevelRules)
local LifetimeStats = require(ServerScriptService.Common.LifetimeStats)
local Marketplace = require(ServerScriptService.Common.Marketplace)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Profiles = require(ServerScriptService.Common.Profiles)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local RewardInbox = require(ServerScriptService.Common.RewardInbox)
local StatsRules = require(ReplicatedStorage.Shared.StatsRules)
local StatsService = require(script.Parent.StatsService)
local Titles = require(ServerScriptService.Common.Titles)
local TumblePass = require(ServerScriptService.Common.TumblePass)
local UnlockRules = require(ReplicatedStorage.Shared.UnlockRules)
local Unlocks = require(ServerScriptService.Common.Unlocks)
local Validate = require(ReplicatedStorage.Shared.Validate)
local Playtime = require(ServerScriptService.Common.Playtime)
local XpBoosts = require(ServerScriptService.Common.XpBoosts)

local ProgressService = {}

-- A finished full run, for map progress and the map boards: its map, stage and whether one player played it;
-- `challenge`: the Weekly Challenge week it played (no emblems; the week's board and bonus instead); `endless`: an
-- Endless run's waves cleared over all its legs (no emblems or map boards; the Endless boards instead).
export type Run = { map: string, stage: number, solo: boolean, challenge: number?, endless: number? }

-- The player attribute naming the emblem pieces a won run just earned (EmblemRules.describe; nil for none).
ProgressService.EMBLEM_ATTR = "EmblemEarned"

-- Form XP already banked, by UserId, then form: the run's own, and what was paid for it (times the multiplier).
local banked: { [number]: { [string]: number } } = {}
local paid: { [number]: { [string]: number } } = {}
-- Players whose run a watched ad doubles, by UserId; those with a bank in the inbox from this run.
local adRuns: { [number]: true } = {}
local inboxed: { [number]: true } = {}
-- Waves each player was in the match to clear, and the account XP and Cogs already banked, by UserId.
local cleared: { [number]: number } = {}
local accountBanked: { [number]: number } = {}
local cogsBanked: { [number]: number } = {}
-- Achievement counters already banked, by UserId, then stat.
local countsBanked: { [number]: { [string]: number } } = {}
-- A copy of each player's match stats as last banked, by UserId; the players whose run was counted, and those
-- whose run ended (later banks, e.g. on the teleport back, keep the saved result).
local statsBanked: { [number]: StatsRules.PlayerRecord } = {}
local runCounted: { [number]: true } = {}
local runEnded: { [number]: true } = {}
-- UserIds whose run already banked as a run (AccountRules.gain: one early level per run, even banked twice
-- around a rejoin).
local runBanked: { [number]: true } = {}
-- The one-off emblem Cogs each player's won run earned (EmblemRules.bonus), or the Weekly Challenge bonus's, banked
-- with the run's, by UserId; and the bonus's account XP.
local emblemCogs: { [number]: number } = {}
local bonusXp: { [number]: number } = {}
-- Stages each player's won run cleared for the first time (the `newStages` counter), by UserId.
local newStages: { [number]: number } = {}
local enabled = false
-- The tutorial match (DESIGN: Tutorial match): nothing banks as it goes; a Skip banks its level 2 (`levelNow`) and
-- its first win pays like a first win, once (`finish`).
local tutorial = false
-- A Weekly Challenge run's week (nil off one).
local challengeWeek: number? = nil
-- The run boards' section this run goes on (map and Endless; the Weekly Challenge is always Competitive).
local section: LeaderboardRules.Section = "Casual"

-- What `player`'s form XP is multiplied by when banked (BoostRules.multiplier), shown to them as XpMultiplier.
local function xpMultiplier(player: Player): number
	local startedAt = StatsService.snapshot().team.startedAt
	local userId = player.UserId
	if not adRuns[userId] and startedAt > 0 and XpBoosts.takeAdRun(player) then
		adRuns[userId] = true
	end
	local now = workspace:GetServerTimeNow()
	local boosted = BoostRules.boosted(XpBoosts.untilOf(player), startedAt, now)
	local played = BoostRules.boosted(Playtime.boostUntil(player), startedAt, now)
	local multiplier =
		BoostRules.multiplier(Marketplace.ownsPass(player, "Vip"), boosted, adRuns[userId] == true, played)
	player:SetAttribute(BoostRules.ATTR.XpMultiplier, if multiplier > 1 then multiplier else nil)
	return multiplier
end

-- Banks `player`'s unbanked form XP: each form's run XP times xpMultiplier, less what was paid already. Returns what
-- was banked.
local function bankForms(player: Player): { LevelRules.Gain }
	local record = StatsService.record(player.UserId)
	if not record then
		return {}
	end
	local done = banked[player.UserId] or {}
	banked[player.UserId] = done
	local given = paid[player.UserId] or {}
	paid[player.UserId] = given
	local gains = {}
	local multiplier = xpMultiplier(player)
	-- The Weekly Challenge lends every form at a pinned level: only owned ones bank (none until unlocks load).
	local owned = if challengeWeek then Unlocks.of(player) else nil
	for form, formRecord in record.forms do
		if challengeWeek and not (owned and UnlockRules.has(owned, form)) then
			continue
		end
		local xp = LevelRules.xp(formRecord)
		local owed = math.max(xp * multiplier - (given[form] or 0), 0)
		gains[form] = owed
		done[form] = xp
		given[form] = (given[form] or 0) + owed
	end
	return FormLevels.bank(player, gains)
end

-- `player`'s Tumble Pass XP.
local function passXp(player: Player): number
	local data = Profiles.get(player)
	return if data then data.tumblePass.xp else 0
end

-- Runs `bank` (it banks for `player` and returns the form and account XP banked) and puts what it gave, with the
-- Tumble Pass XP, into their rewards inbox.
local function intoInbox(
	player: Player,
	bank: () -> ({ LevelRules.Gain }, AccountRules.Gain?)
): ({ LevelRules.Gain }, AccountRules.Gain?)
	local from = passXp(player)
	local forms, account = bank()
	local to = passXp(player)
	RewardInbox.add(player, forms, account, from, to, not inboxed[player.UserId])
	if #forms > 0 or account or to > from then
		inboxed[player.UserId] = true
	end
	return forms, account
end

-- Banks `player`'s unbanked account XP and Cogs (with the win when `won`). Returns what was banked.
local function bankAccount(player: Player, won: boolean): AccountRules.Gain?
	local userId = player.UserId
	local waves = cleared[userId] or 0
	-- VIP boosts the run's own XP and Cogs, not the one-off bonuses.
	local runXp, runCogs = BoostRules.vipRun(
		AccountRules.xp(waves, won),
		AccountRules.cogs(waves, won),
		Marketplace.ownsPass(player, "Vip")
	)
	local xp = runXp + (bonusXp[userId] or 0)
	local cogs = runCogs + (emblemCogs[userId] or 0)
	local done, cogsDone = accountBanked[userId] or 0, cogsBanked[userId] or 0
	accountBanked[userId] = math.max(done, xp)
	cogsBanked[userId] = math.max(cogsDone, cogs)
	local asRun = not runBanked[userId] and xp - done > 0
	if asRun then
		runBanked[userId] = true
	end
	return AccountLevel.bank(player, xp - done, cogs - cogsDone, asRun)
end

-- Banks `player`'s unbanked achievement counters (with the win when `won`).
local function bankCounters(player: Player, won: boolean)
	local userId = player.UserId
	local record = StatsService.record(userId)
	local total = if record then StatsRules.total(record) else StatsRules.newForm()
	local counts: { [string]: number } = {}
	for _, stat in AchievementRules.FORM_STATS do
		counts[stat] = (total :: any)[stat]
	end
	counts.waves = cleared[userId] or 0
	counts.wins = if won then 1 else 0
	counts.flawless = if won and StatsService.snapshot().team.coreDamage == 0 then 1 else 0
	counts.newStages = newStages[userId] or 0
	-- Form goals (DailyRules.formGoal): a won run counts once for each form that got a kill in it.
	local used: { [string]: StatsRules.FormRecord } = if won and record then record.forms else {}
	for form, formRecord in used do
		if formRecord.kills > 0 then
			counts[DailyRules.wonWith(form)] = 1
		end
	end
	local done = countsBanked[userId] or {}
	countsBanked[userId] = done
	local gains = {}
	for stat, count in counts do
		gains[stat] = count - (done[stat] or 0)
		done[stat] = math.max(done[stat] or 0, count)
	end
	Achievements.record(player, gains)
	DailyGoals.record(player, gains, Players:GetPlayers())
	-- Once more: the form and account XP banked just before, and a goal's, may reach an achievement too.
	Achievements.check(player)
end

-- Banks `player`'s unbanked lifetime stats and saves the run as their last one: "Won" or "Lost" when `won` is
-- set (the match ended), else "Left". A run counts once its combat began.
local function bankStats(player: Player, won: boolean?)
	local userId = player.UserId
	local record = StatsService.record(userId)
	local snapshot = StatsService.snapshot()
	if not record or snapshot.team.startedAt <= 0 or runEnded[userId] then
		return
	end
	local before = statsBanked[userId] or StatsRules.newPlayer()
	statsBanked[userId] = StatsRules.copy(record)
	local state = ReplicatedStorage:FindFirstChild(MatchRules.STATE_FOLDER)
	local function read(name: string): number
		local value = if state then state:GetAttribute(name) else nil
		return if type(value) == "number" then value else 0
	end
	local run: StatsRules.Run = {
		snapshot = snapshot,
		score = read(MatchRules.ATTR.Score),
		wave = read(MatchRules.ATTR.Wave),
		waves = read(MatchRules.ATTR.WaveCount),
		result = if won == nil then "Left" elseif won then "Won" else "Lost",
		kind = if state then state:GetAttribute(MatchRules.ATTR.RunKind) :: string? else nil,
	}
	LifetimeStats.bank(player, StatsRules.diff(record, before), run, not runCounted[userId])
	runCounted[userId] = true
	if won ~= nil then
		runEnded[userId] = true
	end
end

-- Banks `player`'s unbanked XP, achievement counters and lifetime stats (`won`: the match ended, won or not).
-- Returns the form XP and account XP banked.
function ProgressService.bank(player: Player, won: boolean?): ({ LevelRules.Gain }, AccountRules.Gain?)
	if not enabled or tutorial or not Profiles.get(player) then
		return {}, nil
	end
	local forms, account = intoInbox(player, function()
		local formGains, accountGain = bankForms(player), bankAccount(player, won == true)
		bankCounters(player, won == true)
		return formGains, accountGain
	end)
	bankStats(player, won)
	-- New kills and achievements may own Champion and award cosmetics.
	local data = Profiles.get(player)
	if data then
		Cosmetics.mirror(player, data)
	end
	return forms, account
end

-- The tutorial match's level up (TutorialService): a level 1 `player` banks this run's one early level now, into
-- their inbox for the end screen. The run's later banks then only add XP short of
-- the next level (AccountRules.gain). Returns true when it raised their level.
function ProgressService.levelNow(player: Player): boolean
	local data = Profiles.get(player)
	if not enabled or not data or runBanked[player.UserId] or AccountRules.level(data.accountXp) ~= 1 then
		return false
	end
	runBanked[player.UserId] = true
	local _, gain = intoInbox(player, function()
		return {}, AccountLevel.bank(player, 1, 0, true)
	end)
	return gain ~= nil
end

-- The form XP `player`'s run earned so far over all forms, times xpMultiplier (not yet banked or not).
local function formXpSoFar(player: Player): number
	local record = StatsService.record(player.UserId)
	if not record then
		return 0
	end
	-- As bankForms: of the Weekly Challenge's lent forms, only owned ones bank.
	local owned = if challengeWeek then Unlocks.of(player) else nil
	local xp = 0
	for form, formRecord in record.forms do
		if not challengeWeek or (owned and UnlockRules.has(owned, form)) then
			xp += LevelRules.xp(formRecord)
		end
	end
	return xp * xpMultiplier(player)
end

-- A wave was cleared with `players` in the match. Shows each the run's XP so far (AccountRules.ATTR.RunXp,
-- LevelRules.ATTR.RunXp) for the wave's end banner.
function ProgressService.waveCleared(players: { Player })
	for _, player in players do
		local waves = (cleared[player.UserId] or 0) + 1
		cleared[player.UserId] = waves
		if enabled and not tutorial then
			player:SetAttribute(LevelRules.ATTR.RunXp, formXpSoFar(player))
			-- What banking would give: VIP's boost included, as the form XP beside it has its own.
			local xp = BoostRules.vipRun(AccountRules.xp(waves, false), 0, Marketplace.ownsPass(player, "Vip"))
			player:SetAttribute(AccountRules.ATTR.RunXp, xp)
		end
	end
end

-- `player`'s numbers from the run that just ended for the map boards (LeaderboardRules.MapRun).
local function mapRun(player: Player, won: boolean): { [string]: number }
	local snapshot = StatsService.snapshot()
	local record = StatsService.record(player.UserId)
	local total = if record then StatsRules.total(record) else StatsRules.newForm()
	local state = ReplicatedStorage:FindFirstChild(MatchRules.STATE_FOLDER)
	local score = if state then state:GetAttribute(MatchRules.ATTR.Score) else nil
	return {
		score = if type(score) == "number" then score else 0,
		kills = total.kills,
		damage = StatsRules.damage(total),
		time = if won then StatsRules.elapsed(snapshot.team, workspace:GetServerTimeNow()) else 0,
	}
end

-- The match ended with a result (`won` for a victory): banks each of `players`' XP into their inbox for the end
-- screen. `run`: a full Survival run (nil for the tutorial match or the range), which earns emblems when won and goes on the
-- map boards.
function ProgressService.finish(players: { Player }, won: boolean, run: Run?)
	for _, player in players do
		local week = run and run.challenge
		if tutorial then
			-- The tutorial pays like a first win, once (user 2026-11-14): its first win earns Tinker's Keep's
			-- emblem (EmblemRules.TUTORIAL) and banks the run's account XP and Cogs with the emblem's; a replay,
			-- the emblem already earned, banks nothing.
			local pieces: { EmblemRules.Piece } = if enabled and won
				then MapProgress.earn(player, EmblemRules.TUTORIAL, EmblemRules.TUTORIAL_STAGE, true)
				else {}
			if #pieces > 0 then
				emblemCogs[player.UserId] = EmblemRules.bonus(pieces)
				player:SetAttribute(ProgressService.EMBLEM_ATTR, EmblemRules.describe(pieces))
				intoInbox(player, function()
					return {}, bankAccount(player, true)
				end)
			end
			continue
		end
		if enabled and run and run.endless then
			Leaderboards.submitEndless(player, not run.solo, run.endless, section)
		elseif enabled and run and week then
			if won and ChallengeBonus.claim(player, week) then
				emblemCogs[player.UserId] = Config.CHALLENGE.bonus.cogs
				bonusXp[player.UserId] = Config.CHALLENGE.bonus.xp
				player:SetAttribute(
					ProgressService.EMBLEM_ATTR,
					`Weekly Challenge bonus +{Config.CHALLENGE.bonus.cogs} Cogs`
				)
			end
			Leaderboards.submitChallenge(player, week, not run.solo, mapRun(player, won).score)
		elseif enabled and run then
			-- Tinker's Keep's emblem is the tutorial's alone, not a Survival win on its test pad's map.
			local pieces: { EmblemRules.Piece } = if won and run.map ~= EmblemRules.TUTORIAL
				then MapProgress.earn(player, run.map, run.stage, run.solo)
				else {}
			if #pieces > 0 then
				emblemCogs[player.UserId] = EmblemRules.bonus(pieces)
				local firsts = 0
				for _, piece in pieces do
					firsts += if piece.kind == "Tier" then 1 else 0
				end
				newStages[player.UserId] = firsts
				player:SetAttribute(ProgressService.EMBLEM_ATTR, EmblemRules.describe(pieces))
			end
			Leaderboards.submitRun(player, run.map, run.stage, mapRun(player, won), section)
		end
		ProgressService.bank(player, won)
		local record, unlocks = StatsService.record(player.UserId), Unlocks.of(player)
		if enabled and not tutorial and record and unlocks then
			player:SetAttribute(BoostRules.ATTR.KeepIt, BoostRules.encode(BoostRules.keepable(record, unlocks)))
		end
	end
end

-- An Endless leg was cleared with `players`: raises each one's Endless board entry to the run's `waves` so far
-- (`solo`: one player all along). The leg banks as they leave for the next one.
function ProgressService.endlessBoard(players: { Player }, waves: number, solo: boolean)
	if not enabled then
		return
	end
	for _, player in players do
		Leaderboards.submitEndless(player, not solo, waves, section)
	end
end

-- `range`: the test range (nothing banks); `teaching`: the tutorial match (only `levelNow` and its first win bank);
-- `week`: a Weekly
-- Challenge run's week; `competitive`: a Competitive run (the run boards' section). Call once.
function ProgressService.start(range: boolean, teaching: boolean?, week: number?, competitive: boolean?)
	enabled = not range
	section = if competitive == true then "Competitive" else "Casual"
	tutorial = teaching == true
	challengeWeek = week
	FormLevels.start(true)
	AccountLevel.start()
	Titles.start()
	Cosmetics.start(false)
	Achievements.start()
	DailyGoals.start()
	TumblePass.start(false)
	LifetimeStats.start(false)
	MapProgress.start()
	ChallengeBonus.start()
	Profiles.onLeaving(function(player)
		ProgressService.bank(player)
	end)
	XpBoosts.start(false)
	RewardInbox.start()
	RobuxUnlocks.start(function(player)
		return runEnded[player.UserId] == true
	end)
	StarterPack.start()
	Stock.start()
	Playtime.start()
	RemoteService.listen("RequestXpBoost", { Validate.oneOf({ "XpBoost", "PartyXpBoost" }) }, function(player, key)
		if enabled and runEnded[player.UserId] and not Marketplace.pending(key :: string, player) then
			Marketplace.prompt(player, key :: string)
		end
	end)
	-- An XP Boost bought on the end screen also counts for the run that just ended.
	XpBoosts.onGranted(function(player)
		if enabled and runEnded[player.UserId] and player.Parent then
			intoInbox(player, function()
				return bankForms(player), nil
			end)
			Achievements.check(player)
		end
	end)
end

return ProgressService

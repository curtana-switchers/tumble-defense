--!strict
-- Banks what each player's run earned into their profile: the form XP (LevelRules.xp) of their match stats
-- (StatsService, FormLevels.bank) and the account XP (AccountRules.xp) of the waves cleared while they were in the
-- match, plus the win, with the run's Cogs (AccountRules.cogs, AccountLevel.bank), and the run's achievement
-- counters (AchievementRules.RUN_STATS, Achievements.record, also today's goals and the weekly ones: DailyGoals.record, SeasonPass.record), and the run's
-- stats into their lifetime ones with the run itself as their last run (LifetimeStats.bank). Banked at the end of
-- the match, when the end screen gets it (FormXp, AccountXp), and when they leave or are teleported mid-run
-- (Profiles.onLeaving). Only what wasn't banked yet is added, so a player who leaves and rejoins banks the rest
-- later. The test range banks nothing. Form XP is multiplied (BoostRules.multiplier: the Double XP pass, the XP Boost
-- while on or on at any point since the run's combat began, and a lobby ad's doubled run, taken at the first bank
-- after combat began), each bank topping the run up to its whole XP times the multiplier, so an XP Boost bought on
-- the end screen (XpBoosts.onGranted) banks the rest of the ended run and sends the end screen its new totals. At
-- the end each player gets the Preview forms they may keep (BoostRules.ATTR.KeepIt, Common.KeepIt).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local AccountLevel = require(ServerScriptService.Common.AccountLevel)
local AccountRules = require(ReplicatedStorage.Shared.AccountRules)
local AchievementRules = require(ReplicatedStorage.Shared.AchievementRules)
local BoostRules = require(ReplicatedStorage.Shared.BoostRules)
local Achievements = require(ServerScriptService.Common.Achievements)
local Cosmetics = require(ServerScriptService.Common.Cosmetics)
local DailyGoals = require(ServerScriptService.Common.DailyGoals)
local SeasonPass = require(ServerScriptService.Common.SeasonPass)
local FormLevels = require(ServerScriptService.Common.FormLevels)
local KeepIt = require(ServerScriptService.Common.KeepIt)
local LevelRules = require(ReplicatedStorage.Shared.LevelRules)
local LifetimeStats = require(ServerScriptService.Common.LifetimeStats)
local Marketplace = require(ServerScriptService.Common.Marketplace)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Profiles = require(ServerScriptService.Common.Profiles)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local StatsRules = require(ReplicatedStorage.Shared.StatsRules)
local StatsService = require(script.Parent.StatsService)
local Titles = require(ServerScriptService.Common.Titles)
local Unlocks = require(ServerScriptService.Common.Unlocks)
local Validate = require(ReplicatedStorage.Shared.Validate)
local XpBoosts = require(ServerScriptService.Common.XpBoosts)

local ProgressService = {}

-- Form XP already banked, by UserId, then form: the run's own, and what was paid for it (times the multiplier).
local banked: { [number]: { [string]: number } } = {}
local paid: { [number]: { [string]: number } } = {}
-- Players whose run a watched ad doubles, by UserId; the form XP each ended run's end screen was sent, by form.
local adRuns: { [number]: true } = {}
local sent: { [number]: { [string]: LevelRules.Gain } } = {}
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
local enabled = false

-- What `player`'s form XP is multiplied by when banked (BoostRules.multiplier), shown to them as XpMultiplier.
local function xpMultiplier(player: Player): number
	local startedAt = StatsService.snapshot().team.startedAt
	local userId = player.UserId
	if not adRuns[userId] and startedAt > 0 and XpBoosts.takeAdRun(player) then
		adRuns[userId] = true
	end
	local boosted = BoostRules.boosted(XpBoosts.untilOf(player), startedAt, workspace:GetServerTimeNow())
	local multiplier = BoostRules.multiplier(Marketplace.ownsPass(player, "DoubleXp"), boosted, adRuns[userId] == true)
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
	for form, formRecord in record.forms do
		local xp = LevelRules.xp(formRecord)
		local owed = math.max(xp * multiplier - (given[form] or 0), 0)
		gains[form] = owed
		done[form] = xp
		given[form] = (given[form] or 0) + owed
	end
	return FormLevels.bank(player, gains)
end

-- Adds `gains` to what `player`'s end screen was sent; returns the totals, to send again.
local function addSent(player: Player, gains: { LevelRules.Gain }): { LevelRules.Gain }
	local list: { [string]: LevelRules.Gain } = sent[player.UserId] or {}
	sent[player.UserId] = list
	for _, gain in gains do
		local before = list[gain.form]
		list[gain.form] =
			{ form = gain.form, xp = gain.xp, gained = gain.gained + (if before then before.gained else 0) }
	end
	local totals = {}
	for _, gain in list do
		table.insert(totals, gain)
	end
	return totals
end

-- Banks `player`'s unbanked account XP and Cogs (with the win when `won`). Returns what was banked.
local function bankAccount(player: Player, won: boolean): AccountRules.Gain?
	local userId = player.UserId
	local waves = cleared[userId] or 0
	local xp, cogs = AccountRules.xp(waves, won), AccountRules.cogs(waves, won)
	local done, cogsDone = accountBanked[userId] or 0, cogsBanked[userId] or 0
	accountBanked[userId] = math.max(done, xp)
	cogsBanked[userId] = math.max(cogsDone, cogs)
	return AccountLevel.bank(player, xp - done, cogs - cogsDone, true)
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
	local done = countsBanked[userId] or {}
	countsBanked[userId] = done
	local gains = {}
	for stat, count in counts do
		gains[stat] = count - (done[stat] or 0)
		done[stat] = math.max(done[stat] or 0, count)
	end
	Achievements.record(player, gains)
	DailyGoals.record(player, gains, Players:GetPlayers())
	SeasonPass.record(player, gains)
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
	if not enabled or not Profiles.get(player) then
		return {}, nil
	end
	local forms, account = bankForms(player), bankAccount(player, won == true)
	bankCounters(player, won == true)
	bankStats(player, won)
	-- New kills and achievements may own Champion and award cosmetics.
	local data = Profiles.get(player)
	if data then
		Cosmetics.mirror(player, data)
	end
	return forms, account
end

-- A wave was cleared with `players` in the match.
function ProgressService.waveCleared(players: { Player })
	for _, player in players do
		cleared[player.UserId] = (cleared[player.UserId] or 0) + 1
	end
end

-- The match ended with a result (`won` for a victory): banks each of `players`' XP and sends it to their end
-- screen.
function ProgressService.finish(players: { Player }, won: boolean)
	for _, player in players do
		local forms, account = ProgressService.bank(player, won)
		RemoteService.fireClient("FormXp", player, addSent(player, forms))
		RemoteService.fireClient("AccountXp", player, account)
		local record, unlocks = StatsService.record(player.UserId), Unlocks.of(player)
		if enabled and record and unlocks then
			player:SetAttribute(BoostRules.ATTR.KeepIt, BoostRules.encode(BoostRules.keepable(record, unlocks)))
		end
	end
end

-- `range`: the test range (nothing banks). Call once.
function ProgressService.start(range: boolean)
	enabled = not range
	FormLevels.start(true)
	AccountLevel.start()
	Titles.start()
	Cosmetics.start(false)
	Achievements.start()
	DailyGoals.start()
	SeasonPass.start(false)
	LifetimeStats.start(false)
	Profiles.onLeaving(function(player)
		ProgressService.bank(player)
	end)
	XpBoosts.start(false)
	KeepIt.start(function(player)
		return runEnded[player.UserId] == true
	end)
	RemoteService.listen("RequestXpBoost", { Validate.oneOf({ "XpBoost", "PartyXpBoost" }) }, function(player, key)
		if enabled and runEnded[player.UserId] and not Marketplace.pending(key :: string, player) then
			Marketplace.prompt(player, key :: string)
		end
	end)
	-- An XP Boost bought on the end screen also counts for the run that just ended.
	XpBoosts.onGranted(function(player)
		if enabled and runEnded[player.UserId] and player.Parent then
			RemoteService.fireClient("FormXp", player, addSent(player, bankForms(player)))
		end
	end)
end

return ProgressService

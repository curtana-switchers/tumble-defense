--!strict
-- Banks what each player's run earned into their profile: the form XP (LevelRules.xp) of their match stats
-- (StatsService, FormLevels.bank) and the account XP (AccountRules.xp) of the waves cleared while they were in the
-- match, plus the win, with the run's Cogs (AccountRules.cogs, AccountLevel.bank), and the run's achievement
-- counters (AchievementRules.RUN_STATS, Achievements.record, also today's goals: DailyGoals.record), and the run's
-- stats into their lifetime ones with the run itself as their last run (LifetimeStats.bank). Banked at the end of
-- the match, when the end screen gets it (FormXp, AccountXp), and when they leave or are teleported mid-run
-- (Profiles.onLeaving). Only what wasn't banked yet is added, so a player who leaves and rejoins banks the rest
-- later. The test range banks nothing.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local AccountLevel = require(ServerScriptService.Common.AccountLevel)
local AccountRules = require(ReplicatedStorage.Shared.AccountRules)
local AchievementRules = require(ReplicatedStorage.Shared.AchievementRules)
local Achievements = require(ServerScriptService.Common.Achievements)
local Config = require(ReplicatedStorage.Shared.Config)
local Cosmetics = require(ServerScriptService.Common.Cosmetics)
local DailyGoals = require(ServerScriptService.Common.DailyGoals)
local FormLevels = require(ServerScriptService.Common.FormLevels)
local LevelRules = require(ReplicatedStorage.Shared.LevelRules)
local LifetimeStats = require(ServerScriptService.Common.LifetimeStats)
local Marketplace = require(ServerScriptService.Common.Marketplace)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Profiles = require(ServerScriptService.Common.Profiles)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local StatsRules = require(ReplicatedStorage.Shared.StatsRules)
local StatsService = require(script.Parent.StatsService)
local Titles = require(ServerScriptService.Common.Titles)

local ProgressService = {}

-- Form XP already banked, by UserId, then form.
local banked: { [number]: { [string]: number } } = {}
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

-- What `player`'s form XP is multiplied by when banked: Config.DOUBLE_XP with the Double XP pass (the XP Boost
-- product, 0.4.16.0, will multiply with it).
local function xpMultiplier(player: Player): number
	return if Marketplace.ownsPass(player, "DoubleXp") then Config.DOUBLE_XP else 1
end

-- Banks `player`'s unbanked form XP (times xpMultiplier). Returns what was banked.
local function bankForms(player: Player): { LevelRules.Gain }
	local record = StatsService.record(player.UserId)
	if not record then
		return {}
	end
	local done = banked[player.UserId] or {}
	banked[player.UserId] = done
	local gains = {}
	local multiplier = xpMultiplier(player)
	for form, formRecord in record.forms do
		local xp = LevelRules.xp(formRecord)
		gains[form] = (xp - (done[form] or 0)) * multiplier
		done[form] = xp
	end
	return FormLevels.bank(player, gains)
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
		RemoteService.fireClient("FormXp", player, forms)
		RemoteService.fireClient("AccountXp", player, account)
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
	LifetimeStats.start(false)
	Profiles.onLeaving(function(player)
		ProgressService.bank(player)
	end)
end

return ProgressService

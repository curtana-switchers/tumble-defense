--!strict
-- Each player's daily goals and login streak (DailyRules) from their profile (Profiles, `daily`, `streak`,
-- `streakDay`). `refresh` starts a new day when one has begun: the streak goes up (or back to 1 after a missed day)
-- and pays its Cogs and XP, and the day's goals are dealt from what the player's forms can do (DailyRules.deal) and
-- start from 0; they stay for the day. Refreshed when the profile loads and every minute, so
-- a player still on at midnight gets the new day. `record` adds a run's counters (match ProgressService, with the
-- achievements) to today's goals and pays each goal reached, once, and each teammate still in the match the helper
-- bonus (Config.DAILY.helper, up to `perDay` a day). Payouts go through AccountLevel. Mirrored to clients in the
-- player attributes DailyRules.ATTR; clients toast them (DailyToasts).
-- Studio: ServerStorage.DebugDailyDays (days) moves this server's clock `days` days ahead, then refreshes everyone;
-- ServerStorage.DebugDailyCounts (player, { [stat]: n }, withTeam) records run counters (everyone else on the
-- server as teammates when `withTeam`).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local AccountLevel = require(script.Parent.AccountLevel)
local Achievements = require(script.Parent.Achievements)
local Analytics = require(script.Parent.Analytics)
local Config = require(ReplicatedStorage.Shared.Config)
local DailyRules = require(ReplicatedStorage.Shared.DailyRules)
local EmblemRules = require(ReplicatedStorage.Shared.EmblemRules)
local Profiles = require(script.Parent.Profiles)
local ProfileSchema = require(script.Parent.ProfileSchema)

local REFRESH_EVERY = 60

local DailyGoals = {}

-- Seconds added to the clock (`shiftDays`).
local offset = 0

-- Today for `player`: the shifted clock only in Studio or on a cheat mode copy, so a tester's NextDay never moves a
-- real save's day (others joining that server later included).
local function today(player: Player): number
	local shifted = RunService:IsStudio() or Profiles.onCopy(player)
	return DailyRules.day(os.time() + if shifted then offset else 0)
end

local function mirror(player: Player, data: ProfileSchema.Data, helpedFor: string?)
	local daily = data.daily
	player:SetAttribute(DailyRules.ATTR.Goals, DailyRules.encode(daily.day, daily.goals or {}, daily.progress))
	player:SetAttribute(DailyRules.ATTR.Streak, data.streak)
	local _, _, name = DailyRules.decodeHelped(player:GetAttribute(DailyRules.ATTR.Helped))
	player:SetAttribute(
		DailyRules.ATTR.Helped,
		DailyRules.encodeHelped(daily.day, daily.helped or 0, helpedFor or name)
	)
end

local function pay(player: Player, reward: DailyRules.Reward, sku: string)
	AccountLevel.grantCogs(player, reward.cogs, sku)
	AccountLevel.bank(player, reward.xp, 0)
	-- Its XP may reach a level achievement.
	Achievements.check(player)
end

-- Starts a new day for `player` when one has begun (paying the streak), then mirrors.
function DailyGoals.refresh(player: Player)
	local data = Profiles.get(player)
	if not data then
		return
	end
	-- Never back a day: a server whose clock runs a little behind the last one must not restart the streak.
	local day = math.max(today(player), data.streakDay, data.daily.day)
	local streak, paid = DailyRules.advance(data.streak, data.streakDay, day)
	data.streak, data.streakDay = streak, day
	if data.daily.day ~= day then
		data.daily = { day = day, progress = {}, helped = 0 }
	end
	if not data.daily.goals then
		local stagesLeft = EmblemRules.stagesLeft(EmblemRules.clean(data.maps))
		data.daily.goals = DailyRules.deal(day, player.UserId, data.unlocks, stagesLeft)
	end
	mirror(player, data)
	if paid then
		pay(player, DailyRules.streakReward(streak), `Streak:{streak}`)
		Analytics.event(player, "LoginStreak", streak)
		player:SetAttribute(DailyRules.ATTR.StreakPaid, streak)
	end
end

-- Pays `helper` the helper bonus for `player` reaching `goal`, unless they had today's `perDay` already.
local function payHelper(helper: Player, player: Player, goal: DailyRules.Goal)
	DailyGoals.refresh(helper)
	local data = Profiles.get(helper)
	local bonus = Config.DAILY.helper
	if not data or (data.daily.helped or 0) >= bonus.perDay then
		return
	end
	data.daily.helped = (data.daily.helped or 0) + 1
	mirror(helper, data, player.DisplayName)
	pay(helper, { cogs = bonus.cogs, xp = bonus.xp }, `DailyHelper:{goal.id}`)
	Analytics.event(helper, "DailyHelper", data.daily.day, { goal.id })
end

-- Adds `counts` (run counters, AchievementRules.RUN_STATS) to `player`'s goals for today and pays each one it
-- reaches, and each of `teammates` (others in the match; `player` is skipped) the helper bonus for it. Returns the
-- goals it paid.
function DailyGoals.record(player: Player, counts: { [string]: number }, teammates: { Player }?): { DailyRules.Goal }
	DailyGoals.refresh(player)
	local data = Profiles.get(player)
	if not data then
		return {}
	end
	local progress = data.daily.progress
	local reached = {}
	for _, goal in DailyRules.byIds(data.daily.goals or {}) do
		local before = progress[goal.id] or 0
		local amount = counts[goal.stat] or 0
		if before < goal.goal and amount > 0 then
			progress[goal.id] = math.min(before + amount, goal.goal)
			if progress[goal.id] >= goal.goal then
				table.insert(reached, goal)
			end
		end
	end
	mirror(player, data)
	local team: { Player } = teammates or {}
	for _, goal in reached do
		pay(player, goal, `Daily:{goal.id}`)
		Analytics.event(player, "DailyGoal", data.daily.day, { goal.id })
		for _, teammate in team do
			if teammate ~= player and teammate.Parent then
				payHelper(teammate, player, goal)
			end
		end
	end
	return reached
end

-- Testing only (Studio's DebugDailyDays, TestTools): moves this server's clock `days` days ahead, then refreshes
-- everyone.
function DailyGoals.shiftDays(days: number)
	offset += days * DailyRules.DAY
	for _, player in Players:GetPlayers() do
		DailyGoals.refresh(player)
	end
end

-- Testing only (TestTools): reaches all of `player`'s goals for today, paying them, and each of `teammates` the
-- helper bonus.
function DailyGoals.finish(player: Player, teammates: { Player }?)
	DailyGoals.refresh(player)
	local data = Profiles.get(player)
	if not data then
		return
	end
	local counts = {}
	for _, goal in DailyRules.byIds(data.daily.goals or {}) do
		counts[goal.stat] = math.max(counts[goal.stat] or 0, goal.goal)
	end
	DailyGoals.record(player, counts, teammates)
end

-- Call once, after Profiles.start and AccountLevel.start.
function DailyGoals.start()
	Profiles.onLoaded(function(player)
		DailyGoals.refresh(player)
	end)
	task.spawn(function()
		while true do
			task.wait(REFRESH_EVERY)
			for _, player in Players:GetPlayers() do
				DailyGoals.refresh(player)
			end
		end
	end)
	if RunService:IsStudio() then
		local debugDays = Instance.new("BindableEvent")
		debugDays.Name = "DebugDailyDays"
		debugDays.Event:Connect(function(days: unknown)
			if typeof(days) == "number" and days == days then
				DailyGoals.shiftDays(math.floor(days))
			end
		end)
		debugDays.Parent = ServerStorage
		local debugCounts = Instance.new("BindableEvent")
		debugCounts.Name = "DebugDailyCounts"
		debugCounts.Event:Connect(function(player: unknown, counts: unknown, withTeam: unknown)
			if typeof(player) == "Instance" and player:IsA("Player") and type(counts) == "table" then
				local clean = {}
				for stat, amount in counts :: { [unknown]: unknown } do
					if type(stat) == "string" and type(amount) == "number" and amount == amount then
						clean[stat] = amount
					end
				end
				DailyGoals.record(player, clean, if withTeam == true then Players:GetPlayers() else nil)
			end
		end)
		debugCounts.Parent = ServerStorage
	end
end

return DailyGoals

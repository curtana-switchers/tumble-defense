--!strict
-- Each player's daily goals and login streak (DailyRules) from their profile (Profiles, `daily`, `streak`,
-- `streakDay`). `refresh` starts a new day when one has begun: the streak goes up (or back to 1 after a missed day)
-- and pays its Cogs and XP, and the day's goals start from 0. Refreshed when the profile loads and every minute, so
-- a player still on at midnight gets the new day. `record` adds a run's counters (match ProgressService, with the
-- achievements) to today's goals and pays each goal reached, once. Payouts go through AccountLevel. Mirrored to
-- clients in the player attributes DailyRules.ATTR; clients toast them (DailyToasts).
-- Studio: ServerStorage.DebugDailyDays (days) moves this server's clock `days` days ahead, then refreshes everyone;
-- ServerStorage.DebugDailyCounts (player, { [stat]: n }) records run counters.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local AccountLevel = require(script.Parent.AccountLevel)
local Analytics = require(script.Parent.Analytics)
local DailyRules = require(ReplicatedStorage.Shared.DailyRules)
local Profiles = require(script.Parent.Profiles)
local ProfileSchema = require(script.Parent.ProfileSchema)

local REFRESH_EVERY = 60

local DailyGoals = {}

-- Seconds added to the clock (Studio's DebugDailyDays only).
local offset = 0

local function today(): number
	return DailyRules.day(os.time() + offset)
end

local function mirror(player: Player, data: ProfileSchema.Data)
	player:SetAttribute(DailyRules.ATTR.Goals, DailyRules.encode(data.daily.day, data.daily.progress))
	player:SetAttribute(DailyRules.ATTR.Streak, data.streak)
end

local function pay(player: Player, reward: DailyRules.Reward, sku: string)
	AccountLevel.grantCogs(player, reward.cogs, sku)
	AccountLevel.bank(player, reward.xp, 0)
end

-- Starts a new day for `player` when one has begun (paying the streak), then mirrors.
function DailyGoals.refresh(player: Player)
	local data = Profiles.get(player)
	if not data then
		return
	end
	local day = today()
	local streak, paid = DailyRules.advance(data.streak, data.streakDay, day)
	data.streak, data.streakDay = streak, day
	if data.daily.day ~= day then
		data.daily = { day = day, progress = {} }
	end
	mirror(player, data)
	if paid then
		pay(player, DailyRules.streakReward(streak), `Streak:{streak}`)
		Analytics.event(player, "LoginStreak", streak)
		player:SetAttribute(DailyRules.ATTR.StreakPaid, streak)
	end
end

-- Adds `counts` (run counters, AchievementRules.RUN_STATS) to `player`'s goals for today and pays each one it
-- reaches. Returns the goals it paid.
function DailyGoals.record(player: Player, counts: { [string]: number }): { DailyRules.Goal }
	DailyGoals.refresh(player)
	local data = Profiles.get(player)
	if not data then
		return {}
	end
	local progress = data.daily.progress
	local reached = {}
	for _, goal in DailyRules.goals(data.daily.day) do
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
	for _, goal in reached do
		pay(player, goal, `Daily:{goal.id}`)
		Analytics.event(player, "DailyGoal", data.daily.day, { goal.id })
	end
	return reached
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
				offset += math.floor(days) * DailyRules.DAY
				for _, player in Players:GetPlayers() do
					DailyGoals.refresh(player)
				end
			end
		end)
		debugDays.Parent = ServerStorage
		local debugCounts = Instance.new("BindableEvent")
		debugCounts.Name = "DebugDailyCounts"
		debugCounts.Event:Connect(function(player: unknown, counts: unknown)
			if typeof(player) == "Instance" and player:IsA("Player") and type(counts) == "table" then
				local clean = {}
				for stat, amount in counts :: { [unknown]: unknown } do
					if type(stat) == "string" and type(amount) == "number" and amount == amount then
						clean[stat] = amount
					end
				end
				DailyGoals.record(player, clean)
			end
		end)
		debugCounts.Parent = ServerStorage
	end
end

return DailyGoals

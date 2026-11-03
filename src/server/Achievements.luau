--!strict
-- Each player's achievements (AchievementRules) from their profile (Profiles, `achievements`, `counters`): `record`
-- adds a run's counters (match ProgressService, banked with the run's XP), and `check` pays every achievement the
-- counters now reach, once: its Cogs (AccountLevel.grantCogs) and its title (Titles). Checked when the profile
-- loads, after each record, and after an unlock (Unlocks). Mirrored to clients in the player attributes
-- AchievementRules.ATTR.Earned and ATTR.Counters; clients toast a new one (AchievementToasts).
-- Studio: ServerStorage.DebugAchievementCounts (player, { [stat]: n }) records run counters.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local AccountLevel = require(script.Parent.AccountLevel)
local AchievementRules = require(ReplicatedStorage.Shared.AchievementRules)
local Analytics = require(script.Parent.Analytics)
local Profiles = require(script.Parent.Profiles)
local ProfileSchema = require(script.Parent.ProfileSchema)
local Titles = require(script.Parent.Titles)

local Achievements = {}

local function mirror(player: Player, data: ProfileSchema.Data, counts: { [string]: number })
	player:SetAttribute(AchievementRules.ATTR.Counters, AchievementRules.encodeCounts(counts))
	player:SetAttribute(AchievementRules.ATTR.Earned, AchievementRules.encode(data.achievements))
end

-- Pays every achievement `player`'s profile now reaches. Returns the ones it paid.
function Achievements.check(player: Player): { AchievementRules.Achievement }
	local data = Profiles.get(player)
	if not data then
		return {}
	end
	local counts = AchievementRules.counts(data.counters, data)
	local new = AchievementRules.newlyEarned(data.achievements, counts)
	local titled = false
	for _, achievement in new do
		table.insert(data.achievements, achievement.id)
		if achievement.title and not table.find(data.titles, achievement.title) then
			table.insert(data.titles, achievement.title)
			titled = true
		end
		AccountLevel.grantCogs(player, achievement.cogs, `Achievement:{achievement.id}`)
		Analytics.event(player, "Achievement", #data.achievements, { achievement.id })
	end
	if titled then
		Titles.mirror(player, data)
	end
	mirror(player, data, counts)
	return new
end

-- Adds `counts` (run counters, AchievementRules.RUN_STATS; others are dropped) to `player`'s profile, then
-- checks. Returns the achievements it paid.
function Achievements.record(player: Player, counts: { [string]: number }): { AchievementRules.Achievement }
	local data = Profiles.get(player)
	if not data then
		return {}
	end
	for stat, amount in counts do
		if table.find(AchievementRules.RUN_STATS, stat) and amount > 0 then
			data.counters[stat] = (data.counters[stat] or 0) + amount
		end
	end
	return Achievements.check(player)
end

-- Call once, after Profiles.start and AccountLevel.start.
function Achievements.start()
	Profiles.onLoaded(function(player)
		Achievements.check(player)
	end)
	if RunService:IsStudio() then
		local debugCounts = Instance.new("BindableEvent")
		debugCounts.Name = "DebugAchievementCounts"
		debugCounts.Event:Connect(function(player: unknown, counts: unknown)
			if typeof(player) == "Instance" and player:IsA("Player") and type(counts) == "table" then
				local clean = {}
				for stat, amount in counts :: { [unknown]: unknown } do
					if type(stat) == "string" and type(amount) == "number" then
						clean[stat] = amount
					end
				end
				Achievements.record(player, clean)
			end
		end)
		debugCounts.Parent = ServerStorage
	end
end

return Achievements

--!strict
-- Client only, used by both places: blue toasts, queued with the achievement ones (AchievementToasts.push), for
-- each daily goal the local player reaches (DailyRules.ATTR.Goals) and each login streak day paid
-- (ATTR.StreakPaid, Common.DailyGoals). The goals value the profile loads with shows nothing.
local Players = game:GetService("Players")

local AchievementToasts = require(script.Parent.AchievementToasts)
local DailyRules = require(script.Parent.DailyRules)
local Ui = require(script.Parent.Ui)

local DailyToasts = {}

function DailyToasts.start()
	local player = Players.LocalPlayer

	local function streakPaid()
		local streak = player:GetAttribute(DailyRules.ATTR.StreakPaid)
		if type(streak) == "number" then
			local reward = DailyRules.describe(DailyRules.streakReward(streak))
			AchievementToasts.push(`Login streak: day {streak}! {reward}`, Ui.COLOR.Blue)
		end
	end
	streakPaid()
	player:GetAttributeChangedSignal(DailyRules.ATTR.StreakPaid):Connect(streakPaid)

	local attr = DailyRules.ATTR.Goals
	local loaded = player:GetAttribute(attr) ~= nil
	local day, known = DailyRules.decode(player:GetAttribute(attr))
	player:GetAttributeChangedSignal(attr):Connect(function()
		local newDay, progress = DailyRules.decode(player:GetAttribute(attr))
		if loaded and newDay == day then
			for _, goal in DailyRules.goals(newDay) do
				if (progress[goal.id] or 0) >= goal.goal and (known[goal.id] or 0) < goal.goal then
					AchievementToasts.push(`Daily goal done: {goal.text}! {DailyRules.describe(goal)}`, Ui.COLOR.Blue)
				end
			end
		end
		loaded = true
		day, known = newDay, progress
	end)
end

return DailyToasts

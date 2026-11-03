--!strict
-- Client only, used by both places: a green toast for each achievement the local player earns (a new id in
-- AchievementRules.ATTR.Earned, Common.Achievements), one after another. The value the profile loads with shows
-- nothing.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AchievementRules = require(ReplicatedStorage.Shared.AchievementRules)
local Ui = require(ReplicatedStorage.Shared.Ui)

-- Seconds between queued toasts (a toast shows for about 2.3 s).
local SPACING = 3

local AchievementToasts = {}

function AchievementToasts.start()
	local player = Players.LocalPlayer
	local attr = AchievementRules.ATTR.Earned
	local loaded = player:GetAttribute(attr) ~= nil
	local known = AchievementRules.decode(player:GetAttribute(attr))
	local queue: { string } = {}
	local showing = false

	local function showNext()
		local text = table.remove(queue, 1)
		if not text then
			showing = false
			return
		end
		showing = true
		Ui.toast(text, Ui.COLOR.Good)
		task.delay(SPACING, showNext)
	end

	player:GetAttributeChangedSignal(attr):Connect(function()
		local earned = AchievementRules.decode(player:GetAttribute(attr))
		if loaded then
			for _, id in earned do
				local achievement = AchievementRules.get(id)
				if achievement and not table.find(known, id) then
					table.insert(queue, `Achievement: {achievement.name}! {AchievementRules.describe(achievement)}`)
				end
			end
			if not showing then
				showNext()
			end
		end
		loaded = true
		known = earned
	end)
end

return AchievementToasts

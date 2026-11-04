--!strict
-- Client only, used by both places: a green toast for each achievement the local player earns (a new id in
-- AchievementRules.ATTR.Earned, Common.Achievements), one after another. The value the profile loads with shows
-- nothing. `push` queues other progress toasts (DailyToasts) in the same line, so none hides another.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AchievementRules = require(ReplicatedStorage.Shared.AchievementRules)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local Ui = require(ReplicatedStorage.Shared.Ui)

-- Seconds between queued toasts (a toast shows for about 2.3 s).
local SPACING = 3

local AchievementToasts = {}

local queue: { { text: string, color: Color3, sound: string } } = {}
local showing = false

local function showNext()
	local toast = table.remove(queue, 1)
	if not toast then
		showing = false
		return
	end
	showing = true
	Ui.toast(toast.text, toast.color)
	Sounds.play(toast.sound)
	task.delay(SPACING, showNext)
end

-- Queues a toast of `text` (green unless `color`), playing `sound` (Config.SOUNDS, "Achievement" unless given)
-- as it shows.
function AchievementToasts.push(text: string, color: Color3?, sound: string?)
	table.insert(queue, { text = text, color = color or Ui.COLOR.Good, sound = sound or "Achievement" })
	if not showing then
		showNext()
	end
end

function AchievementToasts.start()
	local player = Players.LocalPlayer
	local attr = AchievementRules.ATTR.Earned
	local loaded = player:GetAttribute(attr) ~= nil
	local known = AchievementRules.decode(player:GetAttribute(attr))

	player:GetAttributeChangedSignal(attr):Connect(function()
		local earned = AchievementRules.decode(player:GetAttribute(attr))
		if loaded then
			for _, id in earned do
				local achievement = AchievementRules.get(id)
				if achievement and not table.find(known, id) then
					AchievementToasts.push(`Achievement: {achievement.name}! {AchievementRules.describe(achievement)}`)
				end
			end
		end
		loaded = true
		known = earned
	end)
end

return AchievementToasts

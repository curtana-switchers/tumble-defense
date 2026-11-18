--!strict
-- Client only, used by both places: a green toast for each achievement the local player earns (a new id in
-- AchievementRules.ATTR.Earned, Common.Achievements), one after another. The value the profile loads with shows
-- nothing. Codex finds (CodexRules.ATTR.Found) get a brass toast, a few at once sharing one. `push` queues other
-- progress toasts (DailyToasts) in the same line, so none hides another. They show as news toasts (Ui.newsToast):
-- over the loadout bar in a match.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AchievementRules = require(ReplicatedStorage.Shared.AchievementRules)
local CodexRules = require(ReplicatedStorage.Shared.CodexRules)
local Config = require(ReplicatedStorage.Shared.Config)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local Ui = require(ReplicatedStorage.Shared.Ui)

-- Seconds between queued toasts (a toast shows for about 2.3 s).
local SPACING = 3
-- Codex finds this close together share a toast.
local CODEX_BATCH = 1.5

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
	Ui.newsToast(toast.text, toast.color)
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

	-- Codex finds (CodexRules.ATTR.Found): those within CODEX_BATCH seconds of each other share one toast, and
	-- a tab's last find adds its title.
	local codexAttr = CodexRules.ATTR.Found
	local codexLoaded = player:GetAttribute(codexAttr) ~= nil
	local codexKnown = CodexRules.decode(player:GetAttribute(codexAttr))
	local fresh: { string } = {}
	local function flushCodex()
		local keys = fresh
		fresh = {}
		if #keys == 0 then
			return
		end
		local what = `{#keys} entries`
		if #keys <= 2 then
			local names = {}
			for _, key in keys do
				table.insert(names, CodexRules.name(key))
			end
			what = table.concat(names, " and ")
		end
		local cogs = 0
		for _, key in keys do
			cogs += CodexRules.cogs(key)
		end
		AchievementToasts.push(`Codex: {what} found! +{cogs} Cogs`, Ui.COLOR.Brass, "Achievement")
		local found = CodexRules.decode(player:GetAttribute(codexAttr))
		for _, tab in CodexRules.TABS do
			local before = 0
			for _, key in keys do
				before += if CodexRules.tabOf(key) == tab then 1 else 0
			end
			if before > 0 and CodexRules.complete(found, tab) then
				local title = Config.TITLES[Config.CODEX.titles[tab]]
				AchievementToasts.push(`Codex: all {string.lower(tab)} found! Title: {title}`)
			end
		end
	end
	player:GetAttributeChangedSignal(codexAttr):Connect(function()
		local found = CodexRules.decode(player:GetAttribute(codexAttr))
		if codexLoaded then
			for _, key in found do
				if not table.find(codexKnown, key) then
					if #fresh == 0 then
						task.delay(CODEX_BATCH, flushCodex)
					end
					table.insert(fresh, key)
				end
			end
		end
		codexLoaded = true
		codexKnown = found
	end)
end

return AchievementToasts

--!strict
-- Client only, used by both places: a brass toast, queued with the achievement ones (AchievementToasts.push), for
-- each season pass tier the local player reaches (SeasonRules.ATTR.Season rising within one season), naming what it
-- paid (the paid track's too with the season's pass) and playing SeasonTier. Many tiers at once (a big bank) show the
-- first few, then one toast for the rest. The value the profile loads with, and a new season starting, show nothing.
local Players = game:GetService("Players")

local AchievementToasts = require(script.Parent.AchievementToasts)
local Config = require(script.Parent.Config)
local Products = require(script.Parent.Products)
local SeasonRules = require(script.Parent.SeasonRules)
local Ui = require(script.Parent.Ui)

-- Tiers toasted one by one before the rest share a toast.
local MAX_TOASTS = 3

local SeasonToasts = {}

-- "Season tier 5! Hush Core · +25 Cogs" for tier `tier` of season `season`, with the paid track's reward when `paid`.
function SeasonToasts.text(season: SeasonRules.Season, tier: number, paid: boolean): string
	local words = {}
	for _, track: SeasonRules.Track in SeasonRules.TRACKS do
		if track ~= "paid" or paid then
			local reward = SeasonRules.describe(SeasonRules.reward(season, track, tier))
			if reward ~= "" then
				table.insert(words, reward)
			end
		end
	end
	local payout = table.concat(words, " · ")
	return if payout ~= "" then `Season tier {tier}! {payout}` else `Season tier {tier}!`
end

function SeasonToasts.start()
	local player = Players.LocalPlayer
	local attr = SeasonRules.ATTR.Season
	local loaded = player:GetAttribute(attr) ~= nil
	local n, xp = SeasonRules.decode(player:GetAttribute(attr))
	local known = SeasonRules.tier(xp)

	player:GetAttributeChangedSignal(attr):Connect(function()
		local newN, newXp = SeasonRules.decode(player:GetAttribute(attr))
		local tier = SeasonRules.tier(newXp)
		local season = Config.SEASONS[newN]
		if loaded and newN == n and tier > known and season then
			local paid = player:GetAttribute(Products.passAttr(season.pass)) == true
			for reached = known + 1, math.min(tier, known + MAX_TOASTS) do
				AchievementToasts.push(SeasonToasts.text(season, reached, paid), Ui.COLOR.BrassDark, "SeasonTier")
			end
			if tier > known + MAX_TOASTS then
				AchievementToasts.push(
					`Season tiers {known + MAX_TOASTS + 1}-{tier} reached! See the Season menu`,
					Ui.COLOR.BrassDark,
					"SeasonTier"
				)
			end
		end
		loaded = true
		n, known = newN, tier
	end)
end

return SeasonToasts

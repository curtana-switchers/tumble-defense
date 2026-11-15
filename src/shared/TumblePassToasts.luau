--!strict
-- Client only, used by both places: a brass toast, queued with the achievement ones (AchievementToasts.push), for
-- each Tumble Pass tier the local player reaches (TumblePassRules.ATTR.Xp rising), naming what it paid (the paid
-- track's too with the pass) and playing PassTier. Many tiers at once (a big bank) show the first few, then one toast
-- for the rest. The value the profile loads with shows nothing.
local Players = game:GetService("Players")

local AchievementToasts = require(script.Parent.AchievementToasts)
local Products = require(script.Parent.Products)
local TumblePassRules = require(script.Parent.TumblePassRules)
local Ui = require(script.Parent.Ui)

-- Tiers toasted one by one before the rest share a toast.
local MAX_TOASTS = 3

local TumblePassToasts = {}

-- "Pass tier 5! Hush Core · +25 Cogs" for tier `tier`, with the paid track's reward when `paid`.
function TumblePassToasts.text(tier: number, paid: boolean): string
	local words = {}
	for _, track: TumblePassRules.Track in TumblePassRules.TRACKS do
		if track ~= "paid" or paid then
			local reward = TumblePassRules.describe(TumblePassRules.reward(track, tier))
			if reward ~= "" then
				table.insert(words, reward)
			end
		end
	end
	local payout = table.concat(words, " · ")
	return if payout ~= "" then `Pass tier {tier}! {payout}` else `Pass tier {tier}!`
end

function TumblePassToasts.start()
	local player = Players.LocalPlayer
	local attr = TumblePassRules.ATTR.Xp
	local loaded = player:GetAttribute(attr) ~= nil
	local known = TumblePassRules.tier(TumblePassRules.decode(player:GetAttribute(attr)))

	player:GetAttributeChangedSignal(attr):Connect(function()
		local tier = TumblePassRules.tier(TumblePassRules.decode(player:GetAttribute(attr)))
		if loaded and tier > known then
			local paid = player:GetAttribute(Products.passAttr(TumblePassRules.KEY)) == true
			for reached = known + 1, math.min(tier, known + MAX_TOASTS) do
				AchievementToasts.push(TumblePassToasts.text(reached, paid), Ui.COLOR.BrassDark, "PassTier")
			end
			if tier > known + MAX_TOASTS then
				AchievementToasts.push(
					`Pass tiers {known + MAX_TOASTS + 1}-{tier} reached! See the Pass menu`,
					Ui.COLOR.BrassDark,
					"PassTier"
				)
			end
		end
		loaded = true
		known = tier
	end)
end

return TumblePassToasts

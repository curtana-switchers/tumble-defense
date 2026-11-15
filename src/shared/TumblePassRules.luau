--!strict
-- The Tumble Pass (Config.TUMBLE_PASS, DESIGN: Monetization, Permanent pass): one permanent track. Pass XP fills
-- tiers (`tier`), each paying its free track's reward and, to owners of the pass (`KEY`), its paid track's
-- (`reward`); past the last tier the free track pays bonus Cogs. Pure logic, testable through MCP. The server
-- (Common.TumblePass) mirrors a player's pass XP in ATTR.Xp.
local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

export type Track = "free" | "paid"
-- One tier's pay on one track (`bonus`: past the track's end).
export type Reward =
	{ tier: number, track: Track, cogs: number, title: string?, cosmetics: { string }, bonus: boolean? }

local PASS = Config.TUMBLE_PASS

local TumblePassRules = {}

TumblePassRules.ATTR = table.freeze({
	-- The player's pass XP (a number).
	Xp = "PassXp",
})

-- Its Config.PASSES key.
TumblePassRules.KEY = "TumblePass"
TumblePassRules.TRACKS = table.freeze({ "free", "paid" } :: { Track })

do
	assert(Config.PASSES[TumblePassRules.KEY], "Config.PASSES has no TumblePass")
	assert(Config.COSMETIC_THEMES[PASS.theme], `Tumble Pass: unknown theme {PASS.theme}`)
	assert(#PASS.free == #PASS.paid, "Tumble Pass: tracks of different lengths")
	for _, track in { PASS.free, PASS.paid } do
		for tier, entry in track do
			assert(not entry.title or Config.TITLES[entry.title], `Tumble Pass tier {tier}: unknown title`)
			for _, id in entry.cosmetics do
				local cosmetic = Config.COSMETICS[id]
				assert(cosmetic and cosmetic.tumblePass, `Tumble Pass tier {tier}: {id} isn't the pass's`)
			end
		end
	end
end

-- The number of tiers on each track.
function TumblePassRules.tiers(): number
	return #PASS.free
end

-- The tier `xp` pass XP reaches (0 for none; past the last tier it keeps counting), the XP into the next and its cost.
function TumblePassRules.tier(xp: number): (number, number, number)
	xp = math.max(0, xp)
	return xp // PASS.tierXp, xp % PASS.tierXp, PASS.tierXp
end

-- What tier `tier` pays on `track`: past the last tier, the free track's bonus Cogs and nothing paid.
function TumblePassRules.reward(track: Track, tier: number): Reward
	local entry: Types.PassTier? = (if track == "paid" then PASS.paid else PASS.free)[tier]
	if not entry then
		return {
			tier = tier,
			track = track,
			cogs = if track == "free" then PASS.bonusCogs else 0,
			cosmetics = {},
			bonus = true,
		}
	end
	return { tier = tier, track = track, cogs = entry.cogs, title = entry.title, cosmetics = entry.cosmetics }
end

-- What tiers `from` + 1 to `to` pay on `track`, in order.
function TumblePassRules.rewards(track: Track, from: number, to: number): { Reward }
	local rewards = {}
	for tier = from + 1, to do
		table.insert(rewards, TumblePassRules.reward(track, tier))
	end
	return rewards
end

-- What a profile's pass owes, given its XP, the last track tier paid on each track and the last tier paid as bonus,
-- and whether it owns the pass: the rewards in order and the new paid marks. Track tiers pay once each, so tiers
-- appended later pay even to a player already past them; bonus tiers pay past both the track's end and `bonusPaid`.
function TumblePassRules.owed(
	xp: number,
	freePaid: number,
	paidPaid: number,
	bonusPaid: number,
	owned: boolean
): ({ Reward }, number, number, number)
	local tier = TumblePassRules.tier(xp)
	local last = math.min(tier, TumblePassRules.tiers())
	local rewards = TumblePassRules.rewards("free", freePaid, last)
	freePaid = math.max(freePaid, last)
	if owned then
		for _, reward in TumblePassRules.rewards("paid", paidPaid, last) do
			table.insert(rewards, reward)
		end
		paidPaid = math.max(paidPaid, last)
	end
	local bonusFrom = math.max(bonusPaid, TumblePassRules.tiers())
	for _, reward in TumblePassRules.rewards("free", bonusFrom, tier) do
		table.insert(rewards, reward)
	end
	return rewards, freePaid, paidPaid, math.max(bonusPaid, tier)
end

-- `reward` in words: "Hush Core · +25 Cogs" (an empty string for nothing).
function TumblePassRules.describe(reward: Reward): string
	local words = {}
	for _, id in reward.cosmetics do
		local cosmetic = Config.COSMETICS[id]
		table.insert(words, if cosmetic then cosmetic.name else id)
	end
	if reward.title then
		table.insert(words, `{Config.TITLES[reward.title]} title`)
	end
	if reward.cogs > 0 then
		table.insert(words, `+{reward.cogs} Cogs`)
	end
	return table.concat(words, " · ")
end

-- The pass XP in an ATTR.Xp value (anything else reads as 0).
function TumblePassRules.decode(value: unknown): number
	return if type(value) == "number" and value == value and value >= 0 then math.floor(value) else 0
end

return TumblePassRules

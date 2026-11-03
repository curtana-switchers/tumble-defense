--!strict
-- Account level (Config.ACCOUNT_LEVEL) and its reward track (Config.REWARD_TRACK): the XP a run earns, the level
-- saved XP reaches, and what each level pays. Pure logic, testable through MCP. The server (Common.AccountLevel)
-- mirrors a player's saved XP and Cogs in the player attributes ATTR.Xp and ATTR.Cogs; the end screen gets the
-- run's Gain (AccountXp).
local Config = require(script.Parent.Config)

local LEVEL = Config.ACCOUNT_LEVEL
local TRACK = Config.REWARD_TRACK

-- What one level pays: Cogs, and maybe a TitleId and a CosmeticId.
export type Reward = { level: number, cogs: number, title: string?, cosmetic: string? }
-- A run's account XP banked: saved XP after, how much this bank added, the Cogs the run paid (Config.RUN_COGS) and
-- the rewards of the levels it reached.
export type Gain = { xp: number, gained: number, cogs: number, rewards: { Reward } }

local AccountRules = {}

AccountRules.ATTR = table.freeze({
	-- Saved account XP (number).
	Xp = "AccountXp",
	-- Saved Cogs (number).
	Cogs = "Cogs",
})
-- Levels on the track; every level past it pays Config.ACCOUNT_LEVEL.pastTrack Cogs.
AccountRules.TRACK_LEVELS = #TRACK

-- The XP for clearing `waves` waves and winning when `won`; a run not won pays a flat Config.ACCOUNT_LEVEL.loss
-- from `lossWaves` waves, else nothing.
function AccountRules.xp(waves: number, won: boolean): number
	if won then
		return math.max(0, waves) * LEVEL.wave + LEVEL.win
	end
	return if waves >= LEVEL.lossWaves then LEVEL.loss else 0
end

-- The Cogs a run pays for clearing `waves` waves and winning when `won` (a run not won as in `xp`).
function AccountRules.cogs(waves: number, won: boolean): number
	local pay = Config.RUN_COGS
	if won then
		return math.max(0, waves) * pay.wave + pay.win
	end
	return if waves >= LEVEL.lossWaves then pay.loss else 0
end

-- XP to go from level `level` - 1 to `level`.
function AccountRules.cost(level: number): number
	return LEVEL.first + LEVEL.step * (level - 1)
end

-- The level `xp` reaches, the XP past it and the next level's cost.
function AccountRules.level(xp: number): (number, number, number)
	local level = 0
	while xp >= AccountRules.cost(level + 1) do
		xp -= AccountRules.cost(level + 1)
		level += 1
	end
	return level, xp, AccountRules.cost(level + 1)
end

-- What reaching `level` (1 or more) pays.
function AccountRules.reward(level: number): Reward
	local entry = TRACK[level]
	if not entry then
		return { level = level, cogs = LEVEL.pastTrack }
	end
	return { level = level, cogs = entry.cogs, title = entry.title, cosmetic = entry.cosmetic }
end

-- What levels `from` + 1 to `to` pay, in order.
function AccountRules.rewards(from: number, to: number): { Reward }
	local rewards = {}
	for level = from + 1, to do
		table.insert(rewards, AccountRules.reward(level))
	end
	return rewards
end

-- `rewards` added up in words: "+100 Cogs · Title: Keep Defender · Confetti: Brass Confetti" (empty for none).
function AccountRules.describe(rewards: { Reward }): string
	local cogs = 0
	local items = {}
	for _, reward in rewards do
		cogs += reward.cogs
		if reward.title then
			table.insert(items, `Title: {Config.TITLES[reward.title] or reward.title}`)
		end
		if reward.cosmetic then
			local cosmetic = Config.COSMETICS[reward.cosmetic]
			table.insert(items, if cosmetic then `{cosmetic.kind}: {cosmetic.name}` else reward.cosmetic)
		end
	end
	if cogs > 0 then
		table.insert(items, 1, `+{cogs} Cogs`)
	end
	return table.concat(items, " · ")
end

return AccountRules

--!strict
-- Each player's rewards inbox (RewardRules): run rewards banked but not accepted yet, saved in the profile
-- (`rewards`) and mirrored as RewardRules.ATTR.Rewards. ProgressService adds each bank (`add`); closing the lobby's
-- rewards panel (RequestAcceptRewards) marks it seen, keeping its claims. The XP was saved when banked; the run Cogs
-- and reward track payouts wait as claims (`hold`, from AccountLevel) until AccountLevel pays them (`take`).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AccountRules = require(ReplicatedStorage.Shared.AccountRules)
local LevelRules = require(ReplicatedStorage.Shared.LevelRules)
local ProfileSchema = require(script.Parent.ProfileSchema)
local Profiles = require(script.Parent.Profiles)
local RemoteService = require(script.Parent.RemoteService)
local RewardRules = require(ReplicatedStorage.Shared.RewardRules)

local RewardInbox = {}

local function mirror(player: Player, data: ProfileSchema.Data)
	player:SetAttribute(RewardRules.ATTR.Rewards, RewardRules.encode(data.rewards))
end

-- `data`'s inbox, cleaned first if it was loaded but not cleaned yet (a hold before `start`'s load listener ran).
local function inboxOf(data: ProfileSchema.Data): RewardRules.Inbox
	if type((data.rewards :: any).claims) ~= "table" then
		data.rewards = RewardRules.clean(data.rewards)
	end
	return data.rewards
end

-- Puts a payout in `player`'s inbox to claim later: `cogs` Cogs, from reward track level `level` (nil: a run's) with
-- its title and cosmetic. False when their profile isn't loaded.
function RewardInbox.hold(player: Player, cogs: number, level: number?, title: string?, cosmetic: string?): boolean
	local data = Profiles.get(player)
	if not data then
		return false
	end
	RewardRules.hold(inboxOf(data), cogs, level, title, cosmetic)
	mirror(player, data)
	return true
end

-- Takes claim `id` (every claim for nil) out of `player`'s inbox, for the caller to pay. Returns them.
function RewardInbox.take(player: Player, id: number?): { RewardRules.Claim }
	local data = Profiles.get(player)
	if not data then
		return {}
	end
	local taken = RewardRules.take(inboxOf(data), id)
	if #taken > 0 then
		mirror(player, data)
	end
	return taken
end

-- Merges a bank into `player`'s inbox (RewardRules.add): season `season`'s XP went from `from` to `to`. `newRun`:
-- the first bank of this run.
function RewardInbox.add(
	player: Player,
	forms: { LevelRules.Gain },
	account: AccountRules.Gain?,
	season: number,
	from: number,
	to: number,
	newRun: boolean
)
	local data = Profiles.get(player)
	if not data then
		return
	end
	RewardRules.add(inboxOf(data), forms, account, season, from, to, newRun)
	mirror(player, data)
end

function RewardInbox.start()
	Profiles.onLoaded(function(player, data)
		data.rewards = RewardRules.clean(data.rewards)
		mirror(player, data)
	end)
	RemoteService.listen("RequestAcceptRewards", {}, function(player)
		local data = Profiles.get(player)
		if data then
			data.rewards = RewardRules.seen(inboxOf(data))
			mirror(player, data)
		end
	end)
end

return RewardInbox

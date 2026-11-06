--!strict
-- Each player's rewards inbox (RewardRules): run rewards banked but not accepted yet, saved in the profile
-- (`rewards`) and mirrored as RewardRules.ATTR.Rewards. ProgressService adds each bank (`add`); the player's Accept
-- tap in the lobby's rewards panel (RequestAcceptRewards) empties it. The rewards themselves were saved when banked.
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
	RewardRules.add(data.rewards, forms, account, season, from, to, newRun)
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
			data.rewards = RewardRules.empty()
			mirror(player, data)
		end
	end)
end

return RewardInbox

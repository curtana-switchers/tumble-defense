--!strict
-- The Daily and Weekly Challenges' win bonus (Config.CHALLENGE.bonus, ChallengeRules): paid once per player per day
-- (Daily) and per week (Weekly), the period saved in their profile (`challengeDay`, `challengeWeek`) and mirrored in
-- the player attributes ChallengeRules.claimedAttr (the lobby's pad cards show whether it is still to win). Both
-- places.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ChallengeRules = require(ReplicatedStorage.Shared.ChallengeRules)
local Profiles = require(script.Parent.Profiles)
local Types = require(ReplicatedStorage.Shared.Types)

local ChallengeBonus = {}

-- Marks `kind`'s bonus for period `period` paid to `player`. Returns true when it was still due (their profile is
-- loaded and they weren't paid it this period); the caller pays it.
function ChallengeBonus.claim(player: Player, kind: Types.ChallengeKind, period: number): boolean
	local data = Profiles.get(player)
	if not data then
		return false
	end
	local daily = kind == "Daily"
	if not ChallengeRules.bonusDue(if daily then data.challengeDay else data.challengeWeek, period) then
		return false
	end
	if daily then
		data.challengeDay = period
	else
		data.challengeWeek = period
	end
	player:SetAttribute(ChallengeRules.claimedAttr(kind), period)
	return true
end

-- Call once per place, after Profiles.start.
function ChallengeBonus.start()
	Profiles.onLoaded(function(player, data)
		player:SetAttribute(ChallengeRules.claimedAttr("Daily"), data.challengeDay)
		player:SetAttribute(ChallengeRules.claimedAttr("Weekly"), data.challengeWeek)
	end)
end

return ChallengeBonus

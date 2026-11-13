--!strict
-- The Weekly Challenge's win bonus (Config.CHALLENGE.bonus, ChallengeRules): paid once per player per week, the week
-- saved in their profile (`challengeWeek`) and mirrored in the player attribute ChallengeRules.CLAIMED_ATTR (the
-- lobby's pad card shows whether this week's is still to win). Both places.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ChallengeRules = require(ReplicatedStorage.Shared.ChallengeRules)
local Profiles = require(script.Parent.Profiles)

local ChallengeBonus = {}

-- Marks week `week`'s bonus paid to `player`. Returns true when it was still due (their profile is loaded and they
-- weren't paid it this week); the caller pays it.
function ChallengeBonus.claim(player: Player, week: number): boolean
	local data = Profiles.get(player)
	if not data or not ChallengeRules.bonusDue(data.challengeWeek, week) then
		return false
	end
	data.challengeWeek = week
	player:SetAttribute(ChallengeRules.CLAIMED_ATTR, week)
	return true
end

-- Call once per place, after Profiles.start.
function ChallengeBonus.start()
	Profiles.onLoaded(function(player, data)
		player:SetAttribute(ChallengeRules.CLAIMED_ATTR, data.challengeWeek)
	end)
end

return ChallengeBonus

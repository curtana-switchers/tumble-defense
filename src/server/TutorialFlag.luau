--!strict
-- Where each player stands with the tutorial match (TutorialRules), saved in their profile (`tutorial`): NEW (never
-- played: the lobby sends them to it), DONE (finished or skipped) or OFFERED (their first match after it is over,
-- so the end screen's offer to replay it is used up). Both places.
local Profiles = require(script.Parent.Profiles)

local TutorialFlag = {}

TutorialFlag.NEW = 0
TutorialFlag.DONE = 1
TutorialFlag.OFFERED = 2

-- `player`'s flag, or nil while their profile isn't loaded.
function TutorialFlag.of(player: Player): number?
	local data = Profiles.get(player)
	return if data then data.tutorial else nil
end

-- Sets `player`'s flag, never back to NEW. Returns false when their profile isn't loaded.
function TutorialFlag.set(player: Player, flag: number): boolean
	local data = Profiles.get(player)
	if not data then
		return false
	end
	data.tutorial = math.max(data.tutorial, flag)
	return true
end

return TutorialFlag

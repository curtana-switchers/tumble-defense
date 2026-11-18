--!strict
-- The first-session funnel across both places (Roblox's onboarding funnel, Analytics.onboarding): each step logs
-- once per player, in order, the last one saved in the profile (`onboard`). A step past a missed one still logs
-- (e.g. a new player pulled into a friend's run before the tutorial), but never one before the last. The tutorial's
-- beats are the Tutorial funnel (TutorialService), per go through it; this one only says whether it began and ended.
-- Profiles that had played before this existed (or before it loaded) skip it. The lobby also counts visits (joins
-- not from a teleport, `sessions`) with a Session event: its value the visit, its field the step reached.
local Profiles = require(script.Parent.Profiles)
local ProfileSchema = require(script.Parent.ProfileSchema)
local Analytics = require(script.Parent.Analytics)
local TutorialFlag = require(script.Parent.TutorialFlag)

local Onboarding = {}

Onboarding.STEPS = table.freeze({
	"FirstJoin", -- 1 lobby: a new player's first visit
	"TutorialStarted", -- 2 match: its first beat
	"TutorialEnded", -- 3 match: won or skipped (TutorialFinished / TutorialSkipped say which)
	"BackInLobby", -- 4 lobby: after it
	"FirstRunStarted", -- 5 match: the first wave of a run that isn't the tutorial, Practice Yard or Testing Range
	"FirstRunEnded", -- 6 match: that run's end screen (a quit ends nothing: the drop shows here)
	"CameBack", -- 7 lobby: a later visit, after the first run
} :: { string })

local INDEX: { [string]: number } = {}
for index, name in Onboarding.STEPS do
	INDEX[name] = index
end
local DONE = #Onboarding.STEPS

-- Logs step `name` for `player` if it comes after the last one they logged.
function Onboarding.step(player: Player, name: string)
	local step = INDEX[name]
	assert(step, `Unknown onboarding step {name}`)
	local data = Profiles.get(player)
	if not data or step <= data.onboard then
		return
	end
	data.onboard = step
	Analytics.onboarding(player, step, name)
end

-- True when `player` joined this server by a teleport from one of the game's places (not a new visit).
local function teleported(player: Player): boolean
	local ok, joinData = pcall(player.GetJoinData, player)
	local source = if ok and type(joinData) == "table" then joinData.SourcePlaceId else nil
	return type(source) == "number" and source ~= 0
end

-- Not the account's XP or Cogs: other load handlers (the login streak) pay those first.
local function isNew(data: ProfileSchema.Data): boolean
	return data.runs == 0 and data.tutorial == TutorialFlag.NEW
end

-- Call once per place, after Profiles.start; `lobby` true in the lobby.
function Onboarding.start(lobby: boolean)
	Profiles.onLoaded(function(player, data)
		if data.onboard == 0 and not isNew(data) then
			data.onboard = DONE
		end
		if not lobby then
			return
		end
		if not teleported(player) then
			data.sessions += 1
			Analytics.event(player, "Session", data.sessions, { Onboarding.STEPS[data.onboard] or "None" })
			if data.onboard == 0 then
				Onboarding.step(player, "FirstJoin")
			elseif data.onboard == INDEX.FirstRunEnded then
				Onboarding.step(player, "CameBack")
			end
		end
		if data.tutorial >= TutorialFlag.DONE then
			Onboarding.step(player, "BackInLobby")
		end
	end)
end

return Onboarding

--!strict
-- What each lobby tile showed when the player last opened it (profile `seen`, BadgeRules), mirrored in the player
-- attribute BadgeRules.ATTR.Seen, with their run count in ATTR.Runs, when the profile loads and after each change.
-- RequestMarkSeen saves a tile's current value (its badge clears), or a lobby guide key's (BadgeRules.GUIDE).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AccountRules = require(ReplicatedStorage.Shared.AccountRules)
local BadgeRules = require(ReplicatedStorage.Shared.BadgeRules)
local EmblemRules = require(ReplicatedStorage.Shared.EmblemRules)
local Profiles = require(script.Parent.Profiles)
local ProfileSchema = require(script.Parent.ProfileSchema)
local RemoteService = require(script.Parent.RemoteService)
local Validate = require(ReplicatedStorage.Shared.Validate)

local ATTR = BadgeRules.ATTR

local Seen = {}

local function mirror(player: Player, data: ProfileSchema.Data)
	player:SetAttribute(ATTR.Seen, BadgeRules.encode(data.seen))
	player:SetAttribute(ATTR.Runs, data.runs)
end

local function state(data: ProfileSchema.Data): BadgeRules.State
	local level = AccountRules.level(data.accountXp)
	local maps = EmblemRules.clean(data.maps)
	local _, open = EmblemRules.nextMap(maps, EmblemRules.cleanOwned(data.ownedMaps))
	return {
		level = level,
		earned = #data.achievements,
		day = data.daily.day,
		runs = data.runs,
		-- Up to the tutorial's stage: Tinker's Keep's later Survival clears (an easy map) don't replay the guide's shot.
		keep = math.min(EmblemRules.entry(maps, EmblemRules.TUTORIAL).cleared, EmblemRules.TUTORIAL_STAGE),
		open = open,
	}
end

-- Call once, after Profiles.start (both places: the match marks LoadoutButton).
function Seen.start()
	Profiles.onLoaded(mirror)
	RemoteService.listen("RequestMarkSeen", { Validate.oneOf(BadgeRules.KEYS) }, function(player, tile)
		local data = Profiles.get(player)
		if data then
			data.seen[tile :: string] = BadgeRules.value(tile :: BadgeRules.Key, state(data))
			mirror(player, data)
		end
	end)
end

return Seen

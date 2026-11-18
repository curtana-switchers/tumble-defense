--!strict
-- Roblox badges (Config.BADGES, growth hooks): one per whole Codex tab found. Codex awards a tab's badge when the
-- tab completes, and on profile load for every tab already complete (a find made before the badge existed, or an
-- award that failed). A badge id of 0 is skipped (not created yet). Awards run in their own thread and never yield
-- the caller; failures are logged and retried at the next load.
local BadgeService = game:GetService("BadgeService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local ProfileRules = require(ReplicatedStorage.Shared.ProfileRules)

local Badges = {}

-- Badges already held or awarded this server, by UserId then badge id (saves a web call per check).
local held: { [number]: { [number]: true } } = {}

-- Gives `player` the badge for Codex tab `tab`, unless it has no id yet, they hold it, or they play on a throwaway
-- copy (cheat mode: Profiles; the award comes at a later load on their real profile).
function Badges.awardTab(player: Player, tab: string)
	local id = Config.BADGES[tab]
	if not id or id == 0 or player:GetAttribute(ProfileRules.ATTR.Unsaved) == true then
		return
	end
	local userId = player.UserId
	local mine = held[userId]
	if not mine then
		mine = {}
		held[userId] = mine
	end
	if mine[id] then
		return
	end
	mine[id] = true
	task.spawn(function()
		local ok, result = pcall(function()
			if BadgeService:UserHasBadgeAsync(userId, id) then
				return true
			end
			return BadgeService:AwardBadgeAsync(userId, id)
		end)
		if not ok or result ~= true then
			-- Try again at the next load or tab completion.
			mine[id] = nil
			warn(`[Badges] {tab} badge {id} for {userId} not awarded: {result}`)
		end
	end)
end

function Badges.forget(player: Player)
	held[player.UserId] = nil
end

return Badges

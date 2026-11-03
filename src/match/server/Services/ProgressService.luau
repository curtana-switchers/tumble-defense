--!strict
-- Banks the form XP (LevelRules.xp) each player's match stats (StatsService) earn into their profile
-- (FormLevels.bank): at the end of the match, when the end screen gets it (FormXp), and when they leave or are
-- teleported mid-run (Profiles.onLeaving). Only what wasn't banked yet is added, so a player who leaves and
-- rejoins banks the rest later. The test range banks nothing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local FormLevels = require(ServerScriptService.Common.FormLevels)
local LevelRules = require(ReplicatedStorage.Shared.LevelRules)
local Profiles = require(ServerScriptService.Common.Profiles)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local StatsService = require(script.Parent.StatsService)

local ProgressService = {}

-- XP already banked, by UserId, then form.
local banked: { [number]: { [string]: number } } = {}
local enabled = false

-- Banks `player`'s unbanked form XP. Returns what was banked.
function ProgressService.bank(player: Player): { LevelRules.Gain }
	local record = StatsService.record(player.UserId)
	if not enabled or not record or not Profiles.get(player) then
		return {}
	end
	local done = banked[player.UserId] or {}
	banked[player.UserId] = done
	local gains = {}
	for form, formRecord in record.forms do
		local xp = LevelRules.xp(formRecord)
		gains[form] = xp - (done[form] or 0)
		done[form] = xp
	end
	return FormLevels.bank(player, gains)
end

-- The match ended with a result: banks each of `players`' XP and sends it to their end screen.
function ProgressService.finish(players: { Player })
	for _, player in players do
		RemoteService.fireClient("FormXp", player, ProgressService.bank(player))
	end
end

-- `range`: the test range (nothing banks). Call once.
function ProgressService.start(range: boolean)
	enabled = not range
	FormLevels.start(true)
	Profiles.onLeaving(function(player)
		ProgressService.bank(player)
	end)
end

return ProgressService

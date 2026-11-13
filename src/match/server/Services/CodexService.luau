--!strict
-- Finds Codex entries in a run (CodexRules, Common.Codex): every player in the match meets each enemy that spawns
-- (EnemyService.onSpawned), a player causes each status their forms land (EnemyService.onStatus) and uses each form
-- their match stats gain (StatsService.onForm). Nothing is found in the test range or the tutorial match.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Codex = require(ServerScriptService.Common.Codex)
local CodexRules = require(ReplicatedStorage.Shared.CodexRules)
local EnemyService = require(script.Parent.EnemyService)
local StatsService = require(script.Parent.StatsService)

local CodexService = {}

-- Keys already handed to Codex this match, by UserId, so a big wave doesn't look each one up again.
local tried: { [number]: { [string]: true } } = {}

local function find(player: Player?, key: string?)
	if not player or not key then
		return
	end
	local mine = tried[player.UserId] or {}
	tried[player.UserId] = mine
	if mine[key] then
		return
	end
	Codex.discover(player, key)
	-- Remembered once the profile holds it (one still loading tries again), or when it is no entry.
	if Codex.has(player, key) or not CodexRules.tabOf(key) then
		mine[key] = true
	end
end

-- `counting`: false in the test range and the tutorial match, where nothing is found. Call once, after
-- ProgressService.start.
function CodexService.start(counting: boolean)
	Codex.start()
	if not counting then
		return
	end
	EnemyService.onSpawned(function(kind)
		local key = CodexRules.enemyKey(kind)
		for _, player in Players:GetPlayers() do
			find(player, key)
		end
	end)
	EnemyService.onStatus(function(credit, status)
		find(credit.player or Players:GetPlayerByUserId(credit.userId), CodexRules.key("Statuses", status))
	end)
	StatsService.onForm(function(userId, form)
		find(Players:GetPlayerByUserId(userId), CodexRules.key("Forms", form))
	end)
end

return CodexService

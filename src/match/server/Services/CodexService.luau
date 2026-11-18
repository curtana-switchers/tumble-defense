--!strict
-- Finds Codex entries in a run (CodexRules, Common.Codex): every player in the match meets each enemy that spawns
-- (EnemyService.onSpawned), a player causes each status their forms land (EnemyService.onStatus), uses each form
-- their match stats gain (StatsService.onForm), and makes each surface, reaction and surface combo their forms put
-- down or set off (SurfaceService.onMade, EnemyService.onCombo), and finds each thread on the fronts of the perk
-- cards they're dealt (PerkService.onDealt). Nothing is found in the test range, the Practice Yard or the tutorial
-- match.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Codex = require(ServerScriptService.Common.Codex)
local CodexRules = require(ReplicatedStorage.Shared.CodexRules)
local EnemyService = require(script.Parent.EnemyService)
local PerkService = require(script.Parent.PerkService)
local Profiles = require(ServerScriptService.Common.Profiles)
local StatsService = require(script.Parent.StatsService)
local SurfaceService = require(script.Parent.SurfaceService)
local Types = require(ReplicatedStorage.Shared.Types)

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
	local function creditor(credit: Types.Credit): Player?
		return credit.player or Players:GetPlayerByUserId(credit.userId)
	end
	EnemyService.onStatus(function(credit, status)
		find(creditor(credit), CodexRules.key("Statuses", status))
	end)
	EnemyService.onCombo(function(_instance, combo, _element, credit)
		if credit then
			find(creditor(credit), CodexRules.key("Combos", CodexRules.reactionId(combo)))
		end
	end)
	SurfaceService.onMade(function(credit, kind, combo)
		local player = creditor(credit)
		find(player, CodexRules.key("Combos", kind))
		if combo then
			find(player, CodexRules.key("Combos", CodexRules.surfaceComboId(combo)))
		end
	end)
	PerkService.onDealt(function(player, cards)
		for _, card in cards do
			find(player, CodexRules.threadKey(card.perk))
		end
	end)
	StatsService.onForm(function(userId, form)
		find(Players:GetPlayerByUserId(userId), CodexRules.key("Forms", form))
	end)
	-- A form is told once, when first used: one used before the profile loaded is found now.
	Profiles.onLoaded(function(player)
		local record = StatsService.record(player.UserId)
		if record then
			for form in record.forms do
				find(player, CodexRules.key("Forms", form))
			end
		end
	end)
end

return CodexService

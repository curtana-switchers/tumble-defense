--!strict
-- The tutorial beat runner's handlers (TutorialService, TutorialRules.Call): what each call kind in the beat script
-- (TutorialBeats) does. `checks` say whether a step's action is done, `runs` are setups, fallbacks and cleanups.
-- Each gets the tutorial's player, the call and the step's memo (fresh for each step). Beat tasks add kinds here.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local DefenseService = require(script.Parent.DefenseService)
local LoadoutRules = require(ReplicatedStorage.Shared.LoadoutRules)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local PickRules = require(ReplicatedStorage.Shared.PickRules)
local PlayerService = require(script.Parent.PlayerService)
local ProgressService = require(script.Parent.ProgressService)
local TutorialRules = require(ReplicatedStorage.Shared.TutorialRules)
local Types = require(ReplicatedStorage.Shared.Types)
local UnlockRules = require(ReplicatedStorage.Shared.UnlockRules)
local Unlocks = require(ServerScriptService.Common.Unlocks)

-- What the runner sees of the match (MatchService).
export type Match = {
	phase: () -> Types.MatchPhase,
	wave: () -> number,
	players: () -> { Player },
	-- Readies `player` for the coming wave (as their Ready button).
	setReady: (player: Player) -> (),
}

-- A step's scratch space, fresh for each step.
export type Memo = {
	origin: Vector3?,
}

type Call = TutorialRules.Call
export type Check = (player: Player, call: Call, memo: Memo) -> boolean
export type Run = (player: Player, call: Call, memo: Memo) -> ()

local TutorialActions = {}

local match: Match

-- The form `player` took at level 2 (Config.LEVEL_PICKS[2]), if they own one.
local function pickedForm(player: Player): Types.DefenseId?
	local unlocks = Unlocks.of(player)
	if not unlocks then
		return nil
	end
	for _, id in Config.LEVEL_PICKS[2] do
		if UnlockRules.has(unlocks, id) then
			return id :: Types.DefenseId
		end
	end
	return nil
end

local function placed(player: Player, id: string?): boolean
	return id ~= nil and table.find(DefenseService.formsOf(player), id :: Types.DefenseId) ~= nil
end

-- Whether wave `wave`'s combat is over (its perk pick, the next build or the end).
local function cleared(wave: number): boolean
	local now, phase = match.wave(), match.phase()
	return now > wave or (now == wave and (phase == "Perk" or phase == "Ended"))
end

TutorialActions.checks = {
	-- Walked `studs` from where they stood as the step came up.
	Moved = function(player, call, memo)
		local position = PlayerService.position(player)
		if not position then
			return false
		end
		local origin = memo.origin or position
		memo.origin = origin
		return (position - origin).Magnitude >= (call.studs or 0)
	end,
	-- Placed form `form`.
	Placed = function(player, call)
		return placed(player, call.form)
	end,
	-- Readied up, or the wave already started.
	Ready = function(player)
		return player:GetAttribute(MatchRules.ATTR.Ready) == true or match.phase() == "Combat"
	end,
	-- Wave `wave` is fought.
	Cleared = function(_player, call)
		return cleared(call.wave or 0)
	end,
	-- Wave `wave`'s build phase (or later) is on: the perk pick before it is over.
	Building = function(_player, call)
		local wave = call.wave or 0
		local phase = match.phase()
		return phase == "Ended" or match.wave() > wave or (match.wave() == wave and phase == "Build")
	end,
	-- No level pick waits for them.
	Picked = function(player)
		return player:GetAttribute(PickRules.ATTR.Pick) == nil
	end,
	-- Placed the form they took at level 2, or took none (passes).
	PlacedPick = function(player)
		local form = pickedForm(player)
		return form == nil or placed(player, form)
	end,
	Upgraded = function(player)
		return DefenseService.upgradedBy(player)
	end,
	-- Rented a trap at the shop.
	Rented = function(player)
		return next(LoadoutRules.readRented(player:GetAttributes())) ~= nil
	end,
} :: { [string]: Check }

TutorialActions.runs = {
	-- A level 1 player levels up now (ProgressService.levelNow): its pick waits for them.
	LevelUp = function(player)
		ProgressService.levelNow(player)
	end,
	Ready = function(player)
		match.setReady(player)
	end,
} :: { [string]: Run }

-- Every kind `beats` calls has a handler. Returns the problem, or nil.
function TutorialActions.problem(beats: { TutorialRules.Beat }): string?
	for _, beat in beats do
		for _, step in beat.steps do
			if not TutorialActions.checks[step.check.kind] then
				return `step {step.id}: no check {step.check.kind}`
			end
			local runs = table.clone(step.setup or {})
			table.move(step.cleanup or {}, 1, #(step.cleanup or {}), #runs + 1, runs)
			if step.fallback then
				table.insert(runs, step.fallback)
			end
			for _, call in runs do
				if not TutorialActions.runs[call.kind] then
					return `step {step.id}: no handler {call.kind}`
				end
			end
		end
	end
	return nil
end

function TutorialActions.start(given: Match)
	match = given
end

return TutorialActions

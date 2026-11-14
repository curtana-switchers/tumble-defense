--!strict
-- The tutorial beat runner's handlers (TutorialService, TutorialRules.Call): what each call kind in the beat script
-- (TutorialBeats) does. `checks` say whether a step's action is done, `runs` are setups, fallbacks and cleanups.
-- Each gets the tutorial's player, the call and the step's memo (fresh for each step). Beat tasks add kinds here.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local DefenseService = require(script.Parent.DefenseService)
local EnemyService = require(script.Parent.EnemyService)
local LoadoutRules = require(ReplicatedStorage.Shared.LoadoutRules)
local LoadoutService = require(script.Parent.LoadoutService)
local MatchClock = require(ReplicatedStorage.Shared.MatchClock)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local PlayerService = require(script.Parent.PlayerService)
local RouteService = require(script.Parent.RouteService)
local TutorialHook = require(script.Parent.TutorialHook)
local TutorialRules = require(ReplicatedStorage.Shared.TutorialRules)
local TutorialSpots = require(script.Parent.TutorialSpots)
local Types = require(ReplicatedStorage.Shared.Types)
local WeaponService = require(ServerScriptService.Common.WeaponService)

-- What the runner sees of the match (MatchService).
export type Match = TutorialHook.Match

-- A step's scratch space, fresh for each step.
export type Memo = {
	origin: Vector3?,
	-- When the step's check first ran (os.clock()).
	since: number?,
	-- A step's safety net: when it last ran (os.clock(); TutorialService), and each enemy's place then (Unstick).
	ranAt: number?,
	spots: { [Folder]: Vector3 }?,
	-- The player's attack count as the step came up (Cleared's `count`).
	attacksAt: number?,
}

type Call = TutorialRules.Call
export type Check = (player: Player, call: Call, memo: Memo) -> boolean
export type Run = (player: Player, call: Call, memo: Memo) -> ()

local TutorialActions = {}

local match: Match
-- The Lure following the player through the basics' fight (Brawl), and what moves it.
local brawl: Types.Lure? = nil
local brawlLoop: RBXScriptConnection? = nil
-- Where a Lure waits while its player has no body: far below everything, so no enemy is held by it.
local NOWHERE = Vector3.new(0, -10000, 0)
-- Studs past the Brawl Lure's stop distance an enemy still counts as standing at the player (an attack's reach).
local BRAWL_SLACK = 2.5
-- Damage that defeats anything (Unstick).
local STUCK_DAMAGE = 1e9

local function placed(player: Player, id: string?): boolean
	return id ~= nil and table.find(DefenseService.formsOf(player), id :: Types.DefenseId) ~= nil
end

-- The flat distance from `player` to map spot `name`, or nil (no body, or no such spot on the map).
local function spotGap(player: Player, name: string?): number?
	local spot = if name then TutorialSpots.spot(name) else nil
	local position = PlayerService.position(player)
	if not spot or not position then
		return nil
	end
	local offset = position - spot.Position
	return Vector3.new(offset.X, 0, offset.Z).Magnitude
end

-- The basics' fight is over: its Lure goes.
local function calm()
	if brawl then
		brawl.dead = true
		brawl = nil
	end
	if brawlLoop then
		brawlLoop:Disconnect()
		brawlLoop = nil
	end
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
	-- Within `studs` (flat) of map spot `spot`; passes on a map without it.
	Near = function(player, call)
		local gap = spotGap(player, call.spot)
		if gap == nil then
			return TutorialSpots.spot(call.spot or "") == nil
		end
		return gap <= (call.studs or 0)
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
	-- Wave `wave` is fought, and the player has attacked `count` times since the step came up (none by default).
	Cleared = function(player, call, memo)
		local attacks = WeaponService.attacksOf(player)
		local from = memo.attacksAt or attacks
		memo.attacksAt = from
		return cleared(call.wave or 0) and attacks - from >= (call.count or 0)
	end,
	-- Wave `wave`'s build phase (or later) is on: the perk pick before it is over.
	Building = function(_player, call)
		local wave = call.wave or 0
		local phase = match.phase()
		return phase == "Ended" or match.wave() > wave or (match.wave() == wave and phase == "Build")
	end,
	Upgraded = function(player)
		return DefenseService.upgradedBy(player)
	end,
	-- Rented a trap at the shop.
	Rented = function(player)
		return next(LoadoutRules.readRented(player:GetAttributes())) ~= nil
	end,
	-- The step has been up `seconds` (real).
	Elapsed = function(_player, call, memo)
		local since = memo.since or os.clock()
		memo.since = since
		return os.clock() - since >= (call.seconds or 0)
	end,
	-- The hook's horde part is over: its troll is at the Core (TutorialHook).
	HordeDown = function()
		return TutorialHook.hordeDown()
	end,
	-- The hook's Core fell and its wave was reset.
	CoreFell = function()
		return TutorialHook.fell()
	end,
} :: { [string]: Check }

TutorialActions.runs = {
	-- Slow motion: the fight's clock at `scale` for `seconds` (Config.TUTORIAL_MATCH.slow's by default).
	Slow = function(_player, call)
		local slow = Config.TUTORIAL_MATCH.slow
		MatchClock.slow(call.scale or slow.scale, call.seconds or slow.seconds)
	end,
	-- An icon card (`card`, TutorialRules.encodeCard's text), held Config.TUTORIAL_MATCH.card seconds on screen.
	Card = function(player, call)
		player:SetAttribute(TutorialRules.ATTR.Card, call.card)
		player:SetAttribute(TutorialRules.ATTR.CardAt, workspace:GetServerTimeNow())
	end,
	-- Hands the player trap `form` (LoadoutService.give): the next slot opens holding it.
	Give = function(player, call)
		if call.form then
			LoadoutService.give(player, call.form)
		end
	end,
	-- Through the basics' fight enemies stop and fight `player` once they're in reach (a Lure that follows them),
	-- so the punch lesson has a target; Calm ends it.
	Brawl = function(player)
		calm()
		local settings = Config.TUTORIAL_MATCH.basics.brawl
		local held: Types.Lure = {
			position = NOWHERE,
			radius = settings.radius,
			reach = settings.reach,
			decoy = false,
			stops = true,
			dead = false,
			hit = function() end,
		}
		brawl = held
		EnemyService.addLure(held)
		brawlLoop = RunService.Heartbeat:Connect(function()
			local position = PlayerService.position(player)
			held.position = if position
				then Vector3.new(position.X, RouteService.heightAt(position), position.Z)
				else NOWHERE
			-- At most `most` stand at the player: the Lure stops holding new ones while that many are in reach.
			local standing = 0
			for _, body in EnemyService.snapshot() do
				local offset = body.position - held.position
				if Vector3.new(offset.X, 0, offset.Z).Magnitude - body.radius <= settings.reach + BRAWL_SLACK then
					standing += 1
				end
			end
			held.stops = standing < settings.most
		end)
	end,
	Calm = function()
		calm()
	end,
	-- A fight's safety net, every Config.TUTORIAL_MATCH.stuck.every seconds: an enemy that hasn't moved since the
	-- last check and stands farther than `reach` from every player is stuck (wedged somewhere), so it's defeated (its
	-- coins paid as usual). Enemies stopped to fight the player wait for them (the tutorial waits for the player).
	Unstick = function(_player, _call, memo)
		local stuck = Config.TUTORIAL_MATCH.stuck
		local spots: { [Folder]: Vector3 } = memo.spots or {}
		local now: { [Folder]: Vector3 } = {}
		local players = {}
		for _, player in match.players() do
			local position = PlayerService.position(player)
			if position then
				table.insert(players, position)
			end
		end
		for _, body in EnemyService.snapshot() do
			local was = spots[body.instance]
			now[body.instance] = body.position
			if match.phase() ~= "Combat" or not was or (body.position - was).Magnitude > stuck.moved then
				continue
			end
			local near = false
			for _, position in players do
				near = near or (body.position - position).Magnitude <= stuck.reach
			end
			if not near then
				warn(`[TutorialActions] an enemy stuck at {body.position} on wave {match.wave()}: popping it`)
				EnemyService.damage(body.instance, STUCK_DAMAGE, "Physical", true, nil)
			end
		end
		memo.spots = now
	end,
	-- The hook's safety nets (TutorialHook): the slams forced, and the Core dropped.
	ForceTroll = function()
		TutorialHook.force()
	end,
	FallNow = function()
		TutorialHook.fallNow()
	end,
	-- The hook (TutorialHook): the kill box staged, the player armed and stood at its exit, the troll on its way,
	-- the rewind and putting it all back.
	Stage = function(player)
		TutorialHook.stage(player)
	end,
	Arm = function(player)
		TutorialHook.arm(player)
	end,
	Fight = function()
		TutorialHook.fight()
	end,
	Troll = function()
		TutorialHook.troll()
	end,
	Rewind = function(player)
		TutorialHook.rewind(player)
	end,
	Unstage = function(player)
		TutorialHook.unstage(player)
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
	TutorialHook.start(given)
end

return TutorialActions

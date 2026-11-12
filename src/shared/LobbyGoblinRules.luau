--!strict
-- Kicking the lobby's goblins (user 2026-11-09: every goblin equally kickable, with the physics enemies have in a
-- match). Every walking goblin in the hub, the sweepers and wanderers (SweeperRules), is
-- knocked with the match's own knock (EnemyRules.plan): it flies with whole flips, bounces off walls or slams into
-- one at speed and is pinned there a moment, skids to a stop and walks back, round anything in the way. The walls
-- are a walk grid of the hub (FlowField) that GoblinService builds and publishes as ReplicatedStorage[FOLDER]'s
-- attributes, so server and clients plan the same knock from the same attributes. A punt is a light kick, or a hard
-- one from a player whose last run was lost or who kicks it in a running jump (no rewards: lobby activity rule).
-- On a goblin model: EnemyRules.ATTR's KnockOrigin, KnockVelocity, KnockAt, KnockRejoinMax and KnockSpeed (the
-- knock), plus ATTR below.
local Config = require(script.Parent.Config)
local EnemyRules = require(script.Parent.EnemyRules)
local FlowField = require(script.Parent.FlowField)
local Types = require(script.Parent.Types)

local LobbyGoblinRules = {}

LobbyGoblinRules.FOLDER = "LobbyWalk"
-- The FOLDER attribute listing the walk cells that are props (FlowField.encodeCells): a kicked goblin bounces off
-- them like a kickball; into anything else solid (walls, the edge of the floor) it slams.
LobbyGoblinRules.PROP_CELLS = "PropCells"

LobbyGoblinRules.ATTR = table.freeze({
	-- The UserId of the player who punted it last, and whether that was a hard punt.
	PuntBy = "PuntBy",
	PuntHard = "PuntHard",
	-- Its kind (Config.LOBBY_LIFE.kinds) and job (Job), set when built.
	Kind = "Kind",
	Job = "Job",
})

export type Kind = { radius: number, weight: number, girth: number }
-- What a goblin does as it walks (LobbyLife builds what it holds, LobbySweeper animates it): pushes a broom, hauls a
-- crate, waves a feather duster overhead or carries a tray of mugs.
export type Job = "Sweep" | "Carry" | "Dust" | "Serve"

-- The job named by attribute value `name` (Sweep when it isn't one).
function LobbyGoblinRules.job(name: unknown): Job
	return if name == "Carry" or name == "Dust" or name == "Serve" then name else "Sweep"
end

-- The kind named by attribute value `name` (Normal when it isn't one).
function LobbyGoblinRules.kind(name: unknown): Kind
	local kinds = Config.LOBBY_LIFE.kinds :: { [string]: Kind }
	return (type(name) == "string" and kinds[name]) or kinds.Normal
end

-- How near (flat studs) a player's root must come to a goblin of `radius` to kick it.
function LobbyGoblinRules.reach(radius: number): number
	local L = Config.LOBBY_LIFE
	return L.bumpReach + radius - L.kinds.Normal.radius
end

-- The knock field over walk grid `walls`: no routes or pits, just walls to slam into and props to bounce off
-- (the cells in FOLDER attributes `attributes`' PROP_CELLS).
function LobbyGoblinRules.field(walls: Types.WalkGrid, attributes: { [string]: unknown }): Types.EnemyField
	local propCells: { [number]: true } = {}
	for _, i in FlowField.decodeCells(attributes[LobbyGoblinRules.PROP_CELLS]) do
		propCells[i] = true
	end
	local L = Config.LOBBY_LIFE
	return {
		routes = {},
		pits = {},
		min = walls.min,
		max = walls.min + Vector3.new(walls.columns * walls.cell, 0, walls.rows * walls.cell),
		walls = walls,
		propCells = propCells,
		slamSpeed = L.slamSpeed,
		propKeep = L.propKeep,
		slamSlide = L.slamSlide,
		fullReach = true,
	}
end

-- A punt's launch along `dir` (flat unit) on a goblin of `weight`: a heavy one barely moves, a light one flies.
function LobbyGoblinRules.launch(dir: Vector3, hard: boolean, weight: number): Vector3
	local punt = if hard then Config.LOBBY_LIFE.puntHard else Config.LOBBY_LIFE.punt
	return (dir * punt.out + Vector3.new(0, punt.up, 0)) / weight
end

-- The knock on `model`'s attributes and its plan onto `path`, reusing `cached` while it's the same knock. Nil when
-- it has never been knocked.
function LobbyGoblinRules.plan(
	field: Types.EnemyField,
	attributes: { [string]: unknown },
	path: Types.EnemyPath,
	radius: number,
	cached: Types.KnockPlan?
): Types.KnockPlan?
	local knock = EnemyRules.readKnock(attributes)
	if not knock or knock.at <= 0 then
		return nil
	end
	if cached and cached.knock.at == knock.at then
		return cached
	end
	return EnemyRules.plan(field, path, knock, radius)
end

-- Relaxation passes for `spread`, and the height gap (in their two radii) past which a pair passes over each other.
local SPREAD_PASSES = 3
local TALL = 1.2

-- Keeps goblins from standing inside each other (user 2026-11-10): flat offsets for ground points `points` (bodies
-- of `radii`) that push every pair closer than Config.LOBBY_LIFE.spacing x their radii apart, half each; pairs
-- far apart in height (one flying over) are left alone. A pair on the same spot parts by list order, so the same
-- list in the same order gives every client and the server the same offsets.
function LobbyGoblinRules.spread(points: { Vector3 }, radii: { number }): { Vector3 }
	local spacing = Config.LOBBY_LIFE.spacing
	local moved = table.clone(points)
	for _ = 1, SPREAD_PASSES do
		for i = 1, #moved do
			for j = i + 1, #moved do
				local need = (radii[i] + radii[j]) * spacing
				local gap = moved[i] - moved[j]
				-- A goblin stands about 2.3 radii tall: one this far over another clears its head.
				if math.abs(gap.Y) >= (radii[i] + radii[j]) * TALL then
					continue
				end
				local across = Vector3.new(gap.X, 0, gap.Z)
				local distance = across.Magnitude
				if distance >= need then
					continue
				end
				local away = if distance > 1e-3
					then across / distance
					else Vector3.new(math.cos(i * 2.4 + j), 0, math.sin(i * 2.4 + j))
				local push = away * (need - distance) / 2
				moved[i] += push
				moved[j] -= push
			end
		end
	end
	local offsets = table.create(#points)
	for i, point in points do
		offsets[i] = moved[i] - point
	end
	return offsets
end

return table.freeze(LobbyGoblinRules)

--!strict
-- How an enemy's look enters (M10 polish): one fresh out of a portal (it starts on its route's start) hops up and
-- forward out of the rift, stretching as it leaves and squashing as it lands, with a puff of the portal's colour; a
-- flyer glides out instead; a boss's hop is bigger and slower, landing with a thud. One spawned mid-route (a
-- Splitter's copies, a boss's crew and next phase, summons) just pops up to size. The look only: the hop is an offset
-- on the body's centre and a scale on its pose (EnemyAnimator `grow`), and the server never sees it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Detail = require(ReplicatedStorage.Shared.Detail)
local Effects = require(ReplicatedStorage.Shared.Effects)
local PortalRules = require(ReplicatedStorage.Shared.PortalRules)
local Sounds = require(ReplicatedStorage.Shared.Sounds)

local EnemyEntrance = {}

export type Style = "Hop" | "Glide" | "Pop"

export type Entrance = {
	style: Style,
	-- MatchClock time it started, and how long it takes.
	startedAt: number,
	duration: number,
	-- The body centre it leaves from (inside the rift) and how high the hop peaks over the straight line.
	from: Vector3,
	height: number,
	boss: boolean,
	radius: number,
	launched: boolean,
	landed: boolean,
}

-- Seconds: a hop, a boss's hop, a glide, a pop. A spawn already older than its entrance just appears.
local HOP_TIME = 0.45
local BOSS_HOP_TIME = 0.85
local GLIDE_TIME = 0.6
local POP_TIME = 0.28
-- Hop peak: studs plus a share of the body radius.
local HOP_HEIGHT = 1.5
local HOP_HEIGHT_SHARE = 0.7
local BOSS_HEIGHT_SHARE = 0.9
-- Size it starts at (it grows to full over the first GROW_SHARE of a hop or glide), and a pop's.
local START_SIZE = 0.55
local GROW_SHARE = 0.5
local POP_SIZE = 0.3
-- Squash given to the pose spring (EnemyAnimator.squash): a stretch on leaving, a squash on landing.
local LAUNCH_STRETCH = -0.7
local LAND_SQUASH = 1.1
-- Starts this many body radii behind the route start (the rift is PortalRules.BACK behind it).
local BEHIND = 0.6
-- A spawn counts as from the portal while this close to its route's start.
local START_SLACK = 0.5
-- The portal's glow (PortalLook GLOW).
local PUFF_COLOR = Color3.fromRGB(200, 130, 255)
local DUST_COLOR = Color3.fromRGB(205, 185, 150)

local function smooth(t: number): number
	return t * t * (3 - 2 * t)
end

local function easeOutBack(t: number): number
	local c = 1.7
	return 1 + (c + 1) * (t - 1) ^ 3 + c * (t - 1) ^ 2
end

-- The entrance of an enemy that streamed in at `now` (MatchClock): `distance` and `startedAt` are its first walk
-- (attributes Distance, StartedAt), `start` and `direction` its route's start and heading there (ground), `split`
-- whether it is a Splitter's copy. Nil when it is too old to enter.
function EnemyEntrance.new(
	distance: number,
	startedAt: number,
	now: number,
	start: Vector3,
	direction: Vector3,
	radius: number,
	flying: boolean,
	boss: boolean,
	split: boolean
): Entrance?
	local style: Style = if distance > START_SLACK or split then "Pop" elseif flying then "Glide" else "Hop"
	local duration = if style == "Pop"
		then POP_TIME
		elseif style == "Glide" then GLIDE_TIME
		elseif boss then BOSS_HOP_TIME
		else HOP_TIME
	if now - startedAt >= duration then
		return nil
	end
	local back = direction * (PortalRules.BACK + radius * BEHIND)
	return {
		style = style,
		startedAt = startedAt,
		duration = duration,
		from = start - back + Vector3.new(0, radius, 0),
		height = if boss then radius * BOSS_HEIGHT_SHARE else HOP_HEIGHT + radius * HOP_HEIGHT_SHARE,
		boss = boss,
		radius = radius,
		launched = now - startedAt > duration * 0.25,
		landed = false,
	}
end

-- Where the body's centre shows at `now` in place of `center` (where it walks), its size (EnemyAnimator `grow`),
-- the squash to give the pose spring this frame (0 for none) and whether it is over. `ground` is the floor under it.
function EnemyEntrance.step(
	entrance: Entrance,
	now: number,
	center: Vector3,
	ground: Vector3
): (Vector3, number, number, boolean)
	local t = math.clamp((now - entrance.startedAt) / entrance.duration, 0, 1)
	local squash = 0
	if entrance.style == "Pop" then
		return center, POP_SIZE + (1 - POP_SIZE) * easeOutBack(t), 0, t >= 1
	end
	local grow = START_SIZE + (1 - START_SIZE) * smooth(math.min(t / GROW_SHARE, 1))
	if not entrance.launched then
		entrance.launched = true
		if entrance.style == "Hop" then
			squash = LAUNCH_STRETCH
		end
		if entrance.style == "Glide" and not Detail.low() then
			Effects.burst(entrance.from, PUFF_COLOR, 8, 12, entrance.radius * 0.35)
		end
	end
	local shown: Vector3
	if entrance.style == "Glide" then
		shown = entrance.from:Lerp(center, 1 - (1 - t) ^ 2)
	else
		shown = entrance.from:Lerp(center, t) + Vector3.new(0, 4 * t * (1 - t) * entrance.height, 0)
	end
	if t >= 1 and not entrance.landed then
		entrance.landed = true
		if entrance.style == "Hop" then
			squash = LAND_SQUASH
			local at = ground + Vector3.new(0, 0.3, 0)
			if entrance.boss then
				Sounds.playSpaced("WallThud", 0.15, at)
			end
			if not Detail.low() then
				if entrance.boss then
					Effects.burst(at, DUST_COLOR, 24, 25, entrance.radius * 0.35)
					Effects.burst(at, PUFF_COLOR, 16, 20, entrance.radius * 0.3)
				else
					Effects.burst(at, PUFF_COLOR, 8, 14, entrance.radius * 0.4)
				end
			end
		end
	end
	return shown, grow, squash, t >= 1
end

return EnemyEntrance

--!strict
-- The goblins playing at the bounce corner (0.5.33.0; LobbyLife builds them, LobbyCourseGoblin poses them), pure
-- logic. Each runs one looped routine by server time, so every client sees the same: runs at the Swinging Log and
-- is knocked back by it, gets up, runs under it at the top of its swing, bounces up the three Spring Pads into the
-- hay, climbs off and walks back round the side. The log swings by server time too (LobbyLog), so the loop is a
-- whole number of swings and the goblins take turns a whole number of swings apart.
-- Positions are in the strip's frame: `out` from the hub's centre along it, `side` to its right, height over the mat.
local Config = require(script.Parent.Config)

local CourseRules = {}

-- The bounce corner's stations, shared with LobbyPlay, which builds them. Each pad: how far out, and its launch
-- (studs/s) out along the strip and up; each throws you onto the next, the last into the hay.
CourseRules.LOG_OUT = 23
CourseRules.PADS = table.freeze({
	table.freeze({ out = 33, along = 18, up = 55 }),
	table.freeze({ out = 43, along = 18, up = 55 }),
	table.freeze({ out = 53, along = 13, up = 58 }),
})

local GRAVITY = 196.2 -- a pad's throw flies as a player's would
local START = Vector2.new(0, 16)
local HIT = Vector2.new(0, CourseRules.LOG_OUT - 1.3) -- where it stands when the log comes through
local KNOCKED = Vector2.new(0, 13)
local HAY = Vector2.new(0, 60.7)
local HAY_TOP = 2.7
local HAY_OFF = Vector2.new(8, 58) -- the floor beside the hay, clear of the mat's edge
local BACK = Vector2.new(8, 16) -- clear of the log frame's legs
local KNOCK_HOP = 3
local KNOCK_TIME = 0.7
local DAZED = 1.1
local RISE = 0.5
local HAY_DAZED = 0.8
local HOP_OFF = 0.5
-- The first tumble hits on this swing; a positive log angle swings it out along the strip, so half a swing later
-- it comes through inward, into the goblin.
local HIT_SWINGS = 1.5

export type Pose = {
	at: Vector2, -- (side, out)
	height: number,
	roll: number,
	lie: number,
	facing: Vector2,
	knock: Vector2,
	walking: boolean,
	flailing: boolean,
}
export type Event = { t: number, sound: string, at: Vector2 }

type Segment = {
	start: number,
	time: number,
	from: Vector2,
	to: Vector2,
	h0: number,
	h1: number,
	hop: number,
	roll0: number,
	roll1: number,
	lie0: number,
	lie1: number,
	walking: boolean,
	flailing: boolean,
	facing: Vector2,
	knock: Vector2,
}

local segments: { Segment } = {}
local events: { Event } = {}
local padTimes: { number } = {}
local total = 0
local here = START
local height = 0
local facing = Vector2.new(0, 1)

local function add(
	time: number,
	to: Vector2,
	h1: number,
	opts: {
		hop: number?,
		roll0: number?,
		roll1: number?,
		lie0: number?,
		lie1: number?,
		walking: boolean?,
		flailing: boolean?,
		face: Vector2?,
		knock: Vector2?,
	}
)
	local move = to - here
	local way = if move.Magnitude > 0.05 then move.Unit else facing
	local look = opts.face or way
	local segment: Segment = {
		start = total,
		time = time,
		from = here,
		to = to,
		h0 = height,
		h1 = h1,
		hop = opts.hop or 0,
		roll0 = opts.roll0 or 0,
		roll1 = opts.roll1 or (opts.roll0 or 0),
		lie0 = opts.lie0 or 0,
		lie1 = opts.lie1 or (opts.lie0 or 0),
		walking = opts.walking == true,
		flailing = opts.flailing == true,
		facing = look,
		knock = opts.knock or way,
	}
	table.insert(segments, segment)
	total += time
	here = to
	height = h1
	facing = look
end

local function stand(until_: number)
	if until_ > total then
		add(until_ - total, here, height, {})
	end
end

local function go(to: Vector2, speed: number)
	add((to - here).Magnitude / speed, to, 0, { walking = true })
end

local L = Config.LOBBY_LIFE
local swing = Config.LOBBY_PLAY.logPeriod

-- The hit: stands before the log and is knocked back toward the hub.
local toHit = (HIT - START).Magnitude / L.courseRun
local tHit = HIT_SWINGS * swing
stand(tHit - toHit)
go(HIT, L.courseRun)
table.insert(events, { t = total, sound = "GoblinBump", at = HIT })
local outward = Vector2.new(0, 1)
add(
	KNOCK_TIME,
	KNOCKED,
	0,
	{ hop = KNOCK_HOP, roll0 = 0, roll1 = 2.5 * math.pi, lie0 = 0, lie1 = 1, flailing = true, face = outward }
)
table.insert(events, { t = total, sound = "GoblinLand", at = KNOCKED })
add(DAZED, KNOCKED, 0, { roll0 = 2.5 * math.pi, lie0 = 1, face = outward, knock = KNOCKED - HIT })
add(RISE, KNOCKED, 0, {
	roll0 = 2.5 * math.pi,
	roll1 = 2 * math.pi,
	lie0 = 1,
	lie1 = 0,
	face = outward,
	knock = KNOCKED - HIT,
})
go(START, L.courseWalk)

-- The second go: under the log when it's at the top of a swing, on to the first pad.
local logDistance = CourseRules.LOG_OUT - START.Y
local toLog = logDistance / L.courseRun
local underAt = (math.floor((total + toLog) / (swing / 2) - 0.5) + 1.5) * swing / 2
stand(underAt - toLog)
local firstPad = CourseRules.PADS[1]
go(Vector2.new(0, firstPad.out), L.courseRun)

for index, pad in CourseRules.PADS do
	table.insert(padTimes, total)
	local nextPad = CourseRules.PADS[index + 1]
	local last = nextPad == nil
	local to = if last then HAY else Vector2.new(0, nextPad.out)
	add(2 * pad.up / GRAVITY, to, if last then HAY_TOP else 0, {
		hop = pad.up * pad.up / (2 * GRAVITY),
		flailing = true,
		roll0 = 0,
		roll1 = if last then 2 * math.pi else 0,
	})
end
table.insert(events, { t = total, sound = "GoblinLand", at = HAY })

-- Flops in the hay, climbs off and walks back.
local fall = 0.3
add(fall, HAY, HAY_TOP, { roll0 = 0, roll1 = 0.5 * math.pi, lie0 = 0, lie1 = 1, face = outward, knock = outward })
add(HAY_DAZED, HAY, HAY_TOP, { roll0 = 0.5 * math.pi, lie0 = 1, face = outward, knock = outward })
add(RISE, HAY, HAY_TOP, { roll0 = 0.5 * math.pi, roll1 = 0, lie0 = 1, lie1 = 0, face = outward, knock = outward })
add(HOP_OFF, HAY_OFF, 0, { hop = 1.5 })
go(BACK, L.courseWalk)
go(START, L.courseWalk)
facing = outward

-- The loop: a whole number of swings for every goblin's share, so each meets the log the same way.
local count = math.max(1, L.courseGoblins)
local share = swing * math.ceil(total / (count * swing))
local cycle = share * count
stand(cycle)

function CourseRules.count(): number
	return count
end

-- Seconds into its routine goblin `index` (from 1) is at server time `now`.
function CourseRules.timeOf(index: number, now: number): number
	return (now + (index - 1) * share) % cycle
end

CourseRules.CYCLE = cycle
CourseRules.SHARE = share
CourseRules.EVENTS = table.freeze(events)
CourseRules.PAD_TIMES = table.freeze(padTimes)

-- True when time `t` (on a clock wrapping at `period`) passed in (`before`, `now`].
function CourseRules.crossed(before: number, now: number, t: number, period: number): boolean
	local at = t % period
	if now >= before then
		return at > before and at <= now
	end
	return at > before or at <= now
end

-- The goblin `t` seconds into its routine.
function CourseRules.pose(t: number): Pose
	local chosen = segments[#segments]
	for _, segment in segments do
		if t < segment.start + segment.time then
			chosen = segment
			break
		end
	end
	local u = if chosen.time > 0 then math.clamp((t - chosen.start) / chosen.time, 0, 1) else 1
	return {
		at = chosen.from:Lerp(chosen.to, u),
		height = chosen.h0 + (chosen.h1 - chosen.h0) * u + chosen.hop * 4 * u * (1 - u),
		roll = chosen.roll0 + (chosen.roll1 - chosen.roll0) * u,
		lie = chosen.lie0 + (chosen.lie1 - chosen.lie0) * u,
		facing = chosen.facing,
		knock = chosen.knock,
		walking = chosen.walking,
		flailing = chosen.flailing,
	}
end

return table.freeze(CourseRules)

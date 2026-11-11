--!strict
-- The goblins playing at the bounce corner (0.5.33.0; LobbyLife builds them, LobbyCourseGoblin poses them), pure
-- logic. Each runs one looped routine by server time, so every client sees the same: runs at the Swinging Log and
-- is knocked back by it, gets up, runs under it at the top of its swing, bounces up the three Spring Pads into the
-- hay, climbs off and walks back round the side. The log swings by server time too (LobbyLog), so the loop is a
-- whole number of swings and the goblins take turns a whole number of swings apart.
-- Waiting for its turn it wanders round the start spot (`wander`: short strolls, pauses, looking about), back on the
-- spot when its turn comes. A punted goblin (LobbyGoblinRules) walks back to its start spot and wanders there until
-- its routine next has it on the spot (`resumeAt`), so it never meets the log out of turn.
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
	-- Standing at the start spot waiting its turn: posed by `wander` instead.
	wait: boolean?,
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

-- The routine's stretches standing still at the start spot, as { from, to } routine times; `wander` poses them.
local waits: { { number } } = {}
for _, segment in segments do
	if
		segment.from == START
		and segment.to == START
		and segment.h0 == 0
		and segment.h1 == 0
		and segment.hop == 0
		and segment.lie0 == 0
		and segment.lie1 == 0
		and segment.time > 0
	then
		segment.wait = true
		table.insert(waits, { segment.start, segment.start + segment.time })
	end
end
assert(#waits > 0, "CourseRules: the routine never stands at its start")

-- The earliest server time from `after` when goblin `index`'s routine has it on the start spot: the end of the
-- wait it's in, else the start of the next.
function CourseRules.resumeAt(index: number, after: number): number
	local t = CourseRules.timeOf(index, after)
	for _, wait in waits do
		if t >= wait[1] and t < wait[2] then
			return after + wait[2] - t
		elseif wait[1] >= t then
			return after + wait[1] - t
		end
	end
	return after + cycle - t + waits[1][1]
end

-- Wandering (`wander`): the area round the start spot (side, out), its pace, and the pauses between strolls.
local WANDER_MIN = Vector2.new(-5, 11)
local WANDER_MAX = Vector2.new(5, 18)
local WANDER_SPEED = 2.5
local PAUSE_MIN, PAUSE_MAX = 0.6, 2.2
local LOOK = math.rad(70) -- how far it may look aside while pausing

type Stroll = { start: number, time: number, from: Vector2, to: Vector2, facing: Vector2, walking: boolean }
local wanderCache: { [string]: { Stroll } } = {}
local cached = 0

-- The strolls of a wander `length` seconds long from `seed`: from `from` and back to the start spot at the end.
local function strolls(length: number, seed: number, from: Vector2): { Stroll }
	local key = `{length}:{seed}:{from.X}:{from.Y}`
	local found = wanderCache[key]
	if found then
		return found
	end
	local rng = Random.new(seed)
	local list: { Stroll } = {}
	local at, time, look = from, 0, Vector2.new(0, 1)
	local function stroll(duration: number, to: Vector2, walking: boolean, way: Vector2)
		table.insert(list, { start = time, time = duration, from = at, to = to, facing = way, walking = walking })
		time += duration
		at = to
	end
	while true do
		local pause = rng:NextNumber(PAUSE_MIN, PAUSE_MAX)
		local target =
			Vector2.new(rng:NextNumber(WANDER_MIN.X, WANDER_MAX.X), rng:NextNumber(WANDER_MIN.Y, WANDER_MAX.Y))
		local walk = (target - at).Magnitude / WANDER_SPEED
		local back = (START - target).Magnitude / WANDER_SPEED
		if time + pause + walk + back > length then
			break
		end
		-- Pauses, glancing aside, then strolls on.
		local turn = rng:NextNumber(-LOOK, LOOK)
		local glance = Vector2.new(
			look.X * math.cos(turn) - look.Y * math.sin(turn),
			look.X * math.sin(turn) + look.Y * math.cos(turn)
		)
		stroll(pause, at, false, glance)
		look = if (target - at).Magnitude > 0.05 then (target - at).Unit else look
		stroll(walk, target, true, look)
	end
	local back = (START - at).Magnitude / WANDER_SPEED
	if back > 0 and time + back <= length then
		stroll(math.max(0, length - time - back), at, false, look)
		stroll(back, START, true, if back > 0.02 then (START - at).Unit else look)
	end
	stroll(math.max(0, length - time), START, false, CourseRules.HOME_FACING)
	-- Kept small: a knock's wander is only ever seen once.
	cached += 1
	if cached > 64 then
		table.clear(wanderCache)
		cached = 1
	end
	wanderCache[key] = list
	return list
end

-- A goblin `t` seconds into a wander `length` seconds long round the start spot, from `seed`: from `from` (the
-- start spot if nil) and on the spot at the end. Server and clients get the same from the same numbers.
function CourseRules.wander(t: number, length: number, seed: number, from: Vector2?): Pose
	local list = strolls(length, seed, from or START)
	local chosen = list[#list]
	for _, stroll in list do
		if t < stroll.start + stroll.time then
			chosen = stroll
			break
		end
	end
	local u = if chosen.time > 0 then math.clamp((t - chosen.start) / chosen.time, 0, 1) else 1
	return {
		at = chosen.from:Lerp(chosen.to, u),
		height = 0,
		roll = 0,
		lie = 0,
		facing = chosen.facing,
		knock = chosen.facing,
		walking = chosen.walking,
		flailing = false,
	}
end

-- Where punted goblin `index` walks back to: beside the start spot, each its own side, so two never meet on it.
function CourseRules.homeOf(index: number): Vector2
	return START + Vector2.new(if index % 2 == 1 then -2.5 else 2.5, 0)
end

-- Punted goblin `index` wandering round the start spot at server time `now`, between walking back (`homeOf`) at
-- `backAt` (its knock plan's end) and rejoining its routine at `resumeAt`; `knockAt` seeds it.
function CourseRules.waiting(index: number, now: number, backAt: number, resumeAt: number, knockAt: number): Pose
	return CourseRules.wander(now - backAt, resumeAt - backAt, math.floor(knockAt * 10), CourseRules.homeOf(index))
end

-- The start spot (side, out) and the way it faces there.
CourseRules.HOME = START
CourseRules.HOME_FACING = Vector2.new(0, 1)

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
	if chosen.wait then
		-- Seeded by where it is in the loop, so each wait wanders its own way.
		return CourseRules.wander(t - chosen.start, chosen.time, math.floor(chosen.start * 10))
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

--!strict
-- The lobby hub's goblin sweepers (0.5.4.7; LobbyLife builds them, SweeperService bumps them, LobbySweeper poses
-- them). A sweeper walks back and forth along an arc round the hub's centre, turning round at each end. Its walk is
-- a clock `tau` (seconds of walking) the server keeps on the model as attributes, so every client places it the
-- same from server time; a bump stops the clock for a tumble (knocked away, head over heels, bouncing twice onto its
-- back, up again where it landed) and starts it again after, on its arc moved to the landing spot (`moved`). Players punt them (user 2026-11-08): a light kick, or
-- a hard one (`power` puntHard: further, higher, an extra flip) from a player whose last run was lost; a punt
-- mid-tumble knocks it on from where it is (no rewards).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local SweeperRules = {}

-- Attributes on a sweeper model: its arc (Radius studs, From and To in degrees, clockwise with 0 = -Z), the walk
-- clock (`tau` = WalkTau + server seconds past WalkFrom, if positive) and the last tumble (TumbleAt server time, 0 for
-- none, TumbleDir flat unit Vector3 it was knocked along, TumbleFrom and TumbleTo the floor points it flew from and
-- lands at, TumblePower its power).
SweeperRules.ATTR = table.freeze({
	Radius = "Radius",
	From = "From",
	To = "To",
	WalkFrom = "WalkFrom",
	WalkTau = "WalkTau",
	TumbleAt = "TumbleAt",
	TumbleDir = "TumbleDir",
	TumbleFrom = "TumbleFrom",
	TumbleTo = "TumbleTo",
	TumblePower = "TumblePower",
	-- The UserId of the player who punted it last.
	PuntBy = "PuntBy",
	-- A fling into a wall: its height there over the sweeper's middle (0: an ordinary tumble) and the floor point it
	-- walks back to.
	TumbleSlam = "TumbleSlam",
	TumbleHome = "TumbleHome",
})

export type Path = { radius: number, from: number, to: number }
-- A fling: the height it hits the wall at (over its standing middle), the floor point under that and the one it
-- walks back to.
export type Slam = { height: number, wall: Vector3, home: Vector3 }

local SLAM_SPIN = 4 * math.pi -- two flips in the air, ending upright against the wall
local SLAM_FLOP = 0.25 -- seconds falling away from the wall once down
local SLAM_ARC = 1.5 -- studs its flight bows up

local function polar(radius: number, degrees: number): Vector3
	local a = math.rad(degrees)
	return Vector3.new(radius * math.sin(a), 0, -radius * math.cos(a))
end

-- Clockwise along the circle at `degrees`.
local function tangent(degrees: number): Vector3
	local a = math.rad(degrees)
	return Vector3.new(math.cos(a), 0, math.sin(a))
end

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

-- Seconds to walk the arc one way.
function SweeperRules.legTime(path: Path): number
	return path.radius * math.rad(math.abs(path.to - path.from)) / Config.LOBBY_LIFE.sweepSpeed
end

-- At walk clock `tau`: the floor point under the sweeper, the way it faces (flat unit) and whether it's walking
-- (false while it turns round at an end).
function SweeperRules.walk(path: Path, tau: number): (Vector3, Vector3, boolean)
	local leg = SweeperRules.legTime(path)
	local pause = Config.LOBBY_LIFE.sweepTurn
	local m = tau % (2 * (leg + pause))
	local sign = if path.to >= path.from then 1 else -1
	local function at(share: number): number
		return path.from + (path.to - path.from) * share
	end
	if m < leg then
		local a = at(m / leg)
		return polar(path.radius, a), tangent(a) * sign, true
	elseif m < leg + pause then
		local turn = CFrame.Angles(0, math.pi * smooth((m - leg) / pause), 0)
		return polar(path.radius, path.to), turn:VectorToWorldSpace(tangent(path.to) * sign), false
	elseif m < 2 * leg + pause then
		local a = at(1 - (m - leg - pause) / leg)
		return polar(path.radius, a), -tangent(a) * sign, true
	end
	local turn = CFrame.Angles(0, math.pi * smooth((m - 2 * leg - pause) / pause), 0)
	return polar(path.radius, path.from), turn:VectorToWorldSpace(-tangent(path.from) * sign), false
end

-- Each flight's seconds at `power`: the first hop, then one per bounce (shorter, as each is lower).
local function flights(power: number): { number }
	local L = Config.LOBBY_LIFE
	local first = L.tumbleHop * math.sqrt(power)
	local times = { first }
	for _, share in L.bounces do
		table.insert(times, first * math.sqrt(share))
	end
	return times
end

-- Seconds in the air at `power`.
local function airTime(power: number): number
	local total = 0
	for _, time in flights(power) do
		total += time
	end
	return total
end

-- The fling these attributes describe, if any.
function SweeperRules.slamOf(height: number, wall: Vector3, home: Vector3): Slam?
	if height <= 0 then
		return nil
	end
	return { height = height, wall = wall, home = home }
end

-- Seconds a fling takes to walk back from the wall.
local function walkBack(slam: Slam): number
	return (slam.home - slam.wall).Magnitude / Config.LOBBY_LIFE.slamWalk
end

-- Seconds into a fling when it's up and walking back.
local function slamUp(): number
	local L = Config.LOBBY_LIFE
	return L.flingTime + L.slamStick + L.slamSlide + L.tumbleDown + L.tumbleRise
end

-- Seconds a tumble at `power` (or a fling) lasts, from the bump to walking again.
function SweeperRules.tumbleTime(power: number, slam: Slam?): number
	local L = Config.LOBBY_LIFE
	if slam then
		return slamUp() + walkBack(slam)
	end
	return airTime(power) + L.tumbleDown + L.tumbleRise
end

-- True when a fling `t` seconds in has it on its feet walking back.
function SweeperRules.walkingBack(t: number, slam: Slam?): boolean
	return slam ~= nil and t >= slamUp()
end

-- Seconds into a tumble at `power` when it hits the floor, one per flight.
function SweeperRules.landings(power: number, slam: Slam?): { number }
	local L = Config.LOBBY_LIFE
	if slam then
		local down = L.flingTime + L.slamStick + L.slamSlide
		return { L.flingTime, down, down + L.tumbleDown }
	end
	local at, times = 0, {}
	for _, time in flights(power) do
		at += time
		table.insert(times, at)
	end
	return times
end

-- The roll (radians, head first) it lands with at `power`: onto its back (2.5 pi), a flip more when hard.
local function landRoll(power: number): number
	return 2.5 * math.pi + (if power >= Config.LOBBY_LIFE.flipPower then 2 * math.pi else 0)
end

-- True while it's in the air `t` seconds into a tumble at `power`.
function SweeperRules.flying(t: number, power: number, slam: Slam?): boolean
	return t < (if slam then Config.LOBBY_LIFE.flingTime else airTime(power))
end

-- `t` seconds into a tumble at `power` from floor point `from` to `to`: the floor point under it, its height over
-- that, the roll (radians round the knock's side axis) and how far it lies down (0 standing, 1 flat).
function SweeperRules.tumble(
	from: Vector3,
	to: Vector3,
	t: number,
	power: number,
	slam: Slam?
): (Vector3, number, number, number)
	local L = Config.LOBBY_LIFE
	if slam then
		if t < L.flingTime then
			local u = t / L.flingTime
			return from:Lerp(to, u), slam.height * u + SLAM_ARC * 4 * u * (1 - u), SLAM_SPIN * (1 - (1 - u) ^ 2), 0
		end
		t -= L.flingTime
		if t < L.slamStick then
			return to, slam.height, SLAM_SPIN, 0
		end
		t -= L.slamStick
		if t < L.slamSlide then
			local u = t / L.slamSlide
			return to, slam.height * (1 - u * u), SLAM_SPIN, 0
		end
		t -= L.slamSlide
		if t < L.tumbleDown then
			local u = smooth(t / SLAM_FLOP)
			return to, 0, SLAM_SPIN - 0.5 * math.pi * u, u
		end
		t -= L.tumbleDown
		if t < L.tumbleRise then
			local u = smooth(t / L.tumbleRise)
			return to, 0, SLAM_SPIN - 0.5 * math.pi * (1 - u), 1 - u
		end
		t -= L.tumbleRise
		return to:Lerp(slam.home, math.clamp(t / math.max(walkBack(slam), 1e-3), 0, 1)), 0, SLAM_SPIN, 0
	end
	local air = airTime(power)
	local roll = landRoll(power)
	if t < air then
		local x = t / air
		-- Slowing a little with each bounce, spinning mostly in the first hop.
		local along = 1 - (1 - x) ^ 1.6
		local height, start = 0, 0
		for index, time in flights(power) do
			if t < start + time then
				local u = (t - start) / time
				local share = if index == 1 then 1 else L.bounces[index - 1]
				height = L.hop * power * share * 4 * u * (1 - u)
				break
			end
			start += time
		end
		return from:Lerp(to, along), height, roll * (1 - (1 - x) ^ 2), x
	end
	t -= air
	if t < L.tumbleDown then
		return to, 0, roll, 1
	end
	t -= L.tumbleDown
	local u = smooth(t / L.tumbleRise)
	return to, 0, roll - 0.5 * math.pi * u, 1 - u
end

-- `path` moved so the sweeper at walk clock `tau` stands on floor point `at`: the same arc, turned round the centre
-- and at `at`'s radius, and the clock on it that keeps it at the same point of its walk (a wider arc takes longer).
function SweeperRules.moved(path: Path, tau: number, at: Vector3): (Path, number)
	local function angle(point: Vector3): number
		return math.deg(math.atan2(point.X, -point.Z))
	end
	local here = SweeperRules.walk(path, tau)
	local turn = (angle(at) - angle(here) + 180) % 360 - 180
	local new = { radius = Vector3.new(at.X, 0, at.Z).Magnitude, from = path.from + turn, to = path.to + turn }
	local pause = Config.LOBBY_LIFE.sweepTurn
	local leg, newLeg = SweeperRules.legTime(path), SweeperRules.legTime(new)
	local m = tau % (2 * (leg + pause))
	local newM
	if m < leg then
		newM = m / leg * newLeg
	elseif m < leg + pause then
		newM = newLeg + (m - leg)
	elseif m < 2 * leg + pause then
		newM = newLeg + pause + (m - leg - pause) / leg * newLeg
	else
		newM = 2 * newLeg + pause + (m - 2 * leg - pause)
	end
	return new, newM
end

-- Where a knock along `dir` (flat unit) at `power` from floor point `from` lands: `knock` x power studs on, kept
-- within `maxAway` of `home` (its arc), so juggling can't carry it into the hub's counters.
function SweeperRules.landing(from: Vector3, dir: Vector3, power: number, home: Vector3): Vector3
	local L = Config.LOBBY_LIFE
	local away = from + dir * L.knock * power - home
	local reach = if power >= L.puntHard then L.hardAway else L.maxAway
	if away.Magnitude > reach then
		away = away.Unit * reach
	end
	return home + away
end

-- The walk clock at server time `now` from the model's attributes.
function SweeperRules.tau(walkFrom: number, walkTau: number, now: number): number
	return walkTau + math.max(0, now - walkFrom)
end

return SweeperRules

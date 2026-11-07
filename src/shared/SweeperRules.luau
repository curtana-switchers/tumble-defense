--!strict
-- The lobby hub's goblin sweepers (0.5.4.7; LobbyLife builds them, SweeperService bumps them, LobbySweeper poses
-- them). A sweeper walks back and forth along an arc round the hub's centre, turning round at each end. Its walk is
-- a clock `tau` (seconds of walking) the server keeps on the model as attributes, so every client places it the
-- same from server time; a bump stops the clock for a tumble (knocked away, head over heels, bouncing twice onto its
-- back, up again, back to its arc) and starts it again after. A harder bump (a faster player: `power`) knocks it
-- further and higher, with an extra flip; a bump mid-tumble knocks it on from where it is (user 2026-11-07: more
-- tumble and bouncing, no rewards).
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
})

export type Path = { radius: number, from: number, to: number }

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

-- A bump's power from the player's speed (studs/s).
function SweeperRules.power(speed: number): number
	local L = Config.LOBBY_LIFE
	return math.clamp(speed / L.powerSpeed, L.powerMin, L.powerMax)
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

-- Seconds a tumble at `power` lasts, from the bump to walking again.
function SweeperRules.tumbleTime(power: number): number
	local L = Config.LOBBY_LIFE
	return airTime(power) + L.tumbleDown + L.tumbleRise + L.tumbleBack
end

-- Seconds into a tumble at `power` when it hits the floor, one per flight.
function SweeperRules.landings(power: number): { number }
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

-- True while it walks back to its arc `t` seconds into a tumble at `power`.
function SweeperRules.walkingBack(t: number, power: number): boolean
	return t > SweeperRules.tumbleTime(power) - Config.LOBBY_LIFE.tumbleBack
end

-- True while it's in the air `t` seconds into a tumble at `power`.
function SweeperRules.flying(t: number, power: number): boolean
	return t < airTime(power)
end

-- `t` seconds into a tumble at `power` from floor point `from` to `to`, walking back to `home` (its arc) at the end:
-- the floor point under it, its height over that, the roll (radians round the knock's side axis) and how far it
-- lies down (0 standing, 1 flat).
function SweeperRules.tumble(
	from: Vector3,
	to: Vector3,
	home: Vector3,
	t: number,
	power: number
): (Vector3, number, number, number)
	local L = Config.LOBBY_LIFE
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
	if t < L.tumbleRise then
		local u = smooth(t / L.tumbleRise)
		return to, 0, roll - 0.5 * math.pi * u, 1 - u
	end
	t -= L.tumbleRise
	return to:Lerp(home, smooth(t / L.tumbleBack)), 0, roll - 0.5 * math.pi, 0
end

-- Where a knock along `dir` (flat unit) at `power` from floor point `from` lands: `knock` x power studs on, kept
-- within `maxAway` of `home` (its arc), so juggling can't carry it into the hub's counters.
function SweeperRules.landing(from: Vector3, dir: Vector3, power: number, home: Vector3): Vector3
	local L = Config.LOBBY_LIFE
	local away = from + dir * L.knock * power - home
	if away.Magnitude > L.maxAway then
		away = away.Unit * L.maxAway
	end
	return home + away
end

-- The walk clock at server time `now` from the model's attributes.
function SweeperRules.tau(walkFrom: number, walkTau: number, now: number): number
	return walkTau + math.max(0, now - walkFrom)
end

return SweeperRules

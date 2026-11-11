--!strict
-- The lobby hub's goblin sweepers (0.5.4.7; LobbyLife builds them, GoblinService kicks them, LobbySweeper poses
-- them). A sweeper walks back and forth along an arc round the hub's centre, turning round at each end. Its walk is
-- a clock `tau` (seconds of walking) the server keeps on the model as attributes, so every client places it the
-- same from server time. A punt (LobbyGoblinRules) knocks it like a match enemy; the clock stands still meanwhile
-- and starts again where the knock rejoins its arc, which moves to where it landed when that's clear (`moved`).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local EnemyRules = require(ReplicatedStorage.Shared.EnemyRules)
local Types = require(ReplicatedStorage.Shared.Types)

local SweeperRules = {}

-- Attributes on a sweeper model: its arc (Radius studs, From and To in degrees, clockwise with 0 = -Z) and the walk
-- clock (`tau` = WalkTau + server seconds past WalkFrom, if positive). A knock's are LobbyGoblinRules.ATTR.
SweeperRules.ATTR = table.freeze({
	Radius = "Radius",
	From = "From",
	To = "To",
	WalkFrom = "WalkFrom",
	WalkTau = "WalkTau",
})

export type Path = { radius: number, from: number, to: number }
-- Studs between an arc's points as a path (`path`).
local ARC_STEP = 2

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

-- `path` as a line of points (EnemyRules.newPath) from `from` to `to`, for knocks to walk back onto.
function SweeperRules.path(path: Path): Types.EnemyPath
	local steps = math.max(1, math.ceil(path.radius * math.rad(math.abs(path.to - path.from)) / ARC_STEP))
	local points = table.create(steps + 1)
	for i = 0, steps do
		points[i + 1] = polar(path.radius, path.from + (path.to - path.from) * i / steps)
	end
	return EnemyRules.newPath(points)
end

-- True when walk clock `tau` is on the way from `from` to `to` (or turning round at `to`).
function SweeperRules.forward(path: Path, tau: number): boolean
	local leg = SweeperRules.legTime(path)
	return tau % (2 * (leg + Config.LOBBY_LIFE.sweepTurn)) < leg + Config.LOBBY_LIFE.sweepTurn
end

-- The walk clock that stands at `distance` along `line` (`path`'s line), heading `forward` or back.
function SweeperRules.tauAt(path: Path, line: Types.EnemyPath, distance: number, forward: boolean): number
	local leg = SweeperRules.legTime(path)
	local share = if line.length > 0 then math.clamp(distance / line.length, 0, 1) else 0
	return if forward then share * leg else leg + Config.LOBBY_LIFE.sweepTurn + (1 - share) * leg
end

-- The walk clock at server time `now` from the model's attributes.
function SweeperRules.tau(walkFrom: number, walkTau: number, now: number): number
	return walkTau + math.max(0, now - walkFrom)
end

return SweeperRules

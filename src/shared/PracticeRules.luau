--!strict
-- The Practice Yard's lanes (mode "Practice", PracticeService; DESIGN: Practice Yard). Each player there owns one
-- trap lane and builds only inside it. MatchState carries ATTR.Practice (true there) and per lane `laneAttr(lane,
-- field)` with Box (CFrame: the lane's build box's middle), Size (Vector3: its size), Owner (UserId, nil = free),
-- Kind (the enemy kind walking it) and Pack (how many at once); ATTR.Planned is how many dummies every lane together
-- keeps out (RangeService.planned). A player's lane is their ATTR.Lane (nil = none: every lane taken). The lane menu
-- (PracticeMenu) asks RequestPracticeReset and RequestPracticeEnemies. Testable through MCP.
local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

local PracticeRules = {}

PracticeRules.ATTR = table.freeze({
	Practice = "Practice",
	Lane = "PracticeLane",
	Planned = "PracticePlanned",
})

-- How far past a lane's box a footprint's middle may lie (a wall or ceiling face's cells sit on its edge).
local EDGE = 0.5

function PracticeRules.laneAttr(lane: number, field: "Box" | "Size" | "Owner" | "Kind" | "Pack"): string
	return `PracticeLane{lane}{field}`
end

-- True when a lane going from `pack` to `newPack` dummies keeps the server's `planned` total within
-- Config.PRACTICE.maxEnemies.
function PracticeRules.fits(planned: number, pack: number, newPack: number): boolean
	return planned - pack + newPack <= Config.PRACTICE.maxEnemies
end

-- True when `kind` is on the lane menu.
function PracticeRules.isKind(kind: unknown): boolean
	return typeof(kind) == "string" and table.find(Config.PRACTICE.kinds, kind) ~= nil
end

-- True when `pack` is on the lane menu.
function PracticeRules.isPack(pack: unknown): boolean
	return typeof(pack) == "number" and table.find(Config.PRACTICE.packs, pack) ~= nil
end

-- True when `point` lies in `box` (EDGE studs of slack on every side).
function PracticeRules.inside(box: Types.Box, point: Vector3): boolean
	local offset = box.cframe:PointToObjectSpace(point)
	local half = box.size / 2 + Vector3.one * EDGE
	return math.abs(offset.X) <= half.X and math.abs(offset.Y) <= half.Y and math.abs(offset.Z) <= half.Z
end

-- Where `player` may build (their lane's box), or nil when building isn't limited (not the Practice Yard). With no
-- lane they get an empty box: nowhere.
function PracticeRules.area(state: Instance?, player: Player): Types.Box?
	if not state or state:GetAttribute(PracticeRules.ATTR.Practice) ~= true then
		return nil
	end
	local lane = player:GetAttribute(PracticeRules.ATTR.Lane)
	local cframe = if typeof(lane) == "number" then state:GetAttribute(PracticeRules.laneAttr(lane, "Box")) else nil
	local size = if typeof(lane) == "number" then state:GetAttribute(PracticeRules.laneAttr(lane, "Size")) else nil
	if typeof(cframe) ~= "CFrame" or typeof(size) ~= "Vector3" then
		return { cframe = CFrame.new(0, -1e6, 0), size = Vector3.zero }
	end
	return { cframe = cframe, size = size }
end

return PracticeRules

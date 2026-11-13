--!strict
-- The Practice Yard's lanes (mode "Practice", PracticeService; DESIGN: Practice Yard). Each player there owns one
-- trap lane and builds only inside it. MatchState carries ATTR.Practice (true there) and per lane `laneAttr(lane,
-- field)` with Box (CFrame: the lane's build box's middle), Size (Vector3: its size) and Owner (UserId, nil = free).
-- A player's lane is their ATTR.Lane (nil = none: every lane taken). Testable through MCP.
local Types = require(script.Parent.Types)

local PracticeRules = {}

PracticeRules.ATTR = table.freeze({
	Practice = "Practice",
	Lane = "PracticeLane",
})

-- How far past a lane's box a footprint's middle may lie (a wall or ceiling face's cells sit on its edge).
local EDGE = 0.5

function PracticeRules.laneAttr(lane: number, field: "Box" | "Size" | "Owner"): string
	return `PracticeLane{lane}{field}`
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

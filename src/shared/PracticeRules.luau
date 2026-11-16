--!strict
-- The Practice Yard's lanes (mode "Practice", PracticeService; DESIGN: Practice Yard). Each player there owns one
-- trap lane and builds only inside it. MatchState carries ATTR.Practice (true there) and per lane `laneAttr(lane,
-- field)` with Box (CFrame: the lane's build box's middle), Size (Vector3: its size), Owner (UserId, nil = free),
-- Kind (the enemy kind walking it, NONE = nothing), Pack (how many at once), Armor (an index into Config.PRACTICE.armor), Aura (nil =
-- none) and Elite (true or nil): its `Spec`; Private (true or nil: only its owner's weapon touches its enemies); ATTR.Planned is how many dummies every lane together
-- keeps out (RangeService.planned). A player's lane is their ATTR.Lane (nil = none: every lane taken). The lane menu
-- (PracticeMenu) asks RequestPracticeReset and RequestPracticeEnemies. Testable through MCP.
local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

local PracticeRules = {}

-- What walks a lane: an enemy kind (NONE: nothing; the rest stays for the next kind picked), how many at once, an
-- armor set (index into Config.PRACTICE.armor), an aura ("" = none) and whether they are Elite.
export type Spec = { kind: string, pack: number, armor: number, aura: string, elite: boolean }

-- The kind for no enemies (the lane menu's None tile, first; user 2026-11-15). Traps stay.
PracticeRules.NONE = ""

PracticeRules.ATTR = table.freeze({
	Practice = "Practice",
	Lane = "PracticeLane",
	Planned = "PracticePlanned",
	-- Player attributes (true while their elevator's teleport is under way; Elevator shuts its doors): into the
	-- Practice Yard (the lobby's PracticeDoor) and back out (PracticeService).
	Joining = "JoiningPractice",
	Leaving = "PracticeLeaving",
})

-- How far past a lane's box a footprint's middle may lie (a wall or ceiling face's cells sit on its edge).
local EDGE = 0.5

function PracticeRules.laneAttr(
	lane: number,
	field: "Box" | "Size" | "Owner" | "Kind" | "Pack" | "Armor" | "Aura" | "Elite" | "Private"
): string
	return `PracticeLane{lane}{field}`
end

-- True when a lane going from `pack` to `newPack` dummies keeps the server's `planned` total within
-- Config.PRACTICE.maxEnemies.
function PracticeRules.fits(planned: number, pack: number, newPack: number): boolean
	return planned - pack + newPack <= Config.PRACTICE.maxEnemies
end

-- True when `kind` is on the lane menu (None too).
function PracticeRules.isKind(kind: unknown): boolean
	return kind == PracticeRules.NONE or typeof(kind) == "string" and table.find(Config.PRACTICE.kinds, kind) ~= nil
end

-- How many dummies `spec` keeps out at once: its pack, none for None.
function PracticeRules.walking(spec: Spec): number
	return if spec.kind == PracticeRules.NONE then 0 else spec.pack
end

-- True when `pack` is on the lane menu.
function PracticeRules.isPack(pack: unknown): boolean
	return typeof(pack) == "number" and table.find(Config.PRACTICE.packs, pack) ~= nil
end

-- A lane's starting spec: the first kind, the default pack, plain.
function PracticeRules.default(): Spec
	return { kind = Config.PRACTICE.kinds[1], pack = Config.PRACTICE.pack, armor = 1, aura = "", elite = false }
end

-- Preset `index`'s spec (Config.PRACTICE.presets).
function PracticeRules.preset(index: number): Spec
	local p = Config.PRACTICE.presets[index]
	return { kind = p.kind, pack = p.pack, armor = p.armor, aura = p.aura, elite = p.elite }
end

-- True when `a` and `b` send the same.
function PracticeRules.same(a: Spec, b: Spec): boolean
	return a.kind == b.kind and a.pack == b.pack and a.armor == b.armor and a.aura == b.aura and a.elite == b.elite
end

-- True when `spec` is on the lane menu (its kind, pack, armor set and aura).
function PracticeRules.valid(spec: Spec): boolean
	return PracticeRules.isKind(spec.kind)
		and PracticeRules.isPack(spec.pack)
		and Config.PRACTICE.armor[spec.armor] ~= nil
		and table.find(Config.PRACTICE.auras, spec.aura) ~= nil
end

-- Lane `lane`'s spec as MatchState shows it (nil before it has one).
function PracticeRules.read(state: Instance, lane: number): Spec?
	local kind = state:GetAttribute(PracticeRules.laneAttr(lane, "Kind"))
	local pack = state:GetAttribute(PracticeRules.laneAttr(lane, "Pack"))
	local armor = state:GetAttribute(PracticeRules.laneAttr(lane, "Armor"))
	local aura = state:GetAttribute(PracticeRules.laneAttr(lane, "Aura"))
	if typeof(kind) ~= "string" or typeof(pack) ~= "number" then
		return nil
	end
	return {
		kind = kind,
		pack = pack,
		armor = if typeof(armor) == "number" then armor else 1,
		aura = if typeof(aura) == "string" then aura else "",
		elite = state:GetAttribute(PracticeRules.laneAttr(lane, "Elite")) == true,
	}
end

-- Writes lane `lane`'s spec onto MatchState.
function PracticeRules.write(state: Instance, lane: number, spec: Spec)
	state:SetAttribute(PracticeRules.laneAttr(lane, "Kind"), spec.kind)
	state:SetAttribute(PracticeRules.laneAttr(lane, "Pack"), spec.pack)
	state:SetAttribute(PracticeRules.laneAttr(lane, "Armor"), spec.armor)
	state:SetAttribute(PracticeRules.laneAttr(lane, "Aura"), if spec.aura ~= "" then spec.aura else nil)
	state:SetAttribute(PracticeRules.laneAttr(lane, "Elite"), if spec.elite then true else nil)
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

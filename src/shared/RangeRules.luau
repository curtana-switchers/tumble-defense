--!strict
-- The test range's lanes (mode "Range", RangeService): what a lane's dummy is, its label, and the lane
-- attributes on ReplicatedStorage.MatchState: RangeLanes (how many), and per lane `laneAttr(lane, field)` with
-- field At (Vector3: the lane's mouth), Dummy (its dummy's label, nil = empty), Ttk (seconds from the last
-- dummy's first hit to its death) and TtkAt (when that dummy died). Testable through MCP.
local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

local RangeRules = {}

-- What walks a lane on repeat.
export type Dummy = {
	kind: Types.EnemyKind,
	armor: { Types.ArmorId },
	aura: Types.AuraId?,
	elite: boolean,
}

RangeRules.ATTR = table.freeze({ Lanes = "RangeLanes" })
RangeRules.FIELDS = table.freeze({ "At", "Dummy", "Ttk", "TtkAt" })

function RangeRules.laneAttr(lane: number, field: string): string
	return `RangeLane{lane}{field}`
end

-- "Elite Orc · Shield, Helmet · Swift".
function RangeRules.label(dummy: Dummy): string
	local parts = { if dummy.elite then `Elite {dummy.kind}` else dummy.kind }
	if #dummy.armor > 0 then
		table.insert(parts, table.concat(dummy.armor, ", "))
	end
	local aura = dummy.aura and Config.AURAS[dummy.aura]
	if aura then
		table.insert(parts, aura.displayName)
	end
	return table.concat(parts, " · ")
end

return RangeRules

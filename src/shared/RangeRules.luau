--!strict
-- The test range's lanes (mode "Range", RangeService): what a lane's dummy is, its label, and the lane
-- attributes on ReplicatedStorage.MatchState: RangeLanes (how many), and per lane `laneAttr(lane, field)` with
-- field At (Vector3: the lane's mouth), Sign (Vector3: where its sign floats, nil = over the mouth), Dummy (its dummy's label, nil = empty), Ttk (seconds from the last
-- dummy's first hit to its death) and TtkAt (when that dummy died). Since the last reset (RequestRangeReset):
-- Kills, TtkAvg (their average time to kill), Damage (toughness taken off, no overkill), Dps (Damage over the
-- dummies' time from first hit to death, the walking one's so far), Stun/Knocked/Slow (seconds held in place,
-- flying or skidding, slowed by statuses), Knocks (how many) and Statuses ("Wet 5 · Burning 2": stacks added).
-- Each player's weapon readout is on the Player, `weaponAttr(weapon, field)` for every weapon they hit a dummy
-- with since their last reset: Damage, Hits and Dps (RangeRules.activeTime). The map's stations (SandboxMap) are
-- RangeSpots (how many) and per spot `spotAttr(spot, field)` with Station (its name), Icon (an Icons kind) and At
-- (CFrame: where Go to puts players, RequestSandboxGoTo). Testable through MCP.
local ArmorRules = require(script.Parent.ArmorRules)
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

RangeRules.ATTR = table.freeze({ Lanes = "RangeLanes", Spots = "RangeSpots" })
-- The map's station markers (SandboxMap).
RangeRules.SPOT_TAG = "TestSpot"
RangeRules.FIELDS = table.freeze({
	"At",
	"Sign",
	"Dummy",
	"Ttk",
	"TtkAt",
	"Kills",
	"TtkAvg",
	"Damage",
	"Dps",
	"Stun",
	"Knocked",
	"Slow",
	"Knocks",
	"Statuses",
})
RangeRules.WEAPON_FIELDS = table.freeze({ "Damage", "Hits", "Dps" })

function RangeRules.laneAttr(lane: number, field: string): string
	return `RangeLane{lane}{field}`
end

function RangeRules.spotAttr(spot: number, field: string): string
	return `RangeSpot{spot}{field}`
end

function RangeRules.weaponAttr(weapon: string, field: string): string
	return `Range{weapon}{field}`
end

-- A weapon's DPS clock after another hit `gap` seconds after the last: steady attacks count their gaps, but
-- after a pause longer than Config.RANGE_IDLE the clock only adds one attack's `interval` (the first hit starts
-- it at one `interval` too).
function RangeRules.activeTime(active: number, gap: number, interval: number): number
	return active + if gap <= Config.RANGE_IDLE then gap else interval
end

-- Damage per second, 0 before any time has passed.
function RangeRules.dps(damage: number, seconds: number): number
	return if seconds > 0 then damage / seconds else 0
end

-- "Wet 5 · Burning 2": each status and its stacks added, most first (ties by name); "" for none.
function RangeRules.statusText(counts: { [string]: number }): string
	local names = {}
	for name in counts do
		table.insert(names, name)
	end
	table.sort(names, function(a, b)
		return if counts[a] ~= counts[b] then counts[a] > counts[b] else a < b
	end)
	local parts = {}
	for _, name in names do
		table.insert(parts, `{name} {counts[name]}`)
	end
	return table.concat(parts, " · ")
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

-- What the Sandbox menu's Dummies tab (SandboxMenu: the sandbox's spawns, the range's lane dummies) may ask for:
-- the ordinary enemy kinds, the boss ids, the armor pieces and the auras ("" for none).
function RangeRules.spawnIds(): { kinds: { string }, bosses: { string }, armor: { string }, auras: { string } }
	local ids = { kinds = {}, bosses = {}, armor = {}, auras = { "" } }
	for kind, stats in Config.ENEMIES do
		if not stats.boss then
			table.insert(ids.kinds, kind)
		end
	end
	for id in Config.BOSSES do
		table.insert(ids.bosses, id)
	end
	for id in Config.ARMOR do
		table.insert(ids.armor, id)
	end
	for id in Config.AURAS do
		table.insert(ids.auras, id)
	end
	return ids
end

-- `armor` without duplicates, outermost first (ArmorRules.new).
function RangeRules.armorSet(armor: { Types.ArmorId }): { Types.ArmorId }
	local pieces: { Types.ArmorId } = {}
	for _, piece in ArmorRules.new(armor, 1) do
		table.insert(pieces, piece.id)
	end
	return pieces
end

return RangeRules

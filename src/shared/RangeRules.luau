--!strict
-- The test range's lanes (mode "Range", RangeService): what a lane's dummy is, its label, and the lane
-- attributes on ReplicatedStorage.MatchState: RangeLanes (how many), and per lane `laneAttr(lane, field)` with
-- field At (Vector3: the lane's mouth), Sign (Vector3: where its sign floats, nil = over the mouth), Dummy (its dummy's label, nil = empty), Ttk (seconds from the last
-- dummy's first hit to its death) and TtkAt (when that dummy died). Since the last reset (RequestRangeReset):
-- Kills, TtkAvg (their average time to kill), Damage (toughness taken off, no overkill), Dps (Damage over the
-- dummies' time from first hit to death, the walking one's so far), Stun/Knocked/Slow (seconds held in place,
-- flying or skidding, slowed by statuses), Knocks (how many), Statuses ("Wet 5 · Burning 2": stacks added) and, on a
-- lane whose dummies reach its end (the Core stand-in), Leaks and CoreDamage (what they would have done to the Core).
-- Each player's weapon readout is on the Player, `weaponAttr(weapon, field)` for every weapon they hit a dummy
-- with since their last reset: Damage, Hits and Dps (RangeRules.activeTime). The map's stations (SandboxMap) are
-- RangeSpots (how many) and per spot `spotAttr(spot, field)` with Station (its name), Icon (an Icons kind) and At
-- (CFrame: where Go to puts players, RequestSandboxGoTo). A player's picked form level is their ATTR.Level (nil =
-- their own levels; RequestRangeLevel). Kills here pay as on the stage in MatchState's ATTR.Pay (nil = stage 1;
-- RequestRangePay, MatchRules.killCoins), and each player's ATTR.Coins is the kill coins they got since their last
-- reset. Testable through MCP.
local ArmorRules = require(script.Parent.ArmorRules)
local Config = require(script.Parent.Config)
local PerkRules = require(script.Parent.PerkRules)
local Types = require(script.Parent.Types)

local RangeRules = {}

-- What walks a lane on repeat: `pack` of them at once (nil = the lane's own), each spawn changed by `dares` (a Dare
-- id once per stack: PerkRules.dareSpawn, and Horde's extras per pack, PerkRules.dareExtra).
export type Dummy = {
	kind: Types.EnemyKind,
	armor: { Types.ArmorId },
	aura: Types.AuraId?,
	elite: boolean,
	dares: { Types.PerkId },
	pack: number?,
	-- A boss phase `kind` standing in this size (the Practice Yard's boss dummy: only on a Still lane).
	boss: Types.BossSize?,
}

RangeRules.ATTR = table.freeze({
	Lanes = "RangeLanes",
	Spots = "RangeSpots",
	Level = "RangeLevel",
	Pay = "RangePay",
	Coins = "RangeCoins",
})
-- The pack sizes the Dummies tab offers, and the most dummies one lane may hold (a pack plus its Dares' extras, or a
-- spawn's Count).
RangeRules.PACKS = table.freeze({ 1, 3, 6, 10 })
RangeRules.MAX_COUNT = 16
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
	"Leaks",
	"CoreDamage",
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

-- The lane a defense at `point` stands on (Clear lane's traps): the one whose walk, from its mouth `from` to its
-- end `to` (a Still lane's is its mouth), passes nearest it seen from above. nil without lanes.
function RangeRules.laneOf(point: Vector3, lanes: { { from: Vector3, to: Vector3 } }): number?
	local best, bestDistance = nil, math.huge
	for index, lane in lanes do
		local a = Vector2.new(lane.from.X, lane.from.Z)
		local ab = Vector2.new(lane.to.X, lane.to.Z) - a
		local p = Vector2.new(point.X, point.Z)
		local length = ab:Dot(ab)
		local share = if length > 0 then math.clamp((p - a):Dot(ab) / length, 0, 1) else 0
		local distance = (a + ab * share - p).Magnitude
		if distance < bestDistance then
			best, bestDistance = index, distance
		end
	end
	return best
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

-- "Thick Hide ×2, Hasty": each Dare in `dares` once, with its stacks past one, in the order first held.
function RangeRules.dareText(dares: { Types.PerkId }): string
	local order: { Types.PerkId } = {}
	for _, perk in dares do
		if not table.find(order, perk) then
			table.insert(order, perk)
		end
	end
	local parts = {}
	for _, perk in order do
		local stacks = PerkRules.stacks(dares, perk)
		local name = Config.PERKS[perk].displayName
		table.insert(parts, if stacks > 1 then `{name} ×{stacks}` else name)
	end
	return table.concat(parts, ", ")
end

-- Boss phase `kind`'s boss's name in `size`: "Siege Troll", or its Mini's ("Young Siege Troll").
function RangeRules.bossName(kind: string, size: Types.BossSize): string
	local stats = (Config.ENEMIES :: any)[kind] :: Types.EnemyStats?
	local boss = stats and stats.boss and Config.BOSSES[stats.boss]
	if not boss then
		return kind
	end
	return if size == "Mini" then boss.mini.displayName else boss.displayName
end

-- "3× Elite Orc · Shield, Helmet · Swift · Thick Hide ×2" (`pack` = how many walk it at once).
function RangeRules.label(dummy: Dummy, pack: number): string
	if dummy.boss then
		return RangeRules.bossName(dummy.kind, dummy.boss)
	end
	local name = if dummy.elite then `Elite {dummy.kind}` else dummy.kind
	local parts = { if pack > 1 then `{pack}× {name}` else name }
	if #dummy.armor > 0 then
		table.insert(parts, table.concat(dummy.armor, ", "))
	end
	local aura = dummy.aura and Config.AURAS[dummy.aura]
	if aura then
		table.insert(parts, aura.displayName)
	end
	if #dummy.dares > 0 then
		table.insert(parts, RangeRules.dareText(dummy.dares))
	end
	return table.concat(parts, " · ")
end

-- Every Dare id, by name (the Dummies tab's chips and RequestRangeDummy's check), but those that bring another
-- kind (Sky Raid, Hexed): a lane's dummies are all one kind.
function RangeRules.dareIds(): { Types.PerkId }
	local ids = {}
	for _, perk in PerkRules.IDS do
		local stats = Config.PERKS[perk]
		if stats.kind == "Dare" and stats.brings == nil then
			table.insert(ids, perk)
		end
	end
	return ids
end

-- `dares` cut to Config.DARE_STACKS of each.
function RangeRules.dareSet(dares: { Types.PerkId }): { Types.PerkId }
	local set: { Types.PerkId } = {}
	for _, perk in dares do
		if PerkRules.stacks(set, perk) < Config.DARE_STACKS then
			table.insert(set, perk)
		end
	end
	return set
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

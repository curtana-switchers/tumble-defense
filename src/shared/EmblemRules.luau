--!strict
-- Map progress and emblems (DESIGN: Maps and progression; Config.EMBLEMS). Pure logic, testable through MCP. A
-- player's progress holds, per campaign map, the highest stage they cleared (`cleared`) and the highest they
-- cleared solo (`solo`), each a Config.STAGES stage (0 for none; old Easy/Normal/Hard clears are stages 1-3). That
-- is their emblem: `cleared` is its level (`tier`, one per stage), `solo` its crown's. A level is drawn as a shield
-- in its `metal` (bronze for stages 1-3, silver 4-6, gold 7-9) with `swords` pieces (1 the shield alone, 2 an
-- upright sword behind it, 3 two crossed swords), and the last stage adds a laurel wreath and a gem (`laurel`). The
-- first campaign map is open; a stage 1 clear opens the next map, and a map opens on stage 1, each clear opening the
-- next stage. Test maps are always open with every stage and earn nothing, but for the tutorial's (TUTORIAL): winning
-- the tutorial earns its stage 1 emblem and crown once. The server (Common.MapProgress) saves it
-- in the profile's `maps` and mirrors it to the player attribute ATTR (`encode`).
local Config = require(script.Parent.Config)
local MapRules = require(script.Parent.MapRules)

export type Entry = { cleared: number, solo: number }
export type Progress = { [string]: Entry }
-- A newly earned emblem piece: its level or its crown's, `level` being the stage it stands for (EmblemRules.tier).
export type Piece = { kind: "Tier" | "Crown", level: number }

local EmblemRules = {}

EmblemRules.ATTR = "MapProgress"
-- The tutorial's map (Tinker's Keep, a test map otherwise: user 2026-11-14) and the one stage its win stands for:
-- progress may hold its entry (the tutorial's emblem, earned once by winning it), outside the campaign's unlock order
-- and totals.
EmblemRules.TUTORIAL = Config.TUTORIAL_MATCH.map
EmblemRules.TUTORIAL_STAGE = 1
-- The metals (EmblemRules.metal) for icons and words, stages per metal, and the last stage's name.
EmblemRules.METALS = table.freeze({ "Bronze", "Silver", "Gold" })
EmblemRules.PER_METAL = 3
EmblemRules.LAUREL = "Laurel"

local function campaignIndex(map: string): number?
	for index, info in MapRules.campaign() do
		if info.id == map then
			return index
		end
	end
	return nil
end

-- The emblem level (or crown level) a clear of stage `stage` shows: 0 for none, else the stage.
function EmblemRules.tier(stage: number): number
	return math.clamp(stage, 0, #Config.STAGES)
end

-- The METALS index level `level` is drawn in (0 for none): 1-3 bronze, 4-6 silver, 7 and up gold.
function EmblemRules.metal(level: number): number
	if level <= 0 then
		return 0
	end
	return math.min((level - 1) // EmblemRules.PER_METAL + 1, #EmblemRules.METALS)
end

-- The pieces level `level` shows in its metal (0 for none): 1 the shield alone, 2 an upright sword behind it, 3 two
-- crossed swords; past the last metal's third it stays 3.
function EmblemRules.swords(level: number): number
	if level <= 0 then
		return 0
	elseif level > EmblemRules.PER_METAL * #EmblemRules.METALS then
		return EmblemRules.PER_METAL
	end
	return (level - 1) % EmblemRules.PER_METAL + 1
end

-- Whether level `level` adds the laurel wreath and gem: the last stage.
function EmblemRules.laurel(level: number): boolean
	return level >= #Config.STAGES
end

-- Level `level`'s name in words: its metal, or LAUREL on the last stage ("" for none).
function EmblemRules.name(level: number): string
	if EmblemRules.laurel(level) then
		return EmblemRules.LAUREL
	end
	return EmblemRules.METALS[EmblemRules.metal(level)] or ""
end

-- `map`'s entry in `progress` (zeros when it has none).
function EmblemRules.entry(progress: Progress, map: string): Entry
	return progress[map] or { cleared = 0, solo = 0 }
end

-- Whether `progress` holds the tutorial's emblem: its player won the tutorial (a skipper hasn't).
function EmblemRules.wonTutorial(progress: Progress): boolean
	return EmblemRules.entry(progress, EmblemRules.TUTORIAL).cleared >= EmblemRules.TUTORIAL_STAGE
end

-- Whether `progress` opens `map`: a test map, the first campaign map, one whose previous map was cleared on stage
-- Config.EMBLEMS.open or higher, or one already cleared (it stays open when a new map joins the order before it, as
-- Millbrook Farm did in 0.6.9.0).
function EmblemRules.isOpen(progress: Progress, map: string): boolean
	local info = MapRules.get(map)
	if not info then
		return false
	end
	if info.test then
		return true
	end
	local index = campaignIndex(map) :: number
	if index == 1 or EmblemRules.entry(progress, map).cleared > 0 then
		return true
	end
	local previous = MapRules.campaign()[index - 1]
	return EmblemRules.entry(progress, previous.id).cleared >= Config.EMBLEMS.open
end

-- The campaign map whose clear opens `map` (nil for the first, a test map or an unknown one).
function EmblemRules.opener(map: string): string?
	local index = campaignIndex(map)
	return if index and index > 1 then MapRules.campaign()[index - 1].id else nil
end

-- The lobby's next map (LobbyGuide): the first open campaign map with no clear (nil when every open one has one),
-- and how many campaign maps are open.
function EmblemRules.nextMap(progress: Progress): (string?, number)
	local next: string? = nil
	local open = 0
	for _, info in MapRules.campaign() do
		if EmblemRules.isOpen(progress, info.id) then
			open += 1
			if not next and EmblemRules.entry(progress, info.id).cleared == 0 then
				next = info.id
			end
		end
	end
	return next, open
end

-- The highest stage `progress` lets a party on `map` pick: 0 when the map is closed, every one on a test map, else the
-- one after the highest cleared.
function EmblemRules.maxStage(progress: Progress, map: string): number
	if not EmblemRules.isOpen(progress, map) then
		return 0
	end
	local info = MapRules.get(map) :: any
	if info.test then
		return #Config.STAGES
	end
	return math.min(EmblemRules.entry(progress, map).cleared + 1, #Config.STAGES)
end

-- Whether `progress` opens Endless on `map` (ROADMAP M6, a placeholder until the Endless pad): a campaign map cleared
-- on the last stage.
function EmblemRules.endlessOpen(progress: Progress, map: string): boolean
	local info = MapRules.get(map)
	return info ~= nil and not info.test and EmblemRules.entry(progress, map).cleared >= #Config.STAGES
end

-- The highest stage `map` can hold in progress: every stage on a campaign map, TUTORIAL_STAGE on the tutorial's,
-- 0 on any other.
local function topStage(map: string): number
	if campaignIndex(map) then
		return #Config.STAGES
	end
	return if map == EmblemRules.TUTORIAL then EmblemRules.TUTORIAL_STAGE else 0
end

-- Records a clear of `map` on stage `stage`, `solo` when one player played it, into `progress`. Returns the new
-- pieces (nothing for a test map or an unknown one, but the tutorial's on its stage): one per stage newly cleared,
-- and one per stage newly cleared solo.
function EmblemRules.earn(progress: Progress, map: string, stage: number, solo: boolean): { Piece }
	local pieces: { Piece } = {}
	if stage < 1 or stage > topStage(map) or stage ~= math.floor(stage) then
		return pieces
	end
	local entry = table.clone(EmblemRules.entry(progress, map))
	for tier = EmblemRules.tier(entry.cleared) + 1, EmblemRules.tier(stage) do
		table.insert(pieces, { kind = "Tier", level = tier })
	end
	entry.cleared = math.max(entry.cleared, stage)
	if solo then
		for crown = EmblemRules.tier(entry.solo) + 1, EmblemRules.tier(stage) do
			table.insert(pieces, { kind = "Crown", level = crown })
		end
		entry.solo = math.max(entry.solo, stage)
	end
	progress[map] = entry
	return pieces
end

-- The one-off Cogs `pieces` pay (Config.EMBLEMS, by the stage each stands for).
function EmblemRules.bonus(pieces: { Piece }): number
	local total = 0
	for _, piece in pieces do
		local amounts = if piece.kind == "Tier" then Config.EMBLEMS.bonus else Config.EMBLEMS.crown
		total += amounts[piece.level] or 0
	end
	return total
end

-- Totals over the campaign maps in `progress` (EmblemRules.clean first): the highest stage cleared, the highest
-- cleared solo, and every map's cleared stages added up. Achievements read them (AchievementRules).
function EmblemRules.totals(progress: unknown): (number, number, number)
	local top, solo, stages = 0, 0, 0
	for map, entry in EmblemRules.clean(progress) do
		if map == EmblemRules.TUTORIAL then
			continue
		end
		top = math.max(top, entry.cleared)
		solo = math.max(solo, entry.solo)
		stages += entry.cleared
	end
	return top, solo, stages
end

-- The stages `progress` leaves to clear over the campaign maps (an unopened map's count). Goals that ask for new
-- stages are only dealt while that many are left (DailyRules.canDo).
function EmblemRules.stagesLeft(progress: Progress): number
	local left = 0
	for _, info in MapRules.campaign() do
		left += math.max(0, #Config.STAGES - EmblemRules.entry(progress, info.id).cleared)
	end
	return left
end

-- `progress` cleaned of anything malformed: known campaign maps (and the tutorial's) only, levels whole and in range,
-- solo never past cleared.
function EmblemRules.clean(progress: unknown): Progress
	local result: Progress = {}
	if type(progress) ~= "table" then
		return result
	end
	for map, entry in progress :: { [any]: any } do
		local top = if type(map) == "string" then topStage(map) else 0
		if top > 0 and type(entry) == "table" then
			local cleared = if type(entry.cleared) == "number" then math.clamp(math.floor(entry.cleared), 0, top) else 0
			local solo = if type(entry.solo) == "number" then math.clamp(math.floor(entry.solo), 0, cleared) else 0
			if cleared > 0 then
				result[map] = { cleared = cleared, solo = solo }
			end
		end
	end
	return result
end

-- The ATTR value: "map:cleared:solo" per map, joined by ";".
function EmblemRules.encode(progress: Progress): string
	local parts = {}
	for map, entry in progress do
		table.insert(parts, `{map}:{entry.cleared}:{entry.solo}`)
	end
	table.sort(parts)
	return table.concat(parts, ";")
end

function EmblemRules.decode(text: unknown): Progress
	local raw: { [string]: any } = {}
	if type(text) ~= "string" then
		return raw
	end
	for _, part in text:split(";") do
		local fields = part:split(":")
		if #fields == 3 then
			raw[fields[1]] = { cleared = tonumber(fields[2]), solo = tonumber(fields[3]) }
		end
	end
	return EmblemRules.clean(raw)
end

-- A short line for `pieces` ("Stage 5 emblem + crown", "Stage 5 emblem · stage 3 crown"), for the end screen.
function EmblemRules.describe(pieces: { Piece }): string
	local tier, crown = 0, 0
	for _, piece in pieces do
		if piece.kind == "Tier" then
			tier = math.max(tier, piece.level)
		else
			crown = math.max(crown, piece.level)
		end
	end
	if tier > 0 and crown == tier then
		return `Stage {tier} emblem + crown`
	elseif tier > 0 and crown > 0 then
		return `Stage {tier} emblem · stage {crown} crown`
	elseif tier > 0 then
		return `Stage {tier} emblem`
	elseif crown > 0 then
		return `Stage {crown} solo crown`
	end
	return ""
end

return EmblemRules

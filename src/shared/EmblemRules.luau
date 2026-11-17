--!strict
-- Map progress and emblems (DESIGN: Maps and progression; Config.EMBLEMS). Pure logic, testable through MCP. A
-- player's progress holds, per campaign map, the highest stage they cleared (`cleared`) and the highest they
-- cleared solo (`solo`), each a Config.STAGES stage (0 for none; old Easy/Normal/Hard clears are stages 1-3). That
-- is their emblem: `cleared` is its level (`tier`, one per stage), `solo` its crown's. A level is drawn as a shield
-- in its `metal` (bronze for stages 1-3, silver 4-6, gold 7-9) with `swords` pieces (1 the shield alone, 2 an
-- upright sword behind it, 3 two crossed swords), and the last stage adds a laurel wreath and a gem (`laurel`). The
-- tutorial's map is free (since 0.9.48.0, was the first easy map) and the others are bought with Cogs (`mapPrice`, user 2026-11-14) in any order: a player's
-- bought maps (`owned`) are a list apart from their progress. An owned map opens on stage 1, each clear opening the
-- next stage. Test maps are always open with every stage and earn nothing. Winning the tutorial earns its map's
-- (TUTORIAL, Tinker's Keep, an easy map since 0.9.42.0) stage 1 emblem and crown once, owned or not. The server (Common.MapProgress) saves progress in the
-- profile's `maps` and bought maps in `ownedMaps`, mirrored to the player attributes ATTR (`encode`) and OWNED_ATTR
-- (`encodeOwned`).
local CogPrices = require(script.Parent.CogPrices)
local Config = require(script.Parent.Config)
local MapRules = require(script.Parent.MapRules)

export type Entry = { cleared: number, solo: number }
export type Progress = { [string]: Entry }
-- A newly earned emblem piece: its level or its crown's, `level` being the stage it stands for (EmblemRules.tier).
export type Piece = { kind: "Tier" | "Crown", level: number }

local EmblemRules = {}

EmblemRules.ATTR = "MapProgress"
EmblemRules.OWNED_ATTR = "MapsOwned"
-- The tutorial's map (Tinker's Keep: user 2026-11-14) and the one stage its win stands for: its stage 1 emblem,
-- earned once by winning the tutorial (a campaign map's emblem like any since 0.9.42.0, in the totals too).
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

-- The free campaign map, every new player's only open one (user 2026-11-16): the tutorial's (TUTORIAL), else the
-- first easy one (Config.SURVIVAL_MAPS order), or nil when there is none.
function EmblemRules.free(): string?
	if campaignIndex(EmblemRules.TUTORIAL) then
		return EmblemRules.TUTORIAL
	end
	for _, info in MapRules.campaign() do
		if info.group == "Easy" then
			return info.id
		end
	end
	return nil
end

-- Whether a player owning the bought maps `owned` has `map` open: a test map, the free map, or one they bought.
-- A clear doesn't open a map (a party member clears the leader's map without owning it).
function EmblemRules.isOpen(owned: { string }, map: string): boolean
	local info = MapRules.get(map)
	if not info then
		return false
	end
	return info.test or map == EmblemRules.free() or table.find(owned, map) ~= nil
end

-- Whether `owned` holds a bought map of `map`'s group (the free map doesn't count): the group's first-buy discount is
-- used up.
local function boughtInGroup(owned: { string }, map: string): boolean
	local info = MapRules.get(map)
	for _, id in owned do
		local other = MapRules.get(id)
		if other and info and other.group == info.group and id ~= EmblemRules.free() then
			return true
		end
	end
	return false
end

-- What buying campaign map `map` costs a player owning `owned` (CogPrices.map, its group's; CogPrices.firstBuy of
-- it for their first map bought in that group), and whether that discount applies. 0 for a map they can't buy
-- (open, a test map, unknown).
function EmblemRules.mapPrice(owned: { string }, map: string): (number, boolean)
	local info = MapRules.get(map)
	if not info or info.test or EmblemRules.isOpen(owned, map) then
		return 0, false
	end
	local price = CogPrices.map(info.group)
	if boughtInGroup(owned, map) then
		return price, false
	end
	return CogPrices.rounded(price * CogPrices.firstBuy()), true
end

-- `owned` cleaned: campaign maps that can be bought (not the free one), each once, sorted.
function EmblemRules.cleanOwned(owned: unknown): { string }
	local result: { string } = {}
	if type(owned) ~= "table" then
		return result
	end
	for _, id in owned :: { any } do
		local info = MapRules.get(id)
		if info and not info.test and id ~= EmblemRules.free() and not table.find(result, id) then
			table.insert(result, id)
		end
	end
	table.sort(result)
	return result
end

-- The OWNED_ATTR value: the bought map ids, sorted, joined by ",".
function EmblemRules.encodeOwned(owned: { string }): string
	return table.concat(EmblemRules.cleanOwned(owned), ",")
end

function EmblemRules.decodeOwned(text: unknown): { string }
	return EmblemRules.cleanOwned(if type(text) == "string" then text:split(",") else nil)
end

-- The lobby's next map (LobbyGuide): the first open campaign map with no clear (the tutorial's map counts the
-- tutorial win's stage as none, so a new player is sent there for stage 2), nil when every open one has one; and how
-- many campaign maps are open.
function EmblemRules.nextMap(progress: Progress, owned: { string }): (string?, number)
	local next: string? = nil
	local open = 0
	for _, info in MapRules.campaign() do
		if EmblemRules.isOpen(owned, info.id) then
			open += 1
			local none = if info.id == EmblemRules.TUTORIAL then EmblemRules.TUTORIAL_STAGE else 0
			if not next and EmblemRules.entry(progress, info.id).cleared <= none then
				next = info.id
			end
		end
	end
	return next, open
end

-- The highest stage `progress` and `owned` let a party on `map` pick: 0 when the map is closed, every one on a test
-- map, else the one after the highest cleared.
function EmblemRules.maxStage(progress: Progress, owned: { string }, map: string): number
	if not EmblemRules.isOpen(owned, map) then
		return 0
	end
	local info = MapRules.get(map) :: any
	if info.test then
		return #Config.STAGES
	end
	return math.min(EmblemRules.entry(progress, map).cleared + 1, #Config.STAGES)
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
	for _, entry in EmblemRules.clean(progress) do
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

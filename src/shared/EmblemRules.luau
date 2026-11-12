--!strict
-- Map progress and emblems (DESIGN: Maps and progression; Config.EMBLEMS). Pure logic, testable through MCP. A
-- player's progress holds, per campaign map, the highest stage they cleared (`cleared`) and the highest they
-- cleared solo (`solo`), each a Config.STAGES stage (0 for none; old Easy/Normal/Hard clears are stages 1-3). That
-- is their emblem: `cleared` gives its tier (`tier`: bronze shield, silver with a sword, gold with crossed swords),
-- `solo` its crown's colour. The first campaign map is open; a stage 1 clear opens the next map, and a map opens on
-- stage 1, each clear opening the next stage. Test maps are always open with every stage and earn nothing. The server (Common.MapProgress) saves it in the profile's `maps` and mirrors it to
-- the player attribute ATTR (`encode`).
local Config = require(script.Parent.Config)
local MapRules = require(script.Parent.MapRules)

export type Entry = { cleared: number, solo: number }
export type Progress = { [string]: Entry }
-- A newly earned emblem piece: its tier or its crown, at `level` (1 bronze, 2 silver, 3 gold; EmblemRules.tier).
export type Piece = { kind: "Tier" | "Crown", level: number }

local EmblemRules = {}

EmblemRules.ATTR = "MapProgress"
-- The metals by level, for icons and words.
EmblemRules.METALS = table.freeze({ "Bronze", "Silver", "Gold" })

local function campaignIndex(map: string): number?
	for index, info in MapRules.campaign() do
		if info.id == map then
			return index
		end
	end
	return nil
end

-- The emblem tier (or crown colour) a clear of stage `stage` shows: 0 for none, else its METALS level. Placeholder
-- until the emblem task spreads the tiers over 10 stages (ROADMAP M6): stage 1 bronze, 2 silver, 3 and up gold.
function EmblemRules.tier(stage: number): number
	return math.clamp(stage, 0, #EmblemRules.METALS)
end

-- `map`'s entry in `progress` (zeros when it has none).
function EmblemRules.entry(progress: Progress, map: string): Entry
	return progress[map] or { cleared = 0, solo = 0 }
end

-- Whether `progress` opens `map`: a test map, the first campaign map, or one whose previous map was cleared on
-- stage Config.EMBLEMS.open or higher.
function EmblemRules.isOpen(progress: Progress, map: string): boolean
	local info = MapRules.get(map)
	if not info then
		return false
	end
	if info.test then
		return true
	end
	local index = campaignIndex(map) :: number
	if index == 1 then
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

-- Records a clear of `map` on stage `stage`, `solo` when one player played it, into `progress`. Returns the new
-- pieces (nothing for a test map or an unknown one). Clearing a higher stage earns every tier up to its own.
function EmblemRules.earn(progress: Progress, map: string, stage: number, solo: boolean): { Piece }
	local pieces: { Piece } = {}
	if not campaignIndex(map) or stage < 1 or stage > #Config.STAGES or stage ~= math.floor(stage) then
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

-- The one-off Cogs `pieces` pay.
function EmblemRules.bonus(pieces: { Piece }): number
	local total = 0
	for _, piece in pieces do
		local amounts = if piece.kind == "Tier" then Config.EMBLEMS.bonus else Config.EMBLEMS.crown
		total += amounts[piece.level] or 0
	end
	return total
end

-- `progress` cleaned of anything malformed: known campaign maps only, levels whole and in range, solo never past
-- cleared.
function EmblemRules.clean(progress: unknown): Progress
	local result: Progress = {}
	if type(progress) ~= "table" then
		return result
	end
	local top = #Config.STAGES
	for map, entry in progress :: { [any]: any } do
		if type(map) == "string" and campaignIndex(map) and type(entry) == "table" then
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

-- A short line for `pieces` ("Silver emblem · Bronze crown"), for the end screen and toasts.
function EmblemRules.describe(pieces: { Piece }): string
	local tier, crown = 0, 0
	for _, piece in pieces do
		if piece.kind == "Tier" then
			tier = math.max(tier, piece.level)
		else
			crown = math.max(crown, piece.level)
		end
	end
	local words = {}
	if tier > 0 then
		table.insert(words, `{EmblemRules.METALS[tier]} emblem`)
	end
	if crown > 0 then
		table.insert(words, `{EmblemRules.METALS[crown]} crown`)
	end
	return table.concat(words, " · ")
end

return EmblemRules

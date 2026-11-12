--!strict
-- Global leaderboards (Config.LEADERBOARDS) and the saved stats they rank. Pure logic, testable through MCP. Each
-- board's `source` names a SOURCES function giving a player's number from their saved stats (`Saved`, the parts of
-- their profile the lobby's Stats menu shows too). The server (Common.Leaderboards) writes those numbers to one
-- OrderedDataStore per board and, in the lobby, mirrors each board's top entries in an attribute (by board id) on
-- ReplicatedStorage's FOLDER, which the lobby board (LeaderboardBoard) draws.
local AccountRules = require(script.Parent.AccountRules)
local Config = require(script.Parent.Config)
local HttpService = game:GetService("HttpService")
local StatsRules = require(script.Parent.StatsRules)

export type Board = { id: string, name: string, category: string, source: string }

-- A player's saved stats (Common.LifetimeStats): what RequestLifetimeStats sends and what boards rank.
export type Saved = {
	lifetime: StatsRules.PlayerRecord,
	best: StatsRules.Best,
	runs: number,
	-- Achievement run counters (AchievementRules.RUN_STATS), added up over every run, kept since before lifetime
	-- records were.
	counters: { [string]: number },
	accountXp: number,
	lastRun: StatsRules.Run,
}

-- One leaderboard row.
export type Entry = { userId: number, name: string, value: number }

-- A "Maps" board (Config.MAP_BOARDS): ranks a player's best run on one map and stage by `stat`.
export type MapBoard = { id: string, name: string, stat: string, lowest: boolean? }
-- A run's numbers for the map boards, by stat (Config.MAP_BOARDS `stat`); 0 or missing ones aren't ranked.
export type MapRun = { [string]: number }

local LeaderboardRules = {}

LeaderboardRules.FOLDER = "Leaderboards"

LeaderboardRules.SOURCES = table.freeze({
	bestScore = function(saved: Saved): number
		return saved.best.score
	end,
	wins = function(saved: Saved): number
		return saved.counters.wins or 0
	end,
	kills = function(saved: Saved): number
		return saved.counters.kills or 0
	end,
	accountLevel = function(saved: Saved): number
		return (AccountRules.level(saved.accountXp))
	end,
}) :: { [string]: (Saved) -> number }

local byId: { [string]: Board } = {}
for _, board in Config.LEADERBOARDS do
	assert(LeaderboardRules.SOURCES[board.source], `Leaderboard {board.id} reads unknown source {board.source}`)
	assert(table.find(Config.LEADERBOARD_CATEGORIES, board.category), `Leaderboard {board.id}: unknown category`)
	assert(not byId[board.id], `Leaderboard {board.id} is listed twice`)
	byId[board.id] = board
end

function LeaderboardRules.get(id: string): Board?
	return byId[id]
end

-- The boards in `category`, in Config order.
function LeaderboardRules.inCategory(category: string): { Board }
	local list = {}
	for _, board in Config.LEADERBOARDS do
		if board.category == category then
			table.insert(list, board)
		end
	end
	return list
end

-- Board `board`'s number for a player with `saved` stats: a whole number, at least 0 (OrderedDataStore only takes
-- integers).
function LeaderboardRules.value(board: Board, saved: Saved): number
	local value = LeaderboardRules.SOURCES[board.source](saved)
	if value ~= value or value == math.huge then
		return 0
	end
	return math.max(0, math.floor(value))
end

-- The "Maps" board with `id`, or nil.
function LeaderboardRules.mapBoard(id: unknown): MapBoard?
	for _, board in Config.MAP_BOARDS do
		if board.id == id then
			return board
		end
	end
	return nil
end

-- Stages 1-3 keep the stores of the difficulties they replaced (Config.STAGES).
local OLD_STAGE_NAMES = { "Easy", "Normal", "Hard" }

-- The key of map board `board` on `map` and `stage`: its attribute on FOLDER, and its store's name after
-- "Leaderboard_".
function LeaderboardRules.mapKey(map: string, stage: number, board: string): string
	return `Map_{map}_{OLD_STAGE_NAMES[stage] or `S{stage}`}_{board}`
end

-- Whether `value` beats `old` on `board` (higher wins, or lower for a `lowest` one; 0 or nil is no entry).
function LeaderboardRules.beats(board: MapBoard, value: number, old: number?): boolean
	if value <= 0 then
		return false
	end
	if not old or old <= 0 then
		return true
	end
	return if board.lowest then value < old else value > old
end

-- `value` on a "Maps" board's row: seconds as 12:05 for the time board, else as `format`.
function LeaderboardRules.formatMap(board: MapBoard, value: number): string
	if board.stat ~= "time" then
		return LeaderboardRules.format(value)
	end
	local seconds = math.floor(value)
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

-- `value` for a board row: 1,234,567.
function LeaderboardRules.format(value: number): string
	local text = tostring(math.floor(value))
	local result = text:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (result:gsub("^,", ""))
end

function LeaderboardRules.encode(entries: { Entry }): string
	local rows: { { any } } = {}
	for i, entry in entries do
		rows[i] = { entry.userId, entry.name, entry.value }
	end
	return HttpService:JSONEncode(rows)
end

-- A board attribute's entries; anything malformed is dropped.
function LeaderboardRules.decode(text: unknown): { Entry }
	if type(text) ~= "string" then
		return {}
	end
	local ok, rows = pcall(function()
		return HttpService:JSONDecode(text)
	end)
	if not ok or type(rows) ~= "table" then
		return {}
	end
	local entries = {}
	for _, row in rows :: { any } do
		if
			type(row) == "table"
			and type(row[1]) == "number"
			and type(row[2]) == "string"
			and type(row[3]) == "number"
		then
			table.insert(entries, { userId = row[1], name = row[2], value = row[3] })
		end
	end
	return entries
end

return LeaderboardRules

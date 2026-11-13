--!strict
-- Global leaderboards (LeaderboardRules, Config.LEADERBOARDS): one OrderedDataStore per board, keyed by UserId.
-- `submit` writes each of a player's board numbers that changed since this server last wrote it (LifetimeStats
-- calls it as a profile loads, after each run banks, and as the player leaves). In the lobby (`start(true)`) the
-- boards' top Config.LEADERBOARD.size entries, with display names, are read every Config.LEADERBOARD.refresh
-- seconds into an attribute per board id on ReplicatedStorage's LeaderboardRules.FOLDER (LeaderboardBoard draws
-- them). Studio never touches the live boards: they live in memory (this server's players only), or, with the
-- Workspace attribute StudioSaves on, in separate Studio stores.
-- The "Maps" boards (Config.MAP_BOARDS, one store per map, stage and board) keep each player's best run:
-- `submitRun` raises a player's entry where a run beats it (an UpdateAsync, so no profile copy is needed). The
-- lobby reads one only when a client shows it (RequestMapBoard), at most once per Config.LEADERBOARD.refresh, into
-- the folder attribute LeaderboardRules.mapKey. The Weekly Challenge boards (ChallengeRules.boardKey, a week's solo
-- and team scores) work the same way: `submitChallenge` raises, RequestChallengeBoard reads (`showChallenge`); so do
-- the all-time Endless boards (EndlessRules.boardKey, waves cleared solo and team): `submitEndless`, `showEndless`.
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserService = game:GetService("UserService")

local ChallengeRules = require(ReplicatedStorage.Shared.ChallengeRules)
local Config = require(ReplicatedStorage.Shared.Config)
local EndlessRules = require(ReplicatedStorage.Shared.EndlessRules)
local LeaderboardRules = require(ReplicatedStorage.Shared.LeaderboardRules)

-- The parts of OrderedDataStore used here, typed for strict mode.
type Store = {
	write: (userId: number, value: number) -> (),
	-- Writes `value` unless the entry there already beats or equals it (`board`'s rule).
	raise: (userId: number, value: number, board: LeaderboardRules.MapBoard) -> (),
	top: (count: number) -> { { userId: number, value: number } },
}

local Leaderboards = {}

-- Live store names start with this; a new prefix starts every board over (0.5.14.5's total reset, user 2026-11-07: the
-- older "Leaderboard_" to "Leaderboard4_" stores still hold the test boards).
local PREFIX = "Leaderboard5_"
-- Studio's own stores (Workspace StudioSaves). Short: a store name holds at most 50 characters, and a map board's
-- key (LeaderboardRules.mapKey) is already over 30.
local STUDIO_PREFIX = "LbStudio_"

local stores: { [string]: Store } = {}
-- What this server last wrote for each player, by UserId, then board id.
local written: { [number]: { [string]: number } } = {}
-- Display names by UserId.
local names: { [number]: string } = {}
local started = false
local memory = false
local studioSaves = false
-- The map boards' stores by key (LeaderboardRules.mapKey), made when first needed, and when each was last read
-- (os.clock()).
local mapStores: { [string]: Store } = {}
local mapRead: { [string]: number } = {}
local mapFolder: Folder? = nil
-- A Weekly Challenge board's ranking rule: the highest score.
local CHALLENGE_BOARD: LeaderboardRules.MapBoard = { id = "Challenge", name = "Weekly", stat = "score" }
-- An Endless board's: the most waves cleared.
local ENDLESS_BOARD: LeaderboardRules.MapBoard = { id = "Endless", name = "Endless", stat = "score" }

local function memoryStore(lowest: boolean?): Store
	local values: { [number]: number } = {}
	return {
		write = function(userId, value)
			values[userId] = value
		end,
		raise = function(userId, value, board)
			if LeaderboardRules.beats(board, value, values[userId]) then
				values[userId] = value
			end
		end,
		top = function(count)
			local list = {}
			for userId, value in values do
				table.insert(list, { userId = userId, value = value })
			end
			table.sort(list, function(a, b)
				if a.value ~= b.value then
					return if lowest then a.value < b.value else a.value > b.value
				end
				return a.userId < b.userId
			end)
			return { table.unpack(list, 1, math.min(count, #list)) }
		end,
	}
end

local function dataStore(name: string, lowest: boolean?): Store
	local store = DataStoreService:GetOrderedDataStore(name)
	return {
		write = function(userId, value)
			store:SetAsync(tostring(userId), value)
		end,
		raise = function(userId, value, board)
			-- Returning nil leaves the entry as it is.
			store:UpdateAsync(tostring(userId), function(old: number?): number
				return if LeaderboardRules.beats(board, value, old) then value else nil :: any
			end)
		end,
		top = function(count)
			local page = store:GetSortedAsync(lowest == true, count):GetCurrentPage()
			local list = {}
			for _, item in page do
				local userId = tonumber(item.key)
				if userId and type(item.value) == "number" then
					table.insert(list, { userId = userId, value = item.value })
				end
			end
			return list
		end,
	}
end

-- Writes `player`'s numbers on every board from their saved stats, where they changed. Doesn't yield.
function Leaderboards.submit(player: Player, saved: LeaderboardRules.Saved)
	if not started or player.UserId <= 0 then
		return
	end
	local userId = player.UserId
	names[userId] = player.DisplayName
	local done = written[userId] or {}
	written[userId] = done
	for _, board in Config.LEADERBOARDS do
		local value = LeaderboardRules.value(board, saved)
		if done[board.id] ~= value then
			done[board.id] = value
			task.spawn(function()
				local ok, problem = pcall(function()
					stores[board.id].write(userId, value)
				end)
				if not ok then
					done[board.id] = nil
					warn(`[Leaderboards] couldn't write {board.id}: {problem}`)
				end
			end)
		end
	end
end

local function storeFor(key: string, lowest: boolean?): Store
	local store = mapStores[key]
	if not store then
		store = if memory
			then memoryStore(lowest)
			else dataStore(if studioSaves then `{STUDIO_PREFIX}{key}` else `{PREFIX}{key}`, lowest)
		mapStores[key] = store
	end
	return store
end

-- Raises `player`'s entries on `map`'s `stage` boards to `run`'s numbers where they beat them. Doesn't yield.
function Leaderboards.submitRun(player: Player, map: string, stage: number, run: LeaderboardRules.MapRun)
	if not started or player.UserId <= 0 then
		return
	end
	names[player.UserId] = player.DisplayName
	for _, board in Config.MAP_BOARDS do
		local value = math.floor(run[board.stat] or 0)
		if value > 0 then
			local key = LeaderboardRules.mapKey(map, stage, board.id)
			task.spawn(function()
				-- Making the store can fail too (a bad name): a board never stops the run's banking.
				local ok, problem = pcall(function()
					storeFor(key, board.lowest).raise(player.UserId, value, board)
				end)
				if not ok then
					warn(`[Leaderboards] couldn't write {key}: {problem}`)
				end
			end)
		end
	end
end

-- Raises `player`'s entry on Weekly Challenge week `week`'s board (`team`: a party run) to `score` where it beats it
-- (ChallengeRules.boardKey). Doesn't yield.
function Leaderboards.submitChallenge(player: Player, week: number, team: boolean, score: number)
	local value = math.floor(score)
	if not started or player.UserId <= 0 or value <= 0 then
		return
	end
	names[player.UserId] = player.DisplayName
	local key = ChallengeRules.boardKey(week, team)
	task.spawn(function()
		local ok, problem = pcall(function()
			storeFor(key).raise(player.UserId, value, CHALLENGE_BOARD)
		end)
		if not ok then
			warn(`[Leaderboards] couldn't write {key}: {problem}`)
		end
	end)
end

-- Raises `player`'s entry on the Endless board (`team`: a party run) to `waves` where it beats it
-- (EndlessRules.boardKey). Doesn't yield.
function Leaderboards.submitEndless(player: Player, team: boolean, waves: number)
	local value = math.floor(waves)
	if not started or player.UserId <= 0 or value <= 0 then
		return
	end
	names[player.UserId] = player.DisplayName
	local key = EndlessRules.boardKey(team)
	task.spawn(function()
		local ok, problem = pcall(function()
			storeFor(key).raise(player.UserId, value, ENDLESS_BOARD)
		end)
		if not ok then
			warn(`[Leaderboards] couldn't write {key}: {problem}`)
		end
	end)
end

-- Display names for `userIds`, looked up once each.
local function nameAll(userIds: { number })
	local missing = {}
	for _, userId in userIds do
		if not names[userId] then
			table.insert(missing, userId)
		end
	end
	if #missing == 0 then
		return
	end
	local ok, infos = pcall(function()
		return UserService:GetUserInfosByUserIdsAsync(missing)
	end)
	if ok then
		for _, info in infos do
			names[info.Id] = info.DisplayName
		end
	end
end

-- Reads `store`'s top entries into `folder`'s attribute `key`.
local function readInto(folder: Folder, key: string, store: Store)
	local ok, top = pcall(store.top, Config.LEADERBOARD.size)
	if ok then
		local userIds = {}
		for i, item in top do
			userIds[i] = item.userId
		end
		nameAll(userIds)
		local entries = {}
		for i, item in top do
			entries[i] =
				{ userId = item.userId, name = names[item.userId] or `Player {item.userId}`, value = item.value }
		end
		folder:SetAttribute(key, LeaderboardRules.encode(entries))
	else
		warn(`[Leaderboards] couldn't read {key}: {top}`)
	end
end

local function refresh(folder: Folder)
	for _, board in Config.LEADERBOARDS do
		readInto(folder, board.id, stores[board.id])
	end
end

-- Reads the on-demand board `key` (`lowest` first) into the lobby's folder unless it was read lately.
local function showKey(key: string, lowest: boolean?)
	local folder = mapFolder
	if not folder then
		return
	end
	local wait = if memory then 5 else Config.LEADERBOARD.refresh
	local last = mapRead[key]
	if last and os.clock() - last < wait then
		return
	end
	-- Every board shares one read budget: a client flipping through the map boards never takes the reads the
	-- main boards' refresh needs (it asks again when it shows the board next).
	if not memory then
		local budget = DataStoreService:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.GetSortedAsync)
		if budget <= #Config.LEADERBOARDS then
			return
		end
	end
	local made, store = pcall(storeFor, key, lowest)
	if not made then
		warn(`[Leaderboards] couldn't open {key}: {store}`)
		return
	end
	mapRead[key] = os.clock()
	task.spawn(readInto, folder, key, store)
end

-- Lobby: a client shows map board `boardId` on `map` and `stage`; reads it unless it was read lately.
function Leaderboards.showMap(map: string, stage: number, boardId: string)
	local board = LeaderboardRules.mapBoard(boardId)
	if board then
		showKey(LeaderboardRules.mapKey(map, stage, board.id), board.lowest)
	end
end

-- Lobby: a client shows this week's Weekly Challenge board (`team` or solo); reads it unless it was read lately.
function Leaderboards.showChallenge(team: boolean)
	showKey(ChallengeRules.boardKey(ChallengeRules.week(os.time()), team))
end

-- Lobby: a client shows the Endless board (`team` or solo); reads it unless it was read lately.
function Leaderboards.showEndless(team: boolean)
	showKey(EndlessRules.boardKey(team))
end

-- Call once per place. `show`: the lobby, which reads and mirrors the boards.
function Leaderboards.start(show: boolean)
	assert(not started, "Leaderboards.start called twice")
	started = true
	studioSaves = RunService:IsStudio() and workspace:GetAttribute("StudioSaves") == true
	memory = RunService:IsStudio() and not studioSaves
	for _, board in Config.LEADERBOARDS do
		stores[board.id] = if memory
			then memoryStore()
			else dataStore(if studioSaves then `{STUDIO_PREFIX}{board.id}` else `{PREFIX}{board.id}`)
	end
	if not show then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = LeaderboardRules.FOLDER
	folder.Parent = ReplicatedStorage
	mapFolder = folder
	task.spawn(function()
		while true do
			refresh(folder)
			-- In memory a read costs nothing, so Studio tests see their numbers soon.
			task.wait(if memory then 5 else Config.LEADERBOARD.refresh)
		end
	end)
end

return Leaderboards

--!strict
-- Global leaderboards (LeaderboardRules, Config.LEADERBOARDS): one OrderedDataStore per board and section, keyed by
-- UserId. `submit` writes each of a player's board numbers that changed since this server last wrote it (LifetimeStats
-- calls it as a profile loads, after each run banks, and as the player leaves). In the lobby (`start(true)`) the
-- boards' top Config.LEADERBOARD.size entries, with display names, are read every Config.LEADERBOARD.refresh
-- seconds into an attribute per board key (LeaderboardRules.keys) on ReplicatedStorage's LeaderboardRules.FOLDER
-- (LeaderboardBoard draws them). Studio never touches the live boards: they live in memory (this server's players
-- only), or, with the Workspace attribute StudioSaves on, in separate Studio stores.
-- Sections (DESIGN: Board sections and friends): run boards are kept per section (a run's kind,
-- LeaderboardRules.sectionKey); the `allRuns` boards once for both.
-- The "Maps" boards (Config.MAP_BOARDS, one store per map, stage, board and section) keep each player's best run:
-- `submitRun` raises a player's entry where a run beats it (an UpdateAsync, so no profile copy is needed). The
-- lobby reads one only when a client shows it (RequestMapBoard), at most once per Config.LEADERBOARD.refresh, into
-- the folder attribute of its key. The Weekly Challenge boards (ChallengeRules.boardKey, a week's solo and team
-- scores, Competitive only) work the same way: `submitChallenge` raises, RequestChallengeBoard reads
-- (`showChallenge`); so do the all-time Endless boards (EndlessRules.boardKey, waves cleared solo and team):
-- `submitEndless`, `showEndless`.
-- Friends: every number written also goes into the player's bests key (one DataStore key per player, every board
-- key to its best, raised with UpdateAsync a moment after the writes; the Weekly's past weeks dropped). The lobby
-- reads a player's own key as they join and their friends' keys when they show the Friends view (`friendBests`:
-- Config.LEADERBOARD.friends of them, those in the server first, then online, then the rest; cached
-- Config.LEADERBOARD.friendCache seconds for the whole server; only while the read budget has room) and answers
-- RequestFriendBests with the board's rows for them and the player, and the ids of the friends it read.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserService = game:GetService("UserService")

local ChallengeRules = require(ReplicatedStorage.Shared.ChallengeRules)
local Config = require(ReplicatedStorage.Shared.Config)
local EndlessRules = require(ReplicatedStorage.Shared.EndlessRules)
local LeaderboardRules = require(ReplicatedStorage.Shared.LeaderboardRules)
local RemoteService = require(script.Parent.RemoteService)

-- The parts of OrderedDataStore used here, typed for strict mode.
type Store = {
	write: (userId: number, value: number) -> (),
	-- Writes `value` unless the entry there already beats or equals it (`board`'s rule).
	raise: (userId: number, value: number, board: LeaderboardRules.MapBoard) -> (),
	top: (count: number) -> { { userId: number, value: number } },
}
-- A player's bests: every board key they're on, to their number there.
type Bests = { [string]: number }
-- A number waiting to go into a bests key, and whether lower is better on its board.
type Change = { value: number, lowest: boolean }

local Leaderboards = {}

-- Live store names start with this; a new prefix starts every board over (0.8.11.0's sections, user 2026-11-14: the
-- older "Leaderboard_" to "Leaderboard5_" stores still hold the test boards, run boards of every kind mixed).
local PREFIX = "Lb6_"
-- Studio's own stores (Workspace StudioSaves). Short: a store name holds at most 50 characters, and a Casual map
-- board's key (LeaderboardRules.mapKey, sectionKey) is already near 40.
local STUDIO_PREFIX = "LbS6_"
-- Seconds a bests write waits, so a run's board numbers go in one UpdateAsync.
local FLUSH_DELAY = 1
-- Seconds at most the server's close waits for bests writes.
local CLOSE_WAIT = 20
-- The Weekly Challenge keys' start (ChallengeRules.boardKey): a bests key keeps only this week's.
local WEEKLY_KEY = "^Challenge_W(%d+)_"

local stores: { [string]: Store } = {}
local mainKeys = LeaderboardRules.keys()
-- What this server last wrote for each player, by UserId, then board key.
local written: { [number]: { [string]: number } } = {}
-- Display names by UserId.
local names: { [number]: string } = {}
local started = false
-- The lobby: it keeps players' bests for the Friends view.
local showing = false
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

-- The bests keys: their store (or, in memory, the keys themselves), what waits to go in by UserId, and the ones the
-- lobby read (`at`: os.clock(); the players in the server are always fresh).
local bestsStore: DataStore? = nil
local memoryBests: { [number]: Bests } = {}
local pending: { [number]: { [string]: Change } } = {}
local cached: { [number]: { bests: Bests, at: number } } = {}
local reading: { [number]: boolean } = {}
-- Each player's friends (`ids` in Roblox's order, `names` by UserId), read once per friendCache, and the board key they
-- last asked about.
local friendLists: { [number]: { ids: { number }, names: { [number]: string }, at: number } } = {}
local lastKey: { [number]: string } = {}
local friendsBusy: { [number]: boolean } = {}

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

local function storeName(key: string): string
	return if studioSaves then `{STUDIO_PREFIX}{key}` else `{PREFIX}{key}`
end

-- `old` bests with `changes` raised in (each where it beats the number there), past weeks' Weekly keys dropped. A
-- new table: UpdateAsync's callback may run more than once.
local function merged(old: unknown, changes: { [string]: Change }): Bests
	local week = ChallengeRules.week(os.time())
	local result: Bests = {}
	if type(old) == "table" then
		for key, value in old :: { [any]: any } do
			if type(key) == "string" and type(value) == "number" then
				result[key] = value
			end
		end
	end
	for key, change in changes do
		local now = result[key]
		local board: LeaderboardRules.MapBoard = { id = key, name = key, stat = "", lowest = change.lowest }
		if LeaderboardRules.beats(board, change.value, now) then
			result[key] = change.value
		end
	end
	for key in result do
		local digits: string? = string.match(key, WEEKLY_KEY)
		local keyWeek = if digits then tonumber(digits) else nil
		if keyWeek and keyWeek ~= week then
			result[key] = nil
		end
	end
	return result
end

-- Writes what waits for `userId`'s bests key. Yields.
local function flush(userId: number)
	local changes = pending[userId]
	pending[userId] = nil
	if not changes then
		return
	end
	local result: Bests? = nil
	if memory then
		local now = merged(memoryBests[userId], changes)
		memoryBests[userId] = now
		result = now
	elseif bestsStore then
		local ok, problem = pcall(function()
			result = (bestsStore :: DataStore):UpdateAsync(tostring(userId), function(old: unknown): Bests
				return merged(old, changes)
			end)
		end)
		if not ok then
			warn(`[Leaderboards] couldn't write bests: {problem}`)
		end
	end
	-- The lobby keeps its players' bests up to date (the write's result is the newest there is).
	if result and showing and (cached[userId] or Players:GetPlayerByUserId(userId)) then
		cached[userId] = { bests = result, at = os.clock() }
	end
end

-- Notes `value` on board `key` for `userId`'s bests key, written a moment later with the rest of the run's.
local function note(userId: number, key: string, value: number, lowest: boolean?)
	if value <= 0 then
		return
	end
	local changes = pending[userId]
	if not changes then
		changes = {}
		pending[userId] = changes
		task.delay(FLUSH_DELAY, flush, userId)
	end
	local old = changes[key]
	local board: LeaderboardRules.MapBoard = { id = key, name = key, stat = "", lowest = lowest }
	if not old or LeaderboardRules.beats(board, value, old.value) then
		changes[key] = { value = value, lowest = lowest == true }
	end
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
	for _, entry in mainKeys do
		local key = entry.key
		local value = LeaderboardRules.value(entry.board, saved, entry.section)
		if done[key] ~= value then
			done[key] = value
			note(userId, key, value)
			task.spawn(function()
				local ok, problem = pcall(function()
					stores[key].write(userId, value)
				end)
				if not ok then
					done[key] = nil
					warn(`[Leaderboards] couldn't write {key}: {problem}`)
				end
			end)
		end
	end
end

local function storeFor(key: string, lowest: boolean?): Store
	local store = mapStores[key]
	if not store then
		store = if memory then memoryStore(lowest) else dataStore(storeName(key), lowest)
		mapStores[key] = store
	end
	return store
end

-- Raises `player`'s entry on run board `key` to `value` where it beats it (`board`'s rule), and in their bests key.
local function raise(player: Player, key: string, value: number, board: LeaderboardRules.MapBoard)
	names[player.UserId] = player.DisplayName
	note(player.UserId, key, value, board.lowest)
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

-- Raises `player`'s entries on `map`'s `stage` boards in `section` to `run`'s numbers where they beat them. Doesn't
-- yield.
function Leaderboards.submitRun(
	player: Player,
	map: string,
	stage: number,
	run: LeaderboardRules.MapRun,
	section: LeaderboardRules.Section
)
	if not started or player.UserId <= 0 then
		return
	end
	for _, board in Config.MAP_BOARDS do
		local value = math.floor(run[board.stat] or 0)
		if value > 0 then
			raise(
				player,
				LeaderboardRules.sectionKey(LeaderboardRules.mapKey(map, stage, board.id), section),
				value,
				board
			)
		end
	end
end

-- Raises `player`'s entry on Weekly Challenge week `week`'s board (`team`: a party run) to `score` where it beats it
-- (ChallengeRules.boardKey; always Competitive). Doesn't yield.
function Leaderboards.submitChallenge(player: Player, week: number, team: boolean, score: number)
	local value = math.floor(score)
	if not started or player.UserId <= 0 or value <= 0 then
		return
	end
	raise(player, ChallengeRules.boardKey(week, team), value, CHALLENGE_BOARD)
end

-- Raises `player`'s entry on the Endless board (`team`: a party run) in `section` to `waves` where it beats it
-- (EndlessRules.boardKey). Doesn't yield.
function Leaderboards.submitEndless(player: Player, team: boolean, waves: number, section: LeaderboardRules.Section)
	local value = math.floor(waves)
	if not started or player.UserId <= 0 or value <= 0 then
		return
	end
	raise(player, LeaderboardRules.sectionKey(EndlessRules.boardKey(team), section), value, ENDLESS_BOARD)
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
	for _, entry in mainKeys do
		readInto(folder, entry.key, stores[entry.key])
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
		if budget <= #mainKeys then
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

-- Lobby: a client shows map board `boardId` on `map` and `stage` in `section`; reads it unless it was read lately.
function Leaderboards.showMap(map: string, stage: number, boardId: string, section: LeaderboardRules.Section)
	local board = LeaderboardRules.mapBoard(boardId)
	if board then
		showKey(LeaderboardRules.sectionKey(LeaderboardRules.mapKey(map, stage, board.id), section), board.lowest)
	end
end

-- Lobby: a client shows this week's Weekly Challenge board (`team` or solo); reads it unless it was read lately.
function Leaderboards.showChallenge(team: boolean)
	showKey(ChallengeRules.boardKey(ChallengeRules.week(os.time()), team))
end

-- Lobby: a client shows the Endless board (`team` or solo) in `section`; reads it unless it was read lately.
function Leaderboards.showEndless(team: boolean, section: LeaderboardRules.Section)
	showKey(LeaderboardRules.sectionKey(EndlessRules.boardKey(team), section))
end

-- Whether `userId`'s bests are read and fresh enough (always, for a player in this server).
local function fresh(userId: number): boolean
	local entry = cached[userId]
	if not entry then
		return false
	end
	return Players:GetPlayerByUserId(userId) ~= nil or os.clock() - entry.at < Config.LEADERBOARD.friendCache
end

-- Reads `userId`'s bests key into the cache, unless the read budget is low or it's being read. Yields. Returns
-- whether it's cached now.
local function readBests(userId: number): boolean
	if fresh(userId) then
		return true
	end
	if reading[userId] then
		return false
	end
	if memory then
		cached[userId] = { bests = memoryBests[userId] or {}, at = os.clock() }
		return true
	end
	local store = bestsStore
	local budget = DataStoreService:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.GetAsync)
	if not store or budget <= Config.LEADERBOARD.readReserve then
		return false
	end
	reading[userId] = true
	local asked = os.clock()
	local ok, value = pcall(function()
		return store:GetAsync(tostring(userId))
	end)
	reading[userId] = nil
	if not ok then
		warn(`[Leaderboards] couldn't read bests: {value}`)
		return false
	end
	-- A bests write that finished meanwhile is newer than this read; an older entry (expired) is replaced.
	local entry = cached[userId]
	if not entry or entry.at < asked then
		cached[userId] = { bests = merged(value, {}), at = os.clock() }
	end
	return true
end

-- `player`'s friends (read once per friendCache): their ids and display names. Yields.
local function friendsOf(player: Player): { ids: { number }, names: { [number]: string } }
	local list = friendLists[player.UserId]
	if list and os.clock() - list.at < Config.LEADERBOARD.friendCache then
		return list
	end
	local ids, byId = {}, {}
	local ok, problem = pcall(function()
		local pages = Players:GetFriendsAsync(player.UserId)
		while true do
			for _, item in pages:GetCurrentPage() do
				table.insert(ids, item.Id)
				byId[item.Id] = item.DisplayName
			end
			if pages.IsFinished then
				break
			end
			pages:AdvanceToNextPageAsync()
		end
	end)
	if not ok then
		warn(`[Leaderboards] couldn't read friends: {problem}`)
	end
	local result = { ids = ids, names = byId, at = os.clock() }
	if ok then
		friendLists[player.UserId] = result
	end
	return result
end

-- The friends a Friends view reads, at most Config.LEADERBOARD.friends: those in this server, then `online` (the
-- client's list), then the rest in Roblox's order.
local function picked(ids: { number }, online: { number }): { number }
	local isFriend, taken, list = {}, {}, {}
	for _, id in ids do
		isFriend[id] = true
	end
	local function take(id: number)
		if isFriend[id] and not taken[id] and #list < Config.LEADERBOARD.friends then
			taken[id] = true
			table.insert(list, id)
		end
	end
	for _, other in Players:GetPlayers() do
		take(other.UserId)
	end
	for _, id in online do
		take(id)
	end
	for _, id in ids do
		take(id)
	end
	return list
end

-- Sends `player` board `key`'s rows for them and the friends in `friends`; `loading`: some aren't read yet.
local function reply(
	player: Player,
	key: string,
	friends: { number },
	friendNames: { [number]: string },
	loading: boolean
)
	local rows: { LeaderboardRules.Entry } = {}
	local function add(userId: number, name: string)
		local entry = cached[userId]
		local value = if entry then entry.bests[key] else nil
		if value and value > 0 then
			table.insert(rows, { userId = userId, name = name, value = value })
		end
	end
	add(player.UserId, player.DisplayName)
	for _, id in friends do
		local other = Players:GetPlayerByUserId(id)
		add(id, if other then other.DisplayName else friendNames[id] or names[id] or `Player {id}`)
	end
	RemoteService.fireClient("RequestFriendBests", player, key, LeaderboardRules.encode(rows), friends, loading)
end

-- Lobby: `player` shows board `key` (`online`: the friends their client sees online). Answers with what's cached at
-- once, then reads the friends that aren't (within the budget) and answers again for the key they show by then.
function Leaderboards.friendBests(player: Player, key: string, online: { number })
	lastKey[player.UserId] = key
	if friendsBusy[player.UserId] then
		return
	end
	friendsBusy[player.UserId] = true
	task.spawn(function()
		readBests(player.UserId)
		local list = friendsOf(player)
		local friends = picked(list.ids, online)
		local missing = {}
		for _, id in friends do
			if not fresh(id) then
				table.insert(missing, id)
			end
		end
		reply(player, key, friends, list.names, #missing > 0)
		local all = true
		for _, id in missing do
			if not player.Parent then
				break
			end
			all = readBests(id) and all
		end
		-- Again when reads finished, or the player moved to another board meanwhile.
		local now = lastKey[player.UserId]
		if player.Parent and now and (#missing > 0 or now ~= key) then
			reply(player, now, friends, list.names, not all)
		end
		friendsBusy[player.UserId] = nil
	end)
end

-- Call once per place. `show`: the lobby, which reads and mirrors the boards and answers RequestFriendBests.
function Leaderboards.start(show: boolean)
	assert(not started, "Leaderboards.start called twice")
	started = true
	studioSaves = RunService:IsStudio() and workspace:GetAttribute("StudioSaves") == true
	memory = RunService:IsStudio() and not studioSaves
	for _, entry in mainKeys do
		stores[entry.key] = if memory then memoryStore() else dataStore(storeName(entry.key))
	end
	if not memory then
		bestsStore = DataStoreService:GetDataStore(storeName("Bests"))
		-- What waits as the server closes goes in now, and the server waits for the writes (and for bests noted a
		-- moment later by players leaving), up to CLOSE_WAIT seconds.
		game:BindToClose(function()
			local began = os.clock()
			local writing = 0
			repeat
				for userId in pending do
					writing += 1
					task.spawn(function()
						flush(userId)
						writing -= 1
					end)
				end
				task.wait(0.5)
			until (next(pending) == nil and writing == 0 and os.clock() - began >= FLUSH_DELAY + 1)
				or os.clock() - began >= CLOSE_WAIT
		end)
	end
	if not show then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = LeaderboardRules.FOLDER
	folder.Parent = ReplicatedStorage
	mapFolder = folder
	showing = true
	-- Each player's own bests, for the pinned row and their friends here.
	local function joined(player: Player)
		if player.UserId > 0 then
			task.spawn(readBests, player.UserId)
		end
	end
	Players.PlayerAdded:Connect(joined)
	for _, player in Players:GetPlayers() do
		joined(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		friendLists[player.UserId] = nil
		lastKey[player.UserId] = nil
		local entry = cached[player.UserId]
		if entry then
			entry.at = os.clock()
		end
	end)
	task.spawn(function()
		while true do
			refresh(folder)
			-- Bests nobody needs any more go.
			for userId in cached do
				if not fresh(userId) then
					cached[userId] = nil
				end
			end
			-- In memory a read costs nothing, so Studio tests see their numbers soon.
			task.wait(if memory then 5 else Config.LEADERBOARD.refresh)
		end
	end)
end

return Leaderboards

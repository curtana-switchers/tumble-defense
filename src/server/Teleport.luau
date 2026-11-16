--!strict
-- Every teleport between the lobby and match places goes through here. Studio cannot teleport, so there it
-- only logs. Live, a party goes to a fresh reserved match server, a player to the Practice Yard goes to a public match
-- server, and players go back to a public lobby server. A
-- failed call, or a teleport that fails for one player on the way (TeleportInitFailed), is retried up to
-- Config.TELEPORT_ATTEMPTS times; after that, onFailed hears it and whether it was a teleport to the lobby.
-- Teleport data passes through the client, so none is sent: the sender writes the reserved server's whole MatchSetup
-- to a MemoryStore map (server to server), and the match runs what that note says (`notedSetup`) or nothing.
-- Players being sent are marked as leaving (Profiles.setLeaving), which saves their profiles for the next server.
local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local Config = require(ReplicatedStorage.Shared.Config)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Profiles = require(script.Parent.Profiles)
local Types = require(ReplicatedStorage.Shared.Types)

type Pending = { placeId: number, options: TeleportOptions?, attempts: number }

local Teleport = {}

-- Players whose teleport is underway, with what to retry it with.
local pending: { [Player]: Pending } = {}
-- Reserved servers' MatchSetups by PrivateServerId.
local SETUP_NOTES = "MatchSetups"
local failedCallbacks: { (Player, boolean) -> () } = {}
local listening = false

local function names(players: { Player }): string
	local list = {}
	for i, player in players do
		list[i] = player.Name
	end
	return table.concat(list, ", ")
end

local function fail(player: Player, placeId: number)
	pending[player] = nil
	Profiles.setLeaving(player, false)
	for _, callback in failedCallbacks do
		task.spawn(callback, player, placeId == Config.PLACE_IDS.Lobby)
	end
end

-- Calls `fn` until it succeeds or runs out of attempts. Returns whether it succeeded and its result.
local function retry<T>(label: string, fn: () -> T): (boolean, T?)
	for attempt = 1, Config.TELEPORT_ATTEMPTS do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		warn(`[Teleport] {label} failed (attempt {attempt}): {result}`)
		if attempt < Config.TELEPORT_ATTEMPTS then
			task.wait(Config.TELEPORT_RETRY_DELAY * attempt)
		end
	end
	return false, nil
end

local function onInitFailed(player: Player, result: Enum.TeleportResult, message: string)
	local entry = pending[player]
	-- IsTeleporting: an earlier call for this player is still going, so this one changes nothing.
	if not entry or result == Enum.TeleportResult.IsTeleporting then
		return
	end
	warn(`[Teleport] {player.Name}: {result.Name} ({message})`)
	if entry.attempts >= Config.TELEPORT_ATTEMPTS or result == Enum.TeleportResult.GameEnded then
		fail(player, entry.placeId)
		return
	end
	task.wait(Config.TELEPORT_RETRY_DELAY * entry.attempts)
	entry.attempts += 1
	if player.Parent ~= Players or pending[player] ~= entry then
		return
	end
	local ok = pcall(function()
		TeleportService:TeleportAsync(entry.placeId, { player }, entry.options)
	end)
	if not ok then
		onInitFailed(player, Enum.TeleportResult.Failure, "TeleportAsync errored")
	end
end

-- The players still in this server; anyone who left during a yield would fail the whole batch.
local function present(players: { Player }): { Player }
	local result = {}
	for _, player in players do
		if player.Parent == Players then
			table.insert(result, player)
		end
	end
	return result
end

local function send(label: string, placeId: number, players: { Player }, options: TeleportOptions?): boolean
	if not listening then
		listening = true
		TeleportService.TeleportInitFailed:Connect(onInitFailed)
		Players.PlayerRemoving:Connect(function(player)
			pending[player] = nil
		end)
	end
	for _, player in present(players) do
		pending[player] = { placeId = placeId, options = options, attempts = 1 }
		Profiles.setLeaving(player, true)
	end
	local ok = retry(label, function()
		local still = present(players)
		if #still > 0 then
			TeleportService:TeleportAsync(placeId, still, options)
		end
		return true
	end)
	if not ok then
		for _, player in present(players) do
			fail(player, placeId)
		end
	end
	return ok
end

local function unpublished(players: { Player }, placeId: number): boolean
	if Config.PLACE_IDS.Lobby ~= 0 and Config.PLACE_IDS.Match ~= 0 then
		return false
	end
	warn("[Teleport] Config.PLACE_IDS is not filled in")
	for _, player in players do
		fail(player, placeId)
	end
	return true
end

-- Calls `callback` for each player whose live teleport failed for good, with whether it was one to the lobby.
-- Retrying is up to the caller.
function Teleport.onFailed(callback: (player: Player, toLobby: boolean) -> ())
	table.insert(failedCallbacks, callback)
end

-- True on a live server (not Studio) that the lobby reserved for a match.
function Teleport.isReservedMatch(): boolean
	return not RunService:IsStudio() and game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0
end

-- The MatchSetup noted for this reserved server (by the lobby, or a match's end screen sending the team to the next stage), or nil
-- when there is none or it can't be read. Yields.
function Teleport.notedSetup(): Types.MatchSetup?
	local ok, note = retry("Reading the setup note", function()
		local found = MemoryStoreService:GetHashMap(SETUP_NOTES):GetAsync(game.PrivateServerId)
		-- Looked for again, like a failed read: without it the whole party goes back.
		assert(found ~= nil, "none found")
		return found
	end)
	return if ok then MatchRules.parseSetup(note) else nil
end

-- A log line's note of the Challenge a setup plays: " Daily Challenge 20773", or "" off one.
local function challengeText(setup: Types.MatchSetup): string
	local challenge = setup.challenge
	return if challenge then ` {challenge.kind} Challenge {challenge.period}` else ""
end

-- Sends a party to a new reserved match server. Yields. Returns true when the teleport started.
function Teleport.toMatch(players: { Player }, setup: Types.MatchSetup): boolean
	if RunService:IsStudio() then
		local weapons = {}
		for _, player in players do
			local weapon = setup.weapons and setup.weapons[tostring(player.UserId)]
			table.insert(weapons, `{player.Name}: {weapon or "default"}`)
		end
		print(
			`[Teleport] Studio: would send {names(players)} to a {setup.mode} match on {setup.map} (stage {setup.stage or "none"}, {MatchRules.kindOf(
				setup
			) or "no kind"})`
				.. challengeText(setup)
				.. ` ({table.concat(weapons, ", ")})`
		)
		return false
	end
	if unpublished(players, Config.PLACE_IDS.Match) then
		return false
	end
	local reserved, server = retry("ReserveServer", function()
		local code, id = TeleportService:ReserveServer(Config.PLACE_IDS.Match)
		return { code = code, id = id }
	end)
	local noted = reserved and server ~= nil
	if noted and server then
		noted = retry("Noting the setup", function()
			MemoryStoreService:GetHashMap(SETUP_NOTES):SetAsync(server.id, setup, Config.SETUP_NOTE_TIME)
			return true
		end)
	end
	if not noted or not server then
		for _, player in players do
			fail(player, Config.PLACE_IDS.Match)
		end
		return false
	end
	local code = server.code
	local options = Instance.new("TeleportOptions")
	options.ReservedServerAccessCode = code
	print(
		`[Teleport] sending {names(players)} to a {setup.mode} match on {setup.map} (stage {setup.stage or "none"}, {MatchRules.kindOf(
			setup
		) or "no kind"})` .. challengeText(setup)
	)
	return send("TeleportAsync to match", Config.PLACE_IDS.Match, players, options)
end

-- Sends players to a public Match server, the Practice Yard: Roblox puts them in an open one or starts one. Yields.
-- Returns true when the teleport started.
function Teleport.toPractice(players: { Player }): boolean
	if RunService:IsStudio() then
		print(`[Teleport] Studio: would send {names(players)} to the Practice Yard`)
		return false
	end
	if unpublished(players, Config.PLACE_IDS.Match) then
		return false
	end
	print(`[Teleport] sending {names(players)} to the Practice Yard`)
	return send("TeleportAsync to practice", Config.PLACE_IDS.Match, players, nil)
end

-- Sends players back to the lobby place. Yields. Returns true when the teleport started.
function Teleport.toLobby(players: { Player }): boolean
	if RunService:IsStudio() then
		print(`[Teleport] Studio: would send {names(players)} back to the lobby`)
		return false
	end
	if unpublished(players, Config.PLACE_IDS.Lobby) then
		return false
	end
	print(`[Teleport] sending {names(players)} back to the lobby`)
	return send("TeleportAsync to lobby", Config.PLACE_IDS.Lobby, players, nil)
end

return Teleport

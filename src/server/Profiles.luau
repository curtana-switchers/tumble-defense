--!strict
-- Every player's saved profile (ProfileSchema), loaded on join through ProfileStore (Common.ProfileStore, by
-- loleris, vendor/). Profiles are session-locked: only one server writes a profile at a time. The lobby and match
-- places share one store, so a teleport hands the profile over: it is saved just before the teleport (Teleport)
-- and again, releasing the lock, as the player leaves; the next server waits for that release (ProfileStore asks
-- the old server to let go and takes over after its SESSION_STEAL time). Profiles also save every 5 minutes and
-- on shutdown. A profile that can't load, comes from a newer version of the game, or is taken by another server
-- kicks the player rather than letting them play unsaved.
-- Purchases: `grantReceipt` records a developer product receipt in the profile together with what it granted,
-- and returns only once that save has landed, so Roblox hears PurchaseGranted only for a saved purchase, and a
-- receipt granted on any server is never granted again.
-- Throwaway copies (`useCopy`): a cheating tester, and everyone in a match a tester cheated in (TestTools), play on a
-- copy of their data that is never saved. `get`, the loaded and leaving callbacks all see the copy, so nothing they
-- earn, buy with Cogs or change reaches the real profile, which keeps saving unchanged (bar `real`'s cheat mode).
-- The player attribute ProfileRules.ATTR.Unsaved marks them; analytics, badges and leaderboards skip them, and a
-- Robux receipt waits (`grantReceipt`) until they're back on their real profile.
-- Studio never touches live data: profiles live in memory (ProfileStore.Mock) and vanish when the test stops,
-- or, with the Workspace attribute StudioSaves on, in a separate Studio-only store (STUDIO_STATE).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Analytics = require(script.Parent.Analytics)
local ProfileRules = require(ReplicatedStorage.Shared.ProfileRules)
local ProfileSchema = require(script.Parent.ProfileSchema)

type Data = ProfileSchema.Data
-- The parts of ProfileStore used here, typed for strict mode (its own types don't fit it).
type Connection = { Disconnect: (self: Connection) -> () }
type Signal = { Connect: (self: Signal, listener: (...any) -> ()) -> Connection }
type Profile = {
	Data: Data,
	LastSavedData: { [string]: any },
	OnSessionEnd: Signal,
	OnAfterSave: Signal,
	IsActive: (self: Profile) -> boolean,
	Reconcile: (self: Profile) -> (),
	EndSession: (self: Profile) -> (),
	AddUserId: (self: Profile, userId: number) -> (),
	Save: (self: Profile) -> (),
}
type Store = { StartSessionAsync: (self: Store, key: string, params: { Cancel: () -> boolean }) -> Profile? }
local ProfileStore = require(script.Parent.ProfileStore) :: any

local STORE = "Profiles"
local STUDIO_STORE = "Profiles_Studio"

local Profiles = {}

local profiles: { [Player]: Profile } = {}
-- Players a teleport is taking away (setLeaving).
local leaving: { [Player]: true } = {}
-- Throwaway copies (`useCopy`), by player.
local copies: { [Player]: Data } = {}
-- Picks a loading player's throwaway copy, or nil for their real data (`onLoad`).
local pickCopy: ((Player, Data) -> Data?)? = nil
local loadedCallbacks: { (Player, Data) -> () } = {}
local leavingCallbacks: { (Player, Data) -> () } = {}
local started = false

local function keyOf(player: Player): string
	return `Player_{player.UserId}`
end

local function kick(player: Player, message: string)
	if player.Parent == Players then
		player:Kick(message)
	end
end

local function load(store: Store, player: Player)
	local profile = store:StartSessionAsync(keyOf(player), {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})
	if not profile then
		if player.Parent == Players then
			warn(`[Profiles] couldn't load {player.Name}'s profile`)
			Analytics.event(player, "ProfileLoadFailed")
			kick(player, "Couldn't load your saved progress. Please rejoin Tumble Defense.")
		end
		return
	end
	if not ProfileSchema.migrate(profile.Data :: { [string]: any }) then
		-- Saved by a newer version: this server must not write it. Ending the session saves it unchanged.
		warn(`[Profiles] {player.Name}'s profile is from a newer version`)
		profile:EndSession()
		kick(player, "Tumble Defense has been updated. Please rejoin to play the new version.")
		return
	end
	profile:AddUserId(player.UserId)
	profile:Reconcile()
	profile.OnSessionEnd:Connect(function()
		-- Not ended here on leaving: shutdown, or another server took the profile over.
		if profiles[player] ~= profile then
			return
		end
		profiles[player] = nil
		player:SetAttribute(ProfileRules.ATTR.Loaded, nil)
		if not leaving[player] and ProfileStore.IsClosing ~= true then
			kick(player, "Your saved progress was opened somewhere else. Please rejoin Tumble Defense.")
		end
	end)
	if player.Parent ~= Players then
		profile:EndSession()
		return
	end
	profiles[player] = profile
	local copy = if pickCopy then pickCopy(player, profile.Data) else nil
	if copy then
		copies[player] = copy
		player:SetAttribute(ProfileRules.ATTR.Unsaved, true)
	end
	player:SetAttribute(ProfileRules.ATTR.Loaded, true)
	for _, callback in loadedCallbacks do
		task.spawn(callback, player, copy or profile.Data)
	end
end

-- `player`'s loaded profile data (their throwaway copy while they have one), or nil while it isn't loaded.
-- Changes made to it without yielding are saved, unless it is a copy.
function Profiles.get(player: Player): Data?
	local profile = profiles[player]
	if not profile or not profile:IsActive() then
		return nil
	end
	return copies[player] or profile.Data
end

-- `player`'s real saved data even while they play on a copy, or nil while it isn't loaded. Only TestTools writes
-- it during a copy (the cheat mode).
function Profiles.real(player: Player): Data?
	local profile = profiles[player]
	return if profile and profile:IsActive() then profile.Data else nil
end

-- True while `player` plays on a throwaway copy.
function Profiles.onCopy(player: Player): boolean
	return copies[player] ~= nil
end

-- Sets the one function that picks, as a player's profile loads, a throwaway copy for them (or nil). Call before
-- `start`.
function Profiles.onLoad(pick: (Player, Data) -> Data?)
	assert(not started, "Profiles.onLoad after start")
	pickCopy = pick
end

-- Puts loaded `player` on throwaway copy `copy` (replacing any copy they had) and runs the loaded callbacks again
-- with it, so every mirrored attribute follows. Leaving a copy isn't done in place: the player rejoins (TestTools).
-- False when their profile isn't loaded.
function Profiles.useCopy(player: Player, copy: Data): boolean
	local profile = profiles[player]
	if not profile or not profile:IsActive() then
		return false
	end
	copies[player] = copy
	player:SetAttribute(ProfileRules.ATTR.Unsaved, true)
	for _, callback in loadedCallbacks do
		task.spawn(callback, player, copy)
	end
	return true
end

-- Takes loaded `player` off their throwaway copy, in place: the loaded callbacks run again with their real data. Only
-- where a rejoin can't be had (Studio, a failed teleport): state a module keeps outside the profile (a pass the copy
-- held) may linger until they rejoin.
function Profiles.dropCopy(player: Player)
	local profile = profiles[player]
	if not copies[player] or not profile or not profile:IsActive() then
		return
	end
	copies[player] = nil
	player:SetAttribute(ProfileRules.ATTR.Unsaved, nil)
	for _, callback in loadedCallbacks do
		task.spawn(callback, player, profile.Data)
	end
end

-- Calls `callback` with each player's data once their profile loads, starting with those already loaded.
function Profiles.onLoaded(callback: (Player, Data) -> ())
	table.insert(loadedCallbacks, callback)
	for player, profile in profiles do
		if profile:IsActive() then
			task.spawn(callback, player, copies[player] or profile.Data)
		end
	end
end

-- Calls `callback` (which must not yield) with a player's data just before it is saved for their leaving: a
-- teleport (`setLeaving`) or leaving the server. It may run twice for one player.
function Profiles.onLeaving(callback: (Player, Data) -> ())
	table.insert(leavingCallbacks, callback)
end

local function beforeLeaving(player: Player, profile: Profile)
	if profile:IsActive() then
		for _, callback in leavingCallbacks do
			callback(player, copies[player] or profile.Data)
		end
	end
end

-- True while a teleport takes `player` away (Teleport): starts saving their profile now, without waiting, and the
-- server they're going to may take it over without them being kicked here. False when the teleport failed.
function Profiles.setLeaving(player: Player, isLeaving: boolean)
	if not isLeaving then
		leaving[player] = nil
		return
	end
	leaving[player] = true
	local profile = profiles[player]
	if profile and profile:IsActive() then
		beforeLeaving(player, profile)
		profile:Save()
	end
end

-- Grants developer product receipt `purchaseId` once: unless `player`'s profile already holds it, calls `grant`
-- (which must not yield) and records the receipt, then waits until a save holding it lands. Yields. Returns true
-- when the receipt is saved as granted, false when it isn't (no profile, `grant` refused, or the session ended).
function Profiles.grantReceipt(player: Player, purchaseId: string, grant: () -> boolean): boolean
	local profile = profiles[player]
	if not profile or not profile:IsActive() or copies[player] then
		-- On a copy the grant would land in it and be thrown away: Roblox retries the receipt on a later visit.
		return false
	end
	if not table.find(profile.Data.receipts, purchaseId) then
		if not grant() then
			return false
		end
		ProfileSchema.addReceipt(profile.Data, purchaseId)
	end
	local function saved(): boolean
		local receipts = profile.LastSavedData.receipts
		return typeof(receipts) == "table" and table.find(receipts, purchaseId) ~= nil
	end
	local done = saved()
	if done then
		return true
	end
	local connection = profile.OnAfterSave:Connect(function()
		done = done or saved()
	end)
	profile:Save()
	while not done and profile:IsActive() do
		task.wait()
	end
	connection:Disconnect()
	return done or saved()
end

-- Loads every player's profile and saves it as they leave. Call once per place, from Main, before the services
-- that read profiles start.
function Profiles.start()
	assert(not started, "Profiles.start called twice")
	started = true
	local studioSaves = RunService:IsStudio() and workspace:GetAttribute("StudioSaves") == true
	local mock = RunService:IsStudio() and not studioSaves
	local root = ProfileStore.New(if studioSaves then STUDIO_STORE else STORE, ProfileSchema.template())
	local store: Store = if mock then root.Mock else root
	if RunService:IsStudio() then
		print(`[Profiles] Studio: {if mock then "profiles are kept in memory only" else `saving to {STUDIO_STORE}`}`)
	end
	local function onPlayerAdded(player: Player)
		load(store, player)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		local profile = profiles[player]
		if profile then
			-- Leaving callbacks read the profile through Profiles.get, so it stays registered until they ran.
			beforeLeaving(player, profile)
		end
		profiles[player] = nil
		leaving[player] = nil
		copies[player] = nil
		if profile then
			profile:EndSession()
		end
	end)
end

return Profiles

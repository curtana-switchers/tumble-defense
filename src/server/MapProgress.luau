--!strict
-- Each player's map progress (EmblemRules) and bought maps from their profile (Profiles, `maps` and `ownedMaps`):
-- mirrored to clients in the player attributes EmblemRules.ATTR and OWNED_ATTR when the profile loads, after each
-- `earn` and each buy. The lobby's QueueService reads a party leader's `of` and `owned` to gate maps and stages, and
-- in the lobby (`start(true)`) RequestBuyMap buys a map with Cogs (EmblemRules.mapPrice, AccountLevel.spendCogs);
-- the match's ProgressService calls `earn` for every player in a won run and pays the new pieces' Cogs with the run's.
-- Studio: ServerStorage.DebugMapProgress (player, map, cleared, solo) sets that map's entry (0, 0 clears it), and
-- ServerStorage.DebugMapsOwned (player, "id,id") sets the bought maps. The All Maps pack (PackRules) counts as owning
-- every buyable map while Marketplace.ownsPass says so: `owned` and the mirror add them (never saved), so the leader's
-- maps still open to the party.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local AccountLevel = require(script.Parent.AccountLevel)
local Analytics = require(script.Parent.Analytics)
local EmblemRules = require(ReplicatedStorage.Shared.EmblemRules)
local MapRules = require(ReplicatedStorage.Shared.MapRules)
local Marketplace = require(script.Parent.Marketplace)
local PackRules = require(ReplicatedStorage.Shared.PackRules)
local Products = require(ReplicatedStorage.Shared.Products)
local Profiles = require(script.Parent.Profiles)
local ProfileSchema = require(script.Parent.ProfileSchema)
local RemoteService = require(script.Parent.RemoteService)
local Validate = require(ReplicatedStorage.Shared.Validate)

local MapProgress = {}

-- `player`'s owned maps: `data`'s bought ones plus every buyable map while they own All Maps (cleaned, a new list).
local function ownedOf(player: Player, data: ProfileSchema.Data): { string }
	return PackRules.withMaps(EmblemRules.cleanOwned(data.ownedMaps), Marketplace.ownsPass(player, PackRules.MAPS))
end

local function mirror(player: Player, data: ProfileSchema.Data)
	player:SetAttribute(EmblemRules.ATTR, EmblemRules.encode(EmblemRules.clean(data.maps)))
	player:SetAttribute(EmblemRules.OWNED_ATTR, EmblemRules.encodeOwned(ownedOf(player, data)))
end

-- Whether `id` may be a map of a newer build: kept as saved, since after an update that adds a map, servers of the old
-- build run for a while yet, and loading a profile on one must not cost the player that map (its progress, bonuses
-- or price).
local function newerMap(id: unknown): boolean
	return type(id) == "string" and #id <= 64 and MapRules.get(id) == nil
end

-- Cleans `data`'s saved progress (EmblemRules.clean) and bought maps (EmblemRules.cleanOwned), but a map this server
-- doesn't know keeps what was saved for it (newerMap).
local function tidy(data: ProfileSchema.Data)
	local cleaned = EmblemRules.clean(data.maps)
	for map, entry in data.maps :: { [any]: any } do
		if newerMap(map) and type(entry) == "table" then
			cleaned[map] = entry
		end
	end
	data.maps = cleaned
	local owned = EmblemRules.cleanOwned(data.ownedMaps)
	local saved: { any } = if type(data.ownedMaps) == "table" then data.ownedMaps else {}
	for _, id in saved do
		if newerMap(id) and not table.find(owned, id) then
			table.insert(owned, id)
		end
	end
	data.ownedMaps = owned
end

-- `player`'s map progress (a copy), or nil while their profile isn't loaded.
function MapProgress.of(player: Player): EmblemRules.Progress?
	local data = Profiles.get(player)
	return data and EmblemRules.clean(data.maps)
end

-- `player`'s owned maps (bought, or every one with All Maps; a copy, known maps only), or nil while their profile isn't
-- loaded.
function MapProgress.owned(player: Player): { string }?
	local data = Profiles.get(player)
	return data and ownedOf(player, data)
end

-- Records `player`'s clear of `map` on stage `stage`, `solo` when they played it alone, and returns the new emblem
-- pieces (none while their profile isn't loaded). Their Cogs are the caller's to pay (EmblemRules.bonus).
function MapProgress.earn(player: Player, map: string, stage: number, solo: boolean): { EmblemRules.Piece }
	local data = Profiles.get(player)
	if not data then
		return {}
	end
	local pieces = EmblemRules.earn(data.maps, map, stage, solo)
	if #pieces > 0 then
		mirror(player, data)
		for _, piece in pieces do
			Analytics.event(player, `Emblem{piece.kind}`, piece.level, { map })
		end
	end
	return pieces
end

-- Buys campaign map `map` for `player` at its price (EmblemRules.mapPrice). Returns true when it did.
function MapProgress.buy(player: Player, map: string): boolean
	local data = Profiles.get(player)
	if not data then
		return false
	end
	local price = EmblemRules.mapPrice(ownedOf(player, data), map)
	if price <= 0 or data.cogs < price or not AccountLevel.spendCogs(player, price, `Map:{map}`) then
		return false
	end
	table.insert(data.ownedMaps, map)
	tidy(data)
	mirror(player, data)
	Analytics.event(player, "MapBought", #EmblemRules.cleanOwned(data.ownedMaps), { map })
	return true
end

-- Call once per place, after Profiles.start. `lobby`: listen for RequestBuyMap (the pads are in the lobby).
function MapProgress.start(lobby: boolean?)
	Profiles.onLoaded(function(player, data)
		tidy(data)
		mirror(player, data)
	end)
	-- All Maps bought, or its lookup landing after the profile: mirror again.
	local function follow(player: Player)
		player:GetAttributeChangedSignal(Products.passAttr(PackRules.MAPS)):Connect(function()
			local data = Profiles.get(player)
			if data then
				mirror(player, data)
			end
		end)
	end
	Players.PlayerAdded:Connect(follow)
	for _, player in Players:GetPlayers() do
		follow(player)
	end
	if lobby then
		local ids = {}
		for _, info in MapRules.campaign() do
			table.insert(ids, info.id)
		end
		RemoteService.listen("RequestBuyMap", { Validate.oneOf(ids) }, function(player, map)
			MapProgress.buy(player, map :: string)
		end)
	end
	if RunService:IsStudio() then
		local debug = Instance.new("BindableEvent")
		debug.Name = "DebugMapProgress"
		debug.Event:Connect(function(player: unknown, map: unknown, cleared: unknown, solo: unknown)
			if typeof(player) ~= "Instance" or not player:IsA("Player") or type(map) ~= "string" then
				return
			end
			local data = Profiles.get(player)
			if not data then
				return
			end
			data.maps[map] = { cleared = tonumber(cleared) or 0, solo = tonumber(solo) or 0 }
			tidy(data)
			mirror(player, data)
		end)
		debug.Parent = ServerStorage
		local debugOwned = Instance.new("BindableEvent")
		debugOwned.Name = "DebugMapsOwned"
		debugOwned.Event:Connect(function(player: unknown, ids: unknown)
			if typeof(player) ~= "Instance" or not player:IsA("Player") or type(ids) ~= "string" then
				return
			end
			local data = Profiles.get(player)
			if not data then
				return
			end
			data.ownedMaps = ids:split(",")
			tidy(data)
			mirror(player, data)
		end)
		debugOwned.Parent = ServerStorage
	end
end

return MapProgress

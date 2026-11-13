--!strict
-- Each player's map progress (EmblemRules) from their profile (Profiles, `maps`): mirrored to clients in the
-- player attribute EmblemRules.ATTR when the profile loads and after each `earn`. The lobby's QueueService reads a
-- party leader's `of` to gate maps and stages; the match's ProgressService calls `earn` for every player in
-- a won run and pays the new pieces' Cogs with the run's.
-- Studio: ServerStorage.DebugMapProgress (player, map, cleared, solo) sets that map's entry (0, 0 clears it).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Analytics = require(script.Parent.Analytics)
local EmblemRules = require(ReplicatedStorage.Shared.EmblemRules)
local MapRules = require(ReplicatedStorage.Shared.MapRules)
local Profiles = require(script.Parent.Profiles)
local ProfileSchema = require(script.Parent.ProfileSchema)

local MapProgress = {}

local function mirror(player: Player, data: ProfileSchema.Data)
	player:SetAttribute(EmblemRules.ATTR, EmblemRules.encode(EmblemRules.clean(data.maps)))
end

-- Cleans `data`'s saved progress (EmblemRules.clean), but a map this server doesn't know keeps its entry as saved:
-- after an update that adds a map, servers of the old build run for a while yet, and loading a profile on one must
-- not cost the player that map's progress (and pay its bonuses again later).
local function tidy(data: ProfileSchema.Data)
	local cleaned = EmblemRules.clean(data.maps)
	for map, entry in data.maps :: { [any]: any } do
		if type(map) == "string" and #map <= 64 and MapRules.get(map) == nil and type(entry) == "table" then
			cleaned[map] = entry
		end
	end
	data.maps = cleaned
end

-- `player`'s map progress (a copy), or nil while their profile isn't loaded.
function MapProgress.of(player: Player): EmblemRules.Progress?
	local data = Profiles.get(player)
	return data and EmblemRules.clean(data.maps)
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

-- Call once per place, after Profiles.start.
function MapProgress.start()
	Profiles.onLoaded(function(player, data)
		tidy(data)
		mirror(player, data)
	end)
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
	end
end

return MapProgress

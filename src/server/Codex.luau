--!strict
-- Each player's Codex finds (CodexRules) from their profile (Profiles, `codex`): `discover` saves a new find and
-- pays its Cogs (CodexRules.cogs, AccountLevel.grantCogs), and the tab's title once the whole tab is found (Titles)
-- with its Roblox badge (Badges; also on load for tabs already complete).
-- The match finds them (CodexService). Mirrored to clients in the player attribute CodexRules.ATTR.Found when the
-- profile loads and after each find; clients toast new ones (AchievementToasts).
-- Studio: ServerStorage.DebugCodex (player, key or "all") finds an entry, or every entry.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local AccountLevel = require(script.Parent.AccountLevel)
local Analytics = require(script.Parent.Analytics)
local Badges = require(script.Parent.Badges)
local CodexRules = require(ReplicatedStorage.Shared.CodexRules)
local Config = require(ReplicatedStorage.Shared.Config)
local Profiles = require(script.Parent.Profiles)
local ProfileSchema = require(script.Parent.ProfileSchema)
local Titles = require(script.Parent.Titles)

local Codex = {}

local function mirror(player: Player, data: ProfileSchema.Data)
	player:SetAttribute(CodexRules.ATTR.Found, CodexRules.encode(data.codex))
end

-- True when `player`'s loaded profile holds entry `key`.
function Codex.has(player: Player, key: string): boolean
	local data = Profiles.get(player)
	return data ~= nil and table.find(data.codex, key) ~= nil
end

-- Finds entry `key` for `player`: saves it and pays it the first time. Returns true when it was new.
function Codex.discover(player: Player, key: string): boolean
	local tab = CodexRules.tabOf(key)
	local data = Profiles.get(player)
	if not tab or not data or table.find(data.codex, key) then
		return false
	end
	table.insert(data.codex, key)
	AccountLevel.grantCogs(player, CodexRules.cogs(key), `Codex:{key}`)
	local title = Config.CODEX.titles[tab]
	if CodexRules.complete(data.codex, tab) then
		if not table.find(data.titles, title) then
			table.insert(data.titles, title)
			Titles.mirror(player, data)
		end
		Badges.awardTab(player, tab)
	end
	Analytics.event(player, "Codex", #data.codex, { key })
	mirror(player, data)
	return true
end

-- Call once, after Profiles.start, AccountLevel.start and Titles.start.
function Codex.start()
	Profiles.onLoaded(function(player, data)
		mirror(player, data)
		for tab in Config.CODEX.titles do
			if CodexRules.complete(data.codex, tab) then
				Badges.awardTab(player, tab)
			end
		end
	end)
	Players.PlayerRemoving:Connect(Badges.forget)
	if RunService:IsStudio() then
		local debug = Instance.new("BindableEvent")
		debug.Name = "DebugCodex"
		debug.Event:Connect(function(player: unknown, key: unknown)
			if typeof(player) == "Instance" and player:IsA("Player") and type(key) == "string" then
				if key == "all" then
					for _, group in CodexRules.GROUPS do
						for _, id in group.ids do
							Codex.discover(player, CodexRules.key(group.tab, id))
						end
					end
				else
					Codex.discover(player, key)
				end
			end
		end)
		debug.Parent = ServerStorage
	end
end

return Codex

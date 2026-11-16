--!strict
-- Each player's titles (TitleRules) from their profile (Profiles, `titles`, `title`): mirrored to clients in the
-- player attributes TitleRules.ATTR.Owned and ATTR.Equipped when the profile loads and whenever one is earned
-- (`mirror`, called by AccountLevel and Achievements after they add one). RequestEquipTitle wears an owned title
-- (or none); every client draws the equipped one over its player's head (TitleTags). Test builds' cheat mode wears
-- any title for the session over it (`try`): mirrored, never saved.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Profiles = require(script.Parent.Profiles)
local ProfileSchema = require(script.Parent.ProfileSchema)
local RemoteService = require(script.Parent.RemoteService)
local TitleRules = require(ReplicatedStorage.Shared.TitleRules)
local Validate = require(ReplicatedStorage.Shared.Validate)

local Titles = {}

-- Cheat mode's session title per player (`try`).
local trials: { [Player]: string } = {}

function Titles.mirror(player: Player, data: ProfileSchema.Data)
	-- A title never owned is taken off. One this server's Config doesn't know shows as none but stays saved: a newer
	-- server's title must not be taken off by an older server still running after an update.
	if not table.find(data.titles, data.title) then
		data.title = ""
	end
	player:SetAttribute(TitleRules.ATTR.Owned, TitleRules.encode(data.titles))
	player:SetAttribute(
		TitleRules.ATTR.Equipped,
		trials[player] or if TitleRules.text(data.title) then data.title else ""
	)
end

-- Test builds' cheat mode: `player` wears title `id` for this session, owned or not, never saved. nil goes back to
-- their own.
function Titles.try(player: Player, id: string?)
	if id and TitleRules.text(id) then
		trials[player] = id
	else
		trials[player] = nil
	end
	local data = Profiles.get(player)
	if data then
		Titles.mirror(player, data)
	end
end

-- Wears owned title `id` for `player` ("" for none). Returns true when it did.
function Titles.equip(player: Player, id: string): boolean
	local data = Profiles.get(player)
	if not data or not TitleRules.canEquip(data.titles, id) then
		return false
	end
	data.title = id
	Titles.mirror(player, data)
	return true
end

-- Call once, after Profiles.start.
function Titles.start()
	Profiles.onLoaded(Titles.mirror)
	Players.PlayerRemoving:Connect(function(player)
		trials[player] = nil
	end)
	local options = table.clone(TitleRules.IDS)
	table.insert(options, "")
	RemoteService.listen("RequestEquipTitle", { Validate.oneOf(options) }, function(player, id)
		Titles.equip(player, id :: string)
	end)
end

return Titles

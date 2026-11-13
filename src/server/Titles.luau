--!strict
-- Each player's titles (TitleRules) from their profile (Profiles, `titles`, `title`): mirrored to clients in the
-- player attributes TitleRules.ATTR.Owned and ATTR.Equipped when the profile loads and whenever one is earned
-- (`mirror`, called by AccountLevel and Achievements after they add one). RequestEquipTitle wears an owned title
-- (or none); every client draws the equipped one over its player's head (TitleTags).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Profiles = require(script.Parent.Profiles)
local ProfileSchema = require(script.Parent.ProfileSchema)
local RemoteService = require(script.Parent.RemoteService)
local TitleRules = require(ReplicatedStorage.Shared.TitleRules)
local Validate = require(ReplicatedStorage.Shared.Validate)

local Titles = {}

function Titles.mirror(player: Player, data: ProfileSchema.Data)
	-- A title never owned is taken off. One this server's Config doesn't know shows as none but stays saved: a newer
	-- server's title must not be taken off by an older server still running after an update.
	if not table.find(data.titles, data.title) then
		data.title = ""
	end
	player:SetAttribute(TitleRules.ATTR.Owned, TitleRules.encode(data.titles))
	player:SetAttribute(TitleRules.ATTR.Equipped, if TitleRules.text(data.title) then data.title else "")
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
	local options = table.clone(TitleRules.IDS)
	table.insert(options, "")
	RemoteService.listen("RequestEquipTitle", { Validate.oneOf(options) }, function(player, id)
		Titles.equip(player, id :: string)
	end)
end

return Titles

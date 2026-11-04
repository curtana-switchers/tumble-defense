--!strict
-- Each player's cosmetics (CosmeticRules) from their profile (Profiles, `cosmetics`, `equipped`) and their forms'
-- mastery stars and passes: mirrored to clients in the player attributes CosmeticRules.ATTR.Owned and ATTR.Equipped
-- when the profile loads, when the reward track pays one (`mirror`, called by AccountLevel) and whenever their stars
-- (LevelRules.ATTR.Stars) or a pass a cosmetic needs (Products.passAttr, set by Marketplace) change. An equipped cosmetic no longer owned is taken off. RequestEquipCosmetic (lobby only) fills
-- or empties a slot. `skin` and `equipped` read them on the server (the match's weapons, defenses and Core).
-- Studio: ServerStorage.DebugCosmetic (player, slot, id) saves `id` as owned and equips it ("" empties the slot).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local CosmeticRules = require(ReplicatedStorage.Shared.CosmeticRules)
local LevelRules = require(ReplicatedStorage.Shared.LevelRules)
local Products = require(ReplicatedStorage.Shared.Products)
local Profiles = require(script.Parent.Profiles)
local ProfileSchema = require(script.Parent.ProfileSchema)
local RemoteService = require(script.Parent.RemoteService)
local Validate = require(ReplicatedStorage.Shared.Validate)

local Cosmetics = {}

local listeners: { (Player) -> () } = {}

local function starsOf(data: ProfileSchema.Data): { [string]: number }
	local stars = {}
	for form, xp in data.forms do
		stars[form] = (LevelRules.stars(xp))
	end
	return stars
end

-- The passes cosmetics need that `player` owns.
local passKeys: { string } = {}
for _, cosmetic in Config.COSMETICS do
	if cosmetic.pass and not table.find(passKeys, cosmetic.pass) then
		table.insert(passKeys, cosmetic.pass)
	end
end
local function passesOf(player: Player): { string }
	local owned = {}
	for _, key in passKeys do
		if player:GetAttribute(Products.passAttr(key)) == true then
			table.insert(owned, key)
		end
	end
	return owned
end

-- What `player` (with profile `data`) owns now.
function Cosmetics.owned(player: Player, data: ProfileSchema.Data): { string }
	return CosmeticRules.owned(data.cosmetics, starsOf(data), passesOf(player))
end

function Cosmetics.mirror(player: Player, data: ProfileSchema.Data)
	local owned = Cosmetics.owned(player, data)
	local worn = CosmeticRules.clean(data.equipped, owned)
	-- A pass's cosmetic stays saved while the pass lookup (Marketplace) hasn't landed; it's worn once it has.
	local kept = table.clone(worn)
	for slot, id in data.equipped do
		local cosmetic = CosmeticRules.get(id)
		if not kept[slot] and cosmetic and cosmetic.pass and CosmeticRules.slotOf(id) == slot then
			kept[slot] = id
		end
	end
	data.equipped = kept
	player:SetAttribute(CosmeticRules.ATTR.Owned, CosmeticRules.encodeOwned(owned))
	player:SetAttribute(CosmeticRules.ATTR.Equipped, CosmeticRules.encodeEquipped(worn))
	for _, listener in listeners do
		listener(player)
	end
end

-- Puts owned cosmetic `id` in `player`'s `slot` ("" empties it). Returns true when it did.
function Cosmetics.equip(player: Player, slot: string, id: string): boolean
	local data = Profiles.get(player)
	if not data or not CosmeticRules.canEquip(Cosmetics.owned(player, data), slot, id) then
		return false
	end
	if id == "" then
		data.equipped[slot] = nil :: any
	else
		data.equipped[slot] = id
	end
	Cosmetics.mirror(player, data)
	return true
end

-- The cosmetic `player` wears in `slot` (nil for none or no profile).
function Cosmetics.equipped(player: Player, slot: string): string?
	return CosmeticRules.equippedIn(player:GetAttribute(CosmeticRules.ATTR.Equipped), slot)
end

-- The skin `player` has on `form` (nil for none).
function Cosmetics.skin(player: Player, form: string): string?
	return Cosmetics.equipped(player, form)
end

-- Calls `callback(player)` after every mirror (their cosmetics may have changed).
function Cosmetics.onChanged(callback: (Player) -> ())
	table.insert(listeners, callback)
end

-- `allowEquip`: listen for RequestEquipCosmetic (the lobby). Call once, after Profiles.start.
function Cosmetics.start(allowEquip: boolean)
	Profiles.onLoaded(function(player, data)
		Cosmetics.mirror(player, data)
		local function remirror()
			local current = Profiles.get(player)
			if current then
				Cosmetics.mirror(player, current)
			end
		end
		player:GetAttributeChangedSignal(LevelRules.ATTR.Stars):Connect(remirror)
		for _, key in passKeys do
			player:GetAttributeChangedSignal(Products.passAttr(key)):Connect(remirror)
		end
	end)
	if allowEquip then
		local options = table.clone(CosmeticRules.IDS)
		table.insert(options, "")
		RemoteService.listen(
			"RequestEquipCosmetic",
			{ Validate.oneOf(CosmeticRules.SLOTS :: any), Validate.oneOf(options) },
			function(player, slot, id)
				Cosmetics.equip(player, slot :: string, id :: string)
			end
		)
	end
	if RunService:IsStudio() then
		local debug = Instance.new("BindableEvent")
		debug.Name = "DebugCosmetic"
		debug.Event:Connect(function(player: unknown, slot: unknown, id: unknown)
			if typeof(player) ~= "Instance" or not player:IsA("Player") or type(slot) ~= "string" then
				return
			end
			local data = Profiles.get(player)
			if data and type(id) == "string" and CosmeticRules.get(id) and not table.find(data.cosmetics, id) then
				table.insert(data.cosmetics, id)
			end
			Cosmetics.equip(player, slot, if type(id) == "string" then id else "")
		end)
		debug.Parent = ServerStorage
	end
end

return Cosmetics

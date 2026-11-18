--!strict
-- Each player's cosmetics (CosmeticRules) from their profile (Profiles, `cosmetics`, `equipped`, `achievements`,
-- lifetime kills) and their forms' mastery stars and passes: mirrored to clients in the player attributes
-- CosmeticRules.ATTR.Owned and ATTR.Equipped when the profile loads, when the reward track pays one or a run is
-- banked (`mirror`, called by AccountLevel and ProgressService), when a Shop product is bought, and whenever their
-- stars (LevelRules.ATTR.Stars) or a pass a cosmetic needs (Products.passAttr, set by Marketplace) change. An
-- equipped cosmetic no longer owned is taken off. RequestEquipCosmetic (lobby only) fills or empties a slot;
-- RequestBuyCosmetic (lobby only) prompts a theme product (CosmeticRules.PRODUCTS) not fully owned, granted into
-- `cosmetics`. `skin` and `equipped` read them on the server (the match's weapons, defenses and Core).
-- Testers' cheat mode (TestTools) wears cosmetics for the session over them (`try`): mirrored, never saved.
-- Studio: ServerStorage.DebugCosmetic (player, slot, id) saves `id` as owned and equips it ("" empties the slot).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local CosmeticRules = require(ReplicatedStorage.Shared.CosmeticRules)
local LevelRules = require(ReplicatedStorage.Shared.LevelRules)
local Marketplace = require(script.Parent.Marketplace)
local Products = require(ReplicatedStorage.Shared.Products)
local Profiles = require(script.Parent.Profiles)
local ProfileSchema = require(script.Parent.ProfileSchema)
local RemoteService = require(script.Parent.RemoteService)
local Validate = require(ReplicatedStorage.Shared.Validate)

local Cosmetics = {}

local listeners: { (Player) -> () } = {}
-- Cheat mode's session cosmetics (`try`): shown as owned (emotes go on the wheel) and worn over the saved ones.
type Trial = { owned: { string }, worn: { [string]: string } }
local trials: { [Player]: Trial } = {}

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

-- Each form's lifetime kills (Champion skins; CosmeticRules.championCount).
local function killsOf(data: ProfileSchema.Data): { [string]: number }
	local kills = {}
	for form, record in data.lifetime.forms do
		kills[form] = CosmeticRules.championCount(form, record)
	end
	return kills
end

-- What `player` (with profile `data`) owns now.
function Cosmetics.owned(player: Player, data: ProfileSchema.Data): { string }
	return CosmeticRules.owned(data.cosmetics, {
		stars = starsOf(data),
		kills = killsOf(data),
		achievements = data.achievements,
		passes = passesOf(player),
	})
end

-- Saves theme product `key`'s cosmetics as `player`'s (Marketplace handler). False without a profile.
local function grantProduct(player: Player, key: string): boolean
	local data = Profiles.get(player)
	if not data then
		return false
	end
	for _, id in CosmeticRules.productItems(key) do
		if not table.find(data.cosmetics, id) then
			table.insert(data.cosmetics, id)
		end
	end
	Cosmetics.mirror(player, data)
	return true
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
	local trial = trials[player]
	if trial then
		owned = table.clone(owned)
		for _, id in trial.owned do
			if not table.find(owned, id) then
				table.insert(owned, id)
			end
		end
		worn = table.clone(worn)
		for slot, id in trial.worn do
			worn[slot] = id
		end
	end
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

-- Testers' cheat mode: `player` wears cosmetics `ids` (known CosmeticIds) for this session, owned or not, on top
-- of earlier tries; emotes go on the wheel. Nothing is saved. nil goes back to what they own and wear.
function Cosmetics.try(player: Player, ids: { string }?)
	local data = Profiles.get(player)
	if not ids then
		trials[player] = nil
	else
		local trial = trials[player] or { owned = {}, worn = {} }
		trials[player] = trial
		for _, id in ids do
			if CosmeticRules.get(id) and not table.find(trial.owned, id) then
				table.insert(trial.owned, id)
			end
			local slot = CosmeticRules.slotOf(id)
			if slot then
				trial.worn[slot] = id
			end
		end
	end
	if data then
		Cosmetics.mirror(player, data)
	end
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

-- `allowEquip`: listen for RequestEquipCosmetic and RequestBuyCosmetic (the lobby). Theme products are granted in
-- both places (a receipt Roblox retries may land in either). Call once, after Profiles.start.
function Cosmetics.start(allowEquip: boolean)
	for _, key in CosmeticRules.PRODUCTS do
		Marketplace.onPurchase(key, function(player)
			return grantProduct(player, key)
		end)
	end
	-- Players whose remirror listeners are connected: a cheat mode copy put on or off reruns onLoaded.
	local listening: { [Player]: true } = {}
	Players.PlayerRemoving:Connect(function(player)
		trials[player] = nil
		listening[player] = nil
	end)
	Profiles.onLoaded(function(player, data)
		Cosmetics.mirror(player, data)
		if listening[player] or player.Parent ~= Players then
			return
		end
		listening[player] = true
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
		RemoteService.listen(
			"RequestBuyCosmetic",
			{ Validate.oneOf(CosmeticRules.PRODUCTS :: any) },
			function(player, key)
				local data = Profiles.get(player)
				if not data or Marketplace.pending(key :: string, player) then
					return
				end
				local have, total = CosmeticRules.productCount(Cosmetics.owned(player, data), key :: string)
				if have < total then
					Marketplace.prompt(player, key :: string)
				end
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

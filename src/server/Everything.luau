--!strict
-- Unlock Everything (EverythingRules, Config.UNLOCK_EVERYTHING; 0.10.21.0): three developer products, one per tier.
-- Any of their receipts (granted in both places: a receipt Roblox retries may land in either) saves the profile's
-- `everything` flag, grants every launch cosmetic into `cosmetics` and tells Marketplace (grantEverything), whose
-- pass attributes re-mirror the forms (Unlocks), maps (MapProgress), the Tumble Pass's paid tiers and cosmetics.
-- Mirrored in the player attribute EverythingRules.ATTR; a loading profile with the flag gets any launch cosmetic it
-- lacks (a form added since gets its launch theme skins). In the lobby, RequestBuyEverything prompts the tier
-- EverythingRules.offer picks from the player's mirrored attributes, as the Shop shows it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Analytics = require(script.Parent.Analytics)
local Cosmetics = require(script.Parent.Cosmetics)
local EverythingRules = require(ReplicatedStorage.Shared.EverythingRules)
local Marketplace = require(script.Parent.Marketplace)
local Products = require(ReplicatedStorage.Shared.Products)
local Profiles = require(script.Parent.Profiles)
local ProfileSchema = require(script.Parent.ProfileSchema)
local RemoteService = require(script.Parent.RemoteService)

local Everything = {}

-- Adds every launch cosmetic `data` lacks. True when one was added.
local function topUp(data: ProfileSchema.Data): boolean
	local added = false
	for _, id in EverythingRules.cosmetics() do
		if not table.find(data.cosmetics, id) then
			table.insert(data.cosmetics, id)
			added = true
		end
	end
	return added
end

local function mirror(player: Player, data: ProfileSchema.Data)
	player:SetAttribute(EverythingRules.ATTR, data.everything)
end

-- Marketplace handler for tier `key`: saves the flag and the cosmetics. False without a profile. Granted only for the
-- tier the player was offered (`everythingAsked`) or a dearer one (PRODUCTS is dearest first): a cheaper tier
-- prompted some other way, which only the client can, or a second purchase is taken and grants nothing.
local function grant(player: Player, key: string): boolean
	local data = Profiles.get(player)
	if not data then
		return false
	end
	local asked = table.find(EverythingRules.PRODUCTS, data.everythingAsked)
	local bought = table.find(EverythingRules.PRODUCTS, key)
	if data.everything or not asked or not bought or bought > asked then
		warn(
			`[Everything] {player.Name}'s {key} grants nothing (asked "{data.everythingAsked}", owned {data.everything})`
		)
		return true
	end
	data.everythingAsked = ""
	data.everything = true
	topUp(data)
	Cosmetics.mirror(player, data)
	mirror(player, data)
	Marketplace.grantEverything(player)
	Analytics.event(player, "EverythingBought", 1)
	return true
end

-- `lobby`: listen for RequestBuyEverything. Call once per place, after Profiles.start and Cosmetics.start.
function Everything.start(lobby: boolean)
	for _, key in EverythingRules.PRODUCTS do
		Marketplace.onPurchase(key, function(player)
			return grant(player, key)
		end)
	end
	-- Closed unbought: no tier is offered any more (bought, the receipt clears it).
	Marketplace.onProductClosed(function(player, key, purchased)
		local data = Profiles.get(player)
		if data and not purchased and data.everythingAsked == key then
			data.everythingAsked = ""
		end
	end)
	Profiles.onLoaded(function(player, data)
		if data.everything and topUp(data) then
			Cosmetics.mirror(player, data)
		end
		mirror(player, data)
	end)
	if not lobby then
		return
	end
	RemoteService.listen("RequestBuyEverything", {}, function(player)
		local data = Profiles.get(player)
		if not data or data.everything then
			return
		end
		for _, key in EverythingRules.PRODUCTS do
			if Marketplace.pending(key, player) or Marketplace.awaitingReceipt(key, player) then
				return
			end
		end
		-- The tier follows the passes owned: not until each lookup is over, or a slow one would ask the full price.
		for _, pass in EverythingRules.PASSES do
			if not Marketplace.passSettled(player, pass) then
				return
			end
		end
		local key = EverythingRules.offer(EverythingRules.holdings(player:GetAttributes()), function(product)
			return Products.price("Product", product)
		end)
		if key then
			local before = data.everythingAsked
			data.everythingAsked = key
			if not Marketplace.prompt(player, key) then
				data.everythingAsked = before
			end
		end
	end)
end

return Everything

--!strict
-- The Shop's Cog Shelf (C1, user 2026-11-16; Config.COG_SHELF, Config.TITLE_LOOKS; hidden since 0.10.19.0 while
-- Config.COG_SHELF.on is false: nothing has a Cog price, so COG_ITEMS is empty): RequestBuyShelf buys one
-- Cog-priced cosmetic (CosmeticRules.COG_ITEMS) not yet owned for its Cogs (AccountLevel.spendCogs), saves it in
-- the profile's `cosmetics` and `cogBought` (the release wipe drops it) and wears it at once (Cosmetics.equip). The shelf's Robux title effects go through
-- RequestBuyCosmetic (Common.Cosmetics). Lobby only: call once, after Profiles.start and Cosmetics.start.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AccountLevel = require(script.Parent.AccountLevel)
local Config = require(ReplicatedStorage.Shared.Config)
local CosmeticRules = require(ReplicatedStorage.Shared.CosmeticRules)
local Cosmetics = require(script.Parent.Cosmetics)
local Profiles = require(script.Parent.Profiles)
local RemoteService = require(script.Parent.RemoteService)
local Validate = require(ReplicatedStorage.Shared.Validate)

local CogShelf = {}

-- Buys shelf cosmetic `id` for `player`. Returns true when it did.
function CogShelf.buy(player: Player, id: string): boolean
	local data = Profiles.get(player)
	if not data or CosmeticRules.shelfProblem(id, Cosmetics.owned(player, data), data.cogs) then
		return false
	end
	if not AccountLevel.spendCogs(player, Config.COSMETICS[id].cogs :: number, `Cosmetic:{id}`) then
		return false
	end
	if not table.find(data.cosmetics, id) then
		table.insert(data.cosmetics, id)
	end
	if not table.find(data.cogBought, id) then
		table.insert(data.cogBought, id)
	end
	Cosmetics.mirror(player, data)
	local slot = CosmeticRules.slotOf(id)
	if slot then
		Cosmetics.equip(player, slot, id)
	end
	return true
end

function CogShelf.start()
	RemoteService.listen("RequestBuyShelf", { Validate.oneOf(CosmeticRules.COG_ITEMS :: any) }, function(player, id)
		CogShelf.buy(player, id :: string)
	end)
end

return CogShelf

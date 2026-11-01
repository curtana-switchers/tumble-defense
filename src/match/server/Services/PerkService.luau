--!strict
-- Each match player's perks for the run (PerkRules) and the team's Dares. After a won round MatchService opens
-- the Perk phase and `deal`s every player Config.PERK_CARDS cards that fit their loadout (no two players get
-- the same Dare in one round); RequestPickPerk takes one, and `finish` takes a random one for anyone who
-- didn't. A Boon applies at once (a permanent BuffService buff, or coins), a Dare joins the team's list
-- (`dareSpawn`, `dareReward`), a weapon thread changes attacks (`threads`, WeaponService) and a Specialization
-- every one of the player's defenses of that form (`specs`, `onSpecs` for DefenseService).
-- Clients read the Perks, PerkOffers and PerkPicked player attributes and MatchState's Dares (PerkRules.ATTR).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Analytics = require(ServerScriptService.Common.Analytics)
local BuffService = require(script.Parent.BuffService)
local Config = require(ReplicatedStorage.Shared.Config)
local EconomyService = require(script.Parent.EconomyService)
local PerkRules = require(ReplicatedStorage.Shared.PerkRules)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local Types = require(ReplicatedStorage.Shared.Types)
local Validate = require(ReplicatedStorage.Shared.Validate)

local ATTR = PerkRules.ATTR

type Holder = { set: Types.PerkSet, offers: { Types.PerkCard }, picked: boolean }

-- The player's weapon and trap forms (LoadoutService, WeaponService), and the match's round for analytics.
export type Loadout = (Player) -> (Types.WeaponId?, { Types.DefenseId })

local PerkService = {}

local holders: { [Player]: Holder } = {}
local dares: { Types.PerkId } = {}
local random = Random.new()
local state: Instance
local loadoutOf: Loadout
local roundOf: () -> number
local specsListener: ((player: Player, form: Types.DefenseId) -> ())?

local function show(player: Player, holder: Holder)
	player:SetAttribute(ATTR.Perks, PerkRules.encodeSet(holder.set))
	player:SetAttribute(ATTR.PerkOffers, if #holder.offers > 0 then PerkRules.encodeCards(holder.offers) else nil)
	player:SetAttribute(ATTR.PerkPicked, if holder.picked then true else nil)
end

function PerkService.add(player: Player)
	if holders[player] then
		return
	end
	local holder = { set = PerkRules.newSet(), offers = {}, picked = false }
	holders[player] = holder
	show(player, holder)
end

function PerkService.remove(player: Player)
	holders[player] = nil
end

-- Takes `card` for `player` if it still fits, applying it. False when it doesn't.
local function take(player: Player, holder: Holder, card: Types.PerkCard): boolean
	local weapon, traps = loadoutOf(player)
	if not weapon or not PerkRules.fits(holder.set, dares, card, weapon, traps) then
		return false
	end
	local stats = Config.PERKS[card.perk]
	if stats.kind == "Dare" then
		table.insert(dares, card.perk)
		state:SetAttribute(ATTR.Dares, table.concat(dares, ","))
	else
		PerkRules.take(holder.set, card)
	end
	if stats.buff then
		BuffService.add(player, `Perk:{card.perk}`, stats.buff.kind, stats.buff.value)
	end
	if stats.coins and stats.kind == "Boon" then
		EconomyService.give(player, stats.coins, `Perk:{card.perk}`)
	end
	holder.picked = true
	holder.offers = {}
	show(player, holder)
	if card.form and specsListener then
		specsListener(player, card.form)
	end
	print(`[PerkService] {player.Name} took {PerkRules.encodeCard(card)}`)
	Analytics.event(player, "PerkPicked", roundOf(), { card.perk :: string })
	return true
end

-- Deals each of `players` their cards for this round. A player with nothing left to take gets none and counts
-- as picked.
function PerkService.deal(players: { Player })
	local dealtDares = {}
	for _, player in players do
		local holder = holders[player]
		if not holder then
			continue
		end
		local weapon, traps = loadoutOf(player)
		holder.offers = if weapon then PerkRules.roll(holder.set, dares, weapon, traps, random, dealtDares) else {}
		holder.picked = #holder.offers == 0
		for _, card in holder.offers do
			if Config.PERKS[card.perk].kind == "Dare" then
				table.insert(dealtDares, card.perk)
			end
		end
		show(player, holder)
	end
end

-- How many of `players` have picked (or had nothing to pick) this round.
function PerkService.pickedCount(players: { Player }): number
	local count = 0
	for _, player in players do
		local holder = holders[player]
		if not holder or holder.picked then
			count += 1
		end
	end
	return count
end

-- Ends the round's picks: anyone who hasn't picked takes a random card of theirs that still fits.
function PerkService.finish(players: { Player })
	for _, player in players do
		local holder = holders[player]
		if not holder then
			continue
		end
		local offers = holder.offers
		while not holder.picked and #offers > 0 do
			local card = table.remove(offers, random:NextInteger(1, #offers)) :: Types.PerkCard
			take(player, holder, card)
		end
		holder.offers = {}
		holder.picked = false
		show(player, holder)
	end
end

-- The weapon threads `player` has that work on `weapon` right now.
function PerkService.threads(player: Player, weapon: Types.WeaponId): { Types.PerkStats }
	local holder = holders[player]
	return if holder then PerkRules.activeThreads(holder.set, weapon) else {}
end

-- `player`'s Specializations on trap form `form`, comma-separated (nil = none), for a defense's Specs.
function PerkService.specs(player: Player, form: Types.DefenseId): string?
	local holder = holders[player]
	local specs = holder and holder.set.specs[form]
	return if specs and #specs > 0 then table.concat(specs, ",") else nil
end

-- Calls `listener` when `player` takes a Specialization for `form`.
function PerkService.onSpecs(listener: (player: Player, form: Types.DefenseId) -> ())
	specsListener = listener
end

-- The armor and aura a spawn gets under the team's Dares (PerkRules.dareSpawn).
function PerkService.dareSpawn(armor: { Types.ArmorId }?, aura: Types.AuraId?): ({ Types.ArmorId }?, Types.AuraId?)
	return PerkRules.dareSpawn(dares, armor, aura, random)
end

-- The coins and score the team's Dares pay for a kill (PerkRules.dareReward).
function PerkService.dareReward(armored: boolean, enchanted: boolean): (number, number)
	return PerkRules.dareReward(dares, armored, enchanted)
end

-- Call once. `matchState` = MatchState (for Dares); `canPick` = the Perk phase is on and the player is in it.
function PerkService.start(
	matchState: Instance,
	loadout: Loadout,
	round: () -> number,
	canPick: (player: Player) -> boolean
)
	state, loadoutOf, roundOf = matchState, loadout, round
	state:SetAttribute(ATTR.Dares, "")
	RemoteService.listen("RequestPickPerk", { Validate.integer(1, Config.PERK_CARDS) }, function(player, index)
		local holder = holders[player]
		local card = holder and holder.offers[index :: number]
		if holder and card and not holder.picked and canPick(player) then
			take(player, holder, card)
		end
	end)
end

return PerkService

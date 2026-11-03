--!strict
-- Each match player's perks for the run (PerkRules) and the team's Dares. After a won round MatchService opens
-- the Perk phase and `deal`s every player Config.PERK_CARDS cards that fit their weapon or a defense form they placed (no two players get
-- the same Dare in one round); RequestPickPerk takes one, and `finish` takes a random one for anyone who
-- didn't. A Boon applies at once (a permanent BuffService buff, or coins), a Dare joins the team's list
-- (`dareSpawn`, `dareReward`), a weapon thread changes attacks (`threads`, WeaponService) and a Specialization
-- every one of the player's defenses of that form (`specs`, `onSpecs` for DefenseService). A Boon whose buff
-- wouldn't raise the player's (Speed Boots beat Spring Step) isn't dealt.
-- Before picking, a player whose policy allows paid random items may buy a PerkReroll (new cards) and a
-- PerkCard (a 4th card) once each per pick (RequestPerkProduct, Marketplace); the first prompt of each adds
-- Config.PERK_PROMPT_BONUS to the pick.
-- Clients read the Perks, PerkOffers, PerkPicked, PerkRerolled and PerkExtra player attributes and MatchState's
-- Dares (PerkRules.ATTR).
-- In Studio, ServerStorage.DebugGivePerk (BindableEvent: player, card text as PerkRules.encodeCard) gives a
-- player a card that fits, outside the Perk phase too, for tests.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Analytics = require(ServerScriptService.Common.Analytics)
local BuffService = require(script.Parent.BuffService)
local Config = require(ReplicatedStorage.Shared.Config)
local EconomyService = require(script.Parent.EconomyService)
local Marketplace = require(ServerScriptService.Common.Marketplace)
local PerkRules = require(ReplicatedStorage.Shared.PerkRules)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local Types = require(ReplicatedStorage.Shared.Types)
local Validate = require(ReplicatedStorage.Shared.Validate)

local ATTR = PerkRules.ATTR

-- `rerolled`/`extra`: bought a PerkReroll/PerkCard this pick; `prompted`: products whose prompt added time.
type Holder = {
	set: Types.PerkSet,
	offers: { Types.PerkCard },
	picked: boolean,
	rerolled: boolean,
	extra: boolean,
	prompted: { [string]: true },
}

-- The products a player may buy at the pick.
local PRODUCTS = { "PerkReroll", "PerkCard" }

-- The player's weapon and placed defense forms (WeaponService, DefenseService.formsOf), and the match's round for analytics.
export type Loadout = (Player) -> (Types.WeaponId?, { Types.DefenseId })

local PerkService = {}

local holders: { [Player]: Holder } = {}
local dares: { Types.PerkId } = {}
local random = Random.new()
local state: Instance
local loadoutOf: Loadout
local roundOf: () -> number
local specsListener: ((player: Player, form: Types.DefenseId) -> ())?
local canPickNow: (player: Player) -> boolean

local function show(player: Player, holder: Holder)
	player:SetAttribute(ATTR.Perks, PerkRules.encodeSet(holder.set))
	player:SetAttribute(ATTR.PerkOffers, if #holder.offers > 0 then PerkRules.encodeCards(holder.offers) else nil)
	player:SetAttribute(ATTR.PerkPicked, if holder.picked then true else nil)
	player:SetAttribute(ATTR.PerkRerolled, if holder.rerolled then true else nil)
	player:SetAttribute(ATTR.PerkExtra, if holder.extra then true else nil)
end

-- Gives `player` no perks yet, or `set`, the ones they had before (rejoining).
function PerkService.add(player: Player, set: Types.PerkSet?)
	if holders[player] then
		return
	end
	-- Joining mid-pick: no cards this round, so they count as picked (`deal` and `finish` reset it).
	local holder =
		{ set = set or PerkRules.newSet(), offers = {}, picked = true, rerolled = false, extra = false, prompted = {} }
	holders[player] = holder
	show(player, holder)
end

function PerkService.remove(player: Player)
	holders[player] = nil
end

-- `player`'s perks for the run, or nil when they have none.
function PerkService.setOf(player: Player): Types.PerkSet?
	local holder = holders[player]
	return holder and holder.set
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

-- Perks not to deal `player`: Dares in a teammate's hand, Boons their buffs already match, and with `hand`,
-- the perks in their own hand.
local function skipFor(player: Player, hand: boolean): { Types.PerkId }
	local skip = {}
	for other, holder in holders do
		for _, card in holder.offers do
			if if other == player then hand else Config.PERKS[card.perk].kind == "Dare" then
				table.insert(skip, card.perk)
			end
		end
	end
	for _, perk in PerkRules.IDS do
		local stats = Config.PERKS[perk]
		if
			stats.kind == "Boon"
			and stats.buff
			and BuffService.strongest(player, stats.buff.kind) >= stats.buff.value
		then
			table.insert(skip, perk)
		end
	end
	return skip
end

-- Up to `count` new cards for `player`, avoiding their hand with `hand` (rerolling or dealing a fourth).
local function rollFor(player: Player, holder: Holder, hand: boolean, count: number?): { Types.PerkCard }
	local weapon, traps = loadoutOf(player)
	if not weapon then
		return {}
	end
	return PerkRules.roll(holder.set, dares, weapon, traps, random, skipFor(player, hand), count)
end

-- Deals each of `players` their cards for this round. A player with nothing left to take gets none and counts
-- as picked.
function PerkService.deal(players: { Player })
	for _, holder in holders do
		holder.offers = {}
	end
	for _, player in players do
		local holder = holders[player]
		if not holder then
			continue
		end
		holder.offers = rollFor(player, holder, false)
		holder.picked = #holder.offers == 0
		holder.rerolled, holder.extra, holder.prompted = false, false, {}
		show(player, holder)
	end
end

-- Whether `player` may buy perk product `product` now: picking with cards in hand, not bought yet this pick,
-- and for a PerkCard, a fourth card left to deal.
local function canBuy(player: Player, holder: Holder, product: string): boolean
	if holder.picked or #holder.offers == 0 or not canPickNow(player) then
		return false
	elseif product == "PerkReroll" then
		return not holder.rerolled
	end
	return not holder.extra and #rollFor(player, holder, true, 1) > 0
end

-- Whether anyone has a perk product prompt open (or a bought one not granted yet), so the pick waits.
function PerkService.buying(): boolean
	for _, product in PRODUCTS do
		if Marketplace.pending(product) then
			return true
		end
	end
	return false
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
		holder.rerolled, holder.extra = false, false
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

-- The armor, aura, Elite flag and boost a spawn gets under the team's Dares (PerkRules.dareSpawn).
function PerkService.dareSpawn(
	armor: { Types.ArmorId }?,
	aura: Types.AuraId?,
	elite: boolean?
): ({ Types.ArmorId }?, Types.AuraId?, boolean?, Types.DareBoost)
	return PerkRules.dareSpawn(dares, armor, aura, elite, random)
end

-- How many more copies of a spawn the team's Dares bring (PerkRules.dareExtra).
function PerkService.dareExtra(): number
	return PerkRules.dareExtra(dares, random)
end

-- The coins the team's Dares pay each player for a cleared wave (PerkRules.dareWaveCoins).
function PerkService.dareWaveCoins(): number
	return PerkRules.dareWaveCoins(dares)
end

-- The coins and score the team's Dares pay for a kill (PerkRules.dareReward).
function PerkService.dareReward(armored: boolean, enchanted: boolean, elite: boolean): (number, number)
	return PerkRules.dareReward(dares, armored, enchanted, elite)
end

-- Call once. `matchState` = MatchState (for Dares); `canPick` = the Perk phase is on and the player is in it;
-- `extend(seconds)` gives the pick more time.
function PerkService.start(
	matchState: Instance,
	loadout: Loadout,
	round: () -> number,
	canPick: (player: Player) -> boolean,
	extend: (seconds: number) -> ()
)
	state, loadoutOf, roundOf, canPickNow = matchState, loadout, round, canPick
	state:SetAttribute(ATTR.Dares, "")
	RemoteService.listen("RequestPickPerk", { Validate.integer(1, Config.PERK_CARDS + 1) }, function(player, index)
		local holder = holders[player]
		local card = holder and holder.offers[index :: number]
		-- Not while their own product prompt is open: its receipt would find the pick over.
		local buying = Marketplace.pending("PerkReroll", player) or Marketplace.pending("PerkCard", player)
		if holder and card and not holder.picked and not buying and canPick(player) then
			take(player, holder, card)
		end
	end)

	RemoteService.listen("RequestPerkProduct", { Validate.oneOf(PRODUCTS) }, function(player, product)
		local key = product :: string
		local holder = holders[player]
		if not holder or not canBuy(player, holder, key) or not Marketplace.paidRandomAllowed(player) then
			return
		end
		if Marketplace.prompt(player, key) and not holder.prompted[key] then
			holder.prompted[key] = true
			extend(Config.PERK_PROMPT_BONUS)
		end
	end)

	-- The pick waits for an open prompt (`buying`), so a receipt lands in time; one that still comes late (or
	-- a second one) isn't granted, so Roblox keeps it.
	Marketplace.onPurchase("PerkReroll", function(player)
		local holder = holders[player]
		if not holder or not canBuy(player, holder, "PerkReroll") then
			return false
		end
		local count = #holder.offers
		local cards = rollFor(player, holder, true, count)
		if #cards < count then
			-- Too few other perks left: the old hand's perks may come back.
			cards = rollFor(player, holder, false, count)
		end
		holder.offers, holder.rerolled = cards, true
		show(player, holder)
		return true
	end)

	Marketplace.onPurchase("PerkCard", function(player)
		local holder = holders[player]
		if not holder or not canBuy(player, holder, "PerkCard") then
			return false
		end
		table.insert(holder.offers, rollFor(player, holder, true, 1)[1])
		holder.extra = true
		show(player, holder)
		return true
	end)

	if RunService:IsStudio() then
		local debugGive = Instance.new("BindableEvent")
		debugGive.Name = "DebugGivePerk"
		debugGive.Event:Connect(function(player: unknown, text: unknown)
			if typeof(player) ~= "Instance" or not player:IsA("Player") or typeof(text) ~= "string" then
				return
			end
			local holder, card = holders[player], PerkRules.decodeCard(text)
			if holder and card then
				local picked = holder.picked
				take(player, holder, card)
				holder.picked = picked
				show(player, holder)
			end
		end)
		debugGive.Parent = ServerStorage
	end
end

return PerkService

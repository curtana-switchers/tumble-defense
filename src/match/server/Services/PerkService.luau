--!strict
-- Each match player's perks for the run (PerkRules) and the team's Dares. After a won round MatchService opens
-- the Perk phase and `deal`s every player Config.PERK_CARDS threads that fit their weapon or a defense form they placed
-- (filled up from loadout-bar forms not placed yet, then Coin Purse: PerkRules.hand), each card with a random Dare on
-- its back (so a player is offered six things; a Dare stacks up to Config.DARE_STACKS times per team); RequestPickPerk chooses one side of one
-- card (again to change it), and `finish` takes each choice, a random thread for anyone who didn't (never a Dare), or
-- that card's thread when teammates filled that Dare's stacks first. A player's own Common applies at once (a permanent
-- BuffService buff, or coins), a Dare joins the team's list (`dareSpawn`, `dareReward`), a weapon thread changes attacks
-- (`threads`, WeaponService) and a trap thread every one of the player's defenses of that form (`specs`, `onSpecs` for
-- DefenseService). One of the player's own Commons whose buff wouldn't raise theirs (Speed Boots beat Spring Step) isn't dealt,
-- nor a thread that needs something nobody has yet: a status source, a knock, a Hut on its contract (PerkRules.unmet).
-- No perk rerolls or extra cards are sold (2026-11-04 review).
-- Clients read the Perks, PerkOffers and PerkPicked player attributes and MatchState's
-- Dares (PerkRules.ATTR).
-- In Studio, ServerStorage.DebugGivePerk (BindableEvent: player, card text as PerkRules.encodeCard) gives a
-- player a card that fits, outside the Perk phase too, and DebugDealPerks (player) deals them a hand now, for tests.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Analytics = require(ServerScriptService.Common.Analytics)
local BuffService = require(script.Parent.BuffService)
local Config = require(ReplicatedStorage.Shared.Config)
local EconomyService = require(script.Parent.EconomyService)
local PerkRules = require(ReplicatedStorage.Shared.PerkRules)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local TestRules = require(ReplicatedStorage.Shared.TestRules)
local Types = require(ReplicatedStorage.Shared.Types)
local Validate = require(ReplicatedStorage.Shared.Validate)

local ATTR = PerkRules.ATTR

type Holder = {
	set: Types.PerkSet,
	-- The threads on the cards' fronts, and the Dare on the back of each (fewer once Dares run out).
	offers: { Types.PerkCard },
	backs: { Types.PerkCard },
	picked: boolean,
	-- The card chosen so far and whether its back (Dare): taken by `finish`, so it can be changed until then.
	choice: number?,
	choiceBack: boolean,
	-- The trap forms the cards were dealt for: a card stays takeable if its form left the loadout since (a rental
	-- into its slot, its last trap sold).
	forms: { Types.DefenseId },
}

-- The player's weapon, placed defense forms (WeaponService, DefenseService.formsOf), loadout-bar forms
-- (LoadoutService.slotsOf) and the contracts their placed Huts are on (DefenseService.contractsOf); the match's
-- round for analytics.
export type Loadout = (Player) -> (Types.WeaponId?, { Types.DefenseId }, { Types.DefenseId }, { Types.ContractId })

local PerkService = {}

local holders: { [Player]: Holder } = {}
local dares: { Types.PerkId } = {}
-- The stage's Dares, always on (Config.STAGES `dares`): their risk and score, no coins (user 2026-11-12).
local stageDares: { Types.PerkId } = {}
local random = Random.new()
-- The only perks dealt (the tutorial match: Config.TUTORIAL_MATCH.perks), or nil for all.
local pool: { Types.PerkId }? = nil
-- Cards every hand starts with while they fit (`feature`), or nil.
local featured: { Types.PerkCard }? = nil
local state: Instance
local loadoutOf: Loadout
local roundOf: () -> number
local specsListener: ((player: Player, form: Types.DefenseId) -> ())?
local dealtListener: ((player: Player, cards: { Types.PerkCard }) -> ())?
-- Players who may use the Threads tab without cheat mode (the Testing Range, the Practice Yard: `openThreads`), and
-- the threads each may pick there (the Practice Yard: those their Codex has found), nil for all.
local threadsOpen: ((player: Player) -> boolean)?
local threadUsable: ((player: Player, perk: Types.PerkId) -> boolean)?

local function show(player: Player, holder: Holder)
	player:SetAttribute(ATTR.Perks, PerkRules.encodeSet(holder.set))
	player:SetAttribute(
		ATTR.PerkBacks,
		if #holder.offers > 0 then PerkRules.encodeBacks(holder.backs, #holder.offers) else nil
	)
	player:SetAttribute(ATTR.PerkOffers, if #holder.offers > 0 then PerkRules.encodeCards(holder.offers) else nil)
	player:SetAttribute(ATTR.PerkPicked, if holder.picked then true else nil)
	local choice = if holder.picked then holder.choice else nil
	player:SetAttribute(ATTR.PerkChoice, if choice then (if holder.choiceBack then -choice else choice) else nil)
end

-- Gives `player` no perks yet, or `set`, the ones they had before (rejoining).
function PerkService.add(player: Player, set: Types.PerkSet?)
	if holders[player] then
		return
	end
	-- Joining mid-pick: no cards this round, so they count as picked (`deal` and `finish` reset it).
	local holder: Holder =
		{ set = set or PerkRules.newSet(), offers = {}, backs = {}, picked = true, choiceBack = false, forms = {} }
	holders[player] = holder
	show(player, holder)
end

function PerkService.remove(player: Player)
	holders[player] = nil
end

-- Lends `player` weapon threads `threads` (no form; replacing the ones they had), shown like picked ones; {} takes
-- them back (the tutorial hook's top-tier Maul).
function PerkService.lendThreads(player: Player, threads: { Types.PerkId })
	local holder = holders[player]
	if holder then
		holder.set.threads = table.clone(threads)
		show(player, holder)
	end
end

-- `player`'s perks for the run, or nil when they have none.
function PerkService.setOf(player: Player): Types.PerkSet?
	local holder = holders[player]
	return holder and holder.set
end

-- Takes `card` for `player` if it still fits, applying it. False when it doesn't.
-- The forms `player` can take trap threads for: placed ones and the rest of their loadout bar.
local function formsFor(placed: { Types.DefenseId }, bar: { Types.DefenseId }): { Types.DefenseId }
	local forms = table.clone(placed)
	for _, form in bar do
		if not table.find(forms, form) then
			table.insert(forms, form)
		end
	end
	return forms
end

local function take(player: Player, holder: Holder, card: Types.PerkCard): boolean
	local weapon, placed, bar = loadoutOf(player)
	local forms = formsFor(formsFor(placed, bar), holder.forms)
	if not weapon or not PerkRules.fits(holder.set, dares, card, weapon, forms) then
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
		local buff = PerkRules.stepped(card.perk, PerkRules.heldStep(holder.set, card)).buff or stats.buff
		BuffService.add(player, `Perk:{card.perk}`, buff.kind, buff.value)
	end
	if stats.coins and stats.applies == "You" then
		EconomyService.give(player, stats.coins, `Perk:{card.perk}`)
	end
	holder.picked = true
	holder.offers, holder.backs = {}, {}
	show(player, holder)
	if card.form and specsListener then
		specsListener(player, card.form)
	end
	local step = if PerkRules.maxStep(card.perk) > 1
		then ` {PerkRules.numeral(PerkRules.heldStep(holder.set, card))}`
		else ""
	print(`[PerkService] {player.Name} took {PerkRules.encodeCard(card)}{step}`)
	Analytics.event(player, "PerkPicked", roundOf(), { card.perk :: string, stats.kind :: string })
	return true
end

-- Perks not to deal `player` (holding `set`): their own Commons whose buffs at the next step they already match (among
-- buffs they wouldn't stack with: ModifierRules.groupOf "Other").
local function skipFor(player: Player, set: Types.PerkSet): { Types.PerkId }
	local skip = {}
	for _, perk in PerkRules.IDS do
		local stats = Config.PERKS[perk]
		local buff = if stats.applies == "You" and stats.buff
			then PerkRules.stepped(perk, PerkRules.nextStep(set, { perk = perk })).buff
			else nil
		if buff and BuffService.strongest(player, buff.kind, "Other") >= buff.value then
			table.insert(skip, perk)
		end
	end
	return skip
end

-- The threads that would do nothing for `player` yet (PerkRules.unmet): a status or knock no one on the team has a
-- source for (every player's weapon, placed forms, Huts' contracts and taken threads), or a contract none of
-- `contracts` (the player's Huts) is on.
local function unmet(contracts: { Types.ContractId }): { Types.PerkId }
	local weapons, forms, perks = {}, {}, {}
	local teamContracts: { Types.ContractId } = {}
	for teammate, holder in holders do
		local weapon, placed, _, huts = loadoutOf(teammate)
		if weapon then
			table.insert(weapons, weapon)
		end
		table.move(placed, 1, #placed, #forms + 1, forms)
		for _, contract in huts do
			table.insert(teamContracts, contract)
		end
		local set = holder.set
		table.move(set.threads, 1, #set.threads, #perks + 1, perks)
		table.move(set.boons, 1, #set.boons, #perks + 1, perks)
		for _, specs in set.specs do
			table.move(specs, 1, #specs, #perks + 1, perks)
		end
	end
	local sources, knocks = PerkRules.teamStatuses(weapons, forms, perks, teamContracts)
	return PerkRules.unmet(sources, knocks, contracts)
end

-- New threads for `player`, and the Dares for their backs.
local function rollFor(player: Player, holder: Holder): ({ Types.PerkCard }, { Types.PerkCard })
	local weapon, placed, bar, contracts = loadoutOf(player)
	if not weapon then
		return {}, {}
	end
	local skip = skipFor(player, holder.set)
	local useless = unmet(contracts)
	table.move(useless, 1, #useless, #skip + 1, skip)
	if pool then
		for _, perk in PerkRules.IDS do
			if not table.find(pool, perk) then
				table.insert(skip, perk)
			end
		end
	end
	holder.forms = formsFor(placed, bar)
	local offers = PerkRules.hand(holder.set, dares, weapon, placed, bar, random, skip)
	-- The featured cards that fit lead the hand, in order; the rolled ones fill what's left.
	if featured then
		local hand: { Types.PerkCard } = {}
		local taken: { [Types.PerkId]: true } = {}
		for _, card in featured do
			if #hand < Config.PERK_CARDS and PerkRules.fits(holder.set, dares, card, weapon, placed) then
				table.insert(hand, table.clone(card))
				taken[card.perk] = true
			end
		end
		for _, card in offers do
			if #hand < Config.PERK_CARDS and not taken[card.perk] then
				table.insert(hand, card)
				taken[card.perk] = true
			end
		end
		offers = hand
	end
	return offers, PerkRules.rollDares(dares, random, skip, #offers)
end

-- Deals only perks in `perks` from now on (the tutorial match: safe, plain choices). Call before the first deal.
function PerkService.curate(perks: { Types.PerkId })
	pool = perks
end

-- Every hand dealt from now on starts with `cards`, in order, those that fit (the tutorial: a thread for each trap
-- placed, so any pick teaches threads); nil stops.
function PerkService.feature(cards: { Types.PerkCard }?)
	featured = cards
end

-- Deals each of `players` their cards for this round (a Dare can sit on more than one player's card; the first to
-- take it while it has a free stack gets it). A player with nothing left to take gets none and counts
-- as picked.
function PerkService.deal(players: { Player })
	for _, holder in holders do
		holder.offers, holder.backs = {}, {}
	end
	for _, player in players do
		local holder = holders[player]
		if not holder then
			continue
		end
		holder.offers, holder.backs = rollFor(player, holder)
		holder.picked = #holder.offers == 0
		holder.choice, holder.choiceBack = nil, false
		show(player, holder)
		if dealtListener then
			dealtListener(player, holder.offers)
		end
	end
end

-- The party timer ran out: anyone who hasn't picked gets a random thread of theirs as their choice (never a Dare),
-- shown on their cards so they can still change it in the lock-in countdown (user 2026-11-11).
function PerkService.autoPick(players: { Player })
	for _, player in players do
		local holder = holders[player]
		if holder and not holder.picked and #holder.offers > 0 then
			holder.choice, holder.choiceBack, holder.picked = random:NextInteger(1, #holder.offers), false, true
			show(player, holder)
		end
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

-- Ends the round's picks: each player takes the card they chose (`autoPick` chose for the late ones), anyone who didn't (or whose choice no longer fits) a
-- random thread of theirs that still fits (never a Dare). A chosen Dare whose stacks teammates filled first falls back
-- to that card's thread.
function PerkService.finish(players: { Player })
	for _, player in players do
		local holder = holders[player]
		if not holder then
			continue
		end
		local offers = holder.offers
		local index = holder.choice
		local front = index and offers[index]
		local back = if index and holder.choiceBack then holder.backs[index] else nil
		holder.choice, holder.choiceBack = nil, false
		local done = back ~= nil and take(player, holder, back)
		if not done and front then
			done = take(player, holder, front)
		end
		while not done and #offers > 0 do
			local card = table.remove(offers, random:NextInteger(1, #offers)) :: Types.PerkCard
			done = take(player, holder, card)
		end
		holder.offers, holder.backs = {}, {}
		holder.picked = false
		show(player, holder)
	end
end

-- The weapon threads `player` has that work on `weapon` right now.
function PerkService.threads(player: Player, weapon: Types.WeaponId): { Types.PerkStats }
	local holder = holders[player]
	return if holder then PerkRules.activeThreads(holder.set, weapon) else {}
end

-- `player`'s threads on trap form `form`, comma-separated (nil = none), for a defense's Specs.
function PerkService.specs(player: Player, form: Types.DefenseId): string?
	local holder = holders[player]
	local specs = holder and holder.set.specs[form]
	return if specs and #specs > 0 then table.concat(specs, ",") else nil
end

-- The Testing Range and the Practice Yard: players `allowed` says are in it add and remove threads and Boons freely
-- (RequestRangePerk; RequestClearPerks takes them all off), those `usable` allows (nil: any) for their weapon and
-- loadout forms.
function PerkService.openThreads(
	allowed: (player: Player) -> boolean,
	usable: ((player: Player, perk: Types.PerkId) -> boolean)?
)
	threadsOpen, threadUsable = allowed, usable
end

-- Calls `listener` with the threads on the cards' fronts each time `player` is dealt a hand (the Codex finds them).
function PerkService.onDealt(listener: (player: Player, cards: { Types.PerkCard }) -> ())
	dealtListener = listener
end

-- Calls `listener` when `player` takes a thread for `form`.
function PerkService.onSpecs(listener: (player: Player, form: Types.DefenseId) -> ())
	specsListener = listener
end

-- The team's Dares and the stage's together.
local function allDares(): { Types.PerkId }
	if #stageDares == 0 then
		return dares
	end
	return table.move(stageDares, 1, #stageDares, #dares + 1, table.clone(dares))
end

-- Sets the stage's Dares (MatchState StageDares for the HUD).
function PerkService.setStageDares(list: { Types.PerkId })
	stageDares = table.clone(list)
	state:SetAttribute(ATTR.StageDares, if #list > 0 then table.concat(list, ",") else nil)
end

-- The armor, aura, Elite flag and boost a spawn gets under the team's and the stage's Dares (PerkRules.dareSpawn).
function PerkService.dareSpawn(
	armor: { Types.ArmorId }?,
	aura: Types.AuraId?,
	elite: boolean?
): ({ Types.ArmorId }?, Types.AuraId?, boolean?, Types.DareBoost)
	return PerkRules.dareSpawn(allDares(), armor, aura, elite, random)
end

-- How many more copies of a spawn the team's and the stage's Dares bring (PerkRules.dareExtra).
function PerkService.dareExtra(): number
	return PerkRules.dareExtra(allDares(), random)
end

-- The kinds the team's and the stage's Dares bring along with one spawn (PerkRules.dareBrings).
function PerkService.dareBrings(): { Types.EnemyKind }
	return PerkRules.dareBrings(allDares(), random)
end

-- The coins the team's Dares pay each player for a cleared wave (PerkRules.dareWaveCoins).
function PerkService.dareWaveCoins(): number
	return PerkRules.dareWaveCoins(dares)
end

-- The coins and score the team's Dares pay for a kill, the coins by the stage's `killPay`, plus the stage's Dares'
-- score (PerkRules.dareReward).
function PerkService.dareReward(
	armored: boolean,
	enchanted: boolean,
	elite: boolean,
	kind: Types.EnemyKind,
	killPay: number
): (number, number)
	local coins, score = PerkRules.dareReward(dares, armored, enchanted, elite, kind, killPay)
	local _, stageScore = PerkRules.dareReward(stageDares, armored, enchanted, elite, kind)
	return coins, score + stageScore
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
	-- A card and which side of it; the back needs a Dare there.
	RemoteService.listen(
		"RequestPickPerk",
		{ Validate.integer(1, Config.PERK_CARDS), Validate.boolean() },
		function(player, index, back)
			local holder = holders[player]
			local card = holder and holder.offers[index :: number]
			if holder and card and canPick(player) and (not back or holder.backs[index :: number] ~= nil) then
				holder.choice, holder.choiceBack, holder.picked = index :: number, back :: boolean, true
				show(player, holder)
			end
		end
	)
	-- The Threads tab (SandboxMenu): cheat mode anywhere, or the Testing Range (`openThreads`).
	local function toggle(player: Player, text: unknown)
		local holder, card = holders[player], PerkRules.decodeCard(text :: string)
		local weapon, placed, bar = loadoutOf(player)
		if not holder or not card or not weapon then
			return
		end
		if not TestRules.cheating(player) then
			if not (threadsOpen and threadsOpen(player)) or Config.PERKS[card.perk].kind == "Dare" then
				return
			elseif threadUsable and not threadUsable(player, card.perk) then
				return
			elseif card.form and not table.find(formsFor(placed, bar), card.form) then
				return
			end
		end
		if PerkRules.toggle(holder.set, card, weapon) then
			local stats = Config.PERKS[card.perk]
			if PerkRules.isBoon(card.perk) and stats.buff then
				local step = PerkRules.heldStep(holder.set, card)
				local buff = PerkRules.stepped(card.perk, step).buff
				if step > 0 and buff then
					BuffService.add(player, `Perk:{card.perk}`, buff.kind, buff.value)
				else
					BuffService.remove(player, `Perk:{card.perk}`)
				end
			end
			show(player, holder)
			if card.form and specsListener then
				specsListener(player, card.form)
			end
		end
	end
	RemoteService.listen("RequestRangePerk", { Validate.string(64, 1) }, toggle)
	-- Every thread and Boon off at once (the Practice Yard's Clear all).
	RemoteService.listen("RequestClearPerks", {}, function(player)
		local holder = holders[player]
		if not holder or not (threadsOpen and threadsOpen(player)) then
			return
		end
		for _, perk in holder.set.boons do
			BuffService.remove(player, `Perk:{perk}`)
		end
		local forms: { Types.DefenseId } = {}
		for form in holder.set.specs do
			table.insert(forms, form)
		end
		holder.set = PerkRules.newSet()
		show(player, holder)
		if specsListener then
			for _, form in forms do
				specsListener(player, form)
			end
		end
	end)
	-- Cheat mode (TestRules) only: both handlers check it.
	do
		RemoteService.listen("RequestCheatPerk", { Validate.string(64, 1) }, toggle)
		-- Adds a stack of a team Dare, or takes all of its stacks away when it has Config.DARE_STACKS.
		local dareIds: { string } = {}
		for _, perk in PerkRules.IDS do
			if Config.PERKS[perk].kind == "Dare" then
				table.insert(dareIds, perk)
			end
		end
		RemoteService.listen("RequestCheatDare", { Validate.oneOf(dareIds) }, function(player, perk)
			if not TestRules.cheating(player) then
				return
			end
			local id = perk :: Types.PerkId
			if PerkRules.stacks(dares, id) < Config.DARE_STACKS then
				table.insert(dares, id)
			else
				for at = #dares, 1, -1 do
					if dares[at] == id then
						table.remove(dares, at)
					end
				end
			end
			state:SetAttribute(ATTR.Dares, table.concat(dares, ","))
		end)
	end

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
		-- Deals `player` a hand now, as after a won round (the Codex's thread finds; `finish` isn't called).
		local debugDeal = Instance.new("BindableEvent")
		debugDeal.Name = "DebugDealPerks"
		debugDeal.Event:Connect(function(player: unknown)
			if typeof(player) == "Instance" and player:IsA("Player") then
				PerkService.deal({ player })
			end
		end)
		debugDeal.Parent = ServerStorage
	end
end

return PerkService

--!strict
-- Every RemoteEvent in the game. RemoteService creates them on the server; clients use `get`.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = {}

Remotes.FOLDER_NAME = "Remotes"

-- Client intents are verbs (`RequestPlaceTower`). Add each new remote here.
Remotes.NAMES = table.freeze({
	"RequestSetReady",
	-- (on) Match: ticks or clears the player's Auto Ready (MatchRules.ATTR.AutoReady; off at each run's start).
	"RequestSetAutoReady",
	-- (weaponId) A weapon from the player's pool (any in the Studio sandbox). Lobby: any time. Match: build phase at a
	-- shop stall (anywhere in the sandbox), LoadoutRules.swapCost coins (free in the sandbox).
	"RequestEquipWeapon",
	-- (slot, defenseId) Put a trap from the player's pool in open slot `slot` (LoadoutRules.setTrap). Lobby: any
	-- time. Match: build phase at a stall, LoadoutRules.swapCost coins unless it only trades two slots; in the Studio
	-- sandbox any trap in any slot, free.
	"RequestSetTrap",
	-- (aim: unit Vector3) Attack with the equipped weapon toward `aim` (all its strikes). The server finds the hits.
	"RequestAttack",
	-- (defenseId, grid, x, z, rotation) Build phase: place a defense with its footprint's first cell at (x, z) on
	-- grid `grid` (BuildRules), turned `rotation` quarter turns.
	"RequestPlaceDefense",
	-- (hut, contract) Once, by its owner: the Contract of a placed Gnome Hut (SummonService).
	"RequestSetContract",
	-- (defenseId, grid, x1, z1, x2, z2) Build phase: place a line of a `line` defense from its footprint at (x1, z1)
	-- toward the one at (x2, z2) on grid `grid` (BuildRules.line, edge to edge), each turned along the line. Pieces
	-- that don't fit are skipped.
	"RequestPlaceLine",
	-- (defense: Model in the Defenses folder) Build phase: sell your defense for a refund.
	"RequestSellDefense",
	-- (defense: Model in the Defenses folder) Build phase: buy your defense's next tier (UpgradeRules).
	"RequestUpgradeDefense",
	-- (defense: Model in the Defenses folder) Build or combat phase (in reach): repair your damaged or broken
	-- defense (DefenseRules.repairCost, paid up front; it takes DefenseRules.repairTime).
	"RequestRepairDefense",
	-- (yes) Build or combat phase: vote in the running surrender vote, or start one with yes = true.
	"RequestSurrender",
	-- () Match, any phase: back to the lobby alone; the team plays on (it counts as leaving the run).
	"RequestLeave",
	-- (buy) While the buy-in is on offer: buy = true prompts the BuyIn Robux product (its receipt saves the
	-- team), false declines.
	"RequestBuyIn",
	-- () While the buy-in is on offer: save the team with a Second Chance from the stock, or bought with its Cogs.
	"RequestSecondChance",
	-- (choice) Match, on the end screen: "Lobby" goes back now; "NextStage" (the leader, MatchRules.ATTR.Leader, after
	-- a won run that offers MatchRules.ATTR.NextStage) sends the team to a new match on that stage; "Tutorial" (after
	-- a first lost match, TutorialRules.ATTR.Offer) sends the player to the tutorial match again.
	"RequestEndChoice",
	"RequestTutorial",
	-- (offer, slot) Build phase, at a shop stall: rent shop offer `offer` into loadout slot `slot` for the run
	-- (ShopRules.rentProblem).
	"RequestRentOffer",
	-- (slot) At a shop stall: end the rental in loadout slot `slot` (LoadoutService.discard): the slot goes back to
	-- what it held before the rental, or empty. The rent is not paid back.
	"RequestDiscardRental",
	-- () Build phase, at a shop stall: new offers for ShopRules.rerollCost coins.
	"RequestRerollShop",
	-- (offer) Build phase, at a shop stall: buy shop offer `offer`, a good (ShopRules.goodProblem): a potion or kit
	-- into the tray, the Core Patch on the Core.
	"RequestBuyGood",
	-- (slot) In the match, any phase you fight or build in: use the good in tray slot `slot` (ShopRules.useProblem).
	"RequestUseGood",
	-- (card, back) Perk phase: take card `card` (1 to Config.PERK_CARDS) dealt to you, its Dare if `back` (PerkService).
	"RequestPickPerk",
	-- (moment) Report a moment an offer may show at (OfferRules.MOMENTS); the server decides whether it does.
	"RequestOfferMoment",
	-- (product) Match shop's Robux tab: prompt helper `product` (OfferRules.HELPERS) where the match sells them.
	"RequestBuyHelper",
	-- ("XpBoost" | "PartyXpBoost") Match, once the player's run ended (end screen): prompt that XP Boost product.
	"RequestXpBoost",
	-- (formId) Match, once the player's run ended: Keep It with Cogs, a locked form they used this run
	-- (Common.RobuxUnlocks).
	"RequestKeepIt",
	-- (formId) Prompts the Robux unlock product of a locked form (Common.RobuxUnlocks): in the lobby, at a match
	-- stall that sells unlocks, or as Keep It once the run ended.
	"RequestRobuxUnlock",
	-- (weaponId | "", defenseId | "") Prompts the Starter Pack with these picks (Common.StarterPack, StarterPackRules
	-- .valid): in the lobby, or at a match stall that sells unlocks.
	"RequestStarterPack",
	-- (goodId) Buy one of a stockable good (StockRules.STOCKABLE) into the saved stock for its Cogs (Common.Stock): in
	-- the lobby, or at a match stall.
	"RequestBuyStock",
	-- (crate) Prompt supply crate product `crate` (Config.SUPPLY_CRATES key; Common.Stock), in the lobby or at a stall.
	"RequestBuyCrate",
	-- (goodId) Match, at a shop stall (not the tutorial): take one of a stocked good into a free tray slot
	-- (StockRules.withdrawProblem). It leaves the stock only when used.
	"RequestWithdrawStock",
	-- (slot) Match, at a shop stall: put the stocked good in tray slot `slot` back into the stock.
	"RequestDepositStock",
	-- () Either place: the player gave input lately, so playtime counts (Common.Playtime; sent at most every
	-- PlaytimeRules.ACTIVE_EVERY seconds).
	"RequestPlaytimeActive",
	-- () Either place: claim the next playtime gift that is ready (Common.Playtime).
	"RequestClaimPlaytime",
	-- () Lobby: watch a rewarded ad that doubles the next run's form XP (Common.XpBoosts).
	"RequestAdXpRun",
	-- (box: "Free" | "Ad") Lobby: open today's daily box of that kind; "Ad" shows a rewarded ad first
	-- (Common.DailyBox).
	"RequestOpenBox",
	-- (track: index into Config.DJ.tracks) Lobby, VIPs: the lobby's music for everyone (DjService).
	"RequestDj",
	-- () Lobby: take the VIP party invite waiting for you (QueueService, PartyRules.ATTR.Invite).
	"RequestAcceptInvite",
	-- (what, armor, aura, elite, count, size) Studio sandbox match only (MatchRules.ATTR.Sandbox): spawn `count`
	-- ordinary enemies of kind `what` wearing the `armor` pieces, carrying `aura` ("" = none), Elites if `elite`;
	-- or the boss `what` (a BossId) in `size` ("Mini" or "Full").
	"RequestSandboxSpawn",
	-- (lane, what, armor, aura, elite, size) Test range only (MatchRules.ATTR.Range): lane `lane` (0 = every
	-- lane) walks a dummy of ordinary kind `what` wearing `armor`, carrying `aura` ("" = none), Elite if `elite`,
	-- on repeat ("" = empty it; every lane also drops the strays); a boss `what` in `size` walks it once.
	"RequestRangeDummy",
	-- (lane) Test range: Clear lane: lane `lane` (0 = every lane) emptied as by "" above, and the caller's own
	-- defenses on it removed (RangeRules.laneOf; every lane: all of theirs).
	"RequestRangeClear",
	-- () Test range: clears every lane's readout (walking dummies start over) and the caller's weapon readout.
	"RequestRangeReset",
	-- () Practice Yard, your own lane only: removes everything you built there and sends its enemies again.
	"RequestPracticeReset",
	-- (private) Practice Yard, your own lane only: true = no one else's weapon touches its enemies, false = shared.
	"RequestPracticePrivate",
	-- (kind, pack, armor, aura, elite) Practice Yard, your own lane only: what walks it (a PracticeRules.Spec: a
	-- Config.PRACTICE kind your Codex has found, a pack size, an armor set index, an aura or "", Elite; refused past
	-- Config.PRACTICE.maxEnemies).
	"RequestPracticeEnemies",
	-- (spot) Test range only: moves the caller to the map's station `spot` (RangeRules spot attributes).
	"RequestSandboxGoTo",
	-- (formId) Lobby: unlock a locked weapon or trap for its Cog price (UnlockRules.problem); it joins your
	-- starter pool for good.
	"RequestUnlockForm",
	-- (mapId) Lobby: buy a campaign map for its Cog price (EmblemRules.mapPrice; Common.MapProgress).
	"RequestBuyMap",
	-- (formId, slot?) Match, at a shop stall: buy a locked trap for good, for its Cog price, into the loadout (into
	-- open slot `slot` when given: a shop offer, whose slot the player picked).
	"RequestBuyUnlock",
	-- (titleId) Lobby or match: wear an owned title over your head ("" for none; TitleRules.canEquip).
	"RequestEquipTitle",
	-- (slot, cosmeticId) Lobby: put an owned cosmetic in its slot ("" empties it; CosmeticRules.canEquip).
	"RequestEquipCosmetic",
	-- (productKey) Lobby: the Shop's purchase prompt for a cosmetic product (CosmeticRules.PRODUCTS: a theme's or an
	-- emote) not fully owned.
	"RequestBuyCosmetic",
	-- (cosmeticId) Lobby: buy a Cog Shelf cosmetic (CosmeticRules.COG_ITEMS) not yet owned for its Cogs, and wear it.
	"RequestBuyShelf",
	-- () Lobby: the purchase prompt for the Tumble Pass (Common.TumblePass).
	"RequestBuyTumblePass",
	-- (emoteId) Lobby or match: play an owned emote (Config.EMOTES; "" stops it). Common.Emotes sets the player's
	-- EmoteMoves.ATTR for every client to play it.
	"RequestEmote",
	-- (settingId, option) Lobby or match: change one of your settings (SettingsRules.valid); saved in the profile.
	"RequestSetSetting",
	-- (kind, text, input, screenWidth, screenHeight, clientErrors) Either place: a Settings bug report
	-- (BugReportRules; Common.BugReports). The server answers on the same remote: (true) or (false, reason).
	"RequestBugReport",
	-- () Match: the server answers on the same remote with the match stats (StatsRules.Snapshot).
	"RequestStats",
	-- () The server answers on the same remote with the player's saved stats (LeaderboardRules.Saved): lifetime
	-- record, best run, runs, wins and their last run.
	"RequestLifetimeStats",
	-- (map, stage, board, section) Lobby: the leaderboard shows a "Maps" board (LeaderboardRules.mapBoard); the server
	-- reads it if it hasn't lately and mirrors it in the leaderboard folder's attribute of that key.
	"RequestMapBoard",
	-- (kind, team) Lobby: the leaderboard shows the current Daily or Weekly Challenge's board (Types.ChallengeKind;
	-- true: team, false: solo); read as RequestMapBoard's, into the attribute ChallengeRules.boardKey.
	"RequestChallengeBoard",
	-- (key, online) Lobby: the leaderboard shows board `key` (an attribute name on its folder); `online`: the friends
	-- the client sees online (Player:GetFriendsOnline). The server answers on the same remote (key, rows, friendIds,
	-- loading): the board's entries (LeaderboardRules.encode, unsorted) for the player and the friends it read, those
	-- friends' ids, and whether some are still to read (Common.Leaderboards.friendBests).
	"RequestFriendBests",
	-- (action, userId) Lobby, on a queue pad (PartyRules): Create or Join (the party led by `userId`) a party, Leave
	-- it; its leader only: Size (`userId` = the new size), Friends (`userId` 1 = friends only, 0 = open), Kick
	-- `userId`, Start the match or Cancel the party.
	"RequestParty",
	-- (pass) Lobby: show the purchase prompt for pass `pass` (Vip, LoadoutPresets, the shortcut packs).
	"RequestBuyPass",
	-- () Lobby: show the purchase prompt for the Unlock Everything product offered now (EverythingRules.offer;
	-- Common.Everything).
	"RequestBuyEverything",
	-- (action, index) Lobby, Loadout Presets pass owners: Save the current loadout as preset `index`, or Load it
	-- (PresetRules).
	"RequestPreset",
	-- (tile) Lobby: the player opened lobby tile `tile` (BadgeRules.TILES); its badge clears (saved). Or a lobby
	-- guide cue is done (a BadgeRules.GUIDE key).
	"RequestMarkSeen",
	-- (shop, open) A shop menu (ShopReport.SHOPS) opened or closed: the Shop funnel (Common.ShopFunnel). Both places.
	"RequestShopView",
	-- (tool) Test builds, testers only (TestRules): use Test panel tool `tool` (a TestRules.TOOLS id or WIPE).
	"RequestTestTool",
	-- (card: PerkRules.encodeCard) Test builds, match, cheat mode only: adds a weapon or trap thread, raises its
	-- step, or removes it at its last step (PerkRules.toggle).
	"RequestCheatPerk",
	-- (card: PerkRules.encodeCard) Match, the Testing Range and the Practice Yard (threads its Codex has found, for
	-- its loadout) only: the same as RequestCheatPerk, Boons too.
	"RequestRangePerk",
	-- () Match, the Testing Range and the Practice Yard only: takes off every thread and Boon (the Clear all button).
	"RequestClearPerks",
	-- (perk: a Dare's PerkId) Test builds, match, cheat mode only: adds a stack of a team Dare, or removes all of
	-- its stacks when it has Config.DARE_STACKS.
	"RequestCheatDare",
	-- (what: a CosmeticId, TestRules.THEME or TITLE .. an id, or "") Test builds, match, cheat mode only: wear a cosmetic, a theme's pieces or a
	-- title for this session, owned or not, never saved; "" goes back to the player's own (Cosmetics.try, Titles.try).
	"RequestCheatCosmetic",
	-- (level: -1 = your own, else 0 to Config.FORM_LEVEL.cap) Match, the Testing Range: every form
	-- of yours counts as that level (FormLevels.pin, RangeRules.ATTR.Level).
	"RequestRangeLevel",
	-- (stage: 1 to #Config.STAGES) Match, the Testing Range: kills here pay as on that stage
	-- (RangeRules.ATTR.Pay).
	"RequestRangePay",
	-- Server to client only: (point, radius, element) a thread's blast (hit, kill or fallen gnome's) went off at
	-- `point`, hitting enemies within `radius` studs, for its area on the floor (Effects.blastArea).
	"ThreadBlast",
	-- Server to client only: (from, to, width, element) a weapon thread's wave (Full Swing) swept along the floor from
	-- `from` to `to`, `width` studs across (Effects.wave).
	"ThreadWave",
	-- Server to client only: (id, icon, text) a game tip's card (TipRules; TipService): Loss on the end screen, the
	-- rest over the loadout bar (TutorialHints).
	"GameTip",
	-- (id) Match: game tip `id`, sent this run, showed (TipService counts it in the profile's `tips`).
	"RequestTipSeen",
	-- () Either place: the player closed their rewards inbox (RewardRules); what it showed is seen, claims stay.
	"RequestAcceptRewards",
	-- (id: number?) Either place: claim one waiting payout of the rewards inbox (all for nil; AccountLevel.claim).
	"RequestClaimRewards",
} :: { string })

-- Remotes that exist only in a test build (Config.TEST_BUILD).
Remotes.TEST_ONLY =
	table.freeze({ "RequestTestTool", "RequestCheatPerk", "RequestCheatDare", "RequestCheatCosmetic" } :: { string })

-- Waits for a remote the server created.
function Remotes.get(name: string): RemoteEvent
	assert(table.find(Remotes.NAMES, name), `Unknown remote {name}`)
	local folder = ReplicatedStorage:WaitForChild(Remotes.FOLDER_NAME)
	return folder:WaitForChild(name) :: RemoteEvent
end

return Remotes

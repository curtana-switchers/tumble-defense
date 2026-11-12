# Design

An original action trap-and-tower defense game. It takes inspiration from the action-trap genre (Orcs Must Die), co-op defense (Dungeon Defenders) and upgrade tiers (Bloons TD), but uses its own characters, maps and names. It is kid-friendly: no gore and no scary themes, and defeated enemies poof into confetti and coins.

Target vision from the 2026-11-01 design review. ✓ = built. Names of unbuilt items are proposals; the user can rename them.

## Pitch
Build silly gadgets, grab a weapon, and knock waves of clumsy goblins, orcs and ogres away from your Core. Barricades funnel them into a killbox; a Storm Cloud soaks them, a Lightning Spire electrocutes the wet group, and a Spring Pad launches whoever survives into a pit.

## Pillars
1. **Killbox**: Barricades reroute enemies into corridors lined with floor, wall and ceiling traps that work together.
2. **Combos**: element reactions (Wet + Shock…), Juggle, and the **Combo Multiplier**: each distinct status on an enemy when it dies raises the coins and score it pays. Clever builds beat trap spam.
3. **Active play**: players fight, aim and reposition alongside their traps. No passive watching.
4. **Roguelike runs** with saved progression between games.

## Platforms
PC, mobile (✓, required) and gamepad. Every input and menu (combat, aiming, placing and turning traps, shop, perk picks) must be fully playable on touch.
A full 6-player late wave (~130 enemies) must run on phones ✓: enemies are posed less often further from the camera, and a lower-detail look (no glow lights on enemies or bolts, no aura edge motes, fewer burst particles and damage numbers, debris doesn't fade) switches on at graphics quality 3 or lower, or on Automatic once the frame rate stays low.

## Run structure
A run is a sequence of **rounds**; each round is a **build phase** then a **combat phase**.
1. **Build phase** (no timer until someone readies up; then a short countdown, cut to 3 s (3-2-1) once everyone is ready, never skipped; 2026-11-04 review) ✓: place, upgrade and sell defenses, shop, change your loadout.
2. **Combat phase** ✓: a wave attacks; the shop stays open (0.6.7.0, playtest 2026-11-12), loadout swaps wait for the next build phase. Players can still upgrade and sell defenses within `BUILD_RANGE`, but not place new ones.
3. **Won round** ✓: each player picks 1 of 3 **perk cards** (see Threads and perk cards), or the Dare on a card's back, in a short Perk phase before the next build phase. No timer solo; in a party the timer starts when the first player picks, and anyone who hasn't picked when it runs out gets a random thread (2026-11-04 review). Picks last until the run ends.
4. Difficulty ramps each round: late waves get tougher enemies ✓, and each extra player adds enemy HP and count ✓. Players scale with perks, threads, upgrades and the shop.
- Maps ✓ (0.5.5.0): a list of Survival maps, each with its own waves, its lobby spoke and pad.

## Maps and progression (user 2026-11-06)
- **A pad is one map.** Replaying it (retry, or the next stage) never changes the map. A run that moves from map to map is the separate **Endless** pad in the hub, built once there are several maps: it goes on until the team loses.
- **Lobby:** the three map spokes (Map1-Map3) hold 4 pads each, along the side walls by the windows: room for 12 maps, 3 planned for now (Castle Keep, Cathedral Gardens, Night Market). Pads for maps not built yet show a locked sign. Tinker's Keep stays a test level in Test Levels and isn't one of the 12; it is the tutorial match's map (Saved progression: Tutorial match).
- **Stages** 1-10 per map (user 2026-11-11, replacing Easy / Normal / Hard ✓ 0.6.1.0), played in order: a map opens on stage 1 and each clear opens the next stage. Each map belongs to a **group** (Config.MAP_GROUPS; Castle Keep and Night Market normal, Cathedral Gardens hard), which sets every stage's rounds ✓ 0.6.2.0 (user 2026-11-12): easy maps one wave per enemy type (Goblin, Orc, then the 8 new-thing cards: Ogre, armor, Archer, shields, auras, Shaman, Glider, Elite) plus the Mini's and the boss's waves = 12; normal 17; hard 22. Waves are built from rules (SurvivalWaves, Config.WAVE_BUILD), the same every time for a map and stage, so players learn what comes when: each wave brings in at most one new type, spread over the run, and every stage ends on its boss with its Mini 2 waves before (easy maps and low stages the Siege Troll, harder ones add the Warchief and the Siege Engine; Config.MAP_GROUP_RUNS `bosses`). Stages scale enemy HP (x0.8 to x1.7) and numbers (x1 to x1.45), and from stage 4 some Dares are always on (1 to 4 by stage 10), adding their risk and score but no coins; they show on the pad card's stage tip, wave 1's banner and the perks view. Coins fall as the stage rises ✓ 0.6.5.0 (playtest 2026-11-12: late pay was too much on hard stages): kills pay x1 to x0.6 and wave clears x1 to x0.8, so a stage 10 run pays about 85% of stage 1's coins despite its extra enemies; on the stage tip too, and the Testing Range's Stats tab picks the stage its kills pay as. Numbers provisional until the stage 7-10 tuning. Old clears carried over: Easy, Normal and Hard are stages 1-3. Each extra player still adds HP and count on top ✓. The leader picks the stage on the pad card (- and +, one row so it fits phones); a new party starts on the leader's newest open stage.
- **Unlocks are linear:** players start with the first map, and a stage 1 clear opens the next one, so a run of stage 1 clears goes all the way through; higher stages are the chosen challenge (user 2026-11-06). The victory screen offers Lobby, the next stage (the leader picks it for the team; no countdown to the lobby then, so players follow the leader or leave; a leader who leaves passes the pick on) and, once the map's stage 10 is cleared, Endless on that map (a placeholder until the Endless pad) ✓ 0.6.3.0.
- **Party:** the party leader's unlocks decide which maps and stages the party can pick. Every member who clears it earns the emblem.
- **Emblems** (one per map, shown on that pad's sign, drawn per player), built up piece by piece, one step per stage ✓ 0.6.4.0 (user 2026-11-12): a shield, then an upright sword behind it, then two crossed swords, in bronze for stages 1-3, silver for 4-6 and gold for 7-9; stage 10 adds a laurel wreath and a red gem. A **crown** on the shield shows the highest stage cleared solo, in that stage's metal (a gem on it for stage 10). The ★ stays for form mastery.
- **Map variants** (user 2026-11-07, 0.5.14.2): each Survival match on a map rolls a time of day (Morning, Afternoon, Dusk, Night) and a weather (Clear, Rain, Fog, Snow), and the season follows the calendar: Autumn (Sep-Nov) turns leaves, hedges and grass to autumn colours, Winter (Dec-Feb) covers them in snow and brings snowfall. Look only: lighting, colours, falling rain or snow, and the ambience (rain, wind, crickets, an evening breeze). The waves never change. A map can keep one time (Night Market is always night). The tutorial and the range keep the plain look. Later ideas: the lobby in season, snow caps on roofs and walls, seasonal events.
- **Rewards:** every win gives the normal Cogs and XP; the first time a player earns each emblem pays a one-off bonus.
- Leaderboards per map and stage (score, damage, kills, time; stages 1-3 kept the Easy/Normal/Hard boards) ✓ (0.5.10.0: the lobby board's Maps tab). Emblems, unlocks and the one-off bonus ✓ 0.5.10.0; a tutorial run earns no emblem. ✓ 0.6.4.0: the first clear of each stage pays its own bonus (100 rising to 1,000 Cogs at stage 10, 3,850 a map), the first solo clear half that (Config.EMBLEMS, provisional until the stage 7-10 economy rerun).

## Players and modes
- Two places in one game ✓. The **lobby place** has mode pads, where players create or join a party (its leader sets the size, friends only, kicks and starts ✓); starting teleports the party to a reserved server of the **match place**, which runs one match and sends everyone back when it ends. Started directly (Studio Play), the match place runs a test match.
- **Survival** ✓: 1 team, 1–6 players.
- **Versus** (after launch, only if player counts can fill it; user 2026-11-12, see ROADMAP): two teams (1v1 up to 6v6) side by side on mirrored maps, phases synced: effectively two Survival runs. In the build phase a team can spend coins to **send** extra enemies into the other's next wave. The queue only starts balanced matches; uneven teams vote, and the smaller team gets a handicap (extra coins and Core HP).
- Players have HP ✓, enemies attack nearby players, a downed player respawns after a short delay.
- **Player buffs:** every change to a player's speed, damage or resistance (War Banner, Gloom, Speed Boots…) goes through one buff system ✓; the HUD shows one icon per kind under the HP, and its tooltip names the buffs and debuff behind it and how long each lasts (0.5.52.1). Buffs come in four groups (0.5.53.1, user 2026-11-11): round-long potions, Enduring (run-long) potions, gear (Speed Boots, Regen Tonic) and everything else (traps such as the War Banner, threads). Within a group buffs of the same kind don't stack (the strongest wins); the groups stack with each other. Debuffs don't stack (the strongest applies on top). The server's movement check uses the buffed speed.

## Win / lose
- **Lose**: the Core's HP reaches 0, or a **surrender** vote passes ✓. The run ends, unless the team takes a **Second Chance** ✓ (see Monetization).
- **Survival win**: clear every round of the chosen stage ✓.
- **Versus** (after launch): waves never end and keep getting harder; the last team standing wins.

## Loadout and shop
Reworked in the 2026-11-04 review (to build; ✓ marks what still stands):
- **Loadout:** 1 weapon form (or **Unarmed**) + up to 6 trap forms ✓, every slot filled before the run with any forms the player has unlocked ✓ (was 3 starter picks, slots 4-6 from the shop). The loadout is saved, and a newly owned trap (a level pick, a Cog unlock, Keep It) fills the first empty open slot by itself, never replacing one ✓ (0.5.14.6, user 2026-11-07). Keys 1-6 place them. The **Barricade** is always available and uses no slot. At most 1 Support form per loadout.
- **Slots:** slot 1 is open from the start; slots 2-6 open at account levels 2-6 (see Account level).
- **Swaps** ✓: picked at the lobby's loadout stall or the match's shop stall; free until wave 1 starts, then a swap costs coins, build phase only.
- **Square icons** ✓ (0.4.11.0): every slot and tile shows its form as a square picture filling the whole slot (no button frame around it); level, ★ and price badges sit in fixed corners. In the loadout menu, tapping a slot shows a grid of the forms that fit it (weapons for the weapon slot, traps for trap slots); locked forms show greyed out with their Cog price and lead to Unlocks.
- **Shop** ✓: a stall on the map; its shutter lifts in the first build phase and stays up all run, combat too (0.6.7.0, playtest 2026-11-12: reaching it was cut short when others readied up early), slamming down only for a buy-in or the end. Each build phase every player sees 3 random offers priced in coins, each a trap rental or a good (0.5.52.0), with coin rerolls (the price rises each reroll; no Robux reroll).
- **Trap rentals** ✓ (0.5.51.0, user 2026-11-11; replaced one-time traps, which nobody used): each offer is a trap form the player doesn't own and doesn't have in a slot, for a flat Config.SHOP_RENT_COST coins. Tapping it, then a slot of the loadout bar, rents it into that slot for the rest of the run (it can't be swapped out; placing it costs coins as usual; the trap bar shows an eye on it). Saves keep what the slot held before. Where the match sells unlocks, the tap offers Rent or Unlock (Cogs, for good). Weapons are never sold, only unlocked.
- **Goods** ✓ (0.5.52.0, user 2026-11-11): any offer may be a good (Config.SHOP_GOOD_CHANCE each, all 3 different). **Potions** (Healing Draught, Swiftness, Strength, Iron Skin; buffs go through the one buff system and last one round: the current wave, or the next one when drunk in a build phase; mild **Enduring** ones (about 10%) last the whole run and, once bought, are never offered to that player again that run; the Greater Healing Draught heals fully; one round-long and one Enduring potion of a kind stack with each other and with gear and trap buffs, but a potion isn't drunk while one of its own kind and length at least as strong is active, and a toast names it) and **kits** (Repair Kit: all your defenses repaired at once, free; Team Repair Kit: the whole team's; Barricade Bundle / Crate: your next 5 / 12 Barricades free; variants marked by a gold "+" on their icon) go into the **tray**, 2 slots beside the trap bar (over its right end on small phones), shown only while it holds something; keys 7-8 or a tap use one any time in the run, also in combat; a full tray refuses more. The **Core Patch** is an offer too, only while the Core is hurt: it works on buying (part of the Core's HP; once a round (a build phase and its wave) for the team, the price rising each buy this run). No % income boosts. Later: a saved **consumable stock** (Robux products or earned), at most 2 brought into a run, none in Versus (M8).
- **Menus** ✓: loadout and shop share a "Your loadout" bar; refused actions show a toast with the reason.

## Economy
- Coins: each player has a wallet, every kill pays all teammates an equal share but at least half of it ✓, and every cleared wave pays each player a bonus ✓, raised by the Combo Multiplier, Juggle and Bounty. Spent on placing, upgrades and the shop.
- No unlimited passive income, no % global income boosts, no endless kill refunds.
- **Upgrades** ✓: 3 tiers per defense, lasting until it is sold; selling refunds part, or all of it in the build phase it was placed in (until the wave starts). Pointing at a defense shows a card; T upgrades, V repairs, X sells. Anyone can repair any defense, a teammate's too (the repairer pays and gets any repair refund); only the owner upgrades and sells.
- **Score** (new): kills × Combo Multiplier, shown on the HUD and end screen; feeds the best run score leaderboard ✓.

## Monetization
Follows Roblox's recommended approach (2026-11-01 review). Built in before publishing. Once published, nothing that was free goes behind a paywall, and free players are never punished: every run stays winnable without paying, and offers never block play. Group boosts that help the whole team are preferred.

**No paid randomness** (2026-11-04 review): Robux never buys a random result. Random rolls (shop offers and rerolls, perk cards) cost coins or Cogs only; Robux buys specific, known items. The built Robux shop reroll and perk reroll / 4th card are removed.

**Tourists** (occasional players): developer products offered in context, one offer at a time with a cooldown.

| Product | Offered when | Effect | Free path |
|:-|:-|:-|:-|
| Second Chance ✓ | The Core falls | Retry the wave from its start HP after a fresh build phase (once per run, saves the whole team) | — |
| Coin Pouch / Team Pouch ✓ | "Not enough coins" in the build phase | 100 + 50 per wave coins; the Team Pouch gives that to every teammate | Kills |
| Overclock ✓ | The build phase before a boss wave, or once per run in combat when the Core falls to 35% | All the team's defenses fire 43% faster (cooldowns x0.7) for 90 s of combat (the timer pauses outside combat); another purchase adds 90 s, after a confirming second press | — |
| Speed Boots ✓ | First build phase, opening the shop | 20% faster walking for the run; Spring Step isn't dealt while wearing them | — |
| Repair All ✓ | A build phase's start, 2+ of your defenses damaged or broken and the coins to fix them all | Repairs all your defenses at once, instantly; their repair coins are still paid | Repair each one for coins |
| Regen Tonic ✓ | The first time in a run your HP falls to 35% | You heal 2x as fast for the run | — |
| Keep It ✓ | End screen | Permanently unlock a rented form you placed this run | Unlock it with Cogs |
| XP Boost / Party XP Boost ✓ | End screen, while XP banks | 2x form XP for 30 min of real time, the run just ended included; the Party version for everyone in the server. A run it was on for keeps it to the end | A lobby ad doubles your next run's XP |

**Rewarded video ads** (`AdService`): to be rethought, likely in the lobby rather than during a match (2026-11-01). Roblox only serves them to experiences with a large daily audience and to users 13+, so ad offers stay hidden until eligible.

**Quick Revive** (respawn now when downed) is on hold: a 5 s respawn leaves it little value. Maybe a game pass later.

**Locals** (regulars): game passes for permanent convenience and status.
- **VIP** ✓ (0.4.15.0): the VIP lounge (a gold gate only owners walk through; bumping it offers the pass), a gold VIP line over the head above any title, a gold [VIP] chat tag, VIP Confetti, +100 coins at each run's start (not in the Sandbox or Training).
- **Double XP** ✓: permanent 2x form XP; multiplies with the XP Boost (x4 together).
- **Loadout Presets** ✓: 5 saved loadouts at the lobby's loadout menu (Save, then a number; a number alone loads it). Not in matches, where swaps cost coins.
- **Testing Range** ✓ (0.4.8.8; named Sandbox until 0.4.8.15, still `Sandbox` in code and in its pass's key): the lobby's Testing Range pad (the test range: free swaps, sandbox coins). With the pass: every trap and weapon, the spawner (with Dares and packs on lanes) and the form level picker; without it (mode `Training` in code; user 2026-11-06, the separate Training pad removed): only your own unlocks, the map's lane dummies and stations, and the Threads tab (user 2026-11-12). The full range is open to all while the game is a test build; from release, one owner in a party brings everyone; free for all in private servers (their owner pays for the server) and in Studio. Nothing counts there: no XP, Cogs, stats, achievements, daily goals or offers.
- **Auto Repair** (idea): defenses repair themselves when a build phase starts, still paying the coins (convenience only).

**Pass** (user 2026-11-12, replaces the season pass): one permanent track with no timer, a free side and a premium side bought once with Robux, rewards (cosmetics, titles, Cogs) filled with XP from runs and daily goals. New tiers are added over time. Its kiosk is the old Season Pass counter.

**Cosmetics** (lobby shop, as passes or products): confetti effects (the poof on defeat), trap and weapon skins, emotes, Core skins. **Shop** ✓ (0.4.17.0, user 2026-11-04): Robux only, a fixed catalog of themes after statuses (Frost, Ember, Storm first; Thorn, Tide, Tar, Rust, Shock and Scald later), each sold as a Bundle and as its Confetti, Core, Weapon Skins and Trap Skins; theme skins give off particles. Free ones to aim for: a Champion skin for every form (1,000 kills with it) and Champion confetti and Core from the big awards. The Shop menu's Passes tab sells the passes too. **Titles** over heads: free ones earned from achievements, plus exclusive pass titles. **Emotes** ✓ (0.4.17.3, user 2026-11-04): code-driven poses (no animation assets), 8 on an emote wheel ([H] or a touch button), Wave and Cheer free, the rest sold one by one in the Shop's Emotes tab; they play in the lobby and in matches and stop when you move, jump, attack or get hit.

**Pricing:** Managed Pricing (price optimization + regional pricing) on every pass and product, so prices are never hard-coded: the game reads them with `GetProductInfoAsync`, and `Config.PRODUCTS` / `Config.PASSES` hold ids only. Everything goes through the `Marketplace` wrapper ✓; Studio test purchases are free.

**Analytics:** `AnalyticsService` economy events (coins, Cogs, Robux spent and earned) and funnel events (first run, rounds reached, offers seen and bought, where players quit), to tune prices and spot drop-off. Every new system and product logs its events.

**Process:** before any product or pass is built, the user reviews exactly how it's offered and how it works.

**Plan** (user 2026-11-12, to build in M8; replaces the pass list above where they differ):
- **Passes**, a small price ladder: **VIP** is the headline pass (everything above plus permanent boosts, provisionally +25% Cogs and +50% XP, folding in Double XP; the VIP gate already offers it), **Loadout Presets** (cheap) and **Testing Range** (mid). Double XP and Extra Starter Pick are retired. The permanent pass (above) replaces the season pass.
- **Products:** the in-run helpers, cosmetics and emotes above, plus a Robux **Unlock** beside the Cog price for every form in the unlock viewer (like Keep It), and a one-time **Starter Pack** (a few forms, Cogs and a cosmetic, cheap). **No map unlocks for sale**: maps open by clears, a bought map drops a player onto one too hard for their forms, and a party leader already brings friends along.
- **Hold to repair/upgrade** stays free for everyone (`Config.HOLD_MANAGE.access`).
- **Subscription**: after launch, if the experience qualifies (ROADMAP: After launch).

## Saved progression (DataStore)
- **Profiles** ✓: one per player, session-locked so two servers never write it at once, shared by the lobby and match places, with a schema version for migrations. Permanent purchases are saved before Roblox is told they're granted.
- **Form XP** ✓ (user 2026-11-03: kills only): every weapon form, trap form and Unarmed earns XP from the kills credited to it (10 per kill, +20 an Elite, +100 a boss) and 4 per assist (an enemy it damaged, knocked or statused that another form killed; user 2026-11-03, so support forms like Snare level), banked at the end of a run, win or lose, or when a player leaves mid-run, and shown on the end screen. Forms level up automatically: each level +2% damage, up to level 10 (+20%); level n costs 400 + 60(n-1) XP, so a form used every run maxes in about 15 runs. Levels show on the loadout cards; assists show in the match stats. The Barricade never touches enemies, so it earns nothing.
- **Mastery stars** ✓ (user 2026-11-03): XP past level 10 earns mastery stars per form, one per 1,500 XP (about 3-4 runs) up to 5, shown as a gold ★ badge on the form's icon (loadout and shop menus, loadout bar); past the cap the end screen's XP bar fills toward the next star. Stars will unlock that form's skins (0.4.13.0).
- **Account level** ✓ (numbers provisional): a won run earns account XP, 15 for each wave you were there to clear and 150 for the win (a 10-wave win is 300); a lost or left run pays a flat 50 once you were there to clear 3 waves, else nothing, so farming quick losses doesn't pay (user 2026-11-03). Banked with the form XP. Level n costs 300 + 50(n-1) XP, no cap: level 1 on the first win, level 10 after about 17 wins. Each level pays the reward track: 50 Cogs (150 every 5th level), plus a title or a cosmetic every few levels up to level 30 (5 titles, 6 placeholder cosmetics), then 100 Cogs a level. The end screen fills an ACCOUNT XP bar and on a level-up shows a gold LEVEL UP! line with the payout and a chime; the lobby shows your level, XP and Cogs in the top left, with the whole track behind [R] Reward Track. **Rework** (2026-11-04 review, numbers provisional): a new account starts at level 1; each level up to 10 takes one finished run (a win, or a loss once you were there to clear `lossWaves` waves), then the XP curve takes over. Levels 2-6 each open a loadout slot (all 6 at level 6); levels 2-10 each also give a form (pick 1 of 2), the early picks covering Spring Pad and Storm Cloud so knocks and reactions come early. ✓ 0.4.10.0 (user 2026-11-04): levels 2-10 cost 100 XP each and a finished run pays exactly the rest of the bar (other XP, like daily goals, stops just short), then the old curve; closed slots hold nothing, shop buys included. The picks are fixed pairs: 2 Spring Pad or Battering Ram, 3 Storm Cloud or Dragon Head, 4 Short Sword or Repeater Crossbow, 5 Spike Tiles or Tar Pit, 6 Stone Crusher or Rust Gargoyle, 7 Lightning Spire or Thorn Hedge, 8 War Hammer or Spark Wand, 9 Snare or Hot Coals, 10 Ballista or Frost Gargoyle; the skipped form stays buyable, and owning one of a pair gives the other. The pick pops up in the lobby. Below level 10 every run is a tutorial run (below).
- **Tutorial match** ✓ (0.5.14.0, user 2026-11-07, provisional; TutorialRules, Config.TUTORIAL_MATCH): a new player's first game, sent there from the lobby on their first join: solo on Tinker's Keep, 5 quick rounds, the new player's loadout (fists, the Arrow Tower). One step at a time, hard guidance: a panel under the top bar says what to do (an arrow points at the Core, a gate, the stall or the pit), the server checks it, and Ready only works once the round's lessons are done; a step the player already did passes at once. Round 1: walk, the Core, place an Arrow Tower, Ready, punch, a perk card. 2: coins, a Barricade, checkpoint gates. 3: a level up (level 2, the run's one early level banked mid-match), its pick (Spring Pad or Battering Ram), which fills the new slot 2 by itself (0.5.14.6), the new trap by the pit, knock a goblin in. 4: an upgrade, a shop buy, then a rush built to take the Core: "Oops!", it would be a loss, and the round is retried smaller (held anyway: a well done). 5: an Ogre, the win. The tutorial never loses (any Core fall retries the round), has no Robux offers, free swaps and weak gates; a combat lesson keeps goblins coming until it's done (90 s at most). Skip tutorial (any time) or finishing marks it done for good; skipping still gives its level 2 lesson (a level 1 player levels up and gets the pick in the lobby), so a skipper ends where a finisher does; Tinker's Keep's pad plays it again (solo); a player's first real match after it, lost, offers it again on the end screen, once. It only teaches (user 2026-11-07): no stage, no Endless or next stage, no XP Boost or Keep It offers, and it banks nothing (no form or account XP, Cogs, stats, achievements or goals) but its level 2 lesson, which a player past level 1 doesn't get again. Levels 2-9 still play the tutorial runs below. 0.5.14.5 (playtest 2026-11-07: a player got stuck short of coins): nothing is left to chance, so set shop offers (an Arrow Tower plain and upgraded, the picked trap) and a safe perk pool (Piercing, Dizzying, Thick Skin, Spring Step, Coin Purse); a lesson's Task keeps the player's coins topped up until it's done (the shop step to its cheapest offer); each Core fall on a round halves that round's enemy HP for the retry (and pays 300 coins), so no round loops forever; shorter rounds and enemies walking x1.5 aim at under 3 minutes in all. The guide: each step opens a centred window (Skip tutorial, Okay; Next on an Info step) that stays closed once dismissed until the step is done or skipped; a Task's short instruction then sits over the loadout bar with Skip step.
- **Tutorial rebuild** (user 2026-11-12, M7): as short as possible (10 minutes at most), no text, forced actions and arrows, a thrilling first minute that also shows how to lose, the win at the end, kill boxes and enemy counters, and the loadout filled (it banks levels 2-6); always skippable; pays like a first win. Goals and draft beats in ROADMAP M7; this entry replaces the one above when built.
- **New player hints** ✓ (0.4.10.1 tutorial runs, dropped 0.5.14.5: user 2026-11-07, a new player's clear never counted; `Config.NEW_PLAYER_HINTS`): every Survival run is the full run at its stage. Below account level 10 each player gets their own level's hints, one at a time just over the loadout bar (else, and over the perk pick, at the bottom): placing, the Core, Ready, punches, perks, coins, upgrades (1); knocks and pits, emblems (2); statuses and combos (3); the new weapon, the shop and rerolls, the first boss (4); selling, armor (5); upgrades, perks that match (6); the full boss (7); weapon statuses (8). Something a run brings in for the first time (Ogres, armor, archers, auras, Shamans, Elites, Gliders) gets a card the build phase before its wave (tap it for the Codex), for players below level 10. Balance: a fresh level 2 player must be able to win Easy (recheck in the 🎮 playtest). Economy rerun: the first Cog unlock after 2 runs, every form after about 42, level 30 after about 100.
- **Cogs** ✓: a saved currency earned from runs (a win 5 a wave cleared +50, a loss a flat 25 from 3 waves; provisional), the reward track, achievements and daily goals, spent in the lobby's unlock viewer to unlock forms for good. Separate from in-run coins.
- **Unlocks** ✓ (prices provisional): every form that isn't in the starter pool (2 weapons, 8 traps) is locked. The lobby's unlock viewer ([U] or the account panel's button) lists them with Cog prices: the shop price times 2 for your first 3 unlocks, 2.5 for the next 3, 3 after that, rounded to 50 (user 2026-11-03: quick first unlocks, then a longer chase); an unlocked form joins that player's starter picks for good. Locked forms still turn up in the shop, at most one an offer roll, marked PREVIEW: bought there, they last that run only. **Rework** ✓ (2026-11-04 review, 0.4.10.0): the starter pool shrinks to Unarmed and the Arrow Tower; every other form comes from the level picks or Cogs. Cog prices scale with the forms bought with Cogs only.
- **Achievements and titles** ✓ (list and rewards provisional, 2026-11-03, for the user's review): 21 achievements in Config (wins, a flawless win, waves, kills, Elites, bosses, pit kills, slams, juggles, reactions, unlocks, a form at level 10, mastery stars; ✓ 0.6.4.0 stages, read from map progress: stage 3, 5 and 10 on any map, stage 5 solo, 15 stages over all maps), each paying Cogs once and most a free title. Run counts add up over every run, banked with the run's XP. The lobby's [K] Achievements menu shows progress and the owned titles; tap one to wear it over your head (seen in the lobby and in matches). Pass titles are exclusive.
- **Daily goals and streak** ✓ (numbers provisional): each UTC day each player gets their own 3 goals from a pool of 10 run counters (kills, waves, a win, Elites, a boss, pit kills, slams, juggles, reactions, a stage never cleared before; that one, and the weekly 3 new stages, ✓ 0.6.4.0 only while the player has a stage left to clear), each paying Cogs and account XP once; together about 2 runs for about one win's Cogs. Starter forms can do every goal (Spring Pad and Battering Ram knock, slam and juggle; Rain Cloud with Dragon Head sets off reactions); with the 2026-11-04 starter pool, goals are dealt only for what the player's own forms can do ✓ (0.4.10.0: pits and slams need a knocking form, juggles a knocking trap, reactions the Storm Cloud or a Frost Gargoyle with a Heavy or Fire form), and a day's goals stay that day. When a player reaches a goal, each teammate in the match gets a helper bonus (15 Cogs, 25 XP, up to 5 a day; user 2026-11-03: a reason to help). Playing on consecutive days builds a login streak paying a 7-day cycle (25 to 150 Cogs plus XP); a missed day starts it over. The lobby's [G] Daily Goals menu shows the streak, the goals and the time to new ones; both places toast them.
- **Lifetime stats and leaderboards** ✓ (user 2026-11-03): every run's match stats add up in the profile, per form, with your best run (score, waves, kills, damage) and a copy of your last match. The lobby's [L] Stats menu shows them in two tabs, Lifetime and Last Match (the match's stats screen, team table included). Global leaderboards are data-driven, in categories, the final set picked after a player survey; for now Runs (best run score, wins), Combat (enemies defeated) and Account (level), on a board standing in the lobby (top 10, your row in gold, updated every 2 minutes).
- **Cosmetics inventory** ✓ (0.4.13.0, looks provisional): owned and equipped cosmetics per player, equipped in the lobby's [J] Style menu, one per slot: confetti (bursts from enemies you defeat, seen by everyone), a Core skin (the team's Core wears the first player's), and one skin per weapon or trap (your held weapon and the traps you place). The reward track pays the first ones; every form with a model has mastery skins, Silver at 3 stars and Gold at 5, owned while the stars are.
- XP boosts multiply both form and account XP.
- **Fair to new players:** a run stays winnable for an unlevelled player; higher stages are where levelled players find their challenge. Checked 0.4.7.1: levels only add form damage (at most +20%), enemy toughness and counts scale with the player count alone, and locked forms still come up in the shop as previews. After the 2026-11-04 rework a new player has few slots and forms; the tutorial runs (0.4.10.1, dropped 0.5.14.5) kept levels 1-9 small; now stage 1 (10 waves, HP x0.8) must, and the one-time traps (0.4.12.0) must keep them winnable: recheck then.
- **Pacing** (0.4.7.4, model in [tests/Economy.luau](tests/Economy.luau), provisional): first unlock after about 2-3 runs, every unlock after about 33, account level 10 after about 19 runs and the track's end (30) after about 110; a form taking a quarter of a player's kills maxes in about 7 runs solo, 13 in a pair, 20 in a team of 4. Rerun 0.4.10.0: account level 10 after 9 runs, 30 after about 100, the first Cog unlock after 2 runs, every form after about 40 (9 come from level picks).

## Physics is faked ✓
Nothing important uses replicated Roblox physics. Knockback, launches, tumbling and sliding are server-computed arcs that clients interpolate; debris and confetti are client-only. This keeps multiplayer fast and the server authoritative.

## Defenses
- **Trap:** fires when an enemy enters its trigger zone, then waits out a cooldown ✓. **Tower:** has a range, picks a target and attacks it ✓.
- **Placement** ✓: snaps to a grid on floors (F), walls (W) and ceilings (C); each form fits listed surfaces. Facing (R) sets force direction (Spring Pad, Battering Ram, Dragon Head…). Barricades drag into lines; a blocking placement previews the new routes ✓. Zones and lane tints show while placing.
- **Pathing** ✓: enemies pathfind over the floor grid from their spawn to the Core (flow field, keeping to the middle of corridors); each spawn has 2 alternate routes taken in turn, so lanes stay in use. Barricades reroute them ✓; placement never seals every path ✓. Physics hits knock enemies off their route, and they walk back afterward ✓.
- **Daze** ✓: large enemies and Jamming carriers never damage defenses; their hits **Daze** them (off for a few seconds, visible effect).
- **Durability** ✓ (2026-11-01): every defense has HP, rising with its upgrade tiers. Nothing targets defenses for damage; they only take **collateral** damage from explosions (boss attacks ✓, a smashing boss breaks Barricades in its way ✓; later explosive traps), so a tight killbox risks losing several at once. A defense left with at least 1 HP recovers to 50% when the next build phase starts; one at 0 HP is **broken**: it stops working (a broken Barricade stops blocking, and routes go through the gap), can't be upgraded and stays at 0 until repaired. A damaged Barricade blocks like a whole one.
- **Repair** ✓: a Repair button (and key) on the defense card beside Upgrade and Sell, in both phases (within reach in combat, like upgrading). Cost = missing HP share × coins spent on it × a repair rate (50%), paid up front, so a broken one costs the most. Repairing takes time: 1 s per 10% of HP restored (10 s from broken); start it in reach, then you're free to go (agreed 2026-11-02). A damaged one keeps working meanwhile; a broken one comes back when the repair ends. Selling refunds the usual share minus the repair cost, never below 10% of the coins spent.
- **Identity rule:** each family keeps its identity (Kinetic always moves enemies, Ricochet always bounces, Mechanical always feels like a contraption). Specializations extend it, never erase it.
- **Defense modifiers:** every change to a defense's cooldown or power (Jamming, Dazed, Mana Crystal, Overclock, threads) goes through one modifier layer ✓.
- **Juggle** ✓: hits from different defenses while an enemy is still flying or skidding build a Juggle count (+25% damage and a few coins per step, capped at x5); a trap re-arms at half cooldown for a juggled enemy.

| Family | Form | Mount | Kind | Effect |
|:-|:-|:-|:-|:-|
| Barricade | Barricade ✓ | F | block | Blocks and reroutes enemies; never targeted: enemies always take an open way, however long, and a placement that would seal every path is refused; no upgrades; HP like every defense (Durability), broken at 0 |
| | Thorn Hedge ✓ | F | block | Takes a slot, drags into lines; a wall meant to be attacked: unlike the Barricade it may close a path, and enemies smash through it when every way around is much longer; every second it pricks each enemy touching it or right beside it (damage + Slowed), attacking or passing; HP, upgrades raise HP and thorns |
| Kinetic | Spring Pad ✓ | F | trap | Launches up and along its arrow; light enemies fly far, heavy ones only lifted |
| | Battering Ram ✓ | W | trap | Ram pushes enemies sideways along its facing |
| | Stone Crusher ✓ | C | trap | Stone slam: area damage + Staggered |
| | Iron Claw ✓ | W | trap | Grabs a large enemy: Slowed + Staggered; weak vs small ones |
| Sentry | Arrow Tower ✓ | F/W | tower | Rapid volleys of arrows vs groups; low damage per hit |
| | Ballista ✓ | F/W | tower | Slow, accurate, armor-piercing bolts |
| | Lightning Spire ✓ | F/W | tower | Shocks the strongest enemy, chaining to nearby enemies (more when Wet) |
| | Sun Prism ✓ | F/W | tower | Focused beam vs large single targets |
| Ricochet | Boulder Cannon ✓ | W | tower | A barrel on a wooden ball pivot aims and fires a boulder straight through enemies, knocking them along; it bounces off walls and Barricades and comes back in heavy, shrinking hops |
| | Wisp Orb ✓ | W | tower | 2x2. Fires a faster magic orb straight out of its wall, through enemies and back and forth across the gap; more bounces, less damage per hit |
| Elemental | Dragon Head ✓ | W | trap | Fire cone: Burning |
| | Lava Cauldron ✓ | C | trap | Drops lava that leaves Lava spots |
| | Rust Gargoyle ✓ | W/C | trap | Rusty mist: Rusted |
| | Frost Gargoyle ✓ | C | trap | Freezing air: Chilled → Frozen |
| | Storm Cloud ✓ | C | trap | Dark thunderhead (was Rain Cloud). Soaks an area: Wet, leaves Puddles; every 4th shower a lightning bolt (Shock, 20/28/28/40 by tier) strikes the Wet enemy under it with the most HP, so Electrocuted spreads and Puddles charge |
| Rune | Spike Tiles ✓ | F | trap | Pop up under each enemy on them: burst damage |
| | Hot Coals ✓ | F | trap | Burning patch (Lava surface) |
| | Tar Pit ✓ | F | trap | Sticky patch: Tarred, a strong slow (Goo surface) |
| | Icicle Tiles ✓ | F | trap | Ice spikes on entry: damage + Chilled |
| | Snare ✓ | F | trap | Roots 1 enemy; heavy ones only Staggered |
| | Bramble Bed ✓ | F | trap | Spreading brambles: area Rooted; large enemies only Staggered |
| | Jinx Sigil ✓ | F/W/C | trap | Little damage; each enemy hit gets the next of Weakened, Exposed, Hushed, until a Hex thread fixes it to one |
| | Lodestone Rune ✓ | F | trap | Pulls enemies toward its center, weaker further out; low damage, no slow |
| Mechanical | Thornwheel ✓ | W | trap | Spinning thorny wheel: sustained contact damage |
| | Swinging Log ✓ | C | trap | Swings across the lane on an interval |
| | Chakram Launcher ✓ | W | trap | Chakram flies through enemies and comes back (can hit twice) |
| Support | Healing Flower ✓ | F | aura | Heals players over time in its radius; no revive; doesn't stack |
| | War Banner ✓ | F | aura | Move speed and damage resistance; doesn't stack |
| | Bounty Board ✓ | F | aura | Tags a few enemies per wave with Bounty: bonus coins on kill (elites more), capped per wave |
| | Mana Crystal ✓ | F | aura | Small cooldown cut for nearby traps; diminishing stacking; not on itself or other Crystals |
| Summoning | Gnome Hut ✓ | F | gate | Periodic gnome helpers per **Contract** (picked at placement); long cooldown, team cap, limited HP and lifespan; can't block or hold bosses for good |
| | Decoy Dummy ✓ | F | gate | Draws melee and ranged attention; limited HP, ~no damage; can't taunt bosses for good |

Contracts: **Brawlers** (2 weak melee gnomes, distract and delay; every 3rd blow bonks up to 3 non-boss enemies in reach back, `bonk`), **Slingshot** (1 fixed ranged gnome, reliable damage, fragile), **Jinxer** (1 caster, periodic Exposed or Hushed, little damage).

Contact traps ✓ (Spike Tiles, Icicle Tiles, Hot Coals, Tar Pit, Thornwheel) hit each enemy on them on its own, on stepping on and every cooldown while it stays; other traps fire once per cooldown at whoever is in reach.

Dropped from the old plan: Dart Wall (→ Arrow Tower), Flame Vent (→ Dragon Head), Goo Spitter (→ Tar Pit), Oil Dripper, Petrify Lantern.

## Elements, statuses, surfaces and reactions
Everything here is a data table in Config ✓.

**Elements:** Physical, Heavy (physics hits), Water, Fire, Ice, Shock, Goo, Rust, Magic (more as forms need them).

| Status | Effect | Sources |
|:-|:-|:-|
| Wet ✓ | Harmless alone; sets up reactions, puts out Burning, Lightning Spire chains +1 | Storm Cloud, Puddle |
| Burning ✓ | Fire damage over time | Dragon Head, Lava Cauldron, Hot Coals, Cinder thread |
| Chilled ✓ | Slower moving and attacking; stacks into Frozen | Frost Gargoyle, Icicle Tiles, Frost thread |
| Frozen ✓ | Full stop at max Chill | Chill build-up, Flash Freeze |
| Shocked ✓ | Short stun plus a little damage | Lightning Spire, Charged Puddle |
| Slowed ✓ | Slower moving | Iron Claw, Hook Crossbow, Thorn Hedge (replaces Slimed) |
| Tarred ✓ | Much slower moving, wears off soon after leaving the tar | Tar Pit, Goo |
| Rooted ✓ | Can't move, can still act | Bramble Bed, Snare |
| Staggered ✓ | Interrupts its current action (not a stun) | Stone Crusher, Iron Claw, Snare (heavy), blunt weapons, Concussive thread (replaces enemy Dazed) |
| Rusted ✓ | Armor pieces take more damage, physical resistance down (capped) | Rust Gargoyle, Rust thread, Repeater Crossbow |
| Exposed ✓ | Takes more damage from everything (capped) | Jinx Sigil, Jinxer, Jinx thread, Twin Daggers, Jinx Book |
| Weakened ✓ | Deals less damage | Jinx Sigil, Jinx thread |
| Hushed ✓ | No auras or special abilities; interrupts casts | Jinx Sigil, Jinxer |
| Bruised ✓ | Physical damage over time | Short Sword, Bruiser thread |

Dropped: Stiff, Petrified, Oiled, Slimed (no sources left).

**Tags** (not statuses, not counted by the Combo Multiplier): **Marked** ✓ (sentries prefer it; Longbow, Killbox Mark), **Bounty** ✓ (Bounty Board), **Jinxed** (has Exposed or Weakened from a Jinx source).

**Displacement** (not statuses, but crowd control): knockback, launch, pull.

**Crowd-control diminishing returns** ✓ (replaces Steady): Frozen, Shocked, Rooted, Staggered, knockback, launch and pull from any source build short-term resistance to that effect. Every enemy can be knocked: weight, size and armor only shorten it (heavy ones still move a little); bosses take a short Stagger instead of a knock, and heavily resist all of it.

**Surfaces** ✓ sit on floor cells; an enemy standing on one gets its status every tick, and it fades over time. A new surface replaces the old one unless they combo; every element hit on an enemy also hits its cell.

| Surface | Applies |
|:-|:-|
| Puddle ✓ | Wet |
| Lava ✓ | Burning |
| Ice Patch ✓ | Chilled, and slippery (knocks send it further) |
| Goo ✓ | Slowed |
| Charged Puddle ✓ | Shocked |
| Steam ✓ | A light burn (Scalded, which Wet doesn't put out) plus Wet |

**Reactions** (status + element that hits it) ✓, their own bonus on top of the Combo Multiplier:

| Reaction | Result |
|:-|:-|
| Wet + Shock | **Electrocuted**: long stun that chains to nearby Wet enemies |
| Wet + Ice | **Flash Freeze**: Frozen instantly |
| Frozen + Heavy | **Shatter**: big burst of damage, knocks off one armor piece |
| Frozen + Fire | **Thaw Burst**: burst of damage, the enemy becomes Wet |

**Surface combos** ✓: Puddle + Ice → Ice Patch, Puddle + Shock → Charged Puddle, Puddle + Lava → Steam, Ice Patch + Fire (or Lava) → Puddle.

Dropped: Oil Slick, Blaze and Crumble.

Tuning ideas (test first): Wet briefly slows; Wet weakens Burning.

## Weapons
- One weapon form per loadout. **No specials and no charge attacks**: depth comes from threads. Wind-up and recovery are fine for weight.
- Input ✓: tap = 1 attack; hold = repeat at the attack interval; release = no new attacks, the current one finishes; aim sets direction. Every melee form is a 3-hit chain (2026-11-02), cycled while held; a burst is one cycle; the Boomerang throws again when it returns; Alchemist's Bombs never reload; the Sunbeam Staff pulses while held.
- Built on 7 shared **frameworks** ✓ (Blade, Polearm, Blunt, Bow, Crossbow, Wand, Thrown so far); each form is a data config (model and animations, attack sequence, speed, damage and element, reach or projectile, area, status build-up, knockback/stagger, compatible threads).
- Third-person camera with an over-the-shoulder aim mode ✓. To consider: ranged shots fly straight from the character; camera shake as a setting on mobile.

| Framework | Shared systems |
|:-|:-|
| Blade | Melee hitboxes, attack chains, cleave |
| Polearm | Directional thrusts, sweeps, reach |
| Blunt | Impact, stagger, knockback |
| Bow | Projectiles, speed, accuracy |
| Crossbow | Bursts, penetration, reload timing |
| Wand | Magic projectiles, homing, beams, status build-up |
| Thrown | Throw arcs, returning projectiles, explosions |

| Framework | Form | Behavior | Niche |
|:-|:-|:-|:-|
| Blade | Short Sword ✓ | 3-hit chain, balanced | Light Bruised (pairs with Rooted) |
| | Greatsword ✓ | Slow wide cleaves | Knocks enemies into hazards |
| | Twin Daggers ✓ | Very fast, short range, low damage per hit; the third hit Exposes | Stacks Exposed |
| Polearm | Spear ✓ | Fast thrusts, long reach, pierces a line | Pushes light enemies back |
| | Halberd ✓ | Slow wide sweeps, cut + impact (the third is Heavy) | Sweeps groups into hazards |
| Blunt | War Hammer ✓ | 3-hit chain: two quick blows, then a hard blow that Staggers, knockback | Strong vs Rusted |
| | Maul ✓ | Slow overhead on the nearest enemy, Heavy (breaks armor), Staggers | Elite killer |
| | Flail ✓ | Delayed-impact sweeps, wider than the hammer; the third Staggers | Knocks groups into hazards |
| Bow | Longbow ✓ | Accurate, moderate rate, long range | Applies Marked |
| | Shortbow ✓ | Fast light arrows, low damage | Fast status application |
| | Volley Bow ✓ | Fan of arrows, strong close/mid, poor long | Vs groups pulled by Lodestone Rune |
| Crossbow | Repeater Crossbow ✓ | Short burst per cycle | Light Rusted |
| | Arbalest ✓ | 1 high-penetration bolt, slow reload | Vs Rusted targets |
| | Hook Crossbow ✓ | Tether: Slowed and pulls every size, heavy ones a shorter way; pulling a large one slows the reload (2026-11-11) | Pulls into floor traps |
| Wand | Spark Wand ✓ | Quick homing magic missiles, very forgiving | Easy status setup |
| | Sunbeam Staff ✓ | Pulse stream while held, long range, each hit bursts on a few enemies | Bonus vs debuffed enemies (capped) |
| | Jinx Book ✓ | Slow semi-homing runes, low damage, explode on impact | Applies Exposed |
| Thrown | Boomerang ✓ | Bounces between nearby enemies (3 bounces, 15 studs), no knockback, then back | Groups |
| | Alchemist's Bombs ✓ | Auto-lobbed short-fuse bombs, area | Knockback into hazards |
| — | Unarmed ✓ | Weak punches, knockback, loud satisfying sounds | For fun; levels like any form |

Dropped from the old plan: Zap Gloves, Frost Spear, Splash Launcher, Ember Bow (their elements come from Infusion threads).

## Threads and perk cards
- **Perk cards ✓:** after each won round each player is dealt 3 threads (Common or Rare), each a trading card with a random **Dare** on its back: six offers in all. Any card can be flipped to read its Dare and flipped back. A player takes exactly 1 pick a round: a thread, or the Dare on a flipped card. A timed-out player gets a random thread, never a Dare. Everything lasts until the run ends.
- **No thread has a downside.** Every Common and Rare is a pure improvement; tradeoffs and risk live only on Dares. Cards say the gain in plain words with a big number, and the numbers it changes on that item.
- Data-driven ✓: a new thread is a Config entry (`Config.PERKS`, `Types.PerkStats`), not a new system. A Rare names its `forms` or `weapons`; a Common has `applies` and only goes on an item it can change (`PerkRules.fitsForm`, `fitsWeapon`).
- **Commons** ✓: general stat upgrades for any trap or weapon, or the player. **Rares** ✓: behaviour changes for one item (about 2 per trap and weapon, more for minions and special traps), so each item has at least two ways to play.
- Slots ✓: every trap form and the held weapon hold 3 threads (`Config.THREAD_SLOTS`), any mix of Common and Rare, no thread twice on one item. Weapon threads belong to the player: after a weapon swap, ones the new weapon can't use go dormant and free their slot. The Barricade takes none (nothing about it can change).
- A card is Rare with chance `Config.THREAD_RARE_CHANCE`. Weapon threads are dealt for the weapon held, trap threads for forms the player has placed ✓.
- **Always 3 cards** ✓ (playtest 2026-11-09): a hand short of threads for the weapon and placed traps is filled with threads for loadout-bar traps not placed yet, then with **Coin Purse**, which can be taken any number of times (`repeats`). Every card, a filler too, has a Dare on its back. General threads for the player: Spring Step, Thick Skin, Whetstone (weapon damage), Hearty Stew (regen), Coin Purse. A press already held when the cards open can't pick one.
- **Dares** ✓ are team-wide: one player's pick changes everyone's waves and pays the team. Each **stacks** up to `Config.DARE_STACKS` (3) times per team, adding its risk and pay again (playtest 2026-11-09). **Ironclad** (more Armored enemies), **Glowing** (more Enchanted enemies), **Horde** (more enemies, coins per wave cleared), **Hasty** (faster enemies), **Thick Hide** (tougher enemies), **Crowned** (more Elites), **Shieldwall** (more shields), **Mob** (more enemies, each pays), **Juggernaut** (tougher and faster).

**Thread mechanics** (each a Config field): shots split or chain (`arcs`), burst (`blast`, `killBlast`), trigger twice (`returns`, `echo`), every Nth attack hits harder (`everyNth`), leave zones (`leaves`, `trail`), add statuses, change element, pierce, bounce. Minions: armor (`gnomeArmor`), more per batch (`gnomeExtra`), auras (`gnomeAura`, `decoyPulse`), a status (`gnomeStatus`), blasts when they fall (`gnomeBlast`, `decoyBlast`); contract Rares that steer the Hut's pick: Lucky Charm (Jinxers bless gnomes near them, `gnomeCharm`), Scatter Shot and Sharp Stones (Slingshot pebbles shatter into nearby enemies, every 3rd hits ×3 through armor; `gnomeScatter`, `gnomeCrit`). Iron Caps gnomes wear an iron hat with a riveted rim that sparks when hit; War Drums gnomes carry a drum that thumps in time with every boosted gnome, its embers and glow growing with the boost. A Lucky Charm Jinxer wears a four-leaf clover and each blessing ripples out in a gold ring, its blessed gnomes sparkling gold; a Sharp Stones pebble flies big and white and sparks where it lands; Scatter Shot pebbles burst into grey shards. A Spiked Dummy bristles with iron spikes that jab out with each pulse, a Jinxed Doll is a pin-stuck voodoo doll with button eyes and a pink glow (each pulse rings out to its reach), and a Boom Dummy wears a powder keg with a lit fuse that goes up in a fireball when it breaks. Hit, kill and fallen-gnome blasts flash a disc on the floor the size of their reach, in the element's colour (0.5.73.0); an Echo's second landing ripples out of the enemy in shimmering shells of the weapon's colour and rings its hit sound again, lower and softer (0.5.74.0). A decoy's pulses each work on their own (Spiked and Jinxed together: Exposed lands first, then the spikes). The full list is `Config.PERKS`.

## Enemies
| Size | Enemy | HP | Speed | Knockback | Core damage | Other |
|:-|:-|:-|:-|:-|:-|:-|
| Light | Goblin ✓ | low | fast | flies far | 1 | |
| Medium | Orc ✓ | medium | normal | normal | 2 | |
| Heavy | Ogre ✓ | high | slow | barely moves | 5 | Needs more stacks to Freeze; Dazes defenses within reach |

**Flying** ✓ (0.5.11.0, user 2026-11-07; numbers in Config.FLYING, provisional): the **Glider Goblin** (light, a goblin under a patched hang-glider). Airborne it flies its own **air lane** about 6 studs up, following the ground routes as if nothing blocked them, so it passes over Barricades, Thorn Hedges, checkpoint gates and floor traps and never attacks; weapons, Sentries, ceiling traps and wall traps at its height reach it. Any direct hit or knock **grounds** it: it drops, then walks the ground routes like any enemy (floor traps, Barricades and gates count again), and once it has spent 4 s unhurt on its feet it takes off again onto the nearest air lane. Waves bring a couple on their own new-type wave, then a share growing to about 15% of a wave by the run's end. Route ghosts show air lanes in gold. Later flyers (ideas, user 2026-11-07): a **Wyvern** (medium: takes several hits before it's grounded, lands hard enough to Stagger) and a **Bat swarm** (clusters of tiny bats; splash counters them).

**Armored** ✓ (modifier, any size): armor pieces with their own HP take damage first; Heavy hits and Rusted double their damage; broken pieces tumble away and pay a bit more. While armored, only Shock and Ice statuses get through. Each piece also resists knocks (Shield 25%, Helmet 15%, Chestplate 35%); at 60% or more a knock only Staggers it in place, so stripping armor brings back the tumbling.

**Enchanted** ✓ (modifier, any size): glows and carries one aura in a radius (overlapping auras don't stack; strongest wins), each with signature particles. Hushed switches the aura off.

| Aura | Effect |
|:-|:-|
| Swift ✓ | Nearby enemies move faster |
| Jamming ✓ | Nearby defenses' cooldowns get longer; carriers Daze defenses |
| Mending ✓ | Heals nearby enemies |
| Warding ✓ | Nearby enemies resist statuses (shorter) |
| Gloom ✓ | Nearby players move slower and deal less damage |

Dares raise how often Armored and Enchanted enemies appear. Planned tags: **Flying** ✓, **Elite**, **Caster**, **Ranged**, **Boss** (a boss designed with the user).

Agreed 2026-11-02:
- **Goblin Archer** (Ranged, light): stops within ~30 studs of a player, draws (telegraphed), looses a dodgeable arrow, walks on. Shoots players only.
- **Orc Shaman** (Caster, medium): each rolls a school, shown by robe colour and particles. Hexer: bolts Hush/Daze the nearest trap. Warder: temporary magic shields on nearby enemies. Curser: slow, dodgeable curse bolts that Slow or Weaken players.
- **Elite** ✓ (modifier, any kind): bigger, 3x HP, crown and gold glow, 3x coins, crowd-control resistance, more Core damage, plus one random trait ✓ (label "Elite · <trait>", motes in its color): **Enrage** (below half HP, +20% speed for good), **Splitter** (on death, 2 normal copies of its kind, smaller, half coins, silver crown; not when it falls in a pit), **Rebound** (knocks at half strength, then a 1 s charge at 2x speed), **Regenerating** (3 s unhurt: heals 3% max HP/s, never past the next 25/50/75% step above its lowest HP), **Rally** (other enemies within 10 studs +20% speed, ground ring), **Vampiric** (heals 50% of the damage it deals to players and defenses).

**Critical hits** ✓ (user 2026-11-02, replaced the planned weak points: aim assist, homing and arcing shots and melee made spots unreliable): every weapon hit has a 10% chance to crit for 1.5x, +15% against an enemy that is Exposed, Staggered or mid-knock (rewards setting up combos). Not arcs, Infusion follow-ups or traps. Crits pop flashy: a huge gold number with a red outline that punches in and shakes, "CRIT!" over it, a gold burst and a sound. Precision (Technique) builds on it. Numbers in Config.CRIT; balance 0.3.9.

**Bosses** (user 2026-11-02, schedule 2026-11-06): three. A boss leads a run's last wave and a weaker **mini** version of that boss (less HP, fewer attacks, a slightly different look) leads the wave 2 before it, so players learn its tells; which boss is the stage's (Config.MAP_GROUP_RUNS `bosses`) ✓ 0.6.2.0 (before: every 10th wave, the three in a fixed order). Announced the build phase before, with a boss HP bar while it lives. Bosses heavily resist crowd control and can't be pitted or launched for good. Shared kit, each attack telegraphed: **Ground Slam** (raised weapon over a red ring, then a blast that hurts players and defenses and knocks enemies out; the first `DefenseService.blast` source), **War Roar** (escorts nearby speed up for a few seconds), **Boulder Toss** (a dodgeable rock with a landing ring at a player it sees), **Summon** (goblins from the portal at 66% and 33% HP), **Smash** (walks through Barricades, breaking them). One unique attack each:
- **Siege Troll**: a huge mossy troll with a tree-trunk club. **Log Roll**: a red lane line, then a log rolls down it, flattening players and hurting defenses on the line.
- **Goblin Warchief** on a war boar: **Boar Charge**: the boar paws under a long arrow, then charges straight, trampling what's in it. When the boar dies the Warchief tumbles off and fights on foot.
- **Ogre Siege Engine**: Ogres pushing a battering ram with a mortar. **Mortar Barrage**: 3 landing rings around players, shells land 2 s later. A vehicle: no knocks, launches or pits (crowd control slows it instead); broken, its Ogres tumble out.

**Map hazard:** a Tumble Pit defeats any enemy that falls in ✓.

## Maps
Original layouts and assets. Every map: pits, walls, ceilings, floors, corridors, stairs or ramps, high ledges, player-only paths, ≥2 enemy paths, and **checkpoints** ✓ (0.5.6.0, user 2026-11-06; HP and coins provisional): a gnome palisade gate across the lane, between stone posts and low enough for players to hop. Routes go through it, so every enemy that reaches it stops and hits it (Ogres too; a smashing boss smashes it) until it breaks, then walks on; a broken gate falls flat and stays down for the run (a bought buy-in puts it back as it was at the wave's start). HP 1500 times the team's enemy count scale, a bar over it. Each gate standing when a wave is cleared pays every player 20 coins. Each map has a Survival layout and a mirrored Versus layout.
1. **Tinker's Keep** ✓ (current): a serpentine corridor (the archways are player-only shortcuts), one Core, a checkpoint gate at each of the path's two turns.
2. **Castle Keep** ✓ (reworked 0.5.39.0, layout directed by the user): 3 lanes. A low-walled grass Entrance inside the north gate (lane 1) climbs two ramps beside a raised platform into the open-air Hedge Garden; the Castle, raised to the Garden, wraps it in a U: west and east wings (lanes 2 and 3, their gates raised with it), the Core hall south of the Garden with the shop in an alcove behind the Core. Redirects: each wing has a doorway into the Garden and one into the Core hall, the south passage joins Garden and Core hall, so Barricades on a doorway send lanes into each other. Checkpoints in those five doorways. Pits by the south passage and down the west postern, four pillars (user's marks).
3. **Cathedral Gardens** ✓ (reworked 0.5.40.0, layout directed by the user): 4 lanes on one level, ringed by a tall iron fence in a spooky wood. A Graveyard fills the north: grave fields, cobble paths from the two north gates (lanes 1 and 2, the primary ones), a mausoleum; short fences with one gap each close it off from the south lawns, where the west and east gates (lanes 3 and 4) open. Every lane meets at the Cathedral's wide South Door, its only way in (the funnel near the Core, with a checkpoint): pews in the nave, two side ramps up to the Stage with the Core between two pillars, the shop in the apse behind. Tumble Pits run along the Cathedral's sides (12 studs, in Iron Claw reach). Tomb entrances behind the gates.
4. **Night Market** ✓ (reworked 0.5.41.0, layout from the user's minimap): 3 lanes (north, west, east gates) in a walled town crammed with narrow homes, sloping south. The upper town's streets (the North Street, the covered West Arcade, the Main Street, the covered East Street) each drop to the Lantern Plaza, a checkpoint at each drop; the Core on a raised Stage reached only by its north ramp (the funnel), the shop behind it. Fronts are flat below the wall grids so every wall takes 2x2 traps; upper storeys jut over the streets above them. Pits either side of the Main Street stairs' foot (default until the user marks pits).

**Lanes and map tiers** (user 2026-11-08): 12 maps planned, grouped as easy maps (1 lane), normal maps (2 lanes: one at the start, the second opens later) and hard maps (3 lanes: one, then two, then three). Lanes open by map group ✓ 0.6.2.0 (Config.MAP_GROUP_RUNS `lanes`): easy one lane; normal a second at wave 6 and the rest at 11; hard a second at 6, a third at 11 and the rest at 16. A lane opens at a build phase, with a warning and its route shown. Spawn markers open in name order. Enemy gates are the spawns' only visual, and no traps go in the 4x4x4-cell cube in front of each ✓. Idea for when the other maps come (user 2026-11-08): two-or-more-lane maps get a spot right near the Core where the lanes funnel into one, for players who want a single kill box at the risk of being close to the Core.

## Test range
A place to try everything and compare it (built 0.3.8.6-0.3.8.8): the `TestRange` map, run as mode "Range" with no waves, Core or losing, always building, with the sandbox's free loadout and coins. Entered in Studio (Workspace `TestRange`) or from the lobby's Sandbox pad (the Sandbox pass, see Monetization) ✓. Eight walled lanes, four cells wide, with floor, wall and ceiling spots, a roof over each and a pit mid-lane ✓. Each lane can hold a dummy (kind, armor, aura, Elite, picked on the loadout menu's Spawn panel) that walks it on a loop and comes back 1 s after dying, with its time to kill (from its first damage or knock) on the lane's sign ✓; a boss can be sent down a lane once ✓. Lane 9 is the weapon range: an open floor east of the lanes, its mouth on the hall, where players walk in beside its dummy ✓. The map is built in code from stations along the hall (0.4.8.13) ✓: lanes arrive filled; the weapon range has still dummies 10, 20, 40 and 60 studs out with floor numbers; a crowd pen of 8 still dummies; a knock yard (slam wall, pit, ramp); a height tower (platforms at 8, 16, 32 studs, trusses, a height ruler); a duel spot where an archer shoots players; a boss pad; a maze floor; one-cell, stepped and corner lanes; distance marks every 4 studs. Lanes 1-8 walk away from the hall; every station after them walks toward it (0.4.8.14) ✓. Two-sided (0.5.80.0, playtest 2026-11-12): stations line both sides of the hall (412 studs, was 662; 40 deep, 0.5.80.1), the south ones turned to face it; the spawn, Core and a shop stand in a plaza in its middle with no station mouth beside it, the archer's duel and the boss pad at the far ends. The range's shop sells goods only, free and never sold out; a free reroll shows the next three ✓. A sign with an icon over each station, and the Sandbox menu's Go to tab moves players to any of them ✓. Enemies walk one floor height, so there is no drop ledge. ✓ 0.5.68.0 (user 2026-11-12: "fully featured"): a pack size per lane dummy (the lane's own, 1, 3, 6 or 10, walking together and back together once all are down) and Dares on it (stacked up to 3: Thick Hide, Hasty and Juggernaut change its HP and speed, Ironclad, Shieldwall, Glowing and Crowned roll their armor, auras and Elites, Horde and Mob add extras to each pack); a Threads tab with every weapon and trap thread for your weapon and slotted traps and the Boons (Spring Step, Thick Skin, Whetstone, Hearty Stew), a tap adding or removing one; a form level picker (yours, 0, 5 or 10 for every form); five more stations: a pack lane, a checkpoint gate (it stands again 5 s after breaking, and on Reset), a Core stand-in its dummies reach (the sign counts leaks and the Core damage they bring), flyers over a floor and wall grid, and a fork (two ways round a wall for Barricade routing). Looping dummies take their spawn's current route each lap, so new Barricades and gates count. Each lane's sign also shows, since the last reset, its kills and average time to kill, damage (shield, armor and HP taken off, no overkill) and DPS over the dummies' time from first hit to death, seconds stunned or rooted, knocked (and how many knocks) and slowed, and the status stacks added ✓. A RANGE panel at the left edge shows the player's damage, hits and DPS with each weapon they hit dummies with (direct weapon hits only, not burns or traps; pauses over 2 s don't count against the DPS), with Reset (every lane and your own weapons) and Hide ✓. Time-to-kill tables for the balance pass ✓ ([docs/ttk-tables.md](docs/ttk-tables.md)): every damaging defense and weapon against every ordinary kind and armor set by math (TtkRules: the real hit, status, armor and crit rules with the enemy held in reach), and every defense measured live in the range beside it (tests/TtkLive.luau), so the gaps show what the math leaves out (wall slams, time out of a zone, Ogres and Shamans shutting traps off).

## Lobby
Shaped like a gear (2026-11-04 review): a round, open spawn hub in the middle, with the spokes as wings: one per map (its pad; the party leader picks the stage on the pad's card), the Testing Range, Versus, the VIP lounge and the cosmetics shop. Until more maps exist, the spare spokes hold modes and shops. The hub holds the loadout stall, unlock viewer, leaderboard and daily goals board. ✓ 0.4.14.0 (basic, built in code): 8 spokes behind signed archways, the maps in front of the spawn (three closed map spokes; Tinker's Keep, a test level, has its pad beside the Testing Range's since 0.5.2.2; closed spokes wear a metal roller shutter), Testing Range, Style (kiosk and mirror), Versus (closed), VIP lounge (open to all until its pass), Training (0.4.14.1: the training yard); kiosks open the Unlocks, Daily Goals and Style menus. ✓ 0.4.14.1 training yard (user picked: weapons in the lobby, traps through a teleport, 0.4.14.2): standing in the Training spoke puts your loadout weapon in hand with the match's shoulder camera; three straw dummies (Goblin, Orc and Ogre size) never fall, pop every hit and status, wobble on hits and knocks, and a TRAINING panel shows the weapon's damage, hits and DPS with Reset. ✓ 0.4.14.2: a free Training pad at the spoke's entrance sends your party to the test range map in mode Training: only your own forms and open slots, free swaps anywhere, the map's own walking lane dummies (picking dummies stays the Sandbox pass's). ✓ 0.5.1.0 (playtest 2026-11-05) an enclosed building: no jumping out; the hub 22 high under a glass dome on brass ribs, ringed by a wooden ceiling; spokes roofed at 18 with a skylight strip; windows in every wall onto a yard tree between each pair of wings (birds perch there); wall lanterns. ✓ 0.5.2.0 (playtest 2026-11-05) a bigger cog: wider wings with two bays side by side (room to grow), Training moved away from the VIP lounge (swapped with the Testing Range), its dummies further apart. ✓ 0.5.3.0 the match shop's gnome shopkeeper behind every lobby counter (loadout stall and each kiosk): he tinkers, watches nearby players and waves when you open it. ✓ 0.5.3.1 (user 2026-11-06) each counter its own gnome, with his own colours, hat, beard and job: the Shop keeps the match's Tinker; Loadout an Armorer (horned steel cap, ginger braids, sharpens and checks a sword), Unlocks a Scholar (tall starry hat, spectacles, reads and turns pages), Daily Goals a Clerk (flat cap, pencil, inks and stamps sheets onto a pile), Season Pass a Jester (belled cap, ruff, juggles), Style a Dandy (feathered hat, lavender beard, combs it in a hand mirror, twirls his mustache). ✓ 0.5.4.0 (user 2026-11-06: things to do all in the hub, none in the wings; gameplay first, then decoration) the bounce corner, between the Map2 and Weapon Yard gates: a mat strip with the match's Swinging Log on an A-frame (knocks you along its swing and tumbles you), then three Spring Pads that throw you pad to pad into a pile of hay bales by the wall. ✓ 0.5.4.1 Goblin Bowling, between the Test Levels and Map3 gates (user 2026-11-06: roll a ball; best kept per server; 3 rolls a game): a raised wooden lane, press E at its rack to roll a ball the way you look (up to 12° off the lane, from where you stand); ten straw goblins at the far end, those knocked into the pit score; the server rolls the ball and counts the pit, so scores can't be faked. One bowler at a time (given up after 25 s without a roll); signs over the pit show the game on and this server's best game. ✓ 0.5.4.2 the dome climb, between the Weapon Yard and Style gates: stacks of crates by the wall, then planks hung from the ceiling on brass rods, five easy jumps (each 2.8 up, small gaps) to a railed perch at the dome's edge, 16.8 up, a view over the whole hub; the ceiling keeps everyone inside (no jump reaches the dome's ring); a fall lands in the hub. ✓ 0.5.4.3 seats (user 2026-11-06: spread round the hub, press E to sit, jump to get up): a campfire ring of four logs in front of the leaderboard (gaps toward the spawn and the board), a bench for three under the window behind the Daily and the Season counters, and a window bar with three stools behind the Loadout counter, looking out at the yard tree; bumping a seat never sits you. ✓ 0.5.4.4 the Core statue (user 2026-11-06: in the VIP lounge, not the hub): at the lounge's far end, the Core's glowing crystal floats on its corner over a marble and gold plinth, slowly turning and bobbing, with bronze goblins tumbling off it: one clings near the top, one hangs from a corner by one hand and swings, one falls head over heels beside it, one lies dazed on the carpet in front. ✓ 0.5.4.5 workshop clutter, low and by the walls, clear of every walk: a workbench corner behind the Unlocks kiosk (a half-built Spring Pad on the floor, its pad on the bench with a hammer and gears, a barrel), a log for a Swinging Log on sawhorses with gears and a barrel behind the leaderboard, a crate, barrel or crate stack behind the Loadout, Daily and Season counters. ✓ 0.5.4.6 (user 2026-11-06) a banner over every archway in its spoke's colour with its icon (closed maps grey with a lock), on a brass rod; the trophy wall above the windows: two plaques either side of each wall lantern with the bosses' heads (Siege Troll, Goblin Warchief, Ogre Siege Engine, in front of the spawn), the Core skins' crystals, gold cups, crossed swords and gear medals. ✓ 0.5.4.7: three goblin sweepers walk arcs round the spawn sweeping (broom swishes); bump one and it flies head over heels, lies dazed on its back, gets up and walks back; the campfire crackles. ✓ 0.5.71.0 goblins over toys (user 2026-11-12, a friend's idea: kicking goblins is the fun): the bounce corner and Goblin Bowling are gone (the dome climb stays); ten goblins walk the hub, the three sweepers and seven broomless wanderers, on arcs clear of the counters and seats and off the gates' paths.
A decorated social hub: queue pads (Survival ✓, Endless, weekly Challenge, Testing Range ✓; Versus after launch), group forming (pad parties ✓), loadout stall ✓, unlock viewer, cosmetics shop and equip spot, achievements and daily goals board, VIP lounge, optional minigames.

## Look and feel
- Bright, chunky, cartoony low-poly in a standard Roblox style, kid-friendly classic fantasy. Saturated colors, bouncy animations, confetti hits.
- Theme: fantasy keeps run by gnome tinkerers (which is why the defenses mix contraptions and rune magic), defended against goblins, orcs and ogres.
- Names (2026-11-02): cartoony fantasy RPG, never toy-themed (no foam, cork, bonk, sparkle); every trap, tower and weapon name in this file follows it.
- Playful mood: wobbly enemies, springy traps, cheerful music.

## Design rules
1. Damage ≠ utility: slow or heavy weapons don't automatically do the most damage; stagger, armor damage and debuffs are their value.
2. Ranged pays for range: melee gets better damage efficiency or stronger crowd control. A melee hit puts off the enemy's next attack, once per attack (2026-11-11); the Bloodthirst thread heals melee forms off damage dealt.
3. No mandatory combos: traps enhance weapons, never complete them. Any weapon with unrelated traps must be viable.
4. Weapon threads change what the weapon does to enemies, not trap power (Killbox Mark is the small, consumed exception).
5. Healing, income, player-wide buffs and summons live in Support and Summoning forms, not weapons.
6. Buffs of the same kind don't stack their strongest effects, except across groups: a potion, gear and a trap's or thread's buff stack.
7. Crowd-control diminishing returns apply to every source.

## Open
- Weak spots per enemy.
- How Endless picks its maps.
- Data layer: a library such as ProfileStore or our own (decided in its task).
- All numbers (costs, cooldowns, caps, diminishing-returns timings).
- Explosive enemies: a Keg Goblin (keg blows where it dies, hurting defenses, players and enemies) was built and removed 2026-11-02: it punished killing it in your own killbox. If revisited, a softer take: the keg blows only on a hard knock or wall slam, rewarding a clever knock.

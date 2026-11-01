# Roadmap

## Versioning
`Status.Milestone.Step.SubStep`, stored in `src/shared/Version.luau`.
- **Status**: 0 = Alpha. Changes only when the user decides.
- **Milestone**: the milestone number below.
- **Step**: the task number within the milestone.
- **SubStep**: usually 0; bumped for fixes to a finished step.

Each finished task bumps the version and gets a commit. Each verified milestone gets a git tag `v<version>`.

## Milestone rules
- Build a vertical slice first: the thinnest playable version of the core loop, end to end.
- Every milestone ends with: 🤖 AI code review → fixes → 🎮 user playtest → tag.
- Tasks are sized for one chat each. ✅ = done.

## M0: Setup
- [x] 0.0.1.0 Toolchain, Rojo, Studio MCP, project skeleton, instruction files

## M1: Vertical slice (Survival, all systems, part of the content, no saving)
- [x] 0.1.1.0 Foundations: component binder, remote setup and validation helpers, Types and Config modules
- [x] 0.1.2.0 Map blockout: lobby with Survival pad, Toy Workshop arena (path, spawn, Core, Tumble Pit, floor/wall/ceiling grid surfaces), decide how map files live in the repo
- [x] 0.1.3.0 Match service: Survival pad queue (1–6), match start/reset, build/combat phase state machine, timers, ready-up, phase HUD
- [x] 0.1.4.0 Place split: lobby and match places in one repo (two Rojo project files, shared code), MatchService takes a party and an arena, match place self-starts a test match without teleport data, lobby queue hands off through a `Teleport` wrapper (logs only in Studio), update STUDIO_STATE/ROBLOX/CLAUDE docs
- [x] 0.1.5.0 Enemies and Core: server-driven kinematic enemy movement with client interpolation, path following, Core HP, lose on Core destroyed, Bumbler
- [x] 0.1.6.0 Waves and sizes: wave definitions in Config, Zipper and Brute, win after N waves, end screen, return to lobby (via wrapper)
- [x] 0.1.7.0 Fake physics: server-side knockback/launch arcs, return to path, Tumble Pit kills, size-based knockback resistance
- [x] 0.1.8.0 Weapon framework: equip, lobby pick (carried in teleport data) and build-phase swap, server-validated hits, player HP, enemies attack players, respawn, third-person and aim camera
- [x] 0.1.9.0 Weapons: Foam Blaster and Bonk Hammer, with their specials
- [x] 0.1.9.1 Playtest fixes: hammer and Brute tuning, walk speed, hammer grip, Core damage visual
- [x] 0.1.9.2 Juice: damage numbers, hit/blast particles, barrel tracers, recoil and shake, map z-fighting
- [x] 0.1.9.3 Weapon animations (code-driven, seen by all players), character faces the camera with combat mouse lock, pit kills players
- [x] 0.1.9.4 Weapon windups (hits land with the swing, pound and throw), slower hammer swing, hold to swing, upright hammer head
- [x] 0.1.9.5 Pit closed on all sides, ready-up countdown for the build phase, placeholder sound effects
- [x] 0.1.9.6 Lane split: branching path graph (waypoint Id/Next), enemies take each fork in turn; Toy Workshop forks mid-way and merges before the final stretch
- [x] 🎮 Checkpoint: fight waves with both weapons to a win or loss
- [x] 0.1.9.7 Own sound effects: Claude generates the files (`assets/sounds/`), the user bulk-imports them with Studio's Asset Manager, Claude finds the new ids and fills `Config.SOUNDS`
- [x] 0.1.10.0 Status engine: data-driven elements, statuses, stacks, durations, status combos, status visuals
- [x] 0.1.11.0 Surfaces: floor-cell surfaces, ticking, fading, surface combos, efficient replication and visuals
- [x] 0.1.12.0 Economy and placement: per-player wallet, split kill rewards, grid snapping on floor/wall/ceiling, place and sell in build phase, placement preview, build menu UI
- [x] 0.1.12.1 Lanes: enemies walk a random lane up to a tile off the path, lane cells tinted while placing, yellow preview for defenses that can't reach a lane (per-defense `reach`)
- [x] 0.1.13.0 Trap/tower framework and physics traps: triggers, cooldowns, targeting, defense HP, effect-zone previews while placing (from `reach`), Spring Pad, Wall Puncher, Bonker
- [x] 0.1.14.0 Element defenses: Sprinkler, Zapper Coil, Magma Dropper
- [x] 0.1.14.1 Defense and build sound files (`gen_sounds.py`), wired into Config; ids filled after import
- [x] 0.1.14.2 Sound ids for 8 of them (ZapCrackle still to import)
- [x] 0.1.14.3 ZapCrackle sound id
- [x] 0.1.14.4 Playtest fixes: coins panel clear of the player list, zone previews inset (no z-fighting), no flicker on hovering a defense, 2s stun immunity (Steady) after a stun
- [x] 0.1.14.5 Juggle: chained hits from different defenses mid-knock add damage and shared coins, "Juggle xN!" pop-up, traps re-arm early for juggled enemies, Spring Pad lift 70 → 50
- [x] 🎮 Checkpoint: build defenses and try combos
- [x] 0.1.15.0 Fantasy theme and enemy looks: rename Zipper/Bumbler/Brute to Goblin/Orc/Ogre and the Toy Workshop map to Tinker's Keep; a distinct cartoony model per size built from Parts in code, with named mount points (Head, Front, Chest) for armor; tumbling, hurt flash, status look and lunge keep working
- [x] 🎮 Checkpoint: judge the new enemy looks
- [x] 0.1.15.1 Enemy animations (client-side, procedural on the body parts): subtle hit reaction (recoil/squash by hit direction), attack wind-up and swing (Ogre club, Orc/Goblin swipe) synced to the lunge, status idles (Shock jitter, Ice slowed/stiff, Steady/stun wobble), walk bob per size
- [x] 0.1.15.2 Fixes: no stun lock (a stun it already has doesn't restart; overlapping stuns end `STUN_CHAIN_MAX` after the first); armor mount points sit on the Head and torso parts so armor follows the animations
- [x] 0.1.16.0 Armored modifier: armor pieces on the mount points, Heavy bonus, Shock- and Ice-only statuses, Shatter knocks off a piece, client-side debris
- [x] 0.1.16.1 Enemies burst into parts on death: each bone (head, arms, legs, weapon, body) flies off as a client-side chunk (Scatter, shared with armor debris)
- [x] 0.1.17.0 Enchanted modifier: aura framework, Swift and Jamming, Ogres and Jammers attack defenses, defense destruction
- [x] 0.1.18.0 Upgrades: 3 tiers per defense, upgrade/sell UI, refunds
- [x] 0.1.19.0 Surrender vote, full HUD pass (Core HP, wave, currency, timer), match flow polish
- [x] 0.1.19.1 Surrender button and vote panel move to the bottom right, clear of the weapon picker
- [x] 0.1.20.0 Live teleport: user publishes both places to one game; reserved servers, server-validated teleport data, return to lobby, teleport failure retries
- [x] 0.1.20.1 Place ids of the published experience in `Config.PLACE_IDS`
- [x] 🎮 Checkpoint: queue in the published lobby, play a match, return to lobby
- [x] 🤖 0.1.21.0 AI code review of M1, fixes: stunned enemies walk back after a knock (no snap), walking back across a pit drops them in, combos that end a stun start stun immunity, party members still teleporting in count for ready-up and surrender, a failing match tick no longer stops the match, teleports skip players who left, no double queue during a live teleport, recoil settles back instead of drifting the aim, hover highlight survives selling, crosshair hits enemy bodies, bounded character-setup waits
- [x] 0.1.22.0 Server movement checks: weapon ray origins, special centers, `BUILD_RANGE` and enemy targeting use a server-trusted position (MoveRules shadow that follows the root part at most `MOVE_SPEED_SLACK`× walk speed sideways and `MOVE_RISE_SPEED` up), so teleports and speed hacks only act from where an honest player could be
- [x] 0.1.23.0 Movement anti-cheat: the trusted position (MoveRules.step) moves at `MOVE_SPEED_SLACK` 1.1x walk speed plus a `MOVE_BURST_TIME` catch-up budget for lag bursts, stops at solid arena/defense parts (hopping walls a jump could clear), rises no higher than a jump over its last floor and sinks after `MOVE_AIR_TIME` without one; a root part over `MOVE_SNAP_DISTANCE` from it for `MOVE_SNAP_TIME` is snapped back. MCP-tested from the client: teleport, 2x speed, noclip and hover all get pulled back; honest 20-22 studs/s, jumping and a 15-stud lag burst never snap
- [x] 🎮 Checkpoint: move, jump and fight normally (ideally with a 2-player test server or simulated lag) and report any snap-backs (published places, 3 waves under clumsy lag, no snap-backs)
- [x] 0.1.24.0 Review leftovers: "First" tower targeting compares route distance left to the Core (`EnemyRules.leftToEnd` maps a lane distance onto its center route, so lanes at corners and fork branches compare fairly); Survival waves moved to server-only `src/match/server/SurvivalWaves.luau`, and `MatchRules.parseSetup` checks the shared `Config.SURVIVAL_MAPS`
- [x] 0.1.25.0 Performance pass: client enemies mirror attributes into a table (cached attribute names), skip posing off-screen enemies and pose far ones every `ENEMY_FAR_ANIM_INTERVAL` (spring sub-stepped); Core writes only while animating; server defenses share `EnemyService.snapshot()` (bodies built once per frame), enemy attacks check every `ENEMY_ATTACK_TICK` with target lists built lazily, and `DefenseService.bodies` is cached
- [x] 0.1.25.1 Playtest fix: attacks go where the character faces (turning at most `AIM_MAX_YAW` 10° toward the crosshair, which the shoulder camera sits beside), pitched toward it; the crosshair always aims (no more free-mouse shots); the blaster arm pitches with the aim (the user's camera, other players' `AimPitch` after a shot)
- [x] 0.1.25.2 Playtest fix: the mouse stays locked to the crosshair in the build phase too (placing and the defense card aim at screen center); left Ctrl toggles a free cursor (Alt beeped); B opens the build menu and weapon picker with a free cursor, closing on a pick; every HUD button shows its key: [F] Ready, [P] Surrender (press twice), [Y]/[N] vote, [1-9] defenses, [U]/[X] card
- [x] 0.1.25.3 Cursor key hint above the special bar: "[Ctrl] Free cursor" / "[Ctrl] Lock cursor" (CameraController.cursorHint), hidden while dead, aiming or in the B menu
- [x] 🎮 User playtest of M1, then tag (solo in the published game, 2 clients in Studio)

## M2: Runs, shop and core rework
Roguelike loadouts and the shop, then the core systems of the 2026-11-01 design review on Tinker's Keep (DESIGN: Run structure, Monetization, Weapons, Threads and perk cards, Elements and statuses, Defenses), so later content is built on the final systems.
- [x] 0.2.1.0 Loadout model: `starter` flag per defense/weapon (LoadoutRules pools), match LoadoutService (weapon + 6 trap slots as `Slot1-6` player attributes), keys 1-6 show only the loadout, server placement checks it, teleport data carries the starter picks (`traps`, validated: starter only, max 3, no repeats; lobby sends `Config.DEFAULT_TRAPS` until 0.2.2), test matches get `Config.TEST_TRAPS` (all 6 defenses)
- [x] 0.2.2.0 Loadout menu (B, shared `LoadoutMenu`): starter weapons on top, the 3 starter slots over a grid of the starter traps (pick a slot, then a trap; a trap in another starter slot trades places for free), `RequestSetStarterTrap`; free until wave 1 starts, then `Config.LOADOUT_SWAP_COST` coins per swap (build phase only, LoadoutService); replaces the side weapon picker; the same menu at a `LoadoutStall` in the lobby (E prompt, closes when you walk away)
- [x] 0.2.3.0 Shop stall on Tinker's Keep (`ShopStall` + `NoBuild` marker; client-built stall, roller shutter rolls up for the build phase and slams down with a clang and bounces, E prompt opens `ShopMenu`); ShopService: `Config.SHOP_OFFERS` random offers per player per build phase (both pools, not owned), per-item `price`, one `SHOP_REROLL_COST` reroll, a trap goes into an empty slot or, with all full, the picked one, a weapon replaces the current one (`RequestBuyOffer`, `RequestRerollShop`, at a stall only); test matches start with 4 traps so the shop can fill slots
- [x] 0.2.4.0 Robux placeholders: `Common.Marketplace` (server prompts after its checks, one ProcessReceipt hands receipts to per-product `onPurchase` grants, granted receipts remembered per server; id 0 = placeholder, faked as bought in Studio, refused live; `paidRandomAllowed` via PolicyService), `Config.PRODUCTS` (ShopReroll, BuyIn); Robux reroll after the gold one (`RequestRobuxReroll`, `ShopPaidRandom` attribute hides it), reroll odds per item under the button (`ShopRules.rerollOdds`)
- [x] 0.2.5.0 Defeat buy-in: the first Core fall clears the wave and opens phase `BuyIn` (end-screen offer, [Y] buy / [N] decline via `RequestBuyIn`); `MatchRules.buyInEndsAt`: open at most `BUY_IN_MAX_TIME` 60 s, 15 s from the first decline, 3 s once all declined, +5 s once when a purchase prompt opens; one `BuyIn` purchase puts the Core back to its wave-start HP and retries the wave after a fresh build phase ("SECOND CHANCE" banner); a second fall or the offer running out loses
- [x] 0.2.5.1 Map look (visual only): grass/dirt floor (muted, so lane tints, zone previews and surfaces stay readable), cobblestone path, grey Brick walls (built-in material; a custom large-brick MaterialVariant only if the bricks look too small), red Brick roofs, stone Core pedestal, glowing crystal Core (spin, light, damage flash kept); no z-fighting
- [x] 0.2.5.2 Map layout: inner walls raised 12 → 16, roofs at 16 span wall to wall over each corridor with no pillars (grid sizes in `GRID_CELL_SIZE` multiples, flush without z-fighting), open stone archways in the inner walls as player shortcuts (check enemies knocked through one walk back to their lane; MoveRules passes them); stone trim: end caps on free wall ends (Brick runs vertical on end faces, no UV rotation on Parts) and coping on wall tops, slightly proud so nothing is coplanar; shop stall moved a few studs off the wall (keep its NoBuild marker and grid cells in step); note the extra ceiling space for the M2 balance task; follow-up: decorative wooden knee-brace frames (posts, tie beam, braces) under each roof end, inside the grid-cell margins, non-colliding
- [x] 0.2.5.3 Shop polish and shopkeeper: unsquished sign text, no z-fighting on the stall; a gnome tinker built from Parts in code (enemy style), procedural idles (bob, looks at the nearest player, tinkers) and local reactions (wave on open, cheer on a buy, shrug on a reroll, head shake when you can't afford it)
- [x] 0.2.5.4 UI restyle: one look for the HUD and every menu (panels, fonts, colours, icons), a layout that scales from phone to desktop inside the safe area; wood-and-brass look (shared `Ui` module: colours, panels, menus with a title plaque, buttons, bars, coin and Core icons), one UIScale from the safe area (0.55-1.25 of a 1280x720 layout), key hints only with a keyboard, touch-only layout keeps the bottom corners free (surrender top left, build menu top right with shorter slots)
- [x] 0.2.5.5 Mobile controls: touch buttons for attack, special, aim, ready, build, loadout and surrender, tap to place, a free-cursor equivalent; new weapons and menus from here on get touch input too. `TouchControls`: round buttons bottom right around Roblox's jump button (64-80 px, up to 1.25x on tablets), Roblox thumbstick and camera drag kept; Attack is a pad that doesn't take the touch (hold fires, the same finger turns the camera); Special and Aim (toggle) in combat; Loadout and Ready in the build phase; while placing, a tap on the world moves the preview there (Place / Turn / Cancel), a tapped defense gets its card; no free-cursor toggle (touch never locks one); touch layout follows the last input on touch+keyboard devices; same code paths and remotes as the keyboard
- [x] 0.2.5.6 Lighting: Atmosphere, Sky, lower warmer ambient and sun angle, Bloom/grading tuned for the crystal and portal; try Technology Future (Studio-only switch in open places, project files set it; STUDIO_STATE); covered corridors stay readable (lane tints, previews, enemies), with fill light under the roofs if needed; check low graphics quality and a phone. Done in both project files (same look in the lobby): Future, Soft style, afternoon sun (ClockTime 15.8, latitude 35, warm ColorShift_Top), global shadows, warm Ambient/OutdoorAmbient, light warm Atmosphere haze, default Sky with a bigger sun, Bloom over threshold 1.4 so mostly Neon (crystal, portal) glows, mild ColorCorrection, Retro ColorGrading, faint SunRays; no new lights. Not seen yet (Studio MCP viewport renders black): corridor readability, bloom strength, Future vs Voxel, low quality and phone are for the 🎮 playtest; fill light under the roofs only if they read too dark
- [x] 0.2.5.7 Touch-sized menus: on phones (UI scale 0.55) the build slots (~15 px), defense card Upgrade/Sell (~19 px), Ready, Surrender and vote buttons and the shop/loadout/end-screen buttons are too small to tap; on touch screens make every tappable button at least about 44 px (e.g. bigger slots or a slot strip, card buttons in the touch cluster, larger menu buttons) without overlapping the HUD or `TouchControls` at 812x375 and 1024x768. Done: `Ui.tap` (touch buttons at least `Ui.TAP` = 80 panel px, 44 px at scale 0.55, 64 px on a tablet); build slots a 3x2 grid top right under the hint; the defense card top left under Surrender with Upgrade (UpperJump) and Sell (in Loadout's place) as touch buttons; HUD Ready hidden on touch (the touch Ready shows the count); Surrender 44 px tall, the vote panel a row with big Yes/No; shop and loadout 640 wide with tall buttons and a round X (`Ui.closeButton`) and touch controls hidden while a menu is open; menus take taps on their background; end-screen buttons tall. Checked with forced touch layout and scale in a playtest, mapped to 812x375 and 1024x768 safe areas: no overlaps, desktop sizes unchanged. Roblox's player list is off while the touch layout is on (it opens over the slot grid). Not checked on a real device
- [x] 🎮 Checkpoint: pick a loadout in the lobby, buy and reroll in the shop, lose and buy back in (2 clients for the buy-in timers); judge the map look, trim, roofs, archways, lighting, shopkeeper and UI, and try it on a phone (Studio: Test > Device emulator, a phone in landscape, or Roblox on a real phone after publishing; check attack hold + drag turns the camera, tap-to-place, the Aim toggle, and that the small menu buttons are tappable) (2026-10-31 with friends: no bugs; feedback below)
- [x] 0.2.5.8 Loadout and shop redesign: a new player didn't see that they were filling slots. Both menus share a pinned "Your loadout" bar (weapon slot + slots 1-6 matching the keys, numbered, with icons) under the items to choose from (starter pool / the 3 offers); tap an item and it flies into the first empty slot, with none empty the slots wiggle with "Pick a slot to replace"; mock it up for the user first. Shared "denied" toast (`Ui`) with the reason for refused actions (not enough gold, can't build here, shop closed…). While the shop or loadout menu is open, 1-6 and the build menu don't start placing (the shop closed when a friend pressed one) and show the toast instead. Done: `LoadoutBar` (shared) makes the bar (W + 1-6, starter and shop groups with notes, status pill over it, wiggle, picked rim, faded locked slots, fly-in with a pop) and the item buttons; icons are colour tiles with initials, a thick edge for the surface (floor bottom, wall left, ceiling top), round for weapons (no art yet). Tapping a slot first picks where the next item goes. `Ui.toast` (red pill top center, over menus) for shop/loadout refusals, place problems, upgrade problems, "Close the shop/loadout to place traps" and "Shop closed · the wave started". Same remotes. On touch the weapon slot is as wide as the others so every slot is 44x44 px at scale 0.55; both menus fit a 296 px tall phone safe area. MCP-tested in both places; the paid swap after wave 1 only on the client (Wave faked locally, the server's swap pricing is unchanged); buying with all slots full needed locally faked full slots (only 6 traps exist, so a real full loadout leaves nothing to buy)
- [x] 0.2.5.9 Dazed instead of defense HP: no defense HP or destruction; Ogre and Jamming hits Daze a defense (off for a few seconds, visible effect, `Config`), the 12 `maxHp` upgrade lines get another stat, DefenseHit/DefenseBreak sounds become a daze sound; DESIGN already updated
- [x] 0.2.5.10 Upgrade and sell in combat: the defense card (point at a defense, U/X, tap on touch) works in both phases; placing stays build-phase only; keep it out of the way while fighting (e.g. only within `BUILD_RANGE` and not while attacking or aiming). Done: in combat the card shows for defenses within `BUILD_RANGE` (`BuildRules.inReach`, also checked by the server from the trusted position; any distance in the build phase), not while aiming or for `Config.MANAGE_ATTACK_PAUSE` 1 s after an attack or special, at the build menu's spot; on touch only after a tap on a defense (an attack clears it), Upgrade over Special (hidden meanwhile) and Sell in the free UpperSecond slot (`TouchControls.setSlot`). MCP-tested on desktop: U upgrades and the card shows mid-wave, hides 1 s after a special, server refuses at 76 studs and sells at 41; touch layout not tested
- [x] 🧭 Design and plan review with the user (2026-11-01, no version bump): DESIGN.md rewritten to the merged vision (pathfinding and the Barricade, rounds and perk cards, Combo Multiplier, weapon frameworks without specials, the new roster with playful names, no Robux power; reactions, surfaces, Juggle, Armored and Enchanted kept); open tasks rewritten
- [x] 🧭 Monetization and checkpoint review (2026-11-01): Roblox's tourist/local approach replaces "no pay-to-win" (DESIGN: Monetization); Second Chance and the Robux reroll stay; the loadout/shop/Dazed/mid-wave checkpoint merges into the core rework checkpoint
- [x] 🧭 Progression review (2026-11-01): saved progression rebuilt around the products (contribution XP, auto-levels, mastery stars, account level and reward track, Cogs, achievements and titles, daily goals, cosmetics inventory, season pass), plus player buffs, defense modifiers and analytics (DESIGN: Saved progression, Monetization)
- [x] 0.2.6.0 Monetization groundwork (no new products): prices read with `GetProductInfoAsync` instead of `robux` in `Config.PRODUCTS` (ids only, so Managed Pricing works); game passes in `Marketplace` (`Config.PASSES`, ownership check and cache, prompt, purchase-finished grant, faked in Studio); rewarded-ad wrapper (`AdService`, an offer hidden while ineligible); contextual offer helper (one offer at a time, cooldown per offer, never blocks play); `Analytics` wrapper over `AnalyticsService` (economy and funnel events) logging coins, Second Chance, rerolls, rounds reached and quits
- [x] 0.2.7.0 Modifier layers: player buffs (speed, damage, resistance; same kind doesn't stack, strongest wins; `MoveRules` uses the buffed walk speed) and defense modifiers (cooldown and power multipliers); Jamming and Dazed move onto the defense layer. Done: pure `ModifierRules` (buffs and defense modifiers per source, a source replaces its own); `BuffService` (Speed sets walk speed and the movement check, Damage scales weapon hits and specials, Resistance cuts damage taken, capped at `Config.BUFF_MAX_RESISTANCE`; `BuffSpeed`/`BuffDamage`/`BuffResistance` player attributes); `DefenseService.modify` (cooldown multipliers multiply, power scales `strike` damage, `off` stops firing), Dazed and Jamming are modifiers (DazedUntil/Jam still mirror for clients); Studio `DebugBuffPlayer`/`DebugModifyDefense` bindables. MCP-tested: strongest Speed wins and expires (walk 30 → 24 → 20), a Daze held a lane Spring Pad off exactly 4 s mid-wave; the cooldown multiplier only through pure tests (the Core fell before timing it)
- [x] 0.2.8.0 Status merge: add Slowed (the Goo surface now applies it), Rooted, Staggered, Rusted, Exposed, Weakened, Hushed and Bruised with visuals; enemy Dazed becomes Staggered (Bonker); remove Stiff, Petrified, Oiled, Slimed, Oil Slick, Blaze and Crumble; per-effect crowd-control diminishing returns replace Steady (heavy enemies resist displacement); Rusted doubles armor damage, Hushed switches auras off; `family` per defense; Sprinkler becomes a ceiling area trap, Zapper Coil also fits floors
- [ ] 0.2.9.0 Weapon frameworks: weapon config split into framework + form data (DESIGN: Weapons); remove specials (Ground Pound, Foam Burst), the special bar and the Special key/touch button; tap/hold/release input; Bonk Hammer as Blunt (Staggered), Foam Blaster as a Crossbow burst (light Rusted), Unarmed as a form
- [ ] 0.2.10.0 Combo Multiplier and score: on a kill, the number of distinct statuses raises its coins and score (curve in Config); "Combo xN" pop-up beside Juggle; score on the HUD and end screen
- [ ] 0.2.11.0 Rounds and perk cards: thread data model (compatible families/forms, 2 Specializations per trap form, weapon Technique + Infusion or Synergy, no duplicates, applied through the modifier layers and hits); after each won round every player picks 1 of 3 (touch-friendly; the build phase waits for picks or a timer); first set: Cleave, Rapid Tempo, Concussive, Finisher, Cinder, Frost, Storm, Shatterpoint, Livewire, Pinball, Specializations for built families, the Ironclad and Glowing Dares, a few run boons; mock up the card menu for the user first
- [ ] 0.2.12.0 Grid pathfinding: pick the approach with the user (flow field over floor cells recommended); enemies route from spawns to the Core over walkable cells, recomputed when placements change; lanes, walking back after a knock, "First" targeting and lane tints follow the routes; placement refused if it would seal every route; replaces `PathGraph` routing
- [ ] 0.2.13.0 Barricade: always available (no slot), costs coins, has HP, enemies hit Barricades in their way; placement QoL (snapping, drag to place a line, quick turn, preview of the new route before placing, touch too); selling refunds part
- [ ] 0.2.14.0 Tourist products I (the user reviews exactly how each is offered and works first): Coin Pouch and Team Pouch (on "not enough coins" in the build phase), Quick Revive (when downed), perk reroll / 4th card (at the perk pick), Speed Boots (a player buff for a run); Second Chance gets its free ad path
- [ ] 0.2.14.1 Sound files for the Barricade, perk cards, Combo pop-up, new statuses and offers (`gen_sounds.py`); ids after import
- [ ] 🎮 Checkpoint: build a killbox with Barricades, pick perk cards, chase Combo Multipliers, fight without specials, try the offers (phone too); a new player understands the loadout and shop menus, Dazed defenses, upgrading and selling mid-wave
- [ ] 🤖 AI code review of M2
- [ ] 🎮 User playtest of M2, then tag

## M3: Content I
First set of the new roster (DESIGN: Defenses, Weapons), each trap with 3 upgrade tiers and its threads, then enemies and balance.
- [ ] 0.3.1.0 Rune traps: Goo Patch, Hot Coals, Mouse Trap, Snap Tiles
- [ ] 0.3.2.0 Elemental and Kinetic traps: Frost Blower, Flame Spout, Rust Sprayer, Grabby Claw
- [ ] 0.3.3.0 Sentry and Mechanical: Dart Popper, Cork Ballista, Wrecking Ball
- [ ] 0.3.4.0 Weapons: Foam Sword, Sparkle Wand, Suction Longbow (Marked), Boomerang
- [ ] 0.3.5.0 Threads for the new forms: Specializations, the rest of the Techniques and Synergies that have sources, more Dares
- [ ] 0.3.5.1 Sound files for the new forms; ids after import
- [ ] 🎮 Checkpoint: the new traps, weapons, threads and their reactions
- [ ] 0.3.6.0 Auras: Mending, Warding, Gloom (a player debuff through the buff system)
- [ ] 0.3.7.0 Enemy tags: Ranged and Caster enemies, the Elite modifier
- [ ] 0.3.8.0 Boss design with the user (look, attacks, which round), then the boss
- [ ] 0.3.8.1 Overclock (the user reviews it first): team-wide defense modifier for one wave, offered before a boss wave or when the Core is low
- [ ] 0.3.9.0 Rounds and balance: rounds per run, pools and starter split, shop and swap prices, Dare rewards; ceiling cells grew (roofs in 0.2.5.2, Sprinkler on ceilings), so check ceiling traps aren't too strong; 2026-10-31 playtest: not enough gold to try things and too easy
- [ ] 🤖 AI code review of M3
- [ ] 🎮 User playtest of M3, then tag

## M4: Saved progression
Profiles first, then the progression systems, then the lobby they live in, then everything sold on top of them (DESIGN: Saved progression, Monetization). Every monetization task starts with the user reviewing how it's offered and how it works.
- [ ] 0.4.1.0 Data layer: pick the library with the user (ProfileStore or our own); session-locked profiles with a schema version and migrations, saved on leave, teleport and shutdown, handed between lobby and match; permanent purchases saved before `PurchaseGranted` (durable receipts); a Studio-safe mode that doesn't touch live data
- [ ] 0.4.2.0 Form XP and levels: contribution XP (damage, kills, statuses applied, crowd control landed, a flat amount per round won for each equipped form, Unarmed too), automatic levels raising stats up to a cap, levels applied in matches, XP banked on the end screen
- [ ] 0.4.3.0 Mastery stars: XP past the cap earns stars per form, shown on its icon (skin unlocks hook in with cosmetics)
- [ ] 0.4.4.0 Account level and reward track: account XP per run, a level-up moment, the track's rewards (Cogs, titles, cosmetics as placeholders until 0.4.8)
- [ ] 0.4.5.0 Cogs and unlocks: Cogs from runs and the track, lobby unlock viewer with unlock prices, unlocked forms join the starter pool, one-time shop previews of locked forms
- [ ] 0.4.6.0 Achievements and titles: data-driven achievements, free titles, one equipped title over your head
- [ ] 0.4.7.0 Daily goals and streak: a few daily goals and a login streak paying Cogs and XP
- [ ] 0.4.7.1 Balance: an unlevelled player can still win a run; level curve, Cog prices, daily payouts
- [ ] 🎮 Checkpoint: level forms and your account, earn Cogs and unlock a form, earn a title, do daily goals
- [ ] 0.4.8.0 Cosmetics inventory: owned and equipped cosmetics in the profile; hooks for confetti effects (`Scatter`/`Effects`), trap and weapon skins (palettes and variants in `DefenseModel` and weapon models), Core skins; mastery stars unlock form skins; first free items from the reward track
- [ ] 0.4.9.0 Basic lobby hub: layout with spots for the unlock viewer, cosmetics shop and equip spot, achievements and daily goals board, and the VIP lounge (full decoration in M7)
- [ ] 0.4.10.0 Game passes (user reviews first): VIP (lounge, gold title and chat tag, VIP confetti, run-start coins), Double XP, Loadout Presets, Extra Starter Pick
- [ ] 0.4.11.0 Tourist products II (user reviews first): Keep It, XP Boost and Party XP Boost, double-XP ad reward
- [ ] 0.4.12.0 Cosmetics shop (user reviews first): confetti effects, trap and weapon skins, Core skins
- [ ] 0.4.12.1 Emotes: animation assets (made and uploaded with the user), emote wheel (touch too), sold in the cosmetics shop
- [ ] 0.4.13.0 Season pass (user reviews first): season XP, free and paid tracks, season timing in Config (first season at release)
- [ ] 0.4.13.1 Sound files for level-ups, unlocks, achievements and the lobby; ids after import
- [ ] 🎮 Checkpoint: passes, cosmetics, emotes, season pass and the lobby hub
- [ ] 🤖 AI code review of M4
- [ ] 🎮 User playtest of M4, then tag

## M5: Maps and runs (to be planned)
Checkpoints, Castle Keep, Cathedral Gardens, Night Market, multi-map runs, Flying enemies (and their rule for Barricades and floor traps), difficulty tiers, the rest of the roster (Ricochet, Support, Summoning and the remaining forms).
- [ ] 🤖 AI code review of M5
- [ ] 🎮 User playtest of M5, then tag

## M6: Versus (to be planned)
Balanced team queue (1v1 to 6v6), uneven-teams vote with handicap, mirrored maps, synced phases, endless scaling waves, sending enemies, team surrender, last team standing.
- [ ] 🤖 AI code review of M6
- [ ] 🎮 User playtest of M6, then tag

## M7: Basic release (to be planned)
Gamepad controls, the full lobby hub (decoration, group forming, minigames), real Robux products and Managed Pricing (set up by the user), more cosmetics, leaderboards, the first season, art and audio pass, effects, tutorial hints, balance, performance.
- [ ] 🤖 AI code review of M7
- [ ] 🎮 User playtest of M7, then tag

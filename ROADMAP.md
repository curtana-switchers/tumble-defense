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

## M2: Content (to be planned)
- Loadout menu (from the M1 playtest): B opens a grid menu to pick the active weapon and fill the defense loadout slots (today B only frees the cursor for the side panels)
The other 6 defenses (Flame Vent, Goo Spitter, Dart Wall, Frost Blower, Oil Dripper, Petrify Lantern), the other 4 weapons with specials (Zap Gloves, Frost Spear, Splash Launcher, Ember Bow), the Mending/Warding/Gloom auras, and the remaining statuses, surfaces and combos.
- [ ] 🤖 AI code review of M2
- [ ] 🎮 User playtest of M2, then tag

## M3: Persistence (to be planned)
DataStore profiles, per-item XP from damage and kills, XP spending on stat levels, leveling UI, applying levels in matches.
- [ ] 🤖 AI code review of M3
- [ ] 🎮 User playtest of M3, then tag

## M4: Challenge mode (to be planned)
Balanced team queue (1v1 to 6v6), uneven-teams vote with handicap, mirrored arenas, synced phases, endless scaling waves, sending enemies, team surrender, last team standing.
- [ ] 🤖 AI code review of M4
- [ ] 🎮 User playtest of M4, then tag

## M5: Basic release (to be planned)
Mobile and gamepad controls (the HUD and menus also need a phone-sized layout: found in the 0.1.19 playtest), art and audio pass, effects, tutorial hints, balance, performance.
- [ ] 🤖 AI code review of M5
- [ ] 🎮 User playtest of M5, then tag

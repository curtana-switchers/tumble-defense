# Roadmap

Open work only. Finished tasks are in [roadmap_completed/](roadmap_completed/), one file per milestone (`M5.md`); read one only when a task needs its history.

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

## Ideas to consider (user 2026-11-03, not decided; review when planning the tasks they touch)
- Unarmed as kicks only, no punching (user 2026-11-05, considering).
- Victory screen: Continue, Retry; then Endless, Retry Higher Difficulty.
- Maps and difficulties: decided 2026-11-06 (DESIGN: Maps and progression). Later: an Endless pad in the hub (a run across maps until the team loses), once several maps exist; Tinker's Keep as the tutorial map (on a flying island?).
- Independent trap, weapon and player levels: traps and weapons level off kills (decided for 0.4.2.0), players level off victories.
- Victories grant rewards; currencies spent in the lobby.
- A pass whose progression ties into player XP and trap/weapon XP, tiers unlocking cosmetics.
- Each map has a Spawn Room near the Core for safe respawns; the shop near the Core too.
- Challenge mode (user 2026-11-03): a preset loadout and map built around the day's goals.
- Storm Cloud rework (user 2026-11-03): its flashing isn't liked and it doesn't read as a trap; new look ideas together when it's picked up.

## M5: Maps and runs
Planned 2026-11-05 (user: lobby first; the whole roster, traps and weapons; difficulty tiers and maps per run decided at their tasks). Every new form comes with its icon, Codex entry, unlock and shop entry, threads it fits and TTK rows. Later: a Cog sink (maybe a lobby gamble) once Cogs pile up.
- [ ] Build stages' looks (base, framing, structure; the 3 s timing is in, user 2026-11-08)
- [ ] Funnel-into-one-lane option near the Core on 2+ lane maps (user 2026-11-08; with the new maps)
- [ ] 🎮 Checkpoint: the new weapons
- [ ] 🎮 Checkpoint: the new traps
- [ ] 🎮 Checkpoint: Castle Keep, checkpoints, the pads, difficulties and emblems
- [ ] 🎮 Checkpoint: the new maps and flying enemies (then decide with the user: more maps toward 12, and when the Endless pad comes)
- [ ] 0.5.37.0 🎮 Weapon animation fixes, approved visually by the user before ticking (playtest 2026-11-09): Spear and Halberd left hand is inside the body; Greatsword left hand isn't on the sword; Twin Daggers' swipes aren't good; Maul swings sideways (inspired by a big side-to-side hammer swing); Sunbeam Staff fires an actual beam instead of pulses
- [ ] 0.5.38.0 🎮 Castle Keep rework, direction from and approved visually by the user (playtest 2026-11-09: all the maps need work)
- [ ] 0.5.39.0 🎮 Cathedral Gardens rework, direction from and approved visually by the user
- [ ] 0.5.40.0 🎮 Night Market rework, direction from and approved visually by the user
- [ ] 0.5.41.0 Thread offers (playtest 2026-11-09): always 3 good offers, each one flippable to a Dare (Dares always an option, also for a card that's a fallback); a way to always have 3 offers (ask the user: threads for what's in the loadout bar once there are empty slots, many more general threads, or both); a click already held when the cards open can't pick one by accident
- [ ] 0.5.42.0 Combat feel (playtest 2026-11-09): melee weapons get some protection or other way to survive at melee distance, it's really punishing now (options for the user); Hook Crossbow pulls every size, with a downside or limit that keeps the fun (options for the user); looking at a tower stops the player attacking, find out if it's a bug and pick the best handling
- [ ] 0.5.43.0 Trap fixes (playtest 2026-11-09): cannonball bounces around as intended and doesn't disappear on hit; every War Banner upgrade raises its radius; gnomes attack about once a second by default; trap icons match the fixed orientations (Dragon Head's is upside down), keeping the approved icon style
- [ ] 0.5.44.0 Gnome armor and auras get visuals (playtest 2026-11-09)
- [ ] 0.5.45.0 UI fixes (playtest 2026-11-09): the on-screen shop offer sits under the TESTING button in the Range; proposing a surrender counts as your yes, no vote buttons for the proposer; a trap is bought with Cogs in the Loadout tab, unlocking it for good (the user meant this, not the shop box of 0.5.32.0)
- [ ] 🤖 AI code review of M5
- [ ] 🎮 User playtest of M5, then tag

## M6: Versus (to be planned)
Balanced team queue (1v1 to 6v6), uneven-teams vote with handicap, mirrored maps, synced phases, endless scaling waves, sending enemies, team surrender, last team standing.
- [ ] 🤖 AI code review of M6
- [ ] 🎮 User playtest of M6, then tag

## M7: Basic release (to be planned)
Set `Config.TEST_BUILD` false for the public release (wipes test progress once, removes the test tools from Settings, the Sandbox needs its pass; create the pass first: STUDIO_STATE). Gamepad controls, the rest of the lobby hub (group forming, minigames; decoration is in M5), real Robux products and Managed Pricing (set up by the user), more cosmetics, leaderboards, the first season, art and audio pass (including a big polish pass on animations and models once everything is in, playtest 2026-11-05), effects, tutorial hints (user 2026-11-02: game tips on screen for certain situations outside the combat phase), balance, performance.
- [ ] All lobby goblins can be interacted with by players (user 2026-11-09: purely fun and cosmetic, can come much later; no rewards, as with other lobby toys)
- [ ] 🤖 AI code review of M7
- [ ] 🎮 User playtest of M7, then tag

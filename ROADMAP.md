# Roadmap

Open work only. Finished tasks are in [roadmap_completed/](roadmap_completed/), one file per milestone (`M5.md`); read one only when a task needs its history.

## Versioning
`Status.Milestone.Step.SubStep`, stored in `src/shared/Version.luau`.
- **Status**: 0 = Alpha. Changes only when the user decides.
- **Milestone**: the milestone number below.
- **Step**: the task number within the milestone.
- **SubStep**: usually 0; bumped for fixes to a finished step.

Open tasks carry no number, so they can be added or moved freely. A task gets its number when it finishes: the next Step after `Version.luau`, written on its line in `roadmap_completed/`. Each finished task bumps the version and gets a commit. Each verified milestone gets a git tag `v<version>`.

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
- [ ] Trap rentals replace one-time traps (user 2026-11-11: nobody used one-time traps): a shop offer rents a trap form into a loadout slot for this run (a swap into a form you may not own, leaning to unowned forms); Keep It still unlocks a rented form for good with Cogs. Remove one-time traps and their tray use (DESIGN: Loadout and shop)
- [ ] Potions and kits (user 2026-11-11): random shop offers sell consumables for coins, held in the match tray (keys 7-8) and used any time, also in combat, on touch too; potions (e.g. Healing Draught, Swiftness, Strength, Iron Skin; through the one buff system) and kits used on buying (e.g. Repair Kit, Barricade Bundle); Core Patch stays
- [ ] Consumable stock (later, with the other products before launch; user 2026-11-11): a saved inventory of potions and kits, bought as Robux products or earned (Cogs, daily goals or level rewards); bring at most 2 into a run, in the tray; none in Versus. Ask before the data model change
- [ ] Thread pick (checkpoint playtest 2026-11-11): the menu closes once you confirm, and can be reopened while the timer or lock-in countdown runs; your character can't move while it's open (no walking into pits)
- [ ] Gnomes (checkpoint playtest 2026-11-11): attack and other animations (procedural); bug: enemies near gnomes sink underground
- [ ] Enemy health bar when you hover over an enemy (checkpoint playtest 2026-11-11)
- [ ] Free cursor (checkpoint playtest 2026-11-11): clicking a trap toggles its card (upgrade, sell...) instead of attacking, in combat too (0.5.44.0 made combat clicks always attack; the crosshair keeps attacking)
- [ ] HUD shop offer panel: a gap between it and the Menu and Settings buttons (checkpoint playtest 2026-11-11)
- [ ] 🎮 Checkpoint: the rest of the 2026-11-09 playtest list, verified after the steps above (the Ricochet rework: the ball's look, wall bounces and pass-through damage balance; the sound pass: listen to the 0.5.43.0 sounds and say which to redo, louder or quieter; the thread card layout and Testing Range layout; the new weapons, traps, maps and flying enemies, checkpoints, pads, difficulties and emblems, thread builds, party and Dare races, shop panel and Preview, Codex, lobby extras, real phone, 2+ players, new account; then decide with the user: more maps toward 12, and when the Endless pad comes)
- [ ] Gnome types, only if gnomes still feel like a sure win after the checkpoint above (user 2026-11-11): each gnome rolls a visible type when it spawns (e.g. Scrawny, Sturdy, Champion; shown by size, hat or an icon) within about ±20% of the tuned stats; Hut upgrades shift the odds toward the better types. Otherwise drop this line
- [ ] 🤖 AI code review of M5
- [ ] 🎮 User playtest of M5, then tag

## M6: Versus (to be planned)
Balanced team queue (1v1 to 6v6), uneven-teams vote with handicap, mirrored maps, synced phases, endless scaling waves, sending enemies, team surrender, last team standing.
- [ ] 🤖 AI code review of M6
- [ ] 🎮 User playtest of M6, then tag

## M7: Basic release (to be planned)
Set `Config.TEST_BUILD` false for the public release (wipes test progress once, removes the test tools from Settings, the Sandbox needs its pass; create the pass first: STUDIO_STATE). Gamepad controls, the rest of the lobby hub (group forming, minigames; decoration is in M5), real Robux products and Managed Pricing (set up by the user), more cosmetics, leaderboards, the first season, art and audio pass (including a big polish pass on animations and models once everything is in, playtest 2026-11-05), effects, tutorial hints (user 2026-11-02: game tips on screen for certain situations outside the combat phase), balance, performance.
- [ ] 🤖 AI code review of M7
- [ ] 🎮 User playtest of M7, then tag

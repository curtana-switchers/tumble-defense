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
- Maps and difficulties: being reworked in M6 (user 2026-11-11). Later: an Endless pad in the hub (a run across maps until the team loses), once several maps exist; Tinker's Keep as the tutorial map (on a flying island?).
- Independent trap, weapon and player levels: traps and weapons level off kills (decided for 0.4.2.0), players level off victories.
- Victories grant rewards; currencies spent in the lobby.
- A pass whose progression ties into player XP and trap/weapon XP, tiers unlocking cosmetics.
- Each map has a Spawn Room near the Core for safe respawns; the shop near the Core too.
- Challenge mode (user 2026-11-03): a preset loadout and map built around the day's goals.
- Storm Cloud rework (user 2026-11-03): its flashing isn't liked and it doesn't read as a trap; new look ideas together when it's picked up.
- Prestige / New Game+ (user 2026-11-11, undecided): players restart their progress for titles and cosmetics.
- A VIP room on each map (user 2026-11-11, undecided).

## M5: Maps and runs
Planned 2026-11-05 (user: lobby first; the whole roster, traps and weapons; difficulty tiers and maps per run decided at their tasks). Every new form comes with its icon, Codex entry, unlock and shop entry, threads it fits and TTK rows. Later: a Cog sink (maybe a lobby gamble) once Cogs pile up.
- [ ] Bug (user 2026-11-11): enemies walk through a Barricade placed in the combat phase (maybe only one placed as the round starts).
- [ ] Bug (user 2026-11-11): a round ended while an enemy was still alive.
- [ ] Build while the thread pick waits (user 2026-11-11): place, upgrade, sell and shop during the Perk phase.
- [ ] Knockback for every enemy (user 2026-11-11): weight and size only shorten it (heavy enemies still move a little); bosses get a short Stagger instead. Replaces "heavy resist displacement" and armor's knock-to-Stagger rule.
- [ ] Boulder Cannon boulders follow the ground (user 2026-11-11): they fall into pits instead of flying over them and never hang in the air; real-looking hops and drops (faked physics, as everywhere).
- [ ] Cathedral Gardens: the passage through the South Door takes traps above the doorway (ceiling, user 2026-11-11).
- [ ] 🎮 Checkpoint: the rest of the 2026-11-09 playtest list, verified after the steps above (the Ricochet rework: the ball's look, wall bounces and pass-through damage balance; the sound pass: listen to the 0.5.43.0 sounds and say which to redo, louder or quieter; the thread card layout and Testing Range layout; the new weapons, traps, maps and flying enemies, checkpoints, pads, difficulties and emblems, thread builds, party and Dare races, shop panel and Preview, Codex, lobby extras, real phone, 2+ players, new account; then decide with the user: more maps toward 12, and when the Endless pad comes)
- [ ] 🤖 AI code review of M5
- [ ] 🎮 User playtest of M5, then tag

## M6: Difficulty stages and map groups (to be planned; user 2026-11-11, replaces Easy/Normal/Hard)
- **Map groups:** 12 maps in 3 groups of 4. Easy maps have one lane; normal maps several (like the current three); hard maps are larger, with **sub-cores**.
- **Sub-cores:** each holds one or more lanes closed. If it's destroyed, its lanes open from the next wave on and bring extra, tougher enemies. Players choose to defend it or risk letting it fall.
- **Difficulty 1-10 per map:** players start at 1; a clear opens the next. Clearing difficulty 1 opens the next map. The victory screen offers "Try next difficulty stage" (restarts the match at that stage); after 10 it offers Endless, open on that map from then on.
- **Rounds per stage** by map group: easy maps as many as it takes to bring in every enemy type (count them at the task), normal +5, hard +10.
- **Waves:** each wave brings in at most one new enemy type, spread out over the run.
- Rework emblems, unlocks, leaderboards, the pad card and saved clears for stages; update DESIGN (Maps and progression, lanes and map tiers). Ask before the data model change.
- **Wall and ceiling structures** (trap idea, user 2026-11-11): placeable wall and ceiling pieces so wall and ceiling traps work where the map has none.
- [ ] 🤖 AI code review of M6
- [ ] 🎮 User playtest of M6, then tag

## M7: Versus (to be planned)
Balanced team queue (1v1 to 6v6), uneven-teams vote with handicap, mirrored maps, synced phases, endless scaling waves, sending enemies, team surrender, last team standing.
- [ ] 🤖 AI code review of M7
- [ ] 🎮 User playtest of M7, then tag

## M8: Basic release (to be planned)
Set `Config.TEST_BUILD` false for the public release (wipes test progress once, removes the test tools from Settings, the Sandbox needs its pass; create the pass first: STUDIO_STATE). Gamepad controls, the rest of the lobby hub (group forming, minigames; decoration is in M5), real Robux products and Managed Pricing (set up by the user), more cosmetics, leaderboards, the first season, art and audio pass (including a big polish pass on animations and models once everything is in, playtest 2026-11-05), effects, tutorial hints (user 2026-11-02: game tips on screen for certain situations outside the combat phase), balance, performance.
- [ ] Consumable stock (with the other products; user 2026-11-11): a saved inventory of potions and kits, bought as Robux products or earned (Cogs, daily goals or level rewards); bring at most 2 into a run, in the tray; none in Versus. Ask before the data model change
- [ ] Redo the key bindings (user 2026-11-11; with the gamepad controls): go over every action's key with the user first.
- [ ] VIP extras (user 2026-11-11): a VIP-only daily chest (fancy, colourful, over the top, fun); a DJ booth in the VIP lounge that changes the lobby music for everyone; a VIP match pad holding every mode, which can invite anyone in the lobby to the party without them walking over. Ask before the chest's rewards and data.
- [ ] 🤖 AI code review of M8
- [ ] 🎮 User playtest of M8, then tag

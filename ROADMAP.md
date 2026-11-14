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
- Maps and difficulties: reworked in M6; Tinker's Keep becomes the tutorial's flying island map in M7 (decided 2026-11-13).
- Independent trap, weapon and player levels: traps and weapons level off kills (decided for 0.4.2.0), players level off victories.
- Victories grant rewards; currencies spent in the lobby.
- A pass whose progression ties into player XP and trap/weapon XP, tiers unlocking cosmetics.
- Each map has a Spawn Room near the Core for safe respawns; the shop near the Core too.
- Storm Cloud rework (user 2026-11-03): its flashing isn't liked and it doesn't read as a trap; new look ideas together when it's picked up. Left out of the 2x2 task (user 2026-11-13: the look is alright for now).
- Prestige / New Game+ (user 2026-11-11, undecided): players restart their progress for titles and cosmetics.
- A VIP room on each map (user 2026-11-11, undecided).
- A Cog sink (maybe a lobby gamble) once Cogs pile up (from M5's plan).

## After launch (user 2026-11-12)
- **Versus**, only if player counts can fill its queues: the design stays in DESIGN (Players and modes). Cut from M7 because it needs many players queued at once, is unfair with form levels and threads unless normalized, doubles enemies per server (a 6v6 late wave is about 260, phones handle 130) and is at least a milestone of work. The weekly Challenge and Endless leaderboards give competition meanwhile.
- **Subscription**, if the experience qualifies: monthly value such as the VIP daily chest (M8) and a monthly cosmetic.
- **New maps** toward 12 (3 groups of 4) are the first content to add once M6's stages are in, at a steady pace: 100 hours on 4 maps will feel repetitive.

## M6: Difficulty stages and map groups (user 2026-11-11, replaces Easy/Normal/Hard; planned 2026-11-12)
Stages first, then the new maps' features, then the long-play goals, Endless last. Map groups: 12 maps in 3 groups of 4 (easy: 1 lane; normal: several; hard: larger, with sub-cores). M6 has the new easy map, Castle Keep and Night Market as normal maps and Cathedral Gardens as the hard map (user 2026-11-12); the rest come After launch.

## M7: New-player experience (user 2026-11-12, replaces Versus, which moved After launch; planned 2026-11-13)
Rebuild the tutorial match (DESIGN: Saved progression, Tutorial match). Goals from the user:
- **As short as possible**: the shorter the better; 10 minutes is the ceiling, not the target. Exciting in the first minute.
- **No text**, or as close to none as can be: world arrows, a single valid ghost tile, a hand or key glyph, slow motion on key moments, icon cards (the icon language). Forced actions guide every step; teach by tricking the player into doing it where possible (goblins walking a pit's edge get punched in before the lesson asks).
- **Covers everything major**: placing, the Core, Ready, fighting, coins, Barricade funnels and checkpoints, knocks into pits, a floor/wall/ceiling kill box with a reaction (Storm Cloud + Lightning), perk cards, upgrades, the shop, counters (Heavy ignores knocks, flyers grounded by a hit, armor and rust), a boss, **how to win** and **how to lose**.
- **Fills the loadout**: bank account levels 2-6 in the tutorial (5 picks, all 6 slots). Reorder the level pick pairs so both cards of a pair teach the same lesson.
- **Skip** always in a corner (one confirm); a skipper gets the same 5 picks in the lobby.
- Draft beats (compress where possible): the hook (a top-tier kill box and a big weapon tearing through a horde, then a Siege Troll smashes the Core, grey screen, rewind: this is also the loss lesson); basics (Arrow Tower on the one glowing tile, Ready, punch); a ghost Barricade line; knock pick by the pit; Storm Cloud + Lightning picks and a perk card; an Ogre shrugging off knocks, its counter pick and the shop; a glider and armored enemies; a boss wave, the win and an emblem.
- Pays like a first win (Cogs, XP), not nothing as today. Ask before the data model change.
- **Emblems** (playtest 2026-11-12): explain and show them; the tutorial's win earns Tinker's Keep's emblem, shown on its pad, so the player has one to look at.
- From the 2026-11-12 checkpoint: point at the lobby's Rewards tile the first few times a player comes back from a run (run Cogs wait there to be claimed); watch new players for overspending with hold-to-upgrade (`HOLD_MANAGE`).

Decided 2026-11-13 (user): a new code-built map, Tinker's Keep as a small flying island laid out for the beats (lanes sized as usual, roomy everywhere else); a rewrite as a beat script (the old TutorialRules/TutorialService/TutorialGuide go); a playable hook with one live button; the level pick pairs below.

- [ ] Level pick pairs, each pair one lesson (user 2026-11-13): 2 Spring Pad / Battering Ram (knock), 3 Storm Cloud / Frost Gargoyle (ceiling status), 4 Lightning Spire / Dragon Head (hit the soaked), 5 Stone Crusher / Iron Claw (vs Heavy), 6 Rust Gargoyle / Ballista (vs armor); all trap picks, so levels 2-6 fill slots 2-6. Bring pairs 7-10 to the user (the weapon pick at 7; Iron Claw joining makes 19 forms, so one more joins or one leaves). Check every level 3 pick combos with every level 4 pick (else swap Frost Gargoyle). Profiles already past a pick lose nothing and get nothing twice; DESIGN Account level updated.
- [ ] Storyboard (user reviews before building): the beats from the draft above in order, each with its time (whole run well under 10 min), setup, the one forced action, its no-text cue, the trick that makes the player do it early, and what happens on a miss; the island's spots that follow from it; how Skip works mid-beat.
- [ ] Tinker's Keep island map (code-built, replaces today's Tinker's Keep; from the storyboard): spawn, Core yard, one lane with a funnel spot and checkpoint, a pit at a lane edge (and the island's edge?), a roofed kill box stretch with floor, wall and ceiling grids, the shop, a boss-sized stretch. Run the ZFight test.
- [ ] Beat runner: the data-driven beat script (setup, cue, forced action, success check, fallback, cleanup per beat), input locks so only the taught action is live, a beat already done passes, Skip in a corner (one confirm), a funnel analytics event per beat, never loses outside the scripted loss. Replaces the old tutorial's server and guide.
- [ ] Guidance kit (no text): world arrows, the single valid ghost tile, a key or hand glyph per input (PC key, touch hand), slow motion on key moments (enemies, effects, sound; server-driven), icon cards in the icon language. Phones first: 640x360 worst case.
- [ ] The hook: a top-tier kill box and a big weapon tear through a horde (attack the only live button, aim assisted), then a Siege Troll smashes the Core: slow motion, grey screen, rewind to an empty island. Also the loss lesson.
- [ ] Basics beat: the Core, an Arrow Tower on the one glowing tile, Ready, fighting (idea to settle with the user here: Unarmed as kicks only), coins.
- [ ] 🎮 User check of the first minutes (hook and basics), then tag.
- [ ] Funnel and knock beat: a ghost Barricade line, the checkpoint gate, goblins walking the pit's edge punched in before the lesson asks, the level 2 pick by the pit.
- [ ] Kill box beat: the level 3 and 4 picks placed on ceiling and wall over the funnel, the reaction in slow motion, a perk card.
- [ ] Counters beat: an Ogre shrugging off knocks, the level 5 pick, the shop; a Glider grounded by a hit; armored enemies, the level 6 pick and rust.
- [ ] Boss and win beat: a boss wave on the full kill box, the win, the emblem built up and shown.
- [ ] Rewards and skip (data model change: ask first): the win pays like a first win (Cogs, account XP) and banks levels 2-6 with their picks and Tinker's Keep's emblem; a skipper gets the same 5 picks in the lobby; replays (Tinker's Keep pad, the lost-run offer) pay nothing twice.
- [ ] Lobby after the tutorial: the emblem on Tinker's Keep's pad, explained without text; the next map's pad pointed at; the Rewards tile pointed at the first few returns from a run.
- [ ] Cleanup: the old tutorial's code, config and DESIGN entry go (Tutorial match replaced by the rebuild); New player hints trimmed to what the tutorial doesn't teach.
- [ ] Timing and phone pass: a fresh profile through the whole tutorial and through Skip in MCP, each beat timed and compressed, 640x360 and low graphics checked.
- [ ] 🤖 AI code review of M7
- [ ] 🎮 User playtest of M7 (as a new player, then skipping; watch for overspending with hold-to-upgrade), then tag

## M8: Basic release (to be planned)
Set `Config.TEST_BUILD` false for the public release (start the leaderboards over too: a new `PREFIX` in Common.Leaderboards, since test tools such as the win cheat post to them; wipes test progress once, removes the test tools from Settings, the Sandbox needs its pass; create the pass first: STUDIO_STATE). Gamepad controls, the rest of the lobby hub (group forming, minigames; decoration is in M5), real Robux products and Managed Pricing (set up by the user), more cosmetics, leaderboards, the first season, art and audio pass (including a big polish pass on animations and models once everything is in, playtest 2026-11-05), effects, tutorial hints (user 2026-11-02: game tips on screen for certain situations outside the combat phase), balance, performance.
- [ ] Monetization restructure (user 2026-11-12; Season Pass becomes a permanent pass, playtest 2026-11-12; DESIGN: Monetization, Plan): VIP becomes the headline pass (boosts folded in), Robux unlocks per form, a Starter Pack, Double XP and Extra Starter Pick passes retired. The user reviews each offer before it's built.
- [ ] Consumable stock (with the other products; user 2026-11-11): a saved inventory of potions and kits, bought as Robux products or earned (Cogs, daily goals or level rewards); bring at most 2 into a run, in the tray; none in Versus. Ask before the data model change
- [ ] Redo the key bindings (user 2026-11-11; with the gamepad controls): go over every action's key with the user first.
- [ ] Layered music per map (playtest 2026-11-12): each map a track in stems that play in sync and fade in and out: build (mostly ambient; try a soft background tune too), combat (intense) and boss (while a boss lives, more intense still). Built so stems can be swapped while iterating; placeholder stems first. Where the tracks come from (Creator Store library, made or commissioned) is decided with the user at the task.
- [ ] VIP extras (user 2026-11-11): a VIP-only daily chest (fancy, colourful, over the top, fun); a DJ booth in the VIP lounge that changes the lobby music for everyone; a VIP match pad holding every mode, which can invite anyone in the lobby to the party without them walking over. Ask before the chest's rewards and data.
- [ ] 🤖 AI code review of M8
- [ ] 🎮 User playtest of M8, then tag

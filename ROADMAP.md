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
- Maps and difficulties: being reworked in M6 (planned 2026-11-12); Tinker's Keep as the tutorial map (on a flying island?) in M7.
- Independent trap, weapon and player levels: traps and weapons level off kills (decided for 0.4.2.0), players level off victories.
- Victories grant rewards; currencies spent in the lobby.
- A pass whose progression ties into player XP and trap/weapon XP, tiers unlocking cosmetics.
- Each map has a Spawn Room near the Core for safe respawns; the shop near the Core too.
- Storm Cloud rework (user 2026-11-03): its flashing isn't liked and it doesn't read as a trap; new look ideas together when it's picked up.
- Prestige / New Game+ (user 2026-11-11, undecided): players restart their progress for titles and cosmetics.
- A VIP room on each map (user 2026-11-11, undecided).

## After launch (user 2026-11-12)
- **Versus**, only if player counts can fill its queues: the design stays in DESIGN (Players and modes). Cut from M7 because it needs many players queued at once, is unfair with form levels and threads unless normalized, doubles enemies per server (a 6v6 late wave is about 260, phones handle 130) and is at least a milestone of work. The weekly Challenge and Endless leaderboards give competition meanwhile.
- **Subscription**, if the experience qualifies: monthly value such as the VIP daily chest (M8) and a monthly cosmetic.
- **New maps** toward 12 (3 groups of 4) are the first content to add once M6's stages are in, at a steady pace: 100 hours on 4 maps will feel repetitive.

## M5: Maps and runs
Planned 2026-11-05 (user: lobby first; the whole roster, traps and weapons; difficulty tiers and maps per run decided at their tasks). Every new form comes with its icon, Codex entry, unlock and shop entry, threads it fits and TTK rows. Later: a Cog sink (maybe a lobby gamble) once Cogs pile up.
- [ ] 🎮 User playtest of M5, then tag. Played 2026-11-12: Stage ramps, the harder retry, surrender and match pads all fine. Still to check with a friend: selling a trap a teammate upgraded (the refund split) and the Testing Range with 2+ players. Still to check: a new account (the tutorial pick after publishing, 0.5.14.6), and the M5 fixes (0.5.78.0 lobby goblins, 0.5.79.0 traps across floor seams, 0.5.80.0 the two-sided Testing Range with its free shop).

## M6: Difficulty stages and map groups (user 2026-11-11, replaces Easy/Normal/Hard; planned 2026-11-12)
Stages first (a 🎮 checkpoint on the 3 current maps), then the new maps' features, then the long-play goals, Endless last. Map groups: 12 maps in 3 groups of 4 (easy: 1 lane; normal: several; hard: larger, with sub-cores). M6 has the new easy map, Castle Keep and Night Market as normal maps and Cathedral Gardens as the hard map (user 2026-11-12); the rest come After launch.
- [ ] 🎮 Checkpoint: stages 1-10 on Castle Keep, Cathedral Gardens and Night Market (pad card, unlocks, next stage, bosses, coins). Played on a phone 2026-11-12 (with the 0.6.6.0 win cheat): pad card, unlocks, the next stage offer and emblems fine. Still to play: rounds and bosses, stage 4+ (Dares), coins, the stage banners and dais trim (0.6.8.0), Millbrook Farm, the new easy map (0.6.9.0), and Cathedral's sub-core, now a crystal on a pedestal between hedges before the narrowed South Door (0.6.11.1-0.6.11.2: hold it or let it fall; does it read well, and are its HP, coins and extra enemies fair), and the Stone Wall and Canopy (0.6.11.0: G cycles the Barricade tile; wall and ceiling traps on them; their looks, height and costs), the melee shield (0.6.12.0: is 40 enough, does the bar over the HP read), and levels on show (0.6.13.0: "Lv" over heads and in the lobby player list and Tab table, the trap card's level and ★, the XP row under "WAVE N CLEARED"), and the tiered achievements (0.6.14.0: [K] menu rows with tier pips on a phone; names, goals and the 16 new titles), and Codex discovery and form goals (0.6.15.0: the Enemies and Forms tabs' silhouettes and models, the brass find toasts mid-run, the "Win a run with a kill by X" daily goal), and the stage 7-10 tuning (0.6.16.0: a full stage 10 run with levelled forms; is it hard but winnable, are 7-9 steps up from 6), and trap rentals priced at the trap's own cost (100-260 instead of a flat 100), and the Weekly Challenge (0.6.17.0: the Modes wing's pad behind the spawn, its card on a phone, a week's run with the preset at level 5; are stages 3-7, the 2 extra Dares and the 400 Cogs + 300 XP bonus right, and is no Second Chance or Robux boosts there fair), and the kill pay retune (0.6.19.0: stages 4 and 6-10 pay fewer kill coins, stage 10 x0.5 instead of x0.6, so they are harder than before: still winnable?), and the review decisions (0.6.20.0: "Account +N" on the wave banner now what a loss would bank, hidden under 3 waves; picked Dares' coins lower on hard stages; selling a mount with traps on it asks, then sells them all), and Endless (0.6.18.0: the Modes wing's violet pad and its card on a phone, a run over 2+ maps live, since Studio can't teleport between legs: does the next map's load feel OK, do coins, threads and Dares arrive, are 8-wave legs, 2,500 starting coins and the stage climb fair, the Endless board tab, and the Endless button after a stage 10 win).
- [ ] Summoning and Support family icons (the icon language: both families show their name for want of one), then their 6 traps (Gnome Hut, Decoy Dummy, Healing Flower, War Banner, Bounty Board, Mana Crystal) into the Codex's Forms tab (CodexRules.FAMILIES asserts an icon per family): 82 entries; Armsmaster stays with those who have it. From the 0.6.19.0 code review.
- [ ] 🎮 User playtest of M6, then tag

## M7: New-player experience (to be planned; user 2026-11-12, replaces Versus, which moved After launch)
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
- [ ] 🤖 AI code review of M7
- [ ] 🎮 User playtest of M7, then tag

## M8: Basic release (to be planned)
Set `Config.TEST_BUILD` false for the public release (start the leaderboards over too: a new `PREFIX` in Common.Leaderboards, since test tools such as the win cheat post to them; wipes test progress once, removes the test tools from Settings, the Sandbox needs its pass; create the pass first: STUDIO_STATE). Gamepad controls, the rest of the lobby hub (group forming, minigames; decoration is in M5), real Robux products and Managed Pricing (set up by the user), more cosmetics, leaderboards, the first season, art and audio pass (including a big polish pass on animations and models once everything is in, playtest 2026-11-05), effects, tutorial hints (user 2026-11-02: game tips on screen for certain situations outside the combat phase), balance, performance.
- [ ] Monetization restructure (user 2026-11-12; Season Pass becomes a permanent pass, playtest 2026-11-12; DESIGN: Monetization, Plan): VIP becomes the headline pass (boosts folded in), Robux unlocks per form, a Starter Pack, Double XP and Extra Starter Pick passes retired. The user reviews each offer before it's built.
- [ ] Consumable stock (with the other products; user 2026-11-11): a saved inventory of potions and kits, bought as Robux products or earned (Cogs, daily goals or level rewards); bring at most 2 into a run, in the tray; none in Versus. Ask before the data model change
- [ ] Redo the key bindings (user 2026-11-11; with the gamepad controls): go over every action's key with the user first.
- [ ] Layered music per map (playtest 2026-11-12): each map a track in stems that play in sync and fade in and out: build (mostly ambient; try a soft background tune too), combat (intense) and boss (while a boss lives, more intense still). Built so stems can be swapped while iterating; placeholder stems first. Where the tracks come from (Creator Store library, made or commissioned) is decided with the user at the task.
- [ ] VIP extras (user 2026-11-11): a VIP-only daily chest (fancy, colourful, over the top, fun); a DJ booth in the VIP lounge that changes the lobby music for everyone; a VIP match pad holding every mode, which can invite anyone in the lobby to the party without them walking over. Ask before the chest's rewards and data.
- [ ] 🤖 AI code review of M8
- [ ] 🎮 User playtest of M8, then tag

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
- A Cog sink (maybe a lobby gamble) once Cogs pile up (from M5's plan).

## After launch (user 2026-11-12)
- **Versus**, only if player counts can fill its queues: the design stays in DESIGN (Players and modes). Cut from M7 because it needs many players queued at once, is unfair with form levels and threads unless normalized, doubles enemies per server (a 6v6 late wave is about 260, phones handle 130) and is at least a milestone of work. The weekly Challenge and Endless leaderboards give competition meanwhile.
- **Subscription**, if the experience qualifies: monthly value such as the VIP daily chest (M8) and a monthly cosmetic.
- **New maps** toward 12 (3 groups of 4) are the first content to add once M6's stages are in, at a steady pace: 100 hours on 4 maps will feel repetitive.

## M6: Difficulty stages and map groups (user 2026-11-11, replaces Easy/Normal/Hard; planned 2026-11-12)
Stages first, then the new maps' features, then the long-play goals, Endless last. Map groups: 12 maps in 3 groups of 4 (easy: 1 lane; normal: several; hard: larger, with sub-cores). M6 has the new easy map, Castle Keep and Night Market as normal maps and Cathedral Gardens as the hard map (user 2026-11-12); the rest come After launch.
- [ ] Summoning and Support family icons (the icon language: both families show their name for want of one), then their 6 traps (Gnome Hut, Decoy Dummy, Healing Flower, War Banner, Bounty Board, Mana Crystal) into the Codex's Forms tab (CodexRules.FAMILIES asserts an icon per family): 82 entries; Armsmaster stays with those who have it. From the 0.6.19.0 code review; its look checked at the 2026-11-13 notes' check.
- [ ] Leave a match any time (2026-11-13 checkpoint: a refused surrender traps you): a Leave button beside Surrender, one confirm, back to the lobby; it counts as leaving the run (banks its waves' account XP, 0.6.20.0) and the team plays on.
- [ ] Map spokes by group (2026-11-13 checkpoint): Map1 is "EASY MAPS", Map2 "NORMAL MAPS", Map3 "HARD MAPS" (banner titles, signs), and each map's pad moves to its group's spoke (Config.MAP_GROUPS: Millbrook Farm easy; Castle Keep, Night Market normal; Cathedral Gardens hard); empty slots stay locked.
- [ ] Codex find toast above the loadout bar, clear of its text (2026-11-13 checkpoint: mid-screen it blocks the fight); error toasts stay in the middle. Check 640x360.
- [ ] Mending on bosses (2026-11-13 checkpoint: can auras make an enemy unkillable?): same-kind auras don't stack (the strongest counts) and the others don't touch damage, but Mending heals 6% of max HP a second to any enemy near, a boss too (a Siege Troll gets 150+ HP/s). Default: bosses and Minis heal at (1 - ccResist) of it (Troll 1.5%/s), and no enemy heals above a cap per second; check a Mending pack round a stage 10 boss on the TTK tables.
- [ ] Storm Cloud 2x2 (2026-11-13 checkpoint; it is 1x1 now): size 2 on the ceiling grid, its rain area, reach and price retuned on the TTK rows, its icon and Codex entry as they are; ask whether to take the Ideas' Storm Cloud rework (its look) along.
- [ ] Testing Range for development only (user 2026-11-13: a friend found it overwhelming and confusing): its pad shows only in Studio and private test servers; the Testing Range pass leaves the store plan (DESIGN Passes, M8); Training mode's pad gone with it. Claude keeps using it for balance.
- [ ] Practice Yard (user 2026-11-13, replaces the Weapon Yard): stairs from the spoke down into an underground room, sized to hold everything: the weapon dummies, and a short lane of walking goblin dummies where you place traps from your own loadout for free (floor, wall and ceiling cells), with a reset. Simple, no menus beyond the trap bar; ask before the layout if it needs a choice.
- [ ] 🎮 User check of the 2026-11-13 notes, then tag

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

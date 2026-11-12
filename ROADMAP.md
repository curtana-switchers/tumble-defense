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
- Maps and difficulties: being reworked in M6 (user 2026-11-11), with the Endless pad; Tinker's Keep as the tutorial map (on a flying island?) in M7.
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
- [ ] Testing Range covers everything (user 2026-11-12: "fully featured"). It has every trap, weapon, enemy kind, armor, aura, Elite and boss, but is missing: threads and Specializations (only in cheat mode, a test build, today), Dares and Boons as lane modifiers, a form level picker (it uses your own levels, so numbers don't compare), moving groups on a lane (one walking dummy each; splash, pulls and knocks need packs), a checkpoint gate and a Core stand-in to hit, and a station each for flyers over traps and Barricade routing. Rule from here: every new form, enemy, status or modifier lands in the Range in the same task (add to ROBLOX.md or DESIGN). Boons and Dares go in cheat mode's Threads tab too. Ask before the pass/no-pass split for the new parts.
- [ ] Wall towers cover only in front of their wall (checkpoint 2026-11-12): every wall-mounted tower gets the Sun Prism's `frontZone` (20 studs each side, straight out) instead of a circle half behind the wall. Rerun `tests/TtkLive` for them and note the change in docs/ttk-tables.md.
- [ ] Running jump kicks fling lobby goblins (checkpoint 2026-11-12): a kick while running and jumping counts as a hard kick (the wall fling), as well as any kick after a lost run (`Config.LOBBY_LIFE`).
- [ ] Thread effect visuals (checkpoint 2026-11-12), in this order: blasts (show the blast's area), gnome auras and armor, Echo. Split into one task each if it runs long.
- [ ] 🤖 AI code review of M5
- [ ] 🎮 User playtest of M5, then tag. Also needs a real phone, 2+ players and a new account (not covered at the 2026-11-12 checkpoint): the lobby tray on a phone (0.5.14.9), the tutorial pick as a new player after publishing (0.5.14.6), party thread picks and Dare races, shop helper refund splits, the Testing Range with 2+ players.

## M6: Difficulty stages and map groups (to be planned; user 2026-11-11, replaces Easy/Normal/Hard)
- **Map groups:** 12 maps in 3 groups of 4. M6 builds the stages on the 3 current maps plus one new easy one-lane map; the rest come After launch (decided 2026-11-12). Easy maps have one lane; normal maps several (like the current three); hard maps are larger, with **sub-cores**.
- **Sub-cores:** each holds one or more lanes closed. If it's destroyed, its lanes open from the next wave on and bring extra, tougher enemies. Players choose to defend it or risk letting it fall.
- **Difficulty 1-10 per map:** players start at 1; a clear opens the next. Clearing difficulty 1 opens the next map. The victory screen offers "Try next difficulty stage" (restarts the match at that stage); after 10 it offers Endless, open on that map from then on.
- **Rounds per stage** by map group: easy maps as many as it takes to bring in every enemy type (count them at the task), normal +5, hard +10.
- **Waves:** each wave brings in at most one new enemy type, spread out over the run.
- Rework emblems, unlocks, leaderboards, the pad card and saved clears for stages; update DESIGN (Maps and progression, lanes and map tiers). Ask before the data model change.
- **Wall and ceiling structures** (trap idea, user 2026-11-11): placeable wall and ceiling pieces so wall and ceiling traps work where the map has none.
- **Endless pad** in the hub (moved from Ideas, user 2026-11-12; M6's last feature, as it reuses the stages' scaling): a run across maps until the team loses, with leaderboards.
- **Weekly Challenge** (user 2026-11-12, replaces the daily Challenge idea and Versus as the competitive hook): one map, a preset loadout and Dares as mutators, the same for everyone that week, with a leaderboard race.
- **100+ hours from current content** (user 2026-11-12; estimates in the 2026-11-12 review: stages ~20-30 h, all unlocks ~13 h, account level 30 ~33 h, every form to 5 ★ ~70 h, in parallel): stages 7-10 tuned to need levelled forms and good threads; tiered achievements (16 → about 60, from stats already tracked); Codex discovery goals; daily goals that rotate forms ("win with X"). Rerun `tests/Economy.luau` for the new pacing, and price trap rentals there (a flat 100 coins, `SHOP_RENT_COST`, until then; decided 2026-11-12).
- [ ] Levels on show (user 2026-11-12; form XP and account levels already exist): your account level over your head and in the player list, a placed trap's form level and ★ on its card, the XP gained so far at each wave's end.
- [ ] 🤖 AI code review of M6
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
- From the 2026-11-12 checkpoint: point at the lobby's Rewards tile the first few times a player comes back from a run (run Cogs wait there to be claimed); watch new players for overspending with hold-to-upgrade (`HOLD_MANAGE`).
- [ ] 🤖 AI code review of M7
- [ ] 🎮 User playtest of M7, then tag

## M8: Basic release (to be planned)
Set `Config.TEST_BUILD` false for the public release (wipes test progress once, removes the test tools from Settings, the Sandbox needs its pass; create the pass first: STUDIO_STATE). Gamepad controls, the rest of the lobby hub (group forming, minigames; decoration is in M5), real Robux products and Managed Pricing (set up by the user), more cosmetics, leaderboards, the first season, art and audio pass (including a big polish pass on animations and models once everything is in, playtest 2026-11-05), effects, tutorial hints (user 2026-11-02: game tips on screen for certain situations outside the combat phase), balance, performance.
- [ ] Monetization restructure (user 2026-11-12; DESIGN: Monetization, Plan): VIP becomes the headline pass (boosts folded in), Robux unlocks per form, a Starter Pack, Double XP and Extra Starter Pick passes retired. The user reviews each offer before it's built.
- [ ] Consumable stock (with the other products; user 2026-11-11): a saved inventory of potions and kits, bought as Robux products or earned (Cogs, daily goals or level rewards); bring at most 2 into a run, in the tray; none in Versus. Ask before the data model change
- [ ] Redo the key bindings (user 2026-11-11; with the gamepad controls): go over every action's key with the user first.
- [ ] VIP extras (user 2026-11-11): a VIP-only daily chest (fancy, colourful, over the top, fun); a DJ booth in the VIP lounge that changes the lobby music for everyone; a VIP match pad holding every mode, which can invite anyone in the lobby to the party without them walking over. Ask before the chest's rewards and data.
- [ ] 🤖 AI code review of M8
- [ ] 🎮 User playtest of M8, then tag

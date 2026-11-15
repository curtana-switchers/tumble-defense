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
- Maps and difficulties: reworked in M6; Tinker's Keep becomes the tutorial's flying island map in M7 (decided 2026-11-13).
- Independent trap, weapon and player levels: traps and weapons level off kills (decided for 0.4.2.0), players level off victories.
- Victories grant rewards; currencies spent in the lobby.
- A pass whose progression ties into player XP and trap/weapon XP, tiers unlocking cosmetics.
- Each map has a Spawn Room near the Core for safe respawns; the shop near the Core too.
- Storm Cloud rework (user 2026-11-03): its flashing isn't liked and it doesn't read as a trap; new look ideas together when it's picked up. Left out of the 2x2 task (user 2026-11-13: the look is alright for now).
- Prestige / New Game+ (user 2026-11-11, undecided): players restart their progress for titles and cosmetics.
- A VIP room on each map (user 2026-11-11, undecided).
- Loadout lock-in (user 2026-11-14, idea): in a normal match the loadout locks after the first build phase, instead of coin swaps at the stall later; would settle mid-run weapon swaps.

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
- **Fills the loadout**: the starting kit (the Flail and 6 traps, user 2026-11-13) handed out one trap at a time, each opening its slot; no level picks.
- **Skip** always in a corner (one confirm); a skipper has the same starting kit.
- **More guidance and restriction** (playtest 2026-11-13): the player got lost after wave 1 (the old placeholder steps); every beat locks inputs to its one action and points at it, still without text (a little text only if that proves too confusing).
- Draft beats (compress where possible): the hook (a top-tier kill box and a big weapon tearing through a horde, then a Siege Troll smashes the Core, grey screen, rewind: this is also the loss lesson); basics (Arrow Tower on the one glowing tile, Ready, punch); a ghost Barricade line; knock pick by the pit; Storm Cloud + Lightning picks and a perk card; an Ogre shrugging off knocks, its counter pick and the shop; a glider and armored enemies; a boss wave, the win and an emblem.
- Pays like a first win (Cogs, XP), not nothing as today. Ask before the data model change.
- **Emblems** (playtest 2026-11-12): explain and show them; the tutorial's win earns Tinker's Keep's emblem, shown on its pad, so the player has one to look at.
- From the 2026-11-12 checkpoint: point at the lobby's Rewards tile the first few times a player comes back from a run (run Cogs wait there to be claimed); watch new players for overspending with hold-to-upgrade (`HOLD_MANAGE`).

Decided 2026-11-13 (user): a new code-built map, Tinker's Keep as a small flying island laid out for the beats (lanes sized as usual, roomy everywhere else); a rewrite as a beat script (the old TutorialRules/TutorialService/TutorialGuide go); a playable hook with one live button; the level pick pairs below.


## M8: Economy and shops (user 2026-11-14, planned 2026-11-14)
Cogs pile up: the 0.6.16.0 rerun has every unlock bought in 43-54 runs and 1 run a day earning about 114,000 Cogs in 400 days against 27,300 of unlocks. Raise prices rather than cut rewards, and give Cogs lasting sinks (maps, consumables, some Cog cosmetics). Prices first: every later task prices from them.
- [ ] Maps bought with Cogs (user 2026-11-14; replaces linear map unlocks, DESIGN: Maps and progression): the first easy map is free; every other map is bought with Cogs at its group's price (easy, normal and hard each one price, rising), in any order, priced so a player has played a while before affording one. New maps then simply join their group's shelf, with no gaps. The lobby pad of an unbought map shows its price and buys it (a confirm). Endless opens once the leader has every campaign map open: rethink that gate, or each new map would close Endless for veterans (ask at the task). The party leader's maps still decide; stage-clear bonuses stay. **First-buy discounts** (user 2026-11-14), half price: the first map bought in each group (so no group is the best place to spend it; Millbrook Farm is free, so easy's waits for the next easy map), the first weapon and the first trap bought with Cogs; worked out from what the player owns (no new saved data), shown as a % tag on the pad and the tile. Rerun tests/Economy.luau with them and bring everything back to about 300 runs (late form price factors). Ask before the data model change.
- [ ] Merge the match stall's unlocks and the lobby's Unlocks kiosk (user 2026-11-14): one place and one menu for Cog unlocks (forms and, if it fits, maps); the Robux Shop kiosk stays its own counter. Propose the layout to the user first. With **daily deals** (user 2026-11-14): each UTC day every player gets 2 forms they don't own at a discount (about -30%, provisional), rolled from the day and their user id (no saved data, the same in every server): 1 weapon and 1 trap; 2 traps once they own every weapon; just the weapon once they own every trap. Forms only, no map deals (they would teach saving and waiting). A form shows its best discount; discounts never stack. A "today's deals" row in the menu (timer icon) and the % tag on the tiles; the economy model counts some buys on deals.
- [ ] Monetization restructure (user 2026-11-12; Season Pass becomes a permanent pass, playtest 2026-11-12; DESIGN: Monetization, Plan): VIP becomes the headline pass (boosts folded in), with a 3rd daily deal (user 2026-11-14), any form they don't own, so it may be a second weapon (the only way to get two weapon deals), Robux unlocks per form, a Starter Pack, Double XP and Extra Starter Pick passes retired. The user reviews each offer before it's built.
- [ ] Consumable stock (with the other products; user 2026-11-11): a saved inventory of potions and kits, bought as Robux products or with Cogs (a Cog sink), or earned (daily goals or level rewards); bring at most 2 into a run, in the tray; none in Versus. Adds **Auto Repair** (user 2026-11-14): for the run, your damaged defenses repair themselves when each build phase starts, still paying the coins; it overlaps the Repair All product, which may become it. No Auto Upgrade for now (user 2026-11-14). Ask before the data model change.
- [ ] Emote NPCs in the lobby (user 2026-11-14): 3-4 player-like avatars around the hub and the Style wing, each looping an emote (all 8 in turn, paid ones most), built in code like the lobby goblins with the emotes' code poses; tapping one opens that emote in the Shop. They may wear theme skins and titles too. Clearly NPCs (no player name tag); they animate only near the camera (phones).
- [ ] VIP extras (user 2026-11-11): a VIP-only daily chest (fancy, colourful, over the top, fun); a DJ booth in the VIP lounge that changes the lobby music for everyone; a VIP match pad holding every mode, which can invite anyone in the lobby to the party without them walking over. Ask before the chest's rewards and data.
- [ ] 🤖 AI code review of M8
- [ ] 🎮 User playtest of M8, then tag

## M9: Basic release (to be planned in detail)
Set `Config.TEST_BUILD` false for the public release (start the leaderboards over too: a new `PREFIX` in Common.Leaderboards, since test tools such as the win cheat post to them; wipes test progress once, removes the test tools from Settings, the Sandbox needs its pass; create the pass first: STUDIO_STATE). Gamepad controls, the rest of the lobby hub (group forming, minigames; decoration is in M5), real Robux products and Managed Pricing (set up by the user), more cosmetics, leaderboards, the first season, art and audio pass (including a big polish pass on animations and models once everything is in, playtest 2026-11-05), effects, tutorial hints (user 2026-11-02: game tips on screen for certain situations outside the combat phase), balance, performance.
- [ ] Redo the key bindings (user 2026-11-11; with the gamepad controls): go over every action's key with the user first.
- [ ] Layered music per map (playtest 2026-11-12): each map a track in stems that play in sync and fade in and out: build (mostly ambient; try a soft background tune too), combat (intense) and boss (while a boss lives, more intense still). Built so stems can be swapped while iterating; placeholder stems first. Where the tracks come from (Creator Store library, made or commissioned) is decided with the user at the task.
- [ ] 🤖 AI code review of M9
- [ ] 🎮 User playtest of M9, then tag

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
- Calling the next wave during combat (user 2026-11-14): skipped, since stacked waves pass the ~130 enemies phones handle; the build phase already starts on Ready with a 3 s countdown. Auto Ready (M9) covers the rest.

## After launch (user 2026-11-12)
- **Versus**, only if player counts can fill its queues: the design stays in DESIGN (Players and modes). Cut from M7 because it needs many players queued at once, is unfair with form levels and threads unless normalized, doubles enemies per server (a 6v6 late wave is about 260, phones handle 130) and is at least a milestone of work. The weekly Challenge and Endless leaderboards give competition meanwhile.
- **Subscription**, if the experience qualifies: monthly value such as the VIP daily chest (M8) and a monthly cosmetic.
- **Pets** (user 2026-11-14): mini companions that follow the player and interact with enemies, as a product line. Kept light (cheer, grab coins, a small poke) so they're not pay-to-win. Settle how much AFK play the game supports first (matches wait for Ready, Roblox kicks after 20 idle minutes, AFK earnings would add to the Cog surplus); Auto Ready (M9) is part of that answer.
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
- [ ] Robux unlocks (DESIGN: Monetization, Products; offers reviewed 2026-11-14): 3 price-tier products by base price, a Robux button beside the Cog price in the loadout menu (lobby and match stall), the form picked before the prompt; Keep It moves onto them. **Try, then buy** (user 2026-11-14): Keep It is offered on the end screen for any locked form used that run (a rented trap, a Weekly Challenge kit form), with Cogs or Robux, and shows that form's stats from the run (kills, damage, best combo) so the player sees how good it was.
- [ ] Starter Pack (DESIGN: Monetization, Products): once, pick 1 locked weapon + 1 locked trap (base price up to 200), 1,000 Cogs, a Starter title and confetti; the pick screen and where it's offered (the Shop's Passes tab; one contextual offer, to check with the user).
- [ ] Permanent pass (DESIGN: Monetization, Permanent pass; playtest 2026-11-12): Season 1's Hush track becomes tiers 1-30 for good, no timer or weekly goals, filled by account XP; replaces `Config.SEASON`/`Season1`; its kiosk is the old Season Pass counter. Ask before the profile migration.
- [ ] Consumable stock (with the other products; user 2026-11-11): a saved inventory of potions and kits, bought as Robux products or with Cogs (a Cog sink), or earned (daily goals or level rewards); bring at most 2 into a run, in the tray; none in Versus. Adds **Auto Repair** (user 2026-11-14): for the run, your damaged defenses repair themselves when each build phase starts, still paying the coins; it overlaps the Repair All product, which may become it. No Auto Upgrade for now (user 2026-11-14). Ask before the data model change.
- [ ] Playtime rewards (user 2026-11-14): a small reward for active play at 5, 10 and 15 minutes, then every 30 minutes of continuous play. Pays consumables, XP Boost minutes or cosmetic pieces, **not Cogs** (they already pile up). Continuous play spans lobby and match teleports, so the session clock lives in the profile; idle time doesn't count. Ask before the rewards and data.
- [ ] Live Cog prices (user 2026-11-14): Cog prices (forms, maps, consumables, the discounts) can be retuned live without a publish, through Roblox's experience configs (ConfigService; check it's available to the game first) over the `Config` defaults, read by the lobby and match servers. Robux prices are Managed Pricing's job (M9).
- [ ] Emote NPCs in the lobby (user 2026-11-14): 3-4 player-like avatars around the hub and the Style wing, each looping an emote (all 8 in turn, paid ones most), built in code like the lobby goblins with the emotes' code poses; tapping one opens that emote in the Shop. They may wear theme skins and titles too. Clearly NPCs (no player name tag); they animate only near the camera (phones).
- [ ] Daily box and VIP extras (user 2026-11-11, box 2026-11-14): a free daily box for everyone (consumables, XP Boost minutes, cosmetic pieces; Cogs at most a little), with a second roll for VIP as the VIP daily chest (fancy, colourful, over the top, fun) and, once ads are eligible (M9), a second roll from a lobby ad for the rest; the odds are shown, since VIP is paid; a DJ booth in the VIP lounge that changes the lobby music for everyone; a VIP match pad holding every mode, which can invite anyone in the lobby to the party without them walking over. Ask before the box's rewards and data.
- [ ] 🤖 AI code review of M8
- [ ] 🎮 User playtest of M8, then tag

## M9: Basic release (to be planned in detail)
Set `Config.TEST_BUILD` false for the public release (start the leaderboards over too: a new `PREFIX` in Common.Leaderboards, since test tools such as the win cheat post to them; wipes test progress once, removes the test tools from Settings, the Sandbox needs its pass; create the pass first: STUDIO_STATE). Gamepad controls, the rest of the lobby hub (group forming, minigames; decoration is in M5), real Robux products and Managed Pricing (Price Optimization and Regional Pricing, set up by the user on the Creator dashboard; the game only reads prices), more cosmetics, leaderboards, the first season, art and audio pass (including a big polish pass on animations and models once everything is in, playtest 2026-11-05), effects, tutorial hints (user 2026-11-02: game tips on screen for certain situations outside the combat phase), balance, performance.
- [ ] Redo the key bindings (user 2026-11-11; with the gamepad controls): go over every action's key with the user first.
- [ ] Pin down Endless with the user (user 2026-11-14: "clarify what endless mode is and how it works, so it performs correctly"): go over DESIGN's Endless (legs, stage climb, coins carried, its own progression through the leader's stage 10 maps since 0.8.2.0, boards when runs visit different maps) and make the pad card and end screen explain it.
- [ ] Layered music per map (playtest 2026-11-12): each map a track in stems that play in sync and fade in and out: build (mostly ambient; try a soft background tune too), combat (intense) and boss (while a boss lives, more intense still). Built so stems can be swapped while iterating; placeholder stems first. Where the tracks come from (Creator Store library, made or commissioned) is decided with the user at the task.
- [ ] UI restyle (user 2026-11-14): a modern look across every menu and the HUD: transparent black backgrounds, gradient colours and highlights, minimal backgrounds, icons that "spill out" past their buttons' edges. Icons prettied up with a soft background glow and better-centred items, keeping the approved icon style. Mock up one menu for the user's approval first; most UI goes through `Ui.luau`. Stays readable at 640x360 on phones.
- [ ] Steampunk lobby (user 2026-11-14): overhaul the lobby's look around its gear-shaped hub: lots of gears, belts, conveyors, rods and moving parts, rich colours and themed wings. Moving parts animate only near the camera (phones); roomy, not cramped.
- [ ] Rewarded video ads (DESIGN: Monetization): lobby-only offers once Roblox says the game is eligible (`AdService`, `AdAvailability`): the daily box's second roll, the next run's double XP, a playtime reward sooner. Hidden when not eligible.
- [ ] Auto Ready (user 2026-11-14): a setting that readies you when each build phase starts, after a short grace for building; for players who like to sit back. Not in the tutorial.
- [ ] 🤖 AI code review of M9
- [ ] 🎮 User playtest of M9, then tag

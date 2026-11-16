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

## After launch (user 2026-11-12; reviewed 2026-11-15)
- **Versus**, only if player counts can fill its queues: the design stays in DESIGN (Players and modes). Cut from M7 because it needs many players queued at once, is unfair with form levels and threads unless normalized, doubles enemies per server (a 6v6 late wave is about 260, phones handle 130) and is at least a milestone of work. The weekly Challenge and the map boards give competition meanwhile.
- **Subscription**, if the experience qualifies: monthly value such as the VIP daily chest (M8) and a monthly cosmetic.
- **Pets** (user 2026-11-14): mini companions that follow the player and interact with enemies, as a product line. Kept light (cheer, grab coins, a small poke) so they're not pay-to-win. Settle how much AFK play the game supports first (matches wait for Ready, Roblox kicks after 20 idle minutes, AFK earnings would add to the Cog surplus); Auto Ready (M9) is part of that answer.
- **New maps** toward 12 (3 groups of 4) are the first content to add once M6's stages are in, at a steady pace: 100 hours on 4 maps will feel repetitive.
- **More cosmetics** (user 2026-11-15): new themes and emotes as a steady drip; M9's content evaluation may still call for some before launch.
- **A roguelike endgame mode** (user 2026-11-15): Endless is dropped in M9; a mode for veterans who clear stage 10 can come back, designed with the user.
- **Map levers** (content evaluation M3, 2026-11-15): one player-pulled, map-themed knock per map on a cooldown (Millbrook's hay cart, Castle Keep's portcullis, Night Market's lanterns), rare and warned ahead.
- **Wyverns** (perhaps as a boss) and **explosive traps** (user 2026-11-15): later content.
- **More passes** beside the Tumble Pass, as tabs in its menu, if any are added (user 2026-11-15).
- **Rewarded video ads**: dropped for now (user 2026-11-15: Roblox serves them only to games with a large daily audience); revisit if the game becomes eligible.

Dropped (user 2026-11-15): lobby minigames, the Storm Cloud rework, Prestige / New Game+, a VIP room per map, a loadout lock-in, a Spawn Room per map (spawning near the Core is enough), Quick Revive (too close to pay-to-win), the Keg Goblin. Calling the next wave during combat stays skipped (stacked waves pass what phones handle; Auto Ready covers the rest).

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

## M9: UI and content pass (planned 2026-11-15)
The UI restyle first (the brown look has waited long enough, user 2026-11-15), then small fixes and features, Endless dropped, an evaluation of all current content with the reworks it turns up, Tinker's Keep as a fifth map, and a balance pass over the result. M10 then adds the look, controls and release on top.
Test tools and fixes first (user 2026-11-15 notes), so the content work after them is easier to test:
- [ ] Mount clearance (user 2026-11-15): the Stone Wall and the Canopy (G cycles from the Barricade) can be placed where their box overlaps the map's own parts (walls, arches, roofs, props). Refuse a spot whose mount box overlaps any colliding map part, in BuildRules so the ghost goes red and the server refuses it too; test every map's tight spots.
- [ ] Structure ghosting (user 2026-11-15): walls, ceilings and roofs between the camera and the player or the action (map parts, Stone Walls, Canopies, wall and ceiling traps) fade see-through, so the player can always see. Today CameraController pulls the camera in front of walls instead; decide with the user whether ghosting replaces that pull-in, what counts as blocking (the camera-to-player line, the aim point, nearby enemies) and whether enemies hidden behind solid map get a silhouette. Placement and aim raycasts ignore the fade; light on phones (Detail: see-through parts cost).
- [ ] Tutorial: mounts (user 2026-11-15): teach that G cycles the Barricade to a Stone Wall and a Canopy that make wall and ceiling surfaces where the map has none. Fit it into the kill box beat (docs/tutorial-storyboard.md) as one more forced action, no text; keep the tutorial short.

Content picks (user 2026-11-15: the recommended set of [docs/content-evaluation.md](docs/content-evaluation.md); ids refer to it):
- [ ] Hot Coals and Lava Cauldron apart (T1): the Cauldron a big splash hit and a short pool, Hot Coals a slow burn that grows the longer an enemy stands on it; a new Rare in place of the duplicate Embers / Magma Spill.
- [ ] Support trap payoffs (T4): a Tar + Fire reaction (Tar Blaze: hard Burning, the tar goes), a Lodestone bonus when pulled enemies bump, and a Support tag on the slow and status traps in the Codex and form cards.
- [ ] Codex Combos tab (user 2026-11-15): the Codex shows statuses but not the surfaces (Puddle, Lava, Ice Patch, Goo, Charged Puddle, Steam), the reactions (Electrocuted, Flash Freeze, Shatter, Thaw Burst, Frost Crack, Steam Burst, Tar Blaze) or the surface combos, and none has an icon. A COMBOS tab after Statuses, each entry a recipe row (icon + icon → result icon) and a line; found by playing like the other tabs (25 Cogs each, a title for the whole tab, `Combo:` keys in the profile's `codex`, no migration), and a ??? entry still shows its two ingredients as the hint, so the tab teaches what to try. Also what stacks: a trap's own effect and the surface under it both apply (Bramble Bed on Lava roots and burns), but one surface per cell.
- [ ] Melee identities (W1): Flail keeps the throw; Greatsword builds momentum (each hit in a row +damage, up to +50%, reset on a miss); Halberd's third hit hooks enemies toward the player.
- [ ] Small content fixes (W2, E2, R3, C2, C3): Jinx Book double on Exposed, Hook Crossbow slam on a pulled enemy hitting a wall or enemy; the Orc Shaman's own skin colour and a school-coloured staff glow; "vs status" Commons dealt only when the team has that status's source; Champion and mastery skins only for forms that can earn them (or count assists); retint the Storm theme away from Shock.
- [ ] Form-specific Rares (R1, after T1 and W1): replace about 10 repeated Rares (Inferno/Searing, Deep Freeze/Frostbite, the Bruised and fires-twice copies, the three kill blasts, the echoes) with behaviour that fits each form.
- [ ] Map flavour waves and enemy spread (E1; spread user 2026-11-15): each map leans on two kinds and shifts the new-type order in `WAVE_BUILD` (Millbrook Goblins and Gliders, Castle Keep armor and Ogres, Night Market Archers and Shamans, Cathedral auras and Elites); stages 6-10 shuffle the order by a seed. Spread the content out too: today every run of every stage brings in all 10 `WAVE_TYPES` (6 kinds, armor, shields, auras, Elites), one a wave from wave 1; gate them by stage and map group instead, so early stages show a few and later ones keep adding something new. Settle a stages x kinds table with the user first, then rerun tests/StageCurve.luau.
- [ ] Thread tiers (user 2026-11-15, to consider; after Form-specific Rares): split threads into weaker steps that stack, e.g. picking the same thread again raises it 50%, then 75%, then 100% of today's value, so each pick is smaller and there are more picks. Decide with the user first: whether the steps share one slot, how a card shows the step (I, II, III) and its next value, which threads stay whole (on/off effects, Rares), and how the perk pool deals repeats. Then the Balance pass checks the curve.
- [ ] Cog cosmetics (C1): the theme Confetti and Core skins also for Cogs (about 3,000-8,000) on a Cog shelf in the Shop kiosk; Weapon and Trap skins stay Robux. Price with the economy sim.
- [ ] Millbrook Farm rework (user 2026-11-15): space out its non-lane areas (see the map spacing note: lanes sized right, the rest roomy) and rework its other weak spots; list them with the user first, with the Content evaluation's notes on it.
- [ ] Tinker's Keep as an easy map (user 2026-11-15): turn the tutorial's map into a playable easy map (its own pad in the easy maps spoke, and stages); decide with the user how it's unlocked and where it sits among the maps. Config has it in the Normal group (3-lane runs) with 1 spawn: move it to Easy; `MAP_PRICE.Easy` (5,000) is unused.
- [ ] More daily deals (user 2026-11-15, to consider): split today's discount over more deals so the loadout's DEALS subtab fills out, e.g. several forms at a smaller cut instead of 2 at -30% (`Config.DEAL`: share 0.7, count 2, VIP +1); settle the count and cut with the user and the economy sim.
- [ ] Balance pass: forms, enemies, stages and the economy after the reworks, with the sims (tests/Economy.luau, tests/StageCurve.luau); settles the daily box odds placeholders (PENDING). Includes the four support auras, never checked (Healing Flower may have little to heal), and whether the Gnome Hut is still a sure win at stages 7-10.
- [ ] 🤖 AI code review of M9
- [ ] 🎮 User playtest of M9, then tag. Include each boss's telegraphs and poses, never checked live.

## M10: Basic release (planned 2026-11-15)
The look, controls and performance on top of M9's settled gameplay, then the switch to a public build, with the real Robux products last.
- [ ] Lobby layout (user 2026-11-15): in the VIP lounge the VIP Party pad against the window, the daily box's chest into a corner and the DJ's speakers against the wall, all out of the way. The Practice Yard sign just above its elevator door (too high to read now). Close the Test Levels spoke (shutter, like a closed map spoke), free for later: the Testing Range pad there is Studio and test private servers only (ask the user where it goes).
- [ ] Steampunk lobby (user 2026-11-14; 2026-11-15: the lobby needs to be more attractive): overhaul the lobby's look around its gear-shaped hub: lots of gears, belts, conveyors, rods and moving parts, rich colours and themed wings. Moving parts animate only near the camera (phones); roomy, not cramped. May split by area.
- [ ] Layered music per map (playtest 2026-11-12): each map a track in stems that play in sync and fade in and out: build (mostly ambient; try a soft background tune too), combat (intense) and boss (while a boss lives, more intense still). Built so stems can be swapped while iterating; placeholder stems first. Where the tracks come from (Creator Store library, made or commissioned) is decided with the user at the task, with the DJ booth's placeholder tracks (PENDING).
- [ ] Juice pass (user 2026-11-15): flashier animations, effects and more juice on hits, kills, buys, rewards and menus; list the candidates with the user first. Light on phones (Detail).
- [ ] Polish pass on animations and models (playtest 2026-11-05): a big pass once everything is in; list the candidates with the user first. Animations stay code-driven.
- [ ] Redo the key bindings (user 2026-11-11): go over every action's key with the user first; one action list the gamepad task maps too.
- [ ] Gamepad controls (user 2026-11-15: important for launch): every action on a controller (move, aim, attack, place and turn traps, the build bar and tray, Ready) and every menu navigable by selection, in the restyled UI. May split into play and menus.
- [ ] Performance pass: the worst case (6 players, a late wave, phones) with every M9 and M10 visual in, including a stress run with 6 players all on the Gnome Hut (every gnome out at once; user 2026-11-15); measure first, then fix. Includes lighter enemy deaths (user 2026-11-15: the flying body parts may lag phones): a pop (EnemyLook.pop, Scatter.fling) makes no new parts, it unanchors the enemy's own, about 6 colliding chunks for 2 s per kill, so a pool won't help; on low detail (Detail) try a smoke poof instead, or a cap on chunks in the air at once. Menus (2026-11-15, after 0.9.6.0): the lobby's Cosmetics menu builds every tile at start (about 24,000 UI objects; since 0.9.7.0 its previews become pictures as they show, about 64 KB of image memory each, which a phone may run out of: then they stay live), and the menu blur sits under a 70% backdrop; Studio can't measure either on a phone. After 0.9.7.0 the loadout menus felt better on a Pixel but still a bit sluggish next to Settings (user 2026-11-15, good enough for now): left to try, the grid's size (about 60 tiles of some 30 UI objects each; Settings has about 80 in all) and the empty ViewportFrames left under each picture (Thumbnail could hide the view and show the picture beside it).
- [ ] Release switch: `Config.TEST_BUILD` false; the leaderboards start over (a new `PREFIX` in Common.Leaderboards, since test tools such as the win cheat post to them); test progress wiped once; the test tools leave Settings; the Testing Range pad shows in Studio only.
- [ ] 🤖 AI code review of M10
- [ ] 🎮 User playtest of M10
- [ ] Robux products and the Creator dashboard (final step, user 2026-11-15): the user creates every product and pass (list in PENDING) with Managed Pricing (Price Optimization and Regional Pricing; the game only reads prices), sets the Match server size to 6, enables private servers and adds the `CogPrices` config; Claude puts the ids in `Config.PRODUCTS` / `Config.PASSES`, checks every shop shows the prices read and each purchase grants (Studio test purchases), updates STUDIO_STATE, then the tag.

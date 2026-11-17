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
- **First traffic and the read** (2026-11-17; first after the tag): 1-2 thousand plays from a small ad test (Ads Manager) and short clips, then day-1 retention, tutorial completion and the funnels against Roblox's similar-game benchmarks decide what comes next. Budget and channels decided with the user.
- **Gamepad controls** (moved from M10, user 2026-11-17: consoles are about 3% of Roblox sessions, phones about 80%, computers about 17%): every action on a controller (move, aim, attack, place and turn traps, the build bar and tray, Ready) and every menu navigable by selection, mapped from M10's action list. Console stays off the playable devices until then. May split into play and menus.
- **Experience notifications** (the daily box is ready, the Weekly's reset) and **codes** (2026-11-17): cheap ways back in once there are players.
- **Versus**, only if player counts can fill its queues: the design stays in DESIGN (Players and modes). Cut from M7 because it needs many players queued at once, is unfair with form levels and threads unless normalized, doubles enemies per server (a 6v6 late wave is about 260, phones handle 130) and is at least a milestone of work. The weekly Challenge and the map boards give competition meanwhile.
- **Subscription**, if the experience qualifies: monthly value such as the VIP daily chest (M8) and a monthly cosmetic.
- **Pets** (user 2026-11-14): mini companions that follow the player and interact with enemies, as a product line. Kept light (cheer, grab coins, a small poke) so they're not pay-to-win. Settle how much AFK play the game supports first (matches wait for Ready, Roblox kicks after 20 idle minutes, AFK earnings would add to the Cog surplus); Auto Ready (M9) is part of that answer.
- **New maps** toward 12 (3 groups of 4) are the first content to add once M6's stages are in, at a steady pace: 100 hours on 4 maps will feel repetitive.
- **Emotes and the emote NPCs back** (removed in M9, user 2026-11-15: turn `Config.EMOTES_ON` on; settle how emotes are awarded, Tumble Pass tier 15's Salute gives Cogs meanwhile, and the 6 emote products), then **more cosmetics** (user 2026-11-15): new themes and emotes as a steady drip; M9's content evaluation may still call for some before launch.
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

Content picks (user 2026-11-15: the recommended set of [docs/content-evaluation.md](docs/content-evaluation.md); ids refer to it):

## M10: Basic release (planned 2026-11-15)
The look, controls and performance on top of M9's settled gameplay, then the switch to a public build, with the real Robux products last. Re-planned 2026-11-17 (release review): the free/paid audit, growth hooks and funnel events added; gamepad controls moved After launch.
- [ ] Steampunk lobby (user 2026-11-14; 2026-11-15: the lobby needs to be more attractive): overhaul the lobby's look around its gear-shaped hub: lots of gears, belts, conveyors, rods and moving parts, rich colours and themed wings. Moving parts animate only near the camera (phones); roomy, not cramped. May split by area. The layout fixes are done (0.10.1.0).
- [ ] Layered music per map (playtest 2026-11-12): each map a track in stems that play in sync and fade in and out: build (mostly ambient; try a soft background tune too), combat (intense) and boss (while a boss lives, more intense still). Built so stems can be swapped while iterating; placeholder stems first. Where the tracks come from (Creator Store library, made or commissioned) is decided with the user at the task, with the DJ booth's placeholder tracks (PENDING).
- [ ] Juice pass (user 2026-11-15): flashier animations, effects and more juice on hits, kills, buys, rewards and menus; list the candidates with the user first. Light on phones (Detail).
- [ ] Polish pass on animations and models (playtest 2026-11-05; kept in M10, user 2026-11-17: skins are approved once, on final models): a big pass once everything is in; list the candidates with the user first. Animations stay code-driven.
- [ ] Free/paid audit (user 2026-11-17; Roblox's two rules: free players never hit a paywall, nothing free turns paid later): settle every one-way choice before release, the decisions first in one batch with the user, then the code. Decisions: the launch catalog (every pass and product sold at launch or held back; held-back ones hidden everywhere, the Cog Shelf too, never shown as "Not for sale yet"; which of the 9 themes sell at launch is left to the Cosmetic review, where the user first sees them); VIP as a one-time pass or a subscription (the VIP chest can't move later); private servers free or priced; Cog prices and earn rates at their ceiling (after launch they only get more generous: Config and `CogPrices`); the Tumble Pass's free track as final. Code: a free path for the Robux-only helpers (Second Chance, Overclock, Speed Boots, Regen Tonic as rare daily box or playtime stock, as Auto Repair has); the unlock confirm short of Cogs (UnlockAsk: Robux is its only button); tests/Economy.luau reports the runs to the second map. Then one complete manifest in PENDING (every pass and product: key, suggested price, sold at launch or hidden; today's list omits VIP, Loadout Presets and the 9 in-run products), which the Cosmetic review completes (the themes) and the Robux products step works from. May split into decisions and code.
- [ ] Cosmetic review (user 2026-11-17): the user looks at and approves every sold cosmetic, one by one: all 9 Robux themes (each one's confetti, Core skin and every weapon and trap skin), the Tumble Pass's Hush theme, the title effects (Robux and Cog), the Starter Pack's title and confetti, the other Cog cosmetics and the Clockwork daily-box looks (PENDING). Claude captures each look (in a playtest or the Edit model-look recipe), the user approves or rejects, rejected ones are reworked until approved. After the polish pass so skins recolour final models; before the performance pass so their particles are measured. Having seen them all, the user picks which themes sell at launch (the rest held back and hidden, for After launch), written into the audit's manifest. May split by product line.
- [ ] Redo the key bindings (user 2026-11-11): go over every action's key with the user first; one action list the gamepad task (After launch) maps too.
- [ ] Growth hooks (user 2026-11-17; how each is offered and the list reviewed with the user first): a friend-invite prompt on the pad's party card (SocialService) with a small bonus for playing in a party (ask before the numbers: it adds Cogs or XP), and Roblox badges for the milestones the game already tracks (the tutorial's win, the first boss, stage milestones, the Codex tabs; the user creates them, ids in Config).
- [ ] Funnel events (user 2026-11-17): today only the match and the tutorial log funnels (Analytics.funnel). Add the first-session funnel across both places (first join, each tutorial beat, win or Skip, back in the lobby, first real run started and ended, second session), the shops' (opened, an offer seen, bought, Cogs or Robux) and where a run is left; check each shows on the dashboard from a test server.
- [ ] Performance pass: the worst case (6 players, a late wave, phones) with every M9 and M10 visual in, including a stress run with 6 players all on the Gnome Hut (every gnome out at once; user 2026-11-15); measure first, then fix. Includes lighter enemy deaths (user 2026-11-15: the flying body parts may lag phones): a pop (EnemyLook.pop, Scatter.fling) makes no new parts, it unanchors the enemy's own, about 6 colliding chunks for 2 s per kill, so a pool won't help; on low detail (Detail) try a smoke poof instead, or a cap on chunks in the air at once. Menus (2026-11-15, after 0.9.6.0): the lobby's Cosmetics menu builds every tile at start (about 24,000 UI objects; since 0.9.7.0 its previews become pictures as they show, about 64 KB of image memory each, which a phone may run out of: then they stay live), and the menu blur sits under a 70% backdrop; Studio can't measure either on a phone. After 0.9.7.0 the loadout menus felt better on a Pixel but still a bit sluggish next to Settings (user 2026-11-15, good enough for now): left to try, the grid's size (about 60 tiles of some 30 UI objects each; Settings has about 80 in all) and the empty ViewportFrames left under each picture (Thumbnail could hide the view and show the picture beside it).
- [ ] Release switch: `Config.TEST_BUILD` false; the leaderboards start over (a new `PREFIX` in Common.Leaderboards, since test tools such as the win cheat post to them); test progress wiped once; the test tools leave Settings.
- [ ] 🤖 AI code review of M10
- [ ] 🎮 User playtest of M10, including a stage 10 clear with no Robux, on a free player's forms and threads
- [ ] Robux products and the Creator dashboard (final step, user 2026-11-15): the user creates every product and pass sold at launch (the audit's manifest in PENDING) with Managed Pricing (Price Optimization and Regional Pricing; the game only reads prices), sets the Match server size to 6, the playable devices to computer, phone and tablet (no console until gamepad controls), enables private servers as the audit decided and adds the `CogPrices` config; Claude puts the ids in `Config.PRODUCTS` / `Config.PASSES`, checks every shop shows the prices read, each purchase grants (Studio test purchases) and nothing held back shows, updates STUDIO_STATE, then the tag.

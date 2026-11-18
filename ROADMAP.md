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
The look, controls and performance on top of M9's settled gameplay, then the switch to a public build, with the real Robux products last. Re-planned 2026-11-17 (release review): the free/paid audit, growth hooks and funnel events added; gamepad controls moved After launch; then the cosmetics split, theme weapon effects, the shortcut and Unlock Everything packs (Catalog changes) and rare chest drops.
Polish pass on animations and models (playtest 2026-11-05; kept in M10, user 2026-11-17: skins are approved once, on final models). Candidates picked by the user 2026-11-17. Animations stay code-driven. **Clockwork default look** (user: moving parts, but the simple cartoon style): the defenders' side only (traps, weapons, Core; enemies and maps unchanged): brass trim, rivets and a visible cog or spring that turns when it fires, on the same simple shapes, colours and footprints. Each look shown to the user before its commit.
  Recipe (approved on the Arrow Tower, 0.10.9.0; DefenseModel header):
  - Same shapes, colours and footprint; bright `BRASS` bands with `rivets` (6 a band), darker `GEAR` cogs (pinion and pawl `darken(GEAR, 0.3)`, iron hub caps).
  - At least one cog that moves when it works, built with `cog` from plain parts (teeth a hair thinner than the hub; no CSG): carried by a turning part (AimRest) and/or keyed and driven by `turnCog` (e.g. a pinion off the aim, poseAim's AimCog) or `ratchet` (a tooth per reload, forward only, a pawl lifting over it; poseAim's DrawCog).
  - Chunky readable motion like the Boulder Cannon: swing to the target over the windup, kick back on firing, ease back while reloading.
  - Grown looks: build cogs and rivets outside `grow` at the grown scale. Low detail: cogs still (`turnCog` checks Detail). About 40 parts added at most; rerun tests/ZFight.luau.
  - A look without a cog of its own wears a `gearbox` (riveted plate, cog, pawl) that clicks a tooth each time it works (`workCog`); flat tiles and blocks get brass caps and rivets (`floorTrim`, `slabBand`). Clockwork traps (0.10.10.0) has an example of each. A cog only where a mechanism would have one (hinge, trigger, axle, turntable, drive): tiles, pits, plants, clouds and crystals get brass trim alone (user 2026-11-18).
- [ ] Cosmetic review 3/4, the earned set and number checks: one sheet each for the Silver, Gold and Champion recipes, one for the one-off looks (Champion Confetti and Core, the account track's six, the Clockwork daily-box looks, the Starter Pack's and VIP's confetti) and one for the title effects. Claude checks every other skin by numbers for ones that barely change or lose contrast and shows any it flags. The Clockwork daily-box set clashes with the clockwork default look: rename or recolour it here.
- [ ] Cosmetic review 4/4, the launch pick: having seen them all, the user picks which themes sell at launch (the rest in Config.THEMES_HELD, hidden, for After launch), written into the audit's manifest (PENDING); trim `Config.UNLOCK_EVERYTHING.themes` to match. After the polish pass, before the performance pass.
- [ ] Redo the key bindings (user 2026-11-11): go over every action's key with the user first; one action list the gamepad task (After launch) maps too.
- [ ] Thread picker in the Practice Yard (user 2026-11-17): a THREADS tab in the lane menu (PracticeMenu) sets the player's active threads: every thread that fits their loadout, Common and Rare, with its step or stack count, Clear all; threads not yet found in the Codex show as ??? (as the enemies do). Applied through the same perk path a run uses (PerkRules, the Perks attribute), so lane boards and dummies read them; cleared on leaving; nothing counts. Fits phones (worst-case UI).
- [ ] Moving parts on phones, cheap (user 2026-11-17): today low detail (Detail, on by default on phones) stills every cog (`turnCog`) and drops idle life (TrapIdle) and wave-clear reactions. On low detail keep them, cheaply: one shared low-rate stepper (about 10 updates a second, staggered over frames), only the nearest few models in a short range, slower and with fewer moving parts per model (the main cog only), nothing while the frame rate is low. Measured in the Performance pass.
- [ ] Growth hooks (user 2026-11-17; how each is offered and the list reviewed with the user first): a friend-invite prompt on the pad's party card (SocialService) with a small bonus for playing in a party (ask before the numbers: it adds Cogs or XP), and Roblox badges for the milestones the game already tracks (the tutorial's win, the first boss, stage milestones, the Codex tabs; the user creates them, ids in Config).
- [ ] Funnel events (user 2026-11-17): today only the match and the tutorial log funnels (Analytics.funnel). Add the first-session funnel across both places (first join, each tutorial beat, win or Skip, back in the lobby, first real run started and ended, second session), the shops' (opened, an offer seen, bought, Cogs or Robux) and where a run is left; check each shows on the dashboard from a test server.
- [ ] Game analytics (user 2026-11-17: to show where work pays off most): beyond the funnels, custom events (Analytics.event) for what's played and where it goes wrong: each run's map, stage, party size, result and the wave it ended on; forms and threads picked and their win rates; deaths by enemy kind; time in each lobby activity and menu; perk cards and Dares taken; shop and offer views against buys; device kind and low detail on/off with the frame rate. A short doc (docs/analytics.md) of every event and the question it answers, so the read after first traffic is quick. Within Roblox's custom-event limits (check them first).
- [ ] Bug reports (user 2026-11-17): a Report a bug button in Settings (both places): a short text box and an optional kind (bug, idea, too hard), sent with the context attached (version, place, map, stage, wave, device, the last few errors from LogService); rate-limited, text filtered. Decide with the user where reports land first: recommended a DataStore read by Claude through Open Cloud (no outside service; for: nothing to host or pay for; against: no notification when one comes in), or a webhook through a proxy (Discord blocks Roblox directly).
- [ ] Performance pass: the worst case (6 players, a late wave, phones) with every M9 and M10 visual in, including a stress run with 6 players all on the Gnome Hut (every gnome out at once; user 2026-11-15); measure first, then fix. Includes lighter enemy deaths (user 2026-11-15: the flying body parts may lag phones): a pop (EnemyLook.pop, Scatter.fling) makes no new parts, it unanchors the enemy's own, about 6 colliding chunks for 2 s per kill, so a pool won't help; on low detail (Detail) try a smoke poof instead, or a cap on chunks in the air at once. Menus (2026-11-15, after 0.9.6.0): the lobby's Cosmetics menu builds every tile at start (about 24,000 UI objects; since 0.9.7.0 its previews become pictures as they show, about 64 KB of image memory each, which a phone may run out of: then they stay live), and the menu blur sits under a 70% backdrop; Studio can't measure either on a phone. After 0.9.7.0 the loadout menus felt better on a Pixel but still a bit sluggish next to Settings (user 2026-11-15, good enough for now): left to try, the grid's size (about 60 tiles of some 30 UI objects each; Settings has about 80 in all) and the empty ViewportFrames left under each picture (Thumbnail could hide the view and show the picture beside it).
- [ ] Release switch: `Config.TEST_BUILD` false; the leaderboards start over (a new `PREFIX` in Common.Leaderboards, since test tools such as the win cheat post to them); test progress wiped once; the test tools leave Settings.
- [ ] 🤖 AI code review of M10
- [ ] 🎮 User playtest of M10, including a stage 10 clear with no Robux, on a free player's forms and threads
- [ ] Robux products and the Creator dashboard (final step, user 2026-11-15): the user creates every product and pass sold at launch (the audit's manifest in PENDING) with Managed Pricing (Price Optimization and Regional Pricing; the game only reads prices), sets the Match server size to 6, the playable devices to computer, phone and tablet (no console until gamepad controls), enables private servers as the audit decided and adds the `CogPrices` config; Claude puts the ids in `Config.PRODUCTS` / `Config.PASSES`, checks every shop shows the prices read, each purchase grants (Studio test purchases) and nothing held back shows, updates STUDIO_STATE, then the tag.

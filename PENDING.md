# Pending: needs the user

Answer inline or in chat; Claude removes items once settled. Defaults up to 0.4.18.1 approved 2026-11-05; follow-ups are ROADMAP 0.4.18.2-0.4.18.5.

## Decisions
- **Shop fill** (0.4.12.0): a new account owns 1 trap, so offers repeat unlocked forms to fill 3. Bigger roster in M5; decide after some playtesting whether new accounts need more (user 2026-11-05).

## To do on the Creator dashboard (before launch)
- 51 developer products, ids into `Config.PRODUCTS`: 45 theme products (9 themes x Bundle, Confetti, Core, Weapons, Traps; suggested Confetti 49, Core 79, Weapon Skins 99, Trap Skins 199, Bundle 299) into `themeIds`; 6 emotes (Dance, Bow, Flex, Tumble, Shrug, Laugh; 49 each) into `emoteIds`.
- Season pass `Season1` (a new pass each season, old one off sale at its end).
- Set the real release Monday in `Config.SEASON.start` (now the placeholder 2026-11-02).

## Playtests
- 🎮 0.5.13.3: offer cards now on the right and only in build phases (e.g. get low on HP in combat: the Regen Tonic offer waits for the next build); shop Offers tab: "Tray" with its 2 spots over the loadout bar's right end; tabs clear of the title plaque (shop, Codex, lobby Shop/Stats/Loadout); "Match starting in 3..." countdown when everyone is ready.
- 🎮 0.5.13.2 notes: shop header shows your 2 tray spots (buy a trap, see it land there); full windows taller (top reaches into Roblox's top bar between its buttons); match MENU centred; camera at walls (back into a corner, aim along a wall: no see-through?); can't jump into the shop stall or onto lobby counters; silent campfire; emote wheel's soft dim; phone drag: hold 0.3 s (tile pops), then drag; lobby goblins: run or jump into them, juggle them mid-air.
- 🎮 0.5.13.0 Night Market (Workspace `TestMap` is now `NightMarket` for Studio Play; live: Map1's third pad, opens after a Cathedral Gardens clear): is the night readable (too dark or too bright, lanterns too glaring)? Do the three paths and the alleys read clearly, are the alleys useful shortcuts? Are the canopies good spots for ceiling traps? The houses' big corner posts: charming or clunky? Waves are Castle Keep's +20%: too many or too few?
- 🎮 0.5.12.0 Cathedral Gardens (set Workspace `TestMap` to `CathedralGardens` for Studio Play; live: Map1's second pad, opens after a Castle Keep clear): do the garden and the nave read as two separate paths, are the terrace ramp and the grand stair easy to follow (enemies climbing, route ghosts on the slope), is fighting from the balcony/gallery fun, is the players' archway in the cathedral wall easy to find? Waves are Castle Keep's with 25% more per group: too many or too few?
- 🎮 0.5.11.0 flyers (Studio Play on Castle Keep from wave 5, or the Studio sandbox spawning Glider Goblins): do they read as flying over your Barricades and floor traps, is "hit one to ground it" clear, does taking off again after 4 s feel fair or annoying, are the gold air-lane route ghosts readable, and is Skyhunter worth a pick? Look of the glider (spread in flight, folded up on its back on the ground).
- 🎮 0.5.10.0/0.5.10.1 emblems: a new player starts on Easy only; win Castle Keep on Easy (solo for the crown), then Normal opens, then Hard. Does the pad sign's emblem read from a distance, and does the board's Maps tab read well? On the victory screen, does Retry on Normal/Hard take the party to the new match (live only), and is Endless clearly a placeholder? Emblem bonus 100/250/500 (crown half) Cogs.
- 🎮 0.5.7.0 Castle Keep (Studio Play runs it while Workspace `TestMap` is `CastleKeep`; live: the front spoke's pad): do the two lanes and gates read well, are the ward's archways and the ruined-wall crate climbs a useful shortcut (too easy?), and are Tinker's Keep's waves right with two gatehouses?
- 🎮 0.5.6.0 checkpoints on Tinker's Keep: two palisade gates at the path's turns. Do they read as "defend this", is 1500 HP (x team scale) too tough or too weak, and are 20 coins per standing gate per wave worth fighting for? Can you hop the gate easily?
- 🎮 0.4.19.6: chase goblins with the Boomerang; a throw up to ~25 degrees off curves onto the goblin; too forgiving, or locking onto the wrong goblin?
- 🎮 0.4.19.7 shop: do the offer cards read well (name and tags over the picture)? Loadout tab: hover/tap a form for details, drag one onto a slot, tap a slot then a form; on a phone, hold a form then drag it (does the list still scroll normally?)
- 🎮 Retest the Testing Range with 2+ players (2026-11-05 it seemed glitchy, but a loose ethernet cable may explain it). If it's still glitchy, describe what you saw and Claude checks replication.

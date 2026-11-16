# Pending: needs the user

Answer inline or in chat; Claude removes items once settled. Defaults up to 0.4.18.1 approved 2026-11-05; follow-ups are ROADMAP 0.4.18.2-0.4.18.5.

## Decisions
- 0.8.16.0 placeholders to review (settled in M9 Balance pass and M10 Layered music): the daily box odds (`Config.DAILY_BOX`), the Clockwork box cosmetics' look and piece counts (5 / 8 / 12), and the DJ booth's 4 extra tracks (free Creator Store library: Cozy Jazz Lounge, Animal House 60, Old Shoes; `Config.DJ`, `Config.MUSIC` Dj*). Where real music comes from is still decided with the layered music task.
- 0.9.36.0 Cog Shelf defaults (reversible, review at the M9 playtest): Confetti 3,000 and Core 5,000 Cogs, the bottom of the agreed range, since the economy sim has a run earning only about 140-250 Cogs once everything is bought (a Confetti about 20 such runs, the whole shelf about 600); the 8 Cog title effects Crimson, Sky, Mint, Violet (1,500), Sunset, Lagoon (3,000), Royal (4,000), Lantern Glow (6,000); a shelf buy is worn at once. Looks and prices in `Config.TITLE_LOOKS` / `Config.COG_SHELF`.
- 0.9.38.0 Challenges defaults (reversible, review at the M9 playtest): the Daily and Weekly pads moved into the reopened Modes spoke, now the CHALLENGES wing (the hub had no room for a second pad beside the Weekly; to undo, put the Weekly back in the hub and the Daily elsewhere); the Daily keeps 2 extra Dares at stages 3-5; the 20 Weeklies (`Config.WEEKLY_CHALLENGES`: names, loadouts, stage 6-8 plus 1-3 Dares) target about a stage 7-9 run on their map at form level 5, so they may be too hard with fixed level 5 forms; only 4 of the 20 had a live run (one per map; all 20 pass the load-time checks), so play a few. The lobby board's category tabs now size by name length (until the Leaderboard tabs task).
- 0.9.37.0 Death costs score defaults (reversible, review at the M9 playtest): `Config.DOWN_SCORE` = 300 a down (about 5% of a normal 17-wave run's 5,000-9,000 score; the same in a party, whose runs score more); downs in a build phase (a pit fall) cost it too; the Testing Range, Practice Yard and tutorial cost nothing; the "-300" pop shows 3 s.

## To do on the Creator dashboard (before launch)
- 45 developer products, ids into `Config.PRODUCTS`: the theme products (9 themes x Bundle, Confetti, Core, Weapons, Traps; suggested Confetti 49, Core 79, Weapon Skins 99, Trap Skins 199, Bundle 299) into `themeIds`. The 6 emote products wait for emotes (`Config.EMOTES_ON`, After launch).
- 3 Robux unlock products into `Config.PRODUCTS`: UnlockSmall, UnlockMedium, UnlockLarge (suggested 75 / 100 / 150 R$; forms by base price, `Config.ROBUX_UNLOCK`). The old Keep It product is gone (it never had an id).
- 3 supply crate products into `Config.PRODUCTS`: SupplySmall, SupplyMedium, SupplyLarge (suggested 49 / 99 / 199 R$; contents in `Config.SUPPLY_CRATES`). The Repair All product is now AutoRepair (it never had an id).
- 2 Robux title effect products into `Config.PRODUCTS` as `titleIds`: TitleShimmer and TitleRainbow (suggested 99 / 149 R$; 0.9.36.0, Config.TITLE_LOOKS).
- 1 Starter Pack product into `Config.PRODUCTS` as StarterPack (suggested 99 R$; once per player, the game refuses a second).
- 1 game pass, the Tumble Pass, into `Config.PASSES.TumblePass` (suggested 399 R$; replaces the old `Season1` pass, never made).

## Playtests
- One combined M5 + M6 checklist, in ROADMAP (M6). The 2026-11-09 list was played at the 2026-11-12 checkpoint.

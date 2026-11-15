# Pending: needs the user

Answer inline or in chat; Claude removes items once settled. Defaults up to 0.4.18.1 approved 2026-11-05; follow-ups are ROADMAP 0.4.18.2-0.4.18.5.

## Decisions
- 0.8.17.0 code review: does a form from the Starter Pack, a Robux unlock or Keep It use up the first-buy discount? Today owning any locked weapon (or trap), however it came, ends the half price on the first weapon (trap) bought with Cogs; Config says the first one bought with Cogs. Recommend: only Cog unlocks count (for: matches the stated rule and rewards the paying player; against: the client needs `kept` mirrored to show the right price).
- 0.8.17.0 code review: a Robux unlock receipt retried on a later server reads that server's pick (one saved `keepIt` slot): buy A, drop before it lands, buy B elsewhere, and A's receipt grants B while B's grants nothing. Recommend: a pending pick per tier (`keepIt` as a map by product), before launch (for: no paid unlock lost; against: a profile field change and migration).
- 0.8.16.0 placeholders to review: the daily box odds (`Config.DAILY_BOX`), the Clockwork box cosmetics' look and piece counts (5 / 8 / 12), and the DJ booth's 4 extra tracks (free Creator Store library: Cozy Jazz Lounge, Animal House 60, Old Shoes; `Config.DJ`, `Config.MUSIC` Dj*). Where real music comes from is still decided with the layered music task.

## To do on the Creator dashboard (before launch)
- 51 developer products, ids into `Config.PRODUCTS`: 45 theme products (9 themes x Bundle, Confetti, Core, Weapons, Traps; suggested Confetti 49, Core 79, Weapon Skins 99, Trap Skins 199, Bundle 299) into `themeIds`; 6 emotes (Dance, Bow, Flex, Tumble, Shrug, Laugh; 49 each) into `emoteIds`.
- 3 Robux unlock products into `Config.PRODUCTS`: UnlockSmall, UnlockMedium, UnlockLarge (suggested 75 / 100 / 150 R$; forms by base price, `Config.ROBUX_UNLOCK`). The old Keep It product is gone (it never had an id).
- 3 supply crate products into `Config.PRODUCTS`: SupplySmall, SupplyMedium, SupplyLarge (suggested 49 / 99 / 199 R$; contents in `Config.SUPPLY_CRATES`). The Repair All product is now AutoRepair (it never had an id).
- 1 Starter Pack product into `Config.PRODUCTS` as StarterPack (suggested 99 R$; once per player, the game refuses a second).
- 1 game pass, the Tumble Pass, into `Config.PASSES.TumblePass` (suggested 399 R$; replaces the old `Season1` pass, never made).

## Playtests
- 0.8.17.0 (part of the M8 playtest), on a small phone: a match's build bar with the tray toggle (and the tray out) beside the card, and the end screen after a level-up with Keep It showing; nothing should run off screen.
- 0.8.16.0 (part of the M8 playtest): open the daily box at the hub chest and the VIP chest; the top bar's chest button and its arrow; the DJ booth with a second player listening; the VIP pad with two players: invite from the card, Join on the other screen, Start, and the guest walking back out through the VIP gate.
- One combined M5 + M6 checklist, in ROADMAP (M6). The 2026-11-09 list was played at the 2026-11-12 checkpoint.

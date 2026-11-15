# Pending: needs the user

Answer inline or in chat; Claude removes items once settled. Defaults up to 0.4.18.1 approved 2026-11-05; follow-ups are ROADMAP 0.4.18.2-0.4.18.5.

## Decisions

## To do on the Creator dashboard (before launch)
- 51 developer products, ids into `Config.PRODUCTS`: 45 theme products (9 themes x Bundle, Confetti, Core, Weapons, Traps; suggested Confetti 49, Core 79, Weapon Skins 99, Trap Skins 199, Bundle 299) into `themeIds`; 6 emotes (Dance, Bow, Flex, Tumble, Shrug, Laugh; 49 each) into `emoteIds`.
- 3 Robux unlock products into `Config.PRODUCTS`: UnlockSmall, UnlockMedium, UnlockLarge (suggested 75 / 100 / 150 R$; forms by base price, `Config.ROBUX_UNLOCK`). The old Keep It product is gone (it never had an id).
- 1 Starter Pack product into `Config.PRODUCTS` as StarterPack (suggested 99 R$; once per player, the game refuses a second).
- The permanent pass (replaces `Season1` and `Config.SEASON.start`; set up at the M8 monetization task).

## Playtests
- One combined M5 + M6 checklist, in ROADMAP (M6). The 2026-11-09 list was played at the 2026-11-12 checkpoint.

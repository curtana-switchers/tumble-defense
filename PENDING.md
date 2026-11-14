# Pending: needs the user

Answer inline or in chat; Claude removes items once settled. Defaults up to 0.4.18.1 approved 2026-11-05; follow-ups are ROADMAP 0.4.18.2-0.4.18.5.

## Decisions
From the M7 code review (2026-11-14); recommended pick first:
- **Boss beat without the dodge**: a player who walks away from the troll in wave 7 never gets a log rolled at them; the troll reaches the Core's end, is removed and the tutorial is won with no dodge lesson. (a) the troll stops short of the Core until a log has missed the player (the tutorial waits for the player); (b) leave it (only a player who wanders off misses it).
- **A weapon bought at the match stall mid-fight is equipped at once**, though swaps are build-phase only (LoadoutService `equipBought`, since 0.7.10.2). (a) keep it: the buy is the swap, and the Loadout lock-in idea will settle swaps; (b) equip it at the next build phase.
- **Shop glyph on touch**: before the stall's menu opens (BuyFlail, BuySpring, Patch), the tapping hand floats mid-screen at nothing; the world arrow is over the stall. (a) put the hand over the stall's prompt bubble; (b) hide the hand until the menu opens. Watch for it in the M7 playtest on a phone.

## To do on the Creator dashboard (before launch)
- 51 developer products, ids into `Config.PRODUCTS`: 45 theme products (9 themes x Bundle, Confetti, Core, Weapons, Traps; suggested Confetti 49, Core 79, Weapon Skins 99, Trap Skins 199, Bundle 299) into `themeIds`; 6 emotes (Dance, Bow, Flex, Tumble, Shrug, Laugh; 49 each) into `emoteIds`.
- The permanent pass (replaces `Season1` and `Config.SEASON.start`; set up at the M8 monetization task).

## Playtests
- One combined M5 + M6 checklist, in ROADMAP (M6). The 2026-11-09 list was played at the 2026-11-12 checkpoint.

# Pending: needs the user

Answer inline or in chat; Claude removes items once settled. Defaults up to 0.4.18.1 approved 2026-11-05; follow-ups are ROADMAP 0.4.18.2-0.4.18.5.

## Decisions
From the M6 code review (0.6.19.0). Each is built as "keep" for now; say the letter to change it.
- **Wave banner's "Account +N"**: it shows 15 XP a wave, which only a win pays; a lost run pays a flat 50 (none under 3 waves). (a) Keep. (b, recommended) Pay the wave XP on a loss too, without the win's 150: the banner is then true, and a long lost run is worth more than a short one; against: XP comes faster, so the economy model needs a rerun. (c) Show "on a win" beside it: honest, but more text on the banner.
- **Picked Dares on hard stages**: a picked Dare pays its coins on every armored, enchanted or Elite kill, also those the stage's own Dares made so: one Ironclad pays about twice as much on stage 10 as on stage 1. (a) Keep. (b, recommended) Scale a picked Dare's kill coins by the stage's kill pay: hard stages pay less, as for kills; against: the card's "+8" then reads lower on hard stages.
- **Carried players**: a new account in a stage 10 party gets all ten first-clear bonuses in one win (3,850 Cogs) and the stage goals at once. (a, recommended) Keep: playing with friends should feel generous, and each bonus pays once anyway; against: four carried wins give two thirds of every unlock's Cogs. (b) Pay only the stage played, the skipped ones staying unpaid until cleared in turn.
- **VIP start coins in ranked modes**: a VIP owner starts the Weekly Challenge on 800 coins, not 700, and gets none extra in Endless. (a) Keep. (b, recommended) None in the Weekly Challenge, "the same for everyone", and keep none in Endless; against: one less place the pass is felt. Settle with the M8 monetization task at the latest.
- **Team boards**: every member of a team gets a row, so one 4-player team fills 4 of a team board's 10 rows. (a, recommended) Keep: every player sees their own name; against: at most a few teams show. (b) One row per team under its leader ("Name +3").
- **A teammate's trap on your mount**: a Stone Wall or Canopy can't be sold while it holds traps, and only a trap's owner sells it, so a teammate's trap pins your mount. (a) Keep. (b, recommended) The mount's owner may sell it, its traps sold with it and refunded to their owners; against: a teammate can remove your trap that way.

## To do on the Creator dashboard (before launch)
- 51 developer products, ids into `Config.PRODUCTS`: 45 theme products (9 themes x Bundle, Confetti, Core, Weapons, Traps; suggested Confetti 49, Core 79, Weapon Skins 99, Trap Skins 199, Bundle 299) into `themeIds`; 6 emotes (Dance, Bow, Flex, Tumble, Shrug, Laugh; 49 each) into `emoteIds`.
- The permanent pass (replaces `Season1` and `Config.SEASON.start`; set up at the M8 monetization task).

## Playtests
- None open. The 2026-11-09 list was played at the 2026-11-12 checkpoint and Claude's defaults were kept, apart from the ROADMAP tasks marked "checkpoint 2026-11-12". The new-account check and two 2-player edge cases are on the M5 user playtest line in ROADMAP.

# Pending: needs the user

Answer inline or in chat; Claude removes items once settled. Defaults up to 0.4.18.1 approved 2026-11-05; follow-ups are ROADMAP 0.4.18.2-0.4.18.5.

## Decisions
- **Match setup from teleport data** (M5 review): the match takes its map, difficulty and party from the first arrival's teleport data, which a client can edit, so a player could win emblems on a map or difficulty they never opened. Options: (A, recommended) the lobby notes map, difficulty and party server to server, as it already does for the range's mode (for: closes it fully, the project's own rule; against: one more MemoryStore call every match start can fail on); (B) the match only pays emblems if someone who joined had that map and difficulty open (for: no new dependency; against: a party whose leader drops in the teleport loses its emblems). Could wait for M6, which reworks difficulties and saved clears anyway.
- **Hollow ramps** (M5 review): the open-sided ramps on Cathedral Gardens (the two Stage ramps) and Night Market (StageRamp) are a thin slab with a gap underneath you can see into. Recommended: fill them with `MapKit.slope` (for: looks solid; against: changes approved map looks, needs your eyes).

## To do on the Creator dashboard (before launch)
- 51 developer products, ids into `Config.PRODUCTS`: 45 theme products (9 themes x Bundle, Confetti, Core, Weapons, Traps; suggested Confetti 49, Core 79, Weapon Skins 99, Trap Skins 199, Bundle 299) into `themeIds`; 6 emotes (Dance, Bow, Flex, Tumble, Shrug, Laugh; 49 each) into `emoteIds`.
- Season pass `Season1` (a new pass each season, old one off sale at its end).
- Set the real release Monday in `Config.SEASON.start` (now the placeholder 2026-11-02).

## Playtests
- None open. The 2026-11-09 list was played at the 2026-11-12 checkpoint and Claude's defaults were kept, apart from the ROADMAP tasks marked "checkpoint 2026-11-12". The new-account check and two 2-player edge cases are on the M5 user playtest line in ROADMAP.

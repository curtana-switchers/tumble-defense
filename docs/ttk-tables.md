# TTK tables (0.3.8.8, for the 0.3.9 balance pass)

Time to kill in seconds, from the first damage to death. Made on 2026-11-02 at version 0.3.8.8.

- Math: `src/match/server/TtkRules.luau` (server only). Rerun it by pasting `tests/TtkMath.luau` into MCP `execute_luau` during a playtest.
- Live: `tests/TtkLive.luau` in the test range: Workspace `TestRange` on, Play, paste it on the Server, and poll `ServerStorage.TtkLive`. It takes about 6 minutes.

## Math assumptions
- Tier 0, no perks, one source alone.
- The enemy stays in reach the whole time: no walking out of a zone, knocks don't carry it away, no slams, pits or Juggles.
- A defense strikes every cooldown from its first strike. A weapon attacks back to back, its chain looping, and every strike lands.
- Weapon crits count as expected value (`Config.CRIT`, primed while Staggered or Exposed). Defenses never crit.
- A defense's `leaves` surface lies under the enemy from the first strike, adding its statuses every `Config.SURFACE_TICK`.
- The Storm Cloud's lightning (0.4.0.7, every 4th shower) isn't counted; its rows are the Rain Cloud's.
- Gives up after 120 s (">120"). "1 hit" means the first damage kills.

## Defenses, math (seconds in reach)
| | Goblin | Goblin Helmet | Goblin Shield, Helmet | Goblin Full | GoblinArcher | GoblinArcher Helmet | GoblinArcher Shield, Helmet | GoblinArcher Full | OrcShaman | OrcShaman Helmet | OrcShaman Shield, Helmet | OrcShaman Full | Orc | Orc Helmet | Orc Shield, Helmet | Orc Full | Ogre | Ogre Helmet | Ogre Shield, Helmet | Ogre Full |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Spring Pad | 9.0 | 12.0 | 15.0 | 18.0 | 12.0 | 15.0 | 18.0 | 21.0 | 24.0 | 30.0 | 36.0 | 42.0 | 27.0 | 33.0 | 39.0 | 45.0 | 87.0 | 102.0 | 120.0 | >120 |
| Rain Cloud | 22.5 | 30.0 | 40.0 | 52.5 | 27.5 | 35.0 | 47.5 | 60.0 | 55.0 | 72.5 | 95.0 | >120 | 60.0 | 80.0 | 105.0 | >120 | >120 | >120 | >120 | >120 |
| Battering Ram | 2.5 | 2.5 | 5.0 | 5.0 | 2.5 | 5.0 | 5.0 | 5.0 | 7.5 | 10.0 | 10.0 | 12.5 | 7.5 | 10.0 | 12.5 | 15.0 | 27.5 | 32.5 | 40.0 | 47.5 |
| Lightning Spire | 4.5 | 6.0 | 7.5 | 10.5 | 4.5 | 6.0 | 9.0 | 12.0 | 10.5 | 13.5 | 18.0 | 24.0 | 12.0 | 15.0 | 21.0 | 27.0 | 36.0 | 48.0 | 63.0 | 81.0 |
| Stone Crusher | 1 hit | 4.0 | 4.0 | 4.0 | 4.0 | 4.0 | 4.0 | 4.0 | 8.0 | 8.0 | 12.0 | 12.0 | 8.0 | 8.0 | 12.0 | 12.0 | 28.0 | 32.0 | 40.0 | 44.0 |
| Lava Cauldron | 3.0 | 3.0 | 6.0 | 12.0 | 3.0 | 4.0 | 9.0 | 12.0 | 6.0 | 10.0 | 18.0 | 27.0 | 7.0 | 11.5 | 20.0 | 29.5 | 22.5 | 39.0 | 63.0 | 93.0 |
| Spike Tiles | 1.5 | 3.0 | 4.5 | 4.5 | 3.0 | 3.0 | 4.5 | 6.0 | 6.0 | 7.5 | 9.0 | 12.0 | 6.0 | 7.5 | 10.5 | 13.5 | 19.5 | 25.5 | 34.5 | 43.5 |
| Tar Pit | 57.0 | 75.0 | 99.0 | >120 | 66.0 | 87.0 | 114.0 | >120 | >120 | >120 | >120 | >120 | >120 | >120 | >120 | >120 | >120 | >120 | >120 | >120 |
| Hot Coals | 3.0 | 6.0 | 12.0 | 18.5 | 4.0 | 7.0 | 13.5 | 22.0 | 8.5 | 17.5 | 30.0 | 47.5 | 9.0 | 18.0 | 33.0 | 51.0 | 27.5 | 60.5 | 105.5 | >120 |
| Snare | 5.0 | 10.0 | 10.0 | 15.0 | 5.0 | 10.0 | 15.0 | 15.0 | 15.0 | 20.0 | 30.0 | 35.0 | 15.0 | 25.0 | 30.0 | 40.0 | 55.0 | 75.0 | 100.0 | >120 |
| Frost Gargoyle | 17.5 | 25.0 | 32.5 | 42.5 | 20.0 | 27.5 | 37.5 | 47.5 | 42.5 | 57.5 | 75.0 | 97.5 | 47.5 | 62.5 | 82.5 | 107.5 | >120 | >120 | >120 | >120 |
| Dragon Head | 2.5 | 5.0 | 9.5 | 12.5 | 3.0 | 7.5 | 10.0 | 15.0 | 7.0 | 13.0 | 20.5 | 29.0 | 7.5 | 14.5 | 22.5 | 32.5 | 22.5 | 42.5 | 67.5 | 97.5 |
| Rust Gargoyle | 27.0 | 33.0 | 39.0 | 45.0 | 33.0 | 36.0 | 45.0 | 54.0 | 66.0 | 75.0 | 90.0 | 105.0 | 72.0 | 84.0 | 99.0 | 117.0 | >120 | >120 | >120 | >120 |
| Iron Claw | 8.0 | 12.0 | 16.0 | 20.0 | 8.0 | 12.0 | 16.0 | 24.0 | 20.0 | 28.0 | 36.0 | 48.0 | 24.0 | 32.0 | 40.0 | 52.0 | 24.0 | 32.0 | 44.0 | 56.0 |
| Arrow Tower | 9.8 | 14.0 | 18.2 | 23.8 | 11.2 | 15.4 | 21.0 | 26.6 | 23.8 | 32.2 | 42.0 | 54.6 | 26.6 | 35.0 | 46.2 | 60.2 | 82.6 | 107.8 | >120 | >120 |
| Ballista | 1 hit | 1 hit | 1 hit | 1 hit | 1 hit | 1 hit | 1 hit | 1 hit | 3.5 | 3.5 | 3.5 | 3.5 | 3.5 | 3.5 | 3.5 | 3.5 | 17.5 | 17.5 | 17.5 | 17.5 |
| Swinging Log | 1 hit | 4.5 | 4.5 | 4.5 | 4.5 | 4.5 | 4.5 | 4.5 | 9.0 | 9.0 | 13.5 | 13.5 | 9.0 | 9.0 | 13.5 | 13.5 | 31.5 | 36.0 | 45.0 | 49.5 |
| Thorn Hedge | 13.0 | 17.0 | 22.0 | 29.0 | 14.0 | 19.0 | 25.0 | 33.0 | 29.0 | 38.0 | 50.0 | 65.0 | 33.0 | 43.0 | 56.0 | 73.0 | 99.0 | >120 | >120 | >120 |

## Weapons, math (seconds attacking back to back)
Math only. A headless run can't aim or swing like a player, so the live weapon numbers come from the range's RANGE panel instead.

| | Goblin | Goblin Helmet | Goblin Shield, Helmet | Goblin Full | GoblinArcher | GoblinArcher Helmet | GoblinArcher Shield, Helmet | GoblinArcher Full | OrcShaman | OrcShaman Helmet | OrcShaman Shield, Helmet | OrcShaman Full | Orc | Orc Helmet | Orc Shield, Helmet | Orc Full | Ogre | Ogre Helmet | Ogre Shield, Helmet | Ogre Full |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Repeater Crossbow | 0.5 | 0.5 | 0.9 | 1.0 | 0.5 | 0.6 | 1.0 | 1.1 | 1.1 | 1.4 | 1.8 | 1.9 | 1.4 | 1.5 | 1.9 | 2.2 | 3.6 | 4.2 | 5.0 | 5.9 |
| War Hammer | 0.4 | 0.4 | 1.2 | 1.2 | 0.4 | 0.4 | 1.2 | 1.2 | 1.2 | 1.2 | 1.8 | 2.2 | 1.2 | 1.8 | 1.8 | 2.2 | 4.8 | 5.4 | 6.6 | 7.7 |
| Short Sword | 0.4 | 1.0 | 1.0 | 1.6 | 1.0 | 1.0 | 1.6 | 2.1 | 1.6 | 2.1 | 2.9 | 4.2 | 2.1 | 2.6 | 3.2 | 4.2 | 5.8 | 8.0 | 10.6 | 13.8 |
| Spark Wand | 0.9 | 1.2 | 1.5 | 1.8 | 0.9 | 1.2 | 1.8 | 2.1 | 2.1 | 2.7 | 3.6 | 4.5 | 2.1 | 3.0 | 3.9 | 5.1 | 6.9 | 9.0 | 12.0 | 15.6 |
| Longbow | 1 hit | 0.8 | 0.8 | 1.7 | 0.8 | 0.8 | 0.8 | 1.7 | 1.7 | 1.7 | 2.5 | 3.4 | 1.7 | 2.5 | 3.4 | 4.2 | 5.9 | 7.6 | 10.2 | 12.7 |
| Boomerang | 0.6 | 1.2 | 1.2 | 1.8 | 0.6 | 1.2 | 1.8 | 2.4 | 1.8 | 3.0 | 3.6 | 4.8 | 2.4 | 3.0 | 4.2 | 5.4 | 7.2 | 9.6 | 13.2 | 16.8 |
| Unarmed | 1.9 | 2.5 | 3.1 | 3.8 | 1.9 | 2.5 | 3.8 | 4.3 | 4.3 | 5.7 | 7.6 | 9.5 | 4.3 | 6.2 | 8.1 | 10.8 | 14.6 | 19.0 | 25.3 | 32.9 |

## Defenses, live / math
How the live run works: one defense per lane, and the dummy walks its loop past it (the walk back counts toward the time). Each kind is tested bare, and the Orc with each armor set. A round lasts at most 15 s. Each cell is live / math:
- A plain number is the average time to kill.
- "~" is an estimate (toughness / DPS) when nothing died within the round.
- "-" means the dummy took no damage.

Towers ran in their own batch on lanes 1, 4 and 7, because they shoot over lane walls.

| | Goblin | GoblinArcher | OrcShaman | Orc | Ogre | Orc Helmet | Orc Shield, Helmet | Orc Full |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Spring Pad | 4.0 / 9.0 | 4.2 / 12.0 | ~45 / 24.0 | ~32 / 27.0 | - / 87.0 | ~30 / 33.0 | ~37 / 39.0 | ~46 / 45.0 |
| Rain Cloud | ~25 / 22.5 | ~35 / 27.5 | - / 55.0 | ~100 / 60.0 | ~375 / >120 | ~130 / 80.0 | ~155 / 105.0 | ~220 / >120 |
| Battering Ram | 0.1 / 2.5 | 0.1 / 2.5 | ~5 / 7.5 | 12.5 / 7.5 | - / 27.5 | ~15 / 10.0 | ~13 / 12.5 | ~17 / 15.0 |
| Lightning Spire | 4.0 / 4.5 | 8.5 / 4.5 | ~9 / 10.5 | ~24 / 12.0 | ~51 / 36.0 | ~22 / 15.0 | ~22 / 21.0 | ~33 / 27.0 |
| Stone Crusher | 1 hit / 1 hit | 4.6 / 4.0 | ~11 / 8.0 | ~11 / 8.0 | ~35 / 28.0 | ~11 / 8.0 | ~17 / 12.0 | ~14 / 12.0 |
| Lava Cauldron | 4.6 / 3.0 | 4.2 / 3.0 | 8.5 / 6.0 | 9.4 / 7.0 | ~35 / 22.5 | ~17 / 11.5 | ~42 / 20.0 | ~55 / 29.5 |
| Spike Tiles | 3.0 / 1.5 | 6.9 / 3.0 | - / 6.0 | ~19 / 6.0 | - / 19.5 | ~22 / 7.5 | ~33 / 10.5 | ~42 / 13.5 |
| Tar Pit | ~67 / 57.0 | ~112 / 66.0 | - / >120 | ~333 / >120 | - / >120 | ~260 / >120 | ~340 / >120 | ~440 / >120 |
| Hot Coals | 3.5 / 3.0 | 3.7 / 4.0 | 12.0 / 8.5 | 10.5 / 9.0 | ~83 / 27.5 | ~68 / 18.0 | ~94 / 33.0 | ~116 / 51.0 |
| Snare | - / 5.0 | 6.4 / 5.0 | ~24 / 15.0 | ~25 / 15.0 | - / 55.0 | ~19 / 25.0 | ~28 / 30.0 | ~37 / 40.0 |
| Frost Gargoyle | ~25 / 17.5 | ~28 / 20.0 | ~100 / 42.5 | ~111 / 47.5 | ~273 / >120 | ~144 / 62.5 | ~189 / 82.5 | ~244 / 107.5 |
| Dragon Head | 2.9 / 2.5 | 4.2 / 3.0 | 11.6 / 7.0 | 10.4 / 7.5 | ~26 / 22.5 | ~46 / 14.5 | ~61 / 22.5 | ~79 / 32.5 |
| Rust Gargoyle | ~33 / 27.0 | ~45 / 33.0 | ~129 / 66.0 | ~100 / 72.0 | ~375 / >120 | ~62 / 84.0 | ~85 / 99.0 | ~105 / 117.0 |
| Iron Claw | 9.0 / 8.0 | 10.7 / 8.0 | - / 20.0 | ~42 / 24.0 | ~39 / 24.0 | ~35 / 32.0 | ~41 / 40.0 | ~59 / 52.0 |
| Arrow Tower | 10.1 / 9.8 | ~17 / 11.2 | ~56 / 23.8 | ~33 / 26.6 | ~158 / 82.6 | ~39 / 35.0 | ~52 / 46.2 | ~67 / 60.2 |
| Ballista | 1 hit / 1 hit | 1 hit / 1 hit | 3.5 / 3.5 | 3.5 / 3.5 | ~24 / 17.5 | 3.5 / 3.5 | 3.5 / 3.5 | 3.5 / 3.5 |
| Swinging Log | 1 hit / 1 hit | 0.1 / 4.5 | 8.3 / 9.0 | ~11 / 9.0 | ~68 / 31.5 | 7.0 / 9.0 | ~13 / 13.5 | ~18 / 13.5 |
| Thorn Hedge | ~44 / 13.0 | ~16 / 14.0 | ~17 / 29.0 | ~19 / 33.0 | ~231 / 99.0 | ~43 / 43.0 | ~121 / 56.0 | ~67 / 73.0 |

## What the gaps show
- **Ballista** matches exactly (3.5 s against every Orc set): the math and the hit rules agree. Fast single-target defenses (Stone Crusher, Lava Cauldron, Hot Coals and Dragon Head on light enemies) land close to the math too.
- **Knocks kill early on light enemies.** Battering Ram, Spring Pad and Swinging Log kill Goblins and Archers far faster live: they slam them into the lane walls, and the math leaves slams out. Against Orcs they line up with the math again.
- **Zone and slow traps lose most of their uptime.** Rain Cloud, Frost Gargoyle, Rust Gargoyle, Tar Pit and Spike Tiles take 1.5-4x the math against Orcs and Ogres: the dummy spends most of its loop out of reach. On a real map that comes down to placement and to how long enemies stay in a zone.
- **Ogres and Shamans shut traps off.** The "-" cells (no damage in 15 s) are mostly Ogres beside floor and wall traps (Spring Pad, Spike Tiles, Snare, Battering Ram, Iron Claw) and Orc Shamans. Ogres attack defenses in reach and Shamans Hex traps, both of which turn a trap off. Not confirmed one by one.
- **Small enemies can slip past small floor traps.** A Goblin walking its loop off-center can miss 1-cell traps (Snare, and Spike Tiles in an earlier run).
- **Since 0.4.0.6** (not rerun): Spike Tiles, Hot Coals and Tar Pit hit each enemy on them on its own (one enemy alone: same as before), and Tar Pit's Goo gives Tarred (speed x0.3, was Slowed x0.6), so its value is the slow, not its damage.
- Live numbers vary from run to run: one dummy per cell and routes that wander. Use the math table to rank defenses and the live table to spot what the math leaves out.

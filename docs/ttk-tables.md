# TTK tables (0.5.49.0 balance pass)

Time to kill in seconds, from the first damage to death. Made on 2026-11-11 for 0.5.49.0 (after its tuning; the 0.3.8.8 tables are in git history).

- Math: `src/match/server/TtkRules.luau` (server only). Rerun it by pasting `tests/TtkMath.luau` into MCP `execute_luau` during a playtest.
- Live: `tests/TtkLive.luau` in the test range: Workspace `TestRange` on, Play, paste it on the Server, and poll `ServerStorage.TtkLive`. It takes about 12 minutes of game time. Studio throttles an unfocused playtest, so hold an MCP call open (a `task.wait` loop of ~110 s) while it runs, or it barely advances.

## Math assumptions
- Tier 0, no perks, one source alone.
- The enemy stays in reach the whole time: no walking out of a zone, knocks don't carry it away, no slams, pits or Juggles.
- A defense strikes every cooldown from its first strike. A weapon attacks back to back, its chain looping, and every strike lands (all 5 of a Volley Bow fan).
- Weapon crits count as expected value (`Config.CRIT`, primed while Staggered or Exposed). Defenses never crit.
- A defense's `leaves` surface lies under the enemy from the first strike, adding its statuses every `Config.SURFACE_TICK`.
- Not modelled: the Storm Cloud's lightning, multi-target hits (volleys, chains, pierce, bounces, blasts), Gnome Hut gnomes (its row is the Hut's own hits; use the live table). Gives up after 120 s (">120"). "1 hit" means the first damage kills.

## Defenses, math (seconds in reach)
| | GliderGoblin | GliderGoblin Helmet | GliderGoblin Shield, Helmet | GliderGoblin Full | Goblin | Goblin Helmet | Goblin Shield, Helmet | Goblin Full | GoblinArcher | GoblinArcher Helmet | GoblinArcher Shield, Helmet | GoblinArcher Full | OrcShaman | OrcShaman Helmet | OrcShaman Shield, Helmet | OrcShaman Full | Orc | Orc Helmet | Orc Shield, Helmet | Orc Full | Ogre | Ogre Helmet | Ogre Shield, Helmet | Ogre Full |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Spring Pad | 9.0 | 12.0 | 12.0 | 15.0 | 9.0 | 12.0 | 15.0 | 18.0 | 12.0 | 15.0 | 18.0 | 21.0 | 24.0 | 30.0 | 36.0 | 42.0 | 27.0 | 33.0 | 39.0 | 45.0 | 87.0 | 102.0 | 120.0 | >120 |
| Storm Cloud | 20.0 | 27.5 | 35.0 | 47.5 | 22.5 | 30.0 | 40.0 | 52.5 | 27.5 | 35.0 | 47.5 | 60.0 | 55.0 | 72.5 | 95.0 | >120 | 60.0 | 80.0 | 105.0 | >120 | >120 | >120 | >120 | >120 |
| Battering Ram | 2.5 | 2.5 | 2.5 | 5.0 | 2.5 | 2.5 | 5.0 | 5.0 | 2.5 | 5.0 | 5.0 | 5.0 | 7.5 | 10.0 | 10.0 | 12.5 | 7.5 | 10.0 | 12.5 | 15.0 | 27.5 | 32.5 | 40.0 | 47.5 |
| Lightning Spire | 3.0 | 4.5 | 6.0 | 9.0 | 4.5 | 6.0 | 7.5 | 10.5 | 4.5 | 6.0 | 9.0 | 12.0 | 10.5 | 13.5 | 18.0 | 24.0 | 12.0 | 15.0 | 21.0 | 27.0 | 36.0 | 48.0 | 63.0 | 81.0 |
| Stone Crusher | 1 hit | 4.0 | 4.0 | 4.0 | 1 hit | 4.0 | 4.0 | 4.0 | 4.0 | 4.0 | 4.0 | 4.0 | 8.0 | 8.0 | 12.0 | 12.0 | 8.0 | 8.0 | 12.0 | 12.0 | 28.0 | 32.0 | 40.0 | 44.0 |
| Lava Cauldron | 2.5 | 3.0 | 6.0 | 9.0 | 3.0 | 3.0 | 6.0 | 12.0 | 3.0 | 4.0 | 9.0 | 12.0 | 6.0 | 10.0 | 18.0 | 27.0 | 7.0 | 11.5 | 20.0 | 29.5 | 22.5 | 39.0 | 63.0 | 93.0 |
| Spike Tiles | 1.5 | 3.0 | 3.0 | 4.5 | 1.5 | 3.0 | 4.5 | 4.5 | 3.0 | 3.0 | 4.5 | 6.0 | 6.0 | 7.5 | 9.0 | 12.0 | 6.0 | 7.5 | 10.5 | 13.5 | 19.5 | 25.5 | 34.5 | 43.5 |
| Tar Pit | 51.0 | 66.0 | 87.0 | 114.0 | 57.0 | 75.0 | 99.0 | >120 | 66.0 | 87.0 | 114.0 | >120 | >120 | >120 | >120 | >120 | >120 | >120 | >120 | >120 | >120 | >120 | >120 | >120 |
| Hot Coals | 3.0 | 6.0 | 12.0 | 18.0 | 3.0 | 6.0 | 12.0 | 18.5 | 4.0 | 7.0 | 13.5 | 22.0 | 8.5 | 17.5 | 30.0 | 47.5 | 9.0 | 18.0 | 33.0 | 51.0 | 27.5 | 60.5 | 105.5 | >120 |
| Snare | 5.0 | 5.0 | 10.0 | 15.0 | 5.0 | 10.0 | 10.0 | 15.0 | 5.0 | 10.0 | 15.0 | 15.0 | 15.0 | 20.0 | 30.0 | 35.0 | 15.0 | 25.0 | 30.0 | 40.0 | 55.0 | 75.0 | 100.0 | >120 |
| Icicle Tiles | 4.0 | 6.0 | 8.0 | 10.0 | 4.0 | 6.0 | 8.0 | 12.0 | 6.0 | 8.0 | 10.0 | 14.0 | 12.0 | 16.0 | 20.0 | 28.0 | 14.0 | 18.0 | 24.0 | 30.0 | 42.0 | 54.0 | 72.0 | 94.0 |
| Bramble Bed | 42.0 | 63.0 | 77.0 | 105.0 | 49.0 | 70.0 | 91.0 | 119.0 | 56.0 | 77.0 | 105.0 | >120 | 119.0 | >120 | >120 | >120 | >120 | >120 | >120 | >120 | >120 | >120 | >120 | >120 |
| Lodestone Rune | 28.0 | 38.5 | 49.0 | 66.5 | 31.5 | 42.0 | 56.0 | 73.5 | 38.5 | 49.0 | 66.5 | 84.0 | 77.0 | 101.5 | >120 | >120 | 84.0 | 112.0 | >120 | >120 | >120 | >120 | >120 | >120 |
| Jinx Sigil | 25.0 | 35.0 | 45.0 | 60.0 | 30.0 | 40.0 | 50.0 | 70.0 | 30.0 | 45.0 | 60.0 | 80.0 | 65.0 | 90.0 | 120.0 | >120 | 75.0 | 100.0 | >120 | >120 | >120 | >120 | >120 | >120 |
| Frost Gargoyle | 15.0 | 22.5 | 27.5 | 37.5 | 17.5 | 25.0 | 32.5 | 42.5 | 20.0 | 27.5 | 37.5 | 47.5 | 42.5 | 57.5 | 75.0 | 97.5 | 47.5 | 62.5 | 82.5 | 107.5 | >120 | >120 | >120 | >120 |
| Dragon Head | 2.5 | 5.0 | 8.5 | 12.0 | 2.5 | 5.0 | 9.5 | 12.5 | 3.0 | 7.5 | 10.0 | 15.0 | 7.0 | 13.0 | 20.5 | 29.0 | 7.5 | 14.5 | 22.5 | 32.5 | 22.5 | 42.5 | 67.5 | 97.5 |
| Rust Gargoyle | 24.0 | 30.0 | 33.0 | 42.0 | 27.0 | 33.0 | 39.0 | 45.0 | 33.0 | 36.0 | 45.0 | 54.0 | 66.0 | 75.0 | 90.0 | 105.0 | 72.0 | 84.0 | 99.0 | 117.0 | >120 | >120 | >120 | >120 |
| Iron Claw | 8.0 | 8.0 | 12.0 | 16.0 | 8.0 | 12.0 | 16.0 | 20.0 | 8.0 | 12.0 | 16.0 | 24.0 | 20.0 | 28.0 | 36.0 | 48.0 | 24.0 | 32.0 | 40.0 | 52.0 | 24.0 | 32.0 | 44.0 | 56.0 |
| Arrow Tower | 5.6 | 8.4 | 11.2 | 15.4 | 7.0 | 9.8 | 12.6 | 16.8 | 8.4 | 11.2 | 14.0 | 19.6 | 16.8 | 22.4 | 29.4 | 39.2 | 19.6 | 25.2 | 33.6 | 43.4 | 58.8 | 77.0 | 100.8 | >120 |
| Ballista | 1 hit | 1 hit | 1 hit | 1 hit | 1 hit | 1 hit | 1 hit | 1 hit | 1 hit | 1 hit | 1 hit | 1 hit | 3.5 | 3.5 | 3.5 | 3.5 | 3.5 | 3.5 | 3.5 | 3.5 | 17.5 | 17.5 | 17.5 | 17.5 |
| Sun Prism | 3.5 | 5.0 | 6.5 | 8.5 | 4.5 | 5.5 | 7.5 | 9.5 | 5.0 | 6.5 | 8.5 | 11.0 | 10.0 | 13.0 | 17.0 | 22.0 | 11.0 | 14.5 | 19.0 | 24.5 | 13.5 | 17.5 | 23.0 | 29.5 |
| Boulder Cannon | 3.0 | 3.0 | 3.0 | 3.0 | 3.0 | 3.0 | 3.0 | 6.0 | 3.0 | 3.0 | 6.0 | 6.0 | 6.0 | 9.0 | 12.0 | 12.0 | 9.0 | 9.0 | 12.0 | 15.0 | 27.0 | 33.0 | 39.0 | 45.0 |
| Wisp Orb | 4.8 | 8.0 | 9.6 | 12.8 | 6.4 | 8.0 | 11.2 | 14.4 | 6.4 | 9.6 | 12.8 | 17.6 | 14.4 | 19.2 | 25.6 | 33.6 | 17.6 | 22.4 | 28.8 | 38.4 | 52.8 | 68.8 | 89.6 | 116.8 |
| Swinging Log | 1 hit | 4.5 | 4.5 | 4.5 | 1 hit | 4.5 | 4.5 | 4.5 | 4.5 | 4.5 | 4.5 | 4.5 | 9.0 | 9.0 | 13.5 | 13.5 | 9.0 | 9.0 | 13.5 | 13.5 | 31.5 | 36.0 | 45.0 | 49.5 |
| Thornwheel | 2.8 | 3.5 | 4.9 | 6.3 | 2.8 | 4.2 | 5.6 | 7.0 | 3.5 | 4.9 | 6.3 | 8.4 | 7.7 | 9.8 | 13.3 | 16.8 | 8.4 | 11.2 | 14.7 | 18.9 | 25.9 | 33.6 | 44.1 | 57.4 |
| Chakram Launcher | 3.5 | 3.5 | 3.6 | 7.0 | 3.5 | 3.6 | 7.0 | 7.2 | 3.5 | 3.6 | 7.0 | 10.5 | 7.2 | 10.7 | 14.2 | 21.0 | 10.5 | 14.0 | 17.5 | 21.1 | 31.5 | 42.0 | 52.6 | 70.2 |
| Gnome Hut | 48.0 | 64.0 | 80.0 | 112.0 | 48.0 | 80.0 | 96.0 | >120 | 64.0 | 80.0 | 112.0 | >120 | >120 | >120 | >120 | >120 | >120 | >120 | >120 | >120 | >120 | >120 | >120 | >120 |
| Thorn Hedge | 11.0 | 15.0 | 19.0 | 25.0 | 13.0 | 17.0 | 22.0 | 29.0 | 14.0 | 19.0 | 25.0 | 33.0 | 29.0 | 38.0 | 50.0 | 65.0 | 33.0 | 43.0 | 56.0 | 73.0 | 99.0 | >120 | >120 | >120 |

## Weapons, math (seconds attacking back to back)
Math only. A headless run can't aim or swing like a player, so the live weapon numbers come from the range's RANGE panel instead.

| | GliderGoblin | GliderGoblin Helmet | GliderGoblin Shield, Helmet | GliderGoblin Full | Goblin | Goblin Helmet | Goblin Shield, Helmet | Goblin Full | GoblinArcher | GoblinArcher Helmet | GoblinArcher Shield, Helmet | GoblinArcher Full | OrcShaman | OrcShaman Helmet | OrcShaman Shield, Helmet | OrcShaman Full | Orc | Orc Helmet | Orc Shield, Helmet | Orc Full | Ogre | Ogre Helmet | Ogre Shield, Helmet | Ogre Full |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Repeater Crossbow | 0.5 | 0.9 | 1.0 | 1.1 | 0.6 | 0.9 | 1.1 | 1.4 | 0.6 | 1.0 | 1.4 | 1.4 | 1.5 | 2.0 | 2.3 | 2.7 | 1.8 | 2.2 | 2.4 | 2.9 | 5.0 | 5.9 | 6.9 | 8.2 |
| Arbalest | 1 hit | 1 hit | 1 hit | 1 hit | 1 hit | 1 hit | 1 hit | 1 hit | 1 hit | 1 hit | 1 hit | 1 hit | 1 hit | 1 hit | 1 hit | 2.2 | 1 hit | 1 hit | 2.2 | 2.2 | 4.4 | 4.4 | 6.6 | 6.6 |
| Hook Crossbow | 1.3 | 2.6 | 3.9 | 5.2 | 2.6 | 2.6 | 3.9 | 5.2 | 2.6 | 3.9 | 5.2 | 6.5 | 5.2 | 7.8 | 10.4 | 13.0 | 6.5 | 7.8 | 10.4 | 14.3 | 19.5 | 26.0 | 33.8 | 44.2 |
| War Hammer | 0.4 | 0.4 | 0.4 | 1.2 | 0.4 | 0.4 | 1.2 | 1.2 | 0.4 | 0.4 | 1.2 | 1.2 | 1.2 | 1.2 | 1.8 | 2.2 | 1.2 | 1.8 | 1.8 | 2.2 | 4.8 | 5.4 | 6.6 | 7.7 |
| Maul | 1 hit | 1 hit | 1 hit | 1 hit | 1 hit | 1 hit | 1 hit | 1 hit | 1 hit | 1 hit | 1 hit | 1 hit | 1 hit | 1 hit | 1 hit | 1 hit | 1 hit | 1 hit | 1 hit | 1.8 | 1.8 | 3.6 | 3.6 | 5.4 |
| Flail | 0.9 | 0.9 | 0.9 | 0.9 | 0.9 | 0.9 | 0.9 | 2.0 | 0.9 | 0.9 | 2.0 | 2.0 | 2.0 | 2.0 | 3.1 | 4.0 | 2.0 | 3.1 | 3.1 | 4.0 | 8.2 | 9.3 | 11.4 | 13.3 |
| Spear | 0.9 | 0.9 | 1.5 | 1.9 | 0.9 | 0.9 | 1.5 | 1.9 | 0.9 | 1.5 | 1.9 | 2.4 | 1.9 | 2.4 | 3.8 | 4.8 | 2.4 | 2.9 | 3.8 | 5.2 | 7.3 | 9.6 | 12.5 | 16.0 |
| Halberd | 0.9 | 0.9 | 0.9 | 2.0 | 0.9 | 0.9 | 2.0 | 2.0 | 0.9 | 0.9 | 2.0 | 2.0 | 2.0 | 2.0 | 3.1 | 4.0 | 2.0 | 3.1 | 4.0 | 5.0 | 7.1 | 9.3 | 11.3 | 14.4 |
| Short Sword | 0.4 | 1.0 | 1.0 | 1.6 | 0.4 | 1.0 | 1.0 | 1.6 | 1.0 | 1.0 | 1.6 | 2.1 | 1.6 | 2.1 | 2.9 | 4.2 | 2.1 | 2.6 | 3.2 | 4.2 | 5.8 | 8.0 | 10.6 | 13.8 |
| Greatsword | 1 hit | 0.9 | 0.9 | 0.9 | 0.9 | 0.9 | 0.9 | 2.1 | 0.9 | 0.9 | 0.9 | 2.1 | 2.1 | 2.1 | 3.3 | 4.2 | 2.1 | 2.1 | 3.3 | 4.2 | 6.6 | 8.7 | 12.0 | 15.3 |
| Twin Daggers | 0.9 | 0.9 | 1.2 | 1.8 | 0.9 | 1.2 | 1.5 | 2.1 | 0.9 | 1.2 | 1.5 | 2.4 | 1.8 | 2.4 | 3.3 | 4.6 | 2.1 | 2.4 | 3.9 | 5.2 | 5.8 | 7.9 | 11.3 | 15.3 |
| Spark Wand | 0.6 | 0.9 | 1.2 | 1.8 | 0.9 | 1.2 | 1.5 | 1.8 | 0.9 | 1.2 | 1.8 | 2.1 | 2.1 | 2.7 | 3.6 | 4.5 | 2.1 | 3.0 | 3.9 | 5.1 | 6.9 | 9.0 | 12.0 | 15.6 |
| Sunbeam Staff | 0.8 | 1.1 | 1.4 | 1.9 | 1.0 | 1.3 | 1.6 | 2.1 | 1.1 | 1.4 | 1.9 | 2.4 | 2.2 | 2.9 | 3.8 | 5.0 | 2.4 | 3.2 | 4.2 | 5.4 | 7.5 | 9.8 | 12.8 | 16.6 |
| Jinx Book | 0.9 | 1.8 | 2.7 | 3.6 | 1.8 | 1.8 | 2.7 | 4.5 | 1.8 | 2.7 | 3.6 | 5.4 | 3.6 | 5.4 | 7.2 | 9.9 | 4.5 | 6.3 | 8.1 | 11.7 | 12.6 | 18.9 | 26.1 | 35.1 |
| Longbow | 1 hit | 0.8 | 0.8 | 0.8 | 1 hit | 0.8 | 0.8 | 1.7 | 0.8 | 0.8 | 0.8 | 1.7 | 1.7 | 1.7 | 2.5 | 3.4 | 1.7 | 2.5 | 3.4 | 4.2 | 5.9 | 7.6 | 10.2 | 12.7 |
| Shortbow | 0.6 | 1.0 | 1.3 | 1.9 | 1.0 | 1.3 | 1.6 | 1.9 | 1.0 | 1.3 | 1.9 | 2.2 | 2.2 | 2.9 | 3.8 | 4.8 | 2.2 | 3.2 | 4.2 | 5.4 | 7.4 | 9.6 | 12.8 | 16.6 |
| Volley Bow | 1 hit | 1 hit | 1 hit | 1.1 | 1 hit | 1 hit | 1 hit | 1.1 | 1 hit | 1 hit | 1.1 | 1.1 | 1.1 | 1.1 | 2.2 | 2.2 | 1.1 | 1.1 | 2.2 | 3.3 | 4.4 | 5.5 | 7.7 | 9.9 |
| Boomerang | 0.6 | 0.6 | 1.2 | 1.8 | 0.6 | 1.2 | 1.2 | 1.8 | 0.6 | 1.2 | 1.8 | 2.4 | 1.8 | 3.0 | 3.6 | 4.8 | 2.4 | 3.0 | 4.2 | 5.4 | 7.2 | 9.6 | 13.2 | 16.8 |
| Alchemist's Bombs | 1 hit | 0.9 | 0.9 | 1.7 | 0.9 | 0.9 | 0.9 | 1.7 | 0.9 | 0.9 | 1.7 | 1.7 | 1.7 | 2.5 | 3.4 | 4.2 | 1.7 | 2.5 | 3.4 | 5.1 | 6.8 | 8.5 | 11.9 | 15.3 |
| Unarmed | 1.3 | 1.9 | 2.5 | 3.8 | 1.9 | 2.5 | 3.1 | 3.8 | 1.9 | 2.5 | 3.8 | 4.3 | 4.3 | 5.7 | 7.6 | 9.5 | 4.3 | 6.2 | 8.1 | 10.8 | 14.6 | 19.0 | 25.3 | 32.9 |

## Defenses, live / math
How the live run works: one defense per lane (16 studs wide since 0.5.48.2), placed past the lane's pit (floor and wall spots at z 48, ceiling at z 56) so knocks don't score pit kills, and the dummy walks its loop past it (the walk back counts toward the time). Each kind is tested bare, and the Orc with each armor set. A round lasts at most 15 s. Each cell is live / math:
- A plain number is the average time to kill.
- "~" is an estimate (toughness / DPS) when nothing died within the round.
- "-" means the dummy took no damage.

Towers ran in their own batch on lanes 1, 4 and 7, because they shoot over lane walls.

Rerun on 2026-11-15 for 0.9.13.0 (wall trap reach): Snare, Wisp Orb, Thornwheel and Chakram Launcher rows, and the Chakram's math row. 1-cell floor traps now sit on the cell the dummies walk (x 7, not 8). The Wisp Orb's OrcShaman cell was "-" in that run (a one-off: a direct 12 s rerun hit it at about 4.7 HP/s, the ~19 shown). The Chakram still misses Gliders at the lowest wall row: they fly over its line (one row up catches them).

| | GliderGoblin | Goblin | GoblinArcher | OrcShaman | Orc | Ogre | Orc Helmet | Orc Shield, Helmet | Orc Full |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Spring Pad | - / 9.0 | 5.3 / 9.0 | 5.6 / 12.0 | ~12 / 24.0 | ~38 / 27.0 | ~273 / 87.0 | ~32 / 33.0 | ~33 / 39.0 | ~63 / 45.0 |
| Storm Cloud | ~27 / 20.0 | ~25 / 22.5 | ~35 / 27.5 | ~20 / 55.0 | ~25 / 60.0 | ~600 / >120 | ~118 / 80.0 | ~155 / 105.0 | ~200 / >120 |
| Battering Ram | 0.1 / 2.5 | 0.1 / 2.5 | 0.1 / 2.5 | ~10 / 7.5 | 8.5 / 7.5 | - / 27.5 | ~14 / 10.0 | ~11 / 12.5 | ~25 / 15.0 |
| Lightning Spire | 3.0 / 3.0 | 5.3 / 4.5 | 4.5 / 4.5 | 12.0 / 10.5 | ~15 / 12.0 | ~73 / 36.0 | ~18 / 15.0 | ~23 / 21.0 | ~29 / 27.0 |
| Stone Crusher | 1 hit / 1 hit | 1 hit / 1 hit | 4.8 / 4.0 | ~11 / 8.0 | ~13 / 8.0 | ~61 / 28.0 | ~14 / 8.0 | ~15 / 12.0 | ~17 / 12.0 |
| Lava Cauldron | 2.3 / 2.5 | - / 3.0 | 3.7 / 3.0 | 9.0 / 6.0 | - / 7.0 | ~43 / 22.5 | ~22 / 11.5 | ~59 / 20.0 | ~76 / 29.5 |
| Spike Tiles | - / 1.5 | 2.9 / 1.5 | 7.0 / 3.0 | ~22 / 6.0 | - / 6.0 | ~59 / 19.5 | - / 7.5 | ~28 / 10.5 | ~37 / 13.5 |
| Tar Pit | - / 51.0 | ~80 / 57.0 | ~90 / 66.0 | ~180 / >120 | ~200 / >120 | ~429 / >120 | ~260 / >120 | ~340 / >120 | ~440 / >120 |
| Hot Coals | - / 3.0 | 3.1 / 3.0 | 3.7 / 4.0 | ~26 / 8.5 | ~11 / 9.0 | ~46 / 27.5 | ~62 / 18.0 | ~81 / 33.0 | ~105 / 51.0 |
| Snare | - / 5.0 | 7.1 / 5.0 | 7.5 / 5.0 | ~19 / 15.0 | ~22 / 15.0 | ~103 / 55.0 | ~29 / 25.0 | ~25 / 30.0 | ~32 / 40.0 |
| Icicle Tiles | - / 4.0 | - / 4.0 | ~13 / 6.0 | ~35 / 12.0 | ~38 / 14.0 | ~188 / 42.0 | ~52 / 18.0 | - / 24.0 | ~85 / 30.0 |
| Bramble Bed | - / 42.0 | ~50 / 49.0 | ~56 / 56.0 | ~100 / 119.0 | ~111 / >120 | ~273 / >120 | ~162 / >120 | ~189 / >120 | ~275 / >120 |
| Lodestone Rune | - / 28.0 | ~33 / 31.5 | ~45 / 38.5 | ~129 / 77.0 | ~100 / 84.0 | ~375 / >120 | ~130 / 112.0 | ~170 / >120 | ~220 / >120 |
| Jinx Sigil | - / 25.0 | ~29 / 30.0 | ~35 / 30.0 | ~75 / 65.0 | ~56 / 75.0 | ~231 / >120 | ~76 / 100.0 | ~100 / >120 | ~129 / >120 |
| Frost Gargoyle | ~27 / 15.0 | ~25 / 17.5 | ~35 / 20.0 | ~82 / 42.5 | ~100 / 47.5 | ~500 / >120 | ~144 / 62.5 | ~189 / 82.5 | ~220 / 107.5 |
| Dragon Head | 2.8 / 2.5 | 2.9 / 2.5 | 3.5 / 3.0 | ~12 / 7.0 | 10.7 / 7.5 | - / 22.5 | ~41 / 14.5 | ~53 / 22.5 | ~69 / 32.5 |
| Rust Gargoyle | ~27 / 24.0 | ~25 / 27.0 | ~35 / 33.0 | ~112 / 66.0 | ~91 / 72.0 | ~600 / >120 | ~59 / 84.0 | ~77 / 99.0 | ~100 / 117.0 |
| Iron Claw | ~14 / 8.0 | 8.9 / 8.0 | ~13 / 8.0 | - / 20.0 | ~36 / 24.0 | - / 24.0 | ~31 / 32.0 | ~61 / 40.0 | ~79 / 52.0 |
| Arrow Tower | 6.8 / 5.6 | 11.6 / 7.0 | ~13 / 8.4 | ~24 / 16.8 | ~29 / 19.6 | ~115 / 58.8 | ~35 / 25.2 | ~50 / 33.6 | ~65 / 43.4 |
| Ballista | 1 hit / 1 hit | 1 hit / 1 hit | 1 hit / 1 hit | 3.5 / 3.5 | 3.5 / 3.5 | ~35 / 17.5 | 3.7 / 3.5 | 4.7 / 3.5 | 4.2 / 3.5 |
| Sun Prism | 4.6 / 3.5 | 6.4 / 4.5 | 7.9 / 5.0 | ~15 / 10.0 | ~17 / 11.0 | ~26 / 13.5 | ~23 / 14.5 | ~29 / 19.0 | ~38 / 24.5 |
| Boulder Cannon | - / 3.0 | 3.2 / 3.0 | 2.8 / 3.0 | - / 6.0 | ~14 / 9.0 | ~57 / 27.0 | 10.9 / 9.0 | ~17 / 12.0 | ~18 / 15.0 |
| Wisp Orb | 3.5 / 4.8 | 8.3 / 6.4 | ~17 / 6.4 | ~19 / 14.4 | ~23 / 17.6 | ~94 / 52.8 | ~28 / 22.4 | ~40 / 28.8 | ~51 / 38.4 |
| Swinging Log | 0.6 / 1 hit | 1 hit / 1 hit | 0.1 / 4.5 | 8.6 / 9.0 | 7.1 / 9.0 | ~59 / 31.5 | 7.0 / 9.0 | ~12 / 13.5 | ~14 / 13.5 |
| Thornwheel | 6.9 / 2.8 | 8.7 / 2.8 | 11.2 / 3.5 | ~32 / 7.7 | ~19 / 8.4 | ~188 / 25.9 | ~24 / 11.2 | ~42 / 14.7 | ~41 / 18.9 |
| Chakram Launcher | - / 3.5 | 5.9 / 3.5 | 3.5 / 3.5 | ~15 / 7.2 | ~11 / 10.5 | ~79 / 31.5 | ~15 / 14.0 | ~20 / 17.5 | ~25 / 21.1 |
| Gnome Hut | - / 48.0 | 2.7 / 48.0 | 10.7 / 64.0 | ~26 / >120 | 5.2 / >120 | ~21 / >120 | ~13 / >120 | 8.3 / >120 | 10.7 / >120 |
| Thorn Hedge | - / 11.0 | ~44 / 13.0 | ~30 / 14.0 | ~82 / 29.0 | ~77 / 33.0 | ~231 / 99.0 | ~118 / 43.0 | ~131 / 56.0 | ~200 / 73.0 |

## Storm Cloud 2x2 (0.6.26.0)
Now 2x2 on the ceiling (was 1x1): reach 7 (tier 2: 8, was 5 and 6), so its rain zone is 14 studs across (was 10), about twice the area; puddles 6/7/8 studs (was 4/5/6); body 3.2 tall so the bigger puffs stay under the ceiling; cost 175 (was 150) for the area. Damage, cooldown and bolts are unchanged, so its math row stands, and the live rerun in all 7 lanes matched the old row (Glider ~27, Goblin ~25, Orc ~26 in most lanes; Orc Helmet ~118, Shield and Helmet ~155, Full ~200; Ogre ~600). The gain is more enemies Wet at once and longer in its rain, which a one-dummy lane can't show.

## What the gaps show
- **Wall towers cover only in front of their wall** (0.5.69.0): every tower on a wall gets a box `reach` to each side and `reach` straight out, nothing behind it (was a circle, half wasted behind the wall; the Sun Prism had it first). Their live rows are a 0.5.69.0 rerun; they hit as before in the range's lanes, since the dummies walk in front of the wall. Gliders and Shamans showed "-" against the Boulder Cannon this run (~4 / ~13 the run before), within run-to-run spread.
- **Ballista** matches the math against every Orc set (3.5-4.8 s): it pierces armor, so it's the armor answer at 260 coins.
- **Gnome Hut** is the strongest trap against armor and big enemies live (armored Orc ~11 s, Ogre ~21 s; the math can't see gnomes). Brawlers deal 2 x 10 a second and hold enemies in place, which also helps every other trap. 0.5.49.0 raises its price to 250 instead of touching the gnomes (user 2026-11-11); whether it's still a sure win is for the playtest.
- **Knocks kill light enemies early** by slamming them into the lane walls (Battering Ram, Swinging Log, Spring Pad on Goblins and Archers). Against Orcs they now line up with the math, since the spots are past the pits.
- **Zone, slow and contact traps lose most of their uptime** in a lane loop (Storm Cloud, Frost and Rust Gargoyles, Tar Pit, Bramble Bed, Lodestone, Thornwheel, Chakram, Spike and Icicle Tiles): the dummy is in their zone only briefly. On a real map that comes down to placement and to how long enemies stay in reach; pair them with holds (Snare, Bramble, gnomes, Tar).
- **Small, quick enemies slip past narrow zones.** Goblins at speed 18 cross a 1-cell trap or the Chakram's lane before its windup ends ("-" cells for Snare, Icicle Tiles, Chakram on Goblins).
- **Ogres and Shamans shut traps off.** "-" cells on Ogres and Shamans beside wall and floor traps: Ogres attack wall traps and Shamans Hex them.
- Live numbers vary from run to run: one dummy per cell and routes that wander. Use the math table to rank defenses and the live table to spot what the math leaves out.

## Weapon damage per second (one target, crits as expected value)
Sustained over a full chain. Ranged weapons sit at ~40-50, melee higher for the risk, utility weapons lower.

| Weapon | DPS | Range | Note |
| --- | ---: | ---: | --- |
| Maul | 87.5 | 8 | one target, slow windup: the Elite killer |
| Volley Bow | 62.0 | 60 | all 5 arrows on one target (close or large) |
| War Hammer | 61.2 | 8 | 120° arc, Staggers |
| Arbalest | 57.3 | 140 | slow, pierces 2, Heavy |
| Longbow | 49.4 | 180 | |
| Repeater Crossbow | 49.0 | 120 | 0.5.49.0: 10 → 7 per bolt (was 70) |
| Twin Daggers | 37.7 | 5 | 0.5.49.0: 6/6/10 → 9/9/15 (was 25); x1.3 with its own Exposed up |
| Short Sword, Greatsword | 43-45 | 7-9 | |
| Spark Wand, Bombs, Spear | 41-42 | 12-90 | Bombs blast, Spear pierces a line |
| Shortbow, Sunbeam Staff, Halberd, Boomerang | 38-39 | 10-150 | Staff +60% on debuffed targets |
| Flail | 35.2 | 9 | 200° sweeps that throw groups |
| Unarmed | 19.9 | 5 | |
| Jinx Book, Hook Crossbow | 15-16 | 55-70 | utility: Exposes / pulls |

## Waves against income (0.5.49.0)
Each wave's total toughness (HP x WAVE_HP, armor, elites x2, solo) divided by the coins a player has earned before it (start, kills, wave clears). Defenses persist, so a flat ratio means late waves are no harder than early ones relative to what's built; threads and perks come on top. Before 0.5.49.0 the 30-wave maps fell from ~1.3 (waves 5-9) to ~0.95 (waves 21-29). `Config.WAVE_HP` is now steeper from wave 11 (wave 20 x2.2, was x2.0; wave 30 x3.0, was x2.5), which keeps waves 21-29 at ~1.15. Boss waves (every 10th) send a light escort (~0.4) on top of the boss, which skips WAVE_HP.

## Stage curve (0.6.16.0, kill pay retuned 0.6.19.0)
A solo run's toughness (HP with WAVE_HP, the stage's `hp` and `count`, armor HP, Elites, the stage's Dares as expected values, times their speed; bosses) over the coins earned in it, as a multiple of the map's stage 1. Defenses persist, so this is how much more damage per coin a stage asks for. Auras, armor's status immunity and Hasty's extra danger are left out. Rerun: paste `tests/StageCurve.luau` into MCP `execute_luau` during a playtest.

| Stage | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Before (all maps) | 1.00 | 1.17 | 1.40 | 1.71 | 2.18 | 2.26 | 3.01 | 3.25 | 4.83 | 5.16 |
| Millbrook Farm | 1.00 | 1.17 | 1.38 | 1.70 | 1.81 | 2.13 | 2.45 | 2.71 | 3.30 | 3.49 |
| Castle Keep | 1.00 | 1.18 | 1.41 | 1.74 | 1.84 | 2.17 | 2.45 | 2.77 | 3.31 | 3.57 |
| Cathedral Gardens | 1.00 | 1.18 | 1.40 | 1.73 | 1.82 | 2.17 | 2.46 | 2.78 | 3.34 | 3.59 |
| Night Market | 1.00 | 1.17 | 1.40 | 1.71 | 1.81 | 2.15 | 2.44 | 2.75 | 3.30 | 3.54 |

0.6.19.0 (M6 code review): the model had left out the extra kill pay of the stage Dares' armor and Elites, so the real curve was flatter from stage 4 (stage 10 at 3.1x, no harder per coin than stage 9, its kill coins 100% of stage 1's instead of about 85%). The model counts it now and `killPay` fell on stages 4 and 6-10 (0.8, 0.8, 0.7, 0.65, 0.6, 0.6, 0.5) to give the rows above; stage 10's run pays 84% of stage 1's kill coins.

The target: stages 1-6 rise about x1.17 a stage on skill alone (stage 5 sits low since Glowing's auras aren't counted); 7-10 about x1.13 a stage, so stage 10 is about 1.6x stage 6, what level 10 forms (+20%) and well-picked threads (about +30% over random ones) add. Before, stage 10 was 2.3x stage 6, more than levels and threads give, and the Dares made lumps (x1.03 into stage 6, x1.48 into stage 9 from Thick Hide with Hasty).

### 0.9.44.0 Balance pass
0.9.29.0 spread the kinds over the stages (one more per stage on easy maps, 2 and 4 stages ahead on normal and hard), so the curve drifted to 3.6-4.5x at stage 10 with steps up to x1.32. Stage `hp` is now x0.8 to x1.22 and each map group trims it per stage (`Config.MAP_GROUP_RUNS` `hp`, `MatchRules.stageHp`). Same target: x1.17 a stage to 6, then x1.12-1.13 (stage 10 = 1.6x stage 6 = 3.5x stage 1). Abs is stage 1's own toughness per coin.

| Map (stage 1 abs) | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Before, Millbrook | 1.00 | 1.29 | 1.49 | 1.92 | 2.14 | 2.62 | 3.23 | 3.54 | 4.04 | 4.49 |
| Millbrook Farm (2.21) | 1.00 | 1.19 | 1.40 | 1.60 | 1.88 | 2.20 | 2.48 | 2.78 | 3.05 | 3.53 |
| Tinker's Keep (2.46) | 1.00 | 1.15 | 1.35 | 1.58 | 1.85 | 2.17 | 2.43 | 2.75 | 3.18 | 3.49 |
| Castle Keep (3.00) | 1.00 | 1.19 | 1.39 | 1.60 | 1.92 | 2.28 | 2.49 | 2.87 | 3.33 | 3.62 |
| Cathedral Gardens (3.97) | 1.00 | 1.17 | 1.37 | 1.61 | 1.86 | 2.17 | 2.47 | 2.76 | 3.11 | 3.54 |
| Night Market (3.03) | 1.00 | 1.16 | 1.36 | 1.58 | 1.80 | 2.13 | 2.43 | 2.65 | 2.91 | 3.37 |

Steps run x1.09-1.20; what's left is each map's own content (the two maps of a group bring their leans in differently). Threads: `Config.THREAD_STEPS` 60/80/100% (were 50/75/100%, 0.9.34.0): a run of 11-21 picks over 21 slots fills few slots twice, so most stepped Commons sit at step I; at 50% the number Commons lost half their pull in such runs.

## Value per coin (0.9.54.0, M9 balance pass part 1)
`tests/DefenseValue.luau` (MCP, Server, in a playtest): kill-rate DPS (toughness / (time to kill + one cooldown)) against a mix of Goblin, Orc, Orc Full and Ogre, at tier 0 and tier III, per 100 coins. A model on top (scratch, not kept) weighed each by its zone: a lone Orc walking past (time in reach) and a packed wave (enemies in its zone, or its volley, chain or bounces).

| Defense | Cost | T0 DPS | T0 /100c | Full | T3 DPS | T3 /100c |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Spike Tiles | 105 | 17.7 | 16.9 | 495 | 42.7 | 8.6 |
| Hot Coals | 140 | 17.9 | 12.8 | 615 | 27.9 | 4.5 |
| Thornwheel | 130 | 11.2 | 8.6 | 570 | 26.0 | 4.6 |
| Battering Ram | 125 | 10.1 | 8.1 | 565 | 27.1 | 4.8 |
| Dragon Head | 140 | 10.9 | 7.8 | 615 | 17.3 | 2.8 |
| Icicle Tiles | 135 | 10.0 | 7.4 | 625 | 23.0 | 3.7 |
| Lava Cauldron | 175 | 12.5 | 7.2 | 695 | 16.7 | 2.4 |
| Ballista | 260 | 17.9 | 6.9 | 940 | 38.3 | 4.1 |
| Stone Crusher | 175 | 10.4 | 5.9 | 695 | 18.6 | 2.7 |
| Chakram Launcher (now 140) | 140 | 7.6 | 5.4 | 620 | 16.7 | 2.7 |
| Sun Prism | 240 | 11.7 | 4.9 | 885 | 26.5 | 3.0 |
| Swinging Log | 190 | 9.2 | 4.9 | 740 | 14.9 | 2.0 |
| Snare | 120 | 4.7 | 3.9 | 510 | 11.5 | 2.3 |
| Boulder Cannon | 240 | 9.3 | 3.9 | 885 | 20.5 | 2.3 |
| Arrow Tower | 130 | 4.9 | 3.7 | 545 | 10.4 | 1.9 |
| Lightning Spire | 200 | 7.4 | 3.7 | 775 | 16.7 | 2.2 |
| Thorn Hedge | 80 | 2.9 | 3.7 | 460 | 6.8 | 1.5 |
| Spring Pad | 100 | 3.6 | 3.7 | 500 | 12.7 | 2.5 |
| Iron Claw | 170 | 5.4 | 3.2 | 720 | 12.6 | 1.8 |
| Wisp Orb | 170 | 5.3 | 3.1 | 655 | 10.9 | 1.7 |

Status and hold traps (Storm Cloud, Tar Pit, Bramble Bed, Lodestone Rune, Jinx Sigil, Frost and Rust Gargoyles) sit at 0.4-1.3 by design. Towers rank low on one target but cover 30-60 studs of lane; the Arrow Tower's volley, the Spire's chain and the ricochets' bounces multiply theirs in a packed wave.

- **Gnome Hut**: the outlier. Its Brawlers chase anything in its 18-22 stud reach and hold it, so the lane walk never runs out: about 4x the next trap per coin against a lone walker, and 16 gnomes a player let 8 Huts stack. Decided 2026-11-17: `Config.SUMMON.playerCap` 8 (was 16; six Brawler Huts live: 8 gnomes at most), gnome hits 8 / 10 / 14 (were 10 / 13 / 17), cost kept at 250. Live (one dummy at a time, noisy for gnomes): before, Orc 5.2 s, Orc Shield and Helmet 10.5, Ogre ~40; after, Goblin 2.3, Archer 7.0, Orc Helmet 6.2-19, Ogre ~26, near Spike Tiles (Orc ~11, Ogre ~28) and behind the Ballista (Orc 3.5).
- **Chakram Launcher**: the weakest damage trap per coin after 0.9.44.2's x1.5 (3.6 at 210): back to 140, upgrades 100 / 150 / 230.
- **Upgrades**: tier III costs about 4.3x the base for about 2.3x the damage, half a new trap's value per coin. Kept (user 2026-11-17): upgrades stay the coin sink once good spots run out.
- **Weapons** (kill-rate against the same mix, a one-hit kill waiting one attack interval): 33-56, Maul 55.6 and Longbow 43.4 on top, Flail 33.5; Jinx Book and Hook Crossbow utility. No change.

## Enemies and bosses (0.9.55.0, M9 balance pass part 2)
Boss HP against the run, solo (scratch model in MCP, not kept): HP, the wave before the boss wave (ordinary enemies, armor, Elites), and the coins earned by the boss wave.

| Map, stage | Boss | Boss HP | Wave before | Coins | Boss / wave before | Boss / coins per lane |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| Tinker's Keep (Easy, 1 lane) 1 | Siege Troll | 2,000 | 2,913 | 7,926 | 0.69 | 0.25 |
| Tinker's Keep 10 | Siege Engine | 2,860 | 12,902 | 8,497 | 0.22 | 0.34 |
| Castle Keep (Normal, 3 lanes) 1 | Siege Troll | 2,000 | 6,919 | 18,064 | 0.29 | 0.33 |
| Castle Keep 10 | Siege Engine | 3,068 | 28,696 | 19,302 | 0.11 | 0.48 |
| Cathedral Gardens (Hard, 4 lanes) 1 | Siege Troll | 2,000 | 14,673 | 33,549 | 0.14 | 0.24 |
| Cathedral Gardens 10 | Siege Engine | 3,613 | 49,938 | 25,059 | 0.07 | 0.58 |

Before 0.9.55.0: per lane the share was even, but a long run ended on a boss wave easier than the wave before it, with twice the thread picks coins don't count; and a party boss had HP x2 at 6 players while a wave's HP times numbers is x3.5 and the team earns about x5.6 the coins. Decided 2026-11-17:
- Bosses and Minis take the run's last wave's `WAVE_HP` over wave 12's (`WaveRules.bossHpScale`, `Config.BOSS_HP_WAVE`): Easy x1, Normal x1.21, Hard x1.44 (Cathedral Gardens stage 10 Siege Troll 5,000 HP).
- `Config.TEAM_SCALE.bossHp` 0.5 a player past the first (x3.5 at 6 players; was the ordinary 0.2, x2), and Summon calls 4 x `WaveRules.countScale` goblins (7 at 6 players).
- Stage curve after: Easy maps unchanged; Castle Keep 3.04 at stage 1 (was 3.00), Cathedral Gardens 4.01 (3.97), Night Market 3.06 (3.03); every step within 0.02 of the 0.9.44.0 table, so no group trims changed.
- Kept: enemy kinds. Kill pay per HP: Goblin 0.30, Orc 0.22, Ogre 0.30, Archer 0.36, Shaman 0.33, Glider 0.46; per HP x speed (time in reach) the Orc pays more than the Goblin. Core damage (Core 20): Goblin, Archer, Glider 1, Orc, Shaman 2, Ogre 5, Warchief 6, Troll and Boar 10, Siege Engine 12; Elites x2, Minis x0.5.
- Kept: hits on players are the same on every stage and party size (player HP 100, regen 4%/s after 5 s): Goblin 5 a second (down in 20 s), Orc 10 every 1.5 s (15 s), Ogre 30 every 2.5 s (4 hits), arrows 10, boss attacks 25-35 (Mortar 3 x 25). Stages press with more and tougher enemies, not harder hits.

## Run flow (0.9.56.0, M9 balance pass part 3)
Scratch MCP model (not kept) for lanes and slots; `tests/StageCurve.luau` now ends with a Party table. Trap slots: free build cells within 9 studs of the walk route (floor), 12 (walls) or 14 (ceilings), over 4.

| Map | Lane(s), studs | Slots near lane | Solo coins a slot (run) | Stage 1 abs | Stage 10 |
| --- | --- | ---: | ---: | ---: | ---: |
| Tinker's Keep | 148 | ~60 | 139-171 | 2.15 (was 2.46) | 3.52 |
| Millbrook Farm | 314 | ~128 | 61-72 | 2.21 | 3.53 |
| Castle Keep | 134 / 132 / 84 | ~107 | 173-202 | 3.04 | 3.60 |
| Cathedral Gardens | 413 / 414 / 263 / 263 | ~262 | 96-136 | 4.01 | 3.53 |
| Night Market | 155 / 131 / 203 | ~121 | 131-162 | 3.06 | 3.35 |

Party toughness per coin as a multiple of solo (every map and stage within a few points):

| Players | 2 | 3 | 4 | 6 |
| --- | ---: | ---: | ---: | ---: |
| Before (hp 0.2, bossHp 0.5) | 0.89-0.98 | 0.75-0.80 | 0.69-0.71 | 0.64-0.65 |
| After (hp 0.3, bossHp 0.7) | 0.97-1.10 | 0.87-0.94 | 0.81-0.87 | 0.80-0.82 |

Decided 2026-11-17: `TEAM_SCALE` hp 0.3 and bossHp 0.7 (a party's start and clear coins are per player and kills pay each at least half, so coins had grown x5.5 at 6 players against toughness x3.5); a map's own `hp` (SURVIVAL_MAPS), Tinker's Keep 0.88, so the free starting map's stage 1 sits just under Millbrook's. Kept: the group ladder (Normal stage 1 about Easy stage 4, Hard about Easy stage 6), START_COINS, the coin flow (solo never outruns its slots: a slot takes about 650 to fully upgrade; a full party on a short-lane map gets there only in its last waves). Checkpoint and sub-core hold coins add 2-9% a run, not in the model.

## Mending on big enemies (0.6.25.0)
Mending heals 6% of max HP a second to every enemy near its carrier (same-kind auras don't stack). Bosses and Minis heal at (1 - ccResist) of that, and no enemy heals more than `Config.AURA_HEAL_CAP` (25) HP a second times the HP scale it spawned with (stage, wave, team; not Elite or Mini sizes). Stage 10, wave 20, HP/s healed now (before):

| Enemy | Solo | 6 players |
| --- | ---: | ---: |
| Siege Troll | 35 (210) | 70 (420) |
| Young Siege Troll (Mini) | 21 (84) | 42 (168) |
| War Boar | 34 (134) | 67 (269) |
| Goblin Warchief | 35 (76) | 70 (151) |
| Siege Engine | 35 (218) | 70 (437) |
| Elite Ogre | 77 (166) | 154 (333) |
| Ogre | 55 (55) | 111 (111) |
| Goblin | 7 (7) | 15 (15) |

Against the tables: one tier 0 Arrow Tower on an Ogre (300 HP in 58.8 s) is about 5 DPS and a Ballista about 17, so a lone early defense still can't beat a mended Troll; a stage 10 kill zone with a weapon (40-90 DPS) plus several upgraded defenses outdamages 35 HP/s many times over. Before, a mended Troll's 210 HP/s outpaced any single weapon. Live (Studio, HP scale 1): a Full Siege Troll among Mending Goblins healed 25.0 HP/s, the cap.

# Content evaluation (M9, 2026-11-15)

Every trap, weapon, enemy, boss, thread, Dare, map and cosmetic, checked against the numbers ([ttk-tables.md](ttk-tables.md), Config) and the playtest notes in `roadmap_completed/`. Each finding has an id so you can pick by id. Every pick becomes an M9 task. **Rec** marks the ones I'd do before launch.

Size: S = under one chat, M = one chat, L = more than one chat.

## Traps

| Id | Finding | Proposal | Size |
|:-|:-|:-|:-|
| T1 **Rec** | **Hot Coals and Lava Cauldron are the same trap.** Both are Fire, both leave a 4-stud Lava patch on a 3 s cooldown, and their Rares (Embers, Magma Spill) both say "+4 studs, far wider Lava". | Make the **Cauldron** the burst: a big splash hit and a short-lived pool. Make **Hot Coals** the slow burn: damage that grows the longer an enemy stands on it (Burning stacks per tick). Give one of them a new Rare in place of the duplicate. | M |
| T2 **Rec** | **Wall contact traps hit far below their math** in the live tables. Thornwheel: Glider about 58 s live against 2.8 s by math, Goblin 16 against 2.8. Chakram: no damage at all to Goblins, Gliders and Archers. Quick enemies are past them before they fire. | Chakram: a shorter windup, and it fires as soon as an enemy enters its line. Thornwheel: a wider contact box, about a cell deep into the lane. Then rerun the live table. | S |
| T3 | **Wisp Orb is far off its math live**: Glider 35 s against 4.8 s, Orc 40 against 17.6. Bouncing across the gap misses whatever walks the middle. | Bias its first shot at the nearest enemy, as the Boulder Cannon learned to lead its target in 0.5.49.0. | S |
| T4 **Rec** | **The slow and status traps barely deal damage** (Tar Pit, Bramble Bed, Lodestone Rune, Jinx Sigil, Frost and Rust Gargoyles take 30 to over 120 s on a Goblin). That's fine for support traps, but a new player can't tell they're doing their job and may call them broken. | Give each a visible payoff tied to its role. **Tar + Fire** becomes a new reaction, *Tar Blaze*: a tarred enemy hit by Fire burns hard and the tar goes. Lodestone gets a bonus when enemies it pulls bump into each other. The Codex and form cards tag them **Support**. | M |
| T5 | **Snare and Bramble Bed both Root.** Snare also misses Goblins (no damage to them live) because it fires too late. | Snare triggers the instant an enemy steps on it and holds the first enemy longest. That keeps it as the single-target, Elite-holding Root, and Bramble stays the area one. | S |
| T6 | **The four support auras have never been checked** (Healing Flower, War Banner, Bounty Board, Mana Crystal). Healing Flower is the doubtful one: only Archers, Curser Shamans and bosses hurt players. | Check them in the Balance pass, already planned. If Healing Flower still has nothing to heal, let it also heal defenses a little. | S |
| T7 | **The Gnome Hut has 9 Rares and is still the strongest trap against armor and big enemies live**, even after its price went to 250. Whether it's a sure win is open. | Leave it to the Balance pass at stages 7 to 10. No rework. | – |

The other 25 forms each have a clear niche, and their numbers sit within reach of one another.

## Weapons

| Id | Finding | Proposal | Size |
|:-|:-|:-|:-|
| W1 **Rec** | **Three melee weapons share the same niche.** Greatsword "knocks into hazards", Halberd "sweeps groups into hazards", Flail "knocks groups into hazards", all on wide sweeps at 35 to 45 DPS. | **Flail** keeps the throw, since it's the starter. **Greatsword** builds momentum: each hit in a row without a miss adds damage, up to +50%, then resets. **Halberd** gets its reach: its third hit hooks enemies toward the player instead of away, setting up floor traps at your feet. | M |
| W2 | **Jinx Book and Hook Crossbow deal 15 to 16 DPS**, as utility weapons. In solo play your own damage matters, so they feel weak, and they shine only in parties. | Jinx Book: runes that land on an already Exposed enemy deal double. Hook Crossbow: a pulled enemy that hits a wall or another enemy takes a slam, like the Ram's knocks. Both reach about 25 to 30 DPS when used well. | S |
| W3 | **Shortbow has no identity of its own.** "Fast status application" works only with threads. Spark Wand and Repeater cover the same fast-and-light role. | Shortbow becomes the kiting bow: full speed while shooting, and its arrows briefly Slow light enemies. | S |

Unarmed's low DPS (20) is intended, as the "for fun" weapon. Weapon prices are flat (200 and 250), which is an M8 economy decision, not a content one.

## Enemies and bosses

| Id | Finding | Proposal | Size |
|:-|:-|:-|:-|
| E1 **Rec** | **Every run teaches the same order.** Waves 1 to 10 bring in Goblin, Orc, Ogre, helmets, Archers, shields, auras, Shamans, Gliders, then Elites, on every map and stage. Across 4 maps × 10 stages, runs will feel alike long before the 100-hour mark. | **Map flavour** in `WAVE_BUILD`. Each map leans on two kinds and shifts the order of the new-type cards. Millbrook: Goblins and Gliders. Castle Keep: armor and Ogres. Night Market: Archers and Shamans. Cathedral: auras and Elites. Then stages 6 to 10 shuffle the order from the week's seed. No new enemies needed. | M |
| E2 | **The Orc Shaman uses the Orc's exact colour.** Only its robe tells them apart, which is hard to read in a crowd. | A greener or paler skin and a staff glow in its school's colour. | S |
| E3 | **Bosses are mostly the Siege Troll on easy maps**: Millbrook stages 1 to 4 are all Troll. Nobody has checked live how any boss's telegraphs and poses feel. | No rework. Add the boss telegraphs to the M9 playtest checklist. | – |

No new enemy kinds before launch. Wyverns and bats are already After launch, and E1 gets variety from what exists.

## Threads

| Id | Finding | Proposal | Size |
|:-|:-|:-|:-|
| R1 **Rec** | **Some Rares are the same effect on another form**: Inferno and Searing, Deep Freeze and Frostbite, the Bruised Rare on 6 forms, "fires twice" on 5, three identical kill blasts (Soul Crusher, Reaper, Cluster Bomb), three echoes. A form's Rares should feel like that form. | Replace about 10 of the repeats with form-specific behaviour (a Ballista bolt that pins an enemy to the wall, a Swinging Log that swings back, Icicle Tiles that leave an Ice Patch). Fold the change into T1, W1 and W3 where they touch the same forms. | M–L |
| R2 **Rec** | **Two name clashes**: `Scattershot` (Boulder Cannon) and `ScatterShot` (Gnome Hut), and *Rebound* as both a Common thread and an Elite trait. | Rename the Cannon's to *Spray Shot* and the Elite trait to *Bouncer*. | S |
| R3 | **9 of the 41 Commons are "+X% against a status"** (Shatterpoint, Scorcher, Rust Buster…). A hand of three can be all of them, for statuses your build never applies. | Deal a "vs status" Common only when the team has a source of that status placed or held. If one already fits, I'll check `PerkRules` and keep it. | S |

## Dares

| Id | Finding | Proposal | Size |
|:-|:-|:-|:-|
| D1 **Rec** | **Horde has no `score` field**, so taking it adds nothing to the Weekly Challenge score. It's a bug. | Add a score of about 12. | S |
| D2 **Rec** | **3 of the 9 Dares overlap.** Mob is a weaker Horde, and Juggernaut is roughly Thick Hide + Hasty. Every Dare is "more" or "tougher", with nothing that changes what you fight. | Replace Mob and Juggernaut with Dares that bring kinds forward: **Sky Raid** (more Gliders), **Hexed** (more Shamans), or **Volley** (more Archers), picking 2. They reuse what exists and test your anti-air and caster answers. | S |

## Maps

| Id | Finding | Proposal | Size |
|:-|:-|:-|:-|
| M1 | **Millbrook Farm rework** is already an M9 task. | Bring in E1's flavour notes when we list its weak spots. | – |
| M2 **Rec** | **Tinker's Keep is in the Normal group** in Config (3-lane runs) but has 1 spawn. `MAP_PRICE.Easy` (5,000) goes unused. | Fold into the existing Tinker's Keep task: move it to Easy, and 5,000 Cogs is the natural price. | – |
| M3 | **Each map plays only through its layout.** Nothing on any map is a toy players can use, and a "Tumble" game could have one. | A **map lever** per map, rare and warned ahead (per the annoyances rule). A player pulls it in combat and it does a map-themed knock on a cooldown: Millbrook's hay cart rolls down the Hill ramp, Castle Keep's portcullis slams down, Night Market's lanterns drop. After launch unless you want it now. | L |

## Cosmetics: is launch enough?

What exists: 10 themes (45 Robux products and the Hush pass), 715 generated skins (mastery, Champion, themes), 13 hand-made items, 9 emotes, about 45 titles. That's plenty of things to own. What's thin:

| Id | Finding | Proposal | Size |
|:-|:-|:-|:-|
| C1 **Rec** | **No cosmetic is sold for Cogs**, though M8's intro named "some Cog cosmetics" as a lasting Cog sink, and Cogs still pile up. | A Cog cosmetic shelf in the Shop kiosk: the existing theme **Confetti** and **Core** skins for Cogs (about 3,000 to 8,000), with Weapon and Trap skins staying Robux. No new art. | S |
| C2 | **Champion and mastery skins exist for forms that may never earn them**: Barricade, Stone Wall, Canopy, the 4 auras and Decoy Dummy (1,000 kills, or form XP). | Check how those forms earn kills and XP. Give the ones that can't earn either no Champion skin, or count assists (enemies killed in their reach). | S |
| C3 | **Storm and Shock are two near-identical themes** (both electric). | Retint one: Storm as rain blue and grey, Shock stays yellow. | S |
| C4 | **Only 13 hand-made items**, and the 6 reward-track cosmetics are placeholders from 0.4. | No new lines before launch. Polish the 6 track items and the Clockwork set's looks in M10's polish pass. | – |

## Recommended set

T1, T2, T4, W1, E1, R1, R2, D1, D2, C1, plus the small fixes T3, T5, W2, E2, R3, C2 and C3 bundled as one "content fixes" task. In all, about 7 to 8 tasks before the Balance pass.

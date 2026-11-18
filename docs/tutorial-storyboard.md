# Tutorial storyboard (M7, approved 2026-11-13)

> 0.7.8.0 (playtest 2026-11-13): no level picks. Each pick tile below hands out the starting kit's trap instead (Spring Pad, Storm Cloud, Lightning Spire, Stone Crusher, Rust Gargoyle; the Arrow Tower from the start), opening its slot. The hook lends the player's own Flail with strong threads, after a 2 s calm. Beat tasks rewrite the rest.

The rebuilt tutorial on the new Tinker's Keep island, beat by beat. Goals: [ROADMAP M7](../ROADMAP.md). The M7 tasks build from this; numbers are targets until the 🎮 playtests.

**Whole run: about 7 minutes**, 7 short waves. Enemies walk x1.5, low HP. The player starts Unarmed with the Arrow Tower in slot 1, as today.

**Rules for every beat**
- One forced action at a time; every other input is locked (the HUD greys it out). Movement and camera stay free except in the hook.
- Cue order on a miss: after 6 s idle the cue grows (glyph bounces, arrow pulses, the camera nudges toward it). The tutorial then waits for the player (0.7.9.4, user 2026-11-13: it never does an action for them; only Skip ends it early); safety nets only for what the player can't fix (a stuck troll or enemy).
- The Core never drops below 30% outside the hook. A fight's lesson must happen before its wave ends (0.7.11.2, user 2026-11-14: the player must do the task to progress): wave 1 the punches land, wave 2 a goblin knocked into the pit by the Flail, wave 3 the Spring Pad's fling, wave 4 a reaction. Until then the wave can't clear, goblins wait for the player at the step's spot, and while none is out two more come down the lane. Build steps already wait: a wave starts only on Ready, live only in Ready steps.
- Slow motion (enemies, effects, sound) only on the marked moments, about 1.5 s each.
- An icon card is a card of icons from the Codex's icon language (e.g. `[Wet] + [Shock] = [Electrocuted]`), held 2-3 s, no words.
- A beat already done (replay) passes at once.

## Beats

### 1. The hook (0:00-0:45)
- **Setup:** the island fully built: a top-tier kill box (Storm Cloud, Lightning Spire, Spring Pads at the Ledge, Stone Crusher, Ballista, all tier 3+) and the Barricade line across the Short-cut. The player stands at the kill box's exit holding a top-tier **Maul** with flashy threads (Heavy overheads that Stagger; a blast thread so each slam scatters a group). A horde of ~40 goblins and orcs pours through.
- **Forced action:** attack. It's the only live input: any click, tap or the attack button swings, aim assisted toward the nearest group. Movement locked, camera free.
- **Cue:** the attack glyph (mouse button / a hand on the attack button) pulses from the first second.
- **Trick:** enemies are routed straight at the player, so the first press already sends a group flying.
- **Then:** the ground shakes, a **Siege Troll** walks in by the Short-cut, smashing the Barricade line (a real mechanic). The Core's HP bar appears; three club slams drain it. **Slow motion** on the last slam, the Core shatters, the screen goes grey (the loss). A rewind icon, everything plays backwards for 2 s: traps unbuild, the horde un-poofs, the Maul vanishes. The player stands in the Core yard, Unarmed, on an empty island.
- **Miss:** none possible; the kill box kills the horde anyway.
- Teaches: what a kill box can become, the Core, how to lose.
- **Built (0.7.6.0, TutorialHook):** about 30 s. The player stands in the lane at the Hall's exit (a stopping lure there, so enemies pile onto them); a pack is already there as the fight starts and packs enter the Hall's east end every 1.6 s while the wave walks from the Dock, all at 3x HP so the box softens and the Maul finishes. Threads: Soul Crusher, Crater, Quickened. The troll leaves at the start, smashes one Barricade, is held 14 studs from the Core and slams it 3 times. The rewind is a stand-in for true reverse playback: grey screen, Core shards fly back, traps shrink away newest first, ⏪ glyph.

### 2. Basics (0:45-1:45), wave 1
- **Setup:** the Core glows with its HP bar full. One glowing tile at the Core yard's mouth, where both routes meet (a few steps away, so the player walks).
- **Forced actions, in order:** walk to the tile (WASD / thumbstick glyph) → place the Arrow Tower on it (slot 1 glyph `1` / a hand on the slot, then the tile) → Ready (Ready pulses, the only live button).
- **Wave 1:** 6 goblins down the Short-cut. The tower shoots; 2 goblins peel off toward the player (enemies attack nearby players), so the punch glyph shows and the player punches.
- **Coins:** each poof drops coins that fly into the coin counter, which pulses with `+`.
- **Miss:** cue escalation; goblins that reach the Core hit it (it can't drop under 30%).
- Unarmed stays as it is (jab, cross, sweep kick; user 2026-11-13: kicks only isn't needed).
- **Built (0.7.7.0):** Walk (the Core pulses gold, the tile glows with the arrow on it, WASD glyph; passes within 8 studs), Tower, Ready, wave 1. Wave 1 walks at x0.8 (not the tutorial's x1.5, where goblins ran the lane in 7 s past the tower); the arrow points into the lane between the tower and the Core (the Brawl spot), and goblins stop at the player once in their reach, 2 at a time (the rest walk on). Coins fly from each pop into the purse, which pulses. No perk pick until wave 4.

### 2b. Shop lesson (after wave 1; user 2026-11-14)
- **Built (0.7.10.2):** staged, the save untouched: from the walk after the rewind the Flail and Spring Pad show locked and the player fights Unarmed; the tutorial hands out 750 Cogs, exactly their first-unlock prices (500 and 250). BuyFlail and BuySpring: chevrons and the arrow to the stall, E, then the glyph taps through the menu (the cue's `path`, deepest element showing): the Loadout tab, the Weapons (Traps) subtab, the form (locked forms of the lesson listed first), the confirm's Unlock. The Flail goes into hand, the Spring Pad into slot 2; with the shop still open the next step's glyph taps its X.

### 3. Funnel and knock (1:45-3:15), waves 2-3
- **Setup (build):** a ghost Barricade line across the Short-cut. The Barricade key glyph (`G` / the Barricade button).
- **Forced action:** drag Barricades along the ghost line. The route preview swings the lane the long way: along the Ledge, through the checkpoint gate, through the roofed Hall, into the Core yard.
- **Checkpoint:** an arrow leads the player to a glowing ring on the Ledge; the gate is in the way, so they hop it (jump glyph). Wave 2's goblins later stop and bash the gate (a 1 s camera nudge to it).
- **Wave 2 and the trick:** the ring has the cliff wall at the player's back, so 8 goblins come at the player from the drop side; punches knock them away from the player, off the edge. The first fall gets **slow motion** and a pit icon card (`[goblin] → [pit] = [coins]`).
- **Level 2:** as wave 2 ends, a level-up burst, slot 2 opens, the pair's two cards pop up (Spring Pad / Battering Ram), each looping a tiny clip of its knock. Pick one: it fills slot 2. A ghost tile by the drop, facing preset toward it (floor for the Spring Pad, the cliff wall for the Ram).
- **Wave 3:** 8 goblins and 2 orcs; the new trap flings them off.
- **Miss:** no goblin punched off: passes (wave 3 teaches it by trap).
- **Built (0.7.10.0):** Line (4 ghost Barricades with glowing cells across the Short-cut's foot; only lines wholly on them place, each cell drops out once built on), then a walk with ground chevrons and a gold ring: into the Hall (HallDoor), to its west end (HallWest), over the Ledge gate (Jump glyph) to the Ring on the Ledge's middle line. Wave 2: 8 goblins at x0.8 pace and 2.5x HP (so a Flail hit knocks before it kills) stop at the player, 3 at a time; the Flail's knocks within 14 studs of the ring are bent over the drop (40 studs/s at least). The first fall (wave 2 or 3) gets slow motion and the card `[knock] → [pit] = [coin]`. The Spring Pad, handed out, goes on its 2x2 tile facing the drop (the client presets the turn, the server refuses others); wave 3 (8 goblins, 2 orcs) is flung off by it. No gate-bash camera nudge yet. 0.7.11.1 (playtest 2026-11-14: the pad could go unused): Ready3 and wave 3 hold the player on the ring, past the pad; wave 3 (6 goblins 1.8 s apart, 2 orcs) walks lanes over the pad; as the first comes within 24 studs the camera cuts (dip to black) to a fixed shot from over the drop, downstream of the pad, its fling in slow motion, and cuts back 2 s after.

### 4. Kill box (3:15-4:30), wave 4
- **Setup (build):** levels 3 and 4 back to back. Level 3 pair (Storm Cloud / Frost Gargoyle): a ghost tile on the Hall's ceiling over the lane. Level 4 pair (Lightning Spire / Dragon Head): a ghost tile on the Hall's wall under it. Every level 3 pick reacts with every level 4 pick.
- **Wave 4:** 12 goblins and orcs walk into the Hall. The first reaction gets **slow motion** and its icon card (`[Wet] + [Shock] = [Electrocuted]`, or Steam Burst, Frost Crack, Thaw Burst).
- **Perk card:** the first perk phase of the run (none before). Three cards, one glowing (a thread for the level 4 trap); any pick passes. Dares hidden: cards can't flip in the tutorial.
- **Upgrade:** coins topped up to exactly one upgrade; the level 4 trap glows; open it, the Upgrade button pulses. (Watch for overspending with hold-to-upgrade.)
- **Built (0.7.11.0, `Config.TUTORIAL_MATCH.killBox`):** no level picks: the Storm Cloud is handed out (slot 3) onto its 2x2 ceiling tile over the lane (Cloud), then the Lightning Spire (slot 4) onto its wall tile under it (Spire). The mount lesson (0.9.18.0, user 2026-11-15): a Canopy onto its 2x2 tile over the lane just outside the Hall's exit, under open sky (Canopy); the G glyph and a swap icon stay up while G steps the Barricade's tile through the Barricade and the Stone Wall (each red, "Not this one"), and turn into the place input once the Canopy is picked. A walk to the Hall's exit (Stand), held there through Ready and wave 4 (8 goblins, 4 orcs). The first reaction gets slow motion and its card built from the combo (`[Wet] + [Shocked] = [Electrocuted]`; EnemyService.onCombo). The perk pick deals a thread for each trap (PerkService.feature): Storm Front, Tesla Coil (the middle card, the glyph on it; on touch then on Confirm) and Double Spring, so any pick teaches that threads go on traps (0.7.11.1); no Dares, so nothing flips. Then the upgrade step (the player's traps glow, the Upgrade key (E since 0.10.28.0) over the card's Upgrade).

### 5. Counters (4:30-6:15), waves 5-6
- **Wave 5:** goblins and one **Ogre**. At the Ledge the goblins fly off; the Ogre is barely lifted: **slow motion** and an icon card (`[Ogre] + [knock] = ✗`). It walks on, through the Hall, and hits the Core (HP drops, the Core flashes).
- **Level 5** (Stone Crusher / Iron Claw): a ghost tile in the Hall (ceiling for the Crusher, wall for the Claw).
- **Shop:** the Core is hurt, so the stall's shutter glows and an arrow points to it; one offer glows: a **Core Patch**. Buying it fills the Core back up. (The reason to shop is on screen.)
- **Wave 6:** an Ogre (the level 5 trap handles it, slow motion on its first hit), then a **Glider** flying over the Barricade line by the Short-cut straight at the player's ring in the Core yard: one hit grounds it (icon card `[glider] + [hit] = [goblin on foot]`). Last, 3 **armored** orcs: hits spark off the armor (icon card: armor icon).
- **Level 6** (Rust Gargoyle / Ballista): a ghost tile on the Hall's exit wall.
- **Built (0.7.12.0, `Config.TUTORIAL_MATCH.counters`):** wave 5 (4 goblins, an Ogre; HP x2 so the Ogre gets to the Core) with the player held at the Hall's exit: the camera cuts to the Spring Pad as the Ogre comes, its knock in slow motion with the card `[Big] + [Knockback] = ✗`, and it walks on to hurt the Core (the lesson: the pad has knocked an Ogre; more Ogres come over it until it has). **The coins lesson** (user 2026-11-14): the Stone Crusher handed out (slot 5) with exactly 125 coins, short of its 175; trying to place it is refused with "Not enough coins · sell a trap to afford it" (the client reports the try: RequestTutorial Short); the Arrow Tower glows and the glyph taps it, then Sell (X); the Crusher on its ceiling tile. **The Core Patch**: while the Core is hurt the stall's first offer is a Core Patch, the glyph on it (passes at once with the Core whole). Wave 6 at 0.8 pace, held at the Brawl spot under both Glider air lanes: an Ogre the Crusher flattens (slow motion on its first Crusher hit), a Glider the player must ground with a hit (card `[Flying] + [Damage] = [Slam]`), 3 orcs in a helmet and chestplate the player must hit (card `[Damage] → [Armor]`); more come until both are done (armored orcs 14 studs up the lane, past the Crusher, whose Heavy slams break armor). The Rust Gargoyle (slot 6) on a wall tile at the Hall's west end, not its exit: upstream of the Crusher, so rust reaches armor first. No weapon swap (considered, user 2026-11-13): unlocking the Flail already taught the stall's Loadout tab, and a swap back to Unarmed only teaches a downgrade. Wave 7 is provisional for the boss beat: armored orcs, the first rusted armor gets slow motion and `[Rusted] + [Armor] = [Broken]`.

### 6. Boss and win (6:15-7:15), wave 7
- **Setup:** the boss banner (the Siege Troll's portrait). It's the hook's troll; this time the Barricade line holds, because it walks the long way through the player's kill box (tutorial HP).
- **Wave 7:** the troll, with armored orcs ahead of it: the level 6 pick strips armor (Rusted ones turn orange; Ballista bolts punch through). **Log Roll:** a red line down the lane under the player, **slow motion**, the move glyph: step off the line.
- **Win:** the troll falls in the Hall, confetti, a trophy banner. The Core yard's shield builds up Tinker's Keep's emblem piece by piece (bronze shield), then the end screen: Cogs, XP, slots 2-6 filled. Back to the lobby, where the emblem sits on Tinker's Keep's pad.
- Teaches: bosses, dodging, how to win, emblems.
- **Built (0.7.13.0, `Config.TUTORIAL_MATCH.boss`):** wave 7 is a boss wave like any (the build phase announces the Siege Troll, MatchService's boss pipeline sends it after the goblins and armored orcs), the troll walking the long way (it doesn't smash, EnemyService.setBossesSmash: the Barricade line holds) with HP x0.25 on top of toughness, so it falls in or just past the Hall. The Rust Gargoyle's tile moved to the Hall's ceiling over the lane at its west end (a wall trap's 6-stud reach fell short of the lane): the first rusted armor gets slow motion and `[Rusted] + [Armor] = [Broken]`. **Dodge:** the troll only rolls logs (scripted, BossService.script; a scripted boss's wind-ups aren't cut short by hits, else the kill box's stuns cancelled every one): within 32 studs of the player in the Hall it winds one up at them, slow motion as the red lane shows and the Move glyph; one that hits brings another 3 s later, until one misses (BossService.onLogDone). **Win:** the end phase waits 6 s more; TutorialWin bursts confetti out of the Core, pops a trophy, builds Tinker's Keep's bronze shield piece by piece (outline, metal, details) and holds it, then the end screen. A 2D overlay, not the Core yard's shield in the world; the emblem itself is granted by the Rewards task.

## Island spots (from the beats)

A small flying island over the clouds, one lane. The drop off the island's edge is the pit (enemies that fall poof; an invisible rail keeps players on). Lanes as wide as Millbrook Farm's; everything else roomy (yards and player paths about 1.5x what feels enough).

```
            (clouds)
   [Dock]  enemy spawn: a rope bridge from a small rock
      |
   [Fork]--------------- Short-cut ----------------+
      |       (ghost Barricade line here)          |
   [Ledge]  lane along the cliff edge,             |
      |     cliff wall on the inner side,          |
      |     player ring with the wall behind it    |
   [Gate]   checkpoint palisade                    |
      |                                            |
   [Hall]   roofed stretch: ceiling grid, wall     |
      |     grids both sides, boss-sized           |
      |                                            |
   [Core yard mouth]  <---------------------------+
      |     the one glowing tile (Arrow Tower)
   [Core yard]  Core, shop stall, player spawn, Glider ring
```

- **Dock:** where waves arrive (and the troll in the hook).
- **Fork:** the Short-cut is the shorter way; a Barricade line across its mouth sends the lane the long way.
- **Ledge:** the knock stretch; the floor tile (Spring Pad) and the cliff-wall tile (Battering Ram) for level 2 both face the drop.
- **Gate:** a checkpoint between the Ledge and the Hall, low enough to hop.
- **Hall:** the kill box; tiles for levels 3-6: ceiling (3, and 5 for the Crusher), wall (4, 5 for the Claw, 6 at the exit). Tall and wide enough for the troll and its Log Roll.
- **Core yard:** the Core, the shop stall beside it, player spawn; room to fight the Glider.
- Hook-only: the kill box exit is where the player stands with the Maul.

## Skip
- A small skip button (⏭) in a top corner clear of the HUD, on every beat including the hook. One tap turns it into a confirm (✓ with a 3 s ring); a second tap confirms, else it folds back.
- Mid-beat skip ends the tutorial right away and teleports to the lobby; the tutorial counts as done. The lobby then offers levels 2-6's picks one at a time (the same pairs).
- **Built (0.7.14.0, user 2026-11-14):** a skipper banks level 2 only (the account level the win would also give); the Cogs and Tinker's Keep's emblem are for finishing. The first win pays like a first solo win: the run's account XP (one early level) and Cogs, and Tinker's Keep's stage 1 emblem and crown (100 + 50 Cogs), saved as the tutorial's entry in map progress (EmblemRules.TUTORIAL: outside the unlock order and the achievement totals; since 0.9.42.0 Tinker's Keep is an easy map and this is its stage 1 emblem, in the totals). A replay (its pad, the lost-run offer) finds the emblem earned and banks nothing; a skipper who later wins it gets the first win's pay then.

## Decided (user 2026-11-13)
1. The hook weapon is the **Maul**.
2. The island's edge is the pit: goblins fall into the clouds (a pit only stands in for a drop where a map has none).
3. Keep the 7 waves for now; playtest, then decide whether to cut harder (easiest cut: merge waves 2 and 3, the level 2 trap going down mid-wave).
4. The Ogre reaches the Core in wave 5 (never under 30%), giving the shop its reason.

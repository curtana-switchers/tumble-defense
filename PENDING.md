# Pending: needs the user

Queued while the user is away (2026-11-04). Answer inline or in chat; Claude removes items once settled.

## Decisions

### 0.4.12.0 Shop prices (built with these proposals; all are Config numbers, easy to change)
1. **One-time trap price** = (place cost + upgrade costs up to its tier) x **1.2**, rounded to 5. Examples: Spike Tiles base 85, Arrow Tower base 155 / tier I 260 / tier III 655, Ballista tier III 1130. Start coins are 700; a wave clear pays 150 + 25 per wave.
2. **Tier odds** by wave: waves 1-3 base 70% / I 30%; waves 4-6 base 40% / I 35% / II 25%; wave 7+ base 25% / I 30% / II 25% / III 20%.
3. **Selling** a shop trap refunds **50%** of its shop price (placed traps refund 75% of what was spent); upgrades bought on it later refund 75% as usual. Shop traps can be upgraded like any other.
4. **Core Patch**: restores **5** Core HP (of 20), **100** coins, **+75** each buy this run, once a build phase, greyed out at full HP. Shared Core, so any player can buy it.
5. **Rerolls** unchanged: 50, +25 each reroll that build phase. 3 offers.
6. **Repeats** (decided while building): a new account has 1 unlocked trap and at most 1 Preview a roll, so it would see only 2 offers. Offers now repeat unlocked forms (each at its own tier) to fill 3. Alternative: allow more Previews when short.

### Phone layout (found while building)
- On the smallest phone (640x360 pt) the trap bar already ran about 50 px under the Turn/Place touch buttons before this task. The tray doesn't widen it (it sits above the bar's right end, only while it holds a trap). Want the bar reworked for that width (for example smaller tiles or two rows), or is it fine since those buttons only show while placing?

## Playtests
- 🎮 Checkpoint after 0.4.12.0: a new player's first runs (levels, slots and level picks, the loadout grid, the new shop, the timers).

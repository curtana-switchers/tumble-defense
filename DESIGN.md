# Design

An original trap-and-tower defense game. It takes inspiration from the action-trap genre (Orcs Must Die), hero-plus-towers co-op (Dungeon Defenders) and upgrade tiers (Bloons TD), but uses its own characters, maps and names. It is kid-friendly: no gore and no scary themes, and defeated enemies poof into confetti and coins.

## Pitch
Build silly physics traps, then grab a foam blaster and help them knock waves of clumsy critters away from your Core. The fun is in combos: a spring pad bounces enemies into a wall puncher that bonks them into a pit.

## Core loop
1. **Build phase** (timed, or skipped early when everyone is ready): place, upgrade and sell defenses on the grid.
2. **Combat phase**: enemies spawn and walk to the Core. Defenses and players fight them. Kills pay currency.
3. The phase ends when the wave is cleared. Repeat with harder waves.
4. When the match ends, every defense and weapon you used banks its XP for permanent leveling.

## Players
- One place. Each server has a lobby with mode pads, and the match runs in that same server. 12 players max.
- **Survival**: solo or co-op, 1–6 players, all on one team.
- **Challenge**: two teams in mirrored arenas side by side, with phases synced across both teams. Teams of 1v1 up to 6v6.
  - The queue only starts a balanced match. If the teams would be uneven, the players vote on whether to accept them. The smaller team then gets a handicap bonus (extra starting currency and Core HP, set in Config).
  - In the build phase a team can spend currency to **send** extra enemies into the other team's next wave.
- Players have HP. Enemies attack players who are nearby. A downed player respawns after a short delay.
- Target devices: PC first. Mobile and gamepad controls arrive in M4.

## Win / lose
- **Lose**: the Core's HP reaches 0, or a **surrender** vote passes (any player starts it, more than half must agree, 30 s to vote).
- **Survival win**: clear all N waves (N is set per map in Config).
- **Challenge**: waves never end and keep getting harder. The last team standing wins: the other team's Core falls first or that team surrenders.

## Progression
- **In a match** (resets every game):
  - **Currency**: each player has their own wallet, and every kill pays all teammates an equal share. Spend it to place defenses.
  - **Upgrades**: spend currency to raise a defense through 3 tiers. An upgrade lasts until that defense is sold or destroyed. Selling refunds part of what you spent.
- **Saved between games** (DataStore):
  - Each defense and weapon earns its own **XP** from use (the damage and kills it gets).
  - Spend an item's XP to **level up** its stats (damage, cooldown, range and so on), up to a cap.

## Look and feel
- Bright, chunky, toy-like low-poly in a standard Roblox style. Saturated colors, bouncy animations, confetti hits.
- Third-person camera with an over-the-shoulder aim mode for the blaster.
- Playful mood: wobbly enemies, springy traps, cheerful music.
- Theme: a toy-workshop fortress defended against mischievous critters.

## Content (basic version)
- **Defenses**, each placed on one kind of grid surface (floors, walls or ceilings):

  | Defense | Surface | Role |
  |---|---|---|
  | Spring Pad | floor | launches enemies (the tumble physics) |
  | Goo Puddle | floor | slows enemies |
  | Barricade | floor | blocks the path; enemies attack it |
  | Dart Wall | wall | shoots foam darts for damage |
  | Bonker | ceiling | drops a mallet for area damage |

- **Weapon**: Foam Blaster (ranged).
- **Enemies**:
  - Bumbler: basic.
  - Zipper: fast and fragile.
  - Brute: slow and tough; smashes defenses.
- **Map**: one arena (the Toy Workshop) with Tumble Pits, where any enemy that falls in is defeated.

## Vertical slice (M1)
Survival on one map, solo or co-op. It covers the lobby pad, build and combat phases, waves, the Core, the blaster, all 5 defenses on the floor/wall/ceiling grid, currency, upgrades, selling, win/lose, surrender, and a basic HUD. It has no saved data and no Challenge mode.

## Out of scope (for now)
More maps, weapons, enemies and defenses. Trap loadouts. Cosmetics. Monetization. Leaderboards (such as the longest Challenge run). Flying enemies. Boss waves.

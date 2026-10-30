# Roadmap

## Versioning
`Status.Milestone.Step.SubStep`, stored in `src/shared/Version.luau`.
- **Status**: 0 = Alpha. Changes only when the user decides.
- **Milestone**: the milestone number below.
- **Step**: the task number within the milestone.
- **SubStep**: usually 0; bumped for fixes to a finished step.

Each finished task bumps the version and gets a commit. Each verified milestone gets a git tag `v<version>`.

## Milestone rules
- Build a vertical slice first: the thinnest playable version of the core loop, end to end.
- Every milestone ends with: 🤖 AI code review → fixes → 🎮 user playtest → tag.
- Tasks are sized for one chat each. ✅ = done.

## M0: Setup
- [x] 0.0.1.0 Toolchain, Rojo, Studio MCP, project skeleton, instruction files

## M1: Vertical slice (Survival, one map, no saving)
- [ ] 0.1.1.0 Foundations: component binder, remote setup and validation helpers, Types and Config modules
- [ ] 0.1.2.0 Map blockout: lobby with Survival pad, Toy Workshop arena (path, spawn, Core, Tumble Pit, floor/wall/ceiling grid surfaces), decide how map files live in the repo
- [ ] 0.1.3.0 Match service: Survival pad queue (1–6), match start/reset, build/combat phase state machine, timers, ready-up, phase HUD
- [ ] 0.1.4.0 Enemies and Core: enemy component, spawning, pathing to Core, Core HP, lose on Core destroyed, Bumbler
- [ ] 0.1.5.0 Waves: wave definitions in Config, Zipper and Brute, Tumble Pit kills, win after N waves, end screen, back to lobby
- [ ] 0.1.6.0 Player combat: Foam Blaster (server-validated hits), third-person and aim camera, player HP, enemies attack players, respawn
- [ ] 🎮 Checkpoint: shoot waves of enemies to win or lose
- [ ] 0.1.7.0 Economy and placement: per-player wallet, split kill rewards, grid snapping on floor/wall/ceiling, place and sell in build phase, placement preview, build menu UI
- [ ] 0.1.8.0 Damage defenses: Dart Wall, Bonker, Goo Puddle
- [ ] 0.1.9.0 Physics and blocking defenses: Spring Pad launch (tumble), Barricade, defense HP, enemies attack and destroy defenses
- [ ] 0.1.10.0 Upgrades: 3 tiers per defense, upgrade/sell UI, refunds
- [ ] 0.1.11.0 Surrender vote, full HUD pass (Core HP, wave, currency, timer), match flow polish
- [ ] 🤖 AI code review of M1
- [ ] 🎮 User playtest of M1, then tag

## M2: Persistence (to be planned)
DataStore profiles, per-item XP from damage and kills, XP spending on stat levels, leveling UI, applying levels in matches.
- [ ] 🤖 AI code review of M2
- [ ] 🎮 User playtest of M2, then tag

## M3: Challenge mode (to be planned)
Balanced team queue (1v1 to 6v6), uneven-teams vote with handicap, mirrored arenas, synced phases, endless scaling waves, sending enemies, team surrender, last team standing.
- [ ] 🤖 AI code review of M3
- [ ] 🎮 User playtest of M3, then tag

## M4: Basic release (to be planned)
Mobile and gamepad controls, art and audio pass, effects, tutorial hints, balance, performance.
- [ ] 🤖 AI code review of M4
- [ ] 🎮 User playtest of M4, then tag

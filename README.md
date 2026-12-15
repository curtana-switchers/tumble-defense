# Tumble Defense

**Build traps. Grab a weapon. Knock the horde off its feet!**

An action trap-and-tower defense game for Roblox. Goblins, orcs and ogres march on your Core: you wall off the road with Barricades, funnel them into a kill box, line it with floor, wall and ceiling traps that work together, and fight beside them. A Storm Cloud soaks the crowd, a Lightning Spire shocks the wet ones, and a Spring Pad bounces whoever is left into the pit.

Released publicly on Roblox on November 18, 2026, playable on computers, phones and tablets, solo or with up to 6 friends.

[**Play on Roblox**](https://www.roblox.com/games/121236392765023/Tumble-Defense) · [Design doc](DESIGN.md) · [Roadmap](ROADMAP.md)

![Tumble Defense: a kill box on Tinker's Keep](assets/store/thumb-cliff.png)

| | |
|:-:|:-:|
| ![Trap combos](assets/store/thumb-combos.png) | ![Boss wave](assets/store/thumb-boss.png) |
| *Trap combos: Wet + Shock* | *A boss at the end of a stage* |

<!-- TODO (optional): add a short gameplay GIF (docs/images/gameplay.gif), 10-15 s of a wave hitting a kill box -->

## The game

| Pillar | What it means in play |
|:-|:-|
| **Kill box** | Barricades reroute enemies (with a live preview of the new routes) into corridors lined with floor, wall and ceiling traps. |
| **Combos** | Elements and statuses react: Wet + Shock, Chill into Frozen, Rust on armor. Each distinct status on an enemy when it dies raises the coins and score it pays. |
| **Active play** | You fight, aim and reposition alongside your traps with swords, bows, hammers, wands and more. No passive watching. |
| **Roguelike runs** | After each won wave you pick 1 of 3 perk cards (or the risky Dare on its back), with saved progression between runs. |

### Content at launch
- **36 defenses**: traps, towers, mounts and support (Spring Pad, Lightning Spire, Storm Cloud, Dragon Head, Boulder Cannon, Swinging Log, Healing Flower…)
- **20 weapons** on 8 shared frameworks (Blade, Polearm, Blunt, Bow, Crossbow, Wand, Thrown, Unarmed)
- **171 perk threads and Dares**, 17 statuses, element and surface reactions
- **10 enemy kinds** including flyers, archers, shamans and 4 bosses, plus armored, shielded and Elite variants and auras
- **5 maps** in three difficulty groups, **10 stages each**, with checkpoints, pits, ledges and multiple lanes
- A **text-free tutorial** that teaches everything major in a few minutes, a Practice Yard and a Testing Range
- Saved progression: form XP and mastery stars, account levels, achievements, daily goals, a battle pass (Tumble Pass), cosmetics, leaderboards

## Tech highlights

- **Server-authoritative, faked physics.** Knockbacks, launches and tumbles are server-computed arcs that clients interpolate; debris and confetti are client-only. Nothing important uses replicated Roblox physics, which keeps multiplayer fast and cheat-resistant.
- **Flow-field pathfinding** ([`FlowField.luau`](src/shared/FlowField.luau)). Enemies route over a multi-height walk grid with corridor-centering costs and alternate routes per spawn. Placement can never seal every path, and clients preview new routes before you build.
- **Data-driven content.** Every defense, weapon, enemy, status, reaction and perk is a typed entry in [`Config.luau`](src/shared/Config.luau) (8,000+ lines); adding a thread or trap is data, not a new system.
- **Validated remotes.** Clients send intents only. Every handler checks type, range, a per-player rate limit and permission, in that order, and silently drops anything that fails.
- **Two places, one codebase.** A lobby place and a match place share code through Rojo. Parties teleport to reserved match servers; the match setup goes server to server through MemoryStore, never through the client.
- **Session-locked saves** with [ProfileStore](https://github.com/MadStudioRoblox/ProfileStore), a versioned schema and migrations. Studio never touches live data, and cheat mode plays on a throwaway profile copy.
- **Built for phones.** A 6-player late wave (~130 enemies) runs on phones through distance-based animation LOD, a low-detail mode, a shared budget for decorative motion, and phone-first UI scaling with touch controls for every action.
- **Every map built in code.** Maps are laid out as text grids ([`MapPlan.luau`](src/match/server/MapPlan.luau)) and part helpers ([`MapKit.luau`](src/match/server/MapKit.luau)); no hand-placed models in the repo.
- **Balance by numbers.** Test scripts compute time-to-kill tables, a stage difficulty curve and economy simulations ([`tests/`](tests/), [`docs/ttk-tables.md`](docs/ttk-tables.md)).
- **Analytics and monetization done carefully.** Custom funnels and economy events ([`docs/analytics.md`](docs/analytics.md)); Robux never buys a random result, and every run stays winnable without paying.

## Architecture

The repo uses [Rojo](https://rojo.space) to sync files into two Roblox places. All code is strict-mode Luau.

```
src/
├── shared/         → ReplicatedStorage.Shared       Both places: Types, Config, Remotes, pure rules
│                                                    (BuildRules, EnemyRules, PerkRules…), UI kit, weapon client
├── server/         → ServerScriptService.Common     Both places, server only: Profiles, Marketplace,
│                                                    Teleport, Leaderboards, Analytics, WeaponService…
├── lobby/
│   ├── server/     → ServerScriptService            Lobby map builder, party queue, goblins, VIP
│   └── client/     → StarterPlayerScripts           Lobby HUD, shop, cosmetics, Tumble Pass menus
└── match/
    ├── server/     → ServerScriptService            Map builders, Services (Match, Enemy, Defense,
    │                                                Boss, Perk, Shop, Tutorial…), Components
    └── client/     → StarterPlayerScripts           Build controller, match HUD, enemy/trap visuals
vendor/ProfileStore → ServerScriptService.Common.ProfileStore
tests/              Studio test scripts (balance tables, stress tests, tutorial run)
docs/               Analytics, TTK tables, content evaluation, tutorial storyboard
```

About 330 Luau modules. A few conventions hold it together:
- **Components** are small modules bound to CollectionService tags (the tag name matches the module name) and return a cleanup function.
- **Services** are one module per system with no instance (rounds, economy, enemies), started by a single `Main` script per side per place.
- **Pure logic** (math, rules, validation) lives in shared modules with no Instance access, so it can be tested in isolation.
- **State reaches clients as attributes**, with names in shared modules; no state remotes.

More detail: [ROBLOX.md](ROBLOX.md) (code rules) and [DESIGN.md](DESIGN.md) (the full game design).

## Building

Tools are pinned with [Rokit](https://github.com/rojo-rbx/rokit): Rojo 7.7, luau-lsp, Selene and StyLua.

```sh
rokit install

# Build the two places
rojo build lobby.project.json -o Lobby.rbxl
rojo build match.project.json -o Match.rbxl

# Or live-sync into open Studio sessions (Rojo plugin → Connect)
rojo serve lobby.project.json   # port 34872
rojo serve match.project.json   # port 34873
```

Open `Match.rbxl` in Studio and press Play to start a test match directly, or `Lobby.rbxl` for the lobby. Robux products use placeholder ids in Studio and are faked as bought.

### Checks

```powershell
powershell -ExecutionPolicy Bypass -File scripts/check.ps1
```

Type-checks each place against its own tree with `luau-lsp` (strict mode), lints with Selene and checks formatting with StyLua. It prints `CHECK OK` when clean.

## How it was built

Developed in about three weeks (October 30 to November 18, 2026) across 11 milestones and 600+ tracked tasks, from a vertical slice to a public release ([roadmap_completed/](roadmap_completed/) has the full log).

I designed the game, directed every feature and playtested each milestone. The code was written with [Claude Code](https://claude.com/claude-code) as an AI pair programmer, working inside engineering rules I set from the start ([ROBLOX.md](ROBLOX.md)):
- **Composition over monoliths**: small CollectionService-tagged components and single-purpose services instead of large scripts.
- **Testable pure logic**: rules, math and validation live in modules with no Instance access, so they can be unit tested on their own, with test scripts for balance and stress in [`tests/`](tests/).
- **Strict typing and server authority**: every script in strict Luau, every remote validated on the server.

No task counted as done until the type check, lint and format pass printed `CHECK OK` and an automated Studio playtest ran without errors; game feel, balance and controls went through my own playtests at each milestone checkpoint.

## Credits

- Design, direction and playtesting: Shawn C. C.
- [ProfileStore](https://github.com/MadStudioRoblox/ProfileStore) by MadStudio (license in [`vendor/ProfileStore/LICENSE`](vendor/ProfileStore/LICENSE))
- Tools: [Rojo](https://rojo.space), [luau-lsp](https://github.com/JohnnyMorganz/luau-lsp), [Selene](https://github.com/Kampfkarren/selene), [StyLua](https://github.com/JohnnyMorganz/StyLua)

## License

Copyright © 2026 Shawn C. C. All rights reserved.

The source is published for portfolio viewing only. No permission is granted to copy, modify or redistribute it. ProfileStore keeps its own license.

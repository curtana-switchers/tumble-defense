# Studio State

Things that live only in Studio or on Roblox's servers, not in files. Update this whenever one changes. `rojo build` will **not** recreate them.

## Machine setup (per PC)
| Item | Value | How to redo |
|---|---|---|
| Studio MCP | Enabled | Assistant → Manage MCP Servers → Enable Studio as MCP server |
| Rojo plugin | 7.7.1 | `rojo plugin install` |

## Place
| Item | Value | How to redo |
|---|---|---|
| Lobby place | `Lobby.rbxl` (local, git-ignored) | `rojo build lobby.project.json -o Lobby.rbxl` |
| Match place | `Match.rbxl` (local, git-ignored) | `rojo build match.project.json -o Match.rbxl` |
| Published to Roblox | Yes, one private experience: Lobby (start place) 121236392765023, Match 113892069936240 (`Config.PLACE_IDS`) | Publish Lobby.rbxl as the start place, add Match.rbxl as a second place, put both ids in `Config.PLACE_IDS`. Re-publish both places after code changes for live tests. In each place's window, Rojo must connect to its own port (Lobby 34872, Match 34873): the wrong one syncs the other place's code in |

## Studio-authored content
_Terrain, lighting, imported meshes, packages, game settings and the like. List each item with where it lives and how to recreate it._

| Item | Value | How to redo |
|---|---|---|
| Sound effect assets | 134 audio assets on Roblox (batches `assets/sounds/0.1/`, `0.2.14.1/`, `0.3.5.1/`, `0.4.0.7/`, `0.4.18.1/`, `0.4.18.4/`, `0.4.19.2/`, `0.4.19.4/` and `0.4.19.5/`; `0.5.43.0/` (60, imported 2026-11-11); music `0.4.18.5/`), ids in `Config.SOUNDS` and `Config.MUSIC` | `python scripts/gen_sounds.py [batch]`, bulk-import that batch folder `assets/sounds/<batch>/` in Asset Manager, drag into Workspace, read the SoundIds, delete the Sounds (a name the text filter hides shows as `#`s: match it by TimeLength) |
| Developer products | None created yet: `Config.PRODUCTS` ids are 0 (placeholders, faked in Studio, refused live) | Creator Dashboard → the experience → Monetization → Developer Products; put each id in `Config.PRODUCTS` (M5) |
| Lighting technology | Future in both project files since 0.2.5.6 (Voxel before) | Current Studio hides `Lighting.Technology` (no Properties row; scripts and MCP can't read it); the look is set by `LightingStyle` (Soft) and `PrioritizeLightingQuality` (off), which the project files and Rojo set, so there is nothing to switch by hand. `rojo build` still writes Technology. The other Lighting properties and effects come from the project files; Rojo serve added them next to Studio's own default `Bloom`/`ColorGrading`, and those older duplicates were deleted in both open places on 2026-10-31 |
| Studio saves | Workspace attribute `StudioSaves` (bool), not set in either place: profiles are in memory only and vanish when the test stops. True saves to the separate `Profiles_Studio` store, never the live `Profiles` one; needs Game Settings → Security → Enable Studio Access to API Services. With API access on, ProfileStore's startup probe writes a dummy key to store `____PS`; with it off, each playtest logs one `StudioAccessToApisNotAllowed` line from that probe (expected) | Add the attribute on Workspace in the Properties window |
| Practice switch | Workspace attribute `TestPractice` (bool) in Match.rbxl, not set (set and removed by Claude for the 0.6.28.0 test). True makes Studio Play run the Practice Yard, over `TestRange` | Add the attribute on Workspace in the Properties window |
| Match server size | Not checked yet. Must be 6 (`Config.PRACTICE.lanes`): public Match servers are Practice Yards with one lane per player, and a 7th player would get none | Creator Dashboard → the experience → Places → Match → Access → Server size; re-publish |
| Test range switch | Workspace attribute `TestRange` (bool) in Match.rbxl, false (2026-11-14, set back to false by Claude for the Kill box beat's tutorial test; it was true). True makes Studio Play run the test range instead of Tinker's Keep | Add the attribute on Workspace in the Properties window |
| Test map switch | Workspace attribute `TestMap` (string) in Match.rbxl, `MillbrookFarm` (2026-11-15, set by Claude for the 0.8.12.0 shop badge test: a non-tutorial map). A Survival map id (`Config.SURVIVAL_MAPS`) makes Studio Play run that map instead of `Config.SURVIVAL_MAP` | Add the attribute on Workspace in the Properties window |
| Stage switch | Workspace attribute `TestStage` (number) in Match.rbxl, not set (stage 1, `Config.DEFAULT_STAGE`). 1-10 (`Config.STAGES`) makes Studio Play run that stage. Replaced `TestDifficulty` (0.6.1.0): delete that one if it's still there | Add the attribute on Workspace in the Properties window |
| Variant switches | Workspace attributes `TestTime` (Morning, Afternoon, Dusk, Night), `TestWeather` (Clear, Rain, Fog, Snow), `TestSeason` (Summer, Autumn, Winter), strings in Match.rbxl, not set (rolled). Each one set forces that part of a Survival match's look (VariantRules) | Add the attribute on Workspace in the Properties window |
| Tutorial switch | Workspace attribute `TestTutorial` (bool) in Match.rbxl, false (2026-11-14, set by Claude for the 0.8.2.0 Endless test; was true). True (and TestRange not true) makes Studio Play run the tutorial match (mode Tutorial) | Add the attribute on Workspace in the Properties window |
| Weekly Challenge switch | Workspace attribute `TestChallenge` (bool) in Match.rbxl, not set. True makes Studio Play run this week's Weekly Challenge (its map and stage over `TestMap`/`TestStage`) | Add the attribute on Workspace in the Properties window |
| Endless switch | Workspace attribute `TestEndless` (number) in Match.rbxl, 2 (2026-11-14, set by Claude for the 0.8.2.0 Endless test). A leg number makes Studio Play run that leg of an Endless run with seed 1 through every campaign map (its map and stage over `TestMap`/`TestStage`); clearing it only logs the teleport to the next leg | Add the attribute on Workspace in the Properties window |
| Competitive switch | Workspace attribute `TestCompetitive` (bool) in Match.rbxl, not set. True makes a Studio Play run Competitive (no Robux offers, Second Chance, VIP coins, stock or Robux stall unlocks; posts to the run boards) | Add the attribute on Workspace in the Properties window |
| Private servers | Not enabled yet. The lobby's Sandbox pad is free for everyone in a private server; elsewhere a party needs one Sandbox pass owner | Creator Dashboard → the experience → Monetization → Private Servers → enable (set a price, or free); re-publish Lobby and Match |
| Game passes | None created yet: `Config.PASSES` ids are 0 (placeholders: a faked purchase in Studio, "Not for sale yet" live). Sandbox (0.4.8.8), VIP, Double XP and Loadout Presets (0.4.15.0) do something | Creator Dashboard → the experience → Monetization → Passes; put each id in `Config.PASSES` |
| Playtime speed switch | Workspace attribute `TestPlaytimeSpeed` (number) in either place: 60 in Match.rbxl (2026-11-15, set by Claude for the 0.8.13.0 test), not set in Lobby.rbxl. A number makes Studio's playtime clock (Common.Playtime) run that many times faster, to reach gifts quickly | Add the attribute on Workspace in the Properties window |
| Pass test switch | Workspace attribute `TestPasses` (string) in either place, not set. "Vip,LoadoutPresets" (or "All") makes Studio count those passes as owned by every player | Add the attribute on Workspace in the Properties window |

Every map is built in code since 0.7.3.0 (see ROBLOX.md, Maps; Tinker's Keep was the last file, `maps/TinkersKeep.rbxmx`: the match server replaces Match.rbxl's synced copy in ServerStorage.Maps with the built one, so the old copy needs no deleting). The lobby is built in code since 0.4.14.0 (`maps/Lobby.rbxmx` removed; its old copy deleted from Lobby.rbxl's Workspace on 2026-11-04, and the server replaces any stale copy). Rojo does not delete a map that was renamed or removed from the project; delete the old copy in Studio (`ServerStorage.Maps.TestRange`, a file before 0.4.8.13, is gone from Match.rbxl as of 2026-11-04, and the server replaces any stale copy with the built map anyway; the pre-0.1.15.0 `ServerStorage.Maps.ToyWorkshop` was deleted from Match on 2026-10-31; the published Match keeps it until re-published). After a project file adds a new service (e.g. ServerStorage), reconnect the Rojo plugin; it cannot add services mid-session.

# Roblox Rules

## Typing
- Every script starts with `--!strict`. No `--!nocheck` or `--!nonstrict`.
- Type all function parameters and returns, and any table that crosses a module boundary. Shared types live in `src/shared/Types.luau`.
- Avoid `any`. If it's unavoidable, narrow it immediately with `typeof` checks.
- `check.ps1` must print CHECK OK before a task counts as done.

## Server authority
- The server owns all game state: health, currency, inventory, waves, positions that matter, timers.
- Clients send intents only ("I want to place X here"), never results ("I now have 500 gold").
- Every remote handler validates, in this order, and silently drops anything that fails:
  1. **Type**: each argument is the expected type (`typeof`), including inside tables. Reject NaN and inf.
  2. **Range**: numbers are within bounds, strings have a sane length, instances exist and are where they should be.
  3. **Cooldown**: a per-player rate limit for each remote.
  4. **Permission**: this player may do this right now (owns it, can afford it, is in the right state, is close enough).
- Use RemoteEvents for intents. Avoid RemoteFunctions from server to client.
- State reaches clients as server-set attributes, with names in a shared module (e.g. `MatchRules.ATTR`). No state remotes, except one-off snapshots too big for attributes that a client asks for (`RequestStats` replies with the match stats, `RequestLifetimeStats` with a player's saved stats).
- Never trust client-reported positions, times, damage or hits; recompute on the server. One bounded exception (user 2026-11-02): an attack's start point, accepted only within a few studs of the trusted position with no wall between (`WeaponRules.originOffset`), because the trusted position runs behind a moving player.
- The client only does presentation: UI, effects, input, prediction that the server corrects.

## Composition
- Behavior lives in small component modules bound to CollectionService tags, not in large scripts.
- Tag name = component module name, in PascalCase (a `Turret` tag binds `Components/Turret.luau`).
- A component gets its instance on tag add and returns a cleanup function that runs on tag remove or destroy. No global state inside components.
- Systems with no instance (rounds, economy) are Services: one module each, started by `Main`.
- Prefer several small components on one instance over one component that does everything.
- The binder, remote setup and validation helpers are built once (see ROADMAP.md) and reused everywhere.
- Character joints may be `Motor6D` or `AnimationConstraint` (newer avatars); code that poses a rig handles both. Set `Transform` in `RunService.Stepped` to layer over Roblox's animations.

## Folder layout
Two places, one repo: `lobby.project.json` and `match.project.json` (see DESIGN.md, Players).
```
src/shared/        -> ReplicatedStorage.Shared    both places: Types, Config, Remotes, pure logic, Version, client UI both use, the weapon's client side (WeaponController, CameraController, WeaponAnimator, TouchControls, Effects, Sounds, Detail), components both places bind (Spinner: each place's `Components/Spinner.luau` returns it)
src/server/        -> ServerScriptService.Common  both places, server-only: RemoteService, Teleport, Marketplace, Profiles, Seen, FormLevels, AccountLevel, Titles, Achievements, DailyGoals, TumblePass, Unlocks, TutorialFlag, LifetimeStats, Leaderboards, AdService, Offers, Analytics, WeaponService (its targets passed in: Hooks), WeaponReadout
vendor/            -> third-party code, mapped by the project files (ProfileStore -> Common.ProfileStore); not checked, never edited
src/lobby/server/  -> ServerScriptService         lobby Main.server.luau, Components/, Services/
src/lobby/client/  -> StarterPlayerScripts        lobby Main.client.luau, Components/, Controllers/
src/match/server/  -> ServerScriptService         match Main.server.luau, Components/, Services/
src/match/client/  -> StarterPlayerScripts        match Main.client.luau, Components/, Controllers/
```
- Exactly one `Main` script per side per place. Everything else is a ModuleScript (`.luau`).
- Code used by only one place lives in that place's folder. Server modules for both go in `src/server`.
- Saved data lives only in each player's profile (`Common.Profiles`, shape and migrations in `Common.ProfileSchema`). Change the shape only with a VERSION bump and a migration. Studio never touches live data (in-memory profiles, or the Studio store with Workspace `StudioSaves`).
- Every teleport goes through `Common.Teleport`. In Studio it only logs. Teleport data passes through the client, so none is sent: the sender notes the reserved server's whole `MatchSetup` server to server (MemoryStore) and the match runs only what `Teleport.notedSetup` reads, sending its players back without one. Publish both places together when the setup's shape changes.
- Every Robux purchase goes through `Common.Marketplace`: the server prompts after its own checks and grants in the product's `onPurchase` handler (rewarded ads pay out through it too, `AdService`); passes through `promptPass`/`onPass`. Config holds ids only: prices come from Roblox (`Shared.Products`), never hard-coded. Placeholder ids (0) are faked as bought in Studio. Contextual offers go through `Common.Offers`; every new system logs its events through `Common.Analytics`.
- The match place started in Studio (Play) runs a test match open to everyone.
- Tunable numbers (costs, damage, cooldowns) go in `src/shared/Config.luau`, never inline.
- Server-only data never goes in `shared`, because clients can read it.

## UI
- Build every screen with `Shared.Ui`, phone first: `Ui.screen` (safe area, clear of Roblox's top-bar buttons), `Ui.scaled` on each top-level panel (laid out in pixels for a 760x320 phone at scale 1, grown on bigger screens, times the UI Scale setting; text never under 12 px on screen), its panel/menu/button/tile/bar factories and `Ui.COLOR`. Every button at least `Ui.TOUCH` tall; a panel taller than `Ui.fitHeight()` scrolls part of itself. Anchor top-level panels to screen edges with `Ui.MARGIN`; the top right corner is `Ui.topRight` (Settings, TEST), right-edge panels go below `Ui.topRightBottom()`. A top-row panel rises into Roblox's top-bar strip where it clears Roblox's buttons (`Ui.topLift`; the top right bar and the match's top bar do). Confirm risky actions with `ConfirmBox`. In the match, centre menus with `Ui.belowTop` so the top bar stays visible (`Ui.setTopReserve`, MatchHud). Settings live in `SettingsRules` (profile `settings`, `PlayerSettings` on the client). A menu's X is `Ui.closeButton` inside its top right corner; keep its header row (content from `Ui.HEADER`) free on the right.
- Key hints go through `Ui.key`/`Ui.hint` (hidden without a keyboard or with the Key hints setting off). On touch-only screens (`Ui.onLayout`) keep the bottom corners free for touch controls and close menus with `Ui.closeButton` (phone-first menus: `phone` true, a round X inside the top right corner, so keep that corner of the header row free). Studio tests can force the touch layout and the phone-first scale with the LocalPlayer's `UiTouchTest`/`UiScaleTest` attributes (`UiScaleTest` = screen height / 320 makes the screen act like a phone). The smallest screen we support is 640x360 points (small Androids; iPhone SE 2/3 is 667x375); full-screen menus never get less than `FULL_MIN` (744x276 panel px), so worst-case UI tests stay there: never force `UiScaleTest` past screen height / 320 (user 2026-11-04).
- Every keyboard or mouse action also needs a touch way in: a menu button, or in the match a button from `TouchControls` (`add`/`addPad` in a slot, owner sets text and visibility) calling the same function as the key.

## Maps
- Every new form, enemy, status, aura, Dare, thread or other modifier lands in the Testing Range in the same task (user 2026-11-12): pickable in its menu (SandboxMenu, RangeRules) or met at a station, and Boons and Dares in cheat mode's Threads tab too.
- Every map is built in code (the last model file, `maps/TinkersKeep.rbxmx`, went in 0.7.3.0): the Sandbox map (`TestRange`), which `src/match/server/SandboxMap.luau` builds into `ServerStorage.Maps` when the match server starts (add a station there), Tinker's Keep (`TinkersKeepMap.luau`), Castle Keep (`CastleKeepMap.luau`), Cathedral Gardens (`CathedralGardensMap.luau`), Night Market (`NightMarketMap.luau`) and Millbrook Farm (`MillbrookFarmMap.luau`); new maps use the part helpers in `MapKit.luau` (gates, pits (dark shafts, or filled with a `Liquid`: water, lava, acid), ramps) and `MapPlan.luau` (a layout drawn as text rows, one character per cell: it builds floors, walls and one long wall grid per stretch of wall; `Void` cells are open sky round a flying island). A map Model's `Lighting<Property>` attributes set those Lighting properties for its match (MapService.loadArena). The match server builds them into `ServerStorage.Maps` and `MapService` clones them into `Workspace.Arenas`. The lobby is built in code too: `src/lobby/server/LobbyMap.luau` builds `Workspace.Lobby` when the lobby server starts (a gear: hub plus spokes; add a spoke or station there; stalls, lanterns and floor inlays come from `LobbyFittings.luau`, a stall's themed wares from `LobbyWares.luau`: a new stall kind needs a set there). Decoration outside a map (trees, birds, leaves, an arena's grass field) is client-side `Scenery`, placed from the map's footprint: keep a new map's visible parts inside the area players use.
- Code-built maps register in `src/match/server/MapBuilders.luau` (map id → builder); the match server builds them into `ServerStorage.Maps` at start.
- Adding a Survival map: (1) a builder in MapBuilders; (2) an entry in `Config.SURVIVAL_MAPS` (id, title, `group`, pad colour, `crowd` if its lanes share bigger waves, `test` for a test level); its waves come from its group and stage (SurvivalWaves.build), its spawns named in the order they open. List order is the unlock order: each map's pad stands in its group's map spoke (Map1 EASY MAPS, the spoke left of the front; Map2 NORMAL; Map3 HARD), 4 pad slots each in list order, empty slots show locked signs, a test map takes the Test Levels bay. Its pad is `<id>Pad` (attribute `Map`), and a match setup may name it. `MapService.start` and `LobbyMap` warn about a map missing its model, more maps than pad slots or more than one test map. Studio Play runs it with Workspace attribute `TestMap` = its id.
- Code finds map spots by tag, never by name. Markers are invisible, non-colliding parts.
- Visible dressing nothing collides with is see-only (`MapKit.ghost`, `Scenery`; `SeeOnly.mark` for anything else): it fades when it blocks the camera's view (ViewGhost) and every other ray and overlap passes it. Don't use `CanQuery = false` for that: the camera's lines then miss it and it hides the player. Dressing players bump into goes back to Default with `SeeOnly.solid` (setting CanCollide on a see-only part does nothing: its group never collides with players); like any colliding part, rays hit it whatever its CanQuery. Rays and overlaps keep the Default collision group; a new collision group must be set not to collide with `SeeOnly`.
- No invisible walls (user 2026-11-16): a map's edges are visible (a wall, a fence) or open. The rule is about edges players notice in matches, like cliffs. The user may place or approve exceptions, and the lobby is out of scope. Approved: Cathedral Gardens' fence colliders, both the box in each fence and the one from its top up to 64 studs; the lobby's counter blockers. Players may jump off an open edge: PlayerService downs anyone who falls `Config.PLAYER_FALL_DEPTH` under the arena's lowest floor. Every open edge enemies walk needs a `TumblePit` past it, so knocks carry them off; pits past the floors stretch the walk grid and the knock bounds over them (MapService.getWalk, getBounds). A void cell without a pit is a wall to knocks.
- Enemies pathfind over the floor GridSurfaces (FlowField, 4-stud cells, cell-aligned floors): every colliding part that isn't a floor or a marker and rises more than 1 stud into the 6 studs above the floor closes the cells it overlaps, and so does a `ShopStall`. Player-only gaps (archways) must be closed that way too, e.g. by their jambs. Routes end at the open cells nearest the `Core`. Floors may stack (a balcony): each cell walks the highest floor top over its middle, neighbours more than `FlowField.MAX_STEP` apart are a ledge enemies never cross (knocks bounce off it), and `Ramp`s join the heights.

| Tag | On | Meaning |
|---|---|---|
| `EnemySpawn` | marker | Where enemies appear (one or more; taken in turn by name). The server stands an `EnemyPortal` marker at each (MapService.addPortals) unless it has `Still` or `NoPortal`; clients draw the portal there |
| `Core` | part | The Core (exactly one per arena) |
| `TumblePit` | marker volume | Enemies inside it are defeated |
| `Ramp` | part | A walk-only tilted floor between floor heights (not a build grid); its X/Z footprint cell-aligned, slope at most `FlowField.MAX_STEP` per cell |
| `RampFill` | part | The solid under an open-sided `Ramp` (`MapKit.ramp`'s `fill`): players collide with it, enemy paths ignore it |
| `PlayerSpawn` | marker | Where players appear in the arena |
| `GridSurface` | part | Placeable grid. Defenses mount on its +Y face; X and Z sizes are multiples of `Config.GRID_CELL_SIZE`. Floor/wall/ceiling = UpVector points up/sideways/down |
| `NoBuild` | marker volume | Grid cells whose middle lies inside it can't be built on (BuildRules.block) |
| `ShopStall` | marker volume | A shop stall, built by the client inside it with its front (-Z) toward players; also tag it `NoBuild` |
| `Checkpoint` | marker volume | A checkpoint gate across a lane (CheckpointService), standing on the floor, its width along local X; enemy routes must cross it. Also tag it `NoBuild` |
| `RouteGoal` | marker | Optional: where routes end instead of beside the Core (the test range: one per lane) |
| `TestSpot` | marker | Test range: a station's Go to spot, facing into it (`Station`, `Icon`, `Order` attributes); also where MCP tests put players. Range lanes read `Fill`, `Still`, `Count`, `Gap`, `Pack`, `Reach`, `Sign` off their `EnemySpawn` (SandboxMap) |
| `QueuePad` | lobby part | Match party pad (PartyRules: standing on it opens the party card); `Mode` attribute (`"Survival"`, or `"Range"`: the test range, removed outside private servers) |
| `LoadoutStall` | lobby part | Opens the loadout menu (E prompt, client-made) |
| `LobbyKiosk` | lobby part | Opens the lobby menu in its `Menu` attribute (`Unlocks`, `Daily`, `Cosmetics`, `Shop`; E prompt, client-made) |
| `LobbySign` | lobby part | A spoke's sign, drawn by the client on its front (-Z): `Title`, optional `Icon` (an Icons kind) and `Note` |
| `LeaderboardBoard` | lobby marker volume | A leaderboard board, built by the client inside it with its front (-Z) toward players; its bottom 2 studs above the floor (posts reach down) |
| `LobbySeat` | lobby Seat | A hub seat (LobbyPlay): unseen, no touch sitting; its E prompt (client-made) sits the local player (`Seat:Sit`), hidden while it's taken or you sit. `Kind`: `Campfire`, `Bench` or `Stool` |
| `LobbyBanner` | lobby part | An archway banner's cloth (LobbyWalls): the client draws its `Icon` (an Icons kind) on its front (-Z) |
| `LobbySweeper` | lobby model | A hub goblin, a sweeper (with a `Broom`) or a wanderer (LobbyLife, SweeperRules): the client walks it along its arc by server time and plays the match-style knocks GoblinService starts (GoblinKnock) |
| `EmoteNpc` | lobby model | An emote NPC (LobbyEmoters, EmoteNpcRules): an R15 rig the client poses through its `Seed`'s emote playlist; a tap opens the Shop at its emote. `Title`: a Config.TITLES id shown over it |
| `Spinner` | model or part, both places | Turned on clients (`Shared.Spinner`) round its hub's `SpinAxis` at `SpinRate` rad/s by the clock, so meshing gears stay in step: a model's PrimaryPart (MapKit.spinner: gears, propellers) or the part itself (the lobby's gears, LobbyWorks). With `SpinSwing` (radians) it swings that far each way instead (the lobby clock's pendulum). Still past `SpinReach` studs from the camera (default 400) and in low detail |
| `Slider` | lobby model | A conveyor's load (LobbyWings): its children ride `SlideBy` (a world vector) in `SlideTime` s by the clock and start over, each built `SlidePhase` (0-1) of the way along. Still past `SlideReach` studs from the camera and in low detail |
| `AmbientSound` | lobby part | Plays its `Sound` (Config.SOUNDS) at itself every `GapMin`-`GapMax` s while the camera is within `Reach` |

## Naming
- Modules, components, services, types: PascalCase. Locals and functions: camelCase. Constants: UPPER_SNAKE.
- Remotes are named for the intent as a verb: `RequestPlaceTower`, not `TowerPlaced`.
- Studio instances that code looks up: PascalCase. Look them up once, at the top of the module.

## Testing
- Automated (Claude): `check.ps1`, plus an MCP playtest whose output shows no errors or warnings from our code.
- Pure logic (math, rules, validation) lives in plain shared modules with no Instance access, so it can be tested through MCP `execute_luau`.
- Testers (`Config.TESTERS`, the owner, everyone in Studio) get cheat mode at the bottom of Settings (TestRules, TestTools): it plays on a throwaway profile copy (`Profiles.useCopy`), so cheat tools can never touch real progress, and a cheated match counts for no one. Studio-only `Debug*` bindables stay for MCP. New progression worth testing on a phone gets a TestRules tool.
- For each remote, test the rejection cases (bad type, out of range, spam, no permission) through MCP before calling it done.

## Needs the user's playtest 🎮
Game feel, controls, camera, visuals, UI readability, difficulty and balance, fun, multiplayer behavior (Studio test server with 2+ players), and mobile/gamepad input.

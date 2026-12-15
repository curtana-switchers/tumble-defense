# Tumble Defense

Roblox game. Code rules: [ROBLOX.md](ROBLOX.md). Concept: [DESIGN.md](DESIGN.md). Plan + versioning: [ROADMAP.md](ROADMAP.md). Studio-only state: [STUDIO_STATE.md](STUDIO_STATE.md).

## Workflow
- User gives ideas and playtests. Claude owns code, structure, logic and automated testing.
- One roadmap task per chat. Start from the next open task in ROADMAP.md; read only the files that task needs.
- Ask before big decisions (architecture, data model, new dependency, anything hard to undo). Give options with a recommendation, one reason for and one reason against.
- Finishing a task: `check.ps1` prints CHECK OK, MCP playtest output has no errors, tick it and move its line from ROADMAP.md to the end of `roadmap_completed/M<n>.md`, bump `src/shared/Version.luau`, commit. Stop at 🎮 checkpoints for the user's playtest.
- Minimal tokens: short docs, link instead of repeating, no re-reading files you don't need, concise replies.
- Files are the source of truth. Anything that can only live in Studio goes in STUDIO_STATE.md.
- Public GitHub repo (portfolio). Commit per task; tag `v<version>` after each verified milestone. Never commit secrets: `scripts/.opencloud-key` and `.mcp.json` stay gitignored.
- Project-level config only: no global/user config, no skills.

## Commands
- Check: `powershell -ExecutionPolicy Bypass -File scripts/check.ps1` (types per place, lint, format).
- Format: `stylua src`
- Sync: `rojo serve lobby.project.json` (port 34872) and/or `rojo serve match.project.json` (port 34873) in the background; the user clicks Connect in that place's Rojo plugin.
- Rebuild places: `rojo build lobby.project.json -o Lobby.rbxl`, `rojo build match.project.json -o Match.rbxl`. Overwrites Studio-only state, so check STUDIO_STATE.md first.

## Studio MCP
- Target the studio named `Match.rbxl` or `Lobby.rbxl` (`list_roblox_studios`). Most tests run in the match place.
- `execute_luau` gets fresh copies of modules, so it cannot reach a running service's state; read attributes or fire remotes instead. In Edit mode it can return a stale cached module after a sync, so run pure-logic tests in a playtest.
- Edit scripts as files only; Rojo syncs them. Use MCP to read the tree/output, run playtests, and make Studio-only changes (record them).
- Right after starting a playtest, free the user's mouse first: Client `game.Players.LocalPlayer:SetAttribute("MouseFreeTest", true)`.
- Always stop a playtest you started.
- Screenshots (`screen_capture`) work in a playtest too (2026-11-15): open a menu by setting its ScreenGui Enabled and frame Visible from the Client, then capture. Edit's workspace is empty (the map is built at runtime). For a model look in Edit: require a clone of `Shared` (stale-cache rule), build the model plus a floor and wall near y=20, capture with camera_position/look_at_position, then delete it all. A capture that's uniformly dark grey means Studio's viewport isn't drawing: ask the user to bring the Studio window up, then retry.

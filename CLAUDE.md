# Tumble Defense

Roblox game. Code rules: [ROBLOX.md](ROBLOX.md). Concept: [DESIGN.md](DESIGN.md). Plan + versioning: [ROADMAP.md](ROADMAP.md). Studio-only state: [STUDIO_STATE.md](STUDIO_STATE.md).

## Workflow
- User gives ideas and playtests. Claude owns code, structure, logic and automated testing.
- One roadmap task per chat. Start from the next open task in ROADMAP.md; read only the files that task needs.
- Ask before big decisions (architecture, data model, new dependency, anything hard to undo). Give options with a recommendation, one reason for and one reason against.
- Finishing a task: `check.ps1` prints CHECK OK, MCP playtest output has no errors, tick it in ROADMAP.md, bump `src/shared/Version.luau`, commit. Stop at 🎮 checkpoints for the user's playtest.
- Minimal tokens: short docs, link instead of repeating, no re-reading files you don't need, concise replies.
- Files are the source of truth. Anything that can only live in Studio goes in STUDIO_STATE.md.
- Local git only; never add a remote. Commit per task; tag `v<version>` after each verified milestone.
- Project-level config only: no global/user config, no skills.

## Commands
- Check: `powershell -ExecutionPolicy Bypass -File scripts/check.ps1` (types, lint, format).
- Format: `stylua src`
- Sync: `rojo serve` in the background; the user clicks Connect in Studio's Rojo plugin.
- Rebuild place: `rojo build -o TumbleDefense.rbxl`. Overwrites Studio-only state, so check STUDIO_STATE.md first.

## Studio MCP
- Target the studio named `TumbleDefense.rbxl` (`list_roblox_studios`).
- Edit scripts as files only; Rojo syncs them. Use MCP to read the tree/output, run playtests, and make Studio-only changes (record them).
- Always stop a playtest you started.

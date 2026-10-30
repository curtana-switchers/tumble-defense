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
| Working place | `TumbleDefense.rbxl` (local, git-ignored) | `rojo build -o TumbleDefense.rbxl` |
| Published to Roblox | No | — |

## Studio-authored content
_Terrain, lighting, imported meshes, packages, game settings and the like. List each item with where it lives and how to recreate it._

None yet. Maps are files in `maps/` (see ROBLOX.md, Maps). After `default.project.json` adds a new service (e.g. ServerStorage), reconnect the Rojo plugin; it cannot add services mid-session.

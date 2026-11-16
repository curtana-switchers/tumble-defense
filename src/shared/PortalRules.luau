--!strict
-- Enemy portals (user 2026-11-16): a rift at every enemy spawn that enemies come through. The server places a marker
-- (MapService.addPortals); clients draw it (match client Components.EnemyPortal, PortalLook). A thin tear in the
-- build phase, open in combat, hidden until its lane opens.
local PortalRules = {}

-- The marker's tag (the client component's name).
PortalRules.TAG = "EnemyPortal"
PortalRules.ATTR = table.freeze({
	-- Its spawn's index (MapService.getSpawns order), for MatchRules.ATTR.OpenLanes.
	Spawn = "PortalSpawn",
	-- How tall and how wide (half) the open rift is: the space at the spawn allows up to HEIGHT and HALF_WIDTH.
	Height = "PortalHeight",
	HalfWidth = "PortalHalfWidth",
})

PortalRules.HEIGHT = 14
-- About ENEMY_LANE_HALF_WIDTH: enemies spread across their lane step out of it.
PortalRules.HALF_WIDTH = 6.2
PortalRules.MIN_HEIGHT = 8
PortalRules.MIN_HALF_WIDTH = 3.5
-- Studs behind where its routes start (enemies appear just in front of it).
PortalRules.BACK = 1
-- Room kept above it and beside it (its rim's halo and sparks).
PortalRules.TOP_GAP = 0.8
PortalRules.SIDE_GAP = 1.2

export type State = "Hidden" | "Tear" | "Open"

-- What portal `index` shows: open in combat if its lane is open, else a tear; the next lane's portal shows its tear
-- in the build phase before the wave that opens it (`newLane`); the rest are hidden. The test range's are all open.
function PortalRules.state(index: number, phase: unknown, openLanes: unknown, newLane: unknown, range: unknown): State
	if range == true then
		return "Open"
	end
	local open = if typeof(openLanes) == "number" then openLanes else math.huge
	if index <= open then
		return if phase == "Combat" then "Open" else "Tear"
	end
	if index == open + 1 and newLane == true then
		return "Tear"
	end
	return "Hidden"
end

return PortalRules

--!strict
-- See-only parts (map dressing, Scenery): never collided with, touched, or hit by the game's rays and overlaps, yet
-- they fade see-through like the rest of the map when they block the view (ViewGhost, user 2026-11-16). CanQuery
-- stays on so ViewGhost's lines can hit them; their collision group keeps every other query off: rays and overlaps
-- use the Default group unless told otherwise, and GROUP never collides with Default. A new collision group collides
-- with GROUP unless set not to (`register`).
local PhysicsService = game:GetService("PhysicsService")

local SeeOnly = {}

SeeOnly.GROUP = "SeeOnly"
-- The group ViewGhost's lines cast as: hits Default's parts and GROUP's.
SeeOnly.LINE_GROUP = "ViewLine"

-- Server, before any see-only part is built (groups replicate to clients).
function SeeOnly.register()
	for _, name in { SeeOnly.GROUP, SeeOnly.LINE_GROUP } do
		if not PhysicsService:IsCollisionGroupRegistered(name) then
			PhysicsService:RegisterCollisionGroup(name)
		end
	end
	PhysicsService:CollisionGroupSetCollidable(SeeOnly.GROUP, "Default", false)
end

-- Makes `p` see-only. Where the groups aren't registered (the lobby: no ghosting there) it is left out of every
-- query instead.
function SeeOnly.mark(p: BasePart): BasePart
	p.CanCollide, p.CanTouch = false, false
	if PhysicsService:IsCollisionGroupRegistered(SeeOnly.GROUP) then
		p.CanQuery = true
		p.CollisionGroup = SeeOnly.GROUP
	else
		p.CanQuery = false
	end
	return p
end

-- Makes dressing `p` solid: players bump into it. GROUP never collides with Default (the players' group), so it goes
-- back to Default, where rays and overlaps hit it like a wall (a colliding part is queried whatever its CanQuery)
-- and it fades as walls do.
function SeeOnly.solid(p: BasePart): BasePart
	p.CollisionGroup = "Default"
	p.CanCollide, p.CanQuery, p.CanTouch = true, true, false
	return p
end

return SeeOnly

--!strict
-- Server-trusted player positions. The client owns its character's physics, so the server keeps a shadow
-- position that follows the root part but moves no faster than an honest player can: horizontally at most
-- `speed` (studs/s), upward at most `rise`, downward freely (falling). Teleports and speed hacks leave the
-- shadow behind, and gameplay checks use the shadow.
local MoveRules = {}

-- The shadow at `trusted` after `dt` seconds of following the root part at `actual`.
function MoveRules.follow(trusted: Vector3, actual: Vector3, dt: number, speed: number, rise: number): Vector3
	local offset = actual - trusted
	local flat = Vector3.new(offset.X, 0, offset.Z)
	local step = speed * dt
	if flat.Magnitude > step then
		flat = flat.Unit * step
	end
	local up = math.min(offset.Y, rise * dt)
	return trusted + flat + Vector3.new(0, up, 0)
end

return MoveRules

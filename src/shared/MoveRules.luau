--!strict
-- Server-trusted player positions. The client owns its character's physics, so the server keeps a shadow
-- position that follows the root part but only the way an honest player can move:
-- - sideways at most MOVE_SPEED_SLACK x walk speed, plus a catch-up budget (unused movement, up to
--   MOVE_BURST_TIME seconds of walk speed) so a packet burst after a lag spike still catches up;
-- - upward at most MOVE_RISE_SPEED and no higher than a jump above the last floor it stood on, downward freely;
-- - not through solid parts (`cast`), though it may hop walls up to MOVE_HOP_HEIGHT tall, as a jump would;
-- - with no floor within MOVE_FLOOR_DISTANCE for MOVE_AIR_TIME, it stops rising and sinks at MOVE_FALL_SPEED.
-- When the root part stays over MOVE_SNAP_DISTANCE from the shadow for MOVE_SNAP_TIME, `step` asks the caller to
-- snap the character back (rubber-band). Gameplay checks use the shadow.
local Config = require(script.Parent.Config)

local MoveRules = {}

export type Shadow = { position: Vector3, budget: number, floorY: number, airTime: number, gapTime: number }

-- A ray from `origin` along `direction` against solid parts; returns the hit point or nil.
export type Cast = (origin: Vector3, direction: Vector3) -> Vector3?

function MoveRules.new(position: Vector3): Shadow
	return { position = position, budget = 0, floorY = position.Y, airTime = 0, gapTime = 0 }
end

-- Whether a straight move from `from` to `to` is clear.
local function clear(cast: Cast, from: Vector3, to: Vector3): boolean
	return from == to or cast(from, to - from) == nil
end

-- How far the shadow at `from` gets toward `to`: all the way if clear or hoppable, else to just before the wall.
local function travel(cast: Cast, from: Vector3, to: Vector3): Vector3
	local hit = if from == to then nil else cast(from, to - from)
	if not hit then
		return to
	end
	local lift = Vector3.new(0, Config.MOVE_HOP_HEIGHT, 0)
	local top = Vector3.new(0, math.max(from.Y, to.Y) - from.Y, 0) + lift
	local over = Vector3.new(to.X, from.Y, to.Z) + top
	if clear(cast, from, from + top) and clear(cast, from + top, over) and clear(cast, over, to) then
		return to
	end
	local direction = to - from
	local back = math.min(Config.MOVE_WALL_GAP, (hit - from).Magnitude)
	return hit - direction.Unit * back
end

-- Moves `shadow` after `dt` seconds of following the root part at `actual`, for a player walking at
-- `walkSpeed`. Returns true when the character should snap back to the shadow.
function MoveRules.step(shadow: Shadow, actual: Vector3, dt: number, walkSpeed: number, cast: Cast): boolean
	local from = shadow.position
	local offset = actual - from

	local flat = Vector3.new(offset.X, 0, offset.Z)
	local allowance = walkSpeed * Config.MOVE_SPEED_SLACK * dt
	local distance = flat.Magnitude
	if distance <= allowance then
		shadow.budget = math.min(shadow.budget + allowance - distance, walkSpeed * Config.MOVE_BURST_TIME)
	else
		local extra = math.min(distance - allowance, shadow.budget)
		shadow.budget -= extra
		flat = flat.Unit * (allowance + extra)
	end

	local floor = cast(from, Vector3.new(0, -Config.MOVE_FLOOR_DISTANCE, 0))
	if floor then
		shadow.floorY = floor.Y
		shadow.airTime = 0
	else
		shadow.airTime += dt
	end
	local up
	if shadow.airTime > Config.MOVE_AIR_TIME then
		up = math.min(offset.Y, -Config.MOVE_FALL_SPEED * dt)
	else
		local top = shadow.floorY + Config.MOVE_FLOOR_DISTANCE + Config.MOVE_HOP_HEIGHT
		up = math.min(offset.Y, Config.MOVE_RISE_SPEED * dt, math.max(top - from.Y, 0))
	end

	shadow.position = travel(cast, from, from + flat + Vector3.new(0, up, 0))

	if (actual - shadow.position).Magnitude > Config.MOVE_SNAP_DISTANCE then
		shadow.gapTime += dt
	else
		shadow.gapTime = 0
	end
	if shadow.gapTime >= Config.MOVE_SNAP_TIME then
		shadow.gapTime = 0
		shadow.budget = 0
		local gap = actual - shadow.position
		local above = gap.Y > 0 and gap.Y <= Config.MOVE_REJOIN_RISE
		local standing = cast(actual, Vector3.new(0, -Config.MOVE_FLOOR_DISTANCE, 0))
		if above and standing and Vector3.new(gap.X, 0, gap.Z).Magnitude <= Config.MOVE_SNAP_DISTANCE then
			shadow.position, shadow.floorY, shadow.airTime = actual, standing.Y, 0
			return false
		end
		return true
	end
	return false
end

return MoveRules

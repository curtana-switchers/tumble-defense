--!strict
-- How often a client redraws a moving, posed model (enemies, gnomes, shopkeepers), from where it is to the camera
-- (Config.ENEMY_*_ANIM_*; the distances halved in low detail, Detail). Posing: every frame when near, every
-- ENEMY_MID_ANIM_INTERVAL up to ENEMY_FAR_ANIM_DISTANCE, else every ENEMY_FAR_ANIM_INTERVAL; not off-screen. Moving
-- (the performance pass, 0.10.35.0): every frame, but every ENEMY_FAR_ANIM_INTERVAL off-screen or, in low detail,
-- past ENEMY_FAR_ANIM_DISTANCE.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Detail = require(ReplicatedStorage.Shared.Detail)

local ViewRate = {}

-- True when a body of `radius` around `center` may be in view (with room for swinging limbs).
function ViewRate.inView(camera: Camera, center: Vector3, radius: number): boolean
	local point = camera:WorldToViewportPoint(center)
	if point.Z < -radius * 2 then
		return false
	end
	local size = camera.ViewportSize
	local scale = size.Y / (2 * math.tan(math.rad(camera.FieldOfView) / 2) * math.max(point.Z, 1))
	local margin = radius * 2 * scale
	return point.X > -margin and point.X < size.X + margin and point.Y > -margin and point.Y < size.Y + margin
end

local function reach(): number
	return if Detail.low() then 0.5 else 1
end

-- Seconds between poses of one `away` studs from the camera (in view).
function ViewRate.pose(away: number): number
	return if away < Config.ENEMY_NEAR_ANIM_DISTANCE * reach()
		then 0
		elseif away < Config.ENEMY_FAR_ANIM_DISTANCE * reach() then Config.ENEMY_MID_ANIM_INTERVAL
		else Config.ENEMY_FAR_ANIM_INTERVAL
end

-- Seconds between moves of one `away` studs from the camera, `seen` or not.
function ViewRate.move(seen: boolean, away: number): number
	return if not seen or Detail.low() and away >= Config.ENEMY_FAR_ANIM_DISTANCE * reach()
		then Config.ENEMY_FAR_ANIM_INTERVAL
		else 0
end

return ViewRate

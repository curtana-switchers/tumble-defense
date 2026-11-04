--!strict
-- Shows the Core as a glowing crystal: stood on a corner, it floats above its pedestal, slowly spins and bobs,
-- and lights the area around it. It also shows the Core's HP: it darkens toward DAMAGED_COLOR as HP drops and
-- flashes white, swells and flares its light on each hit. Reads CoreHp/CoreMaxHp from MatchState
-- (MatchRules.ATTR). Wears the Core skin in CoreSkin (CosmeticRules), its colour, material and particles, else the map's.
-- Local to this client; the server's part stays where the map puts it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CosmeticRules = require(ReplicatedStorage.Shared.CosmeticRules)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Skins = require(ReplicatedStorage.Shared.Skins)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local Types = require(ReplicatedStorage.Shared.Types)

local ATTR = MatchRules.ATTR
local DAMAGED_COLOR = Color3.fromRGB(70, 20, 20)
local HIT_TIME = 0.3
-- How much bigger the Core gets at the start of a hit.
local HIT_SWELL = 0.15
local SPIN_SPEED = math.rad(25) -- per second, around the vertical
local BOB_HEIGHT = 0.6
local BOB_PERIOD = 3.5
-- Gap between the crystal's lowest corner and the part's resting bottom at the low point of the bob.
local FLOAT_GAP = 0.6
-- Turns the cube so one body diagonal points straight up.
local TILT = CFrame.Angles(0, 0, math.atan(1 / math.sqrt(2))) * CFrame.Angles(-math.pi / 4, 0, 0)
local LIGHT_RANGE = 18
local LIGHT_BRIGHTNESS = 1.5
local HIT_BRIGHTNESS = 5
-- A Core skin's particles are this much bigger and denser than a trap's (Skins.emitter).
local CORE_PARTICLES = 2.5

return function(instance: Instance): Types.Cleanup
	if not instance:IsA("BasePart") then
		return function() end
	end
	local core = instance
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
	local mapColor, mapMaterial = core.Color, core.Material
	local fullColor = mapColor
	local fullSize = core.Size
	local fullCFrame = core.CFrame
	local restY = fullCFrame.Position.Y - fullSize.Y / 2
	local lastHp = state:GetAttribute(ATTR.CoreHp)
	local hitAt = -math.huge

	local light = Instance.new("PointLight")
	light.Range = LIGHT_RANGE
	light.Shadows = false
	light.Parent = core

	local function healthColor(): Color3
		local hp, maxHp = state:GetAttribute(ATTR.CoreHp), state:GetAttribute(ATTR.CoreMaxHp)
		if typeof(hp) ~= "number" or typeof(maxHp) ~= "number" or maxHp <= 0 then
			return fullColor
		end
		return DAMAGED_COLOR:Lerp(fullColor, math.clamp(hp / maxHp, 0, 1))
	end

	-- The skin's particles (Config.SKIN_PARTICLES), if it has any.
	local particles: ParticleEmitter? = nil
	local function dress()
		local cosmetic = CosmeticRules.get(state:GetAttribute(ATTR.CoreSkin))
		local look = cosmetic and cosmetic.core
		fullColor = if look then look.color else mapColor
		core.Material = if look then look.material else mapMaterial
		if particles then
			particles:Destroy()
		end
		particles = Skins.emitter(core, cosmetic and cosmetic.particle, CORE_PARTICLES)
	end
	dress()
	local skinChanged = state:GetAttributeChangedSignal(ATTR.CoreSkin):Connect(dress)

	local hpChanged = state:GetAttributeChangedSignal(ATTR.CoreHp):Connect(function()
		local hp = state:GetAttribute(ATTR.CoreHp)
		if typeof(hp) == "number" and typeof(lastHp) == "number" and hp < lastHp then
			hitAt = os.clock()
			Sounds.play("CoreHit", core.Position)
		end
		lastHp = hp
	end)
	local render = RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local hit = 1 - math.clamp((now - hitAt) / HIT_TIME, 0, 1)
		local color = healthColor():Lerp(Color3.new(1, 1, 1), hit)
		local size = fullSize * (1 + HIT_SWELL * hit)
		-- Half the body diagonal: how far the lowest corner hangs below the centre.
		local hang = size.Magnitude / 2
		local bob = BOB_HEIGHT * (1 + math.sin(now * 2 * math.pi / BOB_PERIOD)) / 2
		core.Color = color
		core.Size = size
		core.CFrame = CFrame.new(fullCFrame.Position.X, restY + FLOAT_GAP + hang + bob, fullCFrame.Position.Z)
			* CFrame.Angles(0, now * SPIN_SPEED, 0)
			* TILT
		light.Color = color
		light.Brightness = LIGHT_BRIGHTNESS + (HIT_BRIGHTNESS - LIGHT_BRIGHTNESS) * hit
	end)

	return function()
		hpChanged:Disconnect()
		skinChanged:Disconnect()
		render:Disconnect()
		light:Destroy()
		if particles then
			particles:Destroy()
		end
		core.Color = mapColor
		core.Material = mapMaterial
		core.Size = fullSize
		core.CFrame = fullCFrame
	end
end

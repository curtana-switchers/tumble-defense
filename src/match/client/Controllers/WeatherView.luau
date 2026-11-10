--!strict
-- Weather round the camera (0.5.14.2): rain streaks or snowflakes for the match's variant (Workspace MapWeather,
-- VariantRules), falling from a square of invisible emitter tiles that follows the camera, snapped to a world grid.
-- Each tile looks at the arena once for where it stands (down from the sky at its middle and corners): with a roof
-- over any of them, it stays off, so no rain falls indoors; otherwise its drops live only as long as the shortest fall
-- to whatever is under it, so they stop on roofs and floors. Local only and look only; half as many in low detail
-- (Detail). Both use the built-in soft smoke puff: rain stretched along its fall into streaks, snow as flakes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Detail = require(ReplicatedStorage.Shared.Detail)
local VariantRules = require(ReplicatedStorage.Shared.VariantRules)

local V = Config.MAP_VARIANTS
-- Tiles per side of the square, a tile's width, and the steps the emitters' height snaps to, in studs.
local TILES = 7
local TILE = 10
local HEIGHT_STEP = 6
-- How far up a roof is looked for, and how many invisible parts (markers, volumes) a look passes through.
local SKY = 300
local PASSES = 8

local WeatherView = {}

type Tile = { part: BasePart, emitter: ParticleEmitter, at: Vector3? }
-- What a spot's look found: its drops' lifetime, 0 under a roof.
local looks: { [Vector3]: number } = {}
local tiles: { Tile } = {}
local rate = 0
local current = ""
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include

local function clear()
	for _, tile in tiles do
		tile.part:Destroy()
	end
	table.clear(tiles)
	table.clear(looks)
	current = ""
end

local function newEmitter(weather: string, fall: { rate: number, area: number, height: number, speed: number }): Tile
	local part = Instance.new("Part")
	part.Name = "Weather"
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(TILE, 1, TILE)
	local p = Instance.new("ParticleEmitter")
	p.EmissionDirection = Enum.NormalId.Bottom
	p.Shape = Enum.ParticleEmitterShape.Box
	p.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	p.Speed = NumberRange.new(fall.speed * 0.9, fall.speed * 1.1)
	p.LightInfluence = 1
	p.Enabled = false
	if weather == "Rain" then
		p.Texture = "rbxasset://textures/particles/smoke_main.dds"
		p.Orientation = Enum.ParticleOrientation.VelocityParallel
		p.Size = NumberSequence.new(0.32)
		p.Squash = NumberSequence.new(-3) -- stretched along the fall into a streak
		p.Color = ColorSequence.new(Color3.fromRGB(170, 186, 208))
		p.Transparency = NumberSequence.new(0.2)
		p.Acceleration = Vector3.new(4, 0, 2)
	else
		p.Texture = "rbxasset://textures/particles/smoke_main.dds"
		p.Size = NumberSequence.new(0.35)
		p.Color = ColorSequence.new(Color3.new(1, 1, 1))
		p.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.1, 0.15),
			NumberSequenceKeypoint.new(0.9, 0.15),
			NumberSequenceKeypoint.new(1, 1),
		})
		p.SpreadAngle = Vector2.new(25, 25)
		p.Acceleration = Vector3.new(1.2, 0, 0.6)
		p.RotSpeed = NumberRange.new(-40, 40)
	end
	p.Parent = part
	part.Parent = workspace
	return { part = part, emitter = p, at = nil }
end

local function make(weather: string)
	if weather == current then
		return
	end
	clear()
	current = weather
	local fall = if weather == "Rain" then V.rain elseif weather == "Snow" then V.snowfall else nil
	if not fall then
		return
	end
	rate = fall.rate / (TILES * TILES)
	for _ = 1, TILES * TILES do
		table.insert(tiles, newEmitter(weather, fall))
	end
end

-- The first visible arena part along the ray from `origin`, as how far along it is, or nil.
local function hit(origin: Vector3, direction: Vector3): number?
	local from = origin
	for _ = 1, PASSES do
		local result = workspace:Raycast(from, origin + direction - from, params)
		if not result then
			return nil
		end
		if result.Instance.Transparency < 1 then
			return (result.Position - origin).Magnitude
		end
		from = result.Position + direction.Unit * 0.05
	end
	return nil
end

-- Where a tile looks from: its middle and near each corner, so a tile half under a roof's edge counts the roof.
local SPOTS = {
	Vector3.zero,
	Vector3.new(-0.45, 0, -0.45) * TILE,
	Vector3.new(0.45, 0, -0.45) * TILE,
	Vector3.new(-0.45, 0, 0.45) * TILE,
	Vector3.new(0.45, 0, 0.45) * TILE,
}

-- The lifetime of drops from a tile at `at`: 0 when any of its spots has something over the tile's bottom, else the
-- shortest fall under it, at the fastest drop speed, so drops never pass a roof below the tile. Each spot looks down
-- from the sky: a look up from the tile would miss a roof the tile sits in (the steps can land on a ceiling).
local function look(at: Vector3, fall: { height: number, speed: number }): number
	local known = looks[at]
	if known then
		return known
	end
	local reach = fall.height * 1.15
	local found = math.huge
	for _, offset in SPOTS do
		local sky = at + offset + Vector3.new(0, SKY, 0)
		local distance = hit(sky, Vector3.new(0, -(SKY + reach), 0))
		local landY = if distance then sky.Y - distance else nil
		if landY and landY > at.Y - 1 then
			found = 0
			break
		end
		local drop = if landY then at.Y + 0.5 - landY else reach
		found = math.min(found, drop / (fall.speed * 1.1))
	end
	looks[at] = found
	return found
end

function WeatherView.start()
	local function update()
		make(VariantRules.read(workspace).weather)
	end
	workspace:GetAttributeChangedSignal(VariantRules.ATTR.weather):Connect(update)
	update()
	RunService.RenderStepped:Connect(function()
		local camera = workspace.CurrentCamera
		-- The arena is what the tiles look at, so wait for it.
		local arenas = workspace:FindFirstChild("Arenas")
		if #tiles == 0 or not camera or not arenas or #arenas:GetChildren() == 0 then
			return
		end
		params.FilterDescendantsInstances = { arenas }
		local fall = if current == "Rain" then V.rain else V.snowfall
		local camAt = camera.CFrame.Position
		local x = math.round(camAt.X / TILE) * TILE
		local y = math.round((camAt.Y + fall.height * 0.6) / HEIGHT_STEP) * HEIGHT_STEP
		local z = math.round(camAt.Z / TILE) * TILE
		local half = (TILES - 1) / 2
		local now = if Detail.low() then rate / 2 else rate
		for i = 0, TILES - 1 do
			for j = 0, TILES - 1 do
				local tile = tiles[i * TILES + j + 1]
				local at = Vector3.new(x + (i - half) * TILE, y, z + (j - half) * TILE)
				if tile.at ~= at then
					tile.at = at
					tile.part.CFrame = CFrame.new(at)
					local life = look(at, fall)
					tile.emitter.Enabled = life > 0
					if life > 0 then
						tile.emitter.Lifetime = NumberRange.new(life)
					end
				end
				if tile.emitter.Rate ~= now then
					tile.emitter.Rate = now
				end
			end
		end
	end)
end

return WeatherView

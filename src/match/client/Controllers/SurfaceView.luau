--!strict
-- Draws floor-cell surfaces from ReplicatedStorage.Surfaces' attributes (SurfaceRules): one thin tile per cell,
-- colored and textured by its surface, with rising particles for some. Tiles fade in, fade out as they run out
-- and burst when a combo changes them; named combos pop their name.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Effects = require(ReplicatedStorage.Shared.Effects)
local MatchClock = require(ReplicatedStorage.Shared.MatchClock)
local SurfaceRules = require(ReplicatedStorage.Shared.SurfaceRules)
local Types = require(ReplicatedStorage.Shared.Types)

local TILE_INSET = 0.2 -- studs left bare at each tile edge
local TILE_HEIGHT = 0.1
local TILE_LIFT = 0.03 -- above the floor, so tiles never z-fight it
local FADE_IN = 0.2
-- At most one combo name pop per this many seconds, so a spreading combo shows its name once.
local COMBO_POP_GAP = 1

type Tile = { part: Part, emitter: ParticleEmitter, kind: Types.SurfaceKind, expires: number, shownAt: number }

local SurfaceView = {}

function SurfaceView.start()
	local source = ReplicatedStorage:WaitForChild(SurfaceRules.FOLDER)
	local visuals = Instance.new("Folder")
	visuals.Name = "SurfaceVisuals"
	visuals.Parent = workspace

	local floors: { Types.Floor } = {}
	local i = 1
	while true do
		local cframe = source:GetAttribute(SurfaceRules.floorAttr(i))
		local size = source:GetAttribute(SurfaceRules.floorSizeAttr(i))
		if typeof(cframe) ~= "CFrame" or typeof(size) ~= "Vector3" then
			break
		end
		table.insert(floors, { cframe = cframe, size = size })
		i += 1
	end

	local tiles: { [string]: Tile } = {}
	local lastComboPop = 0

	local function newTile(cell: Types.Cell): Tile
		local part = Instance.new("Part")
		part.Name = SurfaceRules.key(cell)
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Size =
			Vector3.new(Config.GRID_CELL_SIZE - TILE_INSET * 2, TILE_HEIGHT, Config.GRID_CELL_SIZE - TILE_INSET * 2)
		part.CFrame = SurfaceRules.center(floors, cell) * CFrame.new(0, TILE_HEIGHT / 2 + TILE_LIFT, 0)
		part.Transparency = 1
		local emitter = Instance.new("ParticleEmitter")
		emitter.Lifetime = NumberRange.new(0.6, 1.2)
		emitter.Speed = NumberRange.new(2, 4)
		emitter.SpreadAngle = Vector2.new(15, 15)
		emitter.EmissionDirection = Enum.NormalId.Top
		emitter.LightEmission = 0.3
		emitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.5),
			NumberSequenceKeypoint.new(1, 0),
		})
		emitter.Transparency = NumberSequence.new(0.3, 1)
		emitter.Parent = part
		part.Parent = visuals
		return { part = part, emitter = emitter, kind = "", expires = 0, shownAt = os.clock() }
	end

	local function look(tile: Tile)
		local stats = Config.SURFACES[tile.kind]
		tile.part.Color = stats.color
		tile.part.Material = stats.material
		tile.emitter.Rate = stats.particles
		tile.emitter.Color = ColorSequence.new(stats.color)
	end

	local function onCell(name: string)
		local cell = SurfaceRules.parseAttr(name)
		if not cell or not floors[cell.floor] then
			return
		end
		local key = SurfaceRules.key(cell)
		local kind, expires = SurfaceRules.decode(source:GetAttribute(name))
		local tile = tiles[key]
		if not kind then
			if tile then
				tile.part:Destroy()
				tiles[key] = nil
			end
			return
		end
		if not tile then
			tile = newTile(cell)
			tiles[key] = tile
		elseif tile.kind ~= kind then
			local stats = Config.SURFACES[kind]
			local combo: Types.SurfaceCombo? = nil
			for _, entry in Config.SURFACE_COMBOS do
				if entry.surface == tile.kind and entry.becomes == kind then
					combo = entry
					break
				end
			end
			if combo then
				local position = tile.part.Position
				Effects.burst(position, stats.color, 10, 10, 0.6)
				if combo.displayName and os.clock() - lastComboPop >= COMBO_POP_GAP then
					lastComboPop = os.clock()
					Effects.popText(position + Vector3.new(0, 2, 0), combo.displayName, stats.color, true)
				end
			end
		end
		tile.kind, tile.expires = kind, expires
		look(tile)
	end

	for name in source:GetAttributes() do
		onCell(name)
	end
	source.AttributeChanged:Connect(onCell)

	RunService.RenderStepped:Connect(function()
		local time = MatchClock.now()
		local clock = os.clock()
		for _, tile in tiles do
			local base = Config.SURFACES[tile.kind].transparency
			local shown = math.min(SurfaceRules.fade(tile.expires, time), (clock - tile.shownAt) / FADE_IN, 1)
			local transparency = 1 - (1 - base) * shown
			if math.abs(tile.part.Transparency - transparency) > 0.005 then
				tile.part.Transparency = transparency
			end
		end
	end)
end

return SurfaceView

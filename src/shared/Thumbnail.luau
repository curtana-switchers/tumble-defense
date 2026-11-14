--!strict
-- Client only, used by both places: the photo booth. A ViewportFrame showing a trap's or weapon's real model
-- (DefenseModel, WeaponModel), so icons always match what's built. A trap is shown on its first surface (a floor
-- trap from above the front, a wall trap sticking out of the wall at the camera, a ceiling trap from a little below), a
-- weapon side on, pointing up and right; Unarmed (no held model) as a pair of blocky Roblox fists raised in a
-- guard, knuckles to the camera. Each model is built once and cloned per view; the camera is fitted to its bounds.
-- `has` says which ids have a model. `show` takes a skin (Skins) to show it in.
local BuildRules = require(script.Parent.BuildRules)
local Config = require(script.Parent.Config)
local DefenseModel = require(script.Parent.DefenseModel)
local WeaponModel = require(script.Parent.WeaponModel)
local WeaponRules = require(script.Parent.WeaponRules)

-- The camera's field of view, how much of it the model's bounding sphere fills, and the way it looks from per
-- surface (weapons look from WEAPON_VIEW).
local FOV = 30
local FILL = 1.15
local VIEWS: { [string]: Vector3 } = {
	Floor = Vector3.new(0.55, 0.6, -1).Unit,
	Wall = Vector3.new(0.5, 0.35, -1).Unit,
	Ceiling = Vector3.new(0.55, -0.2, -1).Unit,
}
local WEAPON_VIEW = Vector3.new(1, 0.25, 0.15).Unit
-- How a floor-built trap turns to show its surface: a wall trap's +Y toward the camera with its top (-Z) up, as
-- placed (BuildRules.placedRotation), a ceiling trap's down.
local TURNS: { [string]: CFrame } = {
	Floor = CFrame.identity,
	Wall = CFrame.Angles(-math.pi / 2, 0, 0) * CFrame.Angles(0, math.pi, 0),
	Ceiling = CFrame.Angles(0, 0, math.pi),
}
-- A weapon tilts up this far from pointing right.
local WEAPON_TILT = math.rad(40)
-- Fists: the classic yellow skin and blue sleeves, the darker shade of the creases between fingers, each fist's
-- distance from the middle and lean in, and the view from the front, a little above and to the right.
local SKIN = Color3.fromRGB(245, 205, 48)
local SLEEVE = Color3.fromRGB(13, 105, 172)
local CREASE = Color3.fromRGB(176, 132, 22)
local FIST_APART = 0.85
local FIST_LEAN = math.rad(10)
local FIST_VIEW = Vector3.new(0.3, 0.25, -1).Unit

type Built = { model: Model, camera: CFrame }

local Thumbnail = {}

local built: { [string]: Built } = {}
-- Ids already found to have no model.
local missing: { [string]: true } = {}

-- A floor trap's model, centred on the origin's floor, turned to its surface.
local function buildDefense(id: string, skin: string?): Model
	local stats = Config.DEFENSES[id]
	local width = stats.size * Config.GRID_CELL_SIZE
	local grid = BuildRules.newGrid(CFrame.new(0, -0.5, 0), Vector3.new(width, 1, width))
	local cframe, size = BuildRules.bodyOf(grid, stats, 0, 0, 0)
	local model = DefenseModel.build(id, stats, cframe, size, nil, skin)
	local turn = TURNS[stats.surfaces[1]] or CFrame.identity
	model:PivotTo(turn * model:GetPivot())
	return model
end

-- A weapon's parts where their welds hold them, in a Model; nil for one without parts (fists).
local function buildWeapon(id: string, skin: string?): Model?
	local tool = WeaponModel.build(Config.WEAPONS[id], skin)
	local handle = tool:FindFirstChild("Handle")
	if not (handle and handle:IsA("BasePart")) then
		tool:Destroy()
		return nil
	end
	local model = Instance.new("Model")
	local tilt = CFrame.Angles(WEAPON_TILT, 0, 0)
	handle.CFrame = tilt
	-- Each part where its weld holds it to its Part0, once that part is placed: welds chain (the Flail's spikes on
	-- its ball, not its handle).
	local placed: { [BasePart]: true } = { [handle] = true }
	local waiting: { { part: BasePart, weld: Weld } } = {}
	for _, part in tool:GetDescendants() do
		local weld = part:FindFirstChild("Weld")
		if part:IsA("BasePart") and weld and weld:IsA("Weld") and weld.Part0 then
			table.insert(waiting, { part = part, weld = weld })
		end
	end
	local progress = true
	while #waiting > 0 and progress do
		progress = false
		for i = #waiting, 1, -1 do
			local entry = waiting[i]
			local base = entry.weld.Part0 :: BasePart
			if placed[base] then
				entry.part.CFrame = base.CFrame * entry.weld.C0 * entry.weld.C1:Inverse()
				placed[entry.part] = true
				table.remove(waiting, i)
				progress = true
			end
		end
	end
	for _, child in tool:GetChildren() do
		child.Parent = model
	end
	tool:Destroy()
	return model
end

local function block(model: Model, name: string, size: Vector3, cframe: CFrame, color: Color3)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = model
end

-- Two blocky fists on short arms in sleeves: a crease under the knuckles and between the fingers, and the thumb
-- folded across the front. No two parts share a face plane: the arm stops inside the fist and the sleeve, the
-- thumb and creases stand out of the fist's front.
local function buildFists(): Model
	local model = Instance.new("Model")
	for _, side in { -1, 1 } do
		local at = CFrame.new(side * FIST_APART, 0, 0) * CFrame.Angles(0, 0, side * FIST_LEAN)
		block(model, "Arm", Vector3.new(0.9, 1, 0.9), at * CFrame.new(0, -0.9, 0), SKIN)
		block(model, "Sleeve", Vector3.new(1.04, 0.8, 1.04), at * CFrame.new(0, -1.6, 0), SLEEVE)
		block(model, "Fist", Vector3.new(1.1, 1, 1.1), at, SKIN)
		block(model, "Knuckles", Vector3.new(1, 0.07, 0.06), at * CFrame.new(0, 0.12, -0.56), CREASE)
		for _, x in { -0.25, 0, 0.25 } do
			block(model, "Crease", Vector3.new(0.05, 0.3, 0.05), at * CFrame.new(x, 0.3, -0.56), CREASE)
		end
		block(model, "Thumb", Vector3.new(0.62, 0.26, 0.3), at * CFrame.new(-side * 0.14, -0.22, -0.64), SKIN)
	end
	return model
end

-- A camera looking at `model` from `view` (a unit direction), its bounding sphere filling the picture.
local function cameraFor(model: Model, view: Vector3): CFrame
	local bounds, size = model:GetBoundingBox()
	local distance = size.Magnitude / 2 / (math.sin(math.rad(FOV / 2)) * FILL)
	return CFrame.lookAt(bounds.Position + view * distance, bounds.Position)
end

local function get(id: string, skin: string?): Built?
	local key = if skin then `{id}/{skin}` else id
	if built[key] or missing[key] then
		return built[key]
	end
	local model: Model? = nil
	local view = WEAPON_VIEW
	if Config.DEFENSES[id] then
		model = buildDefense(id, skin)
		view = VIEWS[Config.DEFENSES[id].surfaces[1]] or VIEWS.Floor
	elseif Config.WEAPONS[id] and WeaponRules.framework(Config.WEAPONS[id]).model == "Fists" then
		model = buildFists()
		view = FIST_VIEW
	elseif Config.WEAPONS[id] then
		model = buildWeapon(id, skin)
	end
	if not model then
		missing[key] = true
		return nil
	end
	local entry = { model = model, camera = cameraFor(model, view) }
	built[key] = entry
	return entry
end

-- True when item `id` has a model to show.
function Thumbnail.has(id: string?): boolean
	return id ~= nil and get(id) ~= nil
end

-- A clear ViewportFrame in `parent`, lit like the UI's warm wood; place and size it yourself.
function Thumbnail.new(parent: Instance): ViewportFrame
	local view = Instance.new("ViewportFrame")
	view.Name = "Thumbnail"
	view.BackgroundTransparency = 1
	view.Ambient = Color3.fromRGB(165, 155, 145)
	view.LightColor = Color3.fromRGB(255, 244, 228)
	view.LightDirection = Vector3.new(-0.4, -1, 0.6)
	local camera = Instance.new("Camera")
	camera.FieldOfView = FOV
	camera.Parent = view
	view.CurrentCamera = camera
	view.Parent = parent
	return view
end

-- Shows item `id`'s model in `view` (made by `new`), in skin `skin` when given, or nothing for nil or an id
-- without one.
function Thumbnail.show(view: ViewportFrame, id: string?, skin: string?)
	local old = view:FindFirstChild("Shown")
	if old then
		old:Destroy()
	end
	local entry = if id then get(id, skin) else nil
	if not entry then
		return
	end
	local model = entry.model:Clone()
	model.Name = "Shown"
	model.Parent = view
	local camera = view.CurrentCamera
	if camera then
		camera.CFrame = entry.camera
	end
end

-- Shows `model` itself (not a copy) in `view` (made by `new`), seen from `look` (a unit direction from it).
function Thumbnail.showModel(view: ViewportFrame, model: Model, look: Vector3)
	model.Parent = view
	local camera = view.CurrentCamera
	if camera then
		camera.CFrame = cameraFor(model, look)
	end
end

return Thumbnail

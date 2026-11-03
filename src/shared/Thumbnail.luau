--!strict
-- Client only, used by both places: the photo booth. A ViewportFrame showing a trap's or weapon's real model
-- (DefenseModel, WeaponModel), so icons always match what's built. A trap is shown on its first surface (a floor
-- trap from above the front, a wall trap sticking out of the wall at the camera, a ceiling trap from a little below), a
-- weapon side on, pointing up and right. Each model is built once and cloned per view; the camera is fitted to
-- its bounds. Unarmed (no model) shows nothing: `has` says which ids have one.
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
-- How a floor-built trap turns to show its surface: a wall trap's +Y toward the camera, a ceiling trap's down.
local TURNS: { [string]: CFrame } = {
	Floor = CFrame.identity,
	Wall = CFrame.Angles(-math.pi / 2, 0, 0),
	Ceiling = CFrame.Angles(0, 0, math.pi),
}
-- A weapon tilts up this far from pointing right.
local WEAPON_TILT = math.rad(40)

type Built = { model: Model, camera: CFrame }

local Thumbnail = {}

local built: { [string]: Built } = {}
-- Ids already found to have no model.
local missing: { [string]: true } = {}

-- A floor trap's model, centred on the origin's floor, turned to its surface.
local function buildDefense(id: string): Model
	local stats = Config.DEFENSES[id]
	local width = stats.size * Config.GRID_CELL_SIZE
	local grid = BuildRules.newGrid(CFrame.new(0, -0.5, 0), Vector3.new(width, 1, width))
	local cframe, size = BuildRules.bodyOf(grid, stats, 0, 0, 0)
	local model = DefenseModel.build(id, stats, cframe, size)
	local turn = TURNS[stats.surfaces[1]] or CFrame.identity
	model:PivotTo(turn * model:GetPivot())
	return model
end

-- A weapon's parts where their welds hold them, in a Model; nil for one without parts (fists).
local function buildWeapon(id: string): Model?
	local tool = WeaponModel.build(Config.WEAPONS[id])
	local handle = tool:FindFirstChild("Handle")
	if not (handle and handle:IsA("BasePart")) then
		tool:Destroy()
		return nil
	end
	local model = Instance.new("Model")
	local tilt = CFrame.Angles(WEAPON_TILT, 0, 0)
	handle.CFrame = tilt
	for _, part in tool:GetDescendants() do
		local weld = part:FindFirstChild("Weld")
		if part:IsA("BasePart") and weld and weld:IsA("Weld") then
			part.CFrame = tilt * weld.C0 * weld.C1:Inverse()
		end
	end
	for _, child in tool:GetChildren() do
		child.Parent = model
	end
	tool:Destroy()
	return model
end

local function get(id: string): Built?
	if built[id] or missing[id] then
		return built[id]
	end
	local model: Model? = nil
	local view = WEAPON_VIEW
	if Config.DEFENSES[id] then
		model = buildDefense(id)
		view = VIEWS[Config.DEFENSES[id].surfaces[1]] or VIEWS.Floor
	elseif Config.WEAPONS[id] and WeaponRules.framework(Config.WEAPONS[id]).model ~= "Fists" then
		model = buildWeapon(id)
	end
	if not model then
		missing[id] = true
		return nil
	end
	local bounds, size = model:GetBoundingBox()
	local distance = size.Magnitude / 2 / (math.sin(math.rad(FOV / 2)) * FILL)
	local entry = { model = model, camera = CFrame.lookAt(bounds.Position + view * distance, bounds.Position) }
	built[id] = entry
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

-- Shows item `id`'s model in `view` (made by `new`), or nothing for nil or an id without one.
function Thumbnail.show(view: ViewportFrame, id: string?)
	local old = view:FindFirstChild("Shown")
	if old then
		old:Destroy()
	end
	local entry = if id then get(id) else nil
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

return Thumbnail

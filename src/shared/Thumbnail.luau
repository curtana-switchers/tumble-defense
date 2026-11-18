--!strict
-- Client only, used by both places: the photo booth. A ViewportFrame showing a trap's or weapon's real model
-- (DefenseModel, WeaponModel), so icons always match what's built. A trap is shown on its first surface (a floor
-- trap from above the front, a wall trap sticking out of the wall at the camera, a ceiling trap from a little below), a
-- weapon side on, pointing up and right; Unarmed (no held model) as a pair of blocky Roblox fists raised in a
-- guard, knuckles to the camera. Each model is built once and cloned per view; the camera is fitted to its bounds.
-- `has` says which ids have a model. `show` takes a skin (Skins) to show it in.
-- Pictures (user 2026-11-15: menus full of live 3D previews lagged on phones): each id and skin is drawn once into
-- an EditableImage (Picture) in the background, a few milliseconds a frame, and every view of it then shows that
-- picture instead of a live model. Until it's ready a view shows the live model; one that shows on screen is drawn
-- first, then the `eager` ones (the loadout's own forms) even while hidden, others only once they show (the
-- Cosmetics menu's skins). Where pictures can't be made (the Mesh / Image APIs off, the device's image memory full)
-- the views stay live. The Workspace attribute TestLivePreviews (Studio tests) keeps every view live. A view showing
-- its picture has no CurrentCamera, so the empty 3D view under it isn't drawn (performance pass, 0.10.35.0).
local AssetService = game:GetService("AssetService")
local RunService = game:GetService("RunService")

local BuildRules = require(script.Parent.BuildRules)
local Config = require(script.Parent.Config)
local DefenseModel = require(script.Parent.DefenseModel)
local WeaponModel = require(script.Parent.WeaponModel)
local Picture = require(script.Parent.Picture)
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

-- The views' light (`new`), which pictures copy.
local AMBIENT = Color3.fromRGB(165, 155, 145)
local LIGHT_COLOR = Color3.fromRGB(255, 244, 228)
local LIGHT_DIRECTION = Vector3.new(-0.4, -1, 0.6)
local LIGHT: Picture.Light = { ambient = AMBIENT, color = LIGHT_COLOR, direction = LIGHT_DIRECTION }
-- A picture's size in pixels (drawn SUPERSAMPLE times bigger), and the seconds of drawing allowed per frame.
local PICTURE_SIZE = 128
local SUPERSAMPLE = 2
local BUDGET = 0.004
local LIVE_TEST = "TestLivePreviews"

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

-- Pictures made, by key; keys being drawn or waiting, in the order asked; the key each view wants now.
local pictures: { [string]: EditableImage } = {}
type Job = { key: string, entry: Built, eager: boolean, views: { ViewportFrame }, thread: thread? }
local jobs: { Job } = {}
local jobOf: { [string]: Job } = {}
local wanted: { [ViewportFrame]: string } = setmetatable({}, { __mode = "k" }) :: any
-- Set once pictures can't be made here.
local unavailable = false
-- When the drawing running now has to stop for this frame.
local deadline = 0

local function picturesOn(): boolean
	return not unavailable and workspace:GetAttribute(LIVE_TEST) ~= true
end

-- Whether `object` is on screen: it and its ancestors visible, in an enabled screen.
local function showing(object: Instance): boolean
	local at: Instance? = object
	while at do
		if at:IsA("LayerCollector") then
			return at.Enabled
		elseif at:IsA("GuiObject") and not at.Visible then
			return false
		end
		at = at.Parent
	end
	return false
end

-- Shows picture `image` in `view` in place of its live model.
local function showPicture(view: ViewportFrame, image: EditableImage)
	local label = view:FindFirstChild("Picture") :: ImageLabel?
	if not label then
		local made = Instance.new("ImageLabel")
		made.Name = "Picture"
		made.BackgroundTransparency = 1
		made.Size = UDim2.fromScale(1, 1)
		made.ZIndex = view.ZIndex
		made.Parent = view
		label = made
	end
	local shown = label :: ImageLabel
	shown.ImageContent = Content.fromObject(image)
	shown.Visible = true
	view.CurrentCamera = nil :: any
	local old = view:FindFirstChild("Shown")
	if old then
		old:Destroy()
	end
end

-- Asks for the picture of `key` (`entry`'s model) for `view`.
local function request(key: string, entry: Built, view: ViewportFrame, eager: boolean)
	local job = jobOf[key]
	if not job then
		local made: Job = { key = key, entry = entry, eager = eager, views = {} }
		jobOf[key] = made
		table.insert(jobs, made)
		job = made
	end
	local found = job :: Job
	found.eager = found.eager or eager
	table.insert(found.views, view)
end

-- The job to draw next: the one being drawn, else one a view on screen waits for, else an eager one, else none.
local function nextJob(): Job?
	-- Never two at once: each render holds its own big working arrays until it finishes.
	for _, job in jobs do
		if job.thread then
			return job
		end
	end
	local fallback: Job? = nil
	for _, job in jobs do
		for _, view in job.views do
			if wanted[view] == job.key and showing(view) then
				return job
			end
		end
		if job.eager and not fallback then
			fallback = job
		end
	end
	return fallback
end

local function finish(job: Job, pixels: buffer?)
	jobOf[job.key] = nil
	local at = table.find(jobs, job)
	if at then
		table.remove(jobs, at)
	end
	if not pixels then
		return
	end
	local ok, image = pcall(function()
		return AssetService:CreateEditableImage({ Size = Vector2.new(PICTURE_SIZE, PICTURE_SIZE) })
	end)
	if not ok or not image then
		-- The APIs are off, or the device's image memory is full: live views from now on.
		unavailable = true
		table.clear(jobs)
		table.clear(jobOf)
		return
	end
	image:WritePixelsBuffer(Vector2.zero, image.Size, pixels)
	pictures[job.key] = image
	for _, view in job.views do
		if wanted[view] == job.key and view.Parent then
			showPicture(view, image)
		end
	end
end

local function pace()
	if os.clock() > deadline then
		coroutine.yield()
	end
end

-- Draws pictures for up to BUDGET seconds a frame.
local function work()
	if #jobs == 0 or not picturesOn() then
		return
	end
	deadline = os.clock() + BUDGET
	while os.clock() < deadline do
		local job = nextJob()
		if not job then
			return
		end
		if not job.thread then
			local entry = job.entry
			job.thread = coroutine.create(function(): buffer
				return Picture.render(entry.model, entry.camera, FOV, PICTURE_SIZE, SUPERSAMPLE, LIGHT, pace)
			end)
		end
		local thread = job.thread :: thread
		local ok, pixels = coroutine.resume(thread)
		if not ok then
			-- A model the picture can't draw stays live.
			finish(job, nil)
		elseif coroutine.status(thread) == "dead" then
			finish(job, pixels :: buffer)
		end
	end
end
if RunService:IsClient() then
	RunService.Heartbeat:Connect(work)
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
	view.Ambient = AMBIENT
	view.LightColor = LIGHT_COLOR
	view.LightDirection = LIGHT_DIRECTION
	local camera = Instance.new("Camera")
	camera.FieldOfView = FOV
	camera.Parent = view
	view.CurrentCamera = camera
	view.Parent = parent
	return view
end

-- Shows item `id`'s model in `view` (made by `new`), in skin `skin` when given, or nothing for nil or an id
-- without one: its picture once drawn, the live model until then. `eager` draws the picture even while the view is
-- hidden.
function Thumbnail.show(view: ViewportFrame, id: string?, skin: string?, eager: boolean?)
	local old = view:FindFirstChild("Shown")
	if old then
		old:Destroy()
	end
	local label = view:FindFirstChild("Picture") :: ImageLabel?
	if label then
		label.Visible = false
	end
	local entry = if id then get(id, skin) else nil
	if not entry or not id then
		wanted[view] = nil
		return
	end
	local key = if skin then `{id}/{skin}` else id
	wanted[view] = key
	if picturesOn() then
		local image = pictures[key]
		if image then
			showPicture(view, image)
			return
		end
		request(key, entry, view, eager == true)
	end
	local model = entry.model:Clone()
	model.Name = "Shown"
	model.Parent = view
	local camera = view:FindFirstChildOfClass("Camera")
	if camera then
		view.CurrentCamera = camera
		camera.CFrame = entry.camera
	end
end

-- Shows `model` itself (not a copy) in `view` (made by `new`), seen from `look` (a unit direction from it).
function Thumbnail.showModel(view: ViewportFrame, model: Model, look: Vector3)
	model.Parent = view
	local label = view:FindFirstChild("Picture") :: ImageLabel?
	if label then
		label.Visible = false
	end
	local camera = view:FindFirstChildOfClass("Camera")
	if camera then
		view.CurrentCamera = camera
		camera.CFrame = cameraFor(model, look)
	end
end

return Thumbnail

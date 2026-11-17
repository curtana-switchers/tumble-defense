--!strict
-- The daily box's chests and the VIP lounge's DJ booth (user 2026-11-15; Common.DailyBox, DjService), built by
-- LobbyMap. A chest is a Model tagged DailyChest (attribute Box: "Free" or "Vip"; the client's DailyChest adds its
-- prompt, and floats and spins the VIP one) on a plinth outside the model. The booth's desk is tagged DjBooth (the
-- client's DjBooth adds its prompt and spins the disco ball, `DiscoBall`). No two faces share a plane.
local LobbyVip = {}

type Look = { color: Color3, material: Enum.Material }

local function look(hex: string, material: Enum.Material): Look
	return { color = Color3.fromHex(hex), material = material }
end

local WOOD = look("8C5F37", Enum.Material.WoodPlanks)
local WOOD_DARK = look("5E3E24", Enum.Material.Wood)
local BRASS = look("CE9C42", Enum.Material.Metal)
local GOLD = look("E2B84A", Enum.Material.Metal)
local STONE = look("8E8578", Enum.Material.Slate)
local MARBLE = look("F2E6C8", Enum.Material.Marble)
local VELVET = look("6A2C9A", Enum.Material.Fabric)
local DESK = look("2A2430", Enum.Material.SmoothPlastic)
local DECK = look("16141A", Enum.Material.Metal)
local SPEAKER = look("1E1C22", Enum.Material.Fabric)
local CONE = look("3A3842", Enum.Material.Rubber)
local VINYL = look("101012", Enum.Material.SmoothPlastic)
local CHROME = look("D8DCE2", Enum.Material.Foil)

local function neon(hex: string): Look
	return look(hex, Enum.Material.Neon)
end

local function part(parent: Instance, name: string, cframe: CFrame, size: Vector3, style: Look): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cframe
	p.Color, p.Material = style.color, style.material
	p.Parent = parent
	return p
end

-- A cylinder `length` long along `frame`'s X axis, `diameter` across.
local function cylinder(
	parent: Instance,
	name: string,
	frame: CFrame,
	length: number,
	diameter: number,
	style: Look
): BasePart
	local p = part(parent, name, frame, Vector3.new(length, diameter, diameter), style) :: Part
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- An upright disc (a cylinder along Y) with its top at `top` over `frame`.
local function disc(
	parent: Instance,
	name: string,
	frame: CFrame,
	top: number,
	thick: number,
	radius: number,
	style: Look
)
	return cylinder(
		parent,
		name,
		frame * CFrame.new(0, top - thick / 2, 0) * CFrame.Angles(0, 0, math.pi / 2),
		thick,
		2 * radius,
		style
	)
end

-- Box `box`'s chest at `frame` (its -Z, the lock's side, toward the players; Y its floor): a plinth, and on it the
-- chest model (a body, a rounded lid, bands and a lock; the VIP one bigger, velvet and gold with neon gems, floating
-- over a marble and gold plinth).
function LobbyVip.chest(parent: Instance, frame: CFrame, box: "Free" | "Vip"): Model
	local vip = box == "Vip"
	local s = if vip then 1.3 else 1
	local plinthTop = if vip then 1.2 else 0.6
	if vip then
		disc(parent, "ChestPlinth", frame, 0.5, 0.55, 4.4, GOLD)
		disc(parent, "ChestPlinthTop", frame, plinthTop, 0.8, 3.8, MARBLE)
	else
		disc(parent, "ChestPlinth", frame, 0.3, 0.35, 3.8, STONE)
		disc(parent, "ChestPlinthTop", frame, plinthTop, 0.4, 3.3, STONE)
	end
	local model = Instance.new("Model")
	model.Name = if vip then "VipChest" else "DailyChest"
	-- The VIP chest floats (the client bobs and turns it).
	-- (The free one sinks a little into its plinth.)
	local base = frame * CFrame.new(0, plinthTop + (if vip then 1.5 else -0.05), 0)
	local w, h, d = 4 * s, 2.2 * s, 2.6 * s
	local bodyLook = if vip then VELVET else WOOD
	local bandLook = if vip then GOLD else BRASS
	local body = part(model, "Body", base * CFrame.new(0, h / 2, 0), Vector3.new(w, h, d), bodyLook)
	-- The lid: a cylinder along X whose lower half sits inside the body, its ends just inside the body's sides.
	cylinder(model, "Lid", base * CFrame.new(0, h, 0), w - 0.04, d - 0.04, if vip then VELVET else WOOD_DARK)
	for _, x in { -0.3, 0.3 } do
		part(model, "Band", base * CFrame.new(x * w, h / 2, 0), Vector3.new(0.35 * s, h + 0.1, d + 0.1), bandLook)
		-- A hair narrower than the band under it, so their sides don't share a plane.
		cylinder(model, "LidBand", base * CFrame.new(x * w, h, 0), 0.35 * s - 0.03, d + 0.08, bandLook)
	end
	part(
		model,
		"Lock",
		base * CFrame.new(0, h - 0.35 * s, -d / 2 - 0.055),
		Vector3.new(0.7 * s, 0.8 * s, 0.15),
		if vip then neon("FFD24A") else GOLD
	)
	if vip then
		-- Gems half sunk into the lid's front between the bands, a hot pink seam where the lid shuts and a crown
		-- of neon spikes on top.
		local gems = { "FF4FA3", "4FE3FF", "7CFF6B", "FFB13B", "B57BFF" }
		local radius = (d - 0.04) / 2
		local tilt = math.rad(50)
		for index, hex in gems do
			local x = (index - 3) * 0.55
			local ball = part(
				model,
				"Gem",
				base * CFrame.new(x, h + radius * math.cos(tilt), -radius * math.sin(tilt)),
				Vector3.new(0.5, 0.5, 0.5),
				neon(hex)
			) :: Part
			ball.Shape = Enum.PartType.Ball
		end
		part(model, "Seam", base * CFrame.new(0, h - 0.1, 0), Vector3.new(w + 0.08, 0.16, d + 0.08), neon("FF4FA3"))
		for index = 1, 3 do
			local x = (index - 2) * 1.2
			part(
				model,
				"Spike",
				base * CFrame.new(x, h + d / 2 + 0.3, 0) * CFrame.Angles(0, math.rad(45), 0),
				Vector3.new(0.5, 0.9, 0.5),
				neon(gems[index + 1])
			)
		end
		part(model, "Base", base * CFrame.new(0, 0.08, 0), Vector3.new(w + 0.3, 0.3, d + 0.3), GOLD)
	end
	for _, each in model:GetDescendants() do
		if each:IsA("BasePart") then
			each.CanCollide = not vip or each.Name == "Body"
		end
	end
	model.PrimaryPart = body
	model:SetAttribute("Box", box)
	model:AddTag("DailyChest")
	model.Parent = parent
	return model
end

-- The DJ booth at `frame` (its -Z toward the crowd; Y its floor; `ceiling` the roof's underside, for the disco
-- ball's rod). Give it a Y a little under the floor's top, so nothing shares the floor's plane: a desk with neon strips, two turntables and a mixer, a speaker tower either side and a disco ball.
function LobbyVip.djBooth(parent: Instance, frame: CFrame, ceiling: number): BasePart
	local model = Instance.new("Model")
	model.Name = "DjBooth"
	local desk = part(model, "Desk", frame * CFrame.new(0, 1.3, 0), Vector3.new(6, 2.6, 2.4), DESK)
	desk:AddTag("DjBooth")
	part(model, "Strip", frame * CFrame.new(0, 1.8, -1.24), Vector3.new(5.6, 0.25, 0.1), neon("FF4FA3"))
	part(model, "Strip", frame * CFrame.new(0, 0.9, -1.24), Vector3.new(5.6, 0.25, 0.1), neon("4FE3FF"))
	part(model, "Deck", frame * CFrame.new(0, 2.68, 0), Vector3.new(6.4, 0.2, 2.8), DECK)
	for _, x in { -1.9, 1.9 } do
		disc(model, "Turntable", frame * CFrame.new(x, 0, 0.1), 2.95, 0.2, 0.8, VINYL)
		disc(model, "Label", frame * CFrame.new(x, 0, 0.1), 3.0, 0.1, 0.25, neon(if x < 0 then "FFB13B" else "7CFF6B"))
	end
	part(model, "Mixer", frame * CFrame.new(0, 2.95, 0.1), Vector3.new(1.3, 0.3, 1.3), DECK)
	for index = 1, 3 do
		part(
			model,
			"Knob",
			frame * CFrame.new((index - 2) * 0.35, 3.14, -0.2),
			Vector3.new(0.18, 0.1, 0.18),
			neon(({ "FF4FA3", "FFD24A", "4FE3FF" })[index])
		)
	end
	for _, x in { -4.4, 4.4 } do
		local tower = frame * CFrame.new(x, 0, 0)
		part(model, "Speaker", tower * CFrame.new(0, 2.25, 0), Vector3.new(1.8, 4.5, 1.6), SPEAKER)
		-- Cones along the tower's front (-Z), their discs facing out.
		for _, cone in { { y = 1.4, size = 1.3 }, { y = 3.3, size = 0.9 } } do
			cylinder(
				model,
				"Cone",
				tower * CFrame.new(0, cone.y, -0.85) * CFrame.Angles(0, math.pi / 2, 0),
				0.2,
				cone.size,
				CONE
			)
			cylinder(
				model,
				"Dust",
				tower * CFrame.new(0, cone.y, -0.92) * CFrame.Angles(0, math.pi / 2, 0),
				0.2,
				cone.size * 0.3,
				CHROME
			)
		end
	end
	-- The disco ball over the crowd's side of the booth, on a rod from the roof.
	local ballY = ceiling - 5
	local ball = part(model, "DiscoBall", frame * CFrame.new(0, ballY, -4), Vector3.new(2, 2, 2), CHROME) :: Part
	ball.Shape = Enum.PartType.Ball
	ball.CanCollide = false
	-- Its top 0.3 into the roof.
	local rodLength = ceiling + 0.3 - ballY - 0.9
	local rod = part(
		model,
		"Rod",
		frame * CFrame.new(0, ballY + 0.9 + rodLength / 2, -4),
		Vector3.new(0.15, rodLength, 0.15),
		CHROME
	)
	rod.CanCollide = false
	model.Parent = parent
	return desk
end

return LobbyVip

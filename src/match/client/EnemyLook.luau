--!strict
-- Builds an enemy's cartoony model from Parts: a Goblin, Orc or Ogre, sized to its `size` and facing -Z.
-- Every part is welded to an invisible anchored Root at the body's center; moving Root moves the whole model.
-- Root holds the mount points (Attachments named in MOUNTS) that armor attaches to.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)

export type Tinted = { part: Part, color: Color3 }
-- `tinted` = the parts that take the hurt flash and status looks (all but eyes and teeth), with their own colors.
export type Look = { model: Model, root: Part, tinted: { Tinted } }

local EnemyLook = {}

-- Head = top of the head (helmets), Chest = front of the torso (breastplates), Front = held out in front (shields).
EnemyLook.MOUNTS = { "Head", "Chest", "Front" }

local EYE = Color3.new(1, 1, 1)
local PUPIL = Color3.fromRGB(25, 25, 30)
local TOOTH = Color3.fromRGB(245, 240, 220)
local HAIR = Color3.fromRGB(50, 40, 35)
local GOLD = Color3.fromRGB(230, 190, 70)
local WOOD = Color3.fromRGB(140, 95, 55)

local VERTICAL = CFrame.Angles(0, 0, math.pi / 2) -- turns a Cylinder's X axis upright

type Builder = {
	part: (name: string, shape: Enum.PartType, size: Vector3, at: CFrame, color: Color3) -> (),
	ball: (name: string, diameter: number, at: Vector3, color: Color3) -> (),
	eyes: (at: Vector3, apart: number, size: number) -> (),
	mounts: (head: Vector3, chest: Vector3, front: Vector3) -> (),
}

-- Positions and sizes passed to the builder are in units of the body radius.
local function newBuilder(look: Look, radius: number): Builder
	local builder = {} :: Builder

	function builder.part(name: string, shape: Enum.PartType, size: Vector3, at: CFrame, color: Color3)
		local part = Instance.new("Part")
		part.Name = name
		part.Shape = shape
		part.Size = size * radius
		part.CFrame = CFrame.new(at.Position * radius) * at.Rotation
		part.Color = color
		part.Material = Enum.Material.SmoothPlastic
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = look.root
		weld.Part1 = part
		weld.Parent = part
		part.Parent = look.model
		if color ~= EYE and color ~= PUPIL and color ~= TOOTH then
			table.insert(look.tinted, { part = part, color = color })
		end
	end

	function builder.ball(name: string, diameter: number, at: Vector3, color: Color3)
		builder.part(name, Enum.PartType.Ball, Vector3.one * diameter, CFrame.new(at), color)
	end

	-- Two googly eyes centered on `at`, `apart` from the middle, pupils toward -Z.
	function builder.eyes(at, apart, size)
		for _, side in { -1, 1 } do
			local eye = at + Vector3.new(side * apart, 0, 0)
			builder.ball("Eye", size, eye, EYE)
			builder.ball("Pupil", size * 0.45, eye + Vector3.new(0, 0, -size * 0.38), PUPIL)
		end
	end

	function builder.mounts(head, chest, front)
		for i, at in { head, chest, front } do
			local attachment = Instance.new("Attachment")
			attachment.Name = EnemyLook.MOUNTS[i]
			attachment.Position = at * radius
			attachment.Parent = look.root
		end
	end

	return builder
end

-- A wedge ear on `side` (-1 or 1) of a head, its point sticking out and up.
local function ear(side: number, at: Vector3, tilt: number): CFrame
	return CFrame.new(at)
		* CFrame.Angles(0, 0, side * tilt)
		* CFrame.fromMatrix(Vector3.zero, Vector3.new(0, 0, side), Vector3.yAxis)
end

-- A cylinder from `from` along `direction` (unit), `length` long; returns its center frame.
local function along(from: Vector3, direction: Vector3, length: number): CFrame
	local center = from + direction * length / 2
	return CFrame.lookAt(center, center + direction) * CFrame.Angles(0, math.pi / 2, 0)
end

local BUILDERS: { [Types.EnemyKind]: (b: Builder, skin: Color3) -> () } = {
	-- Small: big head, long pointy ears, little body in a tunic.
	Goblin = function(b, skin)
		local cloth = Color3.fromRGB(150, 85, 50)
		b.ball("Torso", 0.95, Vector3.new(0, -0.4, 0), skin)
		b.part("Belt", Enum.PartType.Cylinder, Vector3.new(0.14, 0.98, 0.98), CFrame.new(0, -0.55, 0) * VERTICAL, cloth)
		for _, side in { -1, 1 } do
			b.part(
				"Leg",
				Enum.PartType.Cylinder,
				Vector3.new(0.35, 0.22, 0.22),
				CFrame.new(side * 0.22, -0.85, 0) * VERTICAL,
				cloth
			)
			b.ball("Hand", 0.28, Vector3.new(side * 0.5, -0.45, -0.15), skin)
			b.part(
				"Ear",
				Enum.PartType.Wedge,
				Vector3.new(0.08, 0.32, 0.6),
				ear(side, Vector3.new(side * 0.72, 0.5, 0), 0.35),
				skin
			)
		end
		b.ball("Head", 1.05, Vector3.new(0, 0.38, -0.05), skin)
		b.ball("Nose", 0.24, Vector3.new(0, 0.32, -0.6), skin)
		b.part("Mouth", Enum.PartType.Block, Vector3.new(0.3, 0.05, 0.05), CFrame.new(0, 0.12, -0.5), HAIR)
		b.eyes(Vector3.new(0, 0.52, -0.47), 0.2, 0.3)
		b.mounts(Vector3.new(0, 0.9, -0.05), Vector3.new(0, -0.35, -0.47), Vector3.new(0, -0.35, -0.8))
	end,

	-- Medium: broad and chunky, tusks, angry brows and a topknot.
	Orc = function(b, skin)
		local cloth = Color3.fromRGB(95, 65, 45)
		b.ball("Torso", 1.25, Vector3.new(0, -0.25, 0), skin)
		b.part("Belt", Enum.PartType.Cylinder, Vector3.new(0.18, 1.22, 1.22), CFrame.new(0, -0.45, 0) * VERTICAL, cloth)
		b.part("Buckle", Enum.PartType.Block, Vector3.new(0.22, 0.16, 0.06), CFrame.new(0, -0.45, -0.61), GOLD)
		for _, side in { -1, 1 } do
			b.part(
				"Leg",
				Enum.PartType.Cylinder,
				Vector3.new(0.3, 0.32, 0.32),
				CFrame.new(side * 0.28, -0.85, 0) * VERTICAL,
				cloth
			)
			b.ball("Shoulder", 0.48, Vector3.new(side * 0.62, 0.05, 0), skin)
			b.ball("Hand", 0.38, Vector3.new(side * 0.72, -0.4, -0.2), skin)
			b.part(
				"Brow",
				Enum.PartType.Block,
				Vector3.new(0.22, 0.05, 0.06),
				CFrame.new(side * 0.15, 0.7, -0.5) * CFrame.Angles(0, 0, side * 0.35),
				HAIR
			)
			b.part(
				"Tusk",
				Enum.PartType.Wedge,
				Vector3.new(0.07, 0.18, 0.08),
				CFrame.new(side * 0.13, 0.32, -0.52),
				TOOTH
			)
		end
		b.ball("Head", 0.75, Vector3.new(0, 0.5, -0.2), skin)
		b.ball("Topknot", 0.25, Vector3.new(0, 0.9, -0.15), HAIR)
		b.eyes(Vector3.new(0, 0.58, -0.5), 0.15, 0.2)
		b.mounts(Vector3.new(0, 0.88, -0.2), Vector3.new(0, -0.15, -0.62), Vector3.new(0, -0.2, -0.95))
	end,

	-- Large: huge belly, tiny head with an underbite, big fists and a club.
	Ogre = function(b, skin)
		local cloth = Color3.fromRGB(110, 90, 60)
		b.ball("Belly", 1.4, Vector3.new(0, -0.3, 0), skin)
		b.part(
			"Loincloth",
			Enum.PartType.Cylinder,
			Vector3.new(0.2, 1.3, 1.3),
			CFrame.new(0, -0.6, 0) * VERTICAL,
			cloth
		)
		for _, side in { -1, 1 } do
			b.part(
				"Leg",
				Enum.PartType.Cylinder,
				Vector3.new(0.25, 0.4, 0.4),
				CFrame.new(side * 0.3, -0.9, 0) * VERTICAL,
				skin
			)
			b.ball("Shoulder", 0.55, Vector3.new(side * 0.7, 0.15, 0), skin)
			b.ball("Fist", 0.48, Vector3.new(side * 0.82, -0.35, -0.15), skin)
			b.ball("Ear", 0.2, Vector3.new(side * 0.3, 0.6, -0.2), skin)
		end
		b.ball("Head", 0.6, Vector3.new(0, 0.55, -0.25), skin)
		b.part("Jaw", Enum.PartType.Block, Vector3.new(0.4, 0.14, 0.16), CFrame.new(0, 0.38, -0.47), skin)
		b.part("Tooth", Enum.PartType.Wedge, Vector3.new(0.06, 0.1, 0.06), CFrame.new(0.08, 0.48, -0.54), TOOTH)
		b.part("Brow", Enum.PartType.Block, Vector3.new(0.32, 0.06, 0.06), CFrame.new(0, 0.72, -0.48), HAIR)
		b.eyes(Vector3.new(0, 0.62, -0.5), 0.11, 0.14)
		local fist = Vector3.new(0.82, -0.35, -0.15)
		local up = Vector3.new(0.1, 0.85, 0.5).Unit
		b.part("Club", Enum.PartType.Cylinder, Vector3.new(1.1, 0.24, 0.24), along(fist, up, 1.1), WOOD)
		b.ball("ClubHead", 0.42, fist + up * 1.05, WOOD)
		b.mounts(Vector3.new(0, 0.85, -0.25), Vector3.new(0, -0.1, -0.68), Vector3.new(0, -0.2, -1))
	end,
}

function EnemyLook.build(name: string, kind: Types.EnemyKind, stats: Types.EnemyStats): Look
	local model = Instance.new("Model")
	model.Name = name
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.one * 0.2
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.Parent = model
	model.PrimaryPart = root
	local look: Look = { model = model, root = root, tinted = {} }
	BUILDERS[kind](newBuilder(look, stats.size / 2), stats.color)
	return look
end

return EnemyLook

--!strict
-- Builds an Armored enemy's pieces from Parts on its EnemyLook mount points (Config.ARMOR[piece].mount), sized
-- to the part each mount sits on, and flings a piece off as client-side debris when it breaks.
-- A piece's parts are welded to its main part, which is welded to the mount's part, so it follows the animations.
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local EnemyLook = require(script.Parent.EnemyLook)
local Types = require(ReplicatedStorage.Shared.Types)

-- `parts` = every part of the piece, main first; `mount` = the weld holding it on the enemy.
export type Piece = { id: Types.ArmorId, parts: { Part }, mount: Weld }

local TRIM = Color3.fromRGB(230, 190, 70)
local DEBRIS_LIFE = 3 -- seconds before a broken piece is gone
local DEBRIS_FADE = 0.6 -- seconds of fading at the end
local FLING_OUT = 18 -- studs per second away from the body
local FLING_UP = 28
local FLING_SPIN = 12 -- radians per second, at most

local ArmorLook = {}

local debrisFolder = Instance.new("Folder")
debrisFolder.Name = "ArmorDebris"
debrisFolder.Parent = workspace

local SIDEWAYS = CFrame.Angles(0, math.pi / 2, 0) -- turns a Cylinder's X axis to face -Z
local VERTICAL = CFrame.Angles(0, 0, math.pi / 2) -- turns a Cylinder's X axis upright

type Shape = { name: string, shape: Enum.PartType, size: Vector3, at: CFrame, color: Color3, trim: boolean? }

-- Each piece's parts, in units of `s` = the size of the part its mount sits on, relative to the mount
-- (-Z = forward, +Y = up). The first is the main part.
local SHAPES: { [Types.ArmorId]: (s: number, color: Color3) -> { Shape } } = {
	-- A dome cap with a rim and a knob, sitting on the top of the head.
	Helmet = function(s, color)
		return {
			{
				name = "Dome",
				shape = Enum.PartType.Ball,
				size = Vector3.one * 0.95 * s,
				at = CFrame.new(0, -0.2 * s, 0),
				color = color,
			},
			{
				name = "Rim",
				shape = Enum.PartType.Cylinder,
				size = Vector3.new(0.12, 1.08, 1.08) * s,
				at = CFrame.new(0, -0.2 * s, 0) * VERTICAL,
				color = color,
			},
			{
				name = "Knob",
				shape = Enum.PartType.Ball,
				size = Vector3.one * 0.22 * s,
				at = CFrame.new(0, 0.3 * s, 0),
				color = TRIM,
				trim = true,
			},
		}
	end,
	-- A plate across the front of the torso with a gold band.
	Chestplate = function(s, color)
		return {
			{
				name = "Plate",
				shape = Enum.PartType.Block,
				size = Vector3.new(0.7, 0.55, 0.16) * s,
				at = CFrame.new(0, 0, 0.04 * s),
				color = color,
			},
			{
				name = "Band",
				shape = Enum.PartType.Block,
				size = Vector3.new(0.72, 0.08, 0.17) * s,
				at = CFrame.new(0, -0.12 * s, 0.035 * s),
				color = TRIM,
				trim = true,
			},
		}
	end,
	-- A round wooden shield held out in front, with a metal rim and boss.
	Shield = function(s, color)
		return {
			{
				name = "Board",
				shape = Enum.PartType.Cylinder,
				size = Vector3.new(0.08, 0.7, 0.7) * s,
				at = SIDEWAYS,
				color = color,
			},
			{
				name = "Rim",
				shape = Enum.PartType.Cylinder,
				size = Vector3.new(0.05, 0.78, 0.78) * s,
				at = CFrame.new(0, 0, 0.03 * s) * SIDEWAYS,
				color = Color3.fromRGB(150, 155, 165),
				trim = true,
			},
			{
				name = "Boss",
				shape = Enum.PartType.Ball,
				size = Vector3.one * 0.18 * s,
				at = CFrame.new(0, 0, -0.04 * s),
				color = TRIM,
				trim = true,
			},
		}
	end,
}

local function newPart(shape: Shape): Part
	local part = Instance.new("Part")
	part.Name = shape.name
	part.Shape = shape.shape
	part.Size = shape.size
	part.Color = shape.color
	part.Material = Enum.Material.Metal
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	return part
end

local function weld(part0: BasePart, part1: BasePart, c0: CFrame): Weld
	local joint = Instance.new("Weld")
	joint.Part0 = part0
	joint.Part1 = part1
	joint.C0 = c0
	joint.Parent = part1
	return joint
end

-- Builds the pieces in `pieces` on `look` and adds their parts to `look.tinted` (with Metal as their own material).
function ArmorLook.build(look: EnemyLook.Look, pieces: { Types.ArmorId }): { Piece }
	local built = {}
	for _, id in pieces do
		local stats = Config.ARMOR[id]
		local mount = look.mounts[stats.mount]
		local holder = if mount then mount.Parent else nil
		if not mount or not holder or not holder:IsA("BasePart") then
			continue
		end
		local shapes = SHAPES[id](math.min(holder.Size.X, holder.Size.Y), stats.color)
		local main = newPart(shapes[1])
		local parts: { Part } = { main }
		local joint = weld(holder, main, mount.CFrame * shapes[1].at)
		for i = 2, #shapes do
			local part = newPart(shapes[i])
			weld(main, part, shapes[1].at:Inverse() * shapes[i].at)
			table.insert(parts, part)
		end
		for i, part in parts do
			part.Parent = look.model
			if not shapes[i].trim then
				table.insert(look.tinted, { part = part, color = shapes[i].color, material = Enum.Material.Metal })
			end
		end
		table.insert(built, { id = id, parts = parts, mount = joint })
	end
	return built
end

-- Knocks `piece` off its enemy: it flies away from `center` (plus `push`), spins, bounces on the floor and fades.
-- Its parts leave `look.tinted`.
function ArmorLook.fling(look: EnemyLook.Look, piece: Piece, center: Vector3, push: Vector3)
	local main = piece.parts[1]
	for i = #look.tinted, 1, -1 do
		if table.find(piece.parts, look.tinted[i].part) then
			table.remove(look.tinted, i)
		end
	end
	piece.mount:Destroy()
	local offset = main.Position - center
	local out = Vector3.new(offset.X, 0, offset.Z)
	out = if out.Magnitude > 0.01 then out.Unit else Vector3.new(math.random() - 0.5, 0, math.random() - 0.5).Unit
	local model = Instance.new("Model")
	model.Name = piece.id
	for _, part in piece.parts do
		part.Massless = part ~= main
		part.Parent = model
	end
	main.CanCollide = true
	model.Parent = debrisFolder
	main.AssemblyLinearVelocity = out * FLING_OUT + Vector3.new(0, FLING_UP, 0) + push
	main.AssemblyAngularVelocity = Vector3.new(math.random() * 2 - 1, math.random() * 2 - 1, math.random() * 2 - 1)
		* FLING_SPIN
	local fade = TweenInfo.new(DEBRIS_FADE)
	task.delay(DEBRIS_LIFE - DEBRIS_FADE, function()
		for _, part in piece.parts do
			if part.Parent then
				TweenService:Create(part, fade, { Transparency = 1 }):Play()
			end
		end
	end)
	Debris:AddItem(model, DEBRIS_LIFE)
end

return ArmorLook

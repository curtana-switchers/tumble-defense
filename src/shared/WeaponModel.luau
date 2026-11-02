--!strict
-- A weapon's held Tool, built from Parts by its framework's model. Built on the server; clients pose a model's
-- moving parts locally (WeaponAnimator). Ray weapons' "Muzzle" part is where tracers start. In the Handle's
-- space the weapon points along -Z with +Y up. The Repeater Crossbow is the style sample (0.3.5.2): a wooden
-- stock, a magazine on top, a brass nose and moving parts on Welds (LimbL/LimbR, StringL/StringR, Lever and
-- LeverGrip) that `poseCrossbow` sets; the others are chunky placeholders until 0.3.5.3.
local Types = require(script.Parent.Types)
local WeaponRules = require(script.Parent.WeaponRules)

local WeaponModel = {}

-- The held Tool's name in the character.
WeaponModel.TOOL_NAME = "Weapon"

local WOOD = Color3.fromRGB(140, 95, 55)
local DARK_WOOD = Color3.fromRGB(90, 60, 40)
local BRASS = Color3.fromRGB(230, 190, 70)
local STRING = Color3.fromRGB(245, 245, 235)

-- Crossbow: each limb's hinge (the +X one; the other mirrors), length and how far back it bends drawn; where
-- the string is latched drawn; the lever's hinge, length, and how far it lifts at the top of a pump.
local LIMB_HINGE = Vector3.new(0.25, 0.7, -1.92)
local LIMB = Vector3.new(1.4, 0.22, 0.2)
local LIMB_DRAWN = math.rad(25)
local LATCH = Vector3.new(0, 0.7, -0.2)
local STRING_WIDTH = 0.06
local LEVER_HINGE = Vector3.new(0.33, 0.85, -1.55)
local LEVER_LENGTH = 1.6
local LEVER_LIFT = math.rad(55)

local function makePart(name: string, size: Vector3, color: Color3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.Parent = parent
	return part
end

local function weldTo(handle: Part, part: Part)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = part
	weld.Parent = handle
end

-- A part held `at` in the Handle's space by a Weld named "Weld", which posing moves.
local function attach(handle: Part, name: string, size: Vector3, color: Color3, at: CFrame): Part
	local part = makePart(name, size, color, handle.Parent :: Instance)
	local weld = Instance.new("Weld")
	weld.Part0 = handle
	weld.Part1 = part
	weld.C0 = at
	weld.Parent = part
	return part
end

local function place(tool: Tool, name: string, at: CFrame, size: Vector3?)
	local part = tool:FindFirstChild(name)
	local weld = part and part:FindFirstChild("Weld")
	if part and part:IsA("BasePart") and weld and weld:IsA("Weld") then
		weld.C0 = at
		if size then
			part.Size = size
		end
	end
end

-- Poses a crossbow Tool: `draw` 1 = cocked (limbs bent back, string latched, lever down), 0 = just shot (limbs
-- straight, string straight between their tips); the lever lifts and drops again on the way back to 1.
function WeaponModel.poseCrossbow(tool: Tool, draw: number)
	local bend = LIMB_DRAWN * draw
	local tips = {}
	for _, side in { -1, 1 } do
		local hinge = CFrame.new(LIMB_HINGE.X * side, LIMB_HINGE.Y, LIMB_HINGE.Z) * CFrame.Angles(0, -side * bend, 0)
		place(tool, if side < 0 then "LimbL" else "LimbR", hinge * CFrame.new(side * LIMB.X / 2, 0, 0))
		tips[side] = (hinge * CFrame.new(side * LIMB.X, 0, 0)).Position
	end
	local nock = ((tips[-1] + tips[1]) / 2):Lerp(LATCH, draw)
	for _, side in { -1, 1 } do
		local length = (nock - tips[side]).Magnitude
		place(
			tool,
			if side < 0 then "StringL" else "StringR",
			CFrame.lookAt(tips[side], nock) * CFrame.new(0, 0, -length / 2),
			Vector3.new(STRING_WIDTH, STRING_WIDTH, length)
		)
	end
	-- Lifting turns the lever's back end up about its front hinge.
	local lever = CFrame.new(LEVER_HINGE) * CFrame.Angles(-LEVER_LIFT * math.sin(math.pi * draw), 0, 0)
	place(tool, "Lever", lever * CFrame.new(0, 0, LEVER_LENGTH / 2))
	place(tool, "LeverGrip", lever * CFrame.new(-0.36, 0, LEVER_LENGTH))
end

-- A wooden stock under the arm with a magazine of bolts on top, a brass nose (the Muzzle), a bow across the
-- front and a pump lever along its right side, cocked.
local function buildCrossbow(tool: Tool, handle: Part, stats: Types.WeaponStats)
	handle.Color = DARK_WOOD
	attach(handle, "Stock", Vector3.new(0.5, 0.45, 3), WOOD, CFrame.new(0, 0.4, -0.5))
	attach(handle, "Butt", Vector3.new(0.6, 0.7, 0.8), DARK_WOOD, CFrame.new(0, 0.35, 1.2))
	attach(handle, "Magazine", Vector3.new(0.4, 0.6, 1.1), stats.color, CFrame.new(0, 0.875, -1.05))
	for _, x in { -0.08, 0.08 } do
		attach(handle, "Fletching", Vector3.new(0.08, 0.25, 0.3), STRING, CFrame.new(x, 1.2, -0.6))
	end
	attach(handle, "Muzzle", Vector3.new(0.6, 0.55, 0.3), BRASS, CFrame.new(0, 0.62, -1.95))
	attach(handle, "LimbL", LIMB, stats.color, CFrame.identity)
	attach(handle, "LimbR", LIMB, stats.color, CFrame.identity)
	attach(handle, "StringL", Vector3.one * STRING_WIDTH, STRING, CFrame.identity)
	attach(handle, "StringR", Vector3.one * STRING_WIDTH, STRING, CFrame.identity)
	attach(handle, "Lever", Vector3.new(0.12, 0.12, LEVER_LENGTH), BRASS, CFrame.identity)
	attach(handle, "LeverGrip", Vector3.new(0.75, 0.14, 0.14), DARK_WOOD, CFrame.identity)
	WeaponModel.poseCrossbow(tool, 1)
end

-- The held Tool for `stats`: a hammer, a crossbow, a sword, a wand, a bow, a boomerang, or nothing for fists.
function WeaponModel.build(stats: Types.WeaponStats): Tool
	local tool = Instance.new("Tool")
	tool.Name = WeaponModel.TOOL_NAME
	tool.CanBeDropped = false
	tool.ManualActivationOnly = true
	local model = WeaponRules.framework(stats).model
	tool.RequiresHandle = model ~= "Fists"
	if model == "Fists" then
		return tool
	end
	local handle = makePart("Handle", Vector3.new(0.4, 0.4, 1.2), Color3.fromRGB(90, 70, 60), tool)
	if model == "Crossbow" then
		buildCrossbow(tool, handle, stats)
		return tool
	end
	local head
	if model == "Sword" then
		-- Blade up out of the fist, with a crossguard; the slash poses swing it.
		head = makePart("Blade", Vector3.new(0.35, 0.9, 4), stats.color, tool)
		head.CFrame = handle.CFrame * CFrame.new(0, 0, -2.55)
		local guard = makePart("Guard", Vector3.new(0.5, 1.6, 0.3), Color3.fromRGB(250, 220, 90), tool)
		guard.CFrame = handle.CFrame * CFrame.new(0, 0, -0.65)
		weldTo(handle, guard)
		tool.Grip = CFrame.new(0, 0, 0.3) * CFrame.Angles(math.rad(-90), 0, 0)
	elseif model == "Wand" then
		handle.Size = Vector3.new(0.25, 0.25, 2)
		handle.Color = Color3.fromRGB(250, 245, 255)
		head = makePart("Muzzle", Vector3.new(0.7, 0.7, 0.7), stats.color, tool)
		head.Shape = Enum.PartType.Ball
		head.Material = Enum.Material.Neon
		head.CFrame = handle.CFrame * CFrame.new(0, 0, -1.2)
	elseif model == "Bow" then
		-- Held upright in the fist, string toward the player.
		head = makePart("Muzzle", Vector3.new(0.3, 4.6, 0.3), stats.color, tool)
		head.CFrame = handle.CFrame * CFrame.new(0, 0, -0.3)
		local bowString = makePart("String", Vector3.new(0.05, 4.4, 0.05), STRING, tool)
		bowString.CFrame = head.CFrame * CFrame.new(0, 0, 0.6)
		weldTo(handle, bowString)
		handle.Transparency = 1
	elseif model == "Boomerang" then
		handle.Transparency = 1
		head = makePart("Boomerang", Vector3.new(2.4, 0.25, 0.6), stats.color, tool)
		head.CFrame = handle.CFrame * CFrame.new(0.9, 0, 0)
		local arm = makePart("Arm", Vector3.new(0.6, 0.25, 2.4), stats.color, tool)
		arm.CFrame = head.CFrame * CFrame.new(-0.9, 0, -0.9)
		weldTo(handle, arm)
	else
		handle.Size = Vector3.new(0.4, 0.4, 3.2)
		head = makePart("Head", Vector3.new(1.6, 1.6, 2.4), stats.color, tool)
		-- Long way across the handle, in the swing plane, so a face leads the slam.
		head.CFrame = handle.CFrame * CFrame.new(0, 0, 1.6) * CFrame.Angles(math.pi / 2, 0, 0)
		-- Held at the bottom of the handle, which points 60 degrees forward of the arm (down-forward with the
		-- arm hanging), so WeaponAnimator's swing ends head-down in front.
		tool.Grip = CFrame.new(0, 0, -1) * CFrame.fromOrientation(math.rad(-60), math.rad(180), 0)
	end
	weldTo(handle, head)
	return tool
end

return WeaponModel

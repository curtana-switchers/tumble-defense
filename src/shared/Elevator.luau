--!strict
-- The Practice Yard's elevators (user 2026-11-13: in place of stairs, so the lobby's floor stays whole and its
-- kicked goblins never float over a stairwell): the lobby's (LobbyMap, PracticeDoor) and the Practice Yard's exit
-- (PracticeMap, PracticeService). `build` (server) puts a cabin on a floor: walls, roof, a brass door frame, two
-- sliding doors parked open behind the front wall, a handrail, a ceiling lamp and the pad, flush with the floor
-- (0.2 high, not solid, so walking in touches it). `start` (client) slides the doors shut for the local player
-- while their PracticeRules.ATTR attribute `attr` is true (their teleport is under way) and open again if it fails;
-- nobody else sees them move.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Elevator = {}

type Look = { color: Color3, material: Enum.Material }
-- The cabin's walls and roof, the door frame and handrail, the doors, the pad and the ceiling lamp.
export type Style = { wall: Look, trim: Look, door: Look, pad: Look, lamp: Look }

-- Door panels (client-moved), built open: attribute Slide (Vector3), how far shutting moves one in its own space.
local TAG = "ElevatorDoor"
-- Inside: IN_HALF each way across, DEEP from the front wall to the back wall, TALL to the roof; walls T thick.
local IN_HALF = 8
local DEEP = 10
local TALL = 12
local T = 1
-- The doorway: DOOR_HALF each way, DOOR_TALL high; each door PANEL wide, parked wholly behind a post.
local DOOR_HALF = 3.5
local DOOR_TALL = 9
local PANEL = 4.2
local SLIDE = TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

-- How far (studs) the cabin reaches from its front face, and how wide and tall it stands outside.
Elevator.DEPTH = DEEP + 2 * T
Elevator.HALF_WIDTH = IN_HALF + T
Elevator.HEIGHT = TALL + T
-- The top of the door head's trim over the doorway (a sign above the door goes between it and HEIGHT).
Elevator.DOOR_TOP = DOOR_TALL + 0.6

-- Builds a cabin into `parent` at `base`: its origin on the floor's top in the middle of the front face, looking
-- into the cabin. Returns the pad (tag it for its teleport).
function Elevator.build(parent: Instance, base: CFrame, style: Style): BasePart
	local folder = Instance.new("Model")
	folder.Name = "Elevator"
	folder.Parent = parent
	-- A box from (x0, y0) to (x1, y1), d0 to d1 deep into the cabin.
	local function box(
		name: string,
		x0: number,
		x1: number,
		y0: number,
		y1: number,
		d0: number,
		d1: number,
		look: Look
	): BasePart
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Size = Vector3.new(x1 - x0, y1 - y0, d1 - d0)
		p.CFrame = base * CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, -(d0 + d1) / 2)
		p.Color, p.Material = look.color, look.material
		p.Parent = folder
		return p
	end
	local outer, back = IN_HALF + T, DEEP + T
	for _, side in { -1, 1 } do
		local function across(a: number, b: number): (number, number)
			return math.min(side * a, side * b), math.max(side * a, side * b)
		end
		local x0, x1 = across(DOOR_HALF, outer)
		box("FrontWall", x0, x1, 0, TALL, 0, T, style.wall)
		x0, x1 = across(IN_HALF, outer)
		box("SideWall", x0, x1, 0, TALL, T, back, style.wall)
		-- The brass jamb on the doorway's edge, standing 0.2 proud of the front face.
		x0, x1 = across(DOOR_HALF, DOOR_HALF + 0.6)
		box("DoorJamb", x0, x1, 0, DOOR_TALL, -0.2, 0, style.trim)
		-- The door, parked open behind its post (0.1 off the front wall and the side wall); shut, the two meet in
		-- the middle.
		local parked = side * (IN_HALF - 0.1 - PANEL / 2)
		local door = box("Door", 0, PANEL, 0, DOOR_TALL + 0.5, T + 0.1, T + 0.5, style.door)
		door.CFrame = base * CFrame.new(parked, (DOOR_TALL + 0.5) / 2, -(T + 0.3))
		door.CanCollide, door.CanQuery, door.CanTouch = false, false, false
		door:SetAttribute("Slide", Vector3.new(side * PANEL / 2 - parked, 0, 0))
		door:AddTag(TAG)
	end
	box("Lintel", -DOOR_HALF, DOOR_HALF, DOOR_TALL, TALL, 0, T, style.wall)
	box("DoorHead", -DOOR_HALF - 0.6, DOOR_HALF + 0.6, DOOR_TALL, DOOR_TALL + 0.6, -0.2, 0, style.trim)
	box("BackWall", -outer, outer, 0, TALL, back, back + T, style.wall)
	box("Roof", -outer, outer, TALL, TALL + T, 0, back + T, style.wall)
	box("Handrail", -IN_HALF + 2, IN_HALF - 2, 3.3, 3.7, back - 0.4, back, style.trim)
	local lamp = box("CeilingLamp", -1.5, 1.5, TALL - 0.3, TALL, DEEP / 2 - 1, DEEP / 2 + 2, style.lamp)
	lamp.CanCollide, lamp.CanQuery, lamp.CanTouch, lamp.CastShadow = false, false, false, false
	local light = Instance.new("PointLight")
	light.Color = style.lamp.color
	light.Range = 14
	light.Brightness = 1
	light.Parent = lamp
	local pad = box("Pad", -5, 5, 0, 0.2, T + 1.5, back - 1, style.pad)
	pad.CanCollide, pad.CanQuery = false, false
	return pad
end

-- Client: slides every elevator's doors shut while the local player's `attr` is true, open again when it clears.
function Elevator.start(attr: string)
	local player = Players.LocalPlayer
	local shut = false
	-- Each door's open CFrame, as built (maps move after they're built, so the slide is in the door's own space).
	local opens: { [BasePart]: CFrame } = {}
	local function place(door: Instance, slide: boolean)
		local offset = door:GetAttribute("Slide")
		if not door:IsA("BasePart") or typeof(offset) ~= "Vector3" then
			return
		end
		local open = opens[door]
		if not open then
			open = door.CFrame
			opens[door] = open
			door.Destroying:Once(function()
				opens[door] = nil
			end)
		end
		local goal = if shut then open * CFrame.new(offset) else open
		if slide then
			TweenService:Create(door, SLIDE, { CFrame = goal }):Play()
		else
			door.CFrame = goal
		end
	end
	player:GetAttributeChangedSignal(attr):Connect(function()
		local now = player:GetAttribute(attr) == true
		if now ~= shut then
			shut = now
			for _, door in CollectionService:GetTagged(TAG) do
				place(door, true)
			end
		end
	end)
	CollectionService:GetInstanceAddedSignal(TAG):Connect(function(door)
		place(door, false)
	end)
end

return Elevator

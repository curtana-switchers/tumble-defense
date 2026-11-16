--!strict
-- The lobby's emote NPCs (0.8.15.0, user 2026-11-14; EmoteNpcRules): four player-like R15 avatars, two in the hub
-- and two in the Style wing, built by LobbyMap into the lobby model's `EmoteNpcs` folder. Each is Roblox's default
-- body (Players:CreateHumanoidModelFromDescriptionAsync) in its own colours with a code-built hat, standing still
-- (anchored, no scripts, no state machine, no name tag) with the EmoteNpc tag and EmoteNpcRules.ATTR; every client
-- poses its emotes (EmoteNpc component) and opens the Shop on a tap. Built in the background: the rig loads Roblox's
-- body meshes.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EmoteNpcRules = require(ReplicatedStorage.Shared.EmoteNpcRules)

local LobbyEmoters = {}

type Look = { color: Color3, material: Enum.Material }
type Hat = "TopHat" | "Cap" | "Beanie" | "Bowler"
type Spot = {
	name: string,
	angle: number, -- clockwise from -Z (LobbyMap's spoke angles)
	out: number, -- studs from the centre
	side: number, -- studs right of that line, seen from the centre
	floor: number, -- the floor's top
	face: number, -- degrees it turns from facing the centre (+ turns it to its left)
	seed: number,
	title: string, -- a Config.TITLES id
	skin: string,
	shirt: string,
	pants: string,
	hat: Hat,
	hatColor: string,
	band: string,
}

-- Hub spots in the slots between the Map3 and Practice gates (67.5; 7 studs inside the porter's arc, which keeps clear
-- of where the Weekly Challenge pad stood until 0.9.38.0) and the Range and Map1 gates (292.5), 9 studs inside the
-- goblins' outer arcs and outside their inner ones; Style wing spots before its side windows, clear of the
-- kiosks (back - 14 = 102 out) and the walk down the middle. Hub floor top 0, spoke floors -0.2 (LobbyMap).
local SPOTS: { Spot } = {
	{
		name = "Dancer",
		angle = 67.5,
		out = 39,
		side = 0,
		floor = 0,
		face = 0,
		seed = 11,
		title = "Juggler",
		skin = "C68642",
		shirt = "D9653B",
		pants = "3B4A6B",
		hat = "TopHat",
		hatColor = "2B2B30",
		band = "CE9C42",
	},
	{
		name = "Showman",
		angle = 292.5,
		out = 43,
		side = 0,
		floor = 0,
		face = 0,
		seed = 23,
		title = "SlamArtist",
		skin = "F1C27D",
		shirt = "3C8C5A",
		pants = "5A3A26",
		hat = "Cap",
		hatColor = "B43C32",
		band = "F5F0DC",
	},
	{
		name = "Stylist",
		angle = 135,
		out = 84,
		side = -13,
		floor = -0.2,
		face = 60,
		seed = 37,
		title = "Collector",
		skin = "8D5524",
		shirt = "9A4EA8",
		pants = "2E2E3A",
		hat = "Bowler",
		hatColor = "4A2F1E",
		band = "9A4EA8",
	},
	{
		name = "Poser",
		angle = 135,
		out = 84,
		side = 13,
		floor = -0.2,
		face = -60,
		seed = 53,
		title = "Tinker",
		skin = "FFDBAC",
		shirt = "3A7BC8",
		pants = "C9955A",
		hat = "Beanie",
		hatColor = "F5D061",
		band = "CE9C42",
	},
}

local function part(parent: Instance, name: string, cframe: CFrame, size: Vector3, look: Look, shape: Enum.PartType?)
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape or Enum.PartType.Block
	p.Anchored = false
	p.Massless = true
	p.CanCollide, p.CanQuery, p.CanTouch = false, true, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cframe
	p.Color, p.Material = look.color, look.material
	p.Parent = parent
	return p
end

-- A hat on `head`, welded to it: its pieces in head space (its top at head.Size.Y / 2, front -Z).
local function hat(rig: Model, head: BasePart, kind: Hat, color: Color3, band: Color3)
	local model = Instance.new("Model")
	model.Name = "Hat"
	local top = head.Size.Y / 2
	local felt: Look = { color = color, material = Enum.Material.Fabric }
	local trim: Look = { color = band, material = Enum.Material.Fabric }
	local upright = CFrame.Angles(0, 0, math.pi / 2) -- a Cylinder's X axis up
	local function piece(name: string, offset: CFrame, size: Vector3, look: Look, shape: Enum.PartType?)
		local p = part(model, name, head.CFrame * offset, size, look, shape)
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = head, p
		weld.Parent = p
	end
	if kind == "TopHat" then
		piece("Brim", CFrame.new(0, top - 0.05, 0) * upright, Vector3.new(0.1, 1.9, 1.9), felt, Enum.PartType.Cylinder)
		-- The crown starts inside the brim (no shared face).
		piece("Crown", CFrame.new(0, top + 0.57, 0) * upright, Vector3.new(1.2, 1.2, 1.2), felt, Enum.PartType.Cylinder)
		piece(
			"Band",
			CFrame.new(0, top + 0.18, 0) * upright,
			Vector3.new(0.22, 1.24, 1.24),
			trim,
			Enum.PartType.Cylinder
		)
	elseif kind == "Bowler" then
		piece(
			"Brim",
			CFrame.new(0, top - 0.05, 0) * upright,
			Vector3.new(0.1, 1.75, 1.75),
			felt,
			Enum.PartType.Cylinder
		)
		piece("Crown", CFrame.new(0, top + 0.05, 0), Vector3.one * 1.3, felt, Enum.PartType.Ball)
		piece(
			"Band",
			CFrame.new(0, top + 0.12, 0) * upright,
			Vector3.new(0.2, 1.36, 1.36),
			trim,
			Enum.PartType.Cylinder
		)
	elseif kind == "Cap" then
		piece("Crown", CFrame.new(0, top - 0.1, 0), Vector3.one * 1.28, felt, Enum.PartType.Ball)
		piece("Peak", CFrame.new(0, top - 0.18, -0.75), Vector3.new(0.95, 0.08, 0.6), felt)
		piece("Button", CFrame.new(0, top + 0.52, 0), Vector3.one * 0.18, trim, Enum.PartType.Ball)
	else
		piece("Crown", CFrame.new(0, top + 0.1, 0), Vector3.one * 1.3, felt, Enum.PartType.Ball)
		piece(
			"Cuff",
			CFrame.new(0, top - 0.12, 0) * upright,
			Vector3.new(0.3, 1.33, 1.33),
			trim,
			Enum.PartType.Cylinder
		)
		piece("Pompom", CFrame.new(0, top + 0.8, 0), Vector3.one * 0.4, trim, Enum.PartType.Ball)
	end
	model.Parent = rig
end

local function build(folder: Instance, spot: Spot)
	local description = Instance.new("HumanoidDescription")
	local skin = Color3.fromHex(spot.skin)
	description.HeadColor, description.LeftArmColor, description.RightArmColor = skin, skin, skin
	description.TorsoColor = Color3.fromHex(spot.shirt)
	description.LeftLegColor = Color3.fromHex(spot.pants)
	description.RightLegColor = Color3.fromHex(spot.pants)
	local ok, made = pcall(function()
		return Players:CreateHumanoidModelFromDescriptionAsync(description, Enum.HumanoidRigType.R15)
	end)
	if not ok or not made then
		warn(`[LobbyEmoters] {spot.name} not built: {made}`)
		return
	end
	local rig = made :: Model
	rig.Name = spot.name
	for _, item in rig:GetDescendants() do
		if item:IsA("LuaSourceContainer") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.CanTouch = false
		end
	end
	local humanoid = rig:FindFirstChildOfClass("Humanoid")
	local root = rig:FindFirstChild("HumanoidRootPart")
	local head = rig:FindFirstChild("Head")
	if not humanoid or not root or not root:IsA("BasePart") or not head or not head:IsA("BasePart") then
		warn(`[LobbyEmoters] {spot.name}'s rig is missing parts`)
		rig:Destroy()
		return
	end
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.EvaluateStateMachine = false
	humanoid.BreakJointsOnDeath = false
	root.Anchored = true

	-- Feet on the floor: the root's middle sits HipHeight + half its height over it.
	local a = math.rad(spot.angle)
	local out = Vector3.new(math.sin(a), 0, -math.cos(a))
	local right = Vector3.new(math.cos(a), 0, math.sin(a))
	local ground = out * spot.out + right * spot.side
	local stand = Vector3.new(ground.X, spot.floor + humanoid.HipHeight + root.Size.Y / 2, ground.Z)
	local towards = CFrame.Angles(0, math.rad(spot.face), 0):VectorToWorldSpace(-out)
	rig:PivotTo(CFrame.lookAlong(stand, towards))
	hat(rig, head, spot.hat, Color3.fromHex(spot.hatColor), Color3.fromHex(spot.band))

	rig:SetAttribute(EmoteNpcRules.ATTR.Seed, spot.seed)
	rig:SetAttribute(EmoteNpcRules.ATTR.Title, spot.title)
	rig.Parent = folder
	rig:AddTag(EmoteNpcRules.TAG)
end

-- Builds the NPCs into `parent`'s new EmoteNpcs folder, in the background.
function LobbyEmoters.build(parent: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "EmoteNpcs"
	folder.Parent = parent
	for _, spot in SPOTS do
		task.spawn(build, folder, spot)
	end
end

return LobbyEmoters

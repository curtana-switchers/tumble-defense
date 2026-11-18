--!strict
-- The look of a defense while it builds (Config.BUILD_TIME), a third of the time each. Base: a plank pad spreads over
-- its footprint. Framing: corner posts rise and beams join them. Structure: the model's own parts appear from the
-- surface outward while the pad fades; the frame comes off in a puff of dust when it's done. Works from the body's
-- outward axis, so floors, walls and ceilings are alike. Local to this client; joining mid-build starts part way.
-- A sold defense plays them backwards over Config.SELL_TIME (`reverse`): the frame goes up round it, the model
-- vanishes into the surface, the frame comes down, the pad shrinks away, and a puff of dust as it's gone.
-- Sounds (building only, not when joining past them): hammer knocks as the frame starts, a ding when it's done.
-- Juice (TrapJuice): over the build's last DROP_SHARE the model, raised, drops onto its pad and lands with a little
-- bounce and a ring of dust.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Effects = require(ReplicatedStorage.Shared.Effects)
local MatchClock = require(ReplicatedStorage.Shared.MatchClock)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local TrapJuice = require(script.Parent.TrapJuice)

local BuildStages = {}

-- On each of the model's parts while it builds: the Transparency it goes back to.
BuildStages.SOLID = "SolidTransparency"

local FRAMING_START = 1 / 3
local STRUCTURE_START = 2 / 3
local PART_FADE = 0.2 -- of the structure stage, for one part to appear
local PAD_THICK = 0.16
local POST_THICK = 0.4
local POST_INSET = 0.35
local BEAM_THICK = 0.24
local BEAM_DROP = 0.25 -- below the posts' tops, so their top faces don't share a plane
local BRACE_THICK = 0.16
local BRACE_MIN_HEIGHT = 3 -- a shorter frame has no diagonals
local POSTS_SHARE = 0.65 -- of the framing stage, for the posts; the beams take the rest
local MIN_HEIGHT = 2
local MAX_HEIGHT = 12
local PAD_COLOR = Color3.fromRGB(112, 82, 54)
local FRAME_COLOR = Color3.fromRGB(165, 124, 80)
local DUST_COLOR = Color3.fromRGB(190, 170, 140)
-- The drop: over the build's last DROP_SHARE, from DROP_HEIGHT of the model's height (DROP_MIN-DROP_MAX studs) up,
-- falling faster and faster; then a LAND_HOP stud bounce over LAND_TIME.
local DROP_SHARE = 1 / 3 -- the structure stage: it is raised before any part shows
local DROP_HEIGHT = 0.5
local DROP_MIN = 1.5
local DROP_MAX = 4
local LAND_HOP = 0.35
local LAND_TIME = 0.35

local function makePart(name: string, color: Color3, material: Enum.Material, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Color = color
	part.Material = material
	part.Size = Vector3.one * 0.05
	part.Transparency = 1
	part.Parent = parent
	return part
end

local function clamp01(value: number): number
	return math.clamp(value, 0, 1)
end

-- How far `part` reaches out along `up` from `origin`.
local function reach(part: BasePart, origin: Vector3, up: Vector3): number
	local half = part.Size / 2
	local extent = math.abs(part.CFrame.RightVector:Dot(up)) * half.X
		+ math.abs(part.CFrame.UpVector:Dot(up)) * half.Y
		+ math.abs(part.CFrame.LookVector:Dot(up)) * half.Z
	return (part.Position - origin):Dot(up) + extent
end

-- Plays the stages on `instance` until `buildEnd` (server time), or backwards until then when `reverse` (a sale).
-- `finished` gives the Transparency a part ends on, from the one it was built with. Returns a function that stops and
-- clears it all (a defense gone before it's done).
function BuildStages.play(
	instance: Instance,
	body: BasePart,
	buildEnd: number,
	finished: (part: BasePart, solid: number) -> number,
	reverse: boolean?
): () -> ()
	local base = body.CFrame * CFrame.new(0, -body.Size.Y / 2, 0)
	local origin, up = base.Position, base.UpVector

	-- Each part with the height it appears at; parts can still arrive while it builds.
	local heights: { [BasePart]: number } = {}
	local tallest = 0
	local function track(part: Instance)
		if part:IsA("BasePart") and not part:IsDescendantOf(body) and part ~= body and part.Transparency < 1 then
			part:SetAttribute(BuildStages.SOLID, part.Transparency)
			local outer = reach(part, origin, up)
			heights[part] = outer
			tallest = math.max(tallest, outer)
			part.Transparency = 1
		end
	end
	for _, part in instance:GetDescendants() do
		track(part)
	end
	local added = instance.DescendantAdded:Connect(track)

	local height = math.clamp(tallest, MIN_HEIGHT, MAX_HEIGHT)
	local frame = Instance.new("Folder")
	frame.Name = "BuildFrame"
	frame.Parent = workspace

	local pad = makePart("Pad", PAD_COLOR, Enum.Material.WoodPlanks, frame)
	local halfX = math.max(body.Size.X / 2 - POST_INSET, POST_THICK)
	local halfZ = math.max(body.Size.Z / 2 - POST_INSET, POST_THICK)
	local corners = {
		Vector3.new(-halfX, 0, -halfZ),
		Vector3.new(halfX, 0, -halfZ),
		Vector3.new(halfX, 0, halfZ),
		Vector3.new(-halfX, 0, halfZ),
	}
	local posts: { Part } = {}
	local beams: { Part } = {}
	local braces: { Part } = {}
	for i = 1, 4 do
		posts[i] = makePart("Post", FRAME_COLOR, Enum.Material.Wood, frame)
		beams[i] = makePart("Beam", FRAME_COLOR, Enum.Material.Wood, frame)
		if height >= BRACE_MIN_HEIGHT then
			braces[i] = makePart("Brace", FRAME_COLOR, Enum.Material.Wood, frame)
		end
	end

	-- Places `part` as a bar of `thick` from `from` to `to` (in the base's space); empty ones stay hidden.
	local function bar(part: Part, from: Vector3, to: Vector3, thick: number)
		local length = (to - from).Magnitude
		part.Transparency = if length < 0.05 then 1 else 0
		if length >= 0.05 then
			local a, b = base:PointToWorldSpace(from), base:PointToWorldSpace(to)
			part.Size = Vector3.new(thick, thick, length)
			part.CFrame =
				CFrame.lookAt((a + b) / 2, b, base.RightVector:Cross(b - a).Magnitude > 0.01 and base.RightVector or up)
		end
	end

	local model: Model? = if instance:IsA("Model") then instance else nil
	local dropFrom = math.clamp(tallest * DROP_HEIGHT, DROP_MIN, DROP_MAX)
	local function drop(progress: number)
		if model and not reverse then
			local s = clamp01((progress - (1 - DROP_SHARE)) / DROP_SHARE)
			TrapJuice.lift(model, up, if s <= 0 then 0 else dropFrom * (1 - s * s))
		end
	end

	local stepping: RBXScriptConnection
	local over = false
	local function stop()
		if over then
			return
		end
		over = true
		if model then
			TrapJuice.lift(model, up, 0)
		end
		stepping:Disconnect()
		added:Disconnect()
		for part in heights do
			local solid = part:GetAttribute(BuildStages.SOLID)
			part:SetAttribute(BuildStages.SOLID, nil)
			if typeof(solid) == "number" then
				part.Transparency = finished(part, solid)
			end
		end
		frame:Destroy()
	end

	local function show(progress: number)
		-- Base.
		local spread = clamp01(progress / FRAMING_START)
		spread = 1 - (1 - spread) * (1 - spread)
		pad.Size = Vector3.new((body.Size.X - 0.1) * spread + 0.05, PAD_THICK, (body.Size.Z - 0.1) * spread + 0.05)
		pad.CFrame = base * CFrame.new(0, PAD_THICK / 2 + 0.02, 0)
		local structure = clamp01((progress - STRUCTURE_START) / (1 - STRUCTURE_START))
		pad.Transparency = if structure >= 1 then 1 else structure

		-- Framing.
		local framing = clamp01((progress - FRAMING_START) / (STRUCTURE_START - FRAMING_START))
		local rise = clamp01(framing / POSTS_SHARE)
		local join = clamp01((framing - POSTS_SHARE) / (1 - POSTS_SHARE))
		local beamY = height - BEAM_DROP
		for i, corner in corners do
			local nextCorner = corners[i % 4 + 1]
			local top = Vector3.new(corner.X, beamY, corner.Z)
			local nextTop = Vector3.new(nextCorner.X, beamY, nextCorner.Z)
			bar(posts[i], corner, corner + Vector3.yAxis * height * rise, POST_THICK)
			bar(beams[i], top, top:Lerp(nextTop, join), BEAM_THICK)
			local brace = braces[i]
			if brace then
				bar(brace, corner, corner:Lerp(nextTop, join), BRACE_THICK)
			end
		end

		-- Structure: from the surface out.
		for part, outer in heights do
			local at = clamp01(outer / math.max(tallest, 0.01)) * (1 - PART_FADE)
			local shown = clamp01((structure - at) / PART_FADE)
			local solid = part:GetAttribute(BuildStages.SOLID)
			if typeof(solid) == "number" then
				part.Transparency = 1 - shown * (1 - solid)
			end
		end
	end

	local function progressNow(): number
		if reverse then
			return (buildEnd - MatchClock.now()) / Config.SELL_TIME
		end
		return 1 - (buildEnd - MatchClock.now()) / Config.BUILD_TIME
	end

	local framed = reverse or progressNow() >= FRAMING_START
	show(clamp01(progressNow()))
	drop(clamp01(progressNow()))
	stepping = RunService.RenderStepped:Connect(function()
		local progress = progressNow()
		if not framed and progress >= FRAMING_START then
			framed = true
			Sounds.play("BuildFrame", origin)
		end
		if not reverse and progress >= 1 then
			stop()
			Effects.burst(origin + up * height / 2, DUST_COLOR, 14, 10, 0.6)
			TrapJuice.dustRing(base, Vector2.new(body.Size.X, body.Size.Z) / 2)
			if model then
				TrapJuice.bounce(model, up, LAND_HOP, LAND_TIME)
			end
			Sounds.play("BuildDone", origin)
		elseif reverse and progress <= 0 then
			-- Gone: the server removes the model; it stays hidden till then.
			show(0)
			over = true
			stepping:Disconnect()
			added:Disconnect()
			frame:Destroy()
			Effects.burst(origin + up * height / 2, DUST_COLOR, 14, 10, 0.6)
		else
			show(clamp01(progress))
			drop(clamp01(progress))
		end
	end)
	return stop
end

return BuildStages

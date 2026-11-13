--!strict
-- The test range's readout (MatchRules.ATTR.Range only; RangeRules), on wooden boards in the world facing the hall.
-- Over each lane's mouth (or where its Sign attribute says) a board: its number, its dummy and the last dummy's time
-- to kill (seen from afar), then since the last reset its kills and average time to kill, damage and DPS, crowd
-- control and statuses added (only up close). Over each station's Go to spot, its icon and name. In the Practice
-- Yard (PracticeRules) a trap lane's title carries its owner's name (or OPEN), the weapon dummies' read DUMMY, and
-- each lane's reset prompt (PracticeService, on its PracticeReset button) shows only to the lane's owner. The player's own weapon numbers are in the Sandbox menu's Stats tab (SandboxMenu).
-- Local only.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Icons = require(ReplicatedStorage.Shared.Icons)
local Players = game:GetService("Players")
local PracticeRules = require(ReplicatedStorage.Shared.PracticeRules)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local RangeRules = require(ReplicatedStorage.Shared.RangeRules)
local Ui = require(ReplicatedStorage.Shared.Ui)

local COLOR = Ui.COLOR
-- Signs are wooden boards in the world, their face toward the hall (no floating text: playtest 2026-11-05).
local BOARD_COLOR = Color3.fromHex("4A2F1E")
local PIXELS_PER_STUD = 40
-- A lane's board, over the balcony above its mouth (or where its Sign attribute says). Its title and dummy read
-- from the hall; its numbers only up close.
local SIGN_OFFSET = Vector3.new(0, 22, -6)
local SIGN_SIZE = Vector2.new(10, 5.5)
local TITLE_DISTANCE = 150
local NUMBERS_DISTANCE = 60
local NUMBER_LINES = 5
-- A station's board, over its Go to spot (in the hall, under the lane boards).
local STATION_OFFSET = Vector3.new(0, 9, 0)
local STATION_SIZE = Vector2.new(9, 2)
-- How long a new time to kill shows gold.
local FRESH_TIME = 2

local RangeLanes = {}

local function seconds(value: unknown): string
	return if typeof(value) == "number" then `{string.format("%.1f", value)} s` else "-"
end

local function number(value: unknown): number
	return if typeof(value) == "number" then value else 0
end

-- The sign text under the title, one entry per line ("" = blank).
local function signLines(state: Instance, lane: number): { string }
	local function get(field: string): unknown
		return state:GetAttribute(RangeRules.laneAttr(lane, field))
	end
	local dummy = get("Dummy")
	if typeof(dummy) ~= "string" then
		return { "empty" }
	end
	local ttk = get("Ttk")
	local statuses = get("Statuses")
	local leaks = get("Leaks")
	return {
		if typeof(ttk) == "number" then `{dummy} · TTK {seconds(ttk)}` else dummy,
		`{number(get("Kills"))} kills · avg TTK {seconds(get("TtkAvg"))}`,
		`{number(get("Damage"))} damage · {string.format("%.1f", number(get("Dps")))} DPS`,
		`Stun {seconds(get("Stun"))} · Knocked {seconds(get("Knocked"))} ({number(get("Knocks"))})`,
		-- The Core stand-in's lane: what got through.
		if typeof(leaks) == "number"
			then `Slowed {seconds(get("Slow"))} · {leaks} leaked · Core -{number(get("CoreDamage"))}`
			else `Slowed {seconds(get("Slow"))}`,
		if typeof(statuses) == "string" and statuses ~= "" then statuses else "no statuses",
	}
end

-- A board at `cframe` (its -Z face drawn), not in the way of players, rays or the camera's view behind it.
local function board(parent: Instance, name: string, cframe: CFrame, size: Vector2): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Color, p.Material = BOARD_COLOR, Enum.Material.Wood
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Size = Vector3.new(size.X, size.Y, 0.4)
	p.CFrame = cframe
	p.Parent = parent
	return p
end

-- A face for `part` shown within `distance` studs.
local function face(part: Part, name: string, distance: number): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Name = name
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PIXELS_PER_STUD
	gui.MaxDistance = distance
	gui.LightInfluence = 0
	gui.Parent = part
	return gui
end

-- Text in `parent` at pixel box (x, y, w, h), up to `size` pixels.
local function text(parent: Instance, name: string, x: number, y: number, w: number, h: number, size: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromOffset(x, y)
	label.Size = UDim2.fromOffset(w, h)
	label.Font = Ui.FONT
	label.TextScaled = true
	label.TextColor3 = COLOR.Cream
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = size
	limit.Parent = label
	label.Parent = parent
	return label
end

local function buildSigns(state: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "RangeLanes"
	-- Boards face the hall: the way the stations' Go to spots look, turned round (south on the authored map).
	local turn = CFrame.identity
	local firstSpot = state:GetAttribute(RangeRules.spotAttr(1, "At"))
	if typeof(firstSpot) == "CFrame" then
		turn = CFrame.lookAlong(Vector3.zero, -firstSpot.LookVector)
	end
	local signs: { { title: TextLabel, dummy: TextLabel, lines: { TextLabel } } } = {}
	local practice = state:GetAttribute(PracticeRules.ATTR.Practice) == true
	for lane = 1, state:GetAttribute(RangeRules.ATTR.Lanes) :: number? or 0 do
		local at = state:GetAttribute(RangeRules.laneAttr(lane, "At"))
		if typeof(at) ~= "Vector3" then
			continue
		end
		local signAt = state:GetAttribute(RangeRules.laneAttr(lane, "Sign"))
		local position = if typeof(signAt) == "Vector3" then signAt else at + SIGN_OFFSET
		-- A sign set off from its spawn toward the hall faces the hall (a station on the hall's south side faces
		-- north; a Practice Yard lane's, the hub, along whichever axis it is set off on); one straight over its spawn
		-- (a still dummy's) takes the stations' way.
		local away = position - at
		local facing = if math.abs(away.X) <= 0.5 and math.abs(away.Z) <= 0.5
			then turn
			elseif math.abs(away.Z) >= math.abs(away.X) then CFrame.lookAlong(
				Vector3.zero,
				Vector3.new(0, 0, math.sign(away.Z))
			)
			else CFrame.lookAlong(Vector3.zero, Vector3.new(math.sign(away.X), 0, 0))
		local part = board(folder, `Lane{lane}`, CFrame.new(position) * facing, SIGN_SIZE)
		local width, height = SIGN_SIZE.X * PIXELS_PER_STUD, SIGN_SIZE.Y * PIXELS_PER_STUD
		-- Its number and dummy, read from afar.
		local titleFace = face(part, "Title", TITLE_DISTANCE)
		Icons.make(titleFace, "Chart", 48).Position = UDim2.fromOffset(12 + 24, 32)
		local title = text(titleFace, "Title", 72, 4, width - 84, 56, 56)
		title.Text = `LANE {lane}`
		title.TextColor3 = COLOR.Brass
		title.TextXAlignment = Enum.TextXAlignment.Left
		local dummy = text(titleFace, "Dummy", 12, 62, width - 24, 34, 34)
		-- Its numbers, up close.
		local numbersFace = face(part, "Numbers", NUMBERS_DISTANCE)
		local lines = {}
		local lineHeight = (height - 104) / NUMBER_LINES
		for i = 1, NUMBER_LINES do
			lines[i] = text(numbersFace, `Line{i}`, 12, 100 + (i - 1) * lineHeight, width - 24, lineHeight - 2, 24)
		end
		signs[lane] = { title = title, dummy = dummy, lines = lines }
	end
	-- Over each station (RangeRules spots): its icon and name.
	for spot = 1, state:GetAttribute(RangeRules.ATTR.Spots) :: number? or 0 do
		local at = state:GetAttribute(RangeRules.spotAttr(spot, "At"))
		local name = state:GetAttribute(RangeRules.spotAttr(spot, "Station"))
		local icon = state:GetAttribute(RangeRules.spotAttr(spot, "Icon"))
		if typeof(at) ~= "CFrame" or typeof(name) ~= "string" then
			continue
		end
		-- Facing out of its station, to the hall.
		local part = board(
			folder,
			`Station{spot}`,
			CFrame.new(at.Position + STATION_OFFSET) * CFrame.lookAlong(Vector3.zero, -at.LookVector),
			STATION_SIZE
		)
		local gui = face(part, "Name", TITLE_DISTANCE)
		local width, height = STATION_SIZE.X * PIXELS_PER_STUD, STATION_SIZE.Y * PIXELS_PER_STUD
		local left = 12
		if typeof(icon) == "string" and Icons.has(icon) then
			local size = height - 16
			Icons.make(gui, icon :: Icons.Kind, size).Position = UDim2.fromOffset(12 + size / 2, height / 2)
			left = size + 24
		end
		local plate = text(gui, "Name", left, 6, width - left - 12, height - 12, 56)
		plate.Text = name
		plate.TextColor3 = COLOR.Brass
		plate.TextXAlignment = Enum.TextXAlignment.Left
	end
	folder.Parent = workspace

	RunService.Heartbeat:Connect(function()
		local time = workspace:GetServerTimeNow()
		if practice then
			local me = Players.LocalPlayer.UserId
			for _, button in CollectionService:GetTagged("PracticeReset") do
				local prompt = button:FindFirstChild("ResetPrompt")
				local lane = button:GetAttribute("Lane")
				if prompt and prompt:IsA("ProximityPrompt") and typeof(lane) == "number" then
					prompt.Enabled = state:GetAttribute(PracticeRules.laneAttr(lane, "Owner")) == me
				end
			end
		end
		for lane, sign in signs do
			if practice then
				local owner = state:GetAttribute(PracticeRules.laneAttr(lane, "Owner"))
				local who = if typeof(owner) == "number" then Players:GetPlayerByUserId(owner) else nil
				sign.title.Text = if lane > Config.PRACTICE.lanes
					then "DUMMY"
					elseif who then `LANE {lane} · {string.upper(who.DisplayName)}`
					else `LANE {lane} · OPEN`
			end
			local texts = signLines(state, lane)
			sign.dummy.Text = texts[1]
			for i, line in sign.lines do
				line.Text = texts[i + 1] or ""
			end
			local ttkAt = state:GetAttribute(RangeRules.laneAttr(lane, "TtkAt"))
			local fresh = typeof(ttkAt) == "number" and time - ttkAt < FRESH_TIME
			sign.dummy.TextColor3 = if fresh then COLOR.Coin else COLOR.Cream
		end
	end)
end

function RangeLanes.start()
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
	if state:GetAttribute(MatchRules.ATTR.Range) ~= true then
		return
	end
	buildSigns(state)
end

return RangeLanes

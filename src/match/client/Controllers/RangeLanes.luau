--!strict
-- The test range's readout (MatchRules.ATTR.Range only; RangeRules). Over each lane's mouth (or where its Sign
-- attribute says) a sign: its number, its dummy and the last dummy's time to kill, then since the last reset its
-- kills and average time to kill, damage and DPS, crowd control and statuses added. Over each station's Go to
-- spot, its icon and name. The player's own weapon numbers are in the Sandbox menu's Stats tab (SandboxMenu).
-- Local only.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Icons = require(ReplicatedStorage.Shared.Icons)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local RangeRules = require(ReplicatedStorage.Shared.RangeRules)
local Ui = require(ReplicatedStorage.Shared.Ui)

local COLOR = Ui.COLOR
-- Above the balcony over the lane mouths.
local SIGN_OFFSET = Vector3.new(0, 22, -6)
local SIGN_SIZE = UDim2.fromOffset(300, 150)
local SIGN_LINES = 6
-- A station's sign, over its Go to spot (in the hall, under the lane signs).
local STATION_OFFSET = Vector3.new(0, 9, 0)
local STATION_SIZE = UDim2.fromOffset(260, 48)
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
	return {
		if typeof(ttk) == "number" then `{dummy} · TTK {seconds(ttk)}` else dummy,
		`{number(get("Kills"))} kills · avg TTK {seconds(get("TtkAvg"))}`,
		`{number(get("Damage"))} damage · {string.format("%.1f", number(get("Dps")))} DPS`,
		`Stun {seconds(get("Stun"))} · Knocked {seconds(get("Knocked"))} ({number(get("Knocks"))})`,
		`Slowed {seconds(get("Slow"))}`,
		if typeof(statuses) == "string" and statuses ~= "" then statuses else "no statuses",
	}
end

-- An invisible part at `position` for a sign to float on.
local function anchorAt(name: string, position: Vector3): Part
	local anchor = Instance.new("Part")
	anchor.Name = name
	anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = true, false, false, false
	anchor.Transparency = 1
	anchor.Size = Vector3.one
	anchor.Position = position
	return anchor
end

local function buildSigns(state: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "RangeLanes"
	local signs: { { title: TextLabel, lines: { TextLabel } } } = {}
	for lane = 1, state:GetAttribute(RangeRules.ATTR.Lanes) :: number? or 0 do
		local at = state:GetAttribute(RangeRules.laneAttr(lane, "At"))
		if typeof(at) ~= "Vector3" then
			continue
		end
		local signAt = state:GetAttribute(RangeRules.laneAttr(lane, "Sign"))
		local anchor = anchorAt(`Lane{lane}`, if typeof(signAt) == "Vector3" then signAt else at + SIGN_OFFSET)
		local gui = Instance.new("BillboardGui")
		gui.LightInfluence = 0
		gui.Size = SIGN_SIZE
		gui.MaxDistance = 250
		gui.Adornee = anchor
		local share = 1 / (SIGN_LINES + 1.5)
		-- A sign in the world: its text fills its lines.
		local title = Ui.label(gui, "Title", `LANE {lane}`)
		title.TextScaled = true
		title.Size = UDim2.fromScale(1, share * 1.5)
		title.TextColor3 = COLOR.Brass
		local lines = {}
		for i = 1, SIGN_LINES do
			local line = Ui.label(gui, `Line{i}`)
			line.TextScaled = true
			line.Position = UDim2.fromScale(0, share * (i + 0.5))
			line.Size = UDim2.fromScale(1, share)
			lines[i] = line
		end
		gui.Parent = anchor
		anchor.Parent = folder
		signs[lane] = { title = title, lines = lines }
	end
	-- Over each station (RangeRules spots): its icon and name.
	for spot = 1, state:GetAttribute(RangeRules.ATTR.Spots) :: number? or 0 do
		local at = state:GetAttribute(RangeRules.spotAttr(spot, "At"))
		local name = state:GetAttribute(RangeRules.spotAttr(spot, "Station"))
		local icon = state:GetAttribute(RangeRules.spotAttr(spot, "Icon"))
		if typeof(at) ~= "CFrame" or typeof(name) ~= "string" then
			continue
		end
		local anchor = anchorAt(`Station{spot}`, at.Position + STATION_OFFSET)
		local gui = Instance.new("BillboardGui")
		gui.LightInfluence = 0
		gui.Size = STATION_SIZE
		gui.MaxDistance = 250
		gui.Adornee = anchor
		local plate = Ui.label(gui, "Name", name)
		plate.TextScaled = true
		plate.TextColor3 = COLOR.Brass
		local height = STATION_SIZE.Y.Offset
		if typeof(icon) == "string" and Icons.has(icon) then
			Icons.make(gui, icon :: Icons.Kind, height).Position = UDim2.new(0, height / 2, 0.5, 0)
			plate.Position = UDim2.fromOffset(height + 4, 0)
			plate.Size = UDim2.new(1, -height - 4, 1, 0)
		else
			plate.Size = UDim2.fromScale(1, 1)
		end
		plate.TextXAlignment = Enum.TextXAlignment.Left
		gui.Parent = anchor
		anchor.Parent = folder
	end
	folder.Parent = workspace

	RunService.Heartbeat:Connect(function()
		local time = workspace:GetServerTimeNow()
		for lane, sign in signs do
			local texts = signLines(state, lane)
			for i, line in sign.lines do
				line.Text = texts[i] or ""
			end
			local ttkAt = state:GetAttribute(RangeRules.laneAttr(lane, "TtkAt"))
			local fresh = typeof(ttkAt) == "number" and time - ttkAt < FRESH_TIME
			sign.lines[1].TextColor3 = if fresh then COLOR.Coin else COLOR.Cream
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

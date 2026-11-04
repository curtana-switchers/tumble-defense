--!strict
-- The test range's readout (MatchRules.ATTR.Range only; RangeRules). Over each lane's mouth a sign: its number,
-- its dummy and the last dummy's time to kill, then since the last reset its kills and average time to kill,
-- damage and DPS, crowd control and statuses added. At the left edge a RANGE panel: the player's damage, hits
-- and DPS with each weapon they hit dummies with, a Reset button (RequestRangeReset: every lane and their own
-- weapons) and Hide, which folds it down to a Stats button. Local only.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local RangeRules = require(ReplicatedStorage.Shared.RangeRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local Ui = require(ReplicatedStorage.Shared.Ui)

local COLOR = Ui.COLOR
-- Above the balcony over the lane mouths.
local SIGN_OFFSET = Vector3.new(0, 22, -6)
local SIGN_SIZE = UDim2.fromOffset(300, 150)
local SIGN_LINES = 6
-- How long a new time to kill shows gold.
local FRESH_TIME = 2
local PANEL_WIDTH = 320
local LINE = 20
local BUTTON = 34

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

local function buildSigns(state: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "RangeLanes"
	local signs: { { title: TextLabel, lines: { TextLabel } } } = {}
	for lane = 1, state:GetAttribute(RangeRules.ATTR.Lanes) :: number? or 0 do
		local at = state:GetAttribute(RangeRules.laneAttr(lane, "At"))
		if typeof(at) ~= "Vector3" then
			continue
		end
		local anchor = Instance.new("Part")
		anchor.Name = `Lane{lane}`
		anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = true, false, false, false
		anchor.Transparency = 1
		anchor.Size = Vector3.one
		anchor.Position = at + SIGN_OFFSET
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

local function buildPanel(player: Player)
	local reset = Remotes.get("RequestRangeReset")
	local weapons: { Types.WeaponId } = {}
	for weapon in Config.WEAPONS do
		table.insert(weapons, weapon)
	end
	table.sort(weapons, function(a, b)
		return Config.WEAPONS[a].order < Config.WEAPONS[b].order
	end)

	local screen = Ui.screen("RangeReadout")
	local panel = Ui.menu(screen, "Range", "RANGE")
	panel.AnchorPoint = Vector2.new(0, 0.5)
	panel.Position = UDim2.new(0, Ui.MARGIN, 0.5, 0)
	Ui.legacyScaled(panel)
	local note = Ui.line(panel, "Note", 26, 16, "Your weapons on dummies · lanes on their signs", "Small")
	note.TextColor3 = COLOR.Brass
	local empty = Ui.line(panel, "Empty", 0, LINE, "Hit a dummy to see your numbers")
	local rows: { [Types.WeaponId]: TextLabel } = {}
	for _, weapon in weapons do
		local row = Ui.line(panel, weapon, 0, LINE)
		row.TextXAlignment = Enum.TextXAlignment.Left
		rows[weapon] = row
	end
	local resetButton = Ui.button(panel, "Reset", "Reset stats")
	Ui.paint(resetButton, COLOR.Bad)
	local hideButton = Ui.button(panel, "Hide", "Hide")

	local shown = true
	local showButton = Ui.button(screen, "Show", "Stats")
	showButton.AnchorPoint = Vector2.new(0, 0.5)
	showButton.Position = panel.Position
	Ui.legacyScaled(showButton)
	resetButton.Activated:Connect(function()
		reset:FireServer()
	end)
	hideButton.Activated:Connect(function()
		shown = false
	end)
	showButton.Activated:Connect(function()
		shown = true
	end)
	screen.Parent = player:WaitForChild("PlayerGui")

	RunService.Heartbeat:Connect(function()
		panel.Visible, showButton.Visible = shown, not shown
		local button = Ui.tap(BUTTON)
		showButton.Size = UDim2.fromOffset(110, button)
		if not shown then
			return
		end
		local y = 48
		local any = false
		for _, weapon in weapons do
			local row = rows[weapon]
			local damage = player:GetAttribute(RangeRules.weaponAttr(weapon, "Damage"))
			row.Visible = typeof(damage) == "number"
			if not row.Visible then
				continue
			end
			any = true
			local hits = number(player:GetAttribute(RangeRules.weaponAttr(weapon, "Hits")))
			local dps = number(player:GetAttribute(RangeRules.weaponAttr(weapon, "Dps")))
			row.Text =
				`{Config.WEAPONS[weapon].displayName}: {damage} dmg · {hits} hits · {string.format("%.1f", dps)} DPS`
			row.Position = UDim2.fromOffset(Ui.PAD, y)
			y += LINE + 2
		end
		empty.Visible = not any
		if not any then
			empty.Position = UDim2.fromOffset(Ui.PAD, y)
			y += LINE + 2
		end
		y += Ui.GAP
		Ui.placeInRow(resetButton, PANEL_WIDTH, 1, 2, y, button)
		Ui.placeInRow(hideButton, PANEL_WIDTH, 2, 2, y, button)
		panel.Size = UDim2.fromOffset(PANEL_WIDTH, y + button + Ui.PAD)
	end)
end

function RangeLanes.start()
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
	if state:GetAttribute(MatchRules.ATTR.Range) ~= true then
		return
	end
	buildSigns(state)
	buildPanel(Players.LocalPlayer)
end

return RangeLanes

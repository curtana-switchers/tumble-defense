--!strict
-- The test range's lane signs (MatchRules.ATTR.Range only): over each lane's mouth, its number, its dummy
-- (RangeRules) and the last dummy's time to kill. Local only.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local RangeRules = require(ReplicatedStorage.Shared.RangeRules)
local Ui = require(ReplicatedStorage.Shared.Ui)

-- Above the balcony over the lane mouths.
local SIGN_OFFSET = Vector3.new(0, 20, -6)
local SIGN_SIZE = UDim2.fromOffset(220, 72)
-- How long a new time to kill shows gold.
local FRESH_TIME = 2

local RangeLanes = {}

function RangeLanes.start()
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
	if state:GetAttribute(MatchRules.ATTR.Range) ~= true then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "RangeLanes"
	local signs: { { title: TextLabel, info: TextLabel } } = {}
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
		local title = Ui.label(gui, "Title", `LANE {lane}`)
		title.Size = UDim2.fromScale(1, 0.5)
		title.TextColor3 = Ui.COLOR.Brass
		local info = Ui.label(gui, "Info")
		info.Position = UDim2.fromScale(0, 0.5)
		info.Size = UDim2.fromScale(1, 0.5)
		gui.Parent = anchor
		anchor.Parent = folder
		signs[lane] = { title = title, info = info }
	end
	folder.Parent = workspace

	RunService.Heartbeat:Connect(function()
		local time = workspace:GetServerTimeNow()
		for lane, sign in signs do
			local dummy = state:GetAttribute(RangeRules.laneAttr(lane, "Dummy"))
			local ttk = state:GetAttribute(RangeRules.laneAttr(lane, "Ttk"))
			local ttkAt = state:GetAttribute(RangeRules.laneAttr(lane, "TtkAt"))
			local text = if typeof(dummy) == "string" then dummy else "empty"
			if typeof(ttk) == "number" then
				text ..= ` · TTK {string.format("%.1f", ttk)} s`
			end
			sign.info.Text = text
			local fresh = typeof(ttkAt) == "number" and time - ttkAt < FRESH_TIME
			sign.info.TextColor3 = if fresh then Ui.COLOR.Coin else Ui.COLOR.Cream
		end
	end)
end

return RangeLanes

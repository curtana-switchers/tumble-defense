--!strict
-- An enemy portal (PortalRules; a marker from MapService.addPortals) drawn by PortalLook: hidden until its lane opens,
-- a thin tear in the build phase, torn open (with a flash) as combat starts and pulled shut after it
-- (PortalRules.state from MatchState's Phase, OpenLanes, NewLane and Range).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Detail = require(ReplicatedStorage.Shared.Detail)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local PortalLook = require(script.Parent.Parent.PortalLook)
local PortalRules = require(ReplicatedStorage.Shared.PortalRules)
local Types = require(ReplicatedStorage.Shared.Types)

local ATTR = MatchRules.ATTR
-- Seconds to tear open (overshooting), to pull shut, to appear out of the ground and to sink back.
local OPEN_TIME = 0.9
local CLOSE_TIME = 0.7
local APPEAR_TIME = 0.6
local VANISH_TIME = 0.5
-- Past this far from the camera its tunnel, stars and rocks stand still.
local FAR = 300

local function easeOutBack(t: number): number
	local c = 1.7
	return 1 + (c + 1) * (t - 1) ^ 3 + c * (t - 1) ^ 2
end
local function easeInOut(t: number): number
	return if t < 0.5 then 4 * t ^ 3 else 1 - (-2 * t + 2) ^ 3 / 2
end
local function easeOut(t: number): number
	return 1 - (1 - t) ^ 3
end

-- A value easing from `from` to `to` over `time` from `start`.
type Channel = { from: number, to: number, start: number, time: number, ease: (number) -> number }

local function valueOf(channel: Channel, now: number): (number, boolean)
	local t = math.clamp((now - channel.start) / channel.time, 0, 1)
	return channel.from + (channel.to - channel.from) * channel.ease(t), t >= 1
end

local container: Folder? = nil
local function folder(): Folder
	if not (container and container.Parent) then
		local made = Instance.new("Folder")
		made.Name = "EnemyPortals"
		made.Parent = workspace
		container = made
	end
	return container :: Folder
end

return function(marker: Instance): Types.Cleanup
	if not marker:IsA("BasePart") then
		return function() end
	end
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
	local function number(name: string, default: number): number
		local value = marker:GetAttribute(name)
		return if typeof(value) == "number" then value else default
	end
	local index = number(PortalRules.ATTR.Spawn, 1)
	local look = PortalLook.new(
		marker.CFrame,
		number(PortalRules.ATTR.Height, PortalRules.HEIGHT),
		number(PortalRules.ATTR.HalfWidth, PortalRules.HALF_WIDTH),
		index,
		folder()
	)
	local now = os.clock()
	local open: Channel = { from = 0, to = 0, start = now, time = 1, ease = easeOut }
	local presence: Channel = { from = 0, to = 0, start = now, time = 1, ease = easeOut }

	local function current(): PortalRules.State
		return PortalRules.state(
			index,
			state:GetAttribute(ATTR.Phase),
			state:GetAttribute(ATTR.OpenLanes),
			state:GetAttribute(ATTR.NewLane),
			state:GetAttribute(ATTR.Range)
		)
	end
	local function retarget(channel: Channel, to: number, time: number, ease: (number) -> number)
		if channel.to == to then
			return
		end
		local t = os.clock()
		channel.from = valueOf(channel, t)
		channel.to, channel.start, channel.time, channel.ease = to, t, time, ease
	end
	local function update()
		local shows = current()
		local opening = shows == "Open" and open.to == 0
		retarget(
			presence,
			if shows == "Hidden" then 0 else 1,
			if shows == "Hidden" then VANISH_TIME else APPEAR_TIME,
			if shows == "Hidden" then easeInOut else easeOut
		)
		retarget(
			open,
			if shows == "Open" then 1 else 0,
			if shows == "Open" then OPEN_TIME else CLOSE_TIME,
			if shows == "Open" then easeOutBack else easeInOut
		)
		if opening then
			look.flash(os.clock())
		end
	end
	-- Already in its state when it first shows (a rejoin mid-combat), no animation.
	do
		local shows = current()
		presence.from = if shows == "Hidden" then 0 else 1
		presence.to = presence.from
		open.from = if shows == "Open" then 1 else 0
		open.to = open.from
	end

	local connections = {}
	for _, name in { ATTR.Phase, ATTR.OpenLanes, ATTR.NewLane, ATTR.Range } do
		table.insert(connections, state:GetAttributeChangedSignal(name):Connect(update))
	end
	local shownOpen, shownPresence = -1, -1
	table.insert(
		connections,
		RunService.RenderStepped:Connect(function()
			local t = os.clock()
			local o = valueOf(open, t)
			local p = valueOf(presence, t)
			if o ~= shownOpen or p ~= shownPresence then
				shownOpen, shownPresence = o, p
				look.model.Parent = if p > 0 then folder() else nil
				if p > 0 then
					look.pose(math.max(o, 0), p)
				end
			end
			local camera = workspace.CurrentCamera
			if p > 0 and camera and (camera.CFrame.Position - marker.Position).Magnitude < FAR then
				look.step(t, camera.CFrame.Position, Detail.low())
			end
		end)
	)

	return function()
		for _, connection in connections do
			connection:Disconnect()
		end
		look.destroy()
	end
end

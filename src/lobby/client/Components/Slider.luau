--!strict
-- A conveyor's load (LobbyWings: the crates along a map wing's end wall), moved on this client only so nothing
-- replicates. The tagged Model's children (parts or models) ride `SlideBy` (a world vector) in `SlideTime` seconds
-- and start over; each is built where it stands at clock 0, `SlidePhase` (0 to 1) of the way along. The place comes
-- from this client's os.clock (LowMotion's too), so clients don't agree on it: decoration, nothing rides it. Still while the camera is over `SlideReach` studs away and with
-- Moving parts Off; in low detail moved by LowMotion's stepper while in view instead.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local LowMotion = require(ReplicatedStorage.Shared.LowMotion)
local Types = require(ReplicatedStorage.Shared.Types)

local REACH = 200

return function(instance: Instance): Types.Cleanup
	local by = instance:GetAttribute("SlideBy")
	local period = instance:GetAttribute("SlideTime")
	if typeof(by) ~= "Vector3" or type(period) ~= "number" or period <= 0 then
		return function() end
	end
	local reachSet = instance:GetAttribute("SlideReach")
	local reach = if type(reachSet) == "number" then reachSet else REACH
	local parts: { BasePart } = {}
	local built: { CFrame } = {}
	local phases: { number } = {}
	local middle = Vector3.zero
	for _, rider in instance:GetChildren() do
		local phaseSet = rider:GetAttribute("SlidePhase")
		local phase = if type(phaseSet) == "number" then phaseSet else 0
		local own: { Instance } = rider:GetDescendants()
		table.insert(own, rider)
		for _, d in own do
			if d:IsA("BasePart") then
				table.insert(parts, d)
				table.insert(built, d.CFrame)
				table.insert(phases, phase)
				middle += d.Position
			end
		end
	end
	if #parts == 0 then
		return function() end
	end
	middle = middle / #parts
	local frames: { CFrame } = table.create(#parts)
	local function pose(now: number)
		local turn = now / period
		for i, cframe in built do
			local phase = phases[i]
			frames[i] = cframe + by * ((turn + phase) % 1 - phase)
		end
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	local connection = RunService.Heartbeat:Connect(function()
		local camera = workspace.CurrentCamera
		if LowMotion.mode() ~= "Full" or not camera or (camera.CFrame.Position - middle).Magnitude > reach then
			return
		end
		pose(os.clock())
	end)
	local stopLow = LowMotion.add(middle, pose, nil, reach)
	return function()
		connection:Disconnect()
		stopLow()
	end
end

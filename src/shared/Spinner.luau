--!strict
-- A spinning part group, turned on this client only so nothing replicates: the Spinner component of both places
-- (a map's propellers, gears and weathervanes, MapKit.spinner; the lobby's gear train and wing machinery, LobbyWorks and LobbyWings). The tagged
-- instance is a Model (its PrimaryPart is the hub) or a single BasePart (its own hub); every part turns round the
-- hub's local `SpinAxis` at `SpinRate` radians a second. The angle comes from the clock, not from counted frames, so
-- spinners bound at different times stay in step (meshing gears). With `SpinSwing` (radians) it swings that far each
-- way instead (a pendulum), `SpinRate` its sine's rate. Still while the camera is over `SpinReach` studs away (REACH
-- when not set) and with Moving parts Off; in low detail moved by LowMotion's stepper while in view instead.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local LowMotion = require(ReplicatedStorage.Shared.LowMotion)
local Types = require(ReplicatedStorage.Shared.Types)

local REACH = 400

return function(instance: Instance): Types.Cleanup
	local hub = if instance:IsA("Model") then instance.PrimaryPart elseif instance:IsA("BasePart") then instance else nil
	local axis = instance:GetAttribute("SpinAxis")
	local rate = instance:GetAttribute("SpinRate")
	if not hub or typeof(axis) ~= "Vector3" or type(rate) ~= "number" then
		return function() end
	end
	local swingSet = instance:GetAttribute("SpinSwing")
	local swing = if type(swingSet) == "number" then swingSet else nil
	local reachSet = instance:GetAttribute("SpinReach")
	local reach = if type(reachSet) == "number" then reachSet else REACH
	local base = hub.CFrame
	local parts: { BasePart } = {}
	local offsets: { CFrame } = {}
	if instance:IsA("BasePart") then
		table.insert(parts, instance)
		table.insert(offsets, CFrame.identity)
	end
	for _, d in instance:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
			table.insert(offsets, base:ToObjectSpace(d.CFrame))
		end
	end
	local unit = axis.Unit
	local frames: { CFrame } = table.create(#parts)
	local function pose(now: number)
		local angle = if swing then swing * math.sin(rate * now) else (rate * now) % (2 * math.pi)
		local turned = base * CFrame.fromAxisAngle(unit, angle)
		for i, offset in offsets do
			frames[i] = turned * offset
		end
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	local connection = RunService.Heartbeat:Connect(function()
		local camera = workspace.CurrentCamera
		if LowMotion.mode() ~= "Full" or not camera or (camera.CFrame.Position - base.Position).Magnitude > reach then
			return
		end
		pose(os.clock())
	end)
	local stopLow = LowMotion.add(hub, pose, nil, reach)
	return function()
		connection:Disconnect()
		stopLow()
	end
end

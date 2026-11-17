--!strict
-- A map's spinning part group (MapKit.spinner: a propeller, a gear, a weathervane), turned on this client only so
-- nothing replicates. The tagged Model's PrimaryPart is the hub; every part turns round the hub's local `SpinAxis`
-- at `SpinRate` radians a second. Still in low detail (Detail) and while the camera is over REACH studs away.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Detail = require(ReplicatedStorage.Shared.Detail)
local Types = require(ReplicatedStorage.Shared.Types)

local REACH = 400

return function(instance: Instance): Types.Cleanup
	local hub = if instance:IsA("Model") then instance.PrimaryPart else nil
	local axis = instance:GetAttribute("SpinAxis")
	local rate = instance:GetAttribute("SpinRate")
	if not hub or typeof(axis) ~= "Vector3" or type(rate) ~= "number" then
		return function() end
	end
	local base = hub.CFrame
	local parts: { BasePart } = {}
	local offsets: { CFrame } = {}
	for _, d in instance:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
			table.insert(offsets, base:ToObjectSpace(d.CFrame))
		end
	end
	local unit = axis.Unit
	local angle = 0
	local frames: { CFrame } = table.create(#parts)
	local connection = RunService.Heartbeat:Connect(function(dt)
		local camera = workspace.CurrentCamera
		if Detail.low() or not camera or (camera.CFrame.Position - base.Position).Magnitude > REACH then
			return
		end
		angle = (angle + rate * dt) % (2 * math.pi)
		local turned = base * CFrame.fromAxisAngle(unit, angle)
		for i, offset in offsets do
			frames[i] = turned * offset
		end
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end)
	return function()
		connection:Disconnect()
	end
end

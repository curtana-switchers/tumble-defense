--!strict
-- The VIP lounge's Core statue (LobbyDecor): turns the crystal and its goblins slowly round over the plinth and
-- bobs them, rocks the clinging goblin round its hands, swings the hanging one round its hand and tumbles the
-- falling one head over heels, and pulses the crystal's light. Timed by server time, so everyone sees the same.
-- Local to this client (the server's parts stay at rest); idle while the camera is far away.
local RunService = game:GetService("RunService")

local SPIN = math.rad(12) -- per second, round the vertical
local BOB_HEIGHT = 0.4
local BOB_PERIOD = 3.5
local ROCK = { angle = math.rad(7), period = 2.2 }
local SWING = { angle = math.rad(14), period = 2.6 }
local TUMBLE = math.rad(110) -- per second
local GLOW = { brightness = 1.5, pulse = 0.4, period = 3.5 }
local FAR = 220 -- studs from the camera past which it stops

type Mover = { parts: { BasePart }, offsets: { CFrame }, rest: CFrame, motion: string }

local function wave(t: number, period: number): number
	return math.sin(t / period * 2 * math.pi)
end

return function(instance: Instance): () -> ()
	local pivotPart = if instance:IsA("Model") then instance.PrimaryPart else nil
	local crystal = instance:FindFirstChild("Crystal")
	if not pivotPart or not crystal or not crystal:IsA("BasePart") then
		warn(`[CoreStatue] {instance:GetFullName()} needs a Pivot and a Crystal`)
		return function() end
	end
	local pivot = pivotPart.CFrame
	local light = crystal:FindFirstChildOfClass("PointLight")
	local movers: { Mover } = {
		{ parts = { crystal }, offsets = { CFrame.identity }, rest = pivot:ToObjectSpace(crystal.CFrame), motion = "" },
	}
	for _, child in instance:GetChildren() do
		local grip = if child:IsA("Model") then child.PrimaryPart else nil
		local motion = child:GetAttribute("Motion")
		if grip and typeof(motion) == "string" then
			local mover: Mover = { parts = {}, offsets = {}, rest = pivot:ToObjectSpace(grip.CFrame), motion = motion }
			for _, p in child:GetChildren() do
				if p:IsA("BasePart") and p ~= grip then
					table.insert(mover.parts, p)
					table.insert(mover.offsets, grip.CFrame:ToObjectSpace(p.CFrame))
				end
			end
			table.insert(movers, mover)
		end
	end
	local parts: { BasePart } = {}
	for _, mover in movers do
		for _, p in mover.parts do
			table.insert(parts, p)
		end
	end
	local frames: { CFrame } = table.create(#parts)

	local stepped = RunService.RenderStepped:Connect(function()
		local camera = workspace.CurrentCamera
		if camera and (camera.CFrame.Position - pivot.Position).Magnitude > FAR then
			return
		end
		local t = workspace:GetServerTimeNow()
		local group = pivot
			* CFrame.new(0, BOB_HEIGHT * wave(t, BOB_PERIOD), 0)
			* CFrame.Angles(0, SPIN * t % (2 * math.pi), 0)
		local i = 0
		for _, mover in movers do
			local pose = group * mover.rest
			if mover.motion == "Rock" then
				pose *= CFrame.Angles(ROCK.angle * wave(t, ROCK.period), 0, 0)
			elseif mover.motion == "Swing" then
				pose *= CFrame.Angles(0, 0, SWING.angle * wave(t, SWING.period))
			elseif mover.motion == "Tumble" then
				pose *= CFrame.Angles(-(TUMBLE * t % (2 * math.pi)), 0, 0)
			end
			for _, offset in mover.offsets do
				i += 1
				frames[i] = pose * offset
			end
		end
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		if light then
			light.Brightness = GLOW.brightness + GLOW.pulse * wave(t, GLOW.period)
		end
	end)

	return function()
		stepped:Disconnect()
		local i = 0
		for _, mover in movers do
			for _, offset in mover.offsets do
				i += 1
				frames[i] = pivot * mover.rest * offset
			end
		end
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

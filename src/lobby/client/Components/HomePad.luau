--!strict
-- The hidden way home outside the lobby (LobbyPlay.homePad): the local player's middle coming into this box puts
-- them on the spawn, standing, still. Only the client moves its own character, so nothing goes to the server.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local LIFT = 3.2 -- the root's height over the spawn's top

return function(trigger: Instance): () -> ()
	if not trigger:IsA("BasePart") then
		warn(`[HomePad] {trigger:GetFullName()} needs to be a part`)
		return function() end
	end
	local player = Players.LocalPlayer
	local half = trigger.Size / 2

	local stepped = RunService.Heartbeat:Connect(function()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not character or not root or not root:IsA("BasePart") then
			return
		end
		local at = trigger.CFrame:PointToObjectSpace(root.Position)
		if math.abs(at.X) > half.X or math.abs(at.Y) > half.Y or math.abs(at.Z) > half.Z then
			return
		end
		local spawn = workspace:FindFirstChild("SpawnLocation", true)
		local top = if spawn and spawn:IsA("BasePart") then spawn.Position + Vector3.new(0, 0.5, 0) else Vector3.zero
		root.AssemblyLinearVelocity = Vector3.zero
		-- Facing the way the spawn faces (-Z).
		character:PivotTo(CFrame.new(top + Vector3.new(0, LIFT, 0)))
	end)

	return function()
		stepped:Disconnect()
	end
end

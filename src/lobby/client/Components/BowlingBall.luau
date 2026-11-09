--!strict
-- A rolling Goblin Bowling ball (BowlingService). It passes through players (collision groups), so when it comes
-- onto the local player standing on the lane it throws them out over the nearer rail and tumbles them. Only the
-- client moves its own character, so nothing goes to the server. It must have rolled a little first, so the bowler
-- at the foul line is left alone; jumping clear of it works.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local LobbyKnock = require(script.Parent.Parent.LobbyKnock)
local Sounds = require(ReplicatedStorage.Shared.Sounds)

local MIN_SPEED = 1.5 -- a ball slower than this has stopped and throws nobody

return function(ball: Instance): () -> ()
	local origin = ball:GetAttribute("Lane")
	local half = ball:GetAttribute("LaneHalf")
	if not ball:IsA("BasePart") or typeof(origin) ~= "CFrame" or type(half) ~= "number" then
		warn(`[BowlingBall] {ball:GetFullName()} needs a part with Lane and LaneHalf`)
		return function() end
	end
	local tune = Config.LOBBY_PLAY
	local player = Players.LocalPlayer
	local started = ball.Position
	local hit = false

	local stepped = RunService.Heartbeat:Connect(function()
		if hit or (ball.Position - started).Magnitude < tune.bowlKnockMoved then
			return
		end
		if ball.AssemblyLinearVelocity.Magnitude < MIN_SPEED then
			return
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not root or not root:IsA("BasePart") or not humanoid then
			return
		end
		if (root.Position - ball.Position).Magnitude > tune.bowlKnockReach then
			return
		end
		local x = origin:PointToObjectSpace(root.Position).X
		if math.abs(x) > half then
			return
		end
		hit = true
		local out = origin.RightVector * (if x < 0 then -1 else 1)
		LobbyKnock.knock(
			humanoid,
			root,
			out * tune.bowlKnockSide + Vector3.yAxis * tune.bowlKnockUp,
			origin.LookVector * tune.bowlKnockSpin
		)
		Sounds.play("WallThud", ball.Position)
	end)

	return function()
		stepped:Disconnect()
	end
end

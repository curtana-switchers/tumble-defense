--!strict
-- The bounce corner's Swinging Log (LobbyPlay), swung on each client by server time so everyone sees the same
-- swing. When it sweeps into the local player it knocks them along the swing and tumbles them (FallingDown), like
-- the trap tumbles goblins. Only the client moves its own character, so nothing goes to the server.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local DefenseModel = require(ReplicatedStorage.Shared.DefenseModel)
local Sounds = require(ReplicatedStorage.Shared.Sounds)

local function knock(humanoid: Humanoid, root: BasePart, velocity: Vector3, spin: Vector3)
	local tune = Config.LOBBY_PLAY
	humanoid:ChangeState(Enum.HumanoidStateType.FallingDown)
	root.AssemblyLinearVelocity = velocity
	root.AssemblyAngularVelocity = spin
	task.delay(tune.tumble, function()
		if humanoid.Parent and humanoid:GetState() == Enum.HumanoidStateType.FallingDown then
			humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	end)
end

return function(model: Instance): () -> ()
	local log = model:FindFirstChild("Log")
	local body = if model:IsA("Model") then model.PrimaryPart else nil
	if not model:IsA("Model") or not body or not log or not log:IsA("BasePart") then
		warn(`[LobbyLog] {model:GetFullName()} needs a Swinging Log model`)
		return function() end
	end
	local tune = Config.LOBBY_PLAY
	local player = Players.LocalPlayer
	local axis = body.CFrame.RightVector
	local halfLength, radius = log.Size.X / 2, log.Size.Y / 2
	local lastHit = -math.huge
	local before: Vector3? = nil

	local stepped = RunService.Heartbeat:Connect(function()
		local phase = workspace:GetServerTimeNow() / tune.logPeriod * 2 * math.pi
		local middle = DefenseModel.poseSwing(model, tune.logAngle * math.sin(phase))
		local last = before
		before = middle
		if not middle or not last then
			return
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not root or not root:IsA("BasePart") or not humanoid or os.clock() - lastHit < tune.logGap then
			return
		end
		local along = math.clamp((root.Position - middle):Dot(axis), -halfLength, halfLength)
		local nearest = middle + axis * along
		local moving = (middle - last) * Vector3.new(1, 0, 1)
		if (root.Position - nearest).Magnitude > radius + tune.logReach or moving.Magnitude < 1e-3 then
			return
		end
		lastHit = os.clock()
		local push = moving.Unit
		knock(
			humanoid,
			root,
			push * tune.logPush + Vector3.yAxis * tune.logLift,
			push:Cross(Vector3.yAxis).Unit * -tune.logSpin
		)
		Sounds.play("WallThud", nearest)
	end)

	return function()
		stepped:Disconnect()
	end
end

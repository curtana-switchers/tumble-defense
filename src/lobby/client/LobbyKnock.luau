--!strict
-- Knocks the local player over (LobbyLog, BowlingBall): thrown at `velocity`, tumbling at `spin`, up again after
-- Config.LOBBY_PLAY.tumble seconds.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local LobbyKnock = {}

function LobbyKnock.knock(humanoid: Humanoid, root: BasePart, velocity: Vector3, spin: Vector3)
	humanoid:ChangeState(Enum.HumanoidStateType.FallingDown)
	root.AssemblyLinearVelocity = velocity
	root.AssemblyAngularVelocity = spin
	task.delay(Config.LOBBY_PLAY.tumble, function()
		if humanoid.Parent and humanoid:GetState() == Enum.HumanoidStateType.FallingDown then
			humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	end)
end

return table.freeze(LobbyKnock)

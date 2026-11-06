--!strict
-- A hub seat (LobbyPlay, 0.5.4.3): its prompt (E) sits the local player down (Seat:Sit, replicated with the
-- character); jump to get up. Hidden while someone sits there or the local player sits anywhere. The seat never
-- sits anyone on touch (CanTouch off), so bumping one does nothing.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local NAMES = { Campfire = "Campfire", Bench = "Bench", Stool = "Stool" }

return function(seat: Instance): () -> ()
	if not seat:IsA("Seat") then
		warn(`[LobbySeat] {seat:GetFullName()} needs a Seat`)
		return function() end
	end
	local player = Players.LocalPlayer
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Sit"
	prompt.ObjectText = NAMES[seat:GetAttribute("Kind") :: string] or "Seat"
	prompt.MaxActivationDistance = Config.LOBBY_PLAY.seatReach
	prompt.RequiresLineOfSight = false
	prompt.Parent = seat

	local humanoid: Humanoid? = nil
	local watch: RBXScriptConnection? = nil
	local function refresh()
		prompt.Enabled = seat.Occupant == nil and not (humanoid and humanoid.SeatPart)
	end
	local function onCharacter(character: Model?)
		if watch then
			watch:Disconnect()
			watch = nil
		end
		humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
		if character and not humanoid then
			humanoid = character:WaitForChild("Humanoid", 5) :: Humanoid?
		end
		if humanoid then
			watch = humanoid:GetPropertyChangedSignal("SeatPart"):Connect(refresh)
		end
		refresh()
	end
	local connections = {
		seat:GetPropertyChangedSignal("Occupant"):Connect(refresh),
		player.CharacterAdded:Connect(onCharacter),
		prompt.Triggered:Connect(function()
			if humanoid and humanoid.Health > 0 and not humanoid.SeatPart and seat.Occupant == nil then
				seat:Sit(humanoid)
			end
		end),
	}
	task.spawn(onCharacter, player.Character)

	return function()
		for _, connection in connections do
			connection:Disconnect()
		end
		if watch then
			watch:Disconnect()
		end
		prompt:Destroy()
	end
end

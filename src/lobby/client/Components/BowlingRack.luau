--!strict
-- Goblin Bowling's rack (LobbyPlay, BowlingService): its prompt (E) asks the server to roll a ball the way the
-- camera looks (RequestBowl). Shown while no ball rolls and the game on, if any, is the local player's; a roll's
-- goblins in the pit pop with a sound, louder when all of them go in.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BowlingRules = require(ReplicatedStorage.Shared.BowlingRules)
local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Sounds = require(ReplicatedStorage.Shared.Sounds)

local PROMPT_DISTANCE = 10

return function(rack: Instance): () -> ()
	if not rack:IsA("BasePart") then
		warn(`[BowlingRack] {rack:GetFullName()} needs a part`)
		return function() end
	end
	local ATTR = BowlingRules.ATTR
	local player = Players.LocalPlayer
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Bowl"
	prompt.ObjectText = "Goblin Bowling"
	prompt.MaxActivationDistance = PROMPT_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt.Parent = rack

	local function refresh()
		local bowler = rack:GetAttribute(ATTR.Bowler)
		local mine = bowler == nil or bowler == 0 or bowler == player.UserId
		prompt.Enabled = mine and rack:GetAttribute(ATTR.Rolling) ~= true
	end
	refresh()
	local connections = {
		rack:GetAttributeChangedSignal(ATTR.Bowler):Connect(refresh),
		rack:GetAttributeChangedSignal(ATTR.Rolling):Connect(refresh),
		rack:GetAttributeChangedSignal(ATTR.Rolls):Connect(function()
			local count = rack:GetAttribute(ATTR.LastRoll)
			if type(count) == "number" and count > 0 then
				local all = count >= Config.LOBBY_PLAY.bowlGoblins
				Sounds.play("EnemyPop", rack.Position, if all then 1.2 else 1, if all then 1.4 else 1)
			end
		end),
		prompt.Triggered:Connect(function()
			local camera = workspace.CurrentCamera
			if camera then
				Remotes.get("RequestBowl"):FireServer(camera.CFrame.LookVector)
			end
		end),
	}

	return function()
		for _, connection in connections do
			connection:Disconnect()
		end
		prompt:Destroy()
	end
end

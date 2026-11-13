--!strict
-- The Practice Yard's door (DESIGN: Practice Yard): touching the PracticePad in its spoke's elevator
-- (LobbyMap) sends the player alone to a public Match server (Teleport.toPractice), where Roblox puts them in an open
-- Practice Yard or starts one. Their ATTR is true while the teleport is under way, for the client's notice
-- (JoiningNotice). A failed teleport clears it; they can step on again.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local PracticeRules = require(ReplicatedStorage.Shared.PracticeRules)
local Teleport = require(ServerScriptService.Common.Teleport)

local PracticeDoor = {}

-- Player attribute (boolean): their Practice Yard teleport is under way.
PracticeDoor.ATTR = PracticeRules.ATTR.Joining
-- Seconds before someone whose teleport didn't start (Studio, unpublished) may try again.
local RETRY_AFTER = 3

local going: { [Player]: true } = {}

local function stop(player: Player)
	going[player] = nil
	if player.Parent then
		player:SetAttribute(PracticeDoor.ATTR, nil)
	end
end

local function send(player: Player)
	if going[player] then
		return
	end
	going[player] = true
	player:SetAttribute(PracticeDoor.ATTR, true)
	print(`[PracticeDoor] {player.Name} took the elevator to the Practice Yard`)
	if not Teleport.toPractice({ player }) then
		task.wait(RETRY_AFTER)
		stop(player)
	end
end

function PracticeDoor.start()
	local lobby = workspace:WaitForChild("Lobby")
	for _, pad in CollectionService:GetTagged("PracticePad") do
		if pad:IsA("BasePart") and pad:IsDescendantOf(lobby) then
			pad.Touched:Connect(function(hit)
				local character = hit.Parent
				local player = if character and character:IsA("Model")
					then Players:GetPlayerFromCharacter(character)
					else nil
				if player then
					task.spawn(send, player)
				end
			end)
		end
	end
	Teleport.onFailed(function(player, toLobby)
		if not toLobby then
			stop(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		going[player] = nil
	end)
end

return PracticeDoor

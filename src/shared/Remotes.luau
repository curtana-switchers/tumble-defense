--!strict
-- Every RemoteEvent in the game. RemoteService creates them on the server; clients use `get`.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = {}

Remotes.FOLDER_NAME = "Remotes"

-- Client intents are verbs (`RequestPlaceTower`). Add each new remote here.
Remotes.NAMES = table.freeze({
	"RequestSetReady",
} :: { string })

-- Waits for a remote the server created.
function Remotes.get(name: string): RemoteEvent
	assert(table.find(Remotes.NAMES, name), `Unknown remote {name}`)
	local folder = ReplicatedStorage:WaitForChild(Remotes.FOLDER_NAME)
	return folder:WaitForChild(name) :: RemoteEvent
end

return Remotes

--!strict
-- Every teleport between the lobby and match places goes through here.
-- Studio cannot teleport, so there it only logs. Live teleports (reserved servers, retries) come with 0.1.19.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Types = require(ReplicatedStorage.Shared.Types)

local Teleport = {}

local function names(players: { Player }): string
	local list = {}
	for i, player in players do
		list[i] = player.Name
	end
	return table.concat(list, ", ")
end

-- Sends a party to a new match place server. Returns true when the teleport started.
function Teleport.toMatch(players: { Player }, setup: Types.MatchSetup): boolean
	if RunService:IsStudio() then
		local weapons = {}
		for _, player in players do
			local weapon = setup.weapons and setup.weapons[tostring(player.UserId)]
			table.insert(weapons, `{player.Name}: {weapon or "default"}`)
		end
		print(
			`[Teleport] Studio: would send {names(players)} to a {setup.mode} match on {setup.map}`
				.. ` ({table.concat(weapons, ", ")})`
		)
		return false
	end
	warn("[Teleport] live teleport is not set up yet (0.1.19)")
	return false
end

-- Sends players back to the lobby place. Returns true when the teleport started.
function Teleport.toLobby(players: { Player }): boolean
	if RunService:IsStudio() then
		print(`[Teleport] Studio: would send {names(players)} back to the lobby`)
		return false
	end
	warn("[Teleport] live teleport is not set up yet (0.1.19)")
	return false
end

return Teleport

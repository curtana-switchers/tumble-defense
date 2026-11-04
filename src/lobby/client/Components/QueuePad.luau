--!strict
-- Shows a lobby QueuePad's mode and parties on its Label billboard (PartyRules.ATTR.Parties).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PartyRules = require(ReplicatedStorage.Shared.PartyRules)

return function(pad: Instance): () -> ()
	local text = pad:WaitForChild("Label"):WaitForChild("Text") :: TextLabel
	local mode = pad:GetAttribute("Mode")
	local title = if mode == "Range" then "TEST RANGE" else string.upper(tostring(mode))

	local function refresh()
		local parties = PartyRules.decode(pad:GetAttribute(PartyRules.ATTR.Parties))
		local players = 0
		for _, party in parties do
			players += #party.members
		end
		text.Text = if #parties == 0
			then `{title}\nStep on to play`
			else `{title}\n{#parties} {if #parties == 1 then "party" else "parties"} · {players} {if players
					== 1
				then "player"
				else "players"}`
	end
	refresh()
	local connection = pad:GetAttributeChangedSignal(PartyRules.ATTR.Parties):Connect(refresh)

	return function()
		connection:Disconnect()
	end
end

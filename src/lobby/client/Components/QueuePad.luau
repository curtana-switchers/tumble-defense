--!strict
-- Shows a lobby QueuePad's parties (PartyRules.ATTR.Parties) as the Note on its sign (`<pad name>Sign` beside it,
-- a LobbySign; set locally), and on its hanging sign (`<pad name>SignHang`) if it has one.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PartyRules = require(ReplicatedStorage.Shared.PartyRules)

return function(pad: Instance): () -> ()
	local parent = pad.Parent
	local sign = parent and parent:WaitForChild(`{pad.Name}Sign`, 10)
	if not sign then
		warn(`[QueuePad] {pad:GetFullName()} has no sign`)
		return function() end
	end

	local function refresh()
		local parties = PartyRules.decode(pad:GetAttribute(PartyRules.ATTR.Parties))
		local players = 0
		for _, party in parties do
			players += #party.members
		end
		local note = "Step on to play"
		if #parties > 0 then
			local partyWord = if #parties == 1 then "party" else "parties"
			local playerWord = if players == 1 then "player" else "players"
			note = `{#parties} {partyWord} · {players} {playerWord}`
		end
		sign:SetAttribute("Note", note)
		local hanging = parent and parent:FindFirstChild(`{pad.Name}SignHang`)
		if hanging then
			hanging:SetAttribute("Note", note)
		end
	end
	refresh()
	local connection = pad:GetAttributeChangedSignal(PartyRules.ATTR.Parties):Connect(refresh)

	return function()
		connection:Disconnect()
	end
end

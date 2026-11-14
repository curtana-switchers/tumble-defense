--!strict
-- Shows a lobby QueuePad's parties (PartyRules.ATTR.Parties) as the Note on its sign (`<pad name>Sign` beside it,
-- a LobbySign; set locally), and on its hanging sign (`<pad name>SignHang`) if it has one. On a campaign map's pad
-- both signs also show the local player's emblem for it (EmblemRules, the sign's Emblem attribute: dull until the
-- first clear), or a lock and what opens the map while it's closed to them. The tutorial map's pad (a test map's)
-- shows its emblem too (EmblemRules.TUTORIAL: earned by winning the tutorial).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EmblemRules = require(ReplicatedStorage.Shared.EmblemRules)
local MapRules = require(ReplicatedStorage.Shared.MapRules)
local PartyRules = require(ReplicatedStorage.Shared.PartyRules)

return function(pad: Instance): () -> ()
	local parent = pad.Parent
	local sign = parent and parent:WaitForChild(`{pad.Name}Sign`, 10)
	if not sign then
		warn(`[QueuePad] {pad:GetFullName()} has no sign`)
		return function() end
	end
	local player = Players.LocalPlayer
	local map = pad:GetAttribute("Map")
	local info = if pad:GetAttribute("Mode") == "Survival" then MapRules.get(map) else nil
	local emblemPad = info ~= nil and (not info.test or map == EmblemRules.TUTORIAL)

	local function refresh()
		local parties = PartyRules.decode(pad:GetAttribute(PartyRules.ATTR.Parties))
		local players = 0
		for _, party in parties do
			players += #party.members
		end
		local note = "Step on to play"
		local emblem: string? = nil
		if emblemPad then
			local progress = EmblemRules.decode(player:GetAttribute(EmblemRules.ATTR))
			if EmblemRules.isOpen(progress, map :: string) then
				local entry = EmblemRules.entry(progress, map :: string)
				emblem = `{EmblemRules.tier(entry.cleared)}:{EmblemRules.tier(entry.solo)}`
			else
				emblem = "Lock"
				local opener = MapRules.get(EmblemRules.opener(map :: string))
				note = if opener then `Clear {opener.title} to open` else "Locked"
			end
		end
		if #parties > 0 then
			local partyWord = if #parties == 1 then "party" else "parties"
			local playerWord = if players == 1 then "player" else "players"
			note = `{#parties} {partyWord} · {players} {playerWord}`
		end
		local boards: { Instance } = { sign }
		local hanging = parent and parent:FindFirstChild(`{pad.Name}SignHang`)
		if hanging then
			table.insert(boards, hanging)
		end
		for _, board in boards do
			board:SetAttribute("Emblem", emblem)
			board:SetAttribute("Note", note)
		end
	end
	refresh()
	local connection = pad:GetAttributeChangedSignal(PartyRules.ATTR.Parties):Connect(refresh)
	local progressConnection = player:GetAttributeChangedSignal(EmblemRules.ATTR):Connect(refresh)

	return function()
		connection:Disconnect()
		progressConnection:Disconnect()
	end
end

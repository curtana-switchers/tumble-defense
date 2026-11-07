--!strict
-- Shows a lobby QueuePad's parties (PartyRules.ATTR.Parties) as the Note on its sign (`<pad name>Sign` beside it,
-- a LobbySign; set locally), and on its hanging sign (`<pad name>SignHang`) if it has one. On a campaign map's pad
-- both signs also show the local player's emblem for it (EmblemRules, the sign's Emblem attribute: dull until the
-- first clear), or a lock and what opens the map while it's closed to them.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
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
	local campaign = info ~= nil and not info.test

	local function refresh()
		local parties = PartyRules.decode(pad:GetAttribute(PartyRules.ATTR.Parties))
		local players = 0
		for _, party in parties do
			players += #party.members
		end
		local note = "Step on to play"
		local emblem: string? = nil
		if campaign then
			local progress = EmblemRules.decode(player:GetAttribute(EmblemRules.ATTR))
			if EmblemRules.isOpen(progress, map :: string) then
				local entry = EmblemRules.entry(progress, map :: string)
				emblem = `{entry.cleared}:{entry.solo}`
			else
				emblem = "Lock"
				local opener = MapRules.get(EmblemRules.opener(map :: string))
				local needs = Config.DIFFICULTIES[Config.EMBLEMS.open].id
				note = if opener then `Clear {opener.title} on {needs}` else "Locked"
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

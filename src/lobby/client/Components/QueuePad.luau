--!strict
-- Shows a lobby QueuePad's parties (PartyRules.ATTR.Parties) as the Note on its sign (`<pad name>Sign` beside it,
-- a LobbySign; set locally), and on its hanging sign (`<pad name>SignHang`) if it has one. On a campaign map's pad
-- both signs also show the local player's emblem for it (EmblemRules, the sign's Emblem attribute: dull until the
-- first clear), or a lock and the map's Cog price (EmblemRules.mapPrice, with the first-buy tag) while they don't own
-- it; one they don't own but hold an emblem for (Tinker's Keep's, EmblemRules.TUTORIAL: earned by winning the
-- tutorial) shows that emblem with the price.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EmblemRules = require(ReplicatedStorage.Shared.EmblemRules)
local MapRules = require(ReplicatedStorage.Shared.MapRules)
local PartyRules = require(ReplicatedStorage.Shared.PartyRules)
local UnlockRules = require(ReplicatedStorage.Shared.UnlockRules)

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
	local emblemPad = info ~= nil and not info.test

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
			local owned = EmblemRules.decodeOwned(player:GetAttribute(EmblemRules.OWNED_ATTR))
			local entry = EmblemRules.entry(progress, map :: string)
			local drawn = `{EmblemRules.tier(entry.cleared)}:{EmblemRules.tier(entry.solo)}`
			if EmblemRules.isOpen(owned, map :: string) then
				emblem = drawn
			else
				emblem = if entry.cleared > 0 then drawn else "Lock"
				local price, discounted = EmblemRules.mapPrice(owned, map :: string)
				note = `Buy · {price} Cogs{if discounted then ` · {UnlockRules.firstBuyTag()}` else ""}`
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
	local ownedConnection = player:GetAttributeChangedSignal(EmblemRules.OWNED_ATTR):Connect(refresh)

	return function()
		connection:Disconnect()
		progressConnection:Disconnect()
		ownedConnection:Disconnect()
	end
end

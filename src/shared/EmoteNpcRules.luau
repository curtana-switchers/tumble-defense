--!strict
-- The lobby's emote NPCs (0.8.15.0, user 2026-11-14): player-like avatars round the hub and the Style wing
-- (LobbyEmoters builds them), each looping the wheel's emotes in its own shuffled order on server time, paid ones
-- most (Config.EMOTE_NPCS). Every client works out the same emote from the NPC's Seed attribute, so nothing
-- replicates while they play; tapping one opens that emote in the Shop. Pure: testable through MCP.
local Config = require(script.Parent.Config)
local EmoteMoves = require(script.Parent.EmoteMoves)

local SETTINGS = Config.EMOTE_NPCS

local EmoteNpcRules = {}

EmoteNpcRules.TAG = "EmoteNpc"
EmoteNpcRules.ATTR = table.freeze({
	-- Its playlist's seed (an integer) and the title shown over it (a Config.TITLES id).
	Seed = "Seed",
	Title = "Title",
})

export type Entry = { id: string, length: number }

-- The wheel's emotes (Config.EMOTES minus the Tumble Pass's), each paid one `paidCopies` times, shuffled by `seed`
-- so no emote follows itself; each with how long it plays (a loop `loops` times).
function EmoteNpcRules.playlist(seed: number): { Entry }
	local ids: { string } = {}
	for _, emote in Config.EMOTES do
		if not emote.tumblePass then
			for _ = 1, if emote.free then 1 else SETTINGS.paidCopies do
				table.insert(ids, emote.id)
			end
		end
	end
	local random = Random.new(seed)
	-- Shuffle until no two neighbours (the last and first too) match; a few tries always find one.
	for _ = 1, 50 do
		for i = #ids, 2, -1 do
			local j = random:NextInteger(1, i)
			ids[i], ids[j] = ids[j], ids[i]
		end
		local clean = true
		for i = 1, #ids do
			if ids[i] == ids[i % #ids + 1] then
				clean = false
				break
			end
		end
		if clean then
			break
		end
	end
	local list: { Entry } = {}
	for _, id in ids do
		local move = EmoteMoves.MOVES[id]
		table.insert(list, { id = id, length = if move.loop then move.length * SETTINGS.loops else move.length })
	end
	return list
end

-- One trip through `list`, gaps included.
function EmoteNpcRules.cycle(list: { Entry }): number
	local total = 0
	for _, entry in list do
		total += entry.length + SETTINGS.gap
	end
	return total
end

-- At server time `now`: the emote playing (nil in a gap), seconds into it and how long it plays, and the last emote
-- begun (the one a tap opens, even in the gap after it).
function EmoteNpcRules.at(list: { Entry }, now: number): (string?, number, number, string)
	local t = now % EmoteNpcRules.cycle(list)
	for _, entry in list do
		if t < entry.length then
			return entry.id, t, entry.length, entry.id
		end
		t -= entry.length
		if t < SETTINGS.gap then
			return nil, 0, 0, entry.id
		end
		t -= SETTINGS.gap
	end
	return nil, 0, 0, list[#list].id
end

return EmoteNpcRules

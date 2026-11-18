--!strict
-- The VIP lounge's DJ booth (Config.DJ; the lobby's DjService and DjMenu): which track the lobby plays for everyone.
-- Pure logic.
local Config = require(script.Parent.Config)

local DjRules = {}

export type Track = { name: string, songs: { string }?, map: string? }

DjRules.ATTR = table.freeze({
	-- Workspace: the playing track, an index into Config.DJ.tracks (nil: the first).
	Track = "DjTrack",
	-- Workspace: the display name of the VIP who picked it (nil: nobody yet).
	By = "DjBy",
	-- Workspace: the server time (GetServerTimeNow) of the last pick, for the cooldown (Config.DJ.cooldown).
	At = "DjAt",
})

-- Seconds until the booth takes another pick, at server time `now` with the last at `at` (0: it takes one now).
function DjRules.wait(at: unknown, now: number): number
	return if type(at) == "number" then math.max(at + Config.DJ.cooldown - now, 0) else 0
end

-- Track `index` of Config.DJ.tracks, or the first one when `index` isn't one.
function DjRules.track(index: unknown): Track
	local tracks = Config.DJ.tracks
	return if type(index) == "number" and tracks[index] then tracks[index] else tracks[1]
end

-- The songs (Config.SONGS) a pick plays: its own, or its map's (Config.MAP_MUSIC).
function DjRules.songs(track: Track): { string }
	if track.songs then
		return track.songs
	end
	local music = if track.map then Config.MAP_MUSIC[track.map] else nil
	return if music then music.songs else {}
end

do
	for _, track in Config.DJ.tracks do
		local songs = DjRules.songs(track)
		assert(#songs > 0, `DjRules: {track.name} has no songs`)
		for _, name in songs do
			assert(Config.SONGS[name], `DjRules: {track.name} names unknown song {name}`)
		end
	end
end

return DjRules

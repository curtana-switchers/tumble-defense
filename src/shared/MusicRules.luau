--!strict
-- Layered music (Config.SONGS, MAP_MUSIC, SONG_LEVELS; Music.songs): which songs play and how loud each layer is.
-- Pure logic.
local Config = require(script.Parent.Config)

local MusicRules = {}

export type Pick = { songs: { string }, levels: { [string]: number } }

-- True when every layer of song `name` has an asset id.
function MusicRules.ready(name: string): boolean
	local song = Config.SONGS[name]
	if not song or next(song) == nil then
		return false
	end
	for _, id in song do
		if id == "" then
			return false
		end
	end
	return true
end

-- The songs of `names` that are ready, in order.
function MusicRules.playable(names: { string }): { string }
	local out = {}
	for _, name in names do
		if MusicRules.ready(name) then
			table.insert(out, name)
		end
	end
	return out
end

-- A match's songs on `map` in `phase`, with a boss alive or not; nil when the map has no ready songs (the old
-- music plays). A boss with no ready boss songs keeps the map's combat music. The Practice Yard plays the lobby's
-- own mix (Config.DJ's first track) whole all the time (user 2026-11-18).
function MusicRules.match(map: unknown, phase: unknown, bossAlive: boolean): Pick?
	if map == Config.PRACTICE_MAP then
		local songs = MusicRules.playable(Config.DJ.tracks[1].songs or {})
		return if #songs > 0 then { songs = songs, levels = Config.SONG_LEVELS.Whole } else nil
	end
	local music = if type(map) == "string" then Config.MAP_MUSIC[map] else nil
	if not music then
		return nil
	end
	local songs = MusicRules.playable(music.songs)
	if #songs == 0 then
		return nil
	end
	if phase == "Combat" and bossAlive then
		local bosses = MusicRules.playable(music.bosses)
		if #bosses > 0 then
			return { songs = bosses, levels = Config.SONG_LEVELS.Whole }
		end
	end
	return { songs = songs, levels = if phase == "Combat" then Config.SONG_LEVELS.Combat else Config.SONG_LEVELS.Build }
end

-- The song to play after `current` from `songs`: a random other one (the same when it's the only one), `roll`
-- a number in [0, 1).
function MusicRules.nextSong(songs: { string }, current: string?, roll: number): string
	local others = {}
	for _, name in songs do
		if name ~= current then
			table.insert(others, name)
		end
	end
	if #others == 0 then
		return songs[1]
	end
	return others[math.floor(roll * #others) + 1]
end

do
	for map, music in Config.MAP_MUSIC do
		for _, list in { music.songs, music.bosses } do
			for _, name in list do
				assert(Config.SONGS[name], `MusicRules: {map} names unknown song {name}`)
			end
		end
	end
end

return MusicRules

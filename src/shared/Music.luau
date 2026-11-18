--!strict
-- Client only, used by both places. Two kinds of music:
-- Beds (Config.MUSIC): looping ambience and the old tracks. `play` names the beds that should be on; the others fade
-- out over Config.MUSIC_FADE and stop, new ones start from the top and fade in.
-- Songs (Config.SONGS, MusicRules): `songs` names a list and each layer's level. One song of the list plays at a
-- time, its layers (stems) started together once all are loaded and kept in sync; when it ends a random other one of
-- the list starts. A new list fades the old song out; levels fade over Config.MUSIC_FADE.
-- Volume follows the Music setting (PlayerSettings). A bed with no id is silent.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage.Shared.Config)
local MusicRules = require(ReplicatedStorage.Shared.MusicRules)
local PlayerSettings = require(ReplicatedStorage.Shared.PlayerSettings)
local SettingsRules = require(ReplicatedStorage.Shared.SettingsRules)

local Music = {}

-- Seconds two layers may drift apart before the others are moved back to the first.
local DRIFT = 0.08
-- Seconds a song may take to load before the next one is tried instead (one that fails to load is dropped for the
-- session at once). The player attribute MusicSong names the song playing or loading, nil when none is left.
local LOAD_WAIT = 15

type Track = { sound: Sound, level: number, on: boolean }
type Layer = { name: string, sound: Sound, level: number }
type Song = { name: string, layers: { Layer }, started: boolean, leaving: boolean, at: number, broken: boolean }

local tracks: { [string]: Track } = {}
local setting = 1
local started = false

local list: { string } = {}
local levels: { [string]: number } = {}
local current: Song? = nil
local leaving: { Song } = {}
local lastSong: string? = nil
-- Songs that didn't load (not approved, deleted): never tried again this session.
local failed: { [string]: boolean } = {}

local function track(name: string): Track?
	local existing = tracks[name]
	if existing then
		return existing
	end
	local entry = Config.MUSIC[name]
	if not entry or entry.id == "" then
		return nil
	end
	local sound = Instance.new("Sound")
	sound.Name = `Music{name}`
	sound.SoundId = `rbxassetid://{entry.id}`
	sound.Looped = true
	sound.Volume = 0
	sound.Parent = SoundService
	local made = { sound = sound, level = 0, on = false }
	tracks[name] = made
	return made
end

local function newSong(name: string): Song
	local layers = {}
	for layer, id in Config.SONGS[name] do
		local sound = Instance.new("Sound")
		sound.Name = `Song{name}{layer}`
		sound.SoundId = `rbxassetid://{id}`
		sound.Volume = 0
		sound.Parent = SoundService
		table.insert(layers, { name = layer, sound = sound, level = 0 })
	end
	-- A fixed order, so the first (the one the others follow) is the same every time.
	table.sort(layers, function(a, b)
		return a.name < b.name
	end)
	lastSong = name
	Players.LocalPlayer:SetAttribute("MusicSong", name)
	local song: Song =
		{ name = name, layers = layers, started = false, leaving = false, at = os.clock(), broken = false }
	local sounds = {}
	for _, layer in layers do
		table.insert(sounds, layer.sound)
	end
	task.spawn(function()
		ContentProvider:PreloadAsync(sounds, function(_, status)
			if status == Enum.AssetFetchStatus.Failure then
				song.broken = true
			end
		end)
	end)
	return song
end

local function startNext()
	if current then
		current.leaving = true
		table.insert(leaving, current)
		current = nil
	end
	local left = {}
	for _, name in list do
		if not failed[name] then
			table.insert(left, name)
		end
	end
	if #left > 0 then
		current = newSong(MusicRules.nextSong(left, lastSong, math.random()))
	else
		Players.LocalPlayer:SetAttribute("MusicSong", nil)
	end
end

-- Fades a song's layers toward their levels (0 when it's leaving); true once a leaving song is silent.
local function stepSong(song: Song, rate: number): boolean
	if not song.started then
		for _, layer in song.layers do
			if not layer.sound.IsLoaded then
				return song.leaving
			end
		end
		for _, layer in song.layers do
			layer.sound.TimePosition = 0
			layer.sound:Play()
		end
		song.started = true
	end
	local silent = true
	for _, layer in song.layers do
		local target = if song.leaving then 0 else levels[layer.name] or 0
		layer.level = if layer.level < target
			then math.min(layer.level + rate, target)
			else math.max(layer.level - rate, target)
		layer.sound.Volume = Config.SONG_VOLUME * setting * layer.level
		silent = silent and layer.level <= 0
	end
	local first = song.layers[1].sound
	for i = 2, #song.layers do
		local sound = song.layers[i].sound
		if first.IsPlaying and math.abs(sound.TimePosition - first.TimePosition) > DRIFT then
			sound.TimePosition = first.TimePosition
		end
	end
	return song.leaving and silent
end

local function step(dt: number)
	local rate = dt / Config.MUSIC_FADE
	for name, t in tracks do
		t.level = math.clamp(t.level + (if t.on then rate else -rate), 0, 1)
		t.sound.Volume = Config.MUSIC[name].volume * setting * t.level
		if t.level <= 0 and t.sound.IsPlaying then
			t.sound:Stop()
		end
	end
	for i = #leaving, 1, -1 do
		local song = leaving[i]
		if stepSong(song, rate) then
			for _, layer in song.layers do
				layer.sound:Destroy()
			end
			table.remove(leaving, i)
		end
	end
	local song = current
	if song then
		stepSong(song, rate)
		local first = song.layers[1].sound
		if not song.started and (song.broken or os.clock() - song.at > LOAD_WAIT) then
			-- Only a failed fetch is dropped for good; a slow one may be tried again (a slow phone).
			if song.broken then
				failed[song.name] = true
			end
			startNext()
		elseif song.started and not first.IsPlaying then
			startNext()
		end
	end
end

local function start()
	if started then
		return
	end
	started = true
	PlayerSettings.on("Music", function(option)
		setting = SettingsRules.SOUND[option] or 1
	end)
	RunService.Heartbeat:Connect(step)
end

-- Turns on exactly the named beds (any not named fade out).
function Music.play(names: { string })
	start()
	for name, t in tracks do
		t.on = table.find(names, name) ~= nil
	end
	for _, name in names do
		local t = track(name)
		if t then
			t.on = true
			if not t.sound.IsPlaying then
				t.sound.TimePosition = 0
				t.sound:Play()
			end
		end
	end
	-- What's asked for, ids or not, so a test can read it.
	Players.LocalPlayer:SetAttribute("MusicTracks", table.concat(names, ","))
end

-- Plays songs from `names` (ready ones only: MusicRules.playable) at `layerLevels` (layer name to 0-1); an empty list
-- fades the song out. The song playing carries on while it's still in the list.
function Music.songs(names: { string }, layerLevels: { [string]: number })
	start()
	list = MusicRules.playable(names)
	levels = layerLevels
	if not current or not table.find(list, current.name) then
		startNext()
	end
end

return Music

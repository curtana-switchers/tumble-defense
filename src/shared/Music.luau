--!strict
-- Client only, used by both places: looping music and ambience (Config.MUSIC). `play` names the tracks that
-- should be on; the others fade out over Config.MUSIC_FADE and stop, new ones start from the top and fade in.
-- Volume follows the Music setting (PlayerSettings). A track with no id is silent.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage.Shared.Config)
local PlayerSettings = require(ReplicatedStorage.Shared.PlayerSettings)
local SettingsRules = require(ReplicatedStorage.Shared.SettingsRules)

local Music = {}

type Track = { sound: Sound, level: number, on: boolean }

local tracks: { [string]: Track } = {}
local setting = 1
local started = false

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

local function step(dt: number)
	local rate = dt / Config.MUSIC_FADE
	for name, t in tracks do
		t.level = math.clamp(t.level + (if t.on then rate else -rate), 0, 1)
		t.sound.Volume = Config.MUSIC[name].volume * setting * t.level
		if t.level <= 0 and t.sound.IsPlaying then
			t.sound:Stop()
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

-- Turns on exactly the named tracks (any not named fade out).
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

return Music

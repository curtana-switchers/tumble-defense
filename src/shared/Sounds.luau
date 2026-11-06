--!strict
-- Plays the named sound effects from Config.SOUNDS, at a point in the world or (without one) flat in the
-- ears, at the Sound effects setting's volume (PlayerSettings). A sound with no id is silent, so placeholders can
-- be filled in later.
local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage.Shared.Config)
local PlayerSettings = require(ReplicatedStorage.Shared.PlayerSettings)
local SettingsRules = require(ReplicatedStorage.Shared.SettingsRules)

-- Each play varies its pitch by up to this share, so repeats don't sound identical.
local PITCH_VARIANCE = 0.06
local MAX_LENGTH = 4 -- seconds before a played sound is cleaned up

local Sounds = {}

local folder = Instance.new("Folder")
folder.Name = "Sounds"
folder.Parent = workspace

-- Fetch every effect up front, so the first swing's sound isn't late while its asset loads (playtest 2026-11-05).
if RunService:IsClient() then
	task.spawn(function()
		local seen: { [string]: boolean } = {}
		local sounds: { Instance } = {}
		for _, entry in Config.SOUNDS do
			if entry.id ~= "" and not seen[entry.id] then
				seen[entry.id] = true
				local sound = Instance.new("Sound")
				sound.SoundId = `rbxassetid://{entry.id}`
				table.insert(sounds, sound)
			end
		end
		pcall(ContentProvider.PreloadAsync, ContentProvider, sounds)
		for _, sound in sounds do
			sound:Destroy()
		end
	end)
end

function Sounds.play(name: string, position: Vector3?)
	local entry = Config.SOUNDS[name]
	local volume = SettingsRules.SOUND[PlayerSettings.get("Sound")] or 1
	if not entry or entry.id == "" or volume <= 0 then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = `rbxassetid://{entry.id}`
	sound.Volume = entry.volume * volume * Config.SOUND_GAIN
	sound.PlaybackSpeed = entry.pitch * (1 + (math.random() * 2 - 1) * PITCH_VARIANCE)
	local holder: Instance = SoundService
	if position then
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Transparency = 1
		part.Size = Vector3.one * 0.2
		part.Position = position
		part.Parent = folder
		holder = part
		Debris:AddItem(part, MAX_LENGTH)
	else
		Debris:AddItem(sound, MAX_LENGTH)
	end
	sound.Parent = holder
	sound:Play()
end

-- Name -> os.clock() it last played through `playSpaced`.
local playedAt: { [string]: number } = {}

-- Plays `name` like `play`, unless it already played less than `gap` seconds ago (from any caller), so a crowd
-- doesn't stack copies.
function Sounds.playSpaced(name: string, gap: number, position: Vector3?)
	local now = os.clock()
	if now < (playedAt[name] or -math.huge) + gap then
		return
	end
	playedAt[name] = now
	Sounds.play(name, position)
end

-- A menu's own gap: two callers marking the same open (a menu and CameraController.setMenuOpen) play it once.
local MENU_GAP = 0.15
local menuAt = -math.huge

-- A menu opening or closing (MenuOpen / MenuClose), once however many places report it.
function Sounds.menu(open: boolean)
	menuAt = os.clock()
	Sounds.playSpaced(if open then "MenuOpen" else "MenuClose", MENU_GAP)
end

-- os.clock() of the last `menu` call, so a button press that opened a menu skips its own click (UiSounds).
function Sounds.menuAt(): number
	return menuAt
end

return Sounds

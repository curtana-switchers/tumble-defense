--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Siblings may still be copying into PlayerScripts when Main starts.
local components = script.Parent:WaitForChild("Components")
script.Parent:WaitForChild("LobbyHud")
script.Parent:WaitForChild("PartyCard")
script.Parent:WaitForChild("UnlockAsk")
script.Parent:WaitForChild("RewardsPanel")
script.Parent:WaitForChild("AchievementMenu")
script.Parent:WaitForChild("DailyMenu")
script.Parent:WaitForChild("TumblePassMenu")
script.Parent:WaitForChild("StatsMenu")
script.Parent:WaitForChild("LobbyCamera")
script.Parent:WaitForChild("JoiningNotice")
script.Parent:WaitForChild("LobbyGuide")
script.Parent:WaitForChild("BoxMenu")
script.Parent:WaitForChild("DjMenu")
script.Parent:WaitForChild("BoxChip")
script.Parent:WaitForChild("VipInvite")

local AchievementToasts = require(ReplicatedStorage.Shared.AchievementToasts)
local AdAvailability = require(ReplicatedStorage.Shared.AdAvailability)
local CodexMenu = require(ReplicatedStorage.Shared.CodexMenu)
local Config = require(ReplicatedStorage.Shared.Config)
local Binder = require(ReplicatedStorage.Shared.Binder)
local BoxChip = require(script.Parent.BoxChip)
local DjRules = require(ReplicatedStorage.Shared.DjRules)
local DailyToasts = require(ReplicatedStorage.Shared.DailyToasts)
local Elevator = require(ReplicatedStorage.Shared.Elevator)
local EmoteWheel = require(ReplicatedStorage.Shared.EmoteWheel)
local LobbyGuide = require(script.Parent.LobbyGuide)
local LobbyHud = require(script.Parent.LobbyHud)
local UnlockAsk = require(script.Parent.UnlockAsk)
local LoadoutMenu = require(ReplicatedStorage.Shared.LoadoutMenu)
local CheatTag = require(ReplicatedStorage.Shared.CheatTag)
local FpsReadout = require(ReplicatedStorage.Shared.FpsReadout)
local LowLighting = require(ReplicatedStorage.Shared.LowLighting)
local Music = require(ReplicatedStorage.Shared.Music)
local MusicRules = require(ReplicatedStorage.Shared.MusicRules)
local PartyCard = require(script.Parent.PartyCard)
local PracticeRules = require(ReplicatedStorage.Shared.PracticeRules)
local IconTips = require(ReplicatedStorage.Shared.IconTips)
local UiSounds = require(ReplicatedStorage.Shared.UiSounds)
local JoiningNotice = require(script.Parent.JoiningNotice)
local Scenery = require(ReplicatedStorage.Shared.Scenery)
local Ui = require(ReplicatedStorage.Shared.Ui)
local VipInvite = require(script.Parent.VipInvite)
local TumblePassToasts = require(ReplicatedStorage.Shared.TumblePassToasts)
local SettingsMenu = require(ReplicatedStorage.Shared.SettingsMenu)
local TitleTags = require(ReplicatedStorage.Shared.TitleTags)
local PlaytimeChip = require(ReplicatedStorage.Shared.PlaytimeChip)
local ChatTags = require(ReplicatedStorage.Shared.ChatTags)
local LobbyCamera = require(script.Parent.LobbyCamera)
local Version = require(ReplicatedStorage.Shared.Version)
local WeaponAnimator = require(ReplicatedStorage.Shared.WeaponAnimator)

-- Low detail: no sun shadows.
LowLighting.start()
FpsReadout.start()
CheatTag.start()
LoadoutMenu.start({
	swapCost = function()
		return 0
	end,
	freeHint = "Free · taken into your next match",
	presets = true,
	onClose = function()
		LoadoutMenu.setOpen(false)
	end,
	cogs = true,
	onLocked = function(id)
		UnlockAsk.ask(id)
	end,
})
UnlockAsk.start()
AdAvailability.start()
LobbyHud.start()
LobbyGuide.start()
-- The party card has buttons: the cursor is free while it shows.
local partyShown = false
PartyCard.start(function(hidden)
	partyShown = hidden
	LobbyHud.setHidden(hidden)
end)
AchievementToasts.start()
DailyToasts.start()
TumblePassToasts.start()
TitleTags.start()
ChatTags.start()
SettingsMenu.start()
PlaytimeChip.start()
BoxChip.start()
VipInvite.start()
IconTips.start()
UiSounds.start()
JoiningNotice.start()
Elevator.start(PracticeRules.ATTR.Joining)
-- The lobby's music: the DJ booth's pick (DjRules), a toast naming each new one and who put it on. While the pick's
-- songs have no ids yet, or none of them loads (Music drops them: MusicSong goes nil), the old lo-fi track plays.
local function playBed()
	Music.play(if Players.LocalPlayer:GetAttribute("MusicSong") == nil then { "LobbyMusic" } else {})
end
local function playDj()
	local songs = MusicRules.playable(DjRules.songs(DjRules.track(workspace:GetAttribute(DjRules.ATTR.Track))))
	Music.songs(songs, Config.SONG_LEVELS.Whole)
	playBed()
end
playDj()
Players.LocalPlayer:GetAttributeChangedSignal("MusicSong"):Connect(playBed)
workspace:GetAttributeChangedSignal(DjRules.ATTR.Track):Connect(function()
	playDj()
	local by = workspace:GetAttribute(DjRules.ATTR.By)
	local track = DjRules.track(workspace:GetAttribute(DjRules.ATTR.Track))
	Ui.toast(if type(by) == "string" then `{by} put on {track.name}` else track.name, Ui.COLOR.Vip)
end)
task.spawn(function()
	local lobby = workspace:WaitForChild("Lobby") :: Model
	local grass = lobby:WaitForChild("Grass") :: BasePart
	local half = Vector2.new(grass.Size.X, grass.Size.Z) / 2
	local mid = Vector2.new(grass.Position.X, grass.Position.Z)
	Scenery.around(lobby, {
		skip = { Grass = true },
		ground = grass.Position.Y + grass.Size.Y / 2,
		limit = { lo = mid - half, hi = mid + half },
		flockHeight = Config.SCENERY.lobbyFlockHeight,
	})
end)
LobbyCamera.start(function()
	return partyShown or LobbyHud.isMenuOpen() or SettingsMenu.isOpen() or CodexMenu.isOpen() or EmoteWheel.isOpen()
end)
EmoteWheel.start({
	blocked = function()
		return LobbyHud.isMenuOpen() or SettingsMenu.isOpen() or CodexMenu.isOpen()
	end,
	onLocked = function()
		LobbyHud.openShop("Emotes")
	end,
	drawKeyHint = true,
})
-- Plays every player's emotes and sidesteps (lost with the lobby Weapon Yard in 0.6.28.0, restored 0.8.15.0).
WeaponAnimator.start()
Binder.bindFolder(components)

print(`[Client] Hello {Players.LocalPlayer.Name}, lobby version {Version}`)

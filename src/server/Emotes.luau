--!strict
-- Emotes (Config.EMOTES, EmoteMoves) in both places: RequestEmote plays an emote the player owns (their mirrored
-- CosmeticRules.ATTR.Owned) by setting the player attributes EmoteMoves.ATTR.Emote and EmoteAt, which every
-- client plays (WeaponAnimator); "" stops it. Clients stop it themselves when the player attacks or jumps out of a loop
-- (the player's own client then sends ""); `stop` ends it from the server (a hit in a match). A respawn clears it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local CosmeticRules = require(ReplicatedStorage.Shared.CosmeticRules)
local EmoteMoves = require(ReplicatedStorage.Shared.EmoteMoves)
local RemoteService = require(script.Parent.RemoteService)
local Validate = require(ReplicatedStorage.Shared.Validate)

local Emotes = {}

for _, emote in Config.EMOTES do
	assert(EmoteMoves.MOVES[emote.id], `Emote {emote.id} has no move in EmoteMoves`)
end

-- Ends `player`'s emote, if one is playing.
function Emotes.stop(player: Player)
	if player:GetAttribute(EmoteMoves.ATTR.Emote) then
		player:SetAttribute(EmoteMoves.ATTR.Emote, nil)
		player:SetAttribute(EmoteMoves.ATTR.EmoteAt, nil)
	end
end

-- Plays emote `id` (a Config.EMOTES id) for `player` if they own it and have a living character. True when it did.
function Emotes.play(player: Player, id: string): boolean
	local owned = CosmeticRules.decodeOwned(player:GetAttribute(CosmeticRules.ATTR.Owned))
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not table.find(owned, `Emote{id}`) or not humanoid or humanoid.Health <= 0 then
		return false
	end
	player:SetAttribute(EmoteMoves.ATTR.Emote, id)
	player:SetAttribute(EmoteMoves.ATTR.EmoteAt, workspace:GetServerTimeNow())
	return true
end

-- Call once, after RemoteService.start.
function Emotes.start()
	local options: { string } = { "" }
	for _, emote in Config.EMOTES do
		table.insert(options, emote.id)
	end
	RemoteService.listen("RequestEmote", { Validate.oneOf(options) }, function(player, id)
		if id == "" then
			Emotes.stop(player)
		else
			Emotes.play(player, id :: string)
		end
	end)
	local function watch(player: Player)
		player.CharacterAdded:Connect(function()
			Emotes.stop(player)
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
end

return Emotes

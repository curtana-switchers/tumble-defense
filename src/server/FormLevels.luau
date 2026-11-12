--!strict
-- Each player's form levels (LevelRules) from the XP saved in their profile (Profiles, `forms`): read when the
-- profile loads, mirrored to clients in the player attributes LevelRules.ATTR.Levels and ATTR.Stars (mastery
-- stars), and raised by `bank`. A level raises its form's damage (`damage`, read by the match's weapons and
-- defenses). In the Testing Range `pin` makes every form of a player's count as one level (damage and attribute).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local LevelRules = require(ReplicatedStorage.Shared.LevelRules)
local Profiles = require(script.Parent.Profiles)

local FormLevels = {}

-- Levels by UserId, then form.
local levels: { [number]: { [string]: number } } = {}
-- The one level every form counts as, by UserId (`pin`).
local pinned: { [number]: number? } = {}

local function refresh(player: Player, forms: { [string]: number })
	local own, stars = {}, {}
	for form, xp in forms do
		own[form] = (LevelRules.level(xp))
		stars[form] = (LevelRules.stars(xp))
	end
	levels[player.UserId] = own
	local shown = own
	local pin = pinned[player.UserId]
	if pin then
		shown = {}
		for _, ids in { Config.DEFENSES, Config.WEAPONS } :: { { [string]: any } } do
			for form in ids do
				if pin > 0 then
					shown[form] = pin
				end
			end
		end
	end
	player:SetAttribute(LevelRules.ATTR.Levels, LevelRules.encode(shown))
	player:SetAttribute(LevelRules.ATTR.Stars, LevelRules.encode(stars))
end

-- The damage multiplier `form`'s level gives the player with `userId` (1 when unknown).
function FormLevels.damage(userId: number, form: string): number
	local pin = pinned[userId]
	if pin then
		return LevelRules.damage(pin)
	end
	local own = levels[userId]
	return LevelRules.damage(own and own[form] or 0)
end

-- The Testing Range: every form of `player`'s counts as `level` (nil = their own levels again).
function FormLevels.pin(player: Player, level: number?)
	pinned[player.UserId] = level
	local data = Profiles.get(player)
	refresh(player, if data then data.forms else {})
end

-- Adds each form's XP in `gains` (form -> XP, positive) to `player`'s profile. Returns what was banked (empty
-- when their profile isn't loaded).
function FormLevels.bank(player: Player, gains: { [string]: number }): { LevelRules.Gain }
	local data = Profiles.get(player)
	local banked = {}
	if not data then
		return banked
	end
	for form, gained in gains do
		if gained > 0 then
			local xp = (data.forms[form] or 0) + gained
			data.forms[form] = xp
			table.insert(banked, { form = form, xp = xp, gained = gained })
		end
	end
	refresh(player, data.forms)
	return banked
end

-- `keepLeavers`: keep a player's levels after they leave (the match: their placed defenses still fire).
-- Call once, after Profiles.start.
function FormLevels.start(keepLeavers: boolean)
	Profiles.onLoaded(function(player, data)
		refresh(player, data.forms)
	end)
	if not keepLeavers then
		Players.PlayerRemoving:Connect(function(player)
			levels[player.UserId] = nil
			pinned[player.UserId] = nil
		end)
	end
end

return FormLevels

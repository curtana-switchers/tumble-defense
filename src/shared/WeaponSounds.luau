--!strict
-- A weapon's sounds (Config.SOUNDS keys), for a player: the weapon's own (Config.WEAPONS startSound, strikeSound,
-- hitSound), each one that player's equipped skin for it sets (Cosmetic.sounds) taking its place, so a skin can
-- sound different. "" in a skin silences that one. Pure logic.
local Config = require(script.Parent.Config)
local CosmeticRules = require(script.Parent.CosmeticRules)
local Types = require(script.Parent.Types)

local WeaponSounds = {}

export type Set = {
	-- As the attack starts, with each strike (nil = none) and where it hurts an enemy or a dummy.
	start: string?,
	strike: string?,
	hit: string?,
}

for id, cosmetic in Config.COSMETICS do
	local sounds = cosmetic.sounds
	if sounds then
		assert(cosmetic.form and Config.WEAPONS[cosmetic.form], `{id}: sounds on a cosmetic that isn't a weapon skin`)
		for _, name: string? in { sounds.start, sounds.strike, sounds.hit } :: { string? } do
			assert(name == nil or name == "" or Config.SOUNDS[name], `{id}: unknown sound {name}`)
		end
	end
end

local function pick(own: string?, skin: string?): string?
	if skin == "" then
		return nil
	end
	return skin or own
end

-- `weapon`'s sounds with `player`'s equipped skin for it (none: the weapon's own).
function WeaponSounds.of(weapon: Types.WeaponId, player: Player?): Set
	local stats = Config.WEAPONS[weapon]
	if not stats then
		return {}
	end
	local skinId = player and CosmeticRules.equippedIn(player:GetAttribute(CosmeticRules.ATTR.Equipped), weapon)
	local skin = skinId and Config.COSMETICS[skinId]
	local sounds = skin and skin.sounds
	return {
		start = pick(stats.startSound, sounds and sounds.start),
		strike = pick(stats.strikeSound, sounds and sounds.strike),
		hit = pick(stats.hitSound, sounds and sounds.hit),
	}
end

return WeaponSounds

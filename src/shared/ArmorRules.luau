--!strict
-- Pure Armored rules: armor pieces soak up damage before HP, Heavy hits hurt them more, and while any piece is
-- left only some statuses get through. Testable through MCP. EnemyService keeps one Types.ArmorState per enemy
-- and mirrors each piece's HP to the attribute `attr(piece)` (nil = gone) for clients.
local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

local ArmorRules = {}

local allowed: { [Types.StatusId]: boolean } = {}
for _, status in Config.ARMOR_STATUSES do
	allowed[status] = true
end

function ArmorRules.attr(piece: Types.ArmorId): string
	return `Armor{piece}`
end

-- The pieces in `pieces` (duplicates and unknown ids dropped), outermost first, each with its share of `maxHp`.
function ArmorRules.new(pieces: { Types.ArmorId }?, maxHp: number): Types.ArmorState
	local state: Types.ArmorState = {}
	local seen = {}
	for _, id in pieces or {} :: { Types.ArmorId } do
		local stats = Config.ARMOR[id]
		if stats and not seen[id] then
			seen[id] = true
			table.insert(state, { id = id, hp = math.max(1, math.round(stats.hpShare * maxHp)) })
		end
	end
	table.sort(state, function(a, b)
		return Config.ARMOR[a.id].order < Config.ARMOR[b.id].order
	end)
	return state
end

-- Takes `amount` of `element` damage off the pieces, outermost first (Heavy does Config.ARMOR_HEAVY times as
-- much to armor, and `multiplier` scales it further, from Rusted). Returns the damage left over for HP and the
-- pieces it broke, in order.
function ArmorRules.absorb(
	state: Types.ArmorState,
	amount: number,
	element: Types.Element,
	multiplier: number?
): (number, { Types.ArmorId })
	local scale = (if element == "Heavy" then Config.ARMOR_HEAVY else 1) * (multiplier or 1)
	local broken = {}
	while amount > 0 and #state > 0 do
		local piece = state[1]
		local dealt = amount * scale
		if dealt < piece.hp then
			piece.hp -= dealt
			return 0, broken
		end
		amount -= piece.hp / scale
		table.remove(state, 1)
		table.insert(broken, piece.id)
	end
	return math.max(0, amount), broken
end

-- Knocks off the outermost piece and returns it, or nil when there is none.
function ArmorRules.knockOff(state: Types.ArmorState): Types.ArmorId?
	local piece = table.remove(state, 1)
	return if piece then piece.id else nil
end

-- True when an enemy wearing `state` can take `status` (any status once all its armor is gone).
function ArmorRules.allows(state: Types.ArmorState, status: Types.StatusId): boolean
	return #state == 0 or allowed[status] == true
end

-- Share of a knock the pieces left in `state` take off (their `knockResist`, at most 1).
function ArmorRules.knockResist(state: Types.ArmorState): number
	local total = 0
	for _, piece in state do
		total += Config.ARMOR[piece.id].knockResist
	end
	return math.min(1, total)
end

-- True when the pieces left in `state` stop knocks outright (Config.ARMOR_KNOCK_STUN): Staggered instead.
function ArmorRules.stopsKnocks(state: Types.ArmorState): boolean
	return ArmorRules.knockResist(state) >= Config.ARMOR_KNOCK_STUN
end

-- What a kill pays: `reward` plus Config.ARMOR_REWARD of it per piece the enemy spawned with.
function ArmorRules.reward(reward: number, pieces: number): number
	return math.round(reward * (1 + Config.ARMOR_REWARD * pieces))
end

return ArmorRules

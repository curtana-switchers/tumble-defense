--!strict
-- Playtime rewards (user 2026-11-15; Config.PLAYTIME, Common.Playtime): gifts for active play, claimed with a tap.
-- The clock (profile `playtime`) counts active seconds since the session began, carried across teleports and
-- rejoins, starting over after Config.PLAYTIME.away seconds out of the game. Gift `n` comes at `at(n)` seconds; gifts
-- reached and not claimed wait. Pure logic, testable through MCP.
local Config = require(script.Parent.Config)
local StockRules = require(script.Parent.StockRules)

local PLAYTIME = Config.PLAYTIME

export type Clock = {
	-- Active seconds this session.
	seconds: number,
	-- Gifts claimed this session.
	claimed: number,
	-- os.time() the clock last ticked (0: never), for the away check.
	last: number,
}
-- What a gift pays: goods into the stock (good id -> count) and seconds of the Playtime Boost.
export type Gift = { goods: { [string]: number }, boost: number }
-- The clock as the client sees it: gifts ready, seconds to the next one, and the server time those seconds were
-- counted at while the clock runs (0 while paused, idle).
export type View = { ready: number, left: number, at: number }

local PlaytimeRules = {}

PlaytimeRules.ATTR = table.freeze({
	-- Player: the clock's View (`encode`).
	Playtime = "Playtime",
	-- Player: the Playtime Boost's end (server time; nil = none).
	PlayBoostUntil = "PlayBoostUntil",
	-- Player: the last gift claimed (`encodeGift`), for its toast.
	PlaytimeGift = "PlaytimeGift",
})

-- How often at most a client reports input (RequestPlaytimeActive), in seconds.
PlaytimeRules.ACTIVE_EVERY = 20

-- Potions a repeat gift may roll, in stock order: the plain ones and the Enduring ones.
local plain: { string } = {}
local enduring: { string } = {}
for _, id in StockRules.STOCKABLE do
	local good = Config.GOODS[id]
	if good.kind == "Potion" then
		table.insert(if good.buff and good.buff.lasts == "Run" then enduring else plain, id)
	end
end
PlaytimeRules.POTIONS = table.freeze(plain)
PlaytimeRules.ENDURING = table.freeze(enduring)

-- Helper goods a repeat gift may swap a potion for (Speed Boots, Regen Tonic, Overclock; Second Chance isn't one).
local helpers: { string } = {}
for _, id in StockRules.STOCKABLE do
	if Config.GOODS[id].helper then
		table.insert(helpers, id)
	end
end
PlaytimeRules.HELPERS = table.freeze(helpers)

function PlaytimeRules.newClock(): Clock
	return { seconds = 0, claimed = 0, last = 0 }
end

local function count(value: unknown): number
	return if type(value) == "number" and value == value and value >= 0 and value < math.huge then value else 0
end

-- A saved clock made safe (missing or broken fields read 0).
function PlaytimeRules.clean(raw: unknown): Clock
	local clock: { [string]: unknown } = if type(raw) == "table" then raw :: any else {}
	return {
		seconds = count(clock.seconds),
		claimed = math.floor(count(clock.claimed)),
		last = count(clock.last),
	}
end

-- Active seconds gift `n` (1 = the first) comes at.
function PlaytimeRules.at(n: number): number
	local steps = PLAYTIME.steps
	if n <= #steps then
		return steps[n]
	end
	return steps[#steps] + (n - #steps) * PLAYTIME.every
end

-- Gifts reached after `seconds` of active play.
function PlaytimeRules.reached(seconds: number): number
	local steps = PLAYTIME.steps
	local last = steps[#steps]
	if seconds >= last then
		return #steps + math.floor((seconds - last) / PLAYTIME.every)
	end
	local n = 0
	for _, at in steps do
		if seconds >= at then
			n += 1
		end
	end
	return n
end

-- Gifts reached and not claimed yet.
function PlaytimeRules.ready(clock: Clock): number
	return math.max(PlaytimeRules.reached(clock.seconds) - clock.claimed, 0)
end

-- Active seconds left until the next gift is reached.
function PlaytimeRules.left(clock: Clock): number
	return math.max(PlaytimeRules.at(PlaytimeRules.reached(clock.seconds) + 1) - clock.seconds, 0)
end

-- Whether a clock that last ticked at `last` starts over at os.time() `now`: out of the game too long.
function PlaytimeRules.expired(last: number, now: number): boolean
	return last > 0 and now - last > PLAYTIME.away
end

-- Gift `n`'s contents: the ladder's in turn, then the repeat gift with its potions rolled by `random`.
function PlaytimeRules.gift(n: number, random: Random): Gift
	local ladder = PLAYTIME.ladder[n]
	if ladder then
		return { goods = table.clone(ladder.goods), boost = ladder.boost }
	end
	local repeats = PLAYTIME.repeats
	local goods: { [string]: number } = {}
	local potions = repeats.potions
	if potions > 0 and #helpers > 0 and random:NextNumber() < repeats.helper then
		goods[helpers[random:NextInteger(1, #helpers)]] = 1
		potions -= 1
	end
	for _ = 1, potions do
		local pool = if #enduring > 0 and random:NextNumber() < repeats.enduring then enduring else plain
		local id = pool[random:NextInteger(1, #pool)]
		goods[id] = (goods[id] or 0) + 1
	end
	return { goods = goods, boost = repeats.boost }
end

-- A gift in words for its toast: "Healing Draught · +10 min Playtime Boost".
function PlaytimeRules.describe(gift: Gift): string
	local parts = {}
	local ids = {}
	for id in gift.goods do
		if Config.GOODS[id] then
			table.insert(ids, id)
		end
	end
	table.sort(ids, function(a, b)
		return Config.GOODS[a].order < Config.GOODS[b].order
	end)
	for _, id in ids do
		local amount = gift.goods[id]
		local name = Config.GOODS[id].displayName
		table.insert(parts, if amount > 1 then `{amount}x {name}` else name)
	end
	if gift.boost > 0 then
		table.insert(parts, `+{math.floor(gift.boost / 60)} min Playtime Boost`)
	end
	return table.concat(parts, " · ")
end

function PlaytimeRules.encode(view: View): string
	return `{view.ready},{math.ceil(view.left)},{view.at}`
end

function PlaytimeRules.decode(value: unknown): View?
	if type(value) ~= "string" then
		return nil
	end
	local parts = string.split(value, ",")
	local ready, left, at = tonumber(parts[1]), tonumber(parts[2]), tonumber(parts[3])
	if not (ready and left and at) then
		return nil
	end
	return { ready = ready, left = left, at = at }
end

-- Seconds left to the next gift at server time `now`, as `view` counts them.
function PlaytimeRules.leftAt(view: View, now: number): number
	return if view.at > 0 then math.max(view.left - (now - view.at), 0) else view.left
end

-- Gift `n` (claim number, so a repeat of the same gift toasts again) and its contents as one attribute value.
function PlaytimeRules.encodeGift(n: number, gift: Gift): string
	local parts = { tostring(n), tostring(gift.boost) }
	for id, amount in gift.goods do
		table.insert(parts, `{id}={amount}`)
	end
	return table.concat(parts, ",")
end

function PlaytimeRules.decodeGift(value: unknown): (number?, Gift?)
	if type(value) ~= "string" then
		return nil, nil
	end
	local parts = string.split(value, ",")
	local n, boost = tonumber(parts[1]), tonumber(parts[2])
	if not (n and boost) then
		return nil, nil
	end
	local goods: { [string]: number } = {}
	for index = 3, #parts do
		local pair = string.split(parts[index], "=")
		local amount = tonumber(pair[2])
		if Config.GOODS[pair[1]] and amount then
			goods[pair[1]] = amount
		end
	end
	return n, { goods = goods, boost = boost }
end

-- Asserts the config is usable: steps rising, ladder goods stockable, potions to roll.
do
	local previous = 0
	for _, at in PLAYTIME.steps do
		assert(at > previous, "PlaytimeRules: steps must rise")
		previous = at
	end
	for _, entry in PLAYTIME.ladder do
		for id in entry.goods do
			assert(StockRules.isStockable(id), `PlaytimeRules: ladder good {id} can't be stocked`)
		end
	end
	assert(#plain > 0, "PlaytimeRules: no potions to roll")
end

return PlaytimeRules

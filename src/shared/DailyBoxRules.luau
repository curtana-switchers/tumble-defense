--!strict
-- The daily box (user 2026-11-15; Config.DAILY_BOX, Common.DailyBox): each UTC day (DailyRules.day) a player opens
-- the free box once and, when Roblox serves them an ad, an ad's roll once (the VIP chest went in the free/paid
-- audit, user 2026-11-17: a paid pass's random roll is a paid random item). A roll pays one reward by weight: a potion or a kit into the stock, XP Boost time, a piece of the next
-- box-only cosmetic (Config.DAILY_BOX.set), a few Cogs or, rarely, a theme cosmetic the player doesn't own (`pool`).
-- Earned rolls (user 2026-11-18: each Daily and Weekly Challenge win bonus banks one, at most DAILY_BOX.banked) open
-- as box "Earned". Saved in the profile as `dailyBox` (the last day each box was opened, the banked rolls) and
-- `boxPieces` (pieces per cosmetic, kept after it's finished). Pure logic, testable through MCP.
local Config = require(script.Parent.Config)
local CosmeticRules = require(script.Parent.CosmeticRules)
local DailyRules = require(script.Parent.DailyRules)
local PlaytimeRules = require(script.Parent.PlaytimeRules)
local StockRules = require(script.Parent.StockRules)
local UnlockRules = require(script.Parent.UnlockRules)

local BOX = Config.DAILY_BOX

export type Box = "Free" | "Ad" | "Earned"
export type RewardKind = "Potion" | "Kit" | "XpBoost" | "Piece" | "Cogs" | "Theme"
export type Rarity = "Common" | "Rare" | "Epic"
-- The last UTC day (DailyRules.day) each box was opened (0: never) and the earned rolls banked.
export type State = { day: number, adDay: number, rolls: number }
export type Pieces = { [string]: number }
-- One roll's reward: `good` for a potion or kit, `seconds` of XP Boost, `piece` (a cosmetic id, `finished` when this
-- piece completed it), `cogs` or a theme `cosmetic`.
export type Reward = {
	kind: RewardKind,
	good: string?,
	seconds: number?,
	piece: string?,
	finished: boolean?,
	cogs: number?,
	cosmetic: string?,
}
export type Odds = { kind: RewardKind, chance: number }

local DailyBoxRules = {}

DailyBoxRules.BOXES = table.freeze({ "Free", "Ad", "Earned" } :: { string })

DailyBoxRules.ATTR = table.freeze({
	-- Player: "day,adDay,rolls" (`encodeState`).
	State = "DailyBox",
	-- Player: pieces per box cosmetic (`encodePieces`).
	Pieces = "BoxPieces",
	-- Player: the last roll opened (`encodeOpened`), for its reveal.
	Opened = "BoxOpened",
	-- The hub's chest model: "serial,rarity" of the last roll anyone opened, for the lid and burst everyone sees
	-- (DailyChest).
	Chest = "ChestOpened",
})

-- What each reward kind is called and drawn as (Icons kinds), for the odds and the reveal.
DailyBoxRules.KINDS = table.freeze({
	Potion = { name = "A potion", icon = "Draught" },
	Kit = { name = "A kit", icon = "RepairKit" },
	XpBoost = { name = "XP Boost", icon = "Xp" },
	Piece = { name = "A cosmetic piece", icon = "Piece" },
	Cogs = { name = "Cogs", icon = "Cog" },
	Theme = { name = "A theme look", icon = "Palette" },
} :: { [RewardKind]: { name: string, icon: string } })

-- How rare each kind is (the reveal's colour and word; user 2026-11-17).
DailyBoxRules.RARITY = table.freeze({
	Potion = "Common",
	Kit = "Common",
	XpBoost = "Common",
	Cogs = "Common",
	Piece = "Rare",
	Theme = "Epic",
} :: { [RewardKind]: Rarity })

-- Each rarity's colour (the reveal's word and frame, the build-up's glow, the chest's burst and Epic beam).
DailyBoxRules.RARITY_COLOR = table.freeze({
	Common = Color3.fromRGB(255, 214, 80),
	Rare = Color3.fromRGB(130, 205, 255),
	Epic = Color3.fromRGB(205, 140, 255),
} :: { [Rarity]: Color3 })

-- Seconds of build-up before a roll shows (user 2026-11-18, juice: the box menu's shake, the hub chest's lid waits as
-- long), longer the rarer.
DailyBoxRules.BUILDUP = table.freeze({ Common = 1.0, Rare = 1.25, Epic = 1.7 } :: { [Rarity]: number })

-- The kits a roll may give, in stock order (Auto Repair and the helpers among them), each by its BOX.kits weight.
local kits: { string } = {}
local kitWeight = 0
for _, id in StockRules.STOCKABLE do
	if Config.GOODS[id].kind == "Kit" then
		table.insert(kits, id)
		kitWeight += BOX.kits[id] or 0
	end
end
DailyBoxRules.KITS = table.freeze(kits)

-- The chance a Kit roll gives kit `id` (0 to 1).
function DailyBoxRules.kitChance(id: string): number
	return if table.find(kits, id) then (BOX.kits[id] or 0) / kitWeight else 0
end

-- A kit picked by weight with `random`.
local function pickKit(random: Random): string
	local pick = random:NextNumber() * kitWeight
	for _, id in kits do
		local weight = BOX.kits[id] or 0
		if pick < weight then
			return id
		end
		pick -= weight
	end
	return kits[#kits]
end

local function count(value: unknown): number
	return if type(value) == "number"
			and value == value
			and value >= 0
			and value < math.huge
		then math.floor(value)
		else 0
end

function DailyBoxRules.newState(): State
	return { day = 0, adDay = 0, rolls = 0 }
end

-- A saved state made safe (missing or broken fields read 0, rolls at most BOX.banked; the retired VIP chest's
-- `vipDay` is dropped).
function DailyBoxRules.clean(raw: unknown): State
	local state: { [string]: unknown } = if type(raw) == "table" then raw :: any else {}
	return { day = count(state.day), adDay = count(state.adDay), rolls = math.min(count(state.rolls), BOX.banked) }
end

-- Banks an earned roll in `state` (a challenge's win bonus). False when BOX.banked are already held.
function DailyBoxRules.bank(state: State): boolean
	if state.rolls >= BOX.banked then
		return false
	end
	state.rolls += 1
	return true
end

-- Saved pieces made safe: box cosmetics only, whole counts above 0.
function DailyBoxRules.cleanPieces(raw: unknown): Pieces
	local pieces: Pieces = {}
	if type(raw) ~= "table" then
		return pieces
	end
	for _, id in BOX.set do
		local n = count((raw :: any)[id])
		if n > 0 then
			pieces[id] = n
		end
	end
	return pieces
end

-- The field of `state` that box `box` was last opened on.
local function field(box: Box): string
	return if box == "Ad" then "adDay" else "day"
end

-- Whether box `box` may be opened on UTC day `today` (DailyRules.day): "Earned" while a roll is banked.
function DailyBoxRules.ready(state: State, box: Box, today: number): boolean
	if box == "Earned" then
		return state.rolls > 0
	end
	return (state :: any)[field(box)] < today
end

-- Marks box `box` opened on `today` ("Earned": one banked roll used).
function DailyBoxRules.mark(state: State, box: Box, today: number)
	if box == "Earned" then
		state.rolls = math.max(state.rolls - 1, 0)
	else
		(state :: any)[field(box)] = today
	end
end

-- The theme cosmetics a Theme roll may pay a player owning cosmetics `owned` and forms `unlocks` (UnlockRules.has):
-- each on-sale theme's (CosmeticRules.onSale) not owned, its skins only for owned forms; sorted by id.
function DailyBoxRules.pool(owned: { string }, unlocks: { string }): { string }
	local pool = {}
	for id, cosmetic in Config.COSMETICS do
		if
			cosmetic.theme
			and CosmeticRules.onSale(cosmetic.theme)
			and not table.find(owned, id)
			and (not cosmetic.form or UnlockRules.has(unlocks, cosmetic.form))
		then
			table.insert(pool, id)
		end
	end
	table.sort(pool)
	return pool
end

-- `player`'s pool from their mirrored attributes (CosmeticRules.ATTR.Owned, UnlockRules.ATTR.Unlocks), for clients.
function DailyBoxRules.poolOf(player: Player): { string }
	return DailyBoxRules.pool(
		CosmeticRules.decodeOwned(player:GetAttribute(CosmeticRules.ATTR.Owned)),
		UnlockRules.decode(player:GetAttribute(UnlockRules.ATTR.Unlocks))
	)
end

-- Pieces cosmetic `id` takes (0 for one that isn't a box cosmetic).
function DailyBoxRules.need(id: string): number
	local cosmetic = Config.COSMETICS[id]
	return if cosmetic and cosmetic.box then cosmetic.box else 0
end

-- The box cosmetic the next piece goes to: the first in the set not finished, or nil when all are.
function DailyBoxRules.nextPiece(pieces: Pieces): string?
	for _, id in BOX.set do
		if (pieces[id] or 0) < DailyBoxRules.need(id) then
			return id
		end
	end
	return nil
end

-- Each reward kind's chance (0 to 1) of a roll with `pieces` saved and theme `pool` (`DailyBoxRules.pool`), in
-- Config order; the piece drops out once every box cosmetic is finished, the Theme roll while the pool is empty.
function DailyBoxRules.odds(pieces: Pieces, pool: { string }): { Odds }
	local open = DailyBoxRules.nextPiece(pieces) ~= nil
	local function counts(kind: string): boolean
		return (kind ~= "Piece" or open) and (kind ~= "Theme" or #pool > 0)
	end
	local total = 0
	for _, entry in BOX.rolls do
		if counts(entry.kind) then
			total += entry.weight
		end
	end
	local list: { Odds } = {}
	for _, entry in BOX.rolls do
		if counts(entry.kind) then
			table.insert(list, { kind = entry.kind :: RewardKind, chance = entry.weight / total })
		end
	end
	return list
end

-- The disclosed odds (user 2026-11-18: shown whether required or not; BoxOddsList draws them): every outcome of a
-- roll with `pieces` saved, by kind (`odds`, so one-time outcomes the player has drop out as there), each kind's
-- items in groups sharing one chance each (`chance` per item, 0 to 1). Mirrors `roll`, so every item's chance adds
-- up to 1 (tests/BoxOdds.luau). The Theme roll's items are its themes ("Frost looks (12)"), each standing for
-- `count` looks of that chance each.
export type OddsItem = { name: string, icon: string, count: number? }
export type OddsGroup = { chance: number, items: { OddsItem } }
export type OddsKind = { kind: RewardKind, name: string, icon: string, chance: number, groups: { OddsGroup } }

-- `ids` (goods) as items, each `chance`, added to `items`.
local function goods(list: { { item: OddsItem, chance: number } }, ids: { string }, chance: number)
	for _, id in ids do
		local good = Config.GOODS[id]
		table.insert(list, { item = { name = good.displayName, icon = good.icon }, chance = chance })
	end
end

-- The odds line theme look `id` falls under ("Frost looks").
function DailyBoxRules.themeLine(id: string): string
	return `{Config.COSMETIC_THEMES[Config.COSMETICS[id].theme :: string].name} looks`
end

function DailyBoxRules.oddsList(pieces: Pieces, pool: { string }): { OddsKind }
	local kinds: { OddsKind } = {}
	for _, entry in DailyBoxRules.odds(pieces, pool) do
		local chance = entry.chance
		local items: { { item: OddsItem, chance: number } } = {}
		if entry.kind == "Potion" then
			local enduring = PlaytimeRules.ENDURING
			local share = if #enduring > 0 then BOX.enduring else 0
			goods(items, PlaytimeRules.POTIONS, chance * (1 - share) / #PlaytimeRules.POTIONS)
			if share > 0 then
				goods(items, enduring, chance * share / #enduring)
			end
		elseif entry.kind == "Kit" then
			for _, id in kits do
				goods(items, { id }, chance * DailyBoxRules.kitChance(id))
			end
		elseif entry.kind == "XpBoost" then
			table.insert(items, {
				item = { name = DailyBoxRules.describe({ kind = "XpBoost", seconds = BOX.xpBoost }), icon = "Xp" },
				chance = chance,
			})
		elseif entry.kind == "Piece" then
			local id = DailyBoxRules.nextPiece(pieces) :: string
			table.insert(
				items,
				{ item = { name = `{Config.COSMETICS[id].name} piece`, icon = "Piece" }, chance = chance }
			)
		elseif entry.kind == "Cogs" then
			local cogs = BOX.cogs
			local steps = math.floor((cogs.max - cogs.min) / cogs.step)
			for step = 0, steps do
				table.insert(items, {
					item = { name = `+{cogs.min + step * cogs.step} Cogs`, icon = "Cog" },
					chance = chance / (steps + 1),
				})
			end
		elseif entry.kind == "Theme" then
			-- One line per theme in CosmeticRules.THEMES order, with its count of looks.
			for _, themeId in CosmeticRules.THEMES do
				local n = 0
				for _, id in pool do
					if Config.COSMETICS[id].theme == themeId then
						n += 1
					end
				end
				if n > 0 then
					local name = `{Config.COSMETIC_THEMES[themeId].name} looks ({n})`
					table.insert(
						items,
						{ item = { name = name, icon = "Palette", count = n }, chance = chance / #pool }
					)
				end
			end
		end
		-- Items sharing a chance (to rounding) in one group, in the order they first come.
		local groups: { OddsGroup } = {}
		for _, each in items do
			local into: OddsGroup? = nil
			for _, group in groups do
				if math.abs(group.chance - each.chance) < 1e-9 then
					into = group
					break
				end
			end
			if into then
				table.insert(into.items, each.item)
			else
				table.insert(groups, { chance = each.chance, items = { each.item } })
			end
		end
		local info = DailyBoxRules.KINDS[entry.kind]
		table.insert(kinds, { kind = entry.kind, name = info.name, icon = info.icon, chance = chance, groups = groups })
	end
	return kinds
end

-- A disclosed chance (0 to 1) as a percent: one decimal from 1% ("47.1%", "40%"), two under it ("0.91%"),
-- "<0.01%" under that.
function DailyBoxRules.oddsPercent(chance: number): string
	local percent = chance * 100
	if percent <= 0 then
		return "0%"
	elseif percent < 0.005 then
		return "<0.01%"
	end
	local places = if percent < 1 then 2 else 1
	local text = string.format(`%.{places}f`, percent)
	text = string.gsub(text, "%.?0+$", "")
	return `{text}%`
end

-- One roll with `pieces` saved and theme `pool` (neither changed here: Common.DailyBox adds the piece or look).
function DailyBoxRules.roll(pieces: Pieces, pool: { string }, random: Random): Reward
	local odds = DailyBoxRules.odds(pieces, pool)
	local pick = random:NextNumber()
	local kind: RewardKind = odds[#odds].kind
	for _, entry in odds do
		if pick < entry.chance then
			kind = entry.kind
			break
		end
		pick -= entry.chance
	end
	if kind == "Potion" then
		local enduring = PlaytimeRules.ENDURING
		local potions = if #enduring > 0 and random:NextNumber() < BOX.enduring then enduring else PlaytimeRules.POTIONS
		return { kind = kind, good = potions[random:NextInteger(1, #potions)] }
	elseif kind == "Kit" then
		return { kind = kind, good = pickKit(random) }
	elseif kind == "XpBoost" then
		return { kind = kind, seconds = BOX.xpBoost }
	elseif kind == "Piece" then
		local id = DailyBoxRules.nextPiece(pieces) :: string
		return { kind = kind, piece = id, finished = (pieces[id] or 0) + 1 >= DailyBoxRules.need(id) }
	elseif kind == "Theme" then
		return { kind = kind, cosmetic = pool[random:NextInteger(1, #pool)] }
	end
	local cogs = BOX.cogs
	local steps = math.floor((cogs.max - cogs.min) / cogs.step)
	return { kind = kind, cogs = cogs.min + random:NextInteger(0, steps) * cogs.step }
end

-- A reward in words: "Swiftness", "+15 min XP Boost", "Starforged Core piece (3/8)", "Starforged Core!", "+80 Cogs",
-- "Frost Arrow Tower".
-- `have`: the cosmetic's pieces after this one.
function DailyBoxRules.describe(reward: Reward, have: number?): string
	if reward.good and Config.GOODS[reward.good] then
		return Config.GOODS[reward.good].displayName
	elseif reward.kind == "XpBoost" then
		return `+{math.floor((reward.seconds or 0) / 60)} min XP Boost`
	elseif reward.kind == "Piece" and reward.piece then
		local name = Config.COSMETICS[reward.piece].name
		if reward.finished then
			return `{name} complete!`
		end
		return `{name} piece ({have or "?"}/{DailyBoxRules.need(reward.piece)})`
	elseif reward.kind == "Cogs" then
		return `+{reward.cogs or 0} Cogs`
	elseif reward.kind == "Theme" and reward.cosmetic and Config.COSMETICS[reward.cosmetic] then
		return Config.COSMETICS[reward.cosmetic].name
	end
	return DailyBoxRules.KINDS[reward.kind].name
end

-- The Icons kind a reward is drawn as: the good's own icon, else its kind's.
function DailyBoxRules.icon(reward: Reward): string
	local good = reward.good and Config.GOODS[reward.good]
	return if good then good.icon else DailyBoxRules.KINDS[reward.kind].icon
end

-- "62%" (a whole percent, at least "1%"; "<1%" under it).
function DailyBoxRules.percent(chance: number): string
	local whole = math.floor(chance * 100 + 0.5)
	return if chance > 0 and whole < 1 then "<1%" else `{whole}%`
end

-- Seconds until the next UTC day at os.time() `now` (a box opened today is ready again then).
function DailyBoxRules.secondsLeft(now: number): number
	return DailyRules.secondsLeft(now)
end

function DailyBoxRules.today(now: number): number
	return DailyRules.day(now)
end

function DailyBoxRules.encodeState(state: State): string
	return `{state.day},{state.adDay},{state.rolls}`
end

function DailyBoxRules.decodeState(value: unknown): State?
	if type(value) ~= "string" then
		return nil
	end
	local parts = string.split(value, ",")
	local day, adDay = tonumber(parts[1]), tonumber(parts[2])
	if not (day and adDay) then
		return nil
	end
	return { day = day, adDay = adDay, rolls = tonumber(parts[3]) or 0 }
end

function DailyBoxRules.encodePieces(pieces: Pieces): string
	local parts = {}
	for _, id in BOX.set do
		if pieces[id] then
			table.insert(parts, `{id}={pieces[id]}`)
		end
	end
	return table.concat(parts, ",")
end

function DailyBoxRules.decodePieces(value: unknown): Pieces
	local pieces: Pieces = {}
	if type(value) ~= "string" or value == "" then
		return pieces
	end
	for _, pair in string.split(value, ",") do
		local parts = string.split(pair, "=")
		local n = tonumber(parts[2])
		if n and DailyBoxRules.need(parts[1]) > 0 then
			pieces[parts[1]] = n
		end
	end
	return pieces
end

-- Roll `n` (a serial, so the same reward twice still reveals), from box `box`, as one attribute value.
function DailyBoxRules.encodeOpened(n: number, box: Box, reward: Reward): string
	return table.concat({
		tostring(n),
		box,
		reward.kind,
		reward.good or reward.piece or reward.cosmetic or "",
		tostring(reward.seconds or reward.cogs or 0),
		if reward.finished then "1" else "0",
	}, ",")
end

function DailyBoxRules.decodeOpened(value: unknown): (number?, Box?, Reward?)
	if type(value) ~= "string" then
		return nil, nil, nil
	end
	local parts = string.split(value, ",")
	local n, box, kind, amount = tonumber(parts[1]), parts[2], parts[3], tonumber(parts[5])
	if
		not n
		or not table.find(DailyBoxRules.BOXES, box)
		or not DailyBoxRules.KINDS[kind :: RewardKind]
		or not amount
	then
		return nil, nil, nil
	end
	local reward: Reward = { kind = kind :: RewardKind }
	local id = parts[4]
	if (kind == "Potion" or kind == "Kit") and Config.GOODS[id] then
		reward.good = id
	elseif kind == "Piece" and DailyBoxRules.need(id) > 0 then
		reward.piece = id
		reward.finished = parts[6] == "1"
	elseif kind == "XpBoost" then
		reward.seconds = amount
	elseif kind == "Cogs" then
		reward.cogs = amount
	elseif kind == "Theme" and Config.COSMETICS[id] then
		reward.cosmetic = id
	else
		return nil, nil, nil
	end
	return n, box :: Box, reward
end

-- Asserts the config is usable: kits to roll, the set's cosmetics boxed and unique, rolls weighted.
do
	assert(#kits > 0, "DailyBoxRules: no kits to roll")
	for _, id in kits do
		assert((BOX.kits[id] or 0) > 0, `DailyBoxRules: kit {id} has no box weight (Config.DAILY_BOX.kits)`)
	end
	local seen = {}
	for _, id in BOX.set do
		assert(DailyBoxRules.need(id) > 0, `DailyBoxRules: {id} has no box pieces`)
		assert(not seen[id], `DailyBoxRules: {id} twice in the set`)
		seen[id] = true
	end
	for id, cosmetic in Config.COSMETICS do
		assert(not cosmetic.box or seen[id], `DailyBoxRules: box cosmetic {id} isn't in the set`)
	end
	for _, entry in BOX.rolls do
		assert(
			entry.weight > 0 and DailyBoxRules.KINDS[entry.kind :: RewardKind],
			`DailyBoxRules: bad roll {entry.kind}`
		)
	end
	assert(BOX.cogs.max >= BOX.cogs.min and BOX.cogs.step > 0, "DailyBoxRules: bad Cogs range")
	assert(BOX.banked >= 1, "DailyBoxRules: banked rolls under 1")
	for _, themeId in Config.THEMES_HELD do
		assert(table.find(CosmeticRules.THEMES, themeId), `DailyBoxRules: held theme {themeId} isn't sold`)
	end
end

return DailyBoxRules

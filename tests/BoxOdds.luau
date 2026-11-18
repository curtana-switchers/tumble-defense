--!strict
-- The daily box's disclosed odds (DailyBoxRules.oddsList) against its roll: every item's chance adds up to 1, and
-- 200,000 rolls land on each item within 0.3 points of its chance, with no piece saved and with every box cosmetic
-- finished (its piece drops out), with a fresh player's theme pool and an empty one (the Theme roll drops out). Then
-- the pool (owned looks and locked forms' skins left out, held themes too) and the banked earned rolls. Paste into
-- MCP execute_luau (Server, during a playtest: Edit mode can serve a stale module). Returns "BoxOdds OK" or the
-- problems.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local DailyBoxRules = require(ReplicatedStorage.Shared.DailyBoxRules)

local ROLLS = 200000
local problems = {}

-- An item's name for a reward, as oddsList names it (a theme look by its theme's line).
local function nameOf(reward: DailyBoxRules.Reward, pool: { string }): string
	if reward.kind == "Theme" then
		local line = DailyBoxRules.themeLine(reward.cosmetic :: string)
		local n = 0
		for _, id in pool do
			n += if DailyBoxRules.themeLine(id) == line then 1 else 0
		end
		return `{line} ({n})`
	elseif reward.kind == "Piece" then
		return `{Config.COSMETICS[reward.piece :: string].name} piece`
	end
	return DailyBoxRules.describe(reward)
end

local function check(label: string, pieces: DailyBoxRules.Pieces, pool: { string })
	local expected: { [string]: number } = {}
	local total = 0
	for _, kind in DailyBoxRules.oddsList(pieces, pool) do
		local inKind = 0
		for _, group in kind.groups do
			for _, item in group.items do
				local chance = group.chance * (item.count or 1)
				expected[item.name] = (expected[item.name] or 0) + chance
				inKind += chance
			end
		end
		if math.abs(inKind - kind.chance) > 1e-9 then
			table.insert(problems, `{label}: {kind.kind} items add up to {inKind}, not {kind.chance}`)
		end
		total += kind.chance
	end
	if math.abs(total - 1) > 1e-9 then
		table.insert(problems, `{label}: kinds add up to {total}`)
	end
	local seen: { [string]: number } = {}
	local random = Random.new(7)
	for at = 1, ROLLS do
		local name = nameOf(DailyBoxRules.roll(pieces, pool, random), pool)
		seen[name] = (seen[name] or 0) + 1
		if at % 20000 == 0 then
			task.wait()
		end
	end
	for name in seen do
		if not expected[name] then
			table.insert(problems, `{label}: rolled {name}, not in the list`)
		end
	end
	for name, chance in expected do
		local got = (seen[name] or 0) / ROLLS
		if math.abs(got - chance) > 0.003 then
			table.insert(problems, `{label}: {name} listed {chance}, rolled {got}`)
		end
	end
end

local CosmeticRules = require(ReplicatedStorage.Shared.CosmeticRules)
local UnlockRules = require(ReplicatedStorage.Shared.UnlockRules)

local freshPool = DailyBoxRules.pool({}, {})
check("fresh", {}, freshPool)
local finished: DailyBoxRules.Pieces = {}
for _, id in Config.DAILY_BOX.set do
	finished[id] = DailyBoxRules.need(id)
end
check("finished", finished, freshPool)
for _, kind in DailyBoxRules.oddsList(finished, freshPool) do
	if kind.kind == "Piece" then
		table.insert(problems, "finished: the piece still listed")
	end
end
check("no looks left", {}, {})
for _, kind in DailyBoxRules.oddsList({}, {}) do
	if kind.kind == "Theme" then
		table.insert(problems, "no looks left: the Theme roll still listed")
	end
end

-- The pool: sold themes only (no Tumble Pass theme), skins only for owned forms, owned looks left out.
local locked, theme = nil, CosmeticRules.THEMES[1]
for id, cosmetic in Config.COSMETICS do
	if cosmetic.theme == theme and cosmetic.form and UnlockRules.isLockable(cosmetic.form) then
		locked = id
		break
	end
end
for _, id in freshPool do
	local cosmetic = Config.COSMETICS[id]
	if not CosmeticRules.onSale(cosmetic.theme :: string) then
		table.insert(problems, `pool: {id} isn't from a theme on sale`)
	elseif cosmetic.form and not UnlockRules.has({}, cosmetic.form) then
		table.insert(problems, `pool: {id} is for a locked form`)
	end
end
if locked then
	local form = Config.COSMETICS[locked].form :: string
	if not table.find(DailyBoxRules.pool({}, { form }), locked) then
		table.insert(problems, `pool: {locked} missing once {form} is owned`)
	end
end
local confetti = `{theme}Confetti`
if not table.find(freshPool, confetti) or table.find(DailyBoxRules.pool({ confetti }, {}), confetti) then
	table.insert(problems, `pool: {confetti} not in a fresh pool or still in once owned`)
end

-- Earned rolls: banked up to the cap, one used per Earned open, the state round-trips.
local state = DailyBoxRules.newState()
for _ = 1, Config.DAILY_BOX.banked do
	assert(DailyBoxRules.bank(state), "bank under the cap")
end
assert(not DailyBoxRules.bank(state) and state.rolls == Config.DAILY_BOX.banked, "bank over the cap")
assert(DailyBoxRules.ready(state, "Earned", 1) and DailyBoxRules.ready(state, "Free", 1), "earned ready")
DailyBoxRules.mark(state, "Earned", 1)
assert(state.rolls == Config.DAILY_BOX.banked - 1 and state.day == 0, "earned mark")
local back = DailyBoxRules.decodeState(DailyBoxRules.encodeState(state)) :: DailyBoxRules.State
assert(back.rolls == state.rolls, "state round trip")
assert((DailyBoxRules.decodeState("5,4") :: DailyBoxRules.State).rolls == 0, "old state value")
assert(DailyBoxRules.clean({ day = 1, rolls = 99 }).rolls == Config.DAILY_BOX.banked, "clean caps rolls")
local _, _, opened =
	DailyBoxRules.decodeOpened(DailyBoxRules.encodeOpened(1, "Earned", { kind = "Theme", cosmetic = confetti }))
assert(opened and opened.cosmetic == confetti, "opened Theme round trip")
assert(DailyBoxRules.oddsPercent(0.4) == "40%" and DailyBoxRules.oddsPercent(40 / 85) == "47.1%")
assert(DailyBoxRules.oddsPercent(0.1 / 11) == "0.91%" and DailyBoxRules.oddsPercent(0.00001) == "<0.01%")

return if #problems == 0 then "BoxOdds OK" else table.concat(problems, "\n")

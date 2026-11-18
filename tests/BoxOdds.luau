--!strict
-- The daily box's disclosed odds (DailyBoxRules.oddsList) against its roll: every item's chance adds up to 1, and
-- 200,000 rolls land on each item within 0.3 points of its chance, with no piece saved and with every box cosmetic
-- finished (its piece drops out). Paste into MCP execute_luau (Server, during a playtest: Edit mode can serve a
-- stale module). Returns "BoxOdds OK" or the problems.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local DailyBoxRules = require(ReplicatedStorage.Shared.DailyBoxRules)

local ROLLS = 200000
local problems = {}

-- An item's name for a reward, as oddsList names it.
local function nameOf(reward: DailyBoxRules.Reward): string
	if reward.kind == "Piece" then
		return `{Config.COSMETICS[reward.piece :: string].name} piece`
	end
	return DailyBoxRules.describe(reward)
end

local function check(label: string, pieces: DailyBoxRules.Pieces)
	local expected: { [string]: number } = {}
	local total = 0
	for _, kind in DailyBoxRules.oddsList(pieces) do
		local inKind = 0
		for _, group in kind.groups do
			for _, item in group.items do
				expected[item.name] = (expected[item.name] or 0) + group.chance
				inKind += group.chance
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
		local name = nameOf(DailyBoxRules.roll(pieces, random))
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

check("fresh", {})
local finished: DailyBoxRules.Pieces = {}
for _, id in Config.DAILY_BOX.set do
	finished[id] = DailyBoxRules.need(id)
end
check("finished", finished)
for _, kind in DailyBoxRules.oddsList(finished) do
	if kind.kind == "Piece" then
		table.insert(problems, "finished: the piece still listed")
	end
end
assert(DailyBoxRules.oddsPercent(0.4) == "40%" and DailyBoxRules.oddsPercent(40 / 85) == "47.1%")
assert(DailyBoxRules.oddsPercent(0.1 / 11) == "0.91%" and DailyBoxRules.oddsPercent(0.00001) == "<0.01%")

return if #problems == 0 then "BoxOdds OK" else table.concat(problems, "\n")

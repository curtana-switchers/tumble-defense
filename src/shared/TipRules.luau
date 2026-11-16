--!strict
-- Game tips (DESIGN: Game tips, Config.GAME_TIPS), pure logic: which tip a player gets at a build phase's start, and
-- the cards' icon and text. Each tip shows at most once a run and LIMIT times per player in all (the profile's
-- `tips`, counted when it shows), never with the Tips setting off. TipService decides, TutorialHints and EndScreen show.
local CodexRules = require(script.Parent.CodexRules)
local Config = require(script.Parent.Config)

export type TipId = "Leak" | "Broken" | "Boss" | "Idle" | "Coins" | "Tray" | "Loss"
export type Card = { id: TipId, icon: string, text: string }

local TipRules = {}

-- In priority order: a build phase gets the first one that applies. Loss is the end screen's.
TipRules.IDS = table.freeze({ "Leak", "Broken", "Boss", "Idle", "Coins", "Tray", "Loss" } :: { string })
-- Times each tip shows a player in all.
TipRules.LIMIT = 3
-- The SettingsRules id that turns them off.
TipRules.SETTING = "Tips"

-- Whether `id` may go to a player who has seen each tip `counts` times, already got the ones in `sent` this run.
function TipRules.allowed(id: TipId, counts: { [string]: number }, sent: { [string]: true }): boolean
	return not sent[id] and (counts[id] or 0) < TipRules.LIMIT
end

-- The first tip of `applies` (in IDS order) that `allowed` lets through, or nil.
function TipRules.pick(applies: { [string]: true }, counts: { [string]: number }, sent: { [string]: true }): TipId?
	for _, id in TipRules.IDS do
		if applies[id] and TipRules.allowed(id :: TipId, counts, sent) then
			return id :: TipId
		end
	end
	return nil
end

-- The key with the most in `amounts` (ties: the first by name), or nil when it is empty.
function TipRules.top(amounts: { [string]: number }): string?
	local best, most = nil, 0
	for key, amount in amounts do
		if amount > most or (amount == most and best and key < best) then
			best, most = key, amount
		end
	end
	return best
end

-- The counter entry (Config.GAME_TIPS.counters) for an enemy of Codex id `codexId`; a boss's own id takes Boss's,
-- named after it.
local function counterOf(codexId: string): { icon: string, many: string, text: string }
	local counters = Config.GAME_TIPS.counters
	local own = counters[codexId]
	if own then
		return own
	end
	local entry = CodexRules.ENEMIES[codexId]
	local boss = counters.Boss
	return { icon = boss.icon, many = if entry then `The {entry.name}` else boss.many, text = boss.text }
end

-- The card for tip `id`. Leak and Loss name the Codex enemy id `subject`; Idle names a defense's display name.
function TipRules.card(id: TipId, subject: string?): Card
	if id == "Leak" or id == "Loss" then
		local counter = counterOf(subject or "")
		local verb = if id == "Leak" then "got through" else "broke the Core"
		return { id = id, icon = counter.icon, text = `{counter.many} {verb} · {counter.text}` }
	end
	local tip = Config.GAME_TIPS.tips[id]
	local text = string.gsub(tip.text, "{name}", subject or "A trap")
	return { id = id, icon = tip.icon, text = text }
end

-- Whether the satchel's goods (`tray`, its slots' ids joined) have sat untouched long enough: `same` build phases in
-- a row with this same non-empty tray.
function TipRules.trayIdle(tray: string, same: number): boolean
	return tray ~= "" and same >= Config.GAME_TIPS.trayWaves
end

return TipRules

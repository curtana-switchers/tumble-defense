--!strict
-- XP boosts and Keep It as pure rules (Common.XpBoosts, Common.KeepIt, ProgressService): what multiplies a run's
-- form XP, how a purchase extends the XP Boost, and which rented forms a run may keep. Times are server time
-- (workspace:GetServerTimeNow()). Testable through MCP.
local Config = require(script.Parent.Config)
local StatsRules = require(script.Parent.StatsRules)
local UnlockRules = require(script.Parent.UnlockRules)

local BoostRules = {}

-- Player attributes: the XP Boost's end (nil = none), true while a watched ad doubles the next run, the multiplier
-- the run's form XP banked at (ProgressService, for the end screen), and the rented forms this run may keep
-- (comma-separated, end screen).
BoostRules.ATTR = table.freeze({
	XpBoostUntil = "XpBoostUntil",
	AdXpRun = "AdXpRun",
	XpMultiplier = "XpMultiplier",
	KeepIt = "KeepIt",
})

-- The XP Boost's new end after a purchase at `now`: `seconds` more, counted from now when it had run out.
function BoostRules.extend(untilTime: number, now: number, seconds: number): number
	return math.max(untilTime, now) + seconds
end

-- Whether an XP Boost ending at `untilTime` counts for a run whose combat began at `startedAt` (0 = not yet) at
-- `now`: on now, or on at any point since the run began.
function BoostRules.boosted(untilTime: number, startedAt: number, now: number): boolean
	return untilTime > now or (startedAt > 0 and untilTime > startedAt)
end

-- What a run's form XP is multiplied by: VIP's XP boost, the XP Boost and the ad's run multiply together.
function BoostRules.multiplier(vip: boolean, boosted: boolean, adRun: boolean): number
	return (if vip then Config.VIP_BOOST.xp else 1)
		* (if boosted then Config.XP_BOOST.multiplier else 1)
		* (if adRun then Config.AD_XP_RUN else 1)
end

-- A run's account `xp` and `cogs` for a VIP pass owner (`vip`): times Config.VIP_BOOST, rounded down.
function BoostRules.vipRun(xp: number, cogs: number, vip: boolean): (number, number)
	if not vip then
		return xp, cogs
	end
	return math.floor(xp * Config.VIP_BOOST.xp), math.floor(cogs * Config.VIP_BOOST.cogs)
end

-- The rented forms a run's `record` may keep: locked forms not in `unlocks` that were placed, most placed first,
-- at most Config.KEEP_IT_SHOWN.
function BoostRules.keepable(record: StatsRules.PlayerRecord, unlocks: { string }): { string }
	local forms = {}
	for form, formRecord in record.forms do
		if formRecord.placed > 0 and UnlockRules.isLockable(form) and not table.find(unlocks, form) then
			table.insert(forms, form)
		end
	end
	table.sort(forms, function(a, b)
		local placedA, placedB = record.forms[a].placed, record.forms[b].placed
		return if placedA ~= placedB then placedA > placedB else a < b
	end)
	while #forms > Config.KEEP_IT_SHOWN do
		table.remove(forms)
	end
	return forms
end

function BoostRules.encode(forms: { string }): string?
	return if #forms > 0 then table.concat(forms, ",") else nil
end

function BoostRules.decode(value: unknown): { string }
	return if type(value) == "string" and value ~= "" then string.split(value, ",") else {}
end

return BoostRules

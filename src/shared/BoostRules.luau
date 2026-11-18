--!strict
-- XP boosts and Keep It as pure rules (Common.XpBoosts, Common.RobuxUnlocks, ProgressService): what multiplies a
-- run's form XP, how a purchase extends the XP Boost, and which locked forms a run may keep. Times are server time
-- (workspace:GetServerTimeNow()). Testable through MCP.
local Config = require(script.Parent.Config)
local StatsRules = require(script.Parent.StatsRules)
local UnlockRules = require(script.Parent.UnlockRules)

local BoostRules = {}

-- Player attributes: the XP Boost's end (nil = none), true while a watched ad doubles the next run, the multiplier
-- the run's form XP banked at (ProgressService, for the end screen), and the locked forms this run may keep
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

-- What a run's form XP is multiplied by: VIP's XP boost, the XP Boost, the ad's run and the Playtime Boost
-- (`played`; Config.PLAYTIME.boost) multiply together.
function BoostRules.multiplier(vip: boolean, boosted: boolean, adRun: boolean, played: boolean?): number
	return (if vip then Config.VIP_BOOST.xp else 1)
		* (if boosted then Config.XP_BOOST.multiplier else 1)
		* (if adRun then Config.AD_XP_RUN else 1)
		* (if played then Config.PLAYTIME.boost else 1)
end

-- A run's account `xp` and `cogs` for a VIP pass owner (`vip`, times Config.VIP_BOOST) who played it in a party
-- (`party`, times Config.PARTY_BONUS), rounded down.
function BoostRules.run(xp: number, cogs: number, vip: boolean, party: boolean): (number, number)
	local xpTimes = (if vip then Config.VIP_BOOST.xp else 1) * (if party then Config.PARTY_BONUS.xp else 1)
	local cogsTimes = (if vip then Config.VIP_BOOST.cogs else 1) * (if party then Config.PARTY_BONUS.cogs else 1)
	-- A hair over, so 100 x 1.05 isn't floored to 104 by the float.
	return math.floor(xp * xpTimes + 1e-6), math.floor(cogs * cogsTimes + 1e-6)
end

-- Whether form record `formRecord` was used in its run: placed (a trap), or it hurt or killed something (a weapon).
local function used(formRecord: StatsRules.FormRecord): boolean
	return formRecord.placed > 0 or formRecord.kills > 0 or StatsRules.damage(formRecord) > 0
end

-- The locked forms a run's `record` may keep (Keep It, user 2026-11-14: try, then buy): forms not in `unlocks` that
-- were used (a rented trap, a Challenge kit form), most damage first, at most Config.KEEP_IT_SHOWN.
function BoostRules.keepable(record: StatsRules.PlayerRecord, unlocks: { string }): { string }
	local forms = {}
	for form, formRecord in record.forms do
		if used(formRecord) and UnlockRules.isLockable(form) and not table.find(unlocks, form) then
			table.insert(forms, form)
		end
	end
	local function score(form: string): number
		local formRecord = record.forms[form]
		return StatsRules.damage(formRecord) + formRecord.kills + formRecord.placed
	end
	table.sort(forms, function(a, b)
		local scoreA, scoreB = score(a), score(b)
		return if scoreA ~= scoreB then scoreA > scoreB else a < b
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

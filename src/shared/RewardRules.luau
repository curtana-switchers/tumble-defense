--!strict
-- The rewards inbox: what runs banked (form XP, account XP and Cogs with the reward track levels reached, season XP)
-- that the player hasn't seen in the lobby yet (playtest 2026-11-05). The rewards are already saved; the inbox only
-- says what to show. Saved in the profile (`rewards`, Common.RewardInbox) and mirrored as the player attribute
-- ATTR.Rewards (JSON). The end screen shows it (RewardsView); the lobby's rewards panel shows it with an Accept, which
-- empties it (RequestAcceptRewards). Several runs merge: gains add up, saved totals take the latest. Pure logic.
local HttpService = game:GetService("HttpService")

local AccountRules = require(script.Parent.AccountRules)
local LevelRules = require(script.Parent.LevelRules)

export type Inbox = {
	-- Runs merged in (0: empty).
	runs: number,
	-- Each form's saved XP after and the XP gained, by form.
	forms: { [string]: { xp: number, gained: number } },
	-- Account XP saved after and gained, the run Cogs, and the reward track levels reached.
	accountXp: number,
	accountGained: number,
	cogs: number,
	levels: { AccountRules.Reward },
	-- The season (0 for none), its XP before the first merged run and after the last.
	season: number,
	seasonFrom: number,
	seasonXp: number,
}

local RewardRules = {}

RewardRules.ATTR = table.freeze({
	-- The unaccepted Inbox as JSON (nil when empty).
	Rewards = "Rewards",
})

function RewardRules.empty(): Inbox
	return {
		runs = 0,
		forms = {},
		accountXp = 0,
		accountGained = 0,
		cogs = 0,
		levels = {},
		season = 0,
		seasonFrom = 0,
		seasonXp = 0,
	}
end

-- Nothing to show: no XP, Cogs, levels or season XP gained.
function RewardRules.isEmpty(inbox: Inbox): boolean
	if inbox.accountGained > 0 or inbox.cogs > 0 or #inbox.levels > 0 or inbox.seasonXp > inbox.seasonFrom then
		return false
	end
	for _, form in inbox.forms do
		if form.gained > 0 then
			return false
		end
	end
	return true
end

-- Merges one bank into `inbox` in place: form gains, the account gain, and season `season`'s XP before and after
-- (`from`, `to`). A bank that gained nothing changes nothing. `newRun`: counts as another run.
function RewardRules.add(
	inbox: Inbox,
	forms: { LevelRules.Gain },
	account: AccountRules.Gain?,
	season: number,
	from: number,
	to: number,
	newRun: boolean
)
	local added = RewardRules.empty()
	for _, gain in forms do
		if gain.gained > 0 then
			added.forms[gain.form] = { xp = gain.xp, gained = gain.gained }
		end
	end
	if account then
		added.accountXp, added.accountGained, added.cogs = account.xp, account.gained, account.cogs
		added.levels = account.rewards
	end
	if season > 0 and to > from then
		added.season, added.seasonFrom, added.seasonXp = season, from, to
	end
	if RewardRules.isEmpty(added) then
		return
	end
	if newRun or inbox.runs == 0 then
		inbox.runs += 1
	end
	for form, gain in added.forms do
		local before = inbox.forms[form]
		inbox.forms[form] = { xp = gain.xp, gained = gain.gained + (if before then before.gained else 0) }
	end
	if account then
		inbox.accountXp = account.xp
		inbox.accountGained += account.gained
		inbox.cogs += account.cogs
		for _, reward in account.rewards do
			table.insert(inbox.levels, reward)
		end
	end
	if added.season > 0 then
		-- A new season starts the count over.
		if inbox.season ~= added.season then
			inbox.season, inbox.seasonFrom = added.season, added.seasonFrom
		end
		inbox.seasonXp = added.seasonXp
	end
end

-- The form gains, most gained first.
function RewardRules.formGains(inbox: Inbox): { LevelRules.Gain }
	local gains: { LevelRules.Gain } = {}
	for form, gain in inbox.forms do
		table.insert(gains, { form = form, xp = gain.xp, gained = gain.gained })
	end
	table.sort(gains, function(a, b)
		if a.gained ~= b.gained then
			return a.gained > b.gained
		end
		return a.form < b.form
	end)
	return gains
end

-- The account gain, or nil with no account XP, Cogs or levels.
function RewardRules.accountGain(inbox: Inbox): AccountRules.Gain?
	if inbox.accountGained <= 0 and inbox.cogs <= 0 and #inbox.levels == 0 then
		return nil
	end
	return { xp = inbox.accountXp, gained = inbox.accountGained, cogs = inbox.cogs, rewards = inbox.levels }
end

-- Merges inbox `other` into `inbox` in place (its runs not counted again).
function RewardRules.merge(inbox: Inbox, other: Inbox)
	RewardRules.add(
		inbox,
		RewardRules.formGains(other),
		RewardRules.accountGain(other),
		other.season,
		other.seasonFrom,
		other.seasonXp,
		false
	)
end

local function number(value: unknown): number
	return if type(value) == "number" and value == value and math.abs(value) < 1e12 then value else 0
end

-- `value` (a saved or mirrored inbox) checked field by field; anything malformed becomes empty.
function RewardRules.clean(value: unknown): Inbox
	local inbox = RewardRules.empty()
	if type(value) ~= "table" then
		return inbox
	end
	local raw = value :: { [string]: unknown }
	inbox.runs = number(raw.runs)
	if type(raw.forms) == "table" then
		for form, gain in raw.forms :: { [unknown]: unknown } do
			if type(form) == "string" and type(gain) == "table" then
				local g = gain :: { [string]: unknown }
				inbox.forms[form] = { xp = number(g.xp), gained = number(g.gained) }
			end
		end
	end
	inbox.accountXp, inbox.accountGained, inbox.cogs =
		number(raw.accountXp), number(raw.accountGained), number(raw.cogs)
	if type(raw.levels) == "table" then
		for _, reward in raw.levels :: { unknown } do
			if type(reward) == "table" then
				local r = reward :: { [string]: unknown }
				table.insert(inbox.levels, {
					level = number(r.level),
					cogs = number(r.cogs),
					title = if type(r.title) == "string" then r.title else nil,
					cosmetic = if type(r.cosmetic) == "string" then r.cosmetic else nil,
				})
			end
		end
	end
	inbox.season, inbox.seasonFrom, inbox.seasonXp = number(raw.season), number(raw.seasonFrom), number(raw.seasonXp)
	return inbox
end

-- For ATTR.Rewards: JSON, or nil when empty.
function RewardRules.encode(inbox: Inbox): string?
	return if RewardRules.isEmpty(inbox) then nil else HttpService:JSONEncode(inbox)
end

function RewardRules.decode(value: unknown): Inbox
	if type(value) ~= "string" then
		return RewardRules.empty()
	end
	local ok, decoded = pcall(HttpService.JSONDecode, HttpService, value)
	return RewardRules.clean(if ok then decoded else nil)
end

return RewardRules

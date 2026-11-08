--!strict
-- The rewards inbox: what runs banked (form XP, account XP and Cogs with the reward track levels reached, season XP)
-- that the player hasn't seen in the lobby yet (playtest 2026-11-05). The rewards are already saved; the inbox only
-- says what to show. Saved in the profile (`rewards`, Common.RewardInbox) and mirrored as the player attribute
-- ATTR.Rewards (JSON). The end screen shows it (RewardsView); the lobby's rewards panel shows it, and Close there
-- marks it seen (RequestAcceptRewards: `seen`). Several runs merge: gains add up, saved totals take the latest.
-- Claims (user chose 2026-11-07): the run Cogs and the reward track's payouts (Cogs, titles, cosmetics) are not paid
-- when banked but wait in `claims` until the player claims them in the lobby (RequestClaimRewards, AccountLevel);
-- XP still counts at once. Pure logic.
local HttpService = game:GetService("HttpService")

local AccountRules = require(script.Parent.AccountRules)
local Config = require(script.Parent.Config)
local LevelRules = require(script.Parent.LevelRules)

-- A payout waiting to be claimed: a run's Cogs (`level` nil) or a reward track level's.
export type Claim = { id: number, cogs: number, level: number?, title: string?, cosmetic: string? }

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
	-- Payouts waiting to be claimed, oldest first, and the id the next one gets.
	claims: { Claim },
	nextId: number,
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
		claims = {},
		nextId = 1,
	}
end

-- At most this many claims wait; past it the oldest run Cogs merge into the next ones (a save stays small).
RewardRules.MAX_CLAIMS = 40

-- Adds a payout to `inbox`'s claims (nothing when it pays nothing). Returns it.
function RewardRules.hold(inbox: Inbox, cogs: number, level: number?, title: string?, cosmetic: string?): Claim?
	cogs = math.max(0, math.floor(cogs))
	if cogs <= 0 and not title and not cosmetic then
		return nil
	end
	local claim: Claim = { id = inbox.nextId, cogs = cogs, level = level, title = title, cosmetic = cosmetic }
	inbox.nextId += 1
	table.insert(inbox.claims, claim)
	while #inbox.claims > RewardRules.MAX_CLAIMS do
		local merged = false
		for i = 1, #inbox.claims - 1 do
			local a = inbox.claims[i]
			if a.level == nil and not a.title and not a.cosmetic then
				local b = inbox.claims[i + 1]
				b.cogs += a.cogs
				table.remove(inbox.claims, i)
				merged = true
				break
			end
		end
		if not merged then
			break
		end
	end
	return claim
end

-- Takes claim `id` (every claim for nil) out of `inbox`. Returns what was taken.
function RewardRules.take(inbox: Inbox, id: number?): { Claim }
	if id == nil then
		local all = inbox.claims
		inbox.claims = {}
		return all
	end
	for i, claim in inbox.claims do
		if claim.id == id then
			table.remove(inbox.claims, i)
			return { claim }
		end
	end
	return {}
end

-- The inbox with what was shown cleared and the claims kept (seen).
function RewardRules.seen(inbox: Inbox): Inbox
	local fresh = RewardRules.empty()
	fresh.claims, fresh.nextId = inbox.claims, inbox.nextId
	return fresh
end

-- A claim's heading ("Run" or "Level 5") and what it pays ("120 Cogs · Title: Keep Defender").
function RewardRules.describe(claim: Claim): (string, string)
	local parts = {}
	if claim.cogs > 0 then
		table.insert(parts, `{claim.cogs} Cogs`)
	end
	if claim.title then
		table.insert(parts, `Title: {Config.TITLES[claim.title] or claim.title}`)
	end
	if claim.cosmetic then
		local cosmetic = Config.COSMETICS[claim.cosmetic]
		table.insert(
			parts,
			if cosmetic then `{Config.COSMETIC_KINDS[cosmetic.kind].name}: {cosmetic.name}` else claim.cosmetic
		)
	end
	return if claim.level then `Level {claim.level}` else "Run", table.concat(parts, " · ")
end

-- Nothing to show: no XP, Cogs, levels or season XP gained (claims aside).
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
	if type(raw.claims) == "table" then
		for _, claim in raw.claims :: { unknown } do
			if type(claim) == "table" then
				local c = claim :: { [string]: unknown }
				local id = number(c.id)
				local level = number(c.level)
				local held = RewardRules.hold(
					inbox,
					number(c.cogs),
					if level > 0 then level else nil,
					if type(c.title) == "string" then c.title else nil,
					if type(c.cosmetic) == "string" then c.cosmetic else nil
				)
				if held and id > 0 then
					held.id = id
				end
			end
		end
	end
	-- Ids stay unique: the next one past every kept one.
	local nextId = math.max(1, number(raw.nextId))
	for _, claim in inbox.claims do
		nextId = math.max(nextId, claim.id + 1)
	end
	inbox.nextId = nextId
	return inbox
end

-- For ATTR.Rewards: JSON, or nil when empty with nothing to claim.
function RewardRules.encode(inbox: Inbox): string?
	return if RewardRules.isEmpty(inbox) and #inbox.claims == 0 then nil else HttpService:JSONEncode(inbox)
end

function RewardRules.decode(value: unknown): Inbox
	if type(value) ~= "string" then
		return RewardRules.empty()
	end
	local ok, decoded = pcall(HttpService.JSONDecode, HttpService, value)
	return RewardRules.clean(if ok then decoded else nil)
end

return RewardRules

--!strict
-- Bug reports (Settings' Report a bug, BugReportView; Common.BugReports): the kinds, limits and how reports are kept.
-- Pure, so it can be tested through MCP. Reports are saved in DataStore STORE, one key per UTC day (dayKey) holding
-- that day's reports in order; Claude reads them through Open Cloud (scripts/bug-reports.ps1, docs/bug-reports.md).

local BugReportRules = {}

-- What a report is about, as the view's buttons show them; the first is the default.
BugReportRules.KINDS = table.freeze({ "Bug", "Idea", "Too hard" } :: { string })
-- The player's text, in characters.
BugReportRules.MIN_TEXT = 5
BugReportRules.MAX_TEXT = 500
-- How the player plays (the client's last input), as sent.
BugReportRules.INPUTS = table.freeze({ "Touch", "Keyboard", "Gamepad" } :: { string })
-- The last errors kept on each side (client and server), each cut to ERROR_LENGTH characters.
BugReportRules.MAX_ERRORS = 5
BugReportRules.ERROR_LENGTH = 200
-- The DataStore (Studio keeps reports only when Workspace StudioSaves is on, in STUDIO_STORE).
BugReportRules.STORE = "BugReports"
BugReportRules.STUDIO_STORE = "BugReportsStudio"
-- At most this many reports a day in all, and from one player.
BugReportRules.DAY_CAP = 300
BugReportRules.PLAYER_DAY_CAP = 5

-- Why a report wasn't kept, as the client's toast says it.
BugReportRules.REASONS = table.freeze({
	Full = "Thanks! We have enough reports for today, try tomorrow",
	Failed = "Couldn't send the report, try again later",
	Busy = "Sending your last report...",
	Short = "Write a little more first (letters, numbers and plain punctuation only)",
})

export type Report = {
	-- os.time() when it was sent.
	t: number,
	userId: number,
	kind: string,
	-- Filtered (TextService), as stored.
	text: string,
	version: string,
	place: string,
	-- In the match place: the map id, stage, wave and phase (nil in the lobby or when not set).
	map: string?,
	stage: number?,
	wave: number?,
	phase: string?,
	-- True when sent on a throwaway copy (cheat mode, or a match a tester cheated in: ProfileRules.ATTR.Unsaved).
	cheats: boolean?,
	players: number,
	input: string,
	-- The client's screen size in pixels, "1920x1080".
	screen: string,
	clientErrors: { string },
	serverErrors: { string },
}

-- The only characters a report keeps (players' text and both error lists): ASCII letters, digits, space, newline
-- and plain punctuation. Everything else (control and escape characters, other alphabets, emoji, symbols such as
-- < > ` \ $ { } | ~ ^ *) is dropped, so nothing in a report can act as markup, a script or a terminal code when read.
BugReportRules.ALLOWED = "[^%w \n%.,!%?'\"%-:;%(%)/%+%%#&@=_%[%]]"
-- Newlines in a row are cut to this many.
BugReportRules.MAX_NEWLINES = 2

-- `text` cut down to the ALLOWED characters (runs of spaces to one, of newlines to MAX_NEWLINES, no blanks at the
-- ends) and to `maxLength` characters.
function BugReportRules.clean(text: string, maxLength: number): string
	local out = string.gsub(text, "\r\n?", "\n")
	out = string.gsub(out, "\t", " ")
	out = string.gsub(out, BugReportRules.ALLOWED, "")
	out = string.gsub(out, " +", " ")
	out = string.gsub(out, " ?\n ?", "\n")
	out = string.gsub(out, `\n\n\n+`, string.rep("\n", BugReportRules.MAX_NEWLINES))
	out = string.match(out, "^%s*(.-)%s*$") or ""
	return string.sub(out, 1, maxLength)
end

-- The DataStore key for `time` (os.time): its UTC day, "2026-11-18".
function BugReportRules.dayKey(time: number): string
	return os.date("!%Y-%m-%d", time) :: string
end

-- Adds `message` to the end of `list` (newest last), cleaned (`clean`) to ERROR_LENGTH, keeping the last
-- MAX_ERRORS. Changes `list`.
function BugReportRules.pushError(list: { string }, message: string)
	local cut = BugReportRules.clean(message, BugReportRules.ERROR_LENGTH)
	if cut == "" then
		return
	end
	table.insert(list, cut)
	while #list > BugReportRules.MAX_ERRORS do
		table.remove(list, 1)
	end
end

-- The day's list with `report` added, or nil and "Full" when the day or the player has hit its cap. `old` is the
-- stored value (anything; not a list counts as empty). A new table: UpdateAsync's callback may run more than once.
function BugReportRules.append(old: unknown, report: Report): ({ Report }?, string?)
	local list: { Report } = {}
	if typeof(old) == "table" then
		for _, entry in old :: { any } do
			if typeof(entry) == "table" then
				table.insert(list, entry)
			end
		end
	end
	if #list >= BugReportRules.DAY_CAP then
		return nil, "Full"
	end
	local mine = 0
	for _, entry in list do
		if entry.userId == report.userId then
			mine += 1
		end
	end
	if mine >= BugReportRules.PLAYER_DAY_CAP then
		return nil, "Full"
	end
	table.insert(list, report)
	return list, nil
end

return BugReportRules

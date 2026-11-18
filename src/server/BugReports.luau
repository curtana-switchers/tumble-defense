--!strict
-- Settings' Report a bug (BugReportView), both places: RequestBugReport's text is cut to plain characters
-- (BugReportRules.clean; the client's errors too), filtered (TextService) and saved
-- with its context (version, place, map, stage, wave, players, device, the last client and server errors) in the
-- day's key of BugReportRules.STORE. The server answers on the same remote: (true) kept, or (false, reason) with a
-- BugReportRules.REASONS key. Studio prints the report instead, unless Workspace StudioSaves is on (then it saves
-- to STUDIO_STORE). Rate limited (Config.REMOTE_RATE_LIMITS) and capped a day (BugReportRules.append).
local DataStoreService = game:GetService("DataStoreService")
local LogService = game:GetService("LogService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")

local BugReportRules = require(ReplicatedStorage.Shared.BugReportRules)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local ProfileRules = require(ReplicatedStorage.Shared.ProfileRules)
local RemoteService = require(script.Parent.RemoteService)
local Validate = require(ReplicatedStorage.Shared.Validate)
local Version = require(ReplicatedStorage.Shared.Version)

local REMOTE = "RequestBugReport"

local BugReports = {}

local serverErrors: { string } = {}
-- Players with a report on its way (filter and save yield).
local busy: { [Player]: true } = {}

local function filtered(text: string, userId: number): string?
	local ok, result = pcall(function()
		local filter = TextService:FilterStringAsync(text, userId, Enum.TextFilterContext.PublicChat)
		return filter:GetNonChatStringForBroadcastAsync()
	end)
	return if ok then result else nil
end

local function numberAttr(state: Instance?, name: string): number?
	local value = state and state:GetAttribute(name)
	return if typeof(value) == "number" then value else nil
end

local function stringAttr(state: Instance?, name: string): string?
	local value = state and state:GetAttribute(name)
	return if typeof(value) == "string" then value else nil
end

-- Saves `report`. Returns nil when kept, else a REASONS key.
local function save(report: BugReportRules.Report): string?
	local studio = RunService:IsStudio()
	if studio and workspace:GetAttribute("StudioSaves") ~= true then
		print("[BugReports] (Studio, not saved)", report)
		return nil
	end
	local store = DataStoreService:GetDataStore(if studio then BugReportRules.STUDIO_STORE else BugReportRules.STORE)
	local refused: string? = nil
	local ok, err = pcall(function()
		store:UpdateAsync(BugReportRules.dayKey(report.t), function(old)
			local list, reason = BugReportRules.append(old, report)
			refused = reason
			return list
		end)
	end)
	if not ok then
		warn(`[BugReports] save failed: {err}`)
		return "Failed"
	end
	return refused
end

-- Call once per place, after RemoteService.start. `place`: "Lobby" or "Match".
function BugReports.start(place: string)
	LogService.MessageOut:Connect(function(message, kind)
		if kind == Enum.MessageType.MessageError then
			BugReportRules.pushError(serverErrors, message)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		busy[player] = nil
	end)
	local errorChecker = Validate.string(BugReportRules.ERROR_LENGTH)
	RemoteService.listen(REMOTE, {
		Validate.oneOf(BugReportRules.KINDS),
		Validate.string(BugReportRules.MAX_TEXT, BugReportRules.MIN_TEXT),
		Validate.oneOf(BugReportRules.INPUTS),
		Validate.integer(0, 10000),
		Validate.integer(0, 10000),
		Validate.array(errorChecker, BugReportRules.MAX_ERRORS),
	}, function(player, kind, text, input, width, height, clientErrors)
		if busy[player] then
			RemoteService.fireClient(REMOTE, player, false, "Busy")
			return
		end
		local plain = BugReportRules.clean(text :: string, BugReportRules.MAX_TEXT)
		if #plain < BugReportRules.MIN_TEXT then
			RemoteService.fireClient(REMOTE, player, false, "Short")
			return
		end
		local cleanErrors = {}
		for _, message in clientErrors :: { string } do
			BugReportRules.pushError(cleanErrors, message)
		end
		busy[player] = true
		local result = filtered(plain, player.UserId)
		local clean = result and BugReportRules.clean(result, BugReportRules.MAX_TEXT)
		local reason: string? = "Failed"
		if clean and clean ~= "" then
			local state = ReplicatedStorage:FindFirstChild(MatchRules.STATE_FOLDER)
			reason = save({
				t = os.time(),
				userId = player.UserId,
				kind = kind :: string,
				text = clean,
				version = Version,
				place = place,
				map = stringAttr(state, MatchRules.ATTR.Map),
				stage = numberAttr(state, MatchRules.ATTR.Stage),
				wave = numberAttr(state, MatchRules.ATTR.Wave),
				phase = stringAttr(state, MatchRules.ATTR.Phase),
				cheats = if player:GetAttribute(ProfileRules.ATTR.Unsaved) == true then true else nil,
				players = #Players:GetPlayers(),
				input = input :: string,
				screen = `{width}x{height}`,
				clientErrors = cleanErrors,
				serverErrors = table.clone(serverErrors),
			})
		end
		busy[player] = nil
		if player.Parent == Players then
			if reason then
				RemoteService.fireClient(REMOTE, player, false, reason)
			else
				RemoteService.fireClient(REMOTE, player, true)
			end
		end
	end)
end

return BugReports

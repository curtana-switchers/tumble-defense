--!strict
-- Game tips (DESIGN: Game tips; TipRules, Config.GAME_TIPS). At each build phase's start (`onBuild`) every player
-- gets at most one tip card (GameTip) for what the last wave showed, the first that applies in TipRules.IDS order:
-- Leak (enemies reached the Core: the kind that did the most Core damage, with its counter), Broken (defenses of theirs
-- are broken), Boss (a boss or Mini leads the coming wave), Idle (a trap or tower of theirs hit nothing
-- GAME_TIPS.idleWaves waves in a row), Coins (they started the last wave with GAME_TIPS.coins unspent), Tray (their
-- satchel held the same goods GAME_TIPS.trayWaves build phases in a row). A lost run (`onLost`) sends Loss, the kind
-- that did the most Core damage in the last wave, for the end screen. Each tip goes at most once a run and
-- TipRules.LIMIT times per player in all, never with the Tips setting off; it counts in the profile's `tips` when the
-- client says it showed (RequestTipSeen). None in the test range, Practice Yard or tutorial (`start`'s `off`).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local CodexRules = require(ReplicatedStorage.Shared.CodexRules)
local Config = require(ReplicatedStorage.Shared.Config)
local DefenseService = require(script.Parent.DefenseService)
local EconomyService = require(script.Parent.EconomyService)
local Profiles = require(ServerScriptService.Common.Profiles)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local SettingsRules = require(ReplicatedStorage.Shared.SettingsRules)
local ShopRules = require(ReplicatedStorage.Shared.ShopRules)
local TipRules = require(ReplicatedStorage.Shared.TipRules)
local Validate = require(ReplicatedStorage.Shared.Validate)

local TIPS = Config.GAME_TIPS

-- A player's tips this run (kept by UserId, so a rejoin keeps it): the ones sent, the ones sent and not yet shown,
-- each fighting defense's waves in a row without a hit, whether they started the last wave with coins piled up, and
-- their satchel's goods at the last build phase with how many build phases in a row it held them.
type Own = {
	sent: { [string]: true },
	pending: { [string]: true },
	idle: { [Model]: number },
	coins: boolean,
	tray: string,
	traySame: number,
}

local TipService = {}

local off = true
local players: { [number]: Own } = {}
-- Core damage in the current (or last) wave by Codex enemy id.
local coreByKind: { [string]: number } = {}

local function playerOf(player: Player): Own
	local own = players[player.UserId]
	if not own then
		own = {
			sent = {},
			pending = {},
			idle = setmetatable({}, { __mode = "k" }) :: any,
			coins = false,
			tray = "",
			traySame = 0,
		}
		players[player.UserId] = own
	end
	return own
end

-- Sends tip `id` to `player` when it may go (TipRules.allowed, the Tips setting on). Returns true when it went.
local function send(player: Player, id: TipRules.TipId, subject: string?): boolean
	local data = Profiles.get(player)
	local own = playerOf(player)
	if not data or SettingsRules.resolve(data.settings)[TipRules.SETTING] == "Off" then
		return false
	end
	if not TipRules.allowed(id, data.tips, own.sent) then
		return false
	end
	own.sent[id] = true
	own.pending[id] = true
	local card = TipRules.card(id, subject)
	RemoteService.fireClient("GameTip", player, card.id, card.icon, card.text)
	return true
end

-- `player`'s satchel goods as one string ("" when empty).
local function trayOf(player: Player): string
	local goods = {}
	for slot = 1, Config.TRAY_SLOTS do
		local good = player:GetAttribute(ShopRules.trayAttr(slot))
		table.insert(goods, if typeof(good) == "string" then good else "")
	end
	local joined = table.concat(goods, ",")
	return if string.gsub(joined, ",", "") == "" then "" else joined
end

-- The display name of `player`'s first fighting defense that hit nothing TIPS.idleWaves waves in a row, after
-- counting the wave just over; nil when none.
local function idleTrap(player: Player, own: Own): string?
	local found: string? = nil
	for defense, struck in DefenseService.fightersOf(player) do
		local waves = if struck then 0 else (own.idle[defense] or 0) + 1
		own.idle[defense] = waves
		if waves >= TIPS.idleWaves and not found then
			local stats = (Config.DEFENSES :: any)[defense:GetAttribute(BuildRules.ATTR.Defense)]
			found = if stats then stats.displayName else nil
		end
	end
	return found
end

-- A wave's combat starts: its Core damage counts afresh, and each player's unspent coins are noted.
function TipService.onCombat(list: { Player })
	table.clear(coreByKind)
	if off then
		return
	end
	for _, player in list do
		playerOf(player).coins = EconomyService.get(player) >= TIPS.coins
	end
end

-- An enemy of `kind` brought `damage` to the Core.
function TipService.onCoreHit(damage: number, kind: string)
	local key = CodexRules.enemyKey(kind)
	if key then
		local id = CodexRules.idOf(key)
		coreByKind[id] = (coreByKind[id] or 0) + damage
	end
end

-- A build phase starts for wave `wave` (`boss`: a boss or Mini leads it): each player's tip, if one applies.
function TipService.onBuild(list: { Player }, wave: number, boss: boolean)
	if off then
		return
	end
	local leak = if wave > 1 then TipRules.top(coreByKind) else nil
	for _, player in list do
		local own = playerOf(player)
		local tray = trayOf(player)
		own.traySame = if tray == own.tray then own.traySame + 1 else 1
		own.tray = tray
		local idle = if wave > 1 then idleTrap(player, own) else nil
		local applies: { [string]: true } = {}
		for id, on in
			{
				Leak = leak ~= nil,
				Broken = DefenseService.brokenOf(player) > 0,
				Boss = boss,
				Idle = idle ~= nil,
				Coins = own.coins and wave > 1,
				Tray = TipRules.trayIdle(tray, own.traySame),
			} :: { [string]: boolean }
		do
			if on then
				applies[id] = true
			end
		end
		own.coins = false
		local data = Profiles.get(player)
		local id: TipRules.TipId? = if data then TipRules.pick(applies, data.tips, own.sent) else nil
		if id then
			send(player, id, if id == "Leak" then leak elseif id == "Idle" then idle else nil)
		end
	end
end

-- The run is lost: the end screen's tip names what did the most Core damage in the last wave.
function TipService.onLost(list: { Player })
	local top = TipRules.top(coreByKind)
	if off or not top then
		return
	end
	for _, player in list do
		send(player, "Loss", top)
	end
end

-- Call once. `isOff`: the test range, Practice Yard and tutorial have no tips.
function TipService.start(isOff: boolean)
	off = isOff
	RemoteService.listen("RequestTipSeen", { Validate.oneOf(TipRules.IDS) }, function(player, id)
		local own = players[player.UserId]
		local data = Profiles.get(player)
		if not own or not own.pending[id :: string] or not data then
			return
		end
		own.pending[id :: string] = nil
		data.tips[id :: string] = math.min(TipRules.LIMIT, (data.tips[id :: string] or 0) + 1)
	end)
end

return TipService

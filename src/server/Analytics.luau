--!strict
-- Every AnalyticsService event goes through here: economy events (coins, Cogs), funnel steps (a run's waves, the
-- tutorial's beats, a shop visit: ShopFunnel), the first-session onboarding funnel (Onboarding) and custom events (offers, purchases, quits). Calls never yield or throw, and skip players who left or play on a
-- throwaway copy (Profiles). Studio
-- sends nothing; with Config.ANALYTICS_STUDIO_LOG it prints each event instead.
local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local ProfileRules = require(ReplicatedStorage.Shared.ProfileRules)

-- Up to 3 custom field values, sent as CustomField01-03 (each a short label, e.g. a product key).
export type Fields = { string }

local FIELD_KEYS = {
	Enum.AnalyticsCustomFieldKeys.CustomField01.Name,
	Enum.AnalyticsCustomFieldKeys.CustomField02.Name,
	Enum.AnalyticsCustomFieldKeys.CustomField03.Name,
}
local STUDIO = RunService:IsStudio()

local Analytics = {}

local function customFields(fields: Fields?): { [string]: string }?
	if not fields then
		return nil
	end
	local out = {}
	for index, value in fields do
		local key = FIELD_KEYS[index]
		if key then
			out[key] = value
		end
	end
	return out
end

local function send(player: Player, label: string, method: (...any) -> ...any, ...: any)
	-- Nor players on a throwaway copy (cheat mode, or a match a tester cheated in): the dashboards count real play.
	if player.Parent ~= Players or player:GetAttribute(ProfileRules.ATTR.Unsaved) == true then
		return
	end
	if STUDIO then
		if Config.ANALYTICS_STUDIO_LOG then
			print(`[Analytics] {player.Name} {label}`)
		end
		return
	end
	local ok, problem = pcall(method, AnalyticsService, player, ...)
	if not ok then
		warn(`[Analytics] {label} failed: {problem}`)
	end
end

local function economy(
	currency: string,
	player: Player,
	flow: Enum.AnalyticsEconomyFlowType,
	amount: number,
	balance: number,
	transaction: Enum.AnalyticsEconomyTransactionType,
	sku: string
)
	if amount <= 0 then
		return
	end
	send(
		player,
		`{string.lower(currency)} {flow.Name} {amount} ({transaction.Name} {sku}) -> {balance}`,
		AnalyticsService.LogEconomyEvent,
		flow,
		currency,
		amount,
		balance,
		transaction.Name,
		sku
	)
end

-- Coins in (Source) or out (Sink): `amount` of them, the wallet after, the kind of transaction and what
-- they were for (`sku`, e.g. "Place:SpringPad").
function Analytics.coins(
	player: Player,
	flow: Enum.AnalyticsEconomyFlowType,
	amount: number,
	balance: number,
	transaction: Enum.AnalyticsEconomyTransactionType,
	sku: string
)
	economy("Coins", player, flow, amount, balance, transaction, sku)
end

-- Saved Cogs in or out, as `coins` (e.g. sku "Level:5" for a reward track payout).
function Analytics.cogs(
	player: Player,
	flow: Enum.AnalyticsEconomyFlowType,
	amount: number,
	balance: number,
	transaction: Enum.AnalyticsEconomyTransactionType,
	sku: string
)
	economy("Cogs", player, flow, amount, balance, transaction, sku)
end

-- Step `step` (1 = the first) of funnel `funnel`; `session` groups one go through it (e.g. one run). Roblox keeps
-- 10 funnel names at most: split one by `fields` (e.g. the shop) rather than adding names.
function Analytics.funnel(
	player: Player,
	funnel: string,
	session: string,
	step: number,
	stepName: string,
	fields: Fields?
)
	local shown = if fields then ` [{table.concat(fields, ", ")}]` else ""
	send(
		player,
		`funnel {funnel} {step} {stepName}{shown}`,
		AnalyticsService.LogFunnelStepEvent,
		funnel,
		session,
		step,
		stepName,
		customFields(fields)
	)
end

-- Step `step` of the onboarding funnel (one per player, ever: Onboarding keeps the order).
function Analytics.onboarding(player: Player, step: number, stepName: string)
	send(player, `onboarding {step} {stepName}`, AnalyticsService.LogOnboardingFunnelStepEvent, step, stepName)
end

-- Custom event `name` with a value (default 1) and up to 3 labels.
function Analytics.event(player: Player, name: string, value: number?, fields: Fields?)
	local shown = if fields then ` [{table.concat(fields, ", ")}]` else ""
	send(
		player,
		`event {name} {value or 1}{shown}`,
		AnalyticsService.LogCustomEvent,
		name,
		value or 1,
		customFields(fields)
	)
end

return Analytics

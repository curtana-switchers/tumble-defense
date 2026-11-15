--!strict
-- Contextual offers as pure rules (Offers runs them per player): one offer shows at a time, for its
-- Config.OFFERS duration, and the same offer waits out its cooldown before showing again. Times are seconds.
-- An offer shows as a badge (a glowing dot on the shop preview and the shop's Robux tab, the matching product
-- glowing, user 2026-11-14); the helpers themselves are sold any time in that tab (HELPERS).
local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

local OfferRules = {}

-- Player attributes: the offer key showing and the server time it hides (Offers), SpeedBoots and RegenTonic (true
-- once bought this run, OfferService). On the match state folder (OfferService): Helpers (true where the match sells
-- them: not the tutorial, the Testing Range or a Competitive run), the Overclock timer's seconds left while paused or
-- the server time it ends while running (nil = off), and the last buyer's display name.
OfferRules.ATTR = table.freeze({
	Offer = "Offer",
	OfferEndsAt = "OfferEndsAt",
	SpeedBoots = "SpeedBoots",
	RegenTonic = "RegenTonic",
	Helpers = "Helpers",
	OverclockLeft = "OverclockLeft",
	OverclockEndsAt = "OverclockEndsAt",
	OverclockBy = "OverclockBy",
})

-- Moments a match client reports (RequestOfferMoment) -> the offer they may show: an action refused for coins
-- in the build phase, and opening the shop.
OfferRules.MOMENTS = table.freeze({ ShortCoins = "CoinPouch", ShopOpened = "SpeedBoots" })

-- The in-run Robux helpers, in the shop's Robux tab order (RequestBuyHelper), each with its icon.
OfferRules.HELPERS = table.freeze({ "CoinPouch", "TeamPouch", "SpeedBoots", "Overclock", "RegenTonic", "AutoRepair" })
OfferRules.HELPER_ICONS = table.freeze({
	CoinPouch = "Coin",
	TeamPouch = "Player",
	SpeedBoots = "Speed",
	Overclock = "Clock",
	RegenTonic = "Heart",
	AutoRepair = "AutoRepair",
})

-- Why helper `product` can't be bought by a player with `attributes` (their own; `autoRepair` is ShopRules'
-- AutoRepair attribute name): "On" when the run already has it for them (Speed Boots, Regen Tonic, Auto Repair;
-- the Overclock and pouches can be bought again). Pure.
function OfferRules.helperProblem(product: string, attributes: { [string]: any }, autoRepair: string): "On"?
	if
		(product == "SpeedBoots" and attributes[OfferRules.ATTR.SpeedBoots] == true)
		or (product == "RegenTonic" and attributes[OfferRules.ATTR.RegenTonic] == true)
		or (product == "AutoRepair" and attributes[autoRepair] == true)
	then
		return "On"
	end
	return nil
end

function OfferRules.new(): Types.OfferState
	return { current = nil, endsAt = 0, shownAt = {} }
end

function OfferRules.timing(key: string): Types.OfferTiming
	return Config.OFFERS[key] or Config.OFFER_DEFAULT
end

-- The products taking offer `key` may prompt.
function OfferRules.products(key: string): { string }
	local timing = Config.OFFERS[key]
	return if timing and timing.products then timing.products else { key }
end

-- Coins a Coin Pouch pays (each player, for a Team Pouch) in wave `wave`.
function OfferRules.pouchCoins(wave: number): number
	return Config.COIN_POUCH.base + Config.COIN_POUCH.perWave * math.max(wave, 1)
end

-- The offer showing at `now`, if any.
function OfferRules.showing(state: Types.OfferState, now: number): string?
	return if state.current and now < state.endsAt then state.current else nil
end

-- Whether `key` may show at `now`: nothing else showing and its cooldown over.
function OfferRules.canShow(state: Types.OfferState, key: string, now: number): boolean
	if OfferRules.showing(state, now) then
		return false
	end
	local last = state.shownAt[key]
	return last == nil or now >= last + OfferRules.timing(key).cooldown
end

-- Shows `key` from `now`; false (nothing changed) when it can't show.
function OfferRules.show(state: Types.OfferState, key: string, now: number): boolean
	if not OfferRules.canShow(state, key, now) then
		return false
	end
	state.current = key
	state.endsAt = now + OfferRules.timing(key).duration
	state.shownAt[key] = now
	return true
end

-- Ends offer `key` if it is the one showing (taken or dismissed). True when it was showing.
function OfferRules.close(state: Types.OfferState, key: string, now: number): boolean
	if OfferRules.showing(state, now) ~= key then
		return false
	end
	state.current = nil
	state.endsAt = 0
	return true
end

function OfferRules.overclock(): Types.OverclockTimer
	return { left = 0, endsAt = nil }
end

-- Seconds of Overclock left at `now` (0 = off).
function OfferRules.overclockLeft(timer: Types.OverclockTimer, now: number): number
	return if timer.endsAt then math.max(timer.endsAt - now, 0) else timer.left
end

-- Starts the timer ticking at `now` (combat began). Nothing changes when it is off or already running.
function OfferRules.resumeOverclock(timer: Types.OverclockTimer, now: number)
	if not timer.endsAt and timer.left > 0 then
		timer.endsAt = now + timer.left
	end
end

-- Stops the timer at `now`, keeping what is left (combat ended).
function OfferRules.pauseOverclock(timer: Types.OverclockTimer, now: number)
	timer.left = OfferRules.overclockLeft(timer, now)
	timer.endsAt = nil
end

-- Adds `seconds` at `now` (a purchase), running or paused.
function OfferRules.extendOverclock(timer: Types.OverclockTimer, seconds: number, now: number)
	if timer.endsAt then
		timer.endsAt = math.max(timer.endsAt, now) + seconds
	else
		timer.left += seconds
	end
end

-- Seconds of Overclock left at `now` as the match state folder `state` shows it (clients), and whether it runs.
function OfferRules.shownOverclock(state: Instance, now: number): (number, boolean)
	local endsAt = state:GetAttribute(OfferRules.ATTR.OverclockEndsAt)
	if typeof(endsAt) == "number" then
		return math.max(endsAt - now, 0), true
	end
	local left = state:GetAttribute(OfferRules.ATTR.OverclockLeft)
	return if typeof(left) == "number" then left else 0, false
end

-- Whether a Core at `hp` of `maxHp` is low enough for the Overclock offer.
function OfferRules.coreLow(hp: number, maxHp: number): boolean
	return hp > 0 and hp <= maxHp * Config.OVERCLOCK.coreLow
end

return OfferRules

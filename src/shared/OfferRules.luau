--!strict
-- Contextual offers as pure rules (Offers runs them per player): one offer shows at a time, for its
-- Config.OFFERS duration, and the same offer waits out its cooldown before showing again. Times are seconds.
local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

local OfferRules = {}

-- Player attributes (set by Offers): the product key showing, and the server time it hides.
OfferRules.ATTR = table.freeze({ Offer = "Offer", OfferEndsAt = "OfferEndsAt" })

function OfferRules.new(): Types.OfferState
	return { current = nil, endsAt = 0, shownAt = {} }
end

function OfferRules.timing(key: string): Types.OfferTiming
	return Config.OFFERS[key] or Config.OFFER_DEFAULT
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

return OfferRules

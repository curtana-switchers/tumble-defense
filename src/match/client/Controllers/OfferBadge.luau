--!strict
-- The contextual offers' badge (Offers; user 2026-11-14: the old offer cards felt intrusive). Other controllers
-- report the moments an offer may come up (`report`, RequestOfferMoment) and the server decides, setting the player's
-- Offer attribute. While one shows in the build phase (never in combat, user 2026-11-07), `showing` names it: a
-- glowing dot (Ui.dot) sits on the shop preview (ShopPreview) and the shop's Robux tab, where its products glow
-- (ShopMenu). Nothing pops up. Every Robux purchase (helpers, buy-in, unlocks) chimes when it is granted.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local OfferRules = require(ReplicatedStorage.Shared.OfferRules)
local Products = require(ReplicatedStorage.Shared.Products)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Sounds = require(ReplicatedStorage.Shared.Sounds)

local ATTR = OfferRules.ATTR
-- Seconds between two reports of the same moment.
local REPORT_GAP = 1

local OfferBadge = {}

local reportMoment: RemoteEvent? = nil
local reportedAt: { [string]: number } = {}
-- Tells the server moment `moment` (an OfferRules.MOMENTS key) just happened.
function OfferBadge.report(moment: string)
	assert(OfferRules.MOMENTS[moment], `Unknown offer moment {moment}`)
	local at = os.clock()
	if reportMoment and at >= (reportedAt[moment] or -math.huge) + REPORT_GAP then
		reportedAt[moment] = at
		reportMoment:FireServer(moment)
	end
end

-- The offer badged right now (its products: OfferRules.products), or nil.
function OfferBadge.showing(): string?
	local player = Players.LocalPlayer
	local key = player:GetAttribute(ATTR.Offer)
	local endsAt = player:GetAttribute(ATTR.OfferEndsAt)
	local state = ReplicatedStorage:FindFirstChild(MatchRules.STATE_FOLDER)
	if
		typeof(key) ~= "string"
		or typeof(endsAt) ~= "number"
		or endsAt <= workspace:GetServerTimeNow()
		or not state
		or state:GetAttribute(MatchRules.ATTR.Phase) ~= "Build"
		or player:GetAttribute(MatchRules.ATTR.InMatch) ~= true
	then
		return nil
	end
	return key
end

-- Whether helper product `product` belongs to the badged offer.
function OfferBadge.highlights(product: string): boolean
	local key = OfferBadge.showing()
	return key ~= nil and table.find(OfferRules.products(key), product) ~= nil
end

function OfferBadge.start()
	local player = Players.LocalPlayer
	reportMoment = Remotes.get("RequestOfferMoment")
	player:GetAttributeChangedSignal(Products.GRANTED_AT):Connect(function()
		Sounds.play("PurchaseGranted")
	end)
end

return OfferBadge

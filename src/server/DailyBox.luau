--!strict
-- The daily box (user 2026-11-15; DailyBoxRules, Config.DAILY_BOX): RequestOpenBox("Free") opens today's free box
-- (the hub's chest), ("Vip") a VIP pass owner's VIP chest, ("Ad") shows a rewarded ad (AdService) to a player
-- without VIP, whose reward (product AdDailyBox, Marketplace) opens their ad roll. Each once a UTC day, saved in the
-- profile (`dailyBox`). A roll's goods go into the stock (Common.Stock), its XP Boost time onto the XP Boost
-- (Common.XpBoosts), its Cogs through AccountLevel, its piece into `boxPieces`, the cosmetic saved as owned once
-- its pieces are all in (Common.Cosmetics). Mirrored as the player attributes DailyBoxRules.ATTR. The lobby only,
-- after Profiles, Cosmetics, Marketplace, XpBoosts and Stock.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AccountLevel = require(script.Parent.AccountLevel)
local AdService = require(script.Parent.AdService)
local Analytics = require(script.Parent.Analytics)
local Cosmetics = require(script.Parent.Cosmetics)
local DailyBoxRules = require(ReplicatedStorage.Shared.DailyBoxRules)
local Marketplace = require(script.Parent.Marketplace)
local ProfileSchema = require(script.Parent.ProfileSchema)
local Profiles = require(script.Parent.Profiles)
local RemoteService = require(script.Parent.RemoteService)
local Stock = require(script.Parent.Stock)
local Validate = require(ReplicatedStorage.Shared.Validate)
local XpBoosts = require(script.Parent.XpBoosts)

local ATTR = DailyBoxRules.ATTR

local DailyBox = {}

local random = Random.new()
-- Rolls opened this server (each reveal's serial).
local opened = 0

local function today(): number
	return DailyBoxRules.today(os.time())
end

local function mirror(player: Player, data: ProfileSchema.Data)
	player:SetAttribute(ATTR.State, DailyBoxRules.encodeState(data.dailyBox))
	player:SetAttribute(ATTR.Pieces, DailyBoxRules.encodePieces(data.boxPieces))
end

local function isVip(player: Player): boolean
	return Marketplace.ownsPass(player, "Vip")
end

-- Opens box `box` for `player` if it's ready today: rolls, pays, saves and reveals. True when it did.
local function open(player: Player, box: DailyBoxRules.Box): boolean
	local data = Profiles.get(player)
	local day = today()
	if not data or not DailyBoxRules.ready(data.dailyBox, box, day) then
		return false
	end
	local reward = DailyBoxRules.roll(data.boxPieces, random)
	DailyBoxRules.mark(data.dailyBox, box, day)
	if reward.good then
		Stock.add(player, reward.good, 1)
	elseif reward.seconds then
		XpBoosts.add(player, reward.seconds)
	elseif reward.cogs then
		AccountLevel.grantCogs(player, reward.cogs, `DailyBox:{box}`)
	elseif reward.piece then
		local id = reward.piece
		data.boxPieces[id] = (data.boxPieces[id] or 0) + 1
		if data.boxPieces[id] >= DailyBoxRules.need(id) and not table.find(data.cosmetics, id) then
			table.insert(data.cosmetics, id)
			Cosmetics.mirror(player, data)
		end
	end
	mirror(player, data)
	opened += 1
	player:SetAttribute(ATTR.Opened, DailyBoxRules.encodeOpened(opened, box, reward))
	Analytics.event(player, "DailyBoxOpened", 1, { box :: string, reward.kind :: string })
	return true
end

-- Call once in the lobby, after Profiles, Cosmetics, Marketplace, XpBoosts and Stock start.
function DailyBox.start()
	Profiles.onLoaded(function(player, data)
		data.dailyBox = DailyBoxRules.clean(data.dailyBox)
		data.boxPieces = DailyBoxRules.cleanPieces(data.boxPieces)
		mirror(player, data)
	end)
	RemoteService.listen("RequestOpenBox", { Validate.oneOf(DailyBoxRules.BOXES) }, function(player, box)
		local data = Profiles.get(player)
		if not data then
			return
		elseif box == "Free" then
			open(player, "Free")
		elseif box == "Vip" then
			if isVip(player) then
				open(player, "Vip")
			end
		elseif not isVip(player) and DailyBoxRules.ready(data.dailyBox, "Ad", today()) then
			-- The ad's roll is for players without VIP (theirs is the VIP chest); the grant comes as AdDailyBox.
			AdService.show(player, "AdDailyBox")
		end
	end)
	Marketplace.onPurchase("AdDailyBox", function(player, source)
		local data = Profiles.get(player)
		if not data then
			return false
		end
		-- Only an ad opens it: nothing random is sold for Robux (a client can prompt any product), and a VIP's
		-- second roll is the VIP chest. Already opened today (a retried grant): nothing more. Either way the receipt
		-- is settled.
		if source ~= "Ad" or isVip(player) then
			warn(`[DailyBox] {player.Name}'s AdDailyBox from {source} opens nothing`)
		else
			open(player, "Ad")
		end
		return true
	end)
end

return DailyBox

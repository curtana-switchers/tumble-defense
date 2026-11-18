--!strict
-- The Shop funnel (Analytics.funnel, one name for every shop, split by its field: the place and the shop): a visit
-- is a session from the menu opening (RequestShopView, ShopReport on the client) to the next opening. Steps:
-- 1 Opened, 2 Prompted (a Robux prompt came up, Marketplace; or a buy, which implies it), 3 Bought (Cogs:
-- AccountLevel.spendCogs, Robux: Marketplace, coins: the match shop). A buy or prompt counts toward the visit while
-- the menu is open or up to Config.SHOP_FUNNEL_AFTER seconds after it closed (a Robux receipt lands late); each buy
-- also logs a ShopBuy event (shop, currency). Every step logs once a visit.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Analytics = require(script.Parent.Analytics)
local Config = require(ReplicatedStorage.Shared.Config)
local RemoteService = require(script.Parent.RemoteService)
local ShopReport = require(ReplicatedStorage.Shared.ShopReport)
local Validate = require(ReplicatedStorage.Shared.Validate)

export type Currency = "Cogs" | "Robux" | "Coins"

type Visit = { id: string, shop: string, step: number, closedAt: number? }

local FUNNEL = "Shop"
local STEP_NAMES = { "Opened", "Prompted", "Bought" }

local ShopFunnel = {}

local place = "Lobby"
local visits: { [Player]: Visit } = {}

local function live(player: Player): Visit?
	local visit = visits[player]
	if visit and visit.closedAt and os.clock() - visit.closedAt > Config.SHOP_FUNNEL_AFTER then
		visits[player] = nil
		return nil
	end
	return visit
end

local function reach(player: Player, visit: Visit, step: number)
	while visit.step < step do
		visit.step += 1
		Analytics.funnel(player, FUNNEL, visit.id, visit.step, STEP_NAMES[visit.step], { visit.shop })
	end
end

-- A Robux prompt came up for `player`.
function ShopFunnel.prompted(player: Player)
	local visit = live(player)
	if visit then
		reach(player, visit, 2)
	end
end

-- `player` bought something with `currency`.
function ShopFunnel.bought(player: Player, currency: Currency)
	local visit = live(player)
	if visit then
		reach(player, visit, 3)
		Analytics.event(player, "ShopBuy", 1, { visit.shop, currency })
	end
end

-- Call once per place, after RemoteService.start; `lobby` true in the lobby.
function ShopFunnel.start(lobby: boolean)
	place = if lobby then "Lobby" else "Match"
	RemoteService.listen(
		"RequestShopView",
		{ Validate.oneOf(ShopReport.SHOPS), Validate.boolean() },
		function(player, shop, open)
			local visit = visits[player]
			if open then
				if visit and not visit.closedAt and visit.shop == `{place}{shop}` then
					return
				end
				local fresh: Visit = { id = HttpService:GenerateGUID(false), shop = `{place}{shop}`, step = 0 }
				visits[player] = fresh
				reach(player, fresh, 1)
			elseif visit and visit.shop == `{place}{shop}` and not visit.closedAt then
				visit.closedAt = os.clock()
			end
		end
	)
	Players.PlayerRemoving:Connect(function(player)
		visits[player] = nil
	end)
end

return ShopFunnel

--!strict
-- Client: tells the server when a shop menu opens or closes (RequestShopView), for the Shop funnel (Common.ShopFunnel).
-- Only changes are sent. SHOPS: the lobby's Shop and Tumble Pass menus, the loadout menu (both places: its unlocks)
-- and the match's shop.
local Remotes = require(script.Parent.Remotes)

local ShopReport = {}

ShopReport.SHOPS = table.freeze({ "Shop", "Pass", "Loadout" } :: { string })

local shown: { [string]: boolean } = {}

-- Shop `shop` (one of SHOPS) is now open or not.
function ShopReport.set(shop: string, open: boolean)
	if (shown[shop] or false) == open then
		return
	end
	shown[shop] = open
	Remotes.get("RequestShopView"):FireServer(shop, open)
end

return ShopReport

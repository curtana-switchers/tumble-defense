--!strict
-- Client only, used by both places: buying a locked form for good with Robux (Common.RobuxUnlocks): its product's
-- price for a button (UnlockRules.robuxProduct, Products.priceText), and the request that prompts it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Products = require(ReplicatedStorage.Shared.Products)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Ui = require(ReplicatedStorage.Shared.Ui)
local UnlockRules = require(ReplicatedStorage.Shared.UnlockRules)

local RobuxUnlock = {}

-- The Robux price text of locked form `id`'s unlock ("" when it isn't locked).
function RobuxUnlock.priceText(id: string): string
	local key = UnlockRules.robuxProduct(id)
	return if key then Products.priceText("Product", key) else ""
end

-- Asks the server to prompt locked form `id`'s Robux unlock; a toast when it isn't for sale.
function RobuxUnlock.buy(id: string)
	local key = UnlockRules.robuxProduct(id)
	if not key then
		return
	end
	local problem = Products.unavailable("Product", key)
	if problem then
		Ui.toast(problem)
		return
	end
	Remotes.get("RequestRobuxUnlock"):FireServer(id)
end

return RobuxUnlock

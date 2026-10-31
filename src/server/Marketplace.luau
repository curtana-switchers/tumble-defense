--!strict
-- Every Robux purchase goes through here, like teleports through Teleport. Products are Config.PRODUCTS; the
-- server prompts them (`prompt`) after checking the player may buy, and the one ProcessReceipt callback hands
-- each receipt to the product's `onPurchase` handler, which grants it in this match. A product whose id is
-- still a placeholder (0) is faked as bought in Studio and refused live. Receipts this server granted are
-- remembered so a repeated one isn't granted twice; anything not granted (player gone, no handler) is left
-- for Roblox to retry. Saving receipts comes with persistence (M3).
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

-- Grants one purchase of a product to `player`. Returns false when it can't be granted right now.
export type Handler = (player: Player) -> boolean

-- Seconds a faked Studio purchase takes, standing in for the purchase prompt.
local FAKE_PROMPT_TIME = 0.5

local Marketplace = {}

local handlers: { [string]: Handler } = {}
local granted: { [string]: true } = {}
-- Player -> whether paid random items are allowed for them (PolicyService), once looked up.
local paidRandom: { [Player]: boolean } = {}
local listening = false

local function keyOf(productId: number): string?
	for key, product in Config.PRODUCTS do
		if product.id == productId and product.id ~= 0 then
			return key
		end
	end
	return nil
end

local function grant(player: Player, key: string): boolean
	local handler = handlers[key]
	if not handler then
		return false
	end
	local ok, result = pcall(handler, player)
	if not ok then
		warn(`[Marketplace] granting {key} to {player.Name} failed: {result}`)
		return false
	end
	return result == true
end

local function processReceipt(receipt: { [string]: any }): Enum.ProductPurchaseDecision
	local purchaseId = tostring(receipt.PurchaseId)
	if granted[purchaseId] then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local key = keyOf(receipt.ProductId)
	if not player or not key or not grant(player, key) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	granted[purchaseId] = true
	print(`[Marketplace] granted {key} to {player.Name}`)
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

-- Sets what buying product `key` grants. One handler per product.
function Marketplace.onPurchase(key: string, handler: Handler)
	assert(Config.PRODUCTS[key], `Unknown product {key}`)
	handlers[key] = handler
	if not listening then
		listening = true
		MarketplaceService.ProcessReceipt = processReceipt
	end
end

Players.PlayerRemoving:Connect(function(player)
	paidRandom[player] = nil
end)

-- Shows `player` the purchase prompt for product `key`; the grant comes later through its handler. Returns
-- false when it can't be shown (placeholder id on a live server, or the prompt failed).
function Marketplace.prompt(player: Player, key: string): boolean
	local product = Config.PRODUCTS[key]
	assert(product, `Unknown product {key}`)
	if product.id == 0 then
		if not RunService:IsStudio() then
			warn(`[Marketplace] product {key} has no id yet (Config.PRODUCTS)`)
			return false
		end
		print(`[Marketplace] Studio: faking a purchase of {key} ({product.robux} Robux) by {player.Name}`)
		task.delay(FAKE_PROMPT_TIME, function()
			if player.Parent == Players and grant(player, key) then
				print(`[Marketplace] granted {key} to {player.Name}`)
			end
		end)
		return true
	end
	local ok, problem = pcall(MarketplaceService.PromptProductPurchase, MarketplaceService, player, product.id)
	if not ok then
		warn(`[Marketplace] prompting {key} for {player.Name} failed: {problem}`)
	end
	return ok
end

-- Whether `player` may buy paid random items (PolicyService). Yields the first time per player; false when
-- the lookup fails.
function Marketplace.paidRandomAllowed(player: Player): boolean
	local known = paidRandom[player]
	if known ~= nil then
		return known
	end
	local ok, info = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, player)
	local allowed = ok and typeof(info) == "table" and info.ArePaidRandomItemsRestricted == false
	if not ok then
		warn(`[Marketplace] policy lookup for {player.Name} failed: {info}`)
	end
	if player.Parent == Players then
		paidRandom[player] = allowed
	end
	return allowed
end

return Marketplace

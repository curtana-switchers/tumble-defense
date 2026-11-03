--!strict
-- Every Robux purchase goes through here, like teleports through Teleport. Prices are Roblox's (Products).
-- Developer products are Config.PRODUCTS: the server prompts them (`prompt`) after checking the player may
-- buy, and the one ProcessReceipt callback hands each receipt to the product's `onPurchase` handler, which
-- grants it (in this match, or for good by changing the player's profile). Rewarded ads (AdService) pay out the
-- same way, through a receipt from the AdReward channel. Each receipt is granted through the player's saved
-- profile (Profiles.grantReceipt): Roblox is told it's granted only once the profile holding the receipt and
-- what it granted is saved, and a receipt already granted on any server isn't granted again. Anything not
-- granted (player gone, profile not loaded, no handler here) is left for Roblox to retry. A prompt stays `pending` from opening until it's closed unbought or its receipt is granted
-- (at most Config.PURCHASE_HOLD_MAX), so a phase that sells a product can wait for it instead of closing on a
-- player who is paying.
-- Game passes are Config.PASSES: `start` looks up what each player owns (cached, shown as their
-- Products.passAttr attributes), `promptPass` sells one and `onPass` handlers run when it's bought here.
-- A placeholder id (0) is faked as bought in Studio and refused live; a placeholder pass is owned only
-- after a faked purchase.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Analytics = require(script.Parent.Analytics)
local Config = require(ReplicatedStorage.Shared.Config)
local Products = require(ReplicatedStorage.Shared.Products)
local Profiles = require(script.Parent.Profiles)
local Types = require(ReplicatedStorage.Shared.Types)

-- How a product was paid for: Robux, or watching a rewarded ad.
export type Source = "Robux" | "Ad"
-- Grants one purchase of a product to `player`, without yielding. Returns false when it can't be granted right
-- now. A permanent purchase goes into the player's profile (Profiles.get), so it's saved with the receipt.
export type Handler = (player: Player, source: Source) -> boolean
-- Runs when `player` buys a pass on this server (after it shows as owned).
export type PassHandler = (player: Player) -> ()

-- Seconds a faked Studio purchase takes, standing in for the purchase prompt.
local FAKE_PROMPT_TIME = 0.5

local Marketplace = {}

local handlers: { [string]: Handler } = {}
local passHandlers: { [string]: { PassHandler } } = {}
-- Player -> whether paid random items are allowed for them (PolicyService), once looked up.
local paidRandom: { [Player]: boolean } = {}
-- Player -> pass key -> owned, once looked up.
local passes: { [Player]: { [string]: boolean } } = {}
-- Player -> product key -> os.clock() until which that player's prompt counts as pending.
local prompts: { [Player]: { [string]: number } } = {}
local listening = false

local function keyOf(list: { [string]: Types.Product }, id: number): string?
	for key, item in list do
		if item.id == id and item.id ~= 0 then
			return key
		end
	end
	return nil
end

local function hold(player: Player, key: string, seconds: number?)
	local open = prompts[player]
	if not open then
		open = {}
		prompts[player] = open
	end
	if seconds then
		open[key] = os.clock() + seconds
	else
		open[key] = nil
	end
end

local function grant(player: Player, key: string, source: Source): boolean
	local handler = handlers[key]
	if not handler then
		return false
	end
	local ok, result = pcall(handler, player, source)
	if not ok then
		warn(`[Marketplace] granting {key} to {player.Name} failed: {result}`)
		return false
	end
	if result == true then
		hold(player, key, nil)
		print(`[Marketplace] granted {key} to {player.Name} ({source})`)
		Analytics.event(player, "ProductGranted", 1, { key, source })
		player:SetAttribute(Products.GRANTED_AT, workspace:GetServerTimeNow())
	end
	return result == true
end

local function processReceipt(receipt: { [string]: any }): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local key = keyOf(Config.PRODUCTS, receipt.ProductId)
	local source: Source = if receipt.ProductPurchaseChannel == Enum.ProductPurchaseChannel.AdReward
		then "Ad"
		else "Robux"
	local saved = player ~= nil
		and Profiles.grantReceipt(player, tostring(receipt.PurchaseId), function()
			return key ~= nil and grant(player, key, source)
		end)
	return if saved then Enum.ProductPurchaseDecision.PurchaseGranted else Enum.ProductPurchaseDecision.NotProcessedYet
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

-- Shows `player` the purchase prompt for product `key`; the grant comes later through its handler. Returns
-- false when it can't be shown (placeholder id on a live server, or the prompt failed).
function Marketplace.prompt(player: Player, key: string): boolean
	local product = Config.PRODUCTS[key]
	assert(product, `Unknown product {key}`)
	Analytics.event(player, "ProductPrompted", 1, { key })
	if product.id == 0 then
		if not RunService:IsStudio() then
			warn(`[Marketplace] product {key} has no id yet (Config.PRODUCTS)`)
			return false
		end
		print(`[Marketplace] Studio: faking a purchase of {key} by {player.Name}`)
		hold(player, key, Config.PURCHASE_HOLD_MAX)
		Marketplace.fakeGrant(player, key, "Robux")
		return true
	end
	local ok, problem = pcall(MarketplaceService.PromptProductPurchase, MarketplaceService, player, product.id)
	if ok then
		hold(player, key, Config.PURCHASE_HOLD_MAX)
	else
		warn(`[Marketplace] prompting {key} for {player.Name} failed: {problem}`)
	end
	return ok
end

-- Whether a prompt for product `key` is open for `player` (or anyone, without `player`), or was bought and
-- its receipt hasn't been granted yet.
function Marketplace.pending(key: string, player: Player?): boolean
	local time = os.clock()
	for who, open in prompts do
		if (player == nil or who == player) and (open[key] or 0) > time then
			return true
		end
	end
	return false
end

-- Studio only: grants product `key` to `player` shortly, as if a receipt had come in from `source`.
function Marketplace.fakeGrant(player: Player, key: string, source: Source)
	assert(RunService:IsStudio(), "fakeGrant is Studio-only")
	task.delay(FAKE_PROMPT_TIME, function()
		if player.Parent == Players and not grant(player, key, source) then
			hold(player, key, nil)
		end
	end)
end

local function setOwned(player: Player, key: string)
	local owned = passes[player]
	if not owned or owned[key] then
		return
	end
	owned[key] = true
	player:SetAttribute(Products.passAttr(key), true)
	player:SetAttribute(Products.GRANTED_AT, workspace:GetServerTimeNow())
	local list = passHandlers[key]
	if list then
		for _, handler in list do
			task.spawn(handler, player)
		end
	end
end

local function lookUpPasses(player: Player)
	local owned = {}
	passes[player] = owned
	for key, pass in Config.PASSES do
		if pass.id == 0 then
			continue
		end
		task.spawn(function()
			local ok, has = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, pass.id)
			if not ok then
				warn(`[Marketplace] pass lookup {key} for {player.Name} failed: {has}`)
			elseif has == true and passes[player] == owned then
				owned[key] = true
				player:SetAttribute(Products.passAttr(key), true)
			end
		end)
	end
end

-- Whether `player` owns pass `key`, as far as this server knows (false until the lookup lands).
function Marketplace.ownsPass(player: Player, key: string): boolean
	assert(Config.PASSES[key], `Unknown pass {key}`)
	local owned = passes[player]
	return owned ~= nil and owned[key] == true
end

-- Runs `handler` whenever a player buys pass `key` on this server.
function Marketplace.onPass(key: string, handler: PassHandler)
	assert(Config.PASSES[key], `Unknown pass {key}`)
	passHandlers[key] = passHandlers[key] or {}
	table.insert(passHandlers[key], handler)
end

-- Shows `player` the purchase prompt for pass `key` unless they own it. False when it can't be shown.
function Marketplace.promptPass(player: Player, key: string): boolean
	local pass = Config.PASSES[key]
	assert(pass, `Unknown pass {key}`)
	if Marketplace.ownsPass(player, key) then
		return false
	end
	Analytics.event(player, "PassPrompted", 1, { key })
	if pass.id == 0 then
		if not RunService:IsStudio() then
			warn(`[Marketplace] pass {key} has no id yet (Config.PASSES)`)
			return false
		end
		print(`[Marketplace] Studio: faking a purchase of pass {key} by {player.Name}`)
		task.delay(FAKE_PROMPT_TIME, function()
			if player.Parent == Players then
				setOwned(player, key)
			end
		end)
		return true
	end
	local ok, problem = pcall(MarketplaceService.PromptGamePassPurchase, MarketplaceService, player, pass.id)
	if not ok then
		warn(`[Marketplace] prompting pass {key} for {player.Name} failed: {problem}`)
	end
	return ok
end

-- Whether `player` may buy paid random items (PolicyService). Yields until a lookup succeeds; false when
-- it fails.
function Marketplace.paidRandomAllowed(player: Player): boolean
	local known = paidRandom[player]
	if known ~= nil then
		return known
	end
	local ok, info = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, player)
	local allowed = ok and typeof(info) == "table" and info.ArePaidRandomItemsRestricted == false
	if not ok then
		-- Not cached, so the next tap asks again.
		warn(`[Marketplace] policy lookup for {player.Name} failed: {info}`)
		return false
	end
	if player.Parent == Players then
		paidRandom[player] = allowed
	end
	return allowed
end

-- Looks up every player's passes and follows pass purchases. Call once per place, from Main.
function Marketplace.start()
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		local key = keyOf(Config.PASSES, passId)
		if purchased and key and player:IsA("Player") then
			print(`[Marketplace] {player.Name} bought pass {key}`)
			Analytics.event(player, "PassBought", 1, { key })
			setOwned(player, key)
		end
	end)
	-- Closed unbought: no longer pending. Bought: pending a little longer, until the receipt is granted.
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId, productId, purchased)
		local player = Players:GetPlayerByUserId(userId)
		local key = keyOf(Config.PRODUCTS, productId)
		if player and key and Marketplace.pending(key, player) then
			hold(player, key, if purchased then Config.PURCHASE_RECEIPT_WAIT else nil)
		end
	end)
	Players.PlayerAdded:Connect(lookUpPasses)
	for _, player in Players:GetPlayers() do
		lookUpPasses(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		paidRandom[player] = nil
		passes[player] = nil
		prompts[player] = nil
	end)
end

return Marketplace

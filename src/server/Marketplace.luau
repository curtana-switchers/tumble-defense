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
-- after a faked purchase. A profile with Unlock Everything (`everything`, EverythingRules.PASSES) owns its covered
-- passes too: `ownsPass` reads the flag, and its pass attributes are set as the profile loads (`grantEverything` on
-- the purchase, which also runs the passes' handlers). In Studio, ServerStorage.DebugGrantProduct (BindableEvent: player, key) grants a product
-- as if bought.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Analytics = require(script.Parent.Analytics)
local ShopFunnel = require(script.Parent.ShopFunnel)
local Config = require(ReplicatedStorage.Shared.Config)
local EverythingRules = require(ReplicatedStorage.Shared.EverythingRules)
local ProfileRules = require(ReplicatedStorage.Shared.ProfileRules)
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
-- Called as each product prompt closes (`purchased`: bought).
local closedListeners: { (player: Player, key: string, purchased: boolean) -> () } = {}
local passHandlers: { [string]: { PassHandler } } = {}
-- Player -> pass key -> owned, once looked up.
local passes: { [Player]: { [string]: boolean } } = {}
-- Player -> pass key -> true once its lookup answered (or gave up after PASS_LOOKUP_TRIES).
local settled: { [Player]: { [string]: boolean } } = {}
local PASS_LOOKUP_TRIES = 4
-- Player -> product key -> os.clock() until which that player's prompt counts as pending.
local prompts: { [Player]: { [string]: number } } = {}
-- Player -> product key -> true once bought here and until its receipt is granted (no time limit, unlike `prompts`).
local unreceipted: { [Player]: { [string]: boolean } } = {}
-- Player -> product key -> os.clock() of its last prompt here and of its last grant here. Roblox doesn't promise
-- the receipt lands after the prompt's Finished event: a grant since the prompt opened means it's already in.
local promptedAt: { [Player]: { [string]: number } } = {}
local grantedAt: { [Player]: { [string]: number } } = {}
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
		if unreceipted[player] then
			unreceipted[player][key] = nil
		end
		grantedAt[player] = grantedAt[player] or {}
		grantedAt[player][key] = os.clock()
		print(`[Marketplace] granted {key} to {player.Name} ({source})`)
		Analytics.event(player, "ProductGranted", 1, { key, source })
		if source == "Robux" then
			ShopFunnel.bought(player, "Robux")
		end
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

-- Calls `callback` as `player`'s prompt for product `key` closes, `purchased` when they bought it (live servers
-- only: Studio's faked purchases have no prompt).
function Marketplace.onProductClosed(callback: (player: Player, key: string, purchased: boolean) -> ())
	table.insert(closedListeners, callback)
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

-- True while `player` plays on a throwaway copy (cheat mode: Profiles): no Robux prompts, so real money never lands
-- in progress that's thrown away.
local function onCopy(player: Player): boolean
	return player:GetAttribute(ProfileRules.ATTR.Unsaved) == true
end

-- Shows `player` the purchase prompt for product `key`; the grant comes later through its handler. Returns
-- false when it can't be shown (placeholder id on a live server, or the prompt failed).
function Marketplace.prompt(player: Player, key: string): boolean
	local product = Config.PRODUCTS[key]
	assert(product, `Unknown product {key}`)
	if onCopy(player) then
		return false
	end
	Analytics.event(player, "ProductPrompted", 1, { key })
	ShopFunnel.prompted(player)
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
		promptedAt[player] = promptedAt[player] or {}
		promptedAt[player][key] = os.clock()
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

-- Whether `player` bought product `key` on this server and its receipt hasn't been granted yet (however long
-- that takes). For products whose receipt reads a choice saved before the prompt (Keep It).
function Marketplace.awaitingReceipt(key: string, player: Player): boolean
	return unreceipted[player] ~= nil and unreceipted[player][key] == true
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

-- Whether `player`'s loaded profile has Unlock Everything.
local function hasEverything(player: Player): boolean
	local data = Profiles.get(player)
	return data ~= nil and data.everything == true
end

-- Players whose passes Unlock Everything marked (`markEverything`).
local marked: { [Player]: true } = {}

-- Marks Unlock Everything's passes owned by `player` (already looked up: no handlers, no grant notice).
local function markEverything(player: Player)
	local owned = passes[player]
	if not owned then
		return
	end
	marked[player] = true
	for _, key in EverythingRules.PASSES do
		owned[key] = true
		player:SetAttribute(Products.passAttr(key), true)
	end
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

-- Studio: the passes the Workspace attribute TestPasses lists ("Vip,LoadoutPresets", or "All") count as owned by every
-- player (STUDIO_STATE).
local function testPasses(): { string }
	local value = workspace:GetAttribute("TestPasses")
	if not RunService:IsStudio() or type(value) ~= "string" or value == "" then
		return {}
	end
	local keys = {}
	for key in Config.PASSES do
		if value == "All" or table.find(string.split(value, ","), key) then
			table.insert(keys, key)
		end
	end
	return keys
end

local function lookUpPasses(player: Player)
	local owned = {}
	local done = {}
	passes[player] = owned
	settled[player] = done
	for _, key in testPasses() do
		owned[key] = true
		player:SetAttribute(Products.passAttr(key), true)
	end
	if hasEverything(player) then
		markEverything(player)
	end
	-- Studio: Workspace TestNoPasses skips the lookups, so the owner (who owns every pass of their own) plays as a
	-- player without them (STUDIO_STATE).
	local skipLookups = RunService:IsStudio() and workspace:GetAttribute("TestNoPasses") == true
	for key, pass in Config.PASSES do
		if pass.id == 0 or skipLookups then
			done[key] = true
			continue
		end
		task.spawn(function()
			-- A failed lookup is tried again (2, 4, 8 s apart): the Tumble Pass pays its paid tiers once it lands.
			for try = 1, PASS_LOOKUP_TRIES do
				local ok, has =
					pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, pass.id)
				if passes[player] ~= owned then
					return
				elseif ok then
					if has == true then
						owned[key] = true
						player:SetAttribute(Products.passAttr(key), true)
					end
					break
				end
				warn(`[Marketplace] pass lookup {key} for {player.Name} failed (try {try}): {has}`)
				if try < PASS_LOOKUP_TRIES then
					task.wait(2 ^ try)
				end
			end
			done[key] = true
		end)
	end
end

-- Whether this server's lookup of `player`'s pass `key` is over: answered, or given up after its tries.
function Marketplace.passSettled(player: Player, key: string): boolean
	local done = settled[player]
	return done ~= nil and done[key] == true
end

-- Whether `player` owns pass `key`, as far as this server knows (false until the lookup lands).
function Marketplace.ownsPass(player: Player, key: string): boolean
	assert(Config.PASSES[key], `Unknown pass {key}`)
	local owned = passes[player]
	return owned ~= nil and owned[key] == true
		or table.find(EverythingRules.PASSES, key) ~= nil and hasEverything(player)
end

-- Unlock Everything was just bought (Common.Everything, its profile flag already set): `player` owns its passes now,
-- each pass's handlers running as if bought here.
function Marketplace.grantEverything(player: Player)
	for _, key in EverythingRules.PASSES do
		setOwned(player, key)
	end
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
	if Marketplace.ownsPass(player, key) or onCopy(player) then
		return false
	end
	Analytics.event(player, "PassPrompted", 1, { key })
	ShopFunnel.prompted(player)
	if pass.id == 0 then
		if not RunService:IsStudio() then
			warn(`[Marketplace] pass {key} has no id yet (Config.PASSES)`)
			return false
		end
		print(`[Marketplace] Studio: faking a purchase of pass {key} by {player.Name}`)
		task.delay(FAKE_PROMPT_TIME, function()
			if player.Parent == Players then
				ShopFunnel.bought(player, "Robux")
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

-- Looks up every player's passes and follows pass purchases. Call once per place, from Main.
function Marketplace.start()
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		local key = keyOf(Config.PASSES, passId)
		if purchased and key and player:IsA("Player") then
			print(`[Marketplace] {player.Name} bought pass {key}`)
			Analytics.event(player, "PassBought", 1, { key })
			ShopFunnel.bought(player, "Robux")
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
		local granted = player and key and (grantedAt[player] or {})[key]
		local opened = player and key and (promptedAt[player] or {})[key]
		local landed = granted ~= nil and opened ~= nil and granted >= opened
		if player and key and purchased and not landed then
			unreceipted[player] = unreceipted[player] or {}
			unreceipted[player][key] = true
		end
		if player and key then
			for _, callback in closedListeners do
				task.spawn(callback, player, key, purchased)
			end
		end
	end)
	if RunService:IsStudio() then
		local debugGrant = Instance.new("BindableEvent")
		debugGrant.Name = "DebugGrantProduct"
		debugGrant.Event:Connect(function(player: Player, key: string)
			Marketplace.fakeGrant(player, key, "Robux")
		end)
		debugGrant.Parent = ServerStorage
	end
	Players.PlayerAdded:Connect(lookUpPasses)
	for _, player in Players:GetPlayers() do
		lookUpPasses(player)
	end
	Profiles.onLoaded(function(player, data)
		if data.everything then
			markEverything(player)
		elseif marked[player] then
			-- Moving off a cheat mode copy that had Unlock Everything (Profiles.useCopy, dropCopy): its passes go,
			-- and the real ownership is looked up again.
			marked[player] = nil
			-- Cleared first: the new lookup sets each owned one again as it lands (asynchronously; Studio's test passes
			-- at once).
			for key in Config.PASSES do
				player:SetAttribute(Products.passAttr(key), nil)
			end
			lookUpPasses(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		passes[player] = nil
		settled[player] = nil
		marked[player] = nil
		prompts[player] = nil
		unreceipted[player] = nil
		promptedAt[player] = nil
		grantedAt[player] = nil
	end)
end

return Marketplace

--!strict
-- What each of Config.PRODUCTS does (`describe`, for its buttons' tips). Prices of Config.PRODUCTS and
-- Config.PASSES, read from Roblox (Managed Pricing sets them, and regional
-- pricing means each player sees their own, so clients read their own). Lookups start on first use and
-- are cached; until one lands (or for a placeholder id 0) there is no price. Also names the player
-- attributes Marketplace sets for owned passes, and which lobby modes need a pass (`modePass`).
local MarketplaceService = game:GetService("MarketplaceService")
local RunService = game:GetService("RunService")

local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

export type Kind = "Product" | "Pass"

local Products = {}

-- id -> price in Robux, false while looking it up or waiting to retry.
local prices: { [number]: number | false } = {}

local function lookup(id: number, infoType: Enum.InfoType)
	prices[id] = false
	task.spawn(function()
		local ok, info = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, id, infoType)
		local price = if ok and typeof(info) == "table" then info.PriceInRobux else nil
		if typeof(price) == "number" then
			prices[id] = price
			return
		end
		warn(`[Products] price lookup for {id} failed: {if ok then "no price" else info}`)
		task.delay(Config.PRICE_RETRY_TIME, function()
			prices[id] = nil
		end)
	end)
end

local function entry(kind: Kind, key: string): Types.Product
	local item = if kind == "Product" then Config.PRODUCTS[key] else Config.PASSES[key]
	assert(item, `Unknown {kind} {key}`)
	return item
end

-- The Robux price of `key`, or nil while unknown. Never yields.
function Products.price(kind: Kind, key: string): number?
	local id = entry(kind, key).id
	if id == 0 then
		return nil
	end
	local price = prices[id]
	if price == nil then
		lookup(id, if kind == "Product" then Enum.InfoType.Product else Enum.InfoType.GamePass)
		return nil
	end
	return if typeof(price) == "number" then price else nil
end

-- What each product does, in a line or two.
local DESCRIPTIONS: { [string]: string } = {
	BuyIn = "The whole team retries the wave from its start. One purchase saves everyone",
	CoinPouch = `Coins for you: {Config.COIN_POUCH.base} plus {Config.COIN_POUCH.perWave} per wave`,
	TeamPouch = `Coins for every player: {Config.COIN_POUCH.base} plus {Config.COIN_POUCH.perWave} per wave each`,
	SpeedBoots = `You move {math.floor((Config.SPEED_BOOTS - 1) * 100 + 0.5)}% faster for the rest of the run`,
	Overclock = `The team's defenses attack {math.floor((1 - Config.OVERCLOCK.cooldown) * 100 + 0.5)}% faster for {Config.OVERCLOCK.seconds}s of combat (more time with each one)`,
	RegenTonic = `You heal {Config.REGEN_TONIC.regen}x as fast for the rest of the run`,
	RepairAll = "Every damaged or broken defense of yours is fixed at once. Their repair coins are still paid",
	XpBoost = `Your weapons and traps earn {Config.XP_BOOST.multiplier}x XP for {Config.XP_BOOST.seconds // 60} minutes, this run included`,
	PartyXpBoost = `Everyone in this server earns {Config.XP_BOOST.multiplier}x form XP for {Config.XP_BOOST.seconds // 60} minutes, this run included`,
	AdXpRun = `Your next run earns {Config.AD_XP_RUN}x form XP`,
	KeepIt = "Unlock this Preview form for good",
	Vip = `A gold VIP line over your head and [VIP] in chat, the VIP lounge, VIP Confetti and {Config.VIP_COINS} more coins at the start of every run`,
	DoubleXp = `Your weapons and traps earn {Config.DOUBLE_XP}x XP for good`,
	LoadoutPresets = `Save {Config.LOADOUT_PRESETS} loadouts and switch between them with one tap in the lobby`,
	Sandbox = "Play the Testing Range for good: every trap and weapon, free swaps, coins and a spawner. Your party comes too. Nothing counts toward progress",
}

-- The theme products' (Config.THEME_PRODUCTS): what each part of a theme gives.
do
	local skins: { [string]: number } = { WeaponSkin = 0, TrapSkin = 0 }
	for _, cosmetic in Config.COSMETICS do
		if cosmetic.theme and not cosmetic.season and skins[cosmetic.kind] then
			skins[cosmetic.kind] += 1
		end
	end
	local themes = 0
	for _, theme in Config.COSMETIC_THEMES do
		themes += if theme.season then 0 else 1
	end
	skins.WeaponSkin //= math.max(1, themes)
	skins.TrapSkin //= math.max(1, themes)
	for themeId, theme in Config.COSMETIC_THEMES do
		if theme.season then
			continue
		end
		local status = Config.STATUSES[theme.status].displayName
		DESCRIPTIONS[`{themeId}Bundle`] =
			`All of {theme.name}, after {status}: its confetti, Core and a skin for every weapon and trap. Yours for good`
		DESCRIPTIONS[`{themeId}Confetti`] = `{theme.name} confetti bursts from the enemies you defeat. Yours for good`
		DESCRIPTIONS[`{themeId}Core`] = `Your team's Core wears {theme.name}. Yours for good`
		DESCRIPTIONS[`{themeId}Weapons`] = `A {theme.name} skin for all {skins.WeaponSkin} weapons. Yours for good`
		DESCRIPTIONS[`{themeId}Traps`] = `A {theme.name} skin for all {skins.TrapSkin} traps. Yours for good`
	end
end

-- The sold emotes' (Config.EMOTES).
for _, emote in Config.EMOTES do
	if not emote.free and not emote.season then
		DESCRIPTIONS[`Emote{emote.id}`] = if emote.loop
			then `The {emote.name} emote on your emote wheel, until you move. Yours for good`
			else `The {emote.name} emote on your emote wheel. Yours for good`
	end
end

-- Each season's pass (Config.SEASONS).
for n, season in Config.SEASONS do
	DESCRIPTIONS[season.pass] =
		`Season {n}'s paid track: the {season.name} skins for every weapon and trap, its Core, an emote, a title and Cogs. Every tier you've reached pays at once`
end

-- Whether `key` is a pass (Config.PASSES) or a product.
function Products.kindOf(key: string): Kind
	return if Config.PASSES[key] then "Pass" else "Product"
end

-- Product or pass `key`'s name and what it does, for its tip (IconTips).
function Products.describe(key: string): (string, string)
	local item = Config.PRODUCTS[key] or Config.PASSES[key]
	return if item then item.name else key, DESCRIPTIONS[key] or ""
end

-- The pass a lobby mode's party needs one owner of to start (the Sandbox: mode "Range"), or nil when it's free
-- here: private servers, whose owner pays Roblox for them, and test builds (Config.TEST_BUILD: open to all until
-- release) and Studio, unless the Workspace attribute SandboxPassTest is true, to test the gate (STUDIO_STATE). Clients can't read the private server owner, so
-- the lobby server marks a private server with the Workspace attribute PRIVATE_ATTR (QueueService).
Products.PRIVATE_ATTR = "PrivateServer"
local MODE_PASSES: { [string]: string } = { Range = "Sandbox" }
function Products.modePass(mode: string): string?
	local pass = MODE_PASSES[mode]
	local private = if RunService:IsServer()
		then game.PrivateServerOwnerId ~= 0
		else workspace:GetAttribute(Products.PRIVATE_ATTR) == true
	if not pass or private then
		return nil
	elseif (Config.TEST_BUILD or RunService:IsStudio()) and workspace:GetAttribute("SandboxPassTest") ~= true then
		return nil
	end
	return pass
end

-- The price for buttons: the Robux glyph (U+E002, drawn by every Roblox font) and the price, or "Robux" while
-- unknown.
function Products.priceText(kind: Kind, key: string): string
	local price = Products.price(kind, key)
	return if price then `\u{E002}{price}` else "\u{E002}"
end

-- Why `key` can't be bought here ("Not for sale yet": a placeholder id 0 on a live server, which Marketplace
-- refuses), or nil when it can. Studio fakes placeholder purchases, so there they're for sale.
function Products.unavailable(kind: Kind, key: string): string?
	return if entry(kind, key).id == 0 and not RunService:IsStudio() then "Not for sale yet" else nil
end

-- The player attribute set to the server time of their last granted product or pass (Marketplace).
Products.GRANTED_AT = "ProductGrantedAt"

-- The player attribute that is true while they own pass `key`.
function Products.passAttr(key: string): string
	return `Pass{key}`
end

return Products

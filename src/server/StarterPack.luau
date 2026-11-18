--!strict
-- The Starter Pack (DESIGN: Monetization, Products; Config.STARTER_PACK, StarterPackRules): once per player, a
-- developer product. RequestStarterPack saves the picked weapon and trap in the profile (`starterPick`) just before
-- the prompt, where a place allows it (`allow`: the lobby anywhere, a match stall that sells unlocks), so the receipt
-- grants them wherever it lands (both places start this): the two forms for good (Unlocks.grant, listed in `kept` so a
-- test wipe keeps them), the Cogs, the title and the confetti, and marks the profile `starterPack`, mirrored in the
-- player attribute StarterPackRules.ATTR.Bought.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AccountLevel = require(script.Parent.AccountLevel)
local Config = require(ReplicatedStorage.Shared.Config)
local Cosmetics = require(script.Parent.Cosmetics)
local Marketplace = require(script.Parent.Marketplace)
local Profiles = require(script.Parent.Profiles)
local ProfileSchema = require(script.Parent.ProfileSchema)
local RemoteService = require(script.Parent.RemoteService)
local StarterPackRules = require(ReplicatedStorage.Shared.StarterPackRules)
local Titles = require(script.Parent.Titles)
local UnlockRules = require(ReplicatedStorage.Shared.UnlockRules)
local Unlocks = require(script.Parent.Unlocks)
local Validate = require(ReplicatedStorage.Shared.Validate)

local KEY = "StarterPack"

local StarterPack = {}

type Allowed = (player: Player) -> boolean
local allowed: { Allowed } = {}
type Listener = (player: Player, forms: { string }) -> ()
local listeners: { Listener } = {}

-- Lets `player` buy the pack wherever `where` says so (any one place saying yes is enough).
function StarterPack.allow(where: Allowed)
	table.insert(allowed, where)
end

-- Calls `callback` with the forms `player` newly owns once their pack is granted (after Unlocks.onGranted's).
function StarterPack.onBought(callback: Listener)
	table.insert(listeners, callback)
end

local function mirror(player: Player, data: ProfileSchema.Data)
	player:SetAttribute(StarterPackRules.ATTR.Bought, data.starterPack)
end

-- The Marketplace handler: grants the pack and its saved picks. Never yields.
local function grant(player: Player): boolean
	local data = Profiles.get(player)
	if not data then
		return false
	end
	local pick = data.starterPick
	data.starterPick = { weapon = "", trap = "" }
	if data.starterPack then
		-- Bought twice (the prompt is refused once bought, so only a race): the receipt is taken, nothing more given.
		warn(`[StarterPack] {player.Name} already has the Starter Pack`)
		return true
	end
	data.starterPack = true
	local forms = {}
	for _, id in { pick.weapon, pick.trap } do
		if id == "" then
			continue
		elseif Unlocks.grant(player, id, "StarterPack") then
			table.insert(forms, id)
		else
			warn(`[StarterPack] {player.Name}'s pick "{id}" had nothing to unlock`)
		end
	end
	local settings = Config.STARTER_PACK
	AccountLevel.grantCogs(player, settings.cogs, KEY, Enum.AnalyticsEconomyTransactionType.IAP)
	if not table.find(data.titles, settings.title) then
		table.insert(data.titles, settings.title)
	end
	if data.title == "" then
		data.title = settings.title
	end
	Titles.mirror(player, data)
	if not table.find(data.cosmetics, settings.confetti) then
		table.insert(data.cosmetics, settings.confetti)
	end
	Cosmetics.mirror(player, data)
	mirror(player, data)
	for _, callback in listeners do
		task.spawn(callback, player, forms)
	end
	return true
end

-- Call once per place, after Profiles.start.
function StarterPack.start()
	Profiles.onLoaded(mirror)
	Marketplace.onPurchase(KEY, function(player)
		return grant(player)
	end)
	local options = table.clone(UnlockRules.LOCKED) :: { string }
	table.insert(options, "")
	local pickCheck = Validate.oneOf(options)
	RemoteService.listen("RequestStarterPack", { pickCheck, pickCheck }, function(player, weapon, trap)
		local data = Profiles.get(player)
		if
			not data
			or data.starterPack
			or Marketplace.pending(KEY, player)
			or Marketplace.awaitingReceipt(KEY, player)
			or not StarterPackRules.hasChoices(Unlocks.of(player) or data.unlocks)
			or not StarterPackRules.valid(Unlocks.of(player) or data.unlocks, weapon :: string, trap :: string)
		then
			return
		end
		local ok = false
		for _, where in allowed do
			if where(player) then
				ok = true
				break
			end
		end
		if not ok then
			return
		end
		data.starterPick = { weapon = weapon :: string, trap = trap :: string }
		Marketplace.prompt(player, KEY)
	end)
end

return StarterPack

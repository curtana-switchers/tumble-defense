--!strict
-- Lobby: unlocking a locked weapon or trap for good with Cogs, from the loadout menu (LoadoutMenu: a locked form
-- tapped, on any subtab or DEALS): a confirm (ConfirmBox) with its Cog price at its best discount (UnlockRules.price:
-- a first buy or today's deal), then RequestUnlockForm; short of Cogs, a toast says how many it needs. A toast and
-- a sound say when a form joined your forms (a new trap fills a free slot of the loadout by itself). Reads the
-- player attributes UnlockRules.ATTR and AccountRules.ATTR.Cogs. Replaced the lobby's unlock viewer (0.8.3.0).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AccountRules = require(ReplicatedStorage.Shared.AccountRules)
local Config = require(ReplicatedStorage.Shared.Config)
local ConfirmBox = require(ReplicatedStorage.Shared.ConfirmBox)
local LoadoutRules = require(ReplicatedStorage.Shared.LoadoutRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local Ui = require(ReplicatedStorage.Shared.Ui)
local UnlockRules = require(ReplicatedStorage.Shared.UnlockRules)

local UnlockAsk = {}

local function nameOf(id: string): string
	local stats = Config.WEAPONS[id] or Config.DEFENSES[id]
	return stats.displayName
end

-- What the player owns, can spend and today's deals.
local function state(): ({ string }, number, number, { string })
	local player = Players.LocalPlayer
	local attributes = player:GetAttributes()
	local cogs = attributes[AccountRules.ATTR.Cogs]
	local bought = attributes[UnlockRules.ATTR.Bought]
	return UnlockRules.decode(attributes[UnlockRules.ATTR.Unlocks]),
		if type(cogs) == "number" then cogs else 0,
		if type(bought) == "number" then bought else 0,
		UnlockRules.dealsOf(player.UserId, attributes, os.time())
end

-- Asks before unlocking locked form `id`.
function UnlockAsk.ask(id: string)
	local unlocks, cogs, bought, deals = state()
	local problem = UnlockRules.problem(id, unlocks, cogs, bought, deals)
	if problem == "Owned" or problem == "NotLocked" then
		return
	end
	local price = UnlockRules.price(id, bought, unlocks, deals)
	if problem == "TooPoor" then
		Ui.toast(`Not enough Cogs · need {price}{UnlockRules.discountNote(id, unlocks, deals)}`)
		Sounds.play("PlaceDenied")
		return
	end
	-- Where it goes: a trap into the first empty open slot (LoadoutRules.equipNew), if there is one.
	local attributes = Players.LocalPlayer:GetAttributes()
	local new = if Config.WEAPONS[id]
		then nil
		else LoadoutRules.equipNew(
			LoadoutRules.readSlots(attributes),
			id :: any,
			LoadoutRules.openSlots(attributes)
		)
	local slot = new and LoadoutRules.slotOf(new, id :: any)
	local where = if slot then `into slot {slot}` else "then drag it onto a slot"
	ConfirmBox.ask({
		icon = "Cog",
		title = nameOf(id),
		text = `Unlock for good: {price} Cogs{UnlockRules.discountNote(id, unlocks, deals)}, {where}`,
		action = "Unlock",
		onConfirm = function()
			-- Checked again: Cogs or the day may have changed while it was open.
			local nowUnlocks, nowCogs, nowBought, nowDeals = state()
			if UnlockRules.problem(id, nowUnlocks, nowCogs, nowBought, nowDeals) == nil then
				Remotes.get("RequestUnlockForm"):FireServer(id)
			else
				Ui.toast(`Not enough Cogs · need {UnlockRules.price(id, nowBought, nowUnlocks, nowDeals)}`)
			end
		end,
	})
end

-- Toasts each form that joins the player's unlocks. Call once.
function UnlockAsk.start()
	local player = Players.LocalPlayer
	local known = state()
	player:GetAttributeChangedSignal(UnlockRules.ATTR.Unlocks):Connect(function()
		local unlocks = state()
		for _, id in unlocks do
			if not table.find(known, id) then
				Ui.toast(`{nameOf(id)} is yours!`, Ui.COLOR.Good)
				Sounds.play("Unlock")
			end
		end
		known = unlocks
	end)
end

return UnlockAsk

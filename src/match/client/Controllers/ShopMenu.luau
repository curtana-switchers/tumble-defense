--!strict
-- The shop menu, centered under the match HUD's top stack (it leaves the wave info, coins, score and Ready button
-- in view), opened from a shop stall's prompt (Components/ShopStall). Top: this build
-- phase's offers (ShopRules.readOffers), then the reroll button (RequestRerollShop; after the gold reroll, a Robux
-- one through RequestRobuxReroll where ShopRules.ATTR.PaidRandom allows it) with the reroll's odds under it, over
-- the loadout bar (LoadoutBar). Tapping an offer buys it (RequestBuyOffer) and it flies into its slot: a weapon
-- replaces the current one, a trap goes into the first empty slot, and with all full the slots wiggle until one
-- is tapped to replace (or a slot tapped first, an empty one too, is where it goes). Refusals show a toast
-- (Ui.toast) with the reason. It frees the cursor (CameraController.setMenuOpen) and closes on its Close button,
-- when the build phase ends, the player walks Config.SHOP_RANGE studs from the stall or dies, or the loadout menu
-- (C) opens. While it's open there's no placing (BuildController puts the picked defense away) and no attacking
-- (WeaponController). On touch screens it's wider,
-- with fingertip-tall buttons and a round X to close.
-- The server checks everything again. Listeners (onEvent) hear what happens at the menu, for the stall's shopkeeper.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local CameraController = require(script.Parent.CameraController)
local Config = require(ReplicatedStorage.Shared.Config)
local LoadoutBar = require(ReplicatedStorage.Shared.LoadoutBar)
local LoadoutMenu = require(ReplicatedStorage.Shared.LoadoutMenu)
local LoadoutRules = require(ReplicatedStorage.Shared.LoadoutRules)
local MatchHud = require(script.Parent.MatchHud)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Products = require(ReplicatedStorage.Shared.Products)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local ShopRules = require(ReplicatedStorage.Shared.ShopRules)
local Icons = require(ReplicatedStorage.Shared.Icons)
local UnlockRules = require(ReplicatedStorage.Shared.UnlockRules)
local OfferCard = require(script.Parent.OfferCard)
local Sounds = require(script.Parent.Parent.Sounds)
local Ui = require(ReplicatedStorage.Shared.Ui)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)

local COLOR = Ui.COLOR
-- Wide enough for the longest item name on one line.
local WIDTH = 620
local TOUCH_WIDTH = 680
local OFFER_HEIGHT = 84
local REROLL_HEIGHT = 36
-- Three lines of reroll odds.
local ODDS_HEIGHT = 48
-- How far the title plaque sticks out above the panel (Ui.menu).
local PLAQUE = 17

local ShopMenu = {}

-- Opened; a buy or reroll sent; a buy or reroll refused for lack of coins.
export type ShopEvent = "Open" | "Buy" | "Reroll" | "Refused"
type Listener = (at: BasePart, event: ShopEvent) -> ()

local gui: ScreenGui? = nil
-- Moves the panel to its spot (set by start).
local placePanel: () -> () = function() end
-- The stall marker the menu was opened at.
local stall: BasePart? = nil
local listeners: { Listener } = {}

local function emit(event: ShopEvent)
	local at = stall
	if at then
		for _, listener in listeners do
			listener(at, event)
		end
	end
end

-- The lines under an offer's name: what it is (a form the player hasn't unlocked says it's a preview for this run),
-- and its price.
local function describe(id: string, unlocks: { string }): (string, string)
	local preview = if UnlockRules.has(unlocks, id) then "" else "PREVIEW, this run · "
	local defense = Config.DEFENSES[id]
	if defense then
		return `{preview}{defense.family} · {table.concat(defense.surfaces, "/")}`,
			`Buy {defense.price} · place {defense.cost}`
	end
	local weapon = Config.WEAPONS[id]
	return `{preview}Weapon · {WeaponRules.framework(weapon).displayName}`, `Buy {weapon.price} · replaces yours`
end

-- Calls `listener` with the stall marker and each ShopEvent there; returns a function that stops it.
function ShopMenu.onEvent(listener: Listener): () -> ()
	table.insert(listeners, listener)
	return function()
		local index = table.find(listeners, listener)
		if index then
			table.remove(listeners, index)
		end
	end
end

function ShopMenu.isOpen(): boolean
	return gui ~= nil and gui.Enabled
end

function ShopMenu.close()
	if gui then
		gui.Enabled = false
	end
	stall = nil
	CameraController.setMenuOpen("Shop", false)
end

-- Opens the menu at stall marker `at`, closing the loadout menu.
function ShopMenu.open(at: BasePart)
	if not gui then
		return
	end
	stall = at
	LoadoutMenu.setOpen(false)
	gui.Enabled = true
	placePanel()
	OfferCard.report("ShopOpened")
	CameraController.setMenuOpen("Shop", true)
	emit("Open")
end

-- Builds the menu, closed. Call once.
function ShopMenu.start()
	local player = Players.LocalPlayer
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
	local buyOffer = Remotes.get("RequestBuyOffer")
	local reroll = Remotes.get("RequestRerollShop")
	local robuxReroll = Remotes.get("RequestRobuxReroll")

	local screen = Ui.screen("ShopMenu", 5)
	screen.Enabled = false

	local panel = Ui.menu(screen, "Shop", "SHOP")
	panel.AnchorPoint = Vector2.new(0.5, 0)
	panel.Position = UDim2.fromScale(0.5, 0)
	local panelScale = Ui.legacyScaled(panel)

	-- Centered in the space under the HUD's top stack (MatchHud.bottom), clear of its wave info, coins, score and
	-- Ready button; it only covers them when the screen is too short to fit both.
	local function place()
		local s = panelScale.Scale
		local height = screen.AbsoluteSize.Y
		local top = math.max(MatchHud.bottom() - screen.AbsolutePosition.Y, 0) + (PLAQUE + Ui.MARGIN) * s
		local room = height - Ui.MARGIN * s - top
		local y = top + math.max(room - panel.AbsoluteSize.Y, 0) / 2
		y = math.max(math.min(y, height - Ui.MARGIN * s - panel.AbsoluteSize.Y), (PLAQUE + Ui.MARGIN) * s)
		panel.Position = UDim2.new(0.5, 0, 0, math.floor(y))
	end
	placePanel = place

	local coinsTag = Icons.tag(panel, "Coins")
	coinsTag.frame.AnchorPoint = Vector2.new(0.5, 0)
	coinsTag.frame.Position = UDim2.new(0.5, 0, 0, 38)
	coinsTag.label.TextColor3 = COLOR.Coin
	local oddsLabel = Ui.line(panel, "Odds", 0, ODDS_HEIGHT, nil, "Small")

	local close = Ui.closeButton(panel)
	close.Activated:Connect(ShopMenu.close)

	-- The offer waiting for a slot to be tapped (all were full), and a slot tapped first.
	local pending: { index: number, id: string }? = nil
	local picked: number? = nil

	local function deny(text: string)
		Ui.toast(text)
		Sounds.play("PlaceDenied")
	end

	local offerItems: { LoadoutBar.Item } = {}
	local bar: LoadoutBar.Bar

	-- Buys offer `index` (item `id`) into trap slot `slot` (ignored for a weapon), or says why not.
	local function buy(index: number, id: string, slot: number)
		pending, picked = nil, nil
		local attributes = player:GetAttributes()
		local slots = LoadoutRules.readSlots(attributes)
		local weapon = WeaponRules.toWeapon(attributes[WeaponRules.ATTR.Weapon])
		local coins = attributes[BuildRules.ATTR.Coins] :: number? or 0
		local problem = ShopRules.buyProblem(id, slots, weapon, slot, coins)
		if problem == "TooPoor" then
			deny(`Not enough coins · need {ShopRules.price(id)}`)
			emit("Refused")
			OfferCard.report("ShortCoins")
		elseif problem == "BadSlot" then
			deny("Fill your empty slots first")
		elseif problem then
			deny(if problem == "Owned" then "You already have it" else "Already bought")
		else
			buyOffer:FireServer(index, slot)
			Sounds.play("ShopBuy")
			emit("Buy")
			bar.fly(offerItems[index].button, id, if ShopRules.isWeapon(id) then LoadoutBar.WEAPON else slot)
		end
	end

	bar = LoadoutBar.new(panel, function(slot)
		if slot == LoadoutBar.WEAPON then
			deny("A bought weapon replaces this one")
			return
		end
		local slots = LoadoutRules.readSlots(player:GetAttributes())
		if pending then
			buy(pending.index, pending.id, slot)
		elseif ShopRules.emptySlot(slots) and slots[slot] then
			deny("Fill your empty slots first")
		else
			picked = if picked == slot then nil else slot
		end
	end)

	for index = 1, Config.SHOP_OFFERS do
		local item = LoadoutBar.item(panel, `Offer{index}`)
		item.button.Activated:Connect(function()
			local attributes = player:GetAttributes()
			local id = ShopRules.readOffers(attributes)[index]
			if not id then
				deny("Already bought")
				return
			end
			if pending and pending.index == index then
				pending = nil
				return
			end
			local slots = LoadoutRules.readSlots(attributes)
			local slot = picked or ShopRules.emptySlot(slots)
			if slot or ShopRules.isWeapon(id) then
				buy(index, id, slot or 1)
				return
			end
			-- All slots full: refuse now if it can't be bought into any of them, else wait for a slot tap.
			local weapon = WeaponRules.toWeapon(attributes[WeaponRules.ATTR.Weapon])
			local coins = attributes[BuildRules.ATTR.Coins] :: number? or 0
			if ShopRules.buyProblem(id, slots, weapon, 1, coins) then
				buy(index, id, 1)
			else
				pending = { index = index, id = id }
			end
		end)
		offerItems[index] = item
	end

	local rerollButton = Ui.button(panel, "Reroll")
	rerollButton.Activated:Connect(function()
		local rerolls = player:GetAttribute(ShopRules.ATTR.Rerolls) :: number? or 0
		local cost = ShopRules.rerollCost(rerolls)
		local coins = player:GetAttribute(BuildRules.ATTR.Coins) :: number? or 0
		if not cost and player:GetAttribute(ShopRules.ATTR.PaidRandom) == true then
			local problem = Products.unavailable("Product", "ShopReroll")
			if problem then
				deny(problem)
			else
				robuxReroll:FireServer()
			end
			return
		end
		if not cost then
			deny("No rerolls left this wave")
		elseif coins < cost then
			deny(`Not enough coins · need {cost}`)
			emit("Refused")
			OfferCard.report("ShortCoins")
		else
			pending = nil
			reroll:FireServer()
			emit("Reroll")
		end
	end)

	Ui.onLayout(function(touch)
		local width = if touch then TOUCH_WIDTH else WIDTH
		-- The round X sits over the corner on touch screens, so the lines start higher.
		local y = if touch then 30 else 40
		coinsTag.frame.Position = UDim2.new(0.5, 0, 0, y - 2)
		y += 24
		for index, item in offerItems do
			Ui.placeInRow(item.button, width, index, Config.SHOP_OFFERS, y, OFFER_HEIGHT)
		end
		y += OFFER_HEIGHT + 8
		local rerollHeight = Ui.tap(REROLL_HEIGHT)
		Ui.placeInRow(rerollButton, width, 1, 1, y, rerollHeight)
		y += rerollHeight + 4
		oddsLabel.Position = UDim2.fromOffset(Ui.PAD, y)
		y += ODDS_HEIGHT + 4
		y += bar.layout(width, y)
		panel.Size = UDim2.fromOffset(width, y + Ui.PAD)
	end)

	screen.Parent = player:WaitForChild("PlayerGui")
	gui = screen

	RunService.Heartbeat:Connect(function()
		if not screen.Enabled then
			pending, picked = nil, nil
			return
		end
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local near = stall ~= nil
			and root ~= nil
			and root:IsA("BasePart")
			and (root.Position - stall.Position).Magnitude <= Config.SHOP_RANGE
		local alive = humanoid ~= nil and humanoid.Health > 0
		local phase = state:GetAttribute(MatchRules.ATTR.Phase)
		local building = phase == "Build" and player:GetAttribute(MatchRules.ATTR.InMatch) == true
		if not near or not alive or not building or LoadoutMenu.isOpen() then
			ShopMenu.close()
			if phase == "Combat" and alive then
				Ui.toast("Shop closed · the wave started")
			end
			return
		end

		local attributes = player:GetAttributes()
		local coins = attributes[BuildRules.ATTR.Coins] :: number? or 0
		local weapon = WeaponRules.toWeapon(attributes[WeaponRules.ATTR.Weapon])
		local slots = LoadoutRules.readSlots(attributes)
		local offers = ShopRules.readOffers(attributes)
		local unlocks = UnlockRules.decode(attributes[UnlockRules.ATTR.Unlocks])
		local empty = ShopRules.emptySlot(slots)
		if picked and empty and slots[picked] then
			picked = nil
		end
		if pending and (offers[pending.index] ~= pending.id or empty) then
			pending = nil
		end
		coinsTag.set("Coin", `You have {coins}`)
		place()

		for index, item in offerItems do
			local id = offers[index]
			if not id then
				item.set("", "Bought", nil, false, false)
				continue
			end
			local problem = ShopRules.buyProblem(id, slots, weapon, picked or empty or 1, coins)
			local owned = problem == "Owned"
			local what, price = describe(id, unlocks)
			local usable = not owned and problem ~= "TooPoor"
			item.set(
				id,
				if owned then "You have it" else what,
				price,
				usable,
				pending ~= nil and pending.index == index
			)
		end

		local wiggle: { [number]: boolean } = {}
		for index = 1, Config.LOADOUT_SLOTS do
			wiggle[index] = pending ~= nil
		end
		local status, warn = "Tap an item to add it to your loadout", false
		if pending then
			status, warn = `Pick a slot to replace with {ShopRules.displayName(pending.id)}`, true
		elseif picked then
			status = if slots[picked]
				then `A bought trap replaces slot {picked}`
				else `A bought trap goes in slot {picked}`
		elseif not empty then
			status = "All slots full · a bought trap replaces one you pick"
		end
		bar.update({
			weapon = weapon,
			slots = slots,
			status = status,
			warn = warn,
			starterNote = "starter · swap with C",
			shopNote = "from the shop",
			wiggle = wiggle,
			picked = picked,
		})

		local cost = ShopRules.rerollCost(attributes[ShopRules.ATTR.Rerolls] :: number? or 0)
		local robux = cost == nil and attributes[ShopRules.ATTR.PaidRandom] == true
		rerollButton.Text = if cost
			then `Reroll offers · {cost}`
			elseif robux then `Reroll offers · {Products.priceText("Product", "ShopReroll")}`
			else "No rerolls left this wave"
		local canReroll = robux or (cost ~= nil and coins >= cost)
		Ui.paint(rerollButton, if robux then COLOR.Robux elseif canReroll then COLOR.Blue else COLOR.Off, canReroll)

		-- The odds of what a reroll brings, shown before buying one (required for the Robux reroll): items with the
		-- same chance grouped, highest first.
		local byChance: { [number]: { string } } = {}
		local chances: { number } = {}
		if cost or robux then
			local current = {}
			for _, id in offers do
				table.insert(current, id)
			end
			for _, entry in ShopRules.rerollOdds(ShopRules.owned(slots, weapon), current, unlocks, Config.SHOP_OFFERS) do
				local percent = math.floor(entry.chance * 100 + 0.5)
				if entry.chance > 0 then
					if not byChance[percent] then
						byChance[percent] = {}
						table.insert(chances, percent)
					end
					table.insert(byChance[percent], ShopRules.displayName(entry.id))
				end
			end
		end
		table.sort(chances, function(a, b)
			return a > b
		end)
		local odds = {}
		for _, percent in chances do
			table.insert(odds, `{percent}% each: {table.concat(byChance[percent], ", ")}`)
		end
		oddsLabel.Text = if not (cost or robux)
			then ""
			elseif #odds > 0 then `Reroll odds per item · {table.concat(odds, " · ")}`
			else "Reroll odds: nothing left to offer"
	end)
end

return ShopMenu

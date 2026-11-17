--!strict
-- A small panel on the right edge, under the top right buttons, showing this build phase's shop offers
-- (ShopRules.readOffers) so a player knows what's on sale before walking to a stall: each one's picture, its coin
-- price, an eye on a trap rental they don't own (a good shows its icon). Only shown, never pressed; it leaves
-- touches through. A glowing dot on its corner while an offer is badged (OfferBadge): the stall's Robux tab has
-- something for the player. Hidden outside the build phase, under any menu, once nothing's left (no offers and no
-- badge), and in the Practice Yard (no shop there; user 2026-11-16).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CameraController = require(ReplicatedStorage.Shared.CameraController)
local Config = require(ReplicatedStorage.Shared.Config)
local FormTile = require(ReplicatedStorage.Shared.FormTile)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local OfferBadge = require(script.Parent.OfferBadge)
local PracticeRules = require(ReplicatedStorage.Shared.PracticeRules)
local ShopRules = require(ReplicatedStorage.Shared.ShopRules)
local Ui = require(ReplicatedStorage.Shared.Ui)
local UnlockRules = require(ReplicatedStorage.Shared.UnlockRules)

local TILE = 54
local TILE_GAP = 4
local TITLE_HEIGHT = 20

local ShopPreview = {}

-- Builds the panel. Call once.
function ShopPreview.start()
	local player = Players.LocalPlayer
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
	local gui = Ui.screen("ShopPreview")
	gui.Enabled = false

	local width = 2 * Ui.PAD + Config.SHOP_OFFERS * TILE + (Config.SHOP_OFFERS - 1) * TILE_GAP
	local height = 2 * Ui.PAD + TITLE_HEIGHT + TILE
	local spot = Instance.new("Frame")
	spot.Name = "Spot"
	spot.BackgroundTransparency = 1
	spot.AnchorPoint = Vector2.new(1, 0)
	spot.Size = UDim2.fromOffset(width, height)
	spot.Parent = gui
	Ui.scaled(spot)
	local panel = Ui.panel(spot, "Offers")
	panel.Size = UDim2.fromOffset(width, height)
	local title = Ui.label(panel, "Title", "In the shop", "Small")
	title.Position = UDim2.fromOffset(Ui.PAD, Ui.PAD)
	title.Size = UDim2.fromOffset(width - 2 * Ui.PAD, TITLE_HEIGHT)
	local tiles: { FormTile.Tile } = {}
	for index = 1, Config.SHOP_OFFERS do
		local tile = FormTile.new(panel, `Offer{index}`)
		tile.button.Position = UDim2.fromOffset(Ui.PAD + (index - 1) * (TILE + TILE_GAP), Ui.PAD + TITLE_HEIGHT)
		tile.button.Size = UDim2.fromOffset(TILE, TILE)
		tile.button.Active = false
		tile.button.Interactable = false
		tiles[index] = tile
	end
	local dot = Ui.dot(panel)
	gui.Parent = player:WaitForChild("PlayerGui")

	RunService.Heartbeat:Connect(function()
		local attributes = player:GetAttributes()
		local offers = ShopRules.readOffers(attributes)
		local badged = OfferBadge.showing() ~= nil
		gui.Enabled = (next(offers) ~= nil or badged)
			and MatchRules.isBuildTime(state:GetAttribute(MatchRules.ATTR.Phase))
			and attributes[MatchRules.ATTR.InMatch] == true
			and state:GetAttribute(PracticeRules.ATTR.Practice) ~= true
			and not CameraController.isAnyMenuOpen()
		if not gui.Enabled then
			return
		end
		dot.Visible = badged
		spot.Position = UDim2.new(1, -Ui.MARGIN, 0, Ui.topRightBottom())
		local unlocks = UnlockRules.decode(attributes[UnlockRules.ATTR.Unlocks])
		local patches = state:GetAttribute(ShopRules.ATTR.Patches) :: number? or 0
		local free = state:GetAttribute(ShopRules.ATTR.Free) == true
		for index, tile in tiles do
			local offer = offers[index]
			tile.set(offer, {
				preview = offer ~= nil and not ShopRules.isGood(offer) and not UnlockRules.has(unlocks, offer),
				price = if offer
					then { icon = "Coin", text = tostring(ShopRules.price(offer, patches, free)) }
					else nil,
				faded = offer == nil,
				level = false,
				empty = "",
			})
		end
	end)
end

return ShopPreview

--!strict
-- The lobby's camera and training yard on this client (TrainingService sets the LocalPlayer's Training attribute while
-- they stand in it). The cursor locks everywhere in the lobby, as in a match (Ctrl frees it; free while a lobby menu is
-- open, `menuOpen`). In the yard the crosshair, aiming and attacks (WeaponController, WeaponAnimator) are on and a WEAPON YARD panel under the top right bar shows the held weapon's
-- readout (RangeRules.weaponAttr: damage, hits, DPS) with Reset (RequestRangeReset) and the cursor hint. The
-- match's shoulder camera (CameraController) is on everywhere in the lobby.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CameraController = require(ReplicatedStorage.Shared.CameraController)
local Config = require(ReplicatedStorage.Shared.Config)
local Icons = require(ReplicatedStorage.Shared.Icons)
local RangeRules = require(ReplicatedStorage.Shared.RangeRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Ui = require(ReplicatedStorage.Shared.Ui)
local WeaponAnimator = require(ReplicatedStorage.Shared.WeaponAnimator)
local WeaponController = require(ReplicatedStorage.Shared.WeaponController)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)

local ATTR = "Training" -- TrainingService.ATTR
local WIDTH = 230
local TITLE = 26
local ROW = 24
local HINT = 20

local TrainingController = {}

local function number(value: unknown): number
	return if typeof(value) == "number" then value else 0
end

-- `menuOpen` is true while a lobby menu covers the screen (its cursor stays free).
function TrainingController.start(menuOpen: () -> boolean)
	local player = Players.LocalPlayer
	local function training(): boolean
		return player:GetAttribute(ATTR) == true
	end
	CameraController.start({
		lockable = function()
			return true
		end,
		aimable = training,
		canAim = training,
	})
	WeaponController.start({
		fighting = training,
		blocked = function()
			return CameraController.isAnyMenuOpen()
		end,
		showCrosshair = training,
	})
	WeaponAnimator.start()

	local gui = Ui.screen("Training", 2)
	local panel = Ui.panel(gui, "Panel")
	panel.AnchorPoint = Vector2.new(1, 0)
	panel.Size = UDim2.fromOffset(WIDTH, 2 * Ui.PAD + TITLE + ROW + 2 * Ui.GAP + Ui.TOUCH + HINT)
	panel.Visible = false
	Ui.scaled(panel)
	local function place()
		panel.Position = UDim2.new(1, -Ui.MARGIN, 0, Ui.topRightBottom())
	end
	place()
	Ui.onScale(place)
	local title = Ui.label(panel, "Title", "WEAPON YARD", "Heading")
	title.Position = UDim2.fromOffset(Ui.PAD, Ui.PAD)
	title.Size = UDim2.new(1, -2 * Ui.PAD, 0, TITLE)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextColor3 = Ui.COLOR.Brass
	local readout = Icons.tagList(panel, "Readout", "Body", true)
	readout.frame.Position = UDim2.fromOffset(Ui.PAD, Ui.PAD + TITLE + Ui.GAP)
	readout.frame.Size = UDim2.new(1, -2 * Ui.PAD, 0, ROW)
	local reset = Ui.button(panel, "Reset", "RESET", "Body")
	reset.Position = UDim2.fromOffset(Ui.PAD, Ui.PAD + TITLE + ROW + 2 * Ui.GAP)
	reset.Size = UDim2.new(1, -2 * Ui.PAD, 0, Ui.TOUCH)
	local hint = Ui.label(panel, "CursorHint", nil, "Small")
	hint.Position = UDim2.fromOffset(Ui.PAD, Ui.PAD + TITLE + ROW + 2 * Ui.GAP + Ui.TOUCH)
	hint.Size = UDim2.new(1, -2 * Ui.PAD, 0, HINT)
	hint.TextXAlignment = Enum.TextXAlignment.Left
	hint.TextTransparency = 0.2
	gui.Parent = player:WaitForChild("PlayerGui")

	local requestReset = Remotes.get("RequestRangeReset")
	reset.Activated:Connect(function()
		requestReset:FireServer()
	end)

	local shown = ""
	local covered = false
	RunService.Heartbeat:Connect(function()
		if menuOpen() ~= covered then
			covered = not covered
			CameraController.setMenuOpen("Lobby", covered)
		end
		local on = training()
		panel.Visible = on
		if not on then
			return
		end
		local weapon = WeaponRules.toWeapon(player:GetAttribute(WeaponRules.ATTR.Weapon))
		local stats = weapon and Config.WEAPONS[weapon]
		title.Text = if stats then `WEAPON YARD · {string.upper(stats.displayName)}` else "WEAPON YARD"
		local damage = number(weapon and player:GetAttribute(RangeRules.weaponAttr(weapon, "Damage")))
		local hits = number(weapon and player:GetAttribute(RangeRules.weaponAttr(weapon, "Hits")))
		local dps = number(weapon and player:GetAttribute(RangeRules.weaponAttr(weapon, "Dps")))
		local text = `{damage} {hits} {dps}`
		if text ~= shown then
			shown = text
			readout.set({
				{ icon = "Damage", text = tostring(damage) },
				{ text = `{hits} hits` },
				{ text = `{string.format("%.1f", dps)} DPS` },
			})
		end
		local cursor = CameraController.cursorHint()
		hint.Visible = cursor ~= nil and not Ui.touchOnly()
		hint.Text = cursor or ""
	end)
end

return TrainingController

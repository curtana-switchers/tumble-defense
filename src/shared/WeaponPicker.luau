--!strict
-- Client only, used by both places: a picker panel for the starter weapons. Clicking a weapon asks the server to equip it
-- (RequestEquipWeapon); the highlight follows the server's WeaponRules.ATTR.Weapon.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Config = require(script.Parent.Config)
local LoadoutRules = require(script.Parent.LoadoutRules)
local Remotes = require(script.Parent.Remotes)
local Types = require(script.Parent.Types)
local WeaponRules = require(script.Parent.WeaponRules)

local FONT = Enum.Font.FredokaOne
local BUTTON_HEIGHT = 40
local IDLE_COLOR = Color3.fromRGB(60, 60, 80)

local WeaponPicker = {}

-- Shows the picker while `isVisible()` is true, with `hint` under the title.
function WeaponPicker.start(isVisible: () -> boolean, hint: string)
	local player = Players.LocalPlayer
	local equip = Remotes.get("RequestEquipWeapon")

	local gui = Instance.new("ScreenGui")
	gui.Name = "WeaponPicker"
	gui.ResetOnSpawn = false
	gui.Enabled = false

	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0, 1)
	panel.Position = UDim2.new(0, 16, 1, -16)
	panel.Size = UDim2.fromOffset(200, 64 + #LoadoutRules.STARTER_WEAPONS * (BUTTON_HEIGHT + 6))
	panel.BackgroundColor3 = Color3.fromRGB(30, 30, 45)
	panel.BackgroundTransparency = 0.3
	panel.Parent = gui
	Instance.new("UICorner").Parent = panel

	local function label(text: string, y: number, height: number)
		local title = Instance.new("TextLabel")
		title.BackgroundTransparency = 1
		title.Position = UDim2.fromOffset(8, y)
		title.Size = UDim2.new(1, -16, 0, height)
		title.Font = FONT
		title.TextScaled = true
		title.TextColor3 = Color3.new(1, 1, 1)
		title.Text = text
		title.Parent = panel
	end
	label("WEAPON", 6, 26)
	label(hint, 34, 18)

	local buttons: { [Types.WeaponId]: TextButton } = {}
	for i, weapon in LoadoutRules.STARTER_WEAPONS do
		local stats = Config.WEAPONS[weapon]
		local button = Instance.new("TextButton")
		button.Name = weapon
		button.Position = UDim2.fromOffset(8, 58 + (i - 1) * (BUTTON_HEIGHT + 6))
		button.Size = UDim2.new(1, -16, 0, BUTTON_HEIGHT)
		button.Font = FONT
		button.TextScaled = true
		button.TextColor3 = Color3.new(1, 1, 1)
		button.Text = stats.displayName
		button.Parent = panel
		Instance.new("UICorner").Parent = button
		button.Activated:Connect(function()
			equip:FireServer(weapon)
		end)
		buttons[weapon] = button
	end

	gui.Parent = player:WaitForChild("PlayerGui")

	RunService.Heartbeat:Connect(function()
		gui.Enabled = isVisible()
		if not gui.Enabled then
			return
		end
		local current = player:GetAttribute(WeaponRules.ATTR.Weapon)
		for weapon, button in buttons do
			button.BackgroundColor3 = if weapon == current then Config.WEAPONS[weapon].color else IDLE_COLOR
		end
	end)
end

return WeaponPicker

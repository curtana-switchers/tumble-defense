--!strict
-- A health bar over the enemy under the pointer: the free mouse cursor, else the crosshair at the screen's
-- center (locked mouse, touch). One bar at a time, drawn on top: a Heart, the HP fill (red when low), armor and a
-- Ward shield as a steel stretch after it, and the numbers. It lingers a moment after the pointer leaves, so
-- sweeping past an enemy doesn't flicker it. Enemy registers each body with a reader for its HP.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CameraController = require(ReplicatedStorage.Shared.CameraController)
local Icons = require(ReplicatedStorage.Shared.Icons)
local Ui = require(ReplicatedStorage.Shared.Ui)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)

local COLOR = Ui.COLOR
local ARMOR_COLOR = Color3.fromRGB(170, 180, 195)
local WIDTH, HEIGHT = 130, 20
-- Below this share of max HP the fill turns red.
local LOW_SHARE = 0.3
-- Seconds the bar stays after the pointer leaves its enemy.
local LINGER = 0.6
-- How far the pointer reaches, in studs.
local REACH = 250
-- A little slack around the body, as a share of its radius, so small enemies are easy to point at.
local SLACK = 1.2

export type Read = () -> (number, number, number)
type Entry = { body: BasePart, radius: number, read: Read }

local EnemyHover = {}

local entries: { [BasePart]: Entry } = {}

local gui = Instance.new("BillboardGui")
gui.Name = "EnemyHealth"
gui.Size = UDim2.fromOffset(WIDTH, HEIGHT)
gui.AlwaysOnTop = true
gui.LightInfluence = 0
gui.ResetOnSpawn = false
gui.Enabled = false
local frame = Instance.new("Frame")
frame.Size = UDim2.fromScale(1, 1)
frame.BackgroundColor3 = Color3.fromRGB(30, 22, 16)
frame.BackgroundTransparency = 0.15
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0.5, 0)
corner.Parent = frame
local stroke = Instance.new("UIStroke")
stroke.Color = COLOR.Ink
stroke.Thickness = 2
stroke.Parent = frame
-- The fills sit in a clipped track, so their ends follow the pill's round corners.
local track = Instance.new("CanvasGroup")
track.Size = UDim2.fromScale(1, 1)
track.BackgroundTransparency = 1
local trackCorner = Instance.new("UICorner")
trackCorner.CornerRadius = UDim.new(0.5, 0)
trackCorner.Parent = track
track.Parent = frame
local fill = Instance.new("Frame")
fill.Name = "Hp"
fill.BorderSizePixel = 0
fill.Parent = track
local armorFill = Instance.new("Frame")
armorFill.Name = "Armor"
armorFill.BorderSizePixel = 0
armorFill.BackgroundColor3 = ARMOR_COLOR
armorFill.Parent = track
local label = Instance.new("TextLabel")
label.Size = UDim2.fromScale(1, 1)
label.BackgroundTransparency = 1
label.TextColor3 = Color3.new(1, 1, 1)
label.TextStrokeTransparency = 0
label.Font = Enum.Font.FredokaOne
label.TextSize = 14
label.ZIndex = 2
label.Parent = frame
local heart = Icons.make(frame, "Heart", HEIGHT + 4)
heart.Position = UDim2.new(0, 2, 0.5, 0)
heart.ZIndex = 3
frame.Parent = gui

-- Tracks an enemy's body (its root, at its center) until the returned function is called.
function EnemyHover.track(body: BasePart, radius: number, read: Read): () -> ()
	entries[body] = { body = body, radius = radius, read = read }
	return function()
		entries[body] = nil
	end
end

local function pointerRay(): Ray
	local camera = workspace.CurrentCamera
	if not Ui.touchOnly() and not CameraController.isMouseLocked() then
		local at = UserInputService:GetMouseLocation()
		return camera:ViewportPointToRay(at.X, at.Y)
	end
	return camera:ViewportPointToRay(camera.ViewportSize.X / 2, camera.ViewportSize.Y / 2)
end

local shown: Entry? = nil
local leftAt = 0

local function draw(entry: Entry)
	local hp, maxHp, armor = entry.read()
	local total = math.max(maxHp, hp + armor, 1)
	local hpShare = math.clamp(hp / total, 0, 1)
	fill.Size = UDim2.fromScale(hpShare, 1)
	fill.BackgroundColor3 = if hp / math.max(maxHp, 1) < LOW_SHARE then COLOR.Low else COLOR.Health
	armorFill.Position = UDim2.fromScale(hpShare, 0)
	armorFill.Size = UDim2.fromScale(math.clamp(armor / total, 0, 1 - hpShare), 1)
	armorFill.Visible = armor > 0
	local text = `{math.ceil(hp)} / {math.ceil(maxHp)}`
	label.Text = if armor > 0 then `{text}  +{math.ceil(armor)}` else text
	gui.Adornee = entry.body
	gui.StudsOffsetWorldSpace = Vector3.new(0, entry.radius + 1.5, 0)
	-- Above the status tags (22 px tall, centered on that same point).
	gui.SizeOffset = Vector2.new(0, (11 + 4 + HEIGHT / 2) / HEIGHT)
end

RunService.RenderStepped:Connect(function()
	local ray = pointerRay()
	local direction = ray.Direction.Unit
	local best: Entry? = nil
	local bestDistance = REACH
	for body, entry in entries do
		if not body.Parent then
			continue
		end
		local distance = WeaponRules.raySphere(ray.Origin, direction, body.Position, entry.radius * SLACK)
		if distance and distance < bestDistance then
			best, bestDistance = entry, distance
		end
	end
	local now = os.clock()
	if best then
		shown, leftAt = best, now
	elseif shown and (now - leftAt > LINGER or not entries[shown.body]) then
		shown = nil
	end
	if shown and entries[shown.body] and select(1, shown.read()) > 0 then
		draw(shown)
		gui.Enabled = true
	else
		shown = nil
		gui.Enabled = false
	end
end)

gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

return EnemyHover

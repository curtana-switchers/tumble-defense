--!strict
-- Lobby: the daily box's button in the top right bar (user 2026-11-15; DailyBoxRules, BoxMenu), beside the
-- playtime gift. While a box of the player's is ready (the free one, or a VIP's VIP chest) its glowing dot shows and
-- the gold arrow stands over that chest (LobbyGuide.setChest) and a tap sends it there (pointAt); otherwise it shows the time to the next box
-- ("5h") and a tap says when. Resting the mouse on it or holding it explains the box.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BoxMenu = require(script.Parent.BoxMenu)
local DailyBoxRules = require(ReplicatedStorage.Shared.DailyBoxRules)
local IconTips = require(ReplicatedStorage.Shared.IconTips)
local Icons = require(ReplicatedStorage.Shared.Icons)
local LobbyGuide = require(script.Parent.LobbyGuide)
local Ui = require(ReplicatedStorage.Shared.Ui)

local COLOR = Ui.COLOR
local ICON = 26
local TIME_HEIGHT = 16
local UPDATE_EVERY = 0.5

local BoxChip = {}

-- The chest model for box `box`, if it has streamed in.
local function chestOf(box: string): BasePart?
	for _, tagged in CollectionService:GetTagged("DailyChest") do
		if tagged:IsA("Model") and tagged:GetAttribute("Box") == box and tagged.PrimaryPart then
			return tagged.PrimaryPart
		end
	end
	return nil
end

-- The box ready for the local player now ("Free", then "Vip"), or nil.
local function readyBox(): DailyBoxRules.Box?
	local state, today, vip = BoxMenu.state()
	if not state then
		return nil
	elseif DailyBoxRules.ready(state, "Free", today) then
		return "Free"
	elseif vip and DailyBoxRules.ready(state, "Vip", today) then
		return "Vip"
	end
	return nil
end

function BoxChip.start()
	local chip = Ui.button(Ui.topRight(), "DailyBox")
	chip.Size = UDim2.fromOffset(Ui.TOUCH, Ui.TOUCH)
	chip.LayoutOrder = 4
	local padding = chip:FindFirstChildOfClass("UIPadding")
	if padding then
		padding:Destroy()
	end
	local icon = Icons.make(chip, "DailyBox", ICON)
	local time = Ui.label(chip, "Time", "", "Small")
	time.AnchorPoint = Vector2.new(0.5, 1)
	time.Position = UDim2.new(0.5, 0, 1, -1)
	time.Size = UDim2.new(1, 0, 0, TIME_HEIGHT)
	local dot = Ui.dot(chip)

	local function update()
		local state = BoxMenu.state()
		chip.Visible = state ~= nil
		local ready = readyBox()
		LobbyGuide.setChest(if ready then chestOf(ready) else nil)
		dot.Visible = ready ~= nil
		time.Visible = ready == nil
		local left = DailyBoxRules.secondsLeft(math.floor(workspace:GetServerTimeNow()))
		local hours = math.ceil(left / 3600)
		time.Text = if left >= 3600 then `{hours}h` else BoxMenu.timeText(left)
		icon.Position = if ready then UDim2.fromScale(0.5, 0.5) else UDim2.new(0.5, 0, 0.5, -TIME_HEIGHT / 2 + 2)
		Ui.paint(chip, if ready then COLOR.Good else nil)
	end
	update()
	local since = 0
	RunService.Heartbeat:Connect(function(dt)
		since += dt
		if since >= UPDATE_EVERY then
			since = 0
			update()
		end
	end)

	chip.Activated:Connect(function()
		if IconTips.wasHold() then
			return
		end
		local ready = readyBox()
		local chest = ready and chestOf(ready)
		if ready and chest then
			LobbyGuide.pointAt(chest)
			Ui.toast(
				if ready == "Vip" then "Your VIP chest waits in the VIP lounge" else "Your daily box is ready!",
				COLOR.Good
			)
		elseif ready then
			Ui.toast("Your daily box is ready!", COLOR.Good)
		else
			local left = DailyBoxRules.secondsLeft(math.floor(workspace:GetServerTimeNow()))
			Ui.toast(`Next daily box in {BoxMenu.timeText(left)}`, COLOR.Blue)
		end
	end)

	IconTips.hold(chip, function()
		return {
			icon = "DailyBox",
			title = "Daily Box",
			lines = {
				{
					text = "A free box every day at the chest in the hub: a potion, a kit, XP Boost, a cosmetic piece or Cogs.",
				},
				{ text = "VIPs open a second one in the VIP lounge.", color = COLOR.Vip },
				{ text = "Tap: an arrow to your box when it's ready.", color = COLOR.Build },
			},
		}
	end, true)
end

return BoxChip

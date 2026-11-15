--!strict
-- Client only, used by both places: the playtime gift (user 2026-11-15; PlaytimeRules, Common.Playtime), a square
-- button in the top right bar with a gift icon over the time to the next gift ("4m", "40s"). A gift that is ready
-- lights its glowing dot (the count under the icon when more than one) and a tap claims it (RequestClaimPlaytime),
-- toasting what it paid; before that a tap says when the next one comes. Resting the mouse on it or holding it
-- shows how gifts work (IconTips). Reports the player's input (RequestPlaytimeActive, at most every
-- PlaytimeRules.ACTIVE_EVERY seconds) so idle time doesn't count. `setHidden` hides it (the tutorial).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local AchievementToasts = require(script.Parent.AchievementToasts)
local Config = require(script.Parent.Config)
local IconTips = require(script.Parent.IconTips)
local Icons = require(script.Parent.Icons)
local PlaytimeRules = require(script.Parent.PlaytimeRules)
local Remotes = require(script.Parent.Remotes)
local Ui = require(script.Parent.Ui)

local ATTR = PlaytimeRules.ATTR
local COLOR = Ui.COLOR
local ICON = 26
local TIME_HEIGHT = 16
-- Seconds between label updates.
local UPDATE_EVERY = 0.25

local PlaytimeChip = {}

local button: TextButton? = nil
local hidden = false

-- "4m" (whole minutes, rounded up) or "40s" under a minute.
local function short(seconds: number): string
	return if seconds >= 60 then `{math.ceil(seconds / 60)}m` else `{math.ceil(seconds)}s`
end

-- "4 min" or "40 s".
local function long(seconds: number): string
	return if seconds >= 60 then `{math.ceil(seconds / 60)} min` else `{math.ceil(seconds)} s`
end

function PlaytimeChip.setHidden(hide: boolean)
	hidden = hide
	if button then
		button.Visible = not hide and Players.LocalPlayer:GetAttribute(ATTR.Playtime) ~= nil
	end
end

function PlaytimeChip.start()
	local player = Players.LocalPlayer
	local claimRemote = Remotes.get("RequestClaimPlaytime")
	local activeRemote = Remotes.get("RequestPlaytimeActive")

	local chip = Ui.button(Ui.topRight(), "Playtime")
	chip.Size = UDim2.fromOffset(Ui.TOUCH, Ui.TOUCH)
	chip.LayoutOrder = 5
	chip.Visible = false
	local padding = chip:FindFirstChildOfClass("UIPadding")
	if padding then
		padding:Destroy()
	end
	local icon = Icons.make(chip, "Gift", ICON)
	local time = Ui.label(chip, "Time", "", "Small")
	time.AnchorPoint = Vector2.new(0.5, 1)
	time.Position = UDim2.new(0.5, 0, 1, -1)
	time.Size = UDim2.new(1, 0, 0, TIME_HEIGHT)
	local dot = Ui.dot(chip)
	button = chip

	local function view(): PlaytimeRules.View?
		return PlaytimeRules.decode(player:GetAttribute(ATTR.Playtime))
	end

	local function update()
		local current = view()
		chip.Visible = current ~= nil and not hidden
		if not current then
			return
		end
		local ready = current.ready
		dot.Visible = ready > 0
		time.Visible = ready ~= 1
		time.Text = if ready > 1 then `x{ready}` else short(PlaytimeRules.leftAt(current, workspace:GetServerTimeNow()))
		time.TextColor3 = if ready > 1 then COLOR.Coin else COLOR.Cream
		-- Centred alone while one gift waits, else up over the time.
		icon.Position = if ready == 1 then UDim2.fromScale(0.5, 0.5) else UDim2.new(0.5, 0, 0.5, -TIME_HEIGHT / 2 + 2)
		Ui.paint(chip, if ready > 0 then COLOR.Good else nil)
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
	player:GetAttributeChangedSignal(ATTR.Playtime):Connect(update)

	chip.Activated:Connect(function()
		if IconTips.wasHold() then
			return
		end
		local current = view()
		if not current then
			return
		end
		if current.ready > 0 then
			claimRemote:FireServer()
		else
			Ui.toast(`Next gift in {long(PlaytimeRules.leftAt(current, workspace:GetServerTimeNow()))}`, COLOR.Blue)
		end
	end)

	IconTips.hold(chip, function()
		local steps = {}
		for _, at in Config.PLAYTIME.steps do
			table.insert(steps, tostring(at // 60))
		end
		local current = view()
		local lines: { { text: string, color: Color3? } } = {
			{
				text = `A gift for playing: at {table.concat(steps, ", ")} min, then every {Config.PLAYTIME.every // 60} min. Tap to open one.`,
			},
			{ text = "Idle time doesn't count.", color = COLOR.Build },
		}
		if current and current.ready == 0 then
			table.insert(lines, 1, {
				text = `Next gift in {long(PlaytimeRules.leftAt(current, workspace:GetServerTimeNow()))}`,
				color = COLOR.Coin,
			})
		end
		return { icon = "Gift", title = "Playtime Gift", lines = lines }
	end, true)

	-- A toast for each gift claimed (not the value the profile loads with).
	local lastGift = PlaytimeRules.decodeGift(player:GetAttribute(ATTR.PlaytimeGift))
	player:GetAttributeChangedSignal(ATTR.PlaytimeGift):Connect(function()
		local n, gift = PlaytimeRules.decodeGift(player:GetAttribute(ATTR.PlaytimeGift))
		if n and gift and n ~= lastGift then
			AchievementToasts.push(`Playtime gift: {PlaytimeRules.describe(gift)}`, COLOR.Good, "GoalDone")
		end
		lastGift = n
	end)

	-- Input keeps playtime counting: at most one report every ACTIVE_EVERY seconds.
	local sentAt = -math.huge
	local function report()
		local now = os.clock()
		if now - sentAt >= PlaytimeRules.ACTIVE_EVERY then
			sentAt = now
			activeRemote:FireServer()
		end
	end
	UserInputService.InputBegan:Connect(report)
	UserInputService.InputChanged:Connect(function(input)
		local kind = input.UserInputType
		if
			kind == Enum.UserInputType.MouseMovement
			or kind == Enum.UserInputType.MouseWheel
			or kind == Enum.UserInputType.Touch
			-- A stick or trigger pushed well past rest: a drifting stick isn't someone playing.
			or (kind == Enum.UserInputType.Gamepad1 and input.Position.Magnitude > 0.5)
		then
			report()
		end
	end)
	report()
end

return PlaytimeChip

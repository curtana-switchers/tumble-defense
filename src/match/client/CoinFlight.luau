--!strict
-- Coins fly from every enemy that pops on this client (EnemyPops) into the HUD's purse (MatchHud's Purse, onto its
-- CoinIcon), which pulses as each lands. At most FLIGHT.most in the air (fewer in low detail, Detail), none while the
-- purse is hidden or the enemy is off-screen. Started for every match, the tutorial too.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Detail = require(ReplicatedStorage.Shared.Detail)
local EnemyPops = require(script.Parent.EnemyPops)
local Icons = require(ReplicatedStorage.Shared.Icons)
local Ui = require(ReplicatedStorage.Shared.Ui)

-- How many coins per pop, their size (panel pixels), flight time, the gap between them, at most this many in the air;
-- low detail's count and most.
local FLIGHT = { count = 3, size = 22, time = 0.5, stagger = 0.07, most = 18, lowCount = 1, lowMost = 6 }
local FLY = TweenInfo.new(FLIGHT.time, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local PURSE_PULSE = TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local PURSE_GROW = 1.2

local CoinFlight = {}

function CoinFlight.start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	local screen = Ui.screen("CoinFlight", 5)
	-- Viewport pixels, as WorldToViewportPoint gives them.
	screen.ScreenInsets = Enum.ScreenInsets.None
	screen.IgnoreGuiInset = true
	screen.Parent = playerGui

	local flying = 0
	local function pulse(purse: GuiObject)
		local found = purse:FindFirstChild("CoinPulse")
		local scale: UIScale
		if found and found:IsA("UIScale") then
			scale = found
		else
			scale = Instance.new("UIScale")
			scale.Name = "CoinPulse"
			scale.Parent = purse
		end
		scale.Scale = PURSE_GROW
		TweenService:Create(scale, PURSE_PULSE, { Scale = 1 }):Play()
	end

	EnemyPops.listen(function(center)
		local camera = workspace.CurrentCamera
		local purse = playerGui:FindFirstChild("Purse", true)
		if not camera or not purse or not purse:IsA("GuiObject") or not purse.Visible then
			return
		end
		local hud = purse:FindFirstAncestorWhichIsA("ScreenGui")
		if hud and not hud.Enabled then
			return
		end
		local from, inFront = camera:WorldToViewportPoint(center)
		if not inFront then
			return
		end
		local low = Detail.low()
		local count, most = if low then FLIGHT.lowCount else FLIGHT.count, if low then FLIGHT.lowMost else FLIGHT.most
		-- Onto the purse's coin icon (else its left end).
		local icon = purse:FindFirstChild("CoinIcon")
		local into: GuiObject = if icon and icon:IsA("GuiObject") then icon else purse
		local goal = into.AbsolutePosition
			- screen.AbsolutePosition
			+ Vector2.new(math.min(into.AbsoluteSize.X, into.AbsoluteSize.Y) / 2, into.AbsoluteSize.Y / 2)
		for i = 1, count do
			if flying >= most then
				return
			end
			flying += 1
			task.delay((i - 1) * FLIGHT.stagger, function()
				local size = FLIGHT.size * Ui.scale()
				local coin = Icons.make(screen, "Coin", size)
				coin.Name = "FlyingCoin"
				coin.AnchorPoint = Vector2.new(0.5, 0.5)
				local spread = (i - (count + 1) / 2) * size
				coin.Position = UDim2.fromOffset(from.X + spread, from.Y)
				local tween = TweenService:Create(coin, FLY, { Position = UDim2.fromOffset(goal.X, goal.Y) })
				tween.Completed:Once(function()
					coin:Destroy()
					flying -= 1
					pulse(purse)
				end)
				tween:Play()
			end)
		end
	end)
end

return CoinFlight

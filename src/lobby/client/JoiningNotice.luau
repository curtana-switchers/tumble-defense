--!strict
-- A big "Joining match..." line in the middle of the screen while this player's match teleport is under way
-- (QueueService sets the JoiningMatch attribute), so the second or more before it lands reads as loading, not a
-- hang (playtest 2026-11-05); "Off to the Practice Yard..." for its elevator (PracticeDoor's JoiningPractice). Gone if
-- the teleport fails.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local PracticeRules = require(ReplicatedStorage.Shared.PracticeRules)
local Ui = require(ReplicatedStorage.Shared.Ui)

local ATTR = "JoiningMatch" -- QueueService.JOINING_ATTR
local PRACTICE_ATTR = PracticeRules.ATTR.Joining
local WIDTH = 520
local HEIGHT = 64
-- Seconds per added dot.
local DOT_EVERY = 0.4

local JoiningNotice = {}

function JoiningNotice.start()
	local player = Players.LocalPlayer
	-- Over every menu and the HUD.
	local gui = Ui.screen("JoiningNotice", 50)
	local label = Ui.label(gui, "Joining", "Joining match", "Hero")
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromOffset(WIDTH, HEIGHT)
	label.TextColor3 = Ui.COLOR.Cream
	label.TextStrokeTransparency = 0.2
	label.Visible = false
	Ui.scaled(label)
	gui.Parent = player:WaitForChild("PlayerGui")

	local since = 0
	RunService.Heartbeat:Connect(function()
		local practice = player:GetAttribute(PRACTICE_ATTR) == true
		local on = practice or player:GetAttribute(ATTR) == true
		if on and not label.Visible then
			since = os.clock()
		end
		label.Visible = on
		if on then
			local dots = math.floor((os.clock() - since) / DOT_EVERY) % 4
			label.Text = (if practice then "Off to the Practice Yard" else "Joining match") .. string.rep(".", dots)
		end
	end)
end

return JoiningNotice

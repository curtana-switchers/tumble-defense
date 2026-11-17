--!strict
-- Client only, both places: the FPS readout (the Fps setting, test builds; user 2026-11-16, so testers can report how
-- a phone runs). One small line in the screen's bottom right corner (under the jump button, clear of the HUD; text
-- takes no touches): frames a second (green, yellow under
-- GOOD, red under POOR), ping, the client's memory, live enemies (in a match) and whether low detail (Detail) is on.
-- Updated every UPDATE seconds.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")

local Config = require(ReplicatedStorage.Shared.Config)
local Detail = require(ReplicatedStorage.Shared.Detail)
local PlayerSettings = require(ReplicatedStorage.Shared.PlayerSettings)
local Ui = require(ReplicatedStorage.Shared.Ui)

local UPDATE = 0.5
local GOOD = 50
local POOR = 30
local WIDTH = 300
local HEIGHT = 16
local GAP = 4

local FpsReadout = {}

function FpsReadout.start()
	if not Config.TEST_BUILD then
		return
	end
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "FpsReadout"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.DisplayOrder = 30
	gui.Enabled = false
	local label = Ui.label(gui, "Line", "", "Small")
	label.TextSize = 13
	label.RichText = true
	label.TextXAlignment = Enum.TextXAlignment.Right
	label.AnchorPoint = Vector2.new(1, 1)
	label.Position = UDim2.new(1, -GAP, 1, -2)
	label.Size = UDim2.fromOffset(WIDTH, HEIGHT)
	gui.Parent = player:WaitForChild("PlayerGui")

	local frames, since = 0, os.clock()
	local connection: RBXScriptConnection? = nil
	local function step()
		frames += 1
		local now = os.clock()
		if now - since < UPDATE then
			return
		end
		local fps = frames / (now - since)
		frames, since = 0, now
		local color = if fps >= GOOD then "#7CE07C" elseif fps >= POOR then "#F2D45C" else "#FF6B5E"
		local parts = {
			`<font color="{color}">{math.round(fps)} fps</font>`,
			`{math.round(player:GetNetworkPing() * 1000)} ms`,
			`{math.round(Stats:GetTotalMemoryUsageMb())} MB`,
		}
		local enemies = ReplicatedStorage:FindFirstChild("Enemies")
		if enemies then
			table.insert(parts, `{#enemies:GetChildren()} foes`)
		end
		table.insert(parts, if Detail.low() then "Low" else "High")
		label.Text = table.concat(parts, " · ")
	end
	PlayerSettings.on("Fps", function(option)
		local on = option == "On"
		gui.Enabled = on
		if on and not connection then
			frames, since = 0, os.clock()
			connection = RunService.RenderStepped:Connect(step)
		elseif not on and connection then
			connection:Disconnect()
			connection = nil
		end
	end)
end

return FpsReadout

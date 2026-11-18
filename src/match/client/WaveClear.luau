--!strict
-- The wave-clear reaction, local to this client: when a wave is cleared (MatchState Phase goes from Combat to Perk
-- or Build) gnomes cheer (Components/Gnome), Decoy Dummies wobble on their post (DecoyLook) and the Core's cogs whirr
-- a victory turn (Components/Core). Not when the Core fell this wave (a lost run, the tutorial's scripted loss) nor on
-- the last wave (Ended: the end screen). `start` gives each its own start time, a little apart so they don't move in
-- lockstep, and none far from the camera. In low detail only the first Config.LOW_MOTION_REACTIONS within
-- LOW_MOTION_RANGE of the camera react, and none while the frame rate is low (LowMotion).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local LowMotion = require(ReplicatedStorage.Shared.LowMotion)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)

local ATTR = MatchRules.ATTR
local WaveClear = {}

WaveClear.TIME = 1.3 -- seconds each reaction lasts
local SPREAD = 0.35 -- seconds of random delay

local cleared = Instance.new("BindableEvent")
local watching = false
local lowStarted = 0 -- low-detail reactions started this clear

local function watch()
	if watching then
		return
	end
	watching = true
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
	local phase = state:GetAttribute(ATTR.Phase)
	local fell = false
	state:GetAttributeChangedSignal(ATTR.CoreHp):Connect(function()
		local hp = state:GetAttribute(ATTR.CoreHp)
		if phase == "Combat" and typeof(hp) == "number" and hp <= 0 then
			fell = true
		end
	end)
	state:GetAttributeChangedSignal(ATTR.Phase):Connect(function()
		local was = phase
		phase = state:GetAttribute(ATTR.Phase)
		if phase == "Combat" then
			fell = false
		elseif was == "Combat" and (phase == "Perk" or phase == "Build") and not fell then
			lowStarted = 0
			cleared:Fire()
		end
	end)
end

-- Calls `react` on each wave clear; returns its disconnect.
function WaveClear.listen(react: () -> ()): () -> ()
	task.spawn(watch)
	local connection = cleared.Event:Connect(react)
	return function()
		connection:Disconnect()
	end
end

-- When (os.clock) a reaction at `position` should start, or nil when it shouldn't play here.
function WaveClear.start(position: Vector3): number?
	local camera = workspace.CurrentCamera
	if not camera then
		return nil
	end
	local mode = LowMotion.mode()
	if mode == "Off" then
		return nil
	elseif mode == "Low" then
		if lowStarted >= Config.LOW_MOTION_REACTIONS or not LowMotion.calm() or not LowMotion.near(position) then
			return nil
		end
		lowStarted += 1
	elseif (camera.CFrame.Position - position).Magnitude > Config.ENEMY_FAR_ANIM_DISTANCE then
		return nil
	end
	return os.clock() + math.random() * SPREAD
end

return WaveClear

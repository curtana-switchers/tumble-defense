--!strict
-- Slow motion on screen (MatchClock: the server slows the fight's clock for a key moment, M7 guidance kit).
-- Enemies, defenses and their effects already follow the clock; this slows what runs on its own: particles
-- (ParticleEmitter.TimeScale) and the world's sounds already playing (Sounds starts new ones slowed), and tints
-- the screen a little cooler and greyer while it lasts. Back to normal when the scale returns to 1.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local MatchClock = require(ReplicatedStorage.Shared.MatchClock)

-- Tint while slowed, eased in and out over FADE seconds.
local SATURATION = -0.35
local TINT = Color3.fromRGB(215, 228, 255)
local FADE = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
-- Instance attribute: the speed a sound had before slow motion.
local BASE_SPEED = "SlowBaseSpeed"

local SlowMotionView = {}

function SlowMotionView.start()
	local tint = Instance.new("ColorCorrectionEffect")
	tint.Name = "SlowMotion"
	tint.Enabled = false
	tint.Parent = Lighting
	local sounds = workspace:WaitForChild("Sounds")
	local added: RBXScriptConnection? = nil
	local current, previous = MatchClock.scale(), MatchClock.scale()

	local function slowEmitter(emitter: Instance)
		if emitter:IsA("ParticleEmitter") then
			emitter.TimeScale = current
		end
	end
	local function slowSound(sound: Instance)
		if sound:IsA("Sound") then
			local base = sound:GetAttribute(BASE_SPEED)
			if typeof(base) ~= "number" then
				-- Started at the scale before this change.
				base = sound.PlaybackSpeed / previous
				sound:SetAttribute(BASE_SPEED, base)
			end
			sound.PlaybackSpeed = (base :: number) * current
		end
	end

	MatchClock.onScale(function(scale)
		previous, current = current, scale
		local slowed = scale < 1
		for _, item in workspace:GetDescendants() do
			slowEmitter(item)
		end
		for _, item in sounds:GetDescendants() do
			if item:IsA("Sound") and item.IsPlaying then
				slowSound(item)
			end
		end
		-- Emitters made during the moment (effects of the slowed hits) start slowed too.
		if slowed and not added then
			added = workspace.DescendantAdded:Connect(slowEmitter)
		elseif not slowed and added then
			added:Disconnect()
			added = nil
		end
		tint.Enabled = true
		TweenService:Create(tint, FADE, {
			Saturation = if slowed then SATURATION else 0,
			TintColor = if slowed then TINT else Color3.new(1, 1, 1),
		}):Play()
	end)
end

return SlowMotionView

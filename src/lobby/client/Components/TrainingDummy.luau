--!strict
-- A lobby training dummy (LobbyMap, TrainingService): each hit on it (TrainingHit) pops its damage (gold and bigger
-- for a crit), a burst in the element's colour and the weapon's hit sound, a status pops its name, and every hit or
-- knock tilts it back on its post, springing upright again. Only this client moves it; the server's copy stays put.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Effects = require(ReplicatedStorage.Shared.Effects)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local WeaponSounds = require(ReplicatedStorage.Shared.WeaponSounds)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)

-- Numbers this big pop big (as on enemies).
local BIG_HIT = 30
local CRIT_COLOR = Color3.fromRGB(255, 214, 60)
-- Degrees of tilt per point of damage, the most a hit adds, and a knock's.
local TILT_PER_DAMAGE = 0.6
local TILT_MAX = 14
local TILT_KNOCK = 18
-- How stiff and how damped its spring back is.
local STIFFNESS = 120
local DAMPING = 9

return function(model: Instance): () -> ()
	local radius = model:GetAttribute(WeaponRules.RADIUS_ATTR)
	local body = if model:IsA("Model") then model.PrimaryPart else nil
	if not model:IsA("Model") or not body or typeof(radius) ~= "number" then
		warn(`[TrainingDummy] {model:GetFullName()} needs a Model with a PrimaryPart and a Radius attribute`)
		return function() end
	end
	local figure: Model = model
	local rest = figure:GetPivot()
	local center = body.Position
	-- Tilt in degrees and its speed, backward (away from the front).
	local tilt, speed = 0, 0

	local hits = Remotes.get("TrainingHit").OnClientEvent:Connect(
		function(
			hit: unknown,
			amount: unknown,
			element: unknown,
			crit: unknown,
			status: unknown,
			knocked: unknown,
			weaponId: unknown,
			by: unknown
		)
			if typeof(hit) ~= "Instance" or hit ~= figure or typeof(amount) ~= "number" then
				return
			end
			local stats = if typeof(status) == "string" then (Config.STATUSES :: any)[status] else nil
			if stats then
				Effects.popText(center + Vector3.new(0, radius * 1.8, 0), stats.displayName, stats.color, false)
			end
			if amount > 0 then
				local color = (Config.ELEMENT_COLORS :: any)[element] or Color3.new(1, 1, 1)
				if crit == true then
					Effects.critNumber(center + Vector3.new(0, radius * 1.4, 0), amount)
					Effects.burst(center, CRIT_COLOR, 24, 45, radius * 0.45)
				else
					Effects.damageNumber(center + Vector3.new(0, radius, 0), amount, color, amount >= BIG_HIT)
				end
				Effects.burst(center, color, 6, 20, 0.6)
				local hitter = if typeof(by) == "number" then Players:GetPlayerByUserId(by) else nil
				local hitSound = if typeof(weaponId) == "string" then WeaponSounds.of(weaponId, hitter).hit else nil
				if hitSound and crit == true then
					Sounds.play(hitSound, center, Config.CRIT_SOUND.pitch, Config.CRIT_SOUND.loudness)
				elseif hitSound then
					Sounds.play(hitSound, center)
				end
				speed += math.min(amount * TILT_PER_DAMAGE, TILT_MAX) * DAMPING
			end
			if knocked == true then
				speed += TILT_KNOCK * DAMPING
			end
		end
	)

	local stepping = RunService.RenderStepped:Connect(function(dt)
		if tilt == 0 and speed == 0 then
			return
		end
		local step = math.min(dt, 1 / 30)
		speed += (-STIFFNESS * tilt - DAMPING * speed) * step
		tilt += speed * step
		if math.abs(tilt) < 0.05 and math.abs(speed) < 0.5 then
			tilt, speed = 0, 0
		end
		-- Back is -X rotation for a figure whose front is +Z.
		figure:PivotTo(rest * CFrame.Angles(math.rad(-tilt), 0, 0))
	end)

	return function()
		hits:Disconnect()
		stepping:Disconnect()
		figure:PivotTo(rest)
	end
end

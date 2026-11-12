--!strict
-- A lobby goblin's knocks on this client (LobbyGoblinRules), for LobbySweeper: plans each
-- knock from the model's attributes over the published hub walk grid, as the server does, and plays it as a match
-- enemy's: a squeak and the kicker's leg swinging through, whole flips in the air, a thud on landing, a thud and
-- dust off each wall bounce, a slam and more dust when it hits one hard.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Effects = require(ReplicatedStorage.Shared.Effects)
local EnemyRules = require(ReplicatedStorage.Shared.EnemyRules)
local LobbyGoblinRules = require(ReplicatedStorage.Shared.LobbyGoblinRules)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local Types = require(ReplicatedStorage.Shared.Types)

local FRESH = 0.5 -- a knock this old when first seen is played with its sounds (not one from before joining)
local LATE = 0.3 -- a bounce or landing seen this late (the goblin was out of view) stays silent
local DUST = Color3.fromRGB(190, 170, 140)
-- The punt: seconds winding back, kicking through and setting the leg down; hip angles back and through, knee bend.
local KICK_BACK = 0.07
local KICK_THROUGH = 0.12
local KICK_DOWN = 0.2
local KICK_WIND = math.rad(-35)
local KICK_BEND = math.rad(-65)
local KICK_LIGHT = math.rad(70)
local KICK_HARD = math.rad(105)

local GoblinKnock = {}

-- Each character's punt under way: a new one replaces it (two at once would add up on the same leg).
local punting: { [Model]: RBXScriptConnection } = {}

-- A rig joint with a Transform (a Motor6D, or an AnimationConstraint on avatars with the newer joints).
local function joint(character: Model, part: string, name: string): any
	local holder = character:FindFirstChild(part)
	local found = holder and holder:FindFirstChild(name)
	return if found and (found:IsA("Motor6D") or found:IsA("AnimationConstraint")) then found else nil
end

-- `character` swings its right leg back, kicks through and sets it down, over its walk (Stepped runs after the
-- Animator). A positive hip angle swings the leg forward, a negative knee bends it.
local function punt(character: Model, hard: boolean)
	local hip, knee = joint(character, "RightUpperLeg", "RightHip"), joint(character, "RightLowerLeg", "RightKnee")
	if not hip or not knee then
		return
	end
	local kick = if hard then KICK_HARD else KICK_LIGHT
	local started = os.clock()
	local running = punting[character]
	if running then
		running:Disconnect()
	end
	local connection: RBXScriptConnection
	connection = RunService.Stepped:Connect(function()
		local t = os.clock() - started
		local hipAngle, kneeAngle
		if t < KICK_BACK then
			local u = t / KICK_BACK
			hipAngle, kneeAngle = KICK_WIND * u, KICK_BEND * u
		elseif t < KICK_BACK + KICK_THROUGH then
			local u = (t - KICK_BACK) / KICK_THROUGH
			hipAngle, kneeAngle = KICK_WIND + (kick - KICK_WIND) * u, KICK_BEND * (1 - u)
		elseif t < KICK_BACK + KICK_THROUGH + KICK_DOWN then
			local u = (t - KICK_BACK - KICK_THROUGH) / KICK_DOWN
			hipAngle, kneeAngle = kick * (1 - u), 0
		else
			connection:Disconnect()
			if punting[character] == connection then
				punting[character] = nil
			end
			return
		end
		hip.Transform *= CFrame.Angles(hipAngle, 0, 0)
		knee.Transform *= CFrame.Angles(kneeAngle, 0, 0)
	end)
	punting[character] = connection
end

local field: Types.EnemyField? = nil

-- The knock field from the published walk grid, or nil until it's there.
local function getField(): Types.EnemyField?
	if field then
		return field
	end
	local folder = ReplicatedStorage:FindFirstChild(LobbyGoblinRules.FOLDER)
	if not folder then
		return nil
	end
	local attributes = folder:GetAttributes()
	local walls = EnemyRules.readWalls(attributes)
	if walls then
		field = LobbyGoblinRules.field(walls, attributes)
	end
	return field
end

export type Knocked = { at: Vector3, facing: Vector3, phase: Types.KnockPhase, spin: number, endsAt: number }
export type Tracker = {
	step: (path: Types.EnemyPath, now: number, sound: boolean) -> Knocked?,
	plan: () -> Types.KnockPlan?,
}

-- Tracks `instance`'s knocks for a goblin of `radius`. `step` gives its pose while knocked (nil otherwise),
-- planning onto `path` (where it walks back to) and playing its sounds when `sound`.
function GoblinKnock.new(instance: Instance, radius: number): Tracker
	local plan: Types.KnockPlan? = nil
	local seen = 0 -- the knock whose events are being played
	local played = 0 -- server time its events were played up to
	local bounces: { { at: number, point: Vector3, slam: number? } } = {}

	local function step(path: Types.EnemyPath, now: number, sound: boolean): Knocked?
		local f = getField()
		if not f then
			return nil
		end
		plan = LobbyGoblinRules.plan(f, instance:GetAttributes(), path, radius, plan)
		local current = plan
		if not current then
			return nil
		end
		local knockAt = current.knock.at
		if knockAt ~= seen then
			seen = knockAt
			bounces = EnemyRules.bounces(current)
			if now - knockAt < FRESH then
				played = knockAt
				local origin = current.knock.origin
				if sound then
					Sounds.play("GoblinBump", origin)
				end
				local kicker =
					Players:GetPlayerByUserId(instance:GetAttribute(LobbyGoblinRules.ATTR.PuntBy) :: number? or 0)
				if kicker and kicker.Character then
					punt(kicker.Character, instance:GetAttribute(LobbyGoblinRules.ATTR.PuntHard) == true)
				end
			else
				played = math.huge
			end
		end
		if now >= current.endsAt then
			return nil
		end
		local at: Vector3, facing: Vector3, phase: Types.KnockPhase, spin: number = EnemyRules.planAt(f, current, now)
		if sound and now > played then
			for _, bounce in bounces do
				if bounce.at > played and bounce.at <= now and now - bounce.at < LATE then
					local middle = bounce.point + Vector3.new(0, radius, 0)
					Sounds.play(if bounce.slam then "WallSlam" else "WallThud", middle)
					Effects.burst(
						middle,
						DUST,
						if bounce.slam then 24 else 10,
						if bounce.slam then 25 else 15,
						radius * 0.6
					)
				end
			end
			if current.landAt > played and current.landAt <= now and now - current.landAt < LATE then
				Sounds.play("GoblinLand", at)
			end
		end
		played = math.max(played, now)
		local knocked: Knocked = { at = at, facing = facing, phase = phase, spin = spin, endsAt = current.endsAt }
		return knocked
	end

	return {
		step = step,
		plan = function()
			return plan
		end,
	}
end

-- The body's frame for a knocked goblin standing `stand` studs over ground point `at`: flipping forward along its
-- flight by `spin`, around the axis across it, as a match enemy does.
function GoblinKnock.frame(knocked: Knocked, stand: number): CFrame
	local look = knocked.facing
	local tumble = CFrame.identity
	if knocked.spin ~= 0 then
		tumble = CFrame.fromAxisAngle(Vector3.new(-look.Z, 0, look.X).Unit, -knocked.spin)
	end
	return CFrame.new(knocked.at + Vector3.new(0, stand, 0)) * tumble * CFrame.lookAlong(Vector3.zero, look)
end

return GoblinKnock

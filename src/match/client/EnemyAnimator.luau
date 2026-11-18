--!strict
-- Poses an EnemyLook model every frame by turning its bones around their pivots (Motor6D Transforms, Root space).
-- Walk: legs and arms swing, the body bobs and rolls, by size. Hit: the body tilts away and squashes, then
-- springs back. Attack: a wind-up before the expected next attack and a swing at the lunge (Ogre club smash,
-- Orc/Goblin swipe with alternating hands). Knocked: arms flail. Statuses pick a pose (StatusStats.pose).
-- Flyers (Airborne): arms up on the glider's straps, legs trailing, banking gently; the glider (Glider bone) is
-- spread overhead in flight and folds up onto the back on the ground.
-- Bosses pose each attack (BOSS_POSES, or their kind's own in KIND_POSES) while winding it up and swing into its
-- strike (BossLook draws the rest).
-- Entering (EnemyEntrance): grows to size, with a stretch and a squash (`squash`).
-- Presentation only; the server never sees any of it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local EnemyLook = require(ReplicatedStorage.Shared.EnemyLook)
local EnemyRules = require(ReplicatedStorage.Shared.EnemyRules)
local StatusRules = require(ReplicatedStorage.Shared.StatusRules)
local Types = require(ReplicatedStorage.Shared.Types)

-- `stride` = studs per step, `bob` = studs of bounce per step, `sway` = side roll, `leg`/`arm` = swing (radians).
type Style = { stride: number, bob: number, sway: number, leg: number, arm: number, smash: boolean }

local STYLES: { [Types.EnemyKind]: Style } = {
	Goblin = { stride = 1.4, bob = 0.3, sway = 0.08, leg = 0.8, arm = 0.7, smash = false },
	Orc = { stride = 2.2, bob = 0.3, sway = 0.1, leg = 0.6, arm = 0.45, smash = false },
	Ogre = { stride = 3.5, bob = 0.35, sway = 0.14, leg = 0.45, arm = 0.25, smash = true },
	GoblinArcher = { stride = 1.4, bob = 0.3, sway = 0.08, leg = 0.8, arm = 0.5, smash = false },
	OrcShaman = { stride = 2, bob = 0.25, sway = 0.1, leg = 0.5, arm = 0.3, smash = false },
	GliderGoblin = { stride = 1.4, bob = 0.3, sway = 0.08, leg = 0.8, arm = 0.6, smash = false },
	SiegeTroll = { stride = 4.5, bob = 0.35, sway = 0.14, leg = 0.4, arm = 0.3, smash = true },
	-- The boar's front legs are its arms, so arms and legs swing opposite: a trot.
	WarBoar = { stride = 3.2, bob = 0.25, sway = 0.06, leg = 0.6, arm = 0.6, smash = false },
	GoblinWarchief = { stride = 1.6, bob = 0.3, sway = 0.08, leg = 0.8, arm = 0.6, smash = true },
	-- The Siege Engine rolls (barely bobbing) while its Ogres step; their fists are its arms.
	SiegeEngine = { stride = 2.6, bob = 0.06, sway = 0.03, leg = 0.5, arm = 0.15, smash = false },
}

-- Ranged draw (EnemyBow): the bow comes up over the first RAISE_SHARE of the draw while the string hand nocks,
-- then the string is pulled back to the end of the draw. After the shot the bow is held SHOT_HOLD seconds, then
-- lowered over SHOT_LOWER.
local RAISE_SHARE = 0.35
local SHOT_HOLD = 0.15
local SHOT_LOWER = 0.3

-- Flight (FLY_*): arms raised on the straps, legs swung back, the body leaning into the flight, a slow bank of
-- FLY_BANK radians every FLY_BANK_TIME seconds, and the blend in and out at FLY_RATE. The glider folds back
-- GLIDER_FOLD radians around its hinge on the ground.
local FLY_ARM = Vector3.new(2.7, 0, 0.35)
local FLY_LEG = 0.55
local FLY_LEAN = 0.3
local FLY_BANK = 0.14
local FLY_BANK_TIME = 3
local FLY_RATE = 6
local GLIDER_FOLD = 1.35

-- One attack pose: arm turn (X forward, Y across, Z out to the side, for the +X arm), weapon wrist turn, body
-- twist (Y) and forward lean (X).
type Swing = { arm: Vector3, wrist: number, twist: number, lean: number }

local REST: Swing = { arm = Vector3.zero, wrist = 0, twist = 0, lean = 0 }
-- The club cocks back behind the head, then comes over the top and lands head-first on the ground in front.
local SMASH_WIND: Swing = { arm = Vector3.new(2.5, 0, 0.2), wrist = 0.11, twist = -0.15, lean = -0.15 }
local SMASH_HIT: Swing = { arm = Vector3.new(0.5, 0, 0), wrist = -2.31, twist = 0.1, lean = 0.3 }
local SWIPE_WIND: Swing = { arm = Vector3.new(-0.3, 0, 1.4), wrist = 0, twist = -0.3, lean = -0.05 }
local SWIPE_HIT: Swing = { arm = Vector3.new(1.4, 0.8, 0), wrist = 0, twist = 0.4, lean = 0.15 }
-- Caster: staff raised overhead and upright, then pointed forward at the release; the free hand held out.
-- The raise takes the first CAST_RAISE_SHARE of the cast; after the release the thrust takes CAST_THRUST seconds,
-- holds until CAST_HOLD, then lowers over CAST_LOWER.
local CAST_RAISED: Swing = { arm = Vector3.new(2.5, 0, 0.15), wrist = -2.5, twist = 0, lean = 0 }
local CAST_POINT: Swing = { arm = Vector3.new(1.4, 0, 0), wrist = -2.4, twist = 0, lean = 0 }
local CAST_OFFHAND = Vector3.new(1.2, 0, 0.4)
local CAST_RAISE_SHARE = 0.4
local CAST_THRUST = 0.1
local CAST_HOLD = 0.3
local CAST_LOWER = 0.35

-- A boss attack's pose: the club arm and wrist, body twist and lean like a Swing, plus the other arm (`off`, in
-- the club arm's terms, mirrored). `wind` is reached over the first BOSS_WIND_SHARE of the wind-up and shakes
-- after; the strike swings to `hit`, holds BOSS_HOLD seconds and recovers.
type BossPose = { arm: Vector3, off: Vector3, wrist: number, twist: number, lean: number }
type BossPoses = { wind: BossPose, hit: BossPose, shake: number? }
local BOSS_REST: BossPose = { arm = Vector3.zero, off = Vector3.zero, wrist = 0, twist = 0, lean = 0 }
local BOSS_POSES: { [string]: BossPoses } = {
	-- Both hands raise the club overhead, then bring it down head-first on the ground.
	Slam = {
		wind = {
			arm = Vector3.new(2.6, 0, 0.2),
			off = Vector3.new(2.3, 0, 0.3),
			wrist = 0.11,
			twist = -0.15,
			lean = -0.2,
		},
		hit = { arm = Vector3.new(0.5, 0, 0), off = Vector3.new(0.7, 0, 0.1), wrist = -2.31, twist = 0.1, lean = 0.35 },
	},
	-- Crouches with both arms swung back, then bowls forward.
	LogRoll = {
		wind = {
			arm = Vector3.new(-0.9, 0, 0.3),
			off = Vector3.new(-0.7, 0, 0.3),
			wrist = 0,
			twist = -0.5,
			lean = 0.35,
		},
		hit = {
			arm = Vector3.new(1.5, 0, 0.1),
			off = Vector3.new(1.3, 0, 0.1),
			wrist = -0.5,
			twist = 0.35,
			lean = 0.45,
		},
	},
	-- Both arms hold the boulder up overhead, then hurl it forward.
	Boulder = {
		wind = { arm = Vector3.new(2.9, 0, 0.15), off = Vector3.new(2.9, 0, 0.15), wrist = 0, twist = 0, lean = -0.15 },
		hit = { arm = Vector3.new(1.2, 0, 0), off = Vector3.new(1.2, 0, 0), wrist = 0, twist = 0.1, lean = 0.25 },
	},
	-- Rears back with arms spread, then bellows.
	Roar = {
		wind = { arm = Vector3.new(0.3, 0, 1.2), off = Vector3.new(0.3, 0, 1.2), wrist = 0, twist = 0, lean = -0.25 },
		hit = { arm = Vector3.new(0.6, 0, 1.5), off = Vector3.new(0.6, 0, 1.5), wrist = 0, twist = 0, lean = -0.35 },
	},
}
BOSS_POSES.Summon = BOSS_POSES.Roar
-- A kind's own poses, in place of BOSS_POSES. The war boar's "arms" are its front legs; `shake` = how hard the
-- wound-up pose shakes (default BOSS_SHAKE).
local BOAR_REAR: BossPoses = {
	wind = { arm = Vector3.new(0.8, 0, 0), off = Vector3.new(0.8, 0, 0), wrist = 0, twist = 0, lean = -0.3 },
	hit = { arm = Vector3.new(0.9, 0, 0), off = Vector3.new(0.9, 0, 0), wrist = 0, twist = 0, lean = -0.35 },
}
-- The Siege Engine's Ogres raise their fists to rally.
local ENGINE_RALLY: BossPoses = {
	wind = { arm = Vector3.new(1.2, 0, 0.3), off = Vector3.new(1.2, 0, 0.3), wrist = 0, twist = 0, lean = -0.05 },
	hit = { arm = Vector3.new(1.6, 0, 0.4), off = Vector3.new(1.6, 0, 0.4), wrist = 0, twist = 0, lean = -0.08 },
}
local KIND_POSES: { [string]: { [string]: BossPoses } } = {
	SiegeEngine = {
		-- Rocks back on its wheels with the Ogres heaving, then lurches forward.
		Slam = {
			wind = { arm = Vector3.new(-0.3, 0, 0), off = Vector3.new(-0.3, 0, 0), wrist = 0, twist = 0, lean = -0.15 },
			hit = { arm = Vector3.new(0.6, 0, 0), off = Vector3.new(0.6, 0, 0), wrist = 0, twist = 0, lean = 0.15 },
		},
		-- Shudders while the mortar is loaded, then kicks back with the shot.
		Mortar = {
			wind = { arm = Vector3.zero, off = Vector3.zero, wrist = 0, twist = 0, lean = -0.04 },
			hit = { arm = Vector3.zero, off = Vector3.zero, wrist = 0, twist = 0, lean = -0.12 },
			shake = 0.15,
		},
		Roar = ENGINE_RALLY,
		Summon = ENGINE_RALLY,
	},
	WarBoar = {
		-- Head down, pawing the ground with a front hoof, then lunges off.
		Charge = {
			wind = { arm = Vector3.new(-0.4, 0, 0), off = Vector3.new(0.2, 0, 0), wrist = 0, twist = 0, lean = 0.15 },
			hit = { arm = Vector3.new(0.6, 0, 0), off = Vector3.new(0.6, 0, 0), wrist = 0, twist = 0, lean = 0.2 },
			shake = 0.5,
		},
		-- Rears up on its hind legs, then stamps down.
		Slam = {
			wind = { arm = Vector3.new(1.3, 0, 0), off = Vector3.new(1.3, 0, 0), wrist = 0, twist = 0, lean = -0.45 },
			hit = { arm = Vector3.new(-0.2, 0, 0), off = Vector3.new(-0.2, 0, 0), wrist = 0, twist = 0, lean = 0.25 },
		},
		-- A small rear while its rider throws.
		Boulder = {
			wind = { arm = Vector3.new(0.4, 0, 0), off = Vector3.new(0.4, 0, 0), wrist = 0, twist = 0, lean = -0.15 },
			hit = { arm = Vector3.zero, off = Vector3.zero, wrist = 0, twist = 0, lean = 0.1 },
		},
		Roar = BOAR_REAR,
		Summon = BOAR_REAR,
	},
}
local BOSS_WIND_SHARE = 0.4
local BOSS_SHAKE = 0.06
local BOSS_HOLD = 0.35

local function lerpBossPose(a: BossPose, b: BossPose, t: number): BossPose
	return {
		arm = a.arm:Lerp(b.arm, t),
		off = a.off:Lerp(b.off, t),
		wrist = a.wrist + (b.wrist - a.wrist) * t,
		twist = a.twist + (b.twist - a.twist) * t,
		lean = a.lean + (b.lean - a.lean) * t,
	}
end

-- Attack timeline (seconds from AttackAt): reach the wind-up, swing, hold, recover. The swing lands at the
-- lunge's peak (Enemy LUNGE_TIME / 2).
local WIND_TIME = 0.05
local SWING_TIME = 0.08
local HOLD_TIME = 0.08
local RECOVER_TIME = 0.3
-- How early before the expected next attack the wind-up starts, and how late it gives up.
local PREWIND = 0.35
local PREWIND_LATE = 0.25

-- Hit spring: tilt (radians per unit) and squash (share of height) per unit of strength.
local HIT_TILT = 0.35
local HIT_SQUASH = 0.25
local SPRING = 180
local DAMPING = 14
-- Higher eases the gait in and out faster.
local GAIT_RATE = 8
local BREATHE = 0.025
local JITTER = 0.06 -- studs per stud of radius
local WOBBLE = 0.18 -- radians
local STRUGGLE = 0.3 -- radians of twist while tugging at its feet
local STRUGGLE_RATE = 9 -- radians per second
local SLOWED = 0.5 -- swing size and anim speed while slowed
local MAX_DT = 0.05 -- spring sub-step, keeps it steady through frame hitches and slow (far) steps
local MAX_STEP = 0.25 -- longest step the gait and clock take at once

-- Each status attribute with the pose it gives (StatusStats.pose).
local POSE_ATTRS: { { attr: string, pose: Types.StatusPose } } = {}
for status, statusStats in Config.STATUSES do
	if statusStats.pose then
		table.insert(POSE_ATTRS, { attr = StatusRules.attr(status), pose = statusStats.pose })
	end
end

local function lerpSwing(a: Swing, b: Swing, t: number): Swing
	return {
		arm = a.arm:Lerp(b.arm, t),
		wrist = a.wrist + (b.wrist - a.wrist) * t,
		twist = a.twist + (b.twist - a.twist) * t,
		lean = a.lean + (b.lean - a.lean) * t,
	}
end

local function easeOut(t: number): number
	return 1 - (1 - t) ^ 2
end

local function smooth(t: number): number
	return t * t * (3 - 2 * t)
end

-- Turns around `pivot` by `rotation`.
local function around(pivot: Vector3, rotation: CFrame): CFrame
	return CFrame.new(pivot) * rotation * CFrame.new(-pivot)
end

local function armTurn(euler: Vector3, side: number): CFrame
	return CFrame.Angles(euler.X, euler.Y * side, euler.Z * side)
end

export type State = {
	-- Studs walked so far, and whether it moved this frame.
	walked: number,
	moving: boolean,
	-- In the air or sliding from a knock.
	knocked: boolean,
	attributes: { [string]: unknown },
	time: number,
	-- Its size while it enters (EnemyEntrance), else nil (1).
	grow: number?,
}

export type Animator = {
	-- A hit pushing the body along `direction` (Root space), `strength` 0..1.
	hit: (direction: Vector3, strength: number) -> (),
	step: (dt: number, state: State) -> (),
	-- Kicks the body's squash spring: positive squashes (shorter, wider), negative stretches.
	squash: (amount: number) -> (),
}

local EnemyAnimator = {}

function EnemyAnimator.new(look: EnemyLook.Look, kind: Types.EnemyKind, stats: Types.EnemyStats): Animator
	local style = STYLES[kind]
	local radius = stats.size / 2
	local pivots = look.pivots
	local gait = 0
	local clock = 0
	-- Hit spring: x/z = tilt toward, y = squash.
	local spring = Vector3.zero
	local springVelocity = Vector3.zero
	local attackAt: number? = nil
	local windFrom = 0
	local swings = 0
	local bow, bowParts = stats.bow, look.bow
	local caster = stats.spells ~= nil
	local boss = stats.boss ~= nil
	local nocked = false
	-- How far into the flight pose it is (0 walking, 1 flying).
	local fly = 0

	local animator = {} :: Animator

	function animator.hit(direction, strength)
		local flat = Vector3.new(direction.X, 0, direction.Z)
		local push = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, 1)
		springVelocity += (push * HIT_TILT + Vector3.new(0, HIT_SQUASH, 0)) * strength * 12
	end

	function animator.squash(amount)
		springVelocity += Vector3.new(0, amount * 12, 0)
	end

	function animator.step(dt, state)
		local poses: { [string]: boolean } = {}
		for _, entry in POSE_ATTRS do
			if typeof(state.attributes[entry.attr]) == "number" then
				poses[entry.pose] = true
			end
		end
		if poses.Frozen then
			return -- holds whatever pose it had
		end
		dt = math.min(dt, MAX_STEP)
		local slowed = if poses.Slowed then SLOWED else 1
		clock += dt * slowed

		gait += ((if state.moving then 1 else 0) - gait) * (1 - math.exp(-GAIT_RATE * dt))
		local left = dt
		while left > 0 do
			local sub = math.min(left, MAX_DT)
			springVelocity += (-spring * SPRING - springVelocity * DAMPING) * sub
			spring += springVelocity * sub
			left -= sub
		end

		local flying = state.attributes[EnemyRules.ATTR.Airborne] == true and not state.knocked
		fly += ((if flying then 1 else 0) - fly) * (1 - math.exp(-FLY_RATE * dt))

		-- Walk cycle: one step per stride; legs and arms swing opposite, body bobs per step and rolls side to side.
		local cycle = state.walked / style.stride * math.pi
		local swingSize = gait * slowed * (1 - fly)
		local legSwing = math.sin(cycle) * style.leg * swingSize
		local armSwing = math.sin(cycle) * style.arm * swingSize
		local bob = math.abs(math.sin(cycle)) * style.bob * gait
		local roll = math.sin(cycle) * style.sway * swingSize
			+ math.sin(clock * 2 * math.pi / FLY_BANK_TIME) * FLY_BANK * fly
		local breathe = 1 + math.sin(clock * 2.5) * BREATHE * (1 - gait)

		-- Attack.
		local newAttackAt = state.attributes[EnemyRules.ATTR.AttackAt]
		local swing = REST
		local swingSide = 1
		if typeof(newAttackAt) == "number" then
			if newAttackAt ~= attackAt then
				swings += 1
				attackAt = newAttackAt
			end
			swingSide = if style.smash or swings % 2 == 1 then 1 else -1
			local wind = if style.smash then SMASH_WIND else SWIPE_WIND
			local strike = if style.smash then SMASH_HIT else SWIPE_HIT
			local age = state.time - newAttackAt
			if age < WIND_TIME then
				swing = lerpSwing(REST, wind, windFrom + (1 - windFrom) * age / WIND_TIME)
			elseif age < WIND_TIME + SWING_TIME then
				swing = lerpSwing(wind, strike, easeOut((age - WIND_TIME) / SWING_TIME))
			elseif age < WIND_TIME + SWING_TIME + HOLD_TIME then
				swing = strike
			elseif age < WIND_TIME + SWING_TIME + HOLD_TIME + RECOVER_TIME then
				swing = lerpSwing(strike, REST, smooth((age - WIND_TIME - SWING_TIME - HOLD_TIME) / RECOVER_TIME))
			else
				-- Winds up toward the next attack when one is due (it attacks every `attackCooldown` while in reach).
				local untilNext = newAttackAt + stats.attackCooldown - state.time
				local prewind = 0
				if untilNext < PREWIND and untilNext > -PREWIND_LATE and not state.knocked and not poses.Wobble then
					prewind = smooth(math.clamp(1 - untilNext / PREWIND, 0, 1))
				end
				windFrom = prewind
				swingSide = if style.smash or (swings + 1) % 2 == 1 then 1 else -1
				swing = lerpSwing(REST, wind, prewind)
			end
		end

		-- Boss attack: its pose takes over the swing (club arm) and adds the other arm.
		local bossOff = Vector3.zero
		if boss then
			local attackId, drawAt, shotAt =
				state.attributes[EnemyRules.ATTR.BossAttack],
				state.attributes[EnemyRules.ATTR.DrawAt],
				state.attributes[EnemyRules.ATTR.ShotAt]
			local own = KIND_POSES[kind]
			local bossPoses = if typeof(attackId) == "string"
				then (if own then own[attackId] else nil) or BOSS_POSES[attackId]
				else nil
			local attack = if typeof(attackId) == "string"
				then (Config.BOSS_ATTACKS :: any)[attackId] :: Types.BossAttackStats?
				else nil
			local pose: BossPose? = nil
			if bossPoses and attack and typeof(drawAt) == "number" then
				if not (typeof(shotAt) == "number" and shotAt >= drawAt) then
					local t = (state.time - drawAt) / attack.windUp
					local wound = lerpBossPose(BOSS_REST, bossPoses.wind, smooth(math.clamp(t / BOSS_WIND_SHARE, 0, 1)))
					local shake = math.sin(clock * 40)
						* (bossPoses.shake or BOSS_SHAKE)
						* math.clamp((t - BOSS_WIND_SHARE) * 3, 0, 1)
					wound.arm += Vector3.new(shake, 0, 0)
					wound.off -= Vector3.new(shake, 0, 0)
					pose = wound
				else
					local since = state.time - shotAt
					if since < SWING_TIME then
						pose = lerpBossPose(bossPoses.wind, bossPoses.hit, easeOut(since / SWING_TIME))
					elseif since < BOSS_HOLD then
						pose = bossPoses.hit
					elseif since < BOSS_HOLD + RECOVER_TIME then
						pose = lerpBossPose(bossPoses.hit, BOSS_REST, smooth((since - BOSS_HOLD) / RECOVER_TIME))
					end
				end
			end
			if pose then
				swing = { arm = pose.arm, wrist = pose.wrist, twist = pose.twist, lean = pose.lean }
				swingSide = 1
				bossOff = pose.off
			end
		end

		-- Body: around the feet. Roll, lean from the swing, hit tilt, then status sways.
		local tilt = Vector3.new(spring.X, 0, spring.Z)
		local bodyTurn = CFrame.Angles(swing.lean + FLY_LEAN * fly, swing.twist * swingSide, roll)
		if tilt.Magnitude > 1e-4 then
			bodyTurn = CFrame.fromAxisAngle(Vector3.new(tilt.Z, 0, -tilt.X).Unit, tilt.Magnitude) * bodyTurn
		end
		local headTurn = CFrame.Angles(-legSwing * 0.1, 0, -roll * 0.5)
		local offset = Vector3.new(0, bob, 0)
		if poses.Wobble then
			local angle = clock * 4
			bodyTurn = CFrame.Angles(math.sin(angle) * WOBBLE, 0, math.cos(angle) * WOBBLE) * bodyTurn
			headTurn = CFrame.Angles(math.sin(angle * 1.3) * WOBBLE * 1.5, 0, math.cos(angle * 1.3) * WOBBLE * 2)
				* headTurn
		end
		local armOut = 0
		if poses.Struggle then
			local tug = math.sin(clock * STRUGGLE_RATE)
			bodyTurn = CFrame.Angles(0.15, tug * STRUGGLE, 0) * bodyTurn
			armOut = 0.5 + math.abs(tug) * 0.4
		end
		if poses.Jitter then
			offset += Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * radius * JITTER * 2
			headTurn = CFrame.Angles((math.random() - 0.5) * 0.3, 0, (math.random() - 0.5) * 0.3) * headTurn
			armOut = 0.9 + (math.random() - 0.5) * 0.4
		end
		local flail = if state.knocked then math.sin(clock * 20) * 0.4 else 0
		if state.knocked then
			armOut = math.max(armOut, 1.6)
		end
		-- Squash keeps the volume: shorter and wider.
		local squash = math.clamp(spring.Y, -0.3, 0.4)
		local scale = Vector3.new(1 + squash * 0.5, (1 - squash) * breathe, 1 + squash * 0.5) * (state.grow or 1)

		local feet = pivots.Body
		local body = CFrame.new(offset) * around(feet, bodyTurn)
		local dangle = math.sin(clock * 3) * 0.15 * fly
		local bones: { [string]: CFrame } = {
			Body = CFrame.identity,
			Head = around(pivots.Head, headTurn * CFrame.Angles(-FLY_LEAN * 0.7 * fly, 0, 0)),
			LegL = around(pivots.LegL, CFrame.Angles(legSwing - (FLY_LEG + dangle) * fly, 0, 0)),
			LegR = around(pivots.LegR, CFrame.Angles(-legSwing - (FLY_LEG - dangle) * fly, 0, 0)),
			-- Level overhead in flight (against the lean), folded back on the ground.
			Glider = around(pivots.Glider, CFrame.Angles(-FLY_LEAN * fly + GLIDER_FOLD * (1 - fly), 0, 0)),
		}
		-- Caster: the staff goes up overhead (held upright by the wrist) with the other hand out while casting,
		-- thrusts forward on release, holds, then comes back down.
		local castR, castL, castWrist = Vector3.zero, Vector3.zero, 0
		if caster then
			local drawAt = state.attributes[EnemyRules.ATTR.DrawAt]
			local shotAt = state.attributes[EnemyRules.ATTR.ShotAt]
			local school = state.attributes[EnemyRules.ATTR.School]
			local spell = if typeof(school) == "string"
				then (Config.SPELLS :: any)[school] :: Types.SpellStats?
				else nil
			if spell and typeof(drawAt) == "number" and not (typeof(shotAt) == "number" and shotAt >= drawAt) then
				local t = (state.time - drawAt) / spell.cast
				local raise = smooth(math.clamp(t / CAST_RAISE_SHARE, 0, 1))
				local shake = math.sin(clock * 40) * 0.08 * math.clamp((t - CAST_RAISE_SHARE) * 3, 0, 1)
				castR = CAST_RAISED.arm * raise + Vector3.new(shake, 0, 0)
				castL = CAST_OFFHAND * raise
				castWrist = CAST_RAISED.wrist * raise - shake
			elseif typeof(shotAt) == "number" then
				local since = state.time - shotAt
				local pose: Swing
				if since < CAST_THRUST then
					pose = lerpSwing(CAST_RAISED, CAST_POINT, easeOut(since / CAST_THRUST))
				else
					pose = lerpSwing(
						CAST_POINT,
						REST,
						smooth(math.clamp((since - CAST_THRUST - CAST_HOLD) / CAST_LOWER, 0, 1))
					)
				end
				castR, castWrist = pose.arm, pose.wrist
				castL = CAST_OFFHAND * (1 - smooth(math.clamp((since - CAST_HOLD) / CAST_LOWER, 0, 1)))
			end
		end
		for _, side in { -1, 1 } do
			local euler = Vector3.new((armSwing + flail) * side, 0, armOut)
			if side == swingSide then
				euler += swing.arm
			elseif side == -1 then
				euler += bossOff
			end
			euler += if side == 1 then castR else castL
			euler += FLY_ARM * fly
			bones[if side == 1 then "ArmR" else "ArmL"] =
				around(if side == 1 then pivots.ArmR else pivots.ArmL, armTurn(euler, side))
		end
		-- Ranged: how far the bow is raised (`aim`) and the string drawn (`pull`), 0..1.
		local aim, pull, drawing = 0, 0, false
		if bow and bowParts then
			local drawAt = state.attributes[EnemyRules.ATTR.DrawAt]
			local shotAt = state.attributes[EnemyRules.ATTR.ShotAt]
			if typeof(drawAt) == "number" and not (typeof(shotAt) == "number" and shotAt >= drawAt) then
				local t = (state.time - drawAt) / bow.draw
				aim = smooth(math.clamp(t / RAISE_SHARE, 0, 1))
				pull = smooth(math.clamp((t - RAISE_SHARE) / (1 - RAISE_SHARE), 0, 1))
				drawing = true
			elseif typeof(shotAt) == "number" then
				aim = 1 - smooth(math.clamp((state.time - shotAt - SHOT_HOLD) / SHOT_LOWER, 0, 1))
			end
			if aim > 0 then
				-- The hands move to the shooting spots (the bow stays upright, facing forward).
				bones.ArmR = CFrame.new((bowParts.aimR - bowParts.handR) * aim) * bones.ArmR:Lerp(CFrame.identity, aim)
				local stringHand = if drawing then bowParts.nock:Lerp(bowParts.drawn, pull) else bowParts.nock
				bones.ArmL = CFrame.new((stringHand - bowParts.handL) * aim) * bones.ArmL:Lerp(CFrame.identity, aim)
			end
		end
		-- The Ogre's and Troll's clubs and the Archer's bow are in the +X hand; only smashes swing the wrist.
		bones.Weapon = bones.ArmR * around(pivots.Weapon, CFrame.Angles(swing.wrist + castWrist, 0, 0))

		for _, joint in look.joints do
			local frame = body * bones[joint.bone] * joint.base
			local position = feet + (frame.Position - feet) * scale
			joint.motor.Transform = CFrame.new(position) * frame.Rotation
		end

		if bowParts then
			-- The string runs from each limb tip to the string hand while drawn, else straight to its middle.
			local function placed(point: Vector3): Vector3
				return feet + (point - feet) * scale
			end
			local weapon = body * bones.Weapon
			local middle = if drawing and pull > 0
				then placed((body * bones.ArmL) * bowParts.handL)
				else placed(weapon * bowParts.rest)
			for i, tip in { bowParts.top, bowParts.bottom } do
				local joint = bowParts.strings[i]
				local from = placed(weapon * tip)
				local part = joint.part
				local length = (middle - from).Magnitude
				part.Size = Vector3.new(part.Size.X, part.Size.Y, math.max(length, 0.05))
				joint.motor.Transform = CFrame.lookAt((from + middle) / 2, middle)
			end
			if drawing ~= nocked then
				nocked = drawing
				for _, part in bowParts.arrow do
					part.Transparency = if drawing then 0 else 1
				end
			end
		end
	end

	return animator
end

return EnemyAnimator

--!strict
-- Code-driven weapon animations for every player's character, layered on Roblox's own animations each frame,
-- by the framework's motion. Melee moves are cartoony: a quick anticipation, a snap into the hit, an overshoot
-- past it and a settle, and every melee motion is a three-step chain (WeaponRules.ATTR.AttackStep). Overhead:
-- two quick blows, then a hard blow that dips, flies up behind the head on a little hop and slams down into a
-- squash. Slash: the sword swipes flat right to left, back left to right with the whole body wound around it,
-- then chops overhead off a hop. Thrust: the spear drawn back by the ribs drives out along its own line. Sweep:
-- flat two-handed swipes carried by the turning body, the third wound up wider; two-handed weapons keep the left hand
-- on the haft (`holdHaft`). Stab: a dagger in each hand (the second kept in the left hand by `holdOffHand`) held
-- blades up: a right stab, a left stab, then both driven forward together. Channel: the Sunbeam Staff held
-- upright, its head tilting forward while its beam burns. Slam: the Maul swung flat side to side, each attack the other
-- way. The Flail sweeps too, its ball free on the chain (`swingFlail`). Punch: a boxer's guard with both fists by the chin, then a left jab and a right
-- cross that lunge out at full reach and a low right sweep kick that spins the body around the left foot with
-- the arms flung out. Throw: the arm cocks back over the shoulder and whips forward. Shoot: the right arm
-- pitches with the aim (the user's own camera; other players' AimPitch, held for AIM_HOLD seconds after a shot)
-- and kicks up on each strike of a burst. Cast: the wand held upright before the chest is flicked forward, the
-- arm following half the aim's pitch. Attack moments come from WeaponRules.ATTR.AttackAt; the user's own
-- attacks start at once via `attacked`. Poses are keyframes of joint angles in degrees; joints turn between them
-- the short way round (so keep each step under 180 degrees), and a joint one pose leaves to Roblox fades in and
-- out of the others. Each swing, punch and kick lands at the form's first strike, when the server applies the
-- hit. A crossbow's own parts move too (WeaponModel.poseCrossbow): each shot snaps the string forward, and the
-- lever pumps it back to cocked before the next one. Draw: the bow held out in the right hand before the chest,
-- pitched with the aim like Shoot; the left hand holds the string drawn back with an arrow on it (solved each frame
-- to reach it, `reachTo`), lets go at each shot, reaches forward for the string, nocks a new arrow and draws again
-- before the next (WeaponModel.poseBow). Every weapon's clockwork cog clicks round on each strike and spins while a
-- beam burns (`turnCog`; about 10 times a second in low detail, LowMotion). While the player moves, the legs and the root's hops,
-- lunges and spins fade back to Roblox's walk (or StrafeAnimator's sidestep and backpedal); standing still keeps the full-body moves. Emotes (EmoteMoves, from
-- the player attributes EmoteMoves.ATTR) play over everything instead, the held weapon hidden, for every player
-- with no weapon too (the lobby); moving leaves the legs to the walk, attacking, going down or jumping out of a loop ends one (`onEmoteEnded` hears the
-- user's own end).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local LowMotion = require(ReplicatedStorage.Shared.LowMotion)
local EmoteMoves = require(ReplicatedStorage.Shared.EmoteMoves)
local Poses = require(ReplicatedStorage.Shared.Poses)
local StrafeAnimator = require(ReplicatedStorage.Shared.StrafeAnimator)
local Types = require(ReplicatedStorage.Shared.Types)
local WeaponModel = require(ReplicatedStorage.Shared.WeaponModel)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)

type Pose = Poses.Pose
type Key = Poses.Key
-- A sampled pose: each joint's Transform, how much of it to take over Roblox's animation (0 to 1), and the
-- waist's lean and twist, which go on top of Roblox's.
type Sampled = { joints: { [string]: CFrame }, weight: { [string]: number }, lean: number, twist: number }

-- Each posed joint: its holder part and name.
local JOINTS: { [string]: { part: string, name: string } } = {
	right = { part = "RightUpperArm", name = "RightShoulder" },
	elbow = { part = "RightLowerArm", name = "RightElbow" },
	wrist = { part = "RightHand", name = "RightWrist" },
	left = { part = "LeftUpperArm", name = "LeftShoulder" },
	leftElbow = { part = "LeftLowerArm", name = "LeftElbow" },
	leftWrist = { part = "LeftHand", name = "LeftWrist" },
	hip = { part = "RightUpperLeg", name = "RightHip" },
	knee = { part = "RightLowerLeg", name = "RightKnee" },
	ankle = { part = "RightFoot", name = "RightAnkle" },
	leftHip = { part = "LeftUpperLeg", name = "LeftHip" },
	leftKnee = { part = "LeftLowerLeg", name = "LeftKnee" },
	leftAnkle = { part = "LeftFoot", name = "LeftAnkle" },
	root = { part = "LowerTorso", name = "Root" },
}
-- Joints a moving player leaves to Roblox's walk.
local LEG_JOINTS: { [string]: true } = {
	hip = true,
	knee = true,
	ankle = true,
	leftHip = true,
	leftKnee = true,
	leftAnkle = true,
	root = true,
}

local crouch = Poses.crouch

local MELEE_REST: Pose = { right = Vector3.new(15, 0, 10), elbow = 20, lean = 0, twist = 0 }
-- Quick blows: up to head height and down, the first from the right, the second across from the left.
local BLOW_SET: Pose = { right = Vector3.new(125, 0, 15), elbow = 60, lean = -8, twist = -15 }
local BLOW: Pose = crouch({ right = Vector3.new(35, 0, 5), elbow = 0, lean = 20, twist = 10 }, 10)
local BLOW_BACK: Pose = crouch({ right = Vector3.new(60, 0, 10), elbow = 20, lean = 10, twist = 0 }, 5)
local CROSS_BLOW_SET: Pose = { right = Vector3.new(125, 0, -20), elbow = 60, lean = -8, twist = 20 }
local CROSS_BLOW: Pose = crouch({ right = Vector3.new(35, 0, -15), elbow = 0, lean = 20, twist = -15 }, 10)
-- The hard blow dips with the hammer back, flings it up behind the head on a hop with the other arm up for
-- balance, slams it into a squash with that arm thrown back, and bounces it back up off the floor.
local HAMMER_DIP: Pose = crouch({
	right = Vector3.new(0, 0, 20),
	elbow = 40,
	left = Vector3.new(35, 0, -15),
	leftElbow = 30,
	lean = 15,
	twist = 10,
}, 20)
local HAMMER_RAISED: Pose = crouch({
	right = Vector3.new(165, 0, 5),
	elbow = 90,
	left = Vector3.new(150, 0, -35),
	leftElbow = 20,
	lean = -30,
	twist = 0,
}, 0, 0.35)
local HAMMER_SLAM: Pose = crouch({
	right = Vector3.new(25, 0, 0),
	elbow = 0,
	left = Vector3.new(-30, 0, -50),
	leftElbow = 15,
	lean = 40,
	twist = -5,
}, 35)
local HAMMER_BOUNCE: Pose = crouch({
	right = Vector3.new(70, 0, 10),
	elbow = 35,
	left = Vector3.new(10, 0, -25),
	leftElbow = 20,
	lean = 15,
	twist = 5,
}, 10)

-- The Maul: both hands before the chest, swung flat from one side to the other and back by the whole body turning,
-- head raised on the wind-up (angles solved on an R15 rig for the hands' place and the haft's heading).
local MAUL_REST: Pose = { right = Vector3.new(32, 23, -42), elbow = 0, wrist = 47, lean = 0, twist = 0 }
local MAUL_SET: Pose =
	crouch({ right = Vector3.new(10, 5, -74), elbow = 52, wrist = 36, lean = -8, twist = -65, spin = -25 }, 10)
local MAUL_SWING: Pose =
	crouch({ right = Vector3.new(6, -44, -77), elbow = 0, wrist = -38, lean = 15, twist = 50, spin = 20 }, 20)
local MAUL_THROUGH: Pose =
	crouch({ right = Vector3.new(6, -39, -83), elbow = 1, wrist = -57, lean = 12, twist = 70, spin = 35 }, 15)
local MAUL_BACK_SET: Pose =
	crouch({ right = Vector3.new(-1, -33, -95), elbow = 14, wrist = -71, lean = -8, twist = 65, spin = 25 }, 10)
local MAUL_BACK_SWING: Pose =
	crouch({ right = Vector3.new(-3, -40, -83), elbow = 13, wrist = 1, lean = 15, twist = -50, spin = -20 }, 20)
local MAUL_BACK_THROUGH: Pose =
	crouch({ right = Vector3.new(-1, -19, -81), elbow = 39, wrist = 22, lean = 12, twist = -70, spin = -35 }, 15)

-- Fists by the chin, elbows tucked in front of the ribs.
local GUARD_RIGHT = Vector3.new(50, 30, -45)
local GUARD_LEFT = Vector3.new(50, -30, 45)
local GUARD: Pose = { right = GUARD_RIGHT, elbow = 105, left = GUARD_LEFT, leftElbow = 105, lean = 5, twist = 0 }

-- Each punch winds the body the other way, lunges out with the arm straight and the shoulder turned into it,
-- and bounces back a little too far.
local JAB_SET: Pose = table.clone(GUARD)
JAB_SET.left, JAB_SET.leftElbow, JAB_SET.lean, JAB_SET.twist = Vector3.new(35, -30, 50), 130, -8, 25
local JAB: Pose = table.clone(GUARD)
JAB.left, JAB.leftElbow, JAB.lean, JAB.twist, JAB.lunge = Vector3.new(90, 0, 8), 0, 22, -55, 0.7
local JAB_BACK: Pose = table.clone(GUARD)
JAB_BACK.left, JAB_BACK.leftElbow, JAB_BACK.lean, JAB_BACK.twist = Vector3.new(60, -30, 35), 90, 0, 8
JAB_BACK.lunge = 0.2

local CROSS_SET: Pose = table.clone(GUARD)
CROSS_SET.right, CROSS_SET.elbow, CROSS_SET.lean, CROSS_SET.twist = Vector3.new(10, 20, 20), 130, -8, -35
local CROSS: Pose = table.clone(GUARD)
CROSS.right, CROSS.elbow, CROSS.lean, CROSS.twist, CROSS.lunge = Vector3.new(90, 0, -8), 0, 22, 55, 0.7
local CROSS_BACK: Pose = table.clone(GUARD)
CROSS_BACK.right, CROSS_BACK.elbow, CROSS_BACK.lean, CROSS_BACK.twist = Vector3.new(60, 30, -35), 90, 0, -8
CROSS_BACK.lunge = 0.2

-- Wound up turned right, then swept around the left foot with the right leg out low and both arms flung out,
-- carrying on around past the hit.
local SWEEP_SET: Pose = table.clone(GUARD)
SWEEP_SET.hip, SWEEP_SET.knee, SWEEP_SET.spin, SWEEP_SET.drop = Vector3.new(-20, 0, 30), 0, -45, 0.2
SWEEP_SET.leftHip, SWEEP_SET.leftKnee, SWEEP_SET.leftAnkle = 20, -40, 20
local SWEEP: Pose = table.clone(GUARD)
SWEEP.right, SWEEP.elbow, SWEEP.left, SWEEP.leftElbow = Vector3.new(20, 0, 85), 10, Vector3.new(20, 0, -85), 10
SWEEP.hip, SWEEP.knee, SWEEP.spin, SWEEP.drop, SWEEP.lean = Vector3.new(10, 0, 45), -5, 80, 0.3, 15
SWEEP.leftHip, SWEEP.leftKnee, SWEEP.leftAnkle = 35, -70, 35
local SWEEP_THROUGH: Pose = table.clone(SWEEP)
SWEEP_THROUGH.hip, SWEEP_THROUGH.spin, SWEEP_THROUGH.lean = Vector3.new(0, 0, 25), 120, 5
-- The left foot's offset from the root joint, which the spin turns around.
local PIVOT = CFrame.new(-0.5, 0, 0)

-- Sword out in front. The swipes hold it flat at chest height, the hand tipped back so the blade trails the arm
-- by 30 degrees, and sweep it level across the front with the body wound around it and the free arm thrown
-- back, carrying on past (shoulder and elbow angles solved on an R15 rig for the blade's height, flatness and
-- heading).
local SWORD_REST: Pose = { right = Vector3.new(40, 0, 15), elbow = 30, lean = 0, twist = 0 }
-- Two-handed weapons rest with the right hand in before the body, where the left can reach the grip.
local SWEEP_REST: Pose = { right = Vector3.new(55, 0, -25), elbow = 55, lean = 0, twist = 0 }
local SWIPE_RIGHT: Pose = {
	right = Vector3.new(-179, -36, 86),
	elbow = 12,
	wrist = -60,
	left = Vector3.new(60, 0, 25),
	leftElbow = 40,
	lean = 0,
	twist = -45,
}
local SWIPE_LEFT: Pose = {
	right = Vector3.new(19, -53, -84),
	elbow = 20,
	wrist = -60,
	left = Vector3.new(-30, 0, -50),
	leftElbow = 15,
	lean = 12,
	twist = 45,
}
local SWIPE_LEFT_THROUGH: Pose = table.clone(SWIPE_LEFT)
SWIPE_LEFT_THROUGH.right, SWIPE_LEFT_THROUGH.elbow = Vector3.new(16, -33, -84), 23
SWIPE_LEFT_THROUGH.lean, SWIPE_LEFT_THROUGH.twist = 15, 55
-- The backhand winds up across to the left with the blade trailing the other way.
local BACKHAND_SET: Pose = table.clone(SWIPE_LEFT)
BACKHAND_SET.right, BACKHAND_SET.elbow, BACKHAND_SET.lean = Vector3.new(176, 76, -100), 23, 0
local BACKHAND: Pose = table.clone(SWIPE_RIGHT)
BACKHAND.right, BACKHAND.elbow = Vector3.new(17, 42, 60), 24
BACKHAND.left, BACKHAND.leftElbow = Vector3.new(45, 0, 30), 30
BACKHAND.lean, BACKHAND.twist = 12, -50
local BACKHAND_THROUGH: Pose = table.clone(BACKHAND)
BACKHAND_THROUGH.right, BACKHAND_THROUGH.lean, BACKHAND_THROUGH.twist = Vector3.new(17, 31, 57), 15, -60
-- The chop reuses the hard blow's hop and squash, a little deeper.
local CHOP_SLAM: Pose = crouch(table.clone(HAMMER_SLAM), 40)
CHOP_SLAM.lean = 45

-- The spear in both hands in a left-foot-forward stance: the chest stays turned right so the haft crosses before it
-- and the left hand can hold it, drawn back by the ribs and driven out along its own line on a lunge. The third draws
-- further and lunges further. Angles solved on an R15 rig for the hand's place and the haft's heading.
local SPEAR_REST: Pose = { right = Vector3.new(-17, 35, -22), elbow = 60, wrist = 22, lean = 0, twist = -25 }
local THRUST_SET: Pose = { right = Vector3.new(-59, 40, 14), elbow = 78, wrist = 30, lean = -6, twist = -35 }
local THRUST: Pose = { right = Vector3.new(28, 13, -46), elbow = 23, wrist = 3, lean = 14, twist = -35, lunge = 0.7 }
local THRUST_BACK: Pose =
	{ right = Vector3.new(-5, 34, -31), elbow = 60, wrist = 7, lean = 5, twist = -30, lunge = 0.2 }
local THRUST_HIGH_SET: Pose = { right = Vector3.new(-89, 42, 25), elbow = 119, wrist = 6, lean = -4, twist = -35 }
local THRUST_DEEP_SET: Pose =
	crouch({ right = Vector3.new(-74, 41, 37), elbow = 60, wrist = 53, lean = -10, twist = -50 }, 15)
local THRUST_DEEP: Pose =
	crouch({ right = Vector3.new(49, 26, -45), elbow = 0, wrist = 15, lean = 20, twist = -50, lunge = 1 }, 15)

-- Two-handed sweeps (Greatsword, Halberd): both hands stay before the chest where the left can hold on, and the body
-- turning carries the blade flat from one side to the other. Angles solved on an R15 rig.
local GREATSWORD_REST: Pose = { right = Vector3.new(39, 19, -48), elbow = 35, wrist = -18, lean = 0, twist = 0 }
-- The halberd at rest with its head forward and raised, the chest a little turned so the haft crosses it.
local HALBERD_REST: Pose = { right = Vector3.new(2, 36, -28), elbow = 54, wrist = -22, lean = 0, twist = -20 }
local TWO_SET: Pose = { right = Vector3.new(-3, -13, -80), elbow = 49, wrist = -12, lean = -4, twist = -55 }
local TWO_LAND: Pose = { right = Vector3.new(13, -48, -75), elbow = 0, wrist = -74, lean = 12, twist = 45 }
local TWO_THROUGH: Pose = { right = Vector3.new(17, -40, -73), elbow = 0, wrist = -80, lean = 15, twist = 60 }
local TWO_BACK_SET: Pose = { right = Vector3.new(18, -40, -74), elbow = 0, wrist = -84, lean = -4, twist = 55 }
local TWO_BACK_LAND: Pose = { right = Vector3.new(2, -44, -79), elbow = 13, wrist = -26, lean = 12, twist = -45 }
local TWO_BACK_THROUGH: Pose = { right = Vector3.new(-4, -25, -83), elbow = 43, wrist = -23, lean = 15, twist = -60 }

-- The biggest sweep starts wound right round, low, and carries further past.
local SWEEP_WIDE_SET: Pose = crouch(table.clone(TWO_SET), 15)
SWEEP_WIDE_SET.twist, SWEEP_WIDE_SET.lean = -70, -6
local SWEEP_WIDE: Pose = crouch(table.clone(TWO_LAND), 20)
SWEEP_WIDE.twist = 60
local SWEEP_WIDE_THROUGH: Pose = crouch(table.clone(TWO_THROUGH), 10)
SWEEP_WIDE_THROUGH.twist = 75

-- The Flail's one-handed biggest sweep, on the sword's swipes.
local FLAIL_WIDE_SET: Pose = crouch(table.clone(SWIPE_RIGHT), 15)
FLAIL_WIDE_SET.twist, FLAIL_WIDE_SET.lean = -70, -6
local FLAIL_WIDE: Pose = crouch(table.clone(SWIPE_LEFT), 20)
FLAIL_WIDE.twist = 60
local FLAIL_WIDE_THROUGH: Pose = crouch(table.clone(SWIPE_LEFT_THROUGH), 10)
FLAIL_WIDE_THROUGH.twist = 75

-- Both daggers before the chest, blades up (forearms level). Each stab tips its blade forward at the wrist, swings the hand back behind the torso as far as the thrust goes forward, drives it
-- straight out on a lunge with the body turning behind it and the other hand pulled in as a guard, pulls it back still
-- pointing forward (`back`), and only then tips it up again; the third does all that with both.
local STAB_WRIST = -80
local DAGGER_REST: Pose = {
	right = Vector3.new(50, 0, 15),
	elbow = 40,
	wrist = 0,
	left = Vector3.new(50, 0, -15),
	leftElbow = 40,
	leftWrist = 0,
	lean = 0,
	twist = 0,
}
local STAB_R_SET: Pose = table.clone(DAGGER_REST)
STAB_R_SET.wrist = STAB_WRIST
local STAB_R_DRAW: Pose = table.clone(STAB_R_SET)
STAB_R_DRAW.right, STAB_R_DRAW.elbow, STAB_R_DRAW.wrist = Vector3.new(-85, 0, 18), 5, 56
STAB_R_DRAW.lean, STAB_R_DRAW.twist, STAB_R_DRAW.lunge = -30, -30, -0.25
local STAB_R: Pose = table.clone(DAGGER_REST)
STAB_R.right, STAB_R.elbow, STAB_R.wrist = Vector3.new(85, 0, 22), 5, -59
STAB_R.left, STAB_R.leftElbow = Vector3.new(35, 0, -15), 95
STAB_R.lean, STAB_R.twist, STAB_R.lunge = 28, 25, 0.2
local STAB_R_THROUGH: Pose = table.clone(STAB_R)
STAB_R_THROUGH.right, STAB_R_THROUGH.elbow = Vector3.new(90, 0, 28), 0
STAB_R_THROUGH.lean, STAB_R_THROUGH.twist, STAB_R_THROUGH.lunge = 30, 30, 0.25
STAB_R_THROUGH.wrist = -57
local STAB_L_SET: Pose = table.clone(DAGGER_REST)
STAB_L_SET.leftWrist = STAB_WRIST
local STAB_L_DRAW: Pose = table.clone(STAB_L_SET)
STAB_L_DRAW.left, STAB_L_DRAW.leftElbow, STAB_L_DRAW.leftWrist = Vector3.new(-85, 0, -18), 5, 56
STAB_L_DRAW.lean, STAB_L_DRAW.twist, STAB_L_DRAW.lunge = -30, 30, -0.25
local STAB_L: Pose = table.clone(DAGGER_REST)
STAB_L.left, STAB_L.leftElbow, STAB_L.leftWrist = Vector3.new(85, 0, -22), 5, -59
STAB_L.right, STAB_L.elbow = Vector3.new(35, 0, 15), 95
STAB_L.lean, STAB_L.twist, STAB_L.lunge = 28, -25, 0.2
local STAB_L_THROUGH: Pose = table.clone(STAB_L)
STAB_L_THROUGH.left, STAB_L_THROUGH.leftElbow = Vector3.new(90, 0, -28), 0
STAB_L_THROUGH.lean, STAB_L_THROUGH.twist, STAB_L_THROUGH.lunge = 30, -30, 0.25
STAB_L_THROUGH.leftWrist = -57
local STAB_BOTH_SET: Pose = table.clone(DAGGER_REST)
STAB_BOTH_SET.wrist, STAB_BOTH_SET.leftWrist = STAB_WRIST, STAB_WRIST
local STAB_BOTH_DRAW: Pose = table.clone(STAB_BOTH_SET)
STAB_BOTH_DRAW.right, STAB_BOTH_DRAW.elbow, STAB_BOTH_DRAW.wrist = Vector3.new(-85, 0, 18), 5, 52
STAB_BOTH_DRAW.left, STAB_BOTH_DRAW.leftElbow, STAB_BOTH_DRAW.leftWrist = Vector3.new(-85, 0, -18), 5, 52
STAB_BOTH_DRAW.lean, STAB_BOTH_DRAW.lunge = -35, -0.3
local STAB_BOTH: Pose = table.clone(STAB_BOTH_SET)
STAB_BOTH.right, STAB_BOTH.elbow = Vector3.new(85, 0, -6), 5
STAB_BOTH.left, STAB_BOTH.leftElbow = Vector3.new(85, 0, 6), 5
STAB_BOTH.lean, STAB_BOTH.lunge = 32, 0.25
STAB_BOTH.wrist, STAB_BOTH.leftWrist = -55, -55
local STAB_BOTH_THROUGH: Pose = table.clone(STAB_BOTH)
STAB_BOTH_THROUGH.right, STAB_BOTH_THROUGH.elbow = Vector3.new(90, 0, -8), 0
STAB_BOTH_THROUGH.left, STAB_BOTH_THROUGH.leftElbow = Vector3.new(90, 0, 8), 0
STAB_BOTH_THROUGH.lean, STAB_BOTH_THROUGH.lunge = 34, 0.3
STAB_BOTH_THROUGH.wrist, STAB_BOTH_THROUGH.leftWrist = -53, -53

local THROW_REST: Pose = { right = Vector3.new(15, 0, 10), elbow = 20, lean = 0, twist = 0 }
local THROW_COCKED: Pose = { right = Vector3.new(160, 0, 15), elbow = 100, lean = -10, twist = -20 }
local THROW_RELEASE: Pose = { right = Vector3.new(80, 0, 0), elbow = 0, lean = 15, twist = 15 }

-- The wand held upright before the chest (forearm level), tipped back on the set-up and flicked forward past
-- level at the release. The wand stands square to the hand, so a negative wrist tips it forward here.
local CAST_REST: Pose = { right = Vector3.new(50, 0, 10), elbow = 40, wrist = 0, lean = 0, twist = 0 }
local CAST_SET: Pose = { right = Vector3.new(60, 0, 10), elbow = 55, wrist = 30, lean = -3, twist = 0 }
local CAST_FLICK: Pose = { right = Vector3.new(75, 0, 5), elbow = 15, wrist = -60, lean = 5, twist = 5 }
local CAST_OVER: Pose = { right = Vector3.new(72, 0, 5), elbow = 18, wrist = -70, lean = 6, twist = 5 }

-- The Sunbeam Staff upright before the chest, its head tilting forward while its beam burns (`channels`).
local STAFF_REST: Pose = { right = Vector3.new(45, 0, 12), elbow = 45, wrist = 0, lean = 0, twist = 0 }
local STAFF_CAST: Pose = { right = Vector3.new(50, 0, 10), elbow = 40, wrist = -45, lean = 4, twist = 0 }

-- One attack: an optional anticipation, the set-up pose, where it lands, an optional follow-through past it, the
-- pose it starts from and returns to, and the seconds it takes to get back.
type Move = { wind: Pose?, set: Pose, land: Pose, over: Pose?, back: Pose?, rest: Pose, recover: number }
-- Each motion's moves, one per chain step in turn; idle holds the first one's rest. Melee motions have three.
local MOVES: { [string]: { Move } } = {
	Overhead = {
		{ set = BLOW_SET, land = BLOW, over = BLOW_BACK, rest = MELEE_REST, recover = 0.25 },
		{ set = CROSS_BLOW_SET, land = CROSS_BLOW, over = BLOW_BACK, rest = MELEE_REST, recover = 0.25 },
		{
			wind = HAMMER_DIP,
			set = HAMMER_RAISED,
			land = HAMMER_SLAM,
			over = HAMMER_BOUNCE,
			rest = MELEE_REST,
			recover = 0.45,
		},
	},
	Punch = {
		{ set = JAB_SET, land = JAB, over = JAB_BACK, rest = GUARD, recover = 0.25 },
		{ set = CROSS_SET, land = CROSS, over = CROSS_BACK, rest = GUARD, recover = 0.3 },
		{ set = SWEEP_SET, land = SWEEP, over = SWEEP_THROUGH, rest = GUARD, recover = 0.4 },
	},
	Slash = {
		{ set = SWIPE_RIGHT, land = SWIPE_LEFT, over = SWIPE_LEFT_THROUGH, rest = SWORD_REST, recover = 0.25 },
		{ set = BACKHAND_SET, land = BACKHAND, over = BACKHAND_THROUGH, rest = SWORD_REST, recover = 0.25 },
		{
			wind = HAMMER_DIP,
			set = HAMMER_RAISED,
			land = CHOP_SLAM,
			over = HAMMER_BOUNCE,
			rest = SWORD_REST,
			recover = 0.4,
		},
	},
	Thrust = {
		{ set = THRUST_SET, land = THRUST, over = THRUST_BACK, rest = SPEAR_REST, recover = 0.2 },
		{ set = THRUST_HIGH_SET, land = THRUST, over = THRUST_BACK, rest = SPEAR_REST, recover = 0.2 },
		{ set = THRUST_DEEP_SET, land = THRUST_DEEP, over = THRUST_BACK, rest = SPEAR_REST, recover = 0.35 },
	},
	Sweep = {
		{ set = SWIPE_RIGHT, land = SWIPE_LEFT, over = SWIPE_LEFT_THROUGH, rest = SWEEP_REST, recover = 0.4 },
		{ set = BACKHAND_SET, land = BACKHAND, over = BACKHAND_THROUGH, rest = SWEEP_REST, recover = 0.4 },
		{ set = FLAIL_WIDE_SET, land = FLAIL_WIDE, over = FLAIL_WIDE_THROUGH, rest = SWEEP_REST, recover = 0.6 },
	},
	GreatSweep = {
		{ set = TWO_SET, land = TWO_LAND, over = TWO_THROUGH, rest = GREATSWORD_REST, recover = 0.4 },
		{ set = TWO_BACK_SET, land = TWO_BACK_LAND, over = TWO_BACK_THROUGH, rest = GREATSWORD_REST, recover = 0.4 },
		{ set = SWEEP_WIDE_SET, land = SWEEP_WIDE, over = SWEEP_WIDE_THROUGH, rest = GREATSWORD_REST, recover = 0.6 },
	},
	HalberdSweep = {
		{ set = TWO_SET, land = TWO_LAND, over = TWO_THROUGH, rest = HALBERD_REST, recover = 0.4 },
		{ set = TWO_BACK_SET, land = TWO_BACK_LAND, over = TWO_BACK_THROUGH, rest = HALBERD_REST, recover = 0.4 },
		{ set = SWEEP_WIDE_SET, land = SWEEP_WIDE, over = SWEEP_WIDE_THROUGH, rest = HALBERD_REST, recover = 0.6 },
	},
	Stab = {
		{
			wind = STAB_R_SET,
			set = STAB_R_DRAW,
			land = STAB_R,
			over = STAB_R_THROUGH,
			back = STAB_R_SET,
			rest = DAGGER_REST,
			recover = 0.13,
		},
		{
			wind = STAB_L_SET,
			set = STAB_L_DRAW,
			land = STAB_L,
			over = STAB_L_THROUGH,
			back = STAB_L_SET,
			rest = DAGGER_REST,
			recover = 0.13,
		},
		{
			wind = STAB_BOTH_SET,
			set = STAB_BOTH_DRAW,
			land = STAB_BOTH,
			over = STAB_BOTH_THROUGH,
			back = STAB_BOTH_SET,
			rest = DAGGER_REST,
			recover = 0.24,
		},
	},
	Slam = {
		{ set = MAUL_SET, land = MAUL_SWING, over = MAUL_THROUGH, rest = MAUL_REST, recover = 0.6 },
		{ set = MAUL_BACK_SET, land = MAUL_BACK_SWING, over = MAUL_BACK_THROUGH, rest = MAUL_REST, recover = 0.6 },
	},
	Throw = { { set = THROW_COCKED, land = THROW_RELEASE, rest = THROW_REST, recover = 0.3 } },
	Cast = { { set = CAST_SET, land = CAST_FLICK, over = CAST_OVER, rest = CAST_REST, recover = 0.2 } },
}
for id, stats in Config.WEAPONS do
	local moves = MOVES[WeaponRules.motionOf(stats)]
	local steps = if stats.chain then #stats.chain else 1
	assert(moves == nil or #moves == 1 or #moves == steps, `{id}: needs a chain of {moves and #moves}`)
end

-- Dips early in the windup (if the move has a wind), sets up over most of the rest, then snaps out to land at
-- `windup`; overshoots early in the recovery and settles back (by way of `back`, if the move has one).
local function keysOf(move: Move, windup: number): { Key }
	local keys: { Key } = { { at = 0, pose = move.rest } }
	if move.wind then
		table.insert(keys, { at = windup * 0.3, pose = move.wind })
	end
	table.insert(keys, { at = windup * (if move.wind then 0.7 else 0.6), pose = move.set })
	table.insert(keys, { at = windup, pose = move.land, curve = "in" })
	if move.over then
		table.insert(keys, { at = windup + move.recover * 0.35, pose = move.over, curve = "out" })
	end
	if move.back then
		table.insert(keys, { at = windup + move.recover * 0.7, pose = move.back })
	end
	table.insert(keys, { at = windup + move.recover, pose = move.rest })
	return keys
end

-- Shoot recoil: the arm kicks up this many degrees and settles over RECOIL_TIME seconds.
local RECOIL_ANGLE = 10
local RECOIL_TIME = 0.12
-- Seconds another player's arm keeps their last shot's pitch before lowering back to level.
local AIM_HOLD = 1.5
-- Higher turns the arm to a new pitch faster.
local AIM_EASE = 15
-- Share of the aim's pitch a casting arm follows.
local CAST_PITCH_SHARE = 0.5
-- Share of the time until the next shot (or the next attack) a crossbow takes to cock again.
local RECOCK_SHARE = 0.85
-- Draw: the bow arm (straight, angled in before the chest), the share of the time until the next shot after which
-- the draw hand is back at the string and has drawn it fully, where the hand flies after letting go (in the bow's
-- space) and which way the drawing elbow points (in the torso's space: out to the left, a little down and back).
local BOW_ARM = Vector3.new(90, 0, -30)
local BOW_LET_GO = 0.15
local BOW_REACHED = 0.45
local BOW_DRAWN = 0.9
local BOW_FOLLOW = Vector3.new(-0.3, 0.1, 0.5)
local BOW_ELBOW = Vector3.new(-1, -0.4, 0.5)
-- Degrees the drawing elbow bends at most.
local ELBOW_MAX = 150
-- A left hand on a haft: studs each sample slides along it, least studs between the two hands, studs it keeps off the
-- torso, and the share of the arm's length it uses at most.
local HAFT_STEP = 0.1
local HAFT_HANDS_APART = 0.55
local HAFT_BODY_CLEAR = 0.15
local HAFT_REACH_SHARE = 0.98
-- Studs per second of ground speed above which a player counts as moving, and how fast the legs fade between
-- the pose and the walk (higher is faster).
local MOVING_SPEED = 2
local LEGS_EASE = 12

-- Channel: seconds after the last pulse's clock the staff stays tilted, and how fast it tilts (higher is faster).
local CHANNEL_HOLD = 0.15
local CHANNEL_EASE = 16

-- Share of its speed a Flail's ball keeps each frame, and the longest frame it simulates.
local FLAIL_KEEP = 0.97
local FLAIL_MAX_STEP = 1 / 30

-- Clockwork (WeaponModel.turnCogs): how far a weapon's cog clicks round per strike and how long a click takes, and
-- how fast it spins (strikes' worth per second) while a beam burns.
local COG_CLICK = math.pi / 4
local COG_CLICK_TIME = 0.18
local COG_CHANNEL = 4

local WeaponAnimator = {}

-- Each player's Flail ball, in world space, now and last frame.
type FlailBall = { ball: Vector3, previous: Vector3 }
local flails: { [Player]: FlailBall } = {}
local localAttackAt = -math.huge
local localStep: number? = nil
-- Each player's current arm pitch in degrees, eased toward their aim.
local pitches: { [Player]: number } = {}
-- Each player's staff tilt (0 upright, 1 tipped forward to cast), eased so a stream of pulses holds it steady.
local channels: { [Player]: number } = {}
-- Each player's crossbow or bow draw last posed (1 = cocked or drawn), so a ready one isn't posed every frame.
local draws: { [Player]: number } = {}
-- Each player's legs' share left to Roblox's walk (1 while moving), eased so they don't snap.
local walking: { [Player]: number } = {}
-- Each weapon's move keys by chain step, built on first use, and each motion's idle pose, so idle frames
-- allocate nothing.
local motionKeys: { [Types.WeaponId]: { [number]: { Key } } } = {}
local idles: { [string]: Sampled } = {}
-- Each player's emote start (EmoteAt) this client saw end, so it doesn't play again; and the tool hidden for one.
local emoteEnded: { [Player]: number } = {}
local hiddenTools: { [Player]: Instance } = {}
local emoteEndedListener: (() -> ())? = nil
-- Each player's weapon cog: the attack it last saw, the clicks done before it, that attack's strikes and the angle
-- last posed (so a still cog isn't posed every frame).
type CogTurn = { at: unknown, base: number, strikes: number, angle: number }
local cogTurns: { [Player]: CogTurn } = {}

-- Starts the user's own attack animation now, before the server confirms it, as the next in its chain for a
-- weapon attacking every `interval` seconds.
function WeaponAnimator.attacked(interval: number): number
	local now = workspace:GetServerTimeNow()
	local step = WeaponRules.chainStep(localStep, now - localAttackAt, interval)
	localStep, localAttackAt = step, now
	return step
end

local function ease(alpha: number, curve: ("in" | "out")?): number
	if curve == "in" then
		return alpha * alpha
	elseif curve == "out" then
		return 1 - (1 - alpha) * (1 - alpha)
	end
	return alpha * alpha * (3 - 2 * alpha)
end

-- Turns `player`'s weapon cog: a quick click per strike of the attack at `attackAt` (`since` seconds ago), and a
-- steady spin `channel` of full speed while a beam burns. In low detail posed only about 10 times a second and near
-- the camera (LowMotion.due).
local function turnCog(
	player: Player,
	tool: Instance,
	link: Types.WeaponLink,
	attackAt: unknown,
	since: number,
	channel: number,
	dt: number
)
	local state = cogTurns[player]
	if not state then
		state = { at = attackAt, base = 0, strikes = #link.strikes, angle = math.huge }
		cogTurns[player] = state
	end
	if attackAt ~= state.at then
		state.base += state.strikes
		state.at = attackAt
	end
	state.strikes = #link.strikes
	state.base += channel * COG_CHANNEL * dt
	local clicks = state.base
	for _, strike in link.strikes do
		clicks += ease(math.clamp((since - strike.at) / COG_CLICK_TIME, 0, 1), "out")
	end
	local angle = -clicks * COG_CLICK
	local handle = tool:FindFirstChild("Handle")
	if
		angle ~= state.angle and (not handle or not handle:IsA("BasePart") or LowMotion.due(player, handle.Position))
	then
		state.angle = angle
		WeaponModel.turnCogs(tool, angle)
	end
end

local function angles(degrees: Vector3): CFrame
	return CFrame.Angles(math.rad(degrees.X), math.rad(degrees.Y), math.rad(degrees.Z))
end

local function bend(degrees: number): CFrame
	return CFrame.Angles(math.rad(degrees), 0, 0)
end

-- `alpha` of the way from `a` to `b`, each joint turning the short way round. A joint only one of them sets
-- keeps that one's angle and fades between it and Roblox's; lean, twist and the root's offsets count nil as 0.
local function mix(a: Pose, b: Pose, alpha: number): Sampled
	local joints: { [string]: CFrame } = {}
	local weight: { [string]: number } = {}
	local function blend(name: string, x: CFrame?, y: CFrame?)
		if x and y then
			joints[name], weight[name] = x:Lerp(y, alpha), 1
		elseif x then
			joints[name], weight[name] = x, 1 - alpha
		elseif y then
			joints[name], weight[name] = y, alpha
		end
	end
	local function vector(name: string, x: Vector3?, y: Vector3?)
		blend(name, x and angles(x), y and angles(y))
	end
	local function number(name: string, x: number?, y: number?)
		blend(name, x and bend(x), y and bend(y))
	end
	local function zeroed(x: number?, y: number?): number
		return (x or 0) + ((y or 0) - (x or 0)) * alpha
	end
	local function root(pose: Pose): CFrame?
		if pose.spin == nil and pose.drop == nil and pose.lunge == nil then
			return nil
		end
		local turn = CFrame.Angles(0, math.rad(pose.spin or 0), 0)
		return CFrame.new(0, -(pose.drop or 0), -(pose.lunge or 0)) * PIVOT * turn * PIVOT:Inverse()
	end
	vector("right", a.right, b.right)
	number("elbow", a.elbow, b.elbow)
	number("wrist", a.wrist, b.wrist)
	vector("left", a.left, b.left)
	number("leftElbow", a.leftElbow, b.leftElbow)
	number("leftWrist", a.leftWrist, b.leftWrist)
	vector("hip", a.hip, b.hip)
	number("knee", a.knee, b.knee)
	number("ankle", a.ankle, b.ankle)
	number("leftHip", a.leftHip, b.leftHip)
	number("leftKnee", a.leftKnee, b.leftKnee)
	number("leftAnkle", a.leftAnkle, b.leftAnkle)
	blend("root", root(a), root(b))
	return { joints = joints, weight = weight, lean = zeroed(a.lean, b.lean), twist = zeroed(a.twist, b.twist) }
end

-- The pose `age` seconds into `keys`, or nil before it starts or after it ends.
local function sample(keys: { Key }, age: number): Sampled?
	if age < 0 or age > keys[#keys].at then
		return nil
	end
	for i = 2, #keys do
		local from, to = keys[i - 1], keys[i]
		if age <= to.at then
			return mix(from.pose, to.pose, ease((age - from.at) / (to.at - from.at), to.curve))
		end
	end
	return nil
end

-- A rig joint with a Transform: a Motor6D, or an AnimationConstraint on avatars with the newer joints.
type Joint = { Transform: CFrame }

local function motor(character: Model, part: string, name: string): Joint?
	local holder = character:FindFirstChild(part)
	local joint = holder and holder:FindFirstChild(name)
	if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then
		return joint :: any
	end
	return nil
end

local function age(at: unknown, now: number): number
	return if typeof(at) == "number" then now - at else math.huge
end

-- Degrees a player's right arm should pitch: the user's own camera, or another player's last shot.
local function aimPitch(player: Player, sinceAttack: number): number
	if player == Players.LocalPlayer then
		if player:GetAttribute("InspectCamera") == true then
			return 0 -- the Studio inspect camera orbits; the arm must not follow it
		end
		return WeaponRules.pitch(workspace.CurrentCamera.CFrame.LookVector)
	end
	local pitch = player:GetAttribute(WeaponRules.ATTR.AimPitch)
	local recent = sinceAttack < AIM_HOLD
	return if recent and typeof(pitch) == "number" then pitch else 0
end

-- How cocked a crossbow is `since` seconds into an attack of `link`: 0 at each shot, back to 1 before the next.
local function drawOf(link: Types.WeaponLink, since: number): number
	local draw = 1
	for i, strike in link.strikes do
		local after = since - strike.at
		if after >= 0 then
			local nextAt = if link.strikes[i + 1] then link.strikes[i + 1].at else link.interval
			draw = math.clamp(after / math.max((nextAt - strike.at) * RECOCK_SHARE, 0.01), 0, 1)
		end
	end
	return draw
end

-- A joint's offsets on each side: Part1 = Part0 * c0 * Transform * c1:Inverse().
local function offsets(joint: any): (CFrame, CFrame)
	if joint:IsA("Motor6D") then
		return joint.C0, joint.C1
	end
	local a0, a1 = joint.Attachment0, joint.Attachment1
	return if a0 then a0.CFrame else CFrame.identity, if a1 then a1.CFrame else CFrame.identity
end

-- The rotation turning unit `from` onto unit `to`.
local function turnOnto(from: Vector3, to: Vector3): CFrame
	local axis = from:Cross(to)
	if axis.Magnitude < 1e-6 then
		return CFrame.identity
	end
	return CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(from:Dot(to), -1, 1)))
end

-- Poses `character`'s left arm so its grip reaches `target` (in the UpperTorso's space, or as near as the arm
-- reaches), the elbow bent just enough and turned toward BOW_ELBOW. Leaves a rig lacking a joint alone.
local function reachTo(character: Model, target: Vector3)
	local shoulder = motor(character, "LeftUpperArm", "LeftShoulder")
	local elbow = motor(character, "LeftLowerArm", "LeftElbow")
	local wrist = motor(character, "LeftHand", "LeftWrist")
	local hand = character:FindFirstChild("LeftHand")
	local grip = hand and hand:FindFirstChild("LeftGripAttachment")
	if not shoulder or not elbow or not wrist or not grip or not grip:IsA("Attachment") then
		return
	end
	local s0, s1 = offsets(shoulder)
	local e0, e1 = offsets(elbow)
	local w0, w1 = offsets(wrist)
	-- In the shoulder's own (turning) frame: the elbow, and the grip once the elbow bends `degrees`.
	local toElbow = s1:Inverse() * e0
	local toGrip = (e1:Inverse() * w0 * w1:Inverse() * grip.CFrame).Position
	local function gripAt(degrees: number): Vector3
		return toElbow * CFrame.Angles(math.rad(degrees), 0, 0) * toGrip
	end
	local goal = s0:PointToObjectSpace(target)
	local want = goal.Magnitude
	local lo, hi = 0, ELBOW_MAX
	if gripAt(lo).Magnitude <= want then
		hi = lo
	elseif gripAt(hi).Magnitude < want then
		-- Bending shortens the arm: halve the range toward the bend that reaches.
		for _ = 1, 12 do
			local mid = (lo + hi) / 2
			if gripAt(mid).Magnitude > want then
				lo = mid
			else
				hi = mid
			end
		end
	end
	local reach = gripAt(hi)
	local onto = goal.Unit
	local turn = turnOnto(reach.Unit, onto)
	-- Roll about the shoulder-to-hand line so the elbow points as near BOW_ELBOW as it can.
	local elbowAt = turn * toElbow.Position
	local across = elbowAt - onto * elbowAt:Dot(onto)
	local pole = BOW_ELBOW - onto * BOW_ELBOW:Dot(onto)
	local roll = math.atan2(onto:Dot(across:Cross(pole)), across:Dot(pole))
	shoulder.Transform = CFrame.fromAxisAngle(onto, roll) * turn
	elbow.Transform = CFrame.Angles(math.rad(hi), 0, 0)
	wrist.Transform = CFrame.identity
end

-- The bow held out pitched `pitch` degrees and its string drawn `since` seconds after a shot of `link` (math.huge
-- = long ago: fully drawn), the left hand on the string or reaching for it.
local function drawBow(player: Player, tool: Tool, link: Types.WeaponLink, since: number, pitch: number)
	local character = player.Character :: Model
	local shoulder = motor(character, "RightUpperArm", "RightShoulder")
	local elbow = motor(character, "RightLowerArm", "RightElbow")
	local wrist = motor(character, "RightHand", "RightWrist")
	local hand = character:FindFirstChild("RightHand")
	local grip = hand and hand:FindFirstChild("RightGrip")
	if not shoulder or not elbow or not wrist or not grip or not grip:IsA("Weld") then
		return
	end
	local arm = CFrame.Angles(math.rad(pitch), 0, 0) * angles(BOW_ARM)
	shoulder.Transform, elbow.Transform, wrist.Transform = arm, CFrame.identity, CFrame.identity
	-- The bow (the Handle) in the UpperTorso's space, through the arm just posed.
	local s0, s1 = offsets(shoulder)
	local e0, e1 = offsets(elbow)
	local w0, w1 = offsets(wrist)
	local bow = s0 * arm * s1:Inverse() * e0 * e1:Inverse() * w0 * w1:Inverse() * grip.C0 * grip.C1:Inverse()

	local first = link.strikes[1]
	local cycle = math.max((link.interval - first.at) * BOW_DRAWN, 0.05)
	local phase = if since < first.at then 1 else math.clamp((since - first.at) / cycle, 0, 1)
	local limb = WeaponModel.bowLimb(tool)
	local rest, drawn = WeaponModel.bowNock(0, limb), WeaponModel.bowNock(1, limb)
	local pull, held, nocked = 0, drawn, false
	if phase < BOW_LET_GO then
		held = drawn:Lerp(drawn + BOW_FOLLOW, ease(phase / BOW_LET_GO, "out"))
	elseif phase < BOW_REACHED then
		held = (drawn + BOW_FOLLOW):Lerp(rest, ease((phase - BOW_LET_GO) / (BOW_REACHED - BOW_LET_GO)))
	else
		pull = ease((phase - BOW_REACHED) / (1 - BOW_REACHED))
		held, nocked = rest:Lerp(drawn, pull), true
	end
	-- Fully drawn and nocked is posed once.
	local posed = if nocked then pull else -1
	if posed < 1 or draws[player] ~= 1 then
		WeaponModel.poseBow(tool, pull, nocked)
		draws[player] = posed
	end
	reachTo(character, bow * held)
end

-- `side` ("Right" or "Left") hand in the UpperTorso's space, through its arm as posed, or nil on a rig lacking a joint.
local function handFrame(character: Model, side: string): CFrame?
	local shoulder = motor(character, `{side}UpperArm`, `{side}Shoulder`)
	local elbow = motor(character, `{side}LowerArm`, `{side}Elbow`)
	local wrist = motor(character, `{side}Hand`, `{side}Wrist`)
	if not shoulder or not elbow or not wrist then
		return nil
	end
	local s0, s1 = offsets(shoulder)
	local e0, e1 = offsets(elbow)
	local w0, w1 = offsets(wrist)
	return s0
		* shoulder.Transform
		* s1:Inverse()
		* e0
		* elbow.Transform
		* e1:Inverse()
		* w0
		* wrist.Transform
		* w1:Inverse()
end

-- The held tool's Handle in the UpperTorso's space, through the right arm as posed.
local function handleFrame(character: Model): CFrame?
	local hand = character:FindFirstChild("RightHand")
	local grip = hand and hand:FindFirstChild("RightGrip")
	local right = handFrame(character, "Right")
	if not right or not grip or not grip:IsA("Weld") then
		return nil
	end
	return right * grip.C0 * grip.C1:Inverse()
end

-- Puts the left hand on a two-handed weapon's haft, through the right arm as posed: at its favourite spot or, sliding
-- along the haft, the nearest one the arm reaches outside the torso (the least bad one if there's none).
local function holdHaft(character: Model, grip: WeaponModel.LeftGrip)
	local handle = handleFrame(character)
	local shoulder = motor(character, "LeftUpperArm", "LeftShoulder")
	local elbow = motor(character, "LeftLowerArm", "LeftElbow")
	local wrist = motor(character, "LeftHand", "LeftWrist")
	local hand = character:FindFirstChild("LeftHand")
	local gripAttachment = hand and hand:FindFirstChild("LeftGripAttachment")
	local torso = character:FindFirstChild("UpperTorso")
	if
		not handle
		or not shoulder
		or not elbow
		or not wrist
		or not gripAttachment
		or not gripAttachment:IsA("Attachment")
		or not torso
		or not torso:IsA("BasePart")
	then
		return
	end
	local s0, s1 = offsets(shoulder)
	local e0, e1 = offsets(elbow)
	local w0, w1 = offsets(wrist)
	local reach = (s1:Inverse() * e0).Position.Magnitude
		+ (e1:Inverse() * w0 * w1:Inverse() * gripAttachment.CFrame).Position.Magnitude
	local sideOut = torso.Size.X / 2 + HAFT_BODY_CLEAR
	local frontOut = -(torso.Size.Z / 2 + HAFT_BODY_CLEAR)
	local function badness(point: Vector3): number
		local over = math.max((point - s0.Position).Magnitude - reach * HAFT_REACH_SHARE, 0)
		local inside = math.min(sideOut - math.abs(point.X), point.Z - frontOut, torso.Size.Y / 2 - math.abs(point.Y))
		return over + math.max(inside, 0)
	end
	local best, bestBadness = handle * Vector3.new(0, 0, grip.at), math.huge
	for step = 0, math.ceil((grip.high - grip.low) / HAFT_STEP) do
		local done = false
		for _, side in { 1, -1 } do
			local z = grip.at + side * step * HAFT_STEP
			if z >= grip.low and z <= grip.high and math.abs(z - grip.right) >= HAFT_HANDS_APART then
				local point = handle * Vector3.new(0, 0, z)
				local bad = badness(point)
				if bad < bestBadness then
					best, bestBadness = point, bad
				end
				done = done or bad <= 0
			end
		end
		if done then
			break
		end
	end
	reachTo(character, best)
end

-- Puts a Tool's off-hand blade in the left hand as posed, gripped the way the right holds the Handle.
local function holdOffHand(character: Model, tool: Tool)
	local handle = handleFrame(character)
	local left = handFrame(character, "Left")
	local hand = character:FindFirstChild("LeftHand")
	local grip = hand and hand:FindFirstChild("LeftGripAttachment")
	if handle and left and grip and grip:IsA("Attachment") then
		WeaponModel.poseOffHand(tool, handle:Inverse() * left * grip.CFrame * tool.Grip:Inverse())
	end
end

-- Swings the ball of `player`'s Flail on its chain: it keeps its speed, falls, and is held at the chain's length from
-- the handle, so it trails the arm and whips through after it. Client-side only, each client swinging its own copy.
local function swingFlail(player: Player, tool: Tool, dt: number)
	local handle = tool:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then
		return
	end
	local length = WeaponModel.FLAIL_LENGTH
	local tip = handle.CFrame * WeaponModel.FLAIL_TIP
	local start = tip + handle.CFrame.LookVector * length
	local state: FlailBall = flails[player] or { ball = start, previous = start }
	flails[player] = state
	if (state.ball - tip).Magnitude > length * 3 then
		state.ball, state.previous = start, start
	end
	local step = math.min(dt, FLAIL_MAX_STEP)
	local moved = (state.ball - state.previous) * FLAIL_KEEP + Vector3.new(0, -workspace.Gravity * step * step, 0)
	state.previous = state.ball
	local out = state.ball + moved - tip
	state.ball = tip + (if out.Magnitude > 0 then out.Unit else -Vector3.yAxis) * length
	WeaponModel.poseFlail(tool, handle.CFrame:PointToObjectSpace(state.ball))
end

-- Shows or hides `player`'s held tool (only on this client).
local function hideTool(player: Player, character: Model, hide: boolean)
	local found: Instance? = if hide then character:FindFirstChild(WeaponModel.TOOL_NAME) else hiddenTools[player]
	if not found or (hide and hiddenTools[player] == found) then
		return
	end
	local tool: Instance = found
	if hide then
		hiddenTools[player] = tool
	else
		hiddenTools[player] = nil
	end
	for _, part in tool:GetDescendants() do
		if part:IsA("BasePart") then
			part.LocalTransparencyModifier = if hide then 1 else 0
		end
	end
end

-- How much of `player`'s legs is left to Roblox's walk (1 while moving), eased so they don't snap.
local function walkShare(player: Player, character: Model, dt: number): number
	local rootPart = character:FindFirstChild("HumanoidRootPart")
	local velocity = if rootPart and rootPart:IsA("BasePart") then rootPart.AssemblyLinearVelocity else Vector3.zero
	local moving = if Vector3.new(velocity.X, 0, velocity.Z).Magnitude > MOVING_SPEED then 1 else 0
	local walk = walking[player] or moving
	walk += (moving - walk) * (1 - math.exp(-LEGS_EASE * dt))
	walking[player] = walk
	return walk
end

-- Whether `player` has stopped emoting: down, attacked after `at`, or jumped out of a looping emote (the way to
-- end one where there's nothing to attack with).
local function emoteBroken(player: Player, character: Model, at: number, loop: boolean): boolean
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return true
	end
	if loop and humanoid:GetState() == Enum.HumanoidStateType.Jumping then
		return true
	end
	local attackAt = if player == Players.LocalPlayer
		then localAttackAt
		else player:GetAttribute(WeaponRules.ATTR.AttackAt)
	return typeof(attackAt) == "number" and attackAt > at
end

-- Sets `character`'s joints `since` seconds into `move`, faded in at the start and out before `length` (nil: it
-- plays on); `walk` (0 to 1) of the legs left to Roblox's walk. True when it posed it.
local function applyEmote(
	character: Model,
	move: EmoteMoves.Move,
	since: number,
	length: number?,
	walk: number
): boolean
	local sampled = sample(move.keys, if move.loop then since % move.length else math.max(since, 0))
	if not sampled then
		return false
	end
	local fade = math.clamp(since / EmoteMoves.FADE, 0, 1)
	if length then
		fade = math.min(fade, math.clamp((length - since) / EmoteMoves.FADE, 0, 1))
	end
	for name, target in sampled.joints do
		local where = JOINTS[name]
		local joint = motor(character, where.part, where.name)
		local weight = sampled.weight[name] * fade * (if LEG_JOINTS[name] then 1 - walk else 1)
		if joint and weight > 0 then
			joint.Transform = if weight >= 1 then target else joint.Transform:Lerp(target, weight)
		end
	end
	local waist = motor(character, "UpperTorso", "Waist")
	if waist then
		waist.Transform *= CFrame.Angles(math.rad(-sampled.lean * fade), math.rad(sampled.twist * fade), 0)
	end
	return true
end

-- Plays `player`'s emote, if one is on: true when it did (the weapon's poses then wait).
local function emote(player: Player, character: Model, now: number, dt: number): boolean
	local id = player:GetAttribute(EmoteMoves.ATTR.Emote)
	local at = player:GetAttribute(EmoteMoves.ATTR.EmoteAt)
	local move = if typeof(id) == "string" then EmoteMoves.MOVES[id] else nil
	if not move or typeof(at) ~= "number" or emoteEnded[player] == at then
		hideTool(player, character, false)
		return false
	end
	local since = now - at
	local over = not move.loop and since > move.length
	if over or (since > EmoteMoves.GRACE and emoteBroken(player, character, at, move.loop)) then
		emoteEnded[player] = at
		hideTool(player, character, false)
		if player == Players.LocalPlayer and emoteEndedListener then
			task.spawn(emoteEndedListener)
		end
		return false
	end
	-- A moving player keeps emoting from the waist up, the legs walking.
	if
		not applyEmote(character, move, since, if move.loop then nil else move.length, walkShare(player, character, dt))
	then
		return false
	end
	hideTool(player, character, true)
	return true
end

-- Poses rig `rig` (an R15 model with no player: the lobby's emote NPCs) `since` seconds into emote `id`, played
-- for `length` seconds in all (a loop cut after a few plays fades out then). True when it posed it.
function WeaponAnimator.poseRig(rig: Model, id: string, since: number, length: number): boolean
	local move = EmoteMoves.MOVES[id]
	-- Nothing else sets a bare rig's joints: start each frame from its rest pose.
	WeaponAnimator.restRig(rig)
	return move ~= nil and applyEmote(rig, move, since, length, 0)
end

-- Puts rig `rig`'s posed joints back to their rest pose (standing straight).
function WeaponAnimator.restRig(rig: Model)
	for _, where in JOINTS do
		local joint = motor(rig, where.part, where.name)
		if joint then
			joint.Transform = CFrame.identity
		end
	end
	local waist = motor(rig, "UpperTorso", "Waist")
	if waist then
		waist.Transform = CFrame.identity
	end
end

-- Calls `callback` when the user's own emote ends on this client (moved, attacked, finished).
function WeaponAnimator.onEmoteEnded(callback: () -> ())
	emoteEndedListener = callback
end

-- Whether the user's own emote is playing on this client.
function WeaponAnimator.isEmoting(): boolean
	local player = Players.LocalPlayer
	local at = player:GetAttribute(EmoteMoves.ATTR.EmoteAt)
	return player:GetAttribute(EmoteMoves.ATTR.Emote) ~= nil and typeof(at) == "number" and emoteEnded[player] ~= at
end

local function animate(player: Player, now: number, dt: number)
	local character = player.Character
	if not character then
		return
	end
	StrafeAnimator.animate(player, character, dt)
	if emote(player, character, now, dt) then
		return
	end
	-- No pose without the weapon in hand: the lobby's Weapon attribute is the loadout pick, held only in the yard.
	local weapon = WeaponRules.toWeapon(player:GetAttribute(WeaponRules.ATTR.Weapon))
	local tool = character:FindFirstChild(WeaponModel.TOOL_NAME)
	if not weapon or not tool then
		return
	end
	local stats = Config.WEAPONS[weapon]
	local attackAt = if player == Players.LocalPlayer
		then localAttackAt
		else player:GetAttribute(WeaponRules.ATTR.AttackAt)
	local sinceAttack = age(attackAt, now)
	local motion = WeaponRules.motionOf(stats)
	local stepValue = if player == Players.LocalPlayer
		then localStep
		else player:GetAttribute(WeaponRules.ATTR.AttackStep)
	local step: number = if typeof(stepValue) == "number" then stepValue else 1

	local sampled: Sampled?
	local moves = MOVES[motion]
	if moves then
		local byStep = motionKeys[weapon]
		if not byStep then
			byStep = {}
			motionKeys[weapon] = byStep
		end
		-- The step counts up for as long as a chain is kept going; its keys repeat with the chain and the moves.
		local slot = (step - 1) % ((if stats.chain then #stats.chain else 1) * #moves) + 1
		local keys = byStep[slot]
		if not keys then
			local windup = WeaponRules.link(stats, slot).strikes[1].at - (stats.strikeLag or 0)
			keys = keysOf(moves[(slot - 1) % #moves + 1], windup)
			byStep[slot] = keys
		end
		sampled = sample(keys, sinceAttack)
		if not sampled then
			sampled = idles[motion] or mix(moves[1].rest, moves[1].rest, 0)
			idles[motion] = sampled
		end
	elseif motion == "Channel" then
		local goal = if sinceAttack < stats.interval + CHANNEL_HOLD then 1 else 0
		local tilt = channels[player] or 0
		tilt += (goal - tilt) * (1 - math.exp(-CHANNEL_EASE * dt))
		channels[player] = tilt
		sampled = mix(STAFF_REST, STAFF_CAST, tilt)
	end

	local walk = walkShare(player, character, dt)

	if sampled then
		-- Each joint `weight` of the way from Roblox's animation to the pose; a moving player's legs less so.
		for name, target in sampled.joints do
			local where = JOINTS[name]
			local joint = motor(character, where.part, where.name)
			local weight = sampled.weight[name] * (if LEG_JOINTS[name] then 1 - walk else 1)
			if joint and weight > 0 then
				joint.Transform = if weight >= 1 then target else joint.Transform:Lerp(target, weight)
			end
		end
		local waist = motor(character, "UpperTorso", "Waist")
		if waist then
			waist.Transform *= CFrame.Angles(math.rad(-sampled.lean), math.rad(sampled.twist), 0)
		end
	end
	local model = WeaponRules.modelOf(stats)
	local leftGrip = WeaponModel.LEFT_GRIP[model]
	if leftGrip then
		holdHaft(character, leftGrip)
	end
	if model == "Daggers" and tool:IsA("Tool") then
		holdOffHand(character, tool)
	end
	if model == "Flail" and tool:IsA("Tool") then
		swingFlail(player, tool, dt)
	end
	if model == "Crossbow" and tool and tool:IsA("Tool") then
		local draw = drawOf(WeaponRules.link(stats, step), sinceAttack)
		if draw < 1 or draws[player] ~= 1 then
			WeaponModel.poseCrossbow(tool, draw)
			draws[player] = draw
		end
	end
	local channel = if motion == "Channel" then channels[player] or 0 else 0
	turnCog(player, tool, WeaponRules.link(stats, step), attackAt, sinceAttack, channel, dt)
	local right = motor(character, "RightUpperArm", "RightShoulder")
	if (motion == "Shoot" or motion == "Cast" or motion == "Channel" or motion == "Draw") and right then
		local current = pitches[player] or 0
		current += (aimPitch(player, sinceAttack) - current) * (1 - math.exp(-AIM_EASE * dt))
		pitches[player] = current
		if motion == "Draw" then
			if tool and tool:IsA("Tool") then
				drawBow(player, tool, WeaponRules.link(stats, step), sinceAttack, current)
			end
			return
		elseif motion == "Cast" or motion == "Channel" then
			right.Transform *= CFrame.Angles(math.rad(current * CAST_PITCH_SHARE), 0, 0)
			return
		end
		local kick = 0
		for _, strike in stats.strikes do
			local since = sinceAttack - strike.at
			if since >= 0 and since < RECOIL_TIME then
				kick = math.max(kick, RECOIL_ANGLE * (1 - since / RECOIL_TIME))
			end
		end
		right.Transform *= CFrame.Angles(math.rad(current + kick), 0, 0)
	end
end

function WeaponAnimator.start()
	-- Stepped runs after Roblox's Animator sets each joint's Transform, so these poses go on top.
	RunService.Stepped:Connect(function(_, dt)
		local now = workspace:GetServerTimeNow()
		for _, player in Players:GetPlayers() do
			animate(player, now, dt)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		pitches[player] = nil
		channels[player] = nil
		draws[player] = nil
		flails[player] = nil
		cogTurns[player] = nil
		walking[player] = nil
		emoteEnded[player] = nil
		hiddenTools[player] = nil
		StrafeAnimator.forget(player)
	end)
end

return WeaponAnimator

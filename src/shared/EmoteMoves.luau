--!strict
-- The emotes' code-driven moves (Config.EMOTES; user 2026-11-04: code poses, not animation assets), played by
-- WeaponAnimator on every client from the player attributes ATTR.Emote and ATTR.EmoteAt (Common.Emotes sets them).
-- Each move is keys of Poses (angles as Poses explains) over `length` seconds; a `loop` repeats until the player
-- jumps or attacks, so its last key matches its first. Every key of a move sets the same joints, and the player fades into
-- and out of it over FADE seconds. Looks provisional (PENDING.md).
local Poses = require(script.Parent.Poses)

type Pose = Poses.Pose
type Key = Poses.Key
local crouch = Poses.crouch

export type Move = { length: number, loop: boolean, keys: { Key } }

local EmoteMoves = {}

EmoteMoves.ATTR = table.freeze({
	-- The EmoteId playing ("" or nil for none).
	Emote = "Emote",
	-- The server time it started.
	EmoteAt = "EmoteAt",
})

-- Seconds to fade into a move and out of a one-shot one.
EmoteMoves.FADE = 0.2
-- Seconds after the start in which moving or attacking doesn't stop it yet (a tap still settling).
EmoteMoves.GRACE = 0.25

-- A standing pose: arms and legs as given, the rest straight.
local function stand(pose: Pose): Pose
	local full: Pose = crouch({}, 0)
	for name, value in pose :: { [string]: any } do
		(full :: any)[name] = value
	end
	full.right = full.right or Vector3.new(0, 0, 5)
	full.left = full.left or Vector3.new(0, 0, -5)
	full.elbow = full.elbow or 5
	full.leftElbow = full.leftElbow or 5
	full.wrist = full.wrist or 0
	full.lean = full.lean or 0
	full.twist = full.twist or 0
	full.spin = full.spin or 0
	full.lunge = full.lunge or 0
	return full
end

-- `pose` with both legs bent `degrees` (and lifted `lift`), keeping its arms.
local function bent(pose: Pose, degrees: number, lift: number?): Pose
	local full = stand(pose)
	return crouch(full, degrees, lift)
end

local function keys(list: { { number | Pose } }): { Key }
	local out: { Key } = {}
	for _, entry in list do
		table.insert(out, { at = entry[1] :: number, pose = entry[2] :: Pose })
	end
	return out
end

local WAVE_UP = stand({ right = Vector3.new(10, 0, 150), elbow = 30, left = Vector3.new(0, 0, -8), twist = 8 })
local WAVE_OUT = stand({ right = Vector3.new(10, 0, 125), elbow = 60, left = Vector3.new(0, 0, -8), twist = 8 })
local CHEER_SET =
	bent({ right = Vector3.new(30, 0, 40), elbow = 70, left = Vector3.new(30, 0, -40), leftElbow = 70 }, 20)
local CHEER_UP = bent({
	right = Vector3.new(170, 0, 25),
	elbow = 10,
	left = Vector3.new(170, 0, -25),
	leftElbow = 10,
	lean = -10,
}, 0, 0.7)
local DANCE_A = bent({
	right = Vector3.new(160, 0, 30),
	elbow = 10,
	left = Vector3.new(20, 0, -15),
	leftElbow = 60,
	twist = 20,
	lean = -5,
}, 12)
local DANCE_MID = stand({
	right = Vector3.new(80, 0, 40),
	elbow = 40,
	left = Vector3.new(80, 0, -40),
	leftElbow = 40,
})
local DANCE_B = bent({
	right = Vector3.new(20, 0, 15),
	elbow = 60,
	left = Vector3.new(160, 0, -30),
	leftElbow = 10,
	twist = -20,
	lean = -5,
}, 12)
local BOW_DOWN = stand({ right = Vector3.new(45, 0, -35), elbow = 95, left = Vector3.new(-25, 0, -10), lean = 45 })
local BOW_HALF = stand({ right = Vector3.new(30, 0, -20), elbow = 70, left = Vector3.new(-10, 0, -10), lean = 10 })
local FLEX = stand({
	right = Vector3.new(90, 0, 65),
	elbow = 115,
	left = Vector3.new(90, 0, -65),
	leftElbow = 115,
	lean = -10,
})
local FLEX_HARD = bent({
	right = Vector3.new(95, 0, 70),
	elbow = 135,
	left = Vector3.new(95, 0, -70),
	leftElbow = 135,
	lean = -14,
}, 8)
local TUMBLE_SET =
	bent({ right = Vector3.new(40, 0, 60), elbow = 30, left = Vector3.new(40, 0, -60), leftElbow = 30, lean = 20 }, 25)
local function tumbleAir(spin: number): Pose
	local pose = bent({
		right = Vector3.new(90, 0, 90),
		elbow = 10,
		left = Vector3.new(90, 0, -90),
		leftElbow = 10,
		lean = -5,
	}, 0, 1.2)
	pose.spin = spin
	return pose
end
local TUMBLE_LAND = bent({
	right = Vector3.new(120, 0, 70),
	elbow = 20,
	left = Vector3.new(120, 0, -70),
	leftElbow = 20,
	lean = 25,
	spin = 360,
}, 30)
local TUMBLE_TA_DA = stand({
	right = Vector3.new(160, 0, 50),
	elbow = 10,
	left = Vector3.new(160, 0, -50),
	leftElbow = 10,
	lean = -8,
	spin = 360,
})
-- Salute: the right hand snaps up to the brow and holds.
local SALUTE_SET = stand({ right = Vector3.new(40, 0, 20), elbow = 60, lean = -3 })
local SALUTE = stand({ right = Vector3.new(95, 0, 35), elbow = 140, wrist = -10, lean = -5 })
local SHRUG = stand({
	right = Vector3.new(15, 0, 35),
	elbow = 85,
	left = Vector3.new(15, 0, -35),
	leftElbow = 85,
	lean = -6,
	twist = 6,
})
local SHRUG_HIGH = stand({
	right = Vector3.new(25, 0, 50),
	elbow = 95,
	left = Vector3.new(25, 0, -50),
	leftElbow = 95,
	lean = -10,
	twist = 6,
})
local LAUGH_BACK =
	stand({ right = Vector3.new(35, 0, -25), elbow = 75, left = Vector3.new(35, 0, 25), leftElbow = 75, lean = -18 })
local LAUGH_FWD =
	bent({ right = Vector3.new(30, 0, -25), elbow = 80, left = Vector3.new(30, 0, 25), leftElbow = 80, lean = 28 }, 10)

-- By EmoteId (Config.EMOTES).
EmoteMoves.MOVES = table.freeze({
	Wave = {
		length = 2,
		loop = false,
		keys = keys({
			{ 0, WAVE_UP },
			{ 0.4, WAVE_OUT },
			{ 0.75, WAVE_UP },
			{ 1.1, WAVE_OUT },
			{ 1.45, WAVE_UP },
			{ 2, WAVE_UP },
		}),
	},
	Cheer = {
		length = 1.8,
		loop = false,
		keys = keys({
			{ 0, CHEER_SET },
			{ 0.3, CHEER_UP },
			{ 0.6, CHEER_SET },
			{ 0.9, CHEER_UP },
			{ 1.3, CHEER_SET },
			{ 1.8, CHEER_UP },
		}),
	},
	Dance = {
		length = 1.6,
		loop = true,
		keys = keys({ { 0, DANCE_A }, { 0.4, DANCE_MID }, { 0.8, DANCE_B }, { 1.2, DANCE_MID }, { 1.6, DANCE_A } }),
	},
	Bow = {
		length = 2,
		loop = false,
		keys = keys({ { 0, BOW_HALF }, { 0.5, BOW_DOWN }, { 1.4, BOW_DOWN }, { 2, BOW_HALF } }),
	},
	Flex = {
		length = 2.2,
		loop = false,
		keys = keys({
			{ 0, FLEX },
			{ 0.4, FLEX_HARD },
			{ 0.8, FLEX },
			{ 1.2, FLEX_HARD },
			{ 1.7, FLEX_HARD },
			{ 2.2, FLEX },
		}),
	},
	Tumble = {
		length = 2,
		loop = false,
		keys = keys({
			{ 0, TUMBLE_SET },
			{ 0.35, TUMBLE_SET },
			{ 0.55, tumbleAir(120) },
			{ 0.75, tumbleAir(240) },
			{ 0.95, TUMBLE_LAND },
			{ 1.3, TUMBLE_TA_DA },
			{ 2, TUMBLE_TA_DA },
		}),
	},
	Shrug = {
		length = 1.6,
		loop = false,
		keys = keys({ { 0, SHRUG }, { 0.35, SHRUG_HIGH }, { 1.1, SHRUG_HIGH }, { 1.6, SHRUG } }),
	},
	Laugh = {
		length = 2.2,
		loop = false,
		keys = keys({
			{ 0, LAUGH_BACK },
			{ 0.3, LAUGH_FWD },
			{ 0.6, LAUGH_BACK },
			{ 0.9, LAUGH_FWD },
			{ 1.2, LAUGH_BACK },
			{ 1.6, LAUGH_FWD },
			{ 2.2, LAUGH_BACK },
		}),
	},
	Salute = {
		length = 1.8,
		loop = false,
		keys = keys({ { 0, SALUTE_SET }, { 0.25, SALUTE }, { 1.5, SALUTE }, { 1.8, SALUTE_SET } }),
	},
} :: { [string]: Move })

return EmoteMoves

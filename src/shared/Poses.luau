--!strict
-- Code-driven character poses (WeaponAnimator plays them for weapons and emotes, EmoteMoves holds the emotes').
-- Joint angles in degrees. Shoulders: x raises the arm forward, z swings it out to the side (right; negative for
-- the left), and y spins a raised arm around the way it points. Elbows: bend the forearm forward; wrist: tips the
-- right hand forward (negative tips it back, which brings a held blade in line with the forearm). Lean: tips the
-- upper body forward (negative leans back); twist turns it to the left (negative brings the left shoulder
-- forward). Hip: x raises the right leg forward, z swings it out; knee: bends it (negative); ankle: tips the
-- foot up. The left leg's hip, knee and ankle bend the same way. Spin turns the whole body to the left around
-- the left foot, `drop` studs lower (negative lifts it: a hop) and `lunge` studs forward. Nil leaves that joint
-- to Roblox.
export type Pose = {
	right: Vector3?,
	elbow: number?,
	wrist: number?,
	left: Vector3?,
	leftElbow: number?,
	leftWrist: number?,
	lean: number?,
	twist: number?,
	hip: Vector3?,
	knee: number?,
	ankle: number?,
	leftHip: number?,
	leftKnee: number?,
	leftAnkle: number?,
	spin: number?,
	drop: number?,
	lunge: number?,
}
-- `curve` shapes the ease into this key: "in" speeds up into it (a strike), "out" slows into it (a follow-through).
export type Key = { at: number, pose: Pose, curve: ("in" | "out")? }

local Poses = {}

-- Both legs bent `degrees` at the hip and ankle and twice that at the knee, the body lowered to keep the feet
-- down; `lift` raises it off the floor instead (a hop with straight legs at 0 degrees).
function Poses.crouch(pose: Pose, degrees: number, lift: number?): Pose
	pose.hip, pose.knee, pose.ankle = Vector3.new(degrees, 0, 0), -2 * degrees, degrees
	pose.leftHip, pose.leftKnee, pose.leftAnkle = degrees, -2 * degrees, degrees
	pose.drop = 2 * (1 - math.cos(math.rad(degrees))) - (lift or 0)
	return pose
end

return Poses

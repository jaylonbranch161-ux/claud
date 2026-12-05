--[[
	BuildUltimateAnimations  ·  COMMAND BAR SCRIPT  (not a Script object)

	HOW TO USE
	  1. In Roblox Studio open  View > Command Bar.
	  2. Copy this WHOLE file, paste it into the Command Bar, press Enter.
	  3. Look in Explorer: ReplicatedStorage > UltimateAnimations now holds every KeyframeSequence.
	  Run it again any time; it replaces the old ones.

	WHAT IT BUILDS
	  Real KeyframeSequence > Keyframe > Pose trees for an R6 body (the same format the Animation
	  Editor saves). Each pose is written in an easy "character space" (raise arm forward, lean,
	  crouch) and converted to the R6 joint space here. PosePlayer (ReplicatedStorage > AwakenedKit)
	  plays them in game on R6 AND R15 bodies with no uploading needed.

	ANTICIPATION + SNAP + OVERSHOOT + FOLLOW-THROUGH
	  Every attack follows the same recipe:
	    1. the head leads: it looks at the target a beat before the body moves;
	    2. anticipation: a wind-up keyframe that pulls the OPPOSITE way, eased IN;
	    3. the impact keyframe only 0.04-0.06 s later with Linear easing (the snap);
	    4. overshoot: 0.06-0.12 s later the body goes a little past the impact pose;
	    5. follow-through / settle: eased Out/InOut back through a rebound to the fighting stance.
	  Arms are offset left/right (angles and timing) so poses never look mirrored, legs widen and
	  the torso crouches on heavy moves, and loops start and end on the identical pose.
	  The ease/dir on a keyframe controls the interpolation FROM that keyframe TO the next one.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local folder = ReplicatedStorage:FindFirstChild("UltimateAnimations")
if not folder then
	folder = Instance.new("Folder")
	folder.Name = "UltimateAnimations"
	folder.Parent = ReplicatedStorage
end

-- R6 joint frames (Motor6D.C0 of each joint on a standard R6 rig).
local C0 = {
	Torso = CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0),
	Head = CFrame.new(0, 1, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0),
	["Right Arm"] = CFrame.new(1, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0),
	["Left Arm"] = CFrame.new(-1, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0),
	["Right Leg"] = CFrame.new(1, -1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0),
	["Left Leg"] = CFrame.new(-1, -1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0),
}

local rad = math.rad

-- Character-space pose helpers -------------------------------------------------------------------
-- Limbs: { forward, out, twist } in degrees.
--   forward  + raises the limb forward (90 = straight ahead, 180 = straight up, negative = behind)
--   out      + swings the limb out to its own side (mirrored automatically for the left side)
--   twist    + twists the limb along its length
local function limb(spec, side)
	spec = spec or {}
	local fwd, out, twist = spec[1] or 0, spec[2] or 0, spec[3] or 0
	return CFrame.Angles(rad(fwd), 0, 0) * CFrame.Angles(0, 0, rad(out * side)) * CFrame.Angles(0, rad(twist * side), 0)
end

-- Torso: { lean = forward lean deg, turn = deg, tilt = deg, y = up/down studs (negative = crouch), z = studs }
local function torso(spec)
	spec = spec or {}
	return CFrame.new(0, spec.y or 0, spec.z or 0)
		* CFrame.Angles(-rad(spec.lean or 0), rad(spec.turn or 0), rad(spec.tilt or 0))
end

-- Head: { nod = look down deg (negative looks up), turn, tilt }
local function head(spec)
	spec = spec or {}
	return CFrame.Angles(-rad(spec.nod or 0), rad(spec.turn or 0), rad(spec.tilt or 0))
end

-- character space -> R6 joint space
local function toJoint(name, cf)
	local r = C0[name] - C0[name].Position
	return r:Inverse() * cf * r
end

local function makePose(name, cf, parent, style, direction)
	local pose = Instance.new("Pose")
	pose.Name = name
	pose.CFrame = cf
	pose.Weight = 1
	pose.EasingStyle = style
	pose.EasingDirection = direction
	pose.Parent = parent
	return pose
end

local built = 0
local function build(name, loop, frames)
	local old = folder:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local sequence = Instance.new("KeyframeSequence")
	sequence.Name = name
	sequence.Loop = loop
	sequence.Priority = Enum.AnimationPriority.Action4
	for _, f in ipairs(frames) do
		local keyframe = Instance.new("Keyframe")
		keyframe.Time = f.t
		local style = Enum.PoseEasingStyle[f.ease or "Cubic"]
		local direction = Enum.PoseEasingDirection[f.dir or "Out"]
		local root = makePose("HumanoidRootPart", CFrame.new(), keyframe, style, direction)
		local torsoPose = makePose("Torso", toJoint("Torso", torso(f.T)), root, style, direction)
		makePose("Head", toJoint("Head", head(f.H)), torsoPose, style, direction)
		makePose("Right Arm", toJoint("Right Arm", limb(f.RA, 1)), torsoPose, style, direction)
		makePose("Left Arm", toJoint("Left Arm", limb(f.LA, -1)), torsoPose, style, direction)
		makePose("Right Leg", toJoint("Right Leg", limb(f.RL, 1)), torsoPose, style, direction)
		makePose("Left Leg", toJoint("Left Leg", limb(f.LL, -1)), torsoPose, style, direction)
		keyframe.Parent = sequence
	end
	sequence.Parent = folder
	built += 1
end

-- The fighting stance every move starts from and settles back into.
local function stance(t, ease, dir)
	return {
		t = t,
		ease = ease or "Cubic",
		dir = dir or "InOut",
		T = { lean = 8, y = -0.15 },
		H = { nod = -4 },
		RA = { 25, 12, 0 },
		LA = { 38, 14, 0 },
		RL = { -8, 4 },
		LL = { 12, 4 },
	}
end

-- ================================================================================================
-- EYE PATCH KANEKI · KAKUJA   (feral: hunched, head low, clawed hands, wide predatory stance)
-- ================================================================================================

-- G awakening (3.2 s). Head drops first, hand to the face, tremble, finger CRACK at 1.2 (head
-- whips with it, held for a hit-stop), curl into a deep crossed crouch, then the SNAP at 1.9 when
-- the mask + Centipede Kagune attach, held, overshoot, settle into a hunched feral crouch, stance.
build("KakujaAwaken", false, {
	stance(0),
	{ t = 0.2, T = { lean = 8, turn = -4, y = -0.15 }, H = { nod = 18, tilt = 6 }, RA = { 40, -8, 10 }, LA = { 30, 14 }, RL = { -6, 6 }, LL = { 10, 6 } }, -- head leads
	{ t = 0.5, T = { lean = 12, turn = -10, tilt = 4, y = -0.2 }, H = { nod = 28, tilt = 8 }, RA = { 130, -40, 20 }, LA = { 10, 14, -8 }, RL = { -4, 8 }, LL = { 8, 8 } }, -- hand to face
	{ t = 0.85, dir = "InOut", T = { lean = 14, turn = -8, tilt = -3, y = -0.24 }, H = { nod = 30, tilt = 12 }, RA = { 136, -44, 28 }, LA = { 8, 16 }, RL = { -4, 8 }, LL = { 8, 8 } }, -- tremble
	{ t = 1.12, dir = "In", T = { lean = 18, turn = -14, tilt = 5, y = -0.3 }, H = { nod = 36, turn = -6, tilt = 4 }, RA = { 146, -48, 40 }, LA = { 4, 18, -12 }, RL = { 0, 9 }, LL = { 6, 9 } }, -- anticipation
	{ t = 1.2, ease = "Linear", T = { lean = 6, turn = 6, tilt = -4, y = -0.18 }, H = { nod = 18, turn = 10, tilt = 28 }, RA = { 108, -26, -18 }, LA = { 18, 10 }, RL = { 0, 9 }, LL = { 6, 9 } }, -- CRACK
	{ t = 1.26, T = { lean = 6, turn = 7, tilt = -4, y = -0.18 }, H = { nod = 17, turn = 11, tilt = 30 }, RA = { 107, -25, -19 }, LA = { 18, 10 }, RL = { 0, 9 }, LL = { 6, 9 } }, -- hit-stop
	{ t = 1.38, T = { lean = 4, turn = 9, tilt = -6, y = -0.18 }, H = { nod = 14, turn = 12, tilt = 34 }, RA = { 102, -22, -22 }, LA = { 20, 12 }, RL = { 0, 9 }, LL = { 6, 9 } }, -- overshoot
	{ t = 1.55, dir = "InOut", T = { lean = 14, y = -0.3 }, H = { nod = 24, tilt = 16 }, RA = { 116, -32, -2 }, LA = { 14, 10 }, RL = { 8, 10 }, LL = { -2, 10 } },
	{ t = 1.84, dir = "In", T = { lean = 48, turn = -6, tilt = 4, y = -1.25 }, H = { nod = 40, tilt = -6 }, RA = { 82, -66, 24 }, LA = { 88, -62, 22 }, RL = { 63, 20 }, LL = { 3, 20 } }, -- curled wind-up
	{ t = 1.9, ease = "Linear", T = { lean = -34, y = 0.3 }, H = { nod = -38 }, RA = { 22, 120 }, LA = { 26, 116, -10 }, RL = { -8, 26 }, LL = { 10, 26 } }, -- SNAP
	{ t = 1.97, T = { lean = -36, y = 0.32 }, H = { nod = -40 }, RA = { 24, 122 }, LA = { 28, 118, -10 }, RL = { -9, 27 }, LL = { 11, 27 } }, -- hit-stop
	{ t = 2.08, T = { lean = -42, tilt = 4, y = 0.36 }, H = { nod = -48, tilt = -6 }, RA = { 30, 132, 10 }, LA = { 32, 126 }, RL = { -12, 28 }, LL = { 12, 28 } }, -- overshoot
	{ t = 2.3, dir = "InOut", T = { lean = -26, tilt = -2, y = 0.22 }, H = { nod = -30, tilt = 3 }, RA = { 22, 108 }, LA = { 20, 104 }, RL = { -8, 24 }, LL = { 8, 24 } },
	{ t = 2.7, dir = "InOut", T = { lean = 22, turn = 8, tilt = 4, y = -0.55 }, H = { nod = -16, tilt = 8 }, RA = { 44, 42, -10 }, LA = { 56, 34, -10 }, RL = { 37, 18 }, LL = { -10, 18 } }, -- feral hunch
	{ t = 2.95, dir = "InOut", T = { lean = 12, turn = 2, y = -0.3 }, H = { nod = -8, tilt = 3 }, RA = { 28, 20 }, LA = { 42, 22 }, RL = { -4, 8 }, LL = { 12, 8 } },
	stance(3.2),
})

-- Ult 1 Rampage (1.9 s). Chin drops, the arms rise up and back (eased-In wind-up), then he PLUNGES
-- both claws into the ground at 0.4 in a deep feral crouch so the kagune can burrow. He holds the
-- crouch while six eruptions burst out in front of him (a tiny jolt at 0.45/0.55/.../0.95, rocking
-- left/right as they travel), rips the arms free, rises tall with both arms overhead and an arched
-- back (1.25), SLAMS at 1.3, hit-stop, overshoot, rebound, settle.
build("Rampage", false, {
	stance(0),
	{ t = 0.1, T = { lean = 12, turn = 4, y = -0.25 }, H = { nod = 12, tilt = 4 }, RA = { 20, 20 }, LA = { 30, 20 }, RL = { 2, 10 }, LL = { 12, 10 } }, -- chin drops
	{ t = 0.3, dir = "In", T = { lean = -6, turn = 6, tilt = -3, y = 0.12 }, H = { nod = 24, tilt = 6 }, RA = { -84, 26, 14 }, LA = { -72, 30, 10 }, RL = { -4, 12 }, LL = { 4, 12 } }, -- wind-up
	{ t = 0.4, ease = "Linear", T = { lean = 50, turn = -2, y = -1.2 }, H = { nod = -22, tilt = -3 }, RA = { 56, 15, -12 }, LA = { 50, 15, -10 }, RL = { 62, 28 }, LL = { 8, 28 } }, -- PLUNGE
	{ t = 0.45, ease = "Linear", T = { lean = 54, turn = 3, y = -1.28 }, H = { nod = -26, tilt = 4 }, RA = { 58, 14, -12 }, LA = { 52, 16, -10 }, RL = { 66, 29 }, LL = { 12, 29 } }, -- eruption 1
	{ t = 0.5, ease = "Linear", T = { lean = 51, turn = 1, y = -1.21 }, H = { nod = -23 }, RA = { 56, 15, -12 }, LA = { 50, 15, -10 }, RL = { 63, 28 }, LL = { 9, 28 } },
	{ t = 0.55, ease = "Linear", T = { lean = 54, turn = -3, tilt = -2, y = -1.27 }, H = { nod = -25, tilt = -4 }, RA = { 57, 16, -12 }, LA = { 53, 14, -10 }, RL = { 66, 29 }, LL = { 12, 29 } }, -- eruption 2
	{ t = 0.6, ease = "Linear", T = { lean = 51, turn = -1, y = -1.21 }, H = { nod = -23 }, RA = { 56, 15, -12 }, LA = { 50, 15, -10 }, RL = { 63, 28 }, LL = { 9, 28 } },
	{ t = 0.65, ease = "Linear", T = { lean = 55, turn = 4, tilt = 2, y = -1.29 }, H = { nod = -28, tilt = 5 }, RA = { 59, 14, -12 }, LA = { 52, 16, -10 }, RL = { 67, 29 }, LL = { 13, 29 } }, -- eruption 3
	{ t = 0.7, ease = "Linear", T = { lean = 51, turn = 1, y = -1.22 }, H = { nod = -23 }, RA = { 56, 15, -12 }, LA = { 50, 15, -10 }, RL = { 63, 28 }, LL = { 9, 28 } },
	{ t = 0.75, ease = "Linear", T = { lean = 55, turn = -4, tilt = -2, y = -1.29 }, H = { nod = -27, tilt = -5 }, RA = { 58, 16, -12 }, LA = { 54, 14, -10 }, RL = { 67, 29 }, LL = { 13, 29 } }, -- eruption 4
	{ t = 0.8, ease = "Linear", T = { lean = 52, turn = -1, y = -1.22 }, H = { nod = -24 }, RA = { 56, 15, -12 }, LA = { 50, 15, -10 }, RL = { 64, 28 }, LL = { 10, 28 } },
	{ t = 0.85, ease = "Linear", T = { lean = 56, turn = 3, tilt = 2, y = -1.3 }, H = { nod = -29, tilt = 4 }, RA = { 60, 14, -12 }, LA = { 53, 16, -10 }, RL = { 68, 30 }, LL = { 14, 30 } }, -- eruption 5
	{ t = 0.9, ease = "Linear", T = { lean = 52, y = -1.23 }, H = { nod = -24 }, RA = { 57, 15, -12 }, LA = { 51, 15, -10 }, RL = { 64, 28 }, LL = { 10, 28 } },
	{ t = 0.95, T = { lean = 58, turn = -2, y = -1.32 }, H = { nod = -30, tilt = -3 }, RA = { 61, 15, -12 }, LA = { 55, 15, -10 }, RL = { 70, 30 }, LL = { 16, 30 } }, -- eruption 6 (biggest)
	{ t = 1.05, dir = "InOut", T = { lean = 34, turn = 2, y = -0.8 }, H = { nod = -26 }, RA = { 96, 20, -6 }, LA = { 88, 22, -4 }, RL = { 46, 20 }, LL = { -6, 20 } }, -- rip the claws free
	{ t = 1.25, dir = "In", T = { lean = -18, turn = -4, tilt = 3, y = 0.28 }, H = { nod = -34, tilt = -3 }, RA = { 178, 14, 6 }, LA = { 172, 18 }, RL = { -2, 12 }, LL = { -12, 12 } }, -- overhead
	{ t = 1.3, ease = "Linear", T = { lean = 58, turn = 4, y = -1.1 }, H = { nod = 10, tilt = 4 }, RA = { 38, 26 }, LA = { 42, 22 }, RL = { 72, 28 }, LL = { 12, 28 } }, -- SLAM
	{ t = 1.35, T = { lean = 59, turn = 4, y = -1.12 }, H = { nod = 11, tilt = 4 }, RA = { 37, 27 }, LA = { 41, 23 }, RL = { 73, 28 }, LL = { 13, 28 } }, -- hit-stop
	{ t = 1.43, T = { lean = 62, tilt = 5, y = -1.18 }, H = { nod = 20, tilt = 6 }, RA = { 30, 32, -6 }, LA = { 34, 28 }, RL = { 76, 30 }, LL = { 16, 30 } }, -- overshoot
	{ t = 1.55, dir = "InOut", T = { lean = 50, tilt = -2, y = -0.98 }, H = { nod = 14, tilt = 3 }, RA = { 40, 28 }, LA = { 36, 30 }, RL = { 65, 26 }, LL = { 5, 26 } }, -- rebound
	{ t = 1.72, dir = "InOut", T = { lean = 26, turn = 4, tilt = -3, y = -0.55 }, H = { nod = -6, tilt = 3 }, RA = { 34, 24 }, LA = { 44, 22 }, RL = { 40, 14 }, LL = { -10, 14 } },
	stance(1.9),
})

-- Ult 2 Kakuja Blitz (1.6 s). Coil (0.12), blink (0.15), then three slashes from three sides:
-- A (0.22) a rising right-arm claw from low-left to high-right; B (0.39) a falling left-arm cut from
-- behind the head to low-right with the body twisted the other way; C (0.56) a flat spinning sweep
-- with both arms trailing. Each has a 0.05 s eased-In wind-up and a short hold. Then he turns his
-- back to it: upright, head down, claws flicked low behind (0.78); the hanging cuts detonate at
-- 0.8 (head + shoulder twitch), held cool until 1.2, settle.
build("KakujaBlitz", false, {
	stance(0),
	{ t = 0.06, T = { lean = 14, turn = 4, y = -0.3 }, H = { nod = -14, tilt = 4 }, RA = { 18, 20 }, LA = { 30, 20 }, RL = { 4, 10 }, LL = { 12, 10 } }, -- eyes lock on
	{ t = 0.12, dir = "In", T = { lean = 42, turn = 10, y = -1.05 }, H = { nod = -26, tilt = 6 }, RA = { -72, 24, -10 }, LA = { -62, 22 }, RL = { 57, 18 }, LL = { -3, 18 } }, -- coil
	{ t = 0.15, ease = "Linear", T = { lean = 64, turn = -4, y = -0.6 }, H = { nod = -46 }, RA = { -104, 22 }, LA = { -96, 26 }, RL = { 30, 8 }, LL = { -10, 8 } }, -- BLINK
	{ t = 0.17, dir = "In", T = { lean = 32, turn = -32, tilt = 8, y = -0.85 }, H = { nod = -8, turn = 22, tilt = -4 }, RA = { 36, -52, 24 }, LA = { -34, 30 }, RL = { 50, 20 }, LL = { -12, 20 } }, -- A wind-up (low-left)
	{ t = 0.22, ease = "Linear", T = { lean = 8, turn = 36, tilt = -10, y = -0.3 }, H = { nod = -14, turn = -18, tilt = 6 }, RA = { 166, 42, -24 }, LA = { -26, 34 }, RL = { 26, 22 }, LL = { -24, 22 } }, -- SLASH A (high-right)
	{ t = 0.27, T = { lean = 7, turn = 38, tilt = -11, y = -0.29 }, H = { nod = -15, turn = -19, tilt = 6 }, RA = { 169, 44, -26 }, LA = { -27, 35 }, RL = { 25, 22 }, LL = { -25, 22 } }, -- hold
	{ t = 0.34, dir = "In", T = { lean = -2, turn = -36, tilt = 10, y = -0.2 }, H = { nod = -20, turn = 24, tilt = -6 }, RA = { 26, 34 }, LA = { 204, 20, 24 }, RL = { -16, 18 }, LL = { 12, 18 } }, -- B wind-up (behind the head)
	{ t = 0.39, ease = "Linear", T = { lean = 38, turn = 40, tilt = -8, y = -0.72 }, H = { nod = 0, turn = -20, tilt = 6 }, RA = { -44, 30 }, LA = { 34, -56, -22 }, RL = { 0, 22 }, LL = { 56, 22 } }, -- SLASH B (low-right)
	{ t = 0.44, T = { lean = 39, turn = 41, tilt = -8, y = -0.73 }, H = { nod = 1, turn = -21, tilt = 6 }, RA = { -45, 31 }, LA = { 33, -57, -22 }, RL = { 1, 22 }, LL = { 57, 22 } }, -- hold
	{ t = 0.51, dir = "In", T = { lean = 30, turn = -52, tilt = 6, y = -0.95 }, H = { nod = -12, turn = 34, tilt = -4 }, RA = { 84, -64, 24 }, LA = { 78, 74 }, RL = { 50, 26 }, LL = { 6, 26 } }, -- C wind-up (arms gathered left)
	{ t = 0.56, ease = "Linear", T = { lean = 24, turn = 62, tilt = -8, y = -0.6 }, H = { nod = -8, turn = -42, tilt = 6 }, RA = { 86, 112, -10 }, LA = { 88, -34, 10 }, RL = { 34, 28 }, LL = { 4, 28 } }, -- SLASH C (spin sweep)
	{ t = 0.61, T = { lean = 23, turn = 64, tilt = -8, y = -0.6 }, H = { nod = -8, turn = -43, tilt = 6 }, RA = { 86, 115, -10 }, LA = { 88, -36, 10 }, RL = { 33, 28 }, LL = { 3, 28 } }, -- hold
	{ t = 0.68, T = { lean = 14, turn = 72, tilt = -6, y = -0.45 }, H = { nod = 4, turn = -40, tilt = 6 }, RA = { 60, 104, -6 }, LA = { 60, -10 }, RL = { 24, 22 }, LL = { -2, 22 } }, -- overshoot
	{ t = 0.78, dir = "In", T = { lean = -6, turn = 14, tilt = 4, y = -0.06 }, H = { nod = 24, turn = -8, tilt = 8 }, RA = { -16, 20, -24 }, LA = { -10, 24, -18 }, RL = { -12, 4 }, LL = { 14, 10 } }, -- walk-away (blood flick)
	{ t = 0.8, ease = "Linear", T = { lean = -9, turn = 12, tilt = 2, y = 0.02 }, H = { nod = 14, turn = 10, tilt = -4 }, RA = { -24, 24, -28 }, LA = { -18, 28, -22 }, RL = { -14, 4 }, LL = { 12, 10 } }, -- DETONATION twitch
	{ t = 0.85, T = { lean = -9, turn = 12, tilt = 2, y = 0.02 }, H = { nod = 15, turn = 11, tilt = -5 }, RA = { -25, 24, -28 }, LA = { -18, 29, -22 }, RL = { -14, 4 }, LL = { 12, 10 } }, -- hold
	{ t = 0.98, dir = "InOut", T = { lean = -5, turn = 14, tilt = 4, y = -0.04 }, H = { nod = 22, turn = 4, tilt = 7 }, RA = { -14, 18, -22 }, LA = { -8, 22, -16 }, RL = { -12, 4 }, LL = { 14, 10 } },
	{ t = 1.2, dir = "InOut", T = { lean = -4, turn = 12, tilt = 4, y = -0.05 }, H = { nod = 20, turn = 2, tilt = 6 }, RA = { -12, 18, -20 }, LA = { -6, 22, -14 }, RL = { -12, 4 }, LL = { 14, 9 } }, -- cool hold
	{ t = 1.4, dir = "InOut", T = { lean = 4, turn = 6, y = -0.12 }, H = { nod = 2, tilt = 3 }, RA = { 12, 16 }, LA = { 24, 18 }, RL = { -10, 5 }, LL = { 12, 6 } },
	stance(1.6),
})

-- Ult 3 Blood Roar (1.8 s). A forward cone roar: slow deep inhale arching back with the chest up,
-- head tipped back and the arms spread low behind while the left foot steps back (0.55), then the
-- ROAR at 0.6: lunge forward, jaw thrust out, arms swept behind, front knee bent, back leg long.
-- Hit-stop, overshoot, alternating tremble to 1.3, recover.
build("BloodRoar", false, {
	stance(0),
	{ t = 0.15, T = { lean = 4, y = -0.25 }, H = { nod = -10, tilt = 4 }, RA = { 18, 16 }, LA = { 28, 16 }, RL = { -2, 8 }, LL = { 8, 8 } }, -- head leads
	{ t = 0.55, dir = "In", T = { lean = -23, turn = -4, tilt = 2, y = -0.12 }, H = { nod = -35, tilt = -4 }, RA = { -30, 40, 12 }, LA = { -28, 42, 10 }, RL = { -12, 10 }, LL = { -50, 10 } }, -- INHALE
	{ t = 0.6, ease = "Linear", T = { lean = 40, turn = 2, y = -0.75 }, H = { nod = 8, tilt = 2 }, RA = { -60, 30 }, LA = { -56, 32 }, RL = { 56, 16 }, LL = { 2, 16 } }, -- ROAR
	{ t = 0.66, T = { lean = 41, turn = 2, y = -0.76 }, H = { nod = 9, tilt = 2 }, RA = { -61, 31 }, LA = { -57, 33 }, RL = { 57, 16 }, LL = { 3, 16 } }, -- hit-stop
	{ t = 0.76, T = { lean = 45, turn = 3, tilt = 2, y = -0.82 }, H = { nod = 4, tilt = 4 }, RA = { -68, 34, -6 }, LA = { -64, 36 }, RL = { 60, 17 }, LL = { 6, 17 } }, -- overshoot
	{ t = 0.86, dir = "InOut", T = { lean = 42, turn = 4, tilt = -3, y = -0.78 }, H = { nod = 6, turn = 3, tilt = -3 }, RA = { -62, 31 }, LA = { -60, 34 }, RL = { 57, 16 }, LL = { 3, 16 } }, -- tremble
	{ t = 0.96, dir = "InOut", T = { lean = 43, turn = 0, tilt = 3, y = -0.8 }, H = { nod = 8, turn = -3, tilt = 3 }, RA = { -64, 33 }, LA = { -58, 31 }, RL = { 58, 16 }, LL = { 4, 16 } },
	{ t = 1.06, dir = "InOut", T = { lean = 41, turn = 4, tilt = -3, y = -0.78 }, H = { nod = 5, turn = 3, tilt = -3 }, RA = { -61, 31 }, LA = { -60, 34 }, RL = { 56, 16 }, LL = { 2, 16 } },
	{ t = 1.16, dir = "InOut", T = { lean = 42, turn = 1, tilt = 3, y = -0.79 }, H = { nod = 7, turn = -3, tilt = 3 }, RA = { -63, 33 }, LA = { -57, 31 }, RL = { 57, 16 }, LL = { 3, 16 } },
	{ t = 1.3, dir = "InOut", T = { lean = 38, turn = 2, y = -0.74 }, H = { nod = 6 }, RA = { -58, 30 }, LA = { -54, 32 }, RL = { 53, 16 }, LL = { 0, 16 } },
	{ t = 1.5, dir = "InOut", T = { lean = 16, turn = 2, y = -0.35 }, H = { nod = -4, tilt = 3 }, RA = { 6, 26 }, LA = { 16, 26 }, RL = { 24, 12 }, LL = { -8, 12 } }, -- recover
	{ t = 1.66, dir = "InOut", T = { lean = 10, y = -0.2 }, H = { nod = -3 }, RA = { 22, 14 }, LA = { 36, 16 }, RL = { -6, 5 }, LL = { 12, 5 } },
	stance(1.8),
})

-- Ult 4 Calamity Execution
-- Grab (0.5 s): look, deep coil with the claws behind, lunge snap at 0.16, hit-stop, overshoot,
-- settle into the barrage hold (last frame = first frame of CalamityBarrage).
build("CalamityGrab", false, {
	stance(0),
	{ t = 0.06, T = { lean = 18, turn = 6, y = -0.4 }, H = { nod = -18, tilt = 4 }, RA = { 18, 22 }, LA = { 30, 22 }, RL = { 10, 10 }, LL = { 6, 10 } },
	{ t = 0.12, dir = "In", T = { lean = 44, turn = 10, tilt = -4, y = -0.9 }, H = { nod = -26, tilt = 6 }, RA = { -75, 36 }, LA = { -66, 32 }, RL = { 59, 16 }, LL = { -1, 16 } },
	{ t = 0.16, ease = "Linear", T = { lean = 46, turn = -4, y = -0.45 }, H = { nod = -16 }, RA = { 100, 10, -20 }, LA = { 94, 6, -18 }, RL = { 61, 10 }, LL = { 1, 10 } }, -- LUNGE
	{ t = 0.21, T = { lean = 47, turn = -4, y = -0.46 }, H = { nod = -16 }, RA = { 101, 9, -20 }, LA = { 95, 6, -18 }, RL = { 62, 10 }, LL = { 2, 10 } }, -- hit-stop
	{ t = 0.28, T = { lean = 50, turn = -6, tilt = 3, y = -0.5 }, H = { nod = -12, tilt = -3 }, RA = { 106, 4, -24 }, LA = { 98, 2, -20 }, RL = { 65, 10 }, LL = { 5, 10 } }, -- overshoot
	{ t = 0.38, dir = "InOut", T = { lean = 24, turn = 2, y = -0.32 }, H = { nod = -2 }, RA = { 90, 6, -6 }, LA = { 84, 8, -4 }, RL = { 39, 12 }, LL = { -12, 12 } },
	{ t = 0.5, T = { lean = 14, y = -0.25 }, H = { nod = 4, tilt = 2 }, RA = { 89, 6, 0 }, LA = { 88, 8, 0 }, RL = { 18, 12 }, LL = { -8, 12 } }, -- = CalamityBarrage frame 1
})

-- Barrage hold (loop 0.36 s): the conductor. Both arms held out on the victim, fists pumping in
-- turn (right drives forward at 0.09, left at 0.27) with the torso turning into each pump while the
-- kagune hammers. First = last frame (= CalamityGrab's last frame).
build("CalamityBarrage", true, {
	{ t = 0, ease = "Cubic", dir = "InOut", T = { lean = 14, y = -0.25 }, H = { nod = 4, tilt = 2 }, RA = { 89, 6, 0 }, LA = { 88, 8, 0 }, RL = { 18, 12 }, LL = { -8, 12 } },
	{ t = 0.09, ease = "Cubic", dir = "InOut", T = { lean = 17, turn = -7, tilt = -2, y = -0.29 }, H = { nod = 6, turn = 4, tilt = -2 }, RA = { 95, 2, -14 }, LA = { 85, 12, 6 }, RL = { 21, 12 }, LL = { -6, 12 } },
	{ t = 0.18, ease = "Cubic", dir = "InOut", T = { lean = 14, y = -0.25 }, H = { nod = 4, tilt = 2 }, RA = { 89, 6, 0 }, LA = { 88, 8, 0 }, RL = { 18, 12 }, LL = { -8, 12 } },
	{ t = 0.27, ease = "Cubic", dir = "InOut", T = { lean = 17, turn = 7, tilt = 2, y = -0.29 }, H = { nod = 6, turn = -4, tilt = 4 }, RA = { 85, 12, 6 }, LA = { 95, 2, -14 }, RL = { 21, 12 }, LL = { -6, 12 } },
	{ t = 0.36, ease = "Cubic", dir = "InOut", T = { lean = 14, y = -0.25 }, H = { nod = 4, tilt = 2 }, RA = { 89, 6, 0 }, LA = { 88, 8, 0 }, RL = { 18, 12 }, LL = { -8, 12 } },
})

-- Slam (0.8 s): starts overhead, SLAM at 0.08 with a wide planted stance, hit-stop, overshoot,
-- rebound (head trails), settle.
build("CalamitySlam", false, {
	{ t = 0, dir = "In", T = { lean = -26, turn = -4, y = 0.3 }, H = { nod = -32 }, RA = { 180, 12 }, LA = { 174, 16 }, RL = { 0, 12 }, LL = { 14, 12 } },
	{ t = 0.08, ease = "Linear", T = { lean = 58, turn = 4, y = -1.25 }, H = { nod = 14, tilt = 4 }, RA = { 32, 22 }, LA = { 38, 20 }, RL = { 73, 26 }, LL = { 13, 26 } }, -- SLAM
	{ t = 0.14, T = { lean = 59, turn = 4, y = -1.27 }, H = { nod = 15, tilt = 4 }, RA = { 31, 23 }, LA = { 37, 21 }, RL = { 74, 26 }, LL = { 14, 26 } }, -- hit-stop
	{ t = 0.22, T = { lean = 62, tilt = 5, y = -1.3 }, H = { nod = 22, tilt = 6 }, RA = { 24, 28 }, LA = { 28, 24 }, RL = { 77, 28 }, LL = { 17, 28 } }, -- overshoot
	{ t = 0.32, dir = "InOut", T = { lean = 52, tilt = -2, y = -1.12 }, H = { nod = 18, tilt = 4 }, RA = { 34, 24 }, LA = { 30, 26 }, RL = { 67, 26 }, LL = { 7, 26 } }, -- rebound
	{ t = 0.52, dir = "InOut", T = { lean = 28, turn = 4, tilt = -3, y = -0.6 }, H = { nod = -4, tilt = 3 }, RA = { 34, 22 }, LA = { 44, 20 }, RL = { 43, 14 }, LL = { -10, 14 } },
	{ t = 0.66, dir = "InOut", T = { lean = 12, y = -0.25 }, H = { nod = -2 }, RA = { 22, 14 }, LA = { 36, 16 }, RL = { -4, 6 }, LL = { 12, 6 } },
	stance(0.8),
})

-- Victim (loop 0.5 s): limp, held up, lolling head. First = last frame.
build("CalamityVictim", true, {
	{ t = 0, ease = "Cubic", dir = "InOut", T = { lean = -16, tilt = 4 }, H = { nod = 36, tilt = 12 }, RA = { 16, 44 }, LA = { 24, 38 }, RL = { 24, 8 }, LL = { -10, 8 } },
	{ t = 0.12, ease = "Cubic", dir = "InOut", T = { lean = -20, tilt = 6 }, H = { nod = 40, tilt = 4 }, RA = { 24, 50, 4 }, LA = { 18, 42 }, RL = { 14, 8 }, LL = { 0, 8 } },
	{ t = 0.25, ease = "Cubic", dir = "InOut", T = { lean = -22, tilt = -2 }, H = { nod = 44, tilt = -10 }, RA = { 28, 52 }, LA = { 14, 46 }, RL = { 8, 8 }, LL = { 6, 8 } },
	{ t = 0.38, ease = "Cubic", dir = "InOut", T = { lean = -18, tilt = 1 }, H = { nod = 38, tilt = 2 }, RA = { 20, 46 }, LA = { 20, 40 }, RL = { 18, 8 }, LL = { -4, 8 } },
	{ t = 0.5, ease = "Cubic", dir = "InOut", T = { lean = -16, tilt = 4 }, H = { nod = 36, tilt = 12 }, RA = { 16, 44 }, LA = { 24, 38 }, RL = { 24, 8 }, LL = { -10, 8 } },
})

-- ================================================================================================
-- BLACK RABBIT · YUKOKU   (fast, airy, sharp: long elegant lines, chin up)
-- ================================================================================================

-- G awakening (3.4 s). Head drops, arms cross, slow gathering crouch, wings burst out at 1.8 with
-- arms flung wide (held), overshoot, settle through an elegant contrapposto into stance.
build("YukokuAwaken", false, {
	stance(0),
	{ t = 0.25, T = { lean = 4, turn = 6, y = -0.15 }, H = { nod = 16, tilt = -6 }, RA = { 40, -12 }, LA = { 50, -10 }, RL = { -4, 6 }, LL = { 8, 6 } }, -- head leads
	{ t = 0.6, T = { lean = 8, turn = 10, tilt = -3, y = -0.25 }, H = { nod = 24, tilt = -8 }, RA = { 90, -64, 20 }, LA = { 84, -60, 20 }, RL = { 6, 6 }, LL = { 0, 6 } }, -- arms cross
	{ t = 1.1, dir = "InOut", T = { lean = 16, turn = 6, tilt = 2, y = -0.45 }, H = { nod = 28, tilt = -4 }, RA = { 92, -68, 24 }, LA = { 86, -64, 24 }, RL = { 20, 10 }, LL = { -6, 10 } },
	{ t = 1.5, T = { lean = 28, turn = 2, y = -0.75 }, H = { nod = 32, tilt = 3 }, RA = { 94, -72, 28 }, LA = { 88, -68, 28 }, RL = { 43, 14 }, LL = { -14, 14 } },
	{ t = 1.74, dir = "In", T = { lean = 38, y = -1.05 }, H = { nod = 40 }, RA = { 95, -75, 30 }, LA = { 90, -73, 30 }, RL = { 53, 18 }, LL = { -7, 18 } }, -- wind-up
	{ t = 1.8, ease = "Linear", T = { lean = -36, y = 0.35 }, H = { nod = -40 }, RA = { 14, 124 }, LA = { 18, 120 }, RL = { -8, 24 }, LL = { 8, 24 } }, -- SNAP (wings)
	{ t = 1.87, T = { lean = -37, y = 0.37 }, H = { nod = -41 }, RA = { 15, 125 }, LA = { 19, 121 }, RL = { -8, 24 }, LL = { 8, 24 } }, -- hit-stop
	{ t = 1.98, T = { lean = -44, tilt = 3, y = 0.45 }, H = { nod = -50, tilt = 4 }, RA = { 20, 136, 8 }, LA = { 22, 132, 6 }, RL = { -10, 27 }, LL = { 10, 27 } }, -- overshoot
	{ t = 2.2, dir = "InOut", T = { lean = -30, tilt = -2, y = 0.32 }, H = { nod = -34, tilt = -3 }, RA = { 14, 116 }, LA = { 16, 112 }, RL = { -8, 22 }, LL = { 8, 22 } },
	{ t = 2.7, dir = "InOut", T = { lean = -10, turn = 10, tilt = -4, y = 0.05 }, H = { nod = -14, tilt = 6 }, RA = { 22, 64 }, LA = { 30, 56 }, RL = { -10, 10 }, LL = { 10, 8 } },
	{ t = 2.98, dir = "InOut", T = { lean = 4, turn = 4, y = -0.1 }, H = { nod = -8 }, RA = { 22, 20 }, LA = { 36, 20 }, RL = { -8, 5 }, LL = { 12, 5 } },
	stance(3.4),
})

-- Ult 1 Meteor Crystal Rain. Leap (0.5 s): sink deep, arms thrown back, launch snap at 0.12 with a
-- knee lift and the trailing leg long, hold, overshoot, open into the hover pose MeteorCast uses.
build("MeteorLeap", false, {
	{ t = 0, T = { lean = 34, y = -1.2 }, H = { nod = -26 }, RA = { -70, 22 }, LA = { -64, 26 }, RL = { 58, 12 }, LL = { 40, 12 } },
	{ t = 0.08, dir = "In", T = { lean = 40, y = -1.3 }, H = { nod = -32 }, RA = { -95, 24 }, LA = { -88, 28 }, RL = { 62, 12 }, LL = { 46, 12 } },
	{ t = 0.12, ease = "Linear", T = { lean = -14, turn = 4, tilt = -4, y = 0.35 }, H = { nod = -38, tilt = 4 }, RA = { 175, 24 }, LA = { 160, 32 }, RL = { -10, 6 }, LL = { 80, 6 } }, -- LAUNCH
	{ t = 0.17, T = { lean = -15, turn = 4, tilt = -4, y = 0.36 }, H = { nod = -39, tilt = 4 }, RA = { 176, 24 }, LA = { 161, 32 }, RL = { -10, 6 }, LL = { 80, 6 } }, -- hold
	{ t = 0.26, T = { lean = -20, turn = 4, tilt = -5, y = 0.4 }, H = { nod = -44, tilt = 6 }, RA = { 182, 28 }, LA = { 168, 36 }, RL = { -14, 6 }, LL = { 86, 6 } }, -- overshoot
	{ t = 0.38, dir = "InOut", T = { lean = -2, y = 0.15 }, H = { nod = -4 }, RA = { 90, 64 }, LA = { 84, 66 }, RL = { 22, 10 }, LL = { 58, 10 } },
	{ t = 0.5, T = { lean = 4, turn = 4, tilt = -3 }, H = { nod = 12, tilt = 4 }, RA = { 36, 90 }, LA = { 44, 82 }, RL = { 20, 12 }, LL = { 50, 10 } }, -- hover
})

-- Meteor Cast (2.5 s, hovering; first frame = MeteorLeap's hover). A small dip, then both arms sweep
-- out and up into a great circle overhead as the sky sigil forms, chin up (0.36). Three waves of
-- crystals: before each a small eased-In lift, then a Linear downward throw (0.4 right arm, 0.9 left
-- arm, 1.4 both). Big wind-up (1.85: arms high and back, back arched, legs tucked), then the giant
-- final crystal at 1.9: both arms hurled down, body jackknifes, hold, overshoot, float back to hover.
build("MeteorCast", false, {
	{ t = 0, T = { lean = 4, turn = 4, tilt = -3 }, H = { nod = 12, tilt = 4 }, RA = { 36, 90 }, LA = { 44, 82 }, RL = { 20, 12 }, LL = { 50, 10 } }, -- hover
	{ t = 0.05, dir = "In", T = { lean = 9, turn = 2, tilt = -2, y = -0.06 }, H = { nod = 16, tilt = 3 }, RA = { 28, 80 }, LA = { 34, 76 }, RL = { 24, 12 }, LL = { 54, 10 } }, -- dip
	{ t = 0.17, T = { lean = -4, turn = -2, y = 0.06 }, H = { nod = -8 }, RA = { 18, 122 }, LA = { 22, 118 }, RL = { 18, 12 }, LL = { 46, 10 } }, -- arms sweep out
	{ t = 0.28, dir = "InOut", T = { lean = -10, turn = 2, tilt = 2, y = 0.1 }, H = { nod = -24, tilt = -3 }, RA = { 128, 64, 10 }, LA = { 118, 72, 10 }, RL = { 20, 12 }, LL = { 52, 10 } }, -- ... and up (circle)
	{ t = 0.36, dir = "In", T = { lean = -14, turn = 4, tilt = 3, y = 0.16 }, H = { nod = -32, tilt = -4 }, RA = { 174, 18 }, LA = { 166, 24 }, RL = { 28, 10 }, LL = { 62, 10 } }, -- sigil overhead (lift)
	{ t = 0.4, ease = "Linear", T = { lean = 22, turn = -16, tilt = 4, y = -0.06 }, H = { nod = 18, turn = 6 }, RA = { 66, 12, -12 }, LA = { 160, 30 }, RL = { 12, 12 }, LL = { 42, 10 } }, -- WAVE 1 (right)
	{ t = 0.45, T = { lean = 23, turn = -17, tilt = 4, y = -0.07 }, H = { nod = 19, turn = 6 }, RA = { 64, 12, -12 }, LA = { 160, 31 }, RL = { 12, 12 }, LL = { 42, 10 } }, -- hold
	{ t = 0.6, dir = "InOut", T = { lean = 4, turn = -4, y = 0.02 }, H = { nod = -6, tilt = 3 }, RA = { 110, 52 }, LA = { 150, 32 }, RL = { 20, 12 }, LL = { 50, 10 } },
	{ t = 0.84, dir = "In", T = { lean = -12, turn = 10, tilt = -3, y = 0.16 }, H = { nod = -24, tilt = 4 }, RA = { 128, 62 }, LA = { 178, 22 }, RL = { 26, 10 }, LL = { 60, 10 } }, -- lift
	{ t = 0.9, ease = "Linear", T = { lean = 22, turn = 16, tilt = -4, y = -0.06 }, H = { nod = 18, turn = -6, tilt = -2 }, RA = { 150, 40 }, LA = { 66, 12, -12 }, RL = { 14, 12 }, LL = { 40, 10 } }, -- WAVE 2 (left)
	{ t = 0.95, T = { lean = 23, turn = 17, tilt = -4, y = -0.07 }, H = { nod = 19, turn = -6, tilt = -2 }, RA = { 151, 40 }, LA = { 64, 12, -12 }, RL = { 14, 12 }, LL = { 40, 10 } }, -- hold
	{ t = 1.1, dir = "InOut", T = { lean = 4, turn = 4, y = 0.02 }, H = { nod = -6, tilt = -3 }, RA = { 140, 40 }, LA = { 112, 52 }, RL = { 20, 12 }, LL = { 50, 10 } },
	{ t = 1.34, dir = "In", T = { lean = -16, turn = 2, y = 0.2 }, H = { nod = -28 }, RA = { 178, 20 }, LA = { 176, 22 }, RL = { 30, 10 }, LL = { 64, 10 } }, -- lift
	{ t = 1.4, ease = "Linear", T = { lean = 28, y = -0.1 }, H = { nod = 22 }, RA = { 72, 18, -10 }, LA = { 68, 20, -10 }, RL = { 12, 12 }, LL = { 38, 10 } }, -- WAVE 3 (both)
	{ t = 1.45, T = { lean = 29, y = -0.11 }, H = { nod = 23 }, RA = { 71, 18, -10 }, LA = { 67, 20, -10 }, RL = { 12, 12 }, LL = { 38, 10 } }, -- hold
	{ t = 1.58, dir = "InOut", T = { lean = 6, turn = 2, y = 0 }, H = { nod = 2, tilt = 3 }, RA = { 76, 72 }, LA = { 70, 76 }, RL = { 20, 12 }, LL = { 48, 10 } },
	{ t = 1.7, dir = "In", T = { lean = -10, y = 0.14 }, H = { nod = -16 }, RA = { 150, 40 }, LA = { 146, 44 }, RL = { 34, 12 }, LL = { 58, 10 } },
	{ t = 1.85, dir = "In", T = { lean = -30, tilt = 2, y = 0.34 }, H = { nod = -36, tilt = -3 }, RA = { 200, 24 }, LA = { 196, 28 }, RL = { 30, 12 }, LL = { 50, 10 } }, -- BIG wind-up
	{ t = 1.9, ease = "Linear", T = { lean = 40, y = -0.12 }, H = { nod = 18 }, RA = { 84, 14, -12 }, LA = { 78, 16, -12 }, RL = { 68, 12 }, LL = { 82, 10 } }, -- GIANT CRYSTAL (jackknife)
	{ t = 1.96, T = { lean = 41, y = -0.13 }, H = { nod = 19 }, RA = { 83, 14, -12 }, LA = { 77, 16, -12 }, RL = { 69, 12 }, LL = { 83, 10 } }, -- hold
	{ t = 2.06, T = { lean = 45, tilt = 3, y = -0.18 }, H = { nod = 24, tilt = 3 }, RA = { 76, 18, -14 }, LA = { 70, 20, -14 }, RL = { 72, 12 }, LL = { 86, 10 } }, -- overshoot
	{ t = 2.26, dir = "InOut", T = { lean = 16, turn = 2, tilt = -2, y = -0.04 }, H = { nod = 14, tilt = 2 }, RA = { 50, 64 }, LA = { 54, 60 }, RL = { 26, 12 }, LL = { 54, 10 } },
	{ t = 2.5, T = { lean = 4, turn = 4, tilt = -3 }, H = { nod = 12, tilt = 4 }, RA = { 36, 90 }, LA = { 44, 82 }, RL = { 20, 12 }, LL = { 50, 10 } }, -- hover
})

-- Ult 2 Blazing Wing Dash (0.9 s). A Z-shaped three-step dash: crouch, DIVE 1 forward-left (0.15),
-- plant and brake with the arms out while the torso turns the other way (0.29), DIVE 2 forward-right
-- (0.35), plant (0.49), DIVE 3 (0.55), skid to a stop leaning back with one hand forward (0.69),
-- overshoot, settle.
build("WingDash", false, {
	stance(0),
	{ t = 0.05, T = { lean = 14, turn = 10, y = -0.3 }, H = { nod = -16, turn = -6, tilt = 4 }, RA = { 10, 18 }, LA = { 24, 18 }, RL = { 6, 8 }, LL = { 8, 8 } }, -- eyes left
	{ t = 0.12, dir = "In", T = { lean = 40, turn = 16, tilt = -4, y = -1.0 }, H = { nod = -28, turn = -8 }, RA = { -82, 26 }, LA = { -72, 22 }, RL = { 54, 16 }, LL = { -18, 16 } }, -- crouch
	{ t = 0.15, ease = "Linear", T = { lean = 70, turn = 25, tilt = 4, y = -0.5 }, H = { nod = -56, turn = -10 }, RA = { -102, 20 }, LA = { -96, 24 }, RL = { -30, 8 }, LL = { -14, 8 } }, -- DIVE 1
	{ t = 0.2, T = { lean = 71, turn = 26, tilt = 4, y = -0.5 }, H = { nod = -57, turn = -10 }, RA = { -103, 20 }, LA = { -97, 24 }, RL = { -31, 8 }, LL = { -15, 8 } }, -- hold
	{ t = 0.29, dir = "In", T = { lean = 6, turn = -35, tilt = 8, y = -0.6 }, H = { nod = -12, turn = 26, tilt = -4 }, RA = { 30, 86 }, LA = { 40, 80 }, RL = { 32, 30 }, LL = { -18, 30 } }, -- PLANT / turn
	{ t = 0.35, ease = "Linear", T = { lean = 70, turn = -25, tilt = -4, y = -0.5 }, H = { nod = -56, turn = 10 }, RA = { -96, 24 }, LA = { -102, 20 }, RL = { -14, 8 }, LL = { -30, 8 } }, -- DIVE 2
	{ t = 0.4, T = { lean = 71, turn = -26, tilt = -4, y = -0.5 }, H = { nod = -57, turn = 10 }, RA = { -97, 24 }, LA = { -103, 20 }, RL = { -15, 8 }, LL = { -31, 8 } }, -- hold
	{ t = 0.49, dir = "In", T = { lean = 6, turn = 35, tilt = -8, y = -0.6 }, H = { nod = -12, turn = -26, tilt = 4 }, RA = { 40, 80 }, LA = { 30, 86 }, RL = { -18, 30 }, LL = { 32, 30 } }, -- PLANT / turn
	{ t = 0.55, ease = "Linear", T = { lean = 72, turn = 20, tilt = 3, y = -0.5 }, H = { nod = -58, turn = -8 }, RA = { -104, 18 }, LA = { -98, 22 }, RL = { -32, 8 }, LL = { -16, 8 } }, -- DIVE 3
	{ t = 0.6, T = { lean = 72, turn = 20, tilt = 3, y = -0.5 }, H = { nod = -58, turn = -8 }, RA = { -105, 18 }, LA = { -99, 22 }, RL = { -33, 8 }, LL = { -17, 8 } }, -- hold
	{ t = 0.69, T = { lean = -15, turn = -4, tilt = 3, y = -0.55 }, H = { nod = -6, turn = 2, tilt = -3 }, RA = { 86, 18 }, LA = { -20, 50 }, RL = { 12, 26 }, LL = { -38, 26 } }, -- SKID brake
	{ t = 0.75, T = { lean = -19, turn = -6, tilt = 4, y = -0.6 }, H = { nod = -10, turn = 3, tilt = -4 }, RA = { 92, 14 }, LA = { -26, 54 }, RL = { 10, 28 }, LL = { -42, 28 } }, -- overshoot
	{ t = 0.82, dir = "InOut", T = { lean = 2, turn = -2, y = -0.35 }, H = { nod = -6 }, RA = { 48, 18 }, LA = { 20, 26 }, RL = { 2, 12 }, LL = { -4, 12 } },
	stance(0.9),
})

-- Ult 3 Nova Burst (1.5 s). She curls into a tight standing ball as the crystal shell grows (arms
-- crossed over the chest, knees together, head tucked, a tremble at 0.35), then EXPLODES out at
-- 0.55 into a star: back arched, arms flung up and out, legs spread, head back. Hold, overshoot,
-- settle through an elegant contrapposto.
build("NovaBurst", false, {
	stance(0),
	{ t = 0.12, T = { lean = 10, turn = 4, y = -0.35 }, H = { nod = 14, tilt = -4 }, RA = { 60, -30, 10 }, LA = { 56, -28, 10 }, RL = { 8, 6 }, LL = { 16, 6 } }, -- head drops
	{ t = 0.3, dir = "InOut", T = { lean = 24, turn = 2, y = -0.9 }, H = { nod = 28 }, RA = { 80, -62, 20 }, LA = { 82, -60, 20 }, RL = { 38, -2 }, LL = { 26, -2 } },
	{ t = 0.35, dir = "InOut", T = { lean = 27, turn = -2, tilt = 3, y = -0.98 }, H = { nod = 32, tilt = -3 }, RA = { 83, -66, 22 }, LA = { 85, -64, 22 }, RL = { 42, -3 }, LL = { 30, -3 } }, -- tremble
	{ t = 0.41, dir = "InOut", T = { lean = 28, turn = 2, tilt = -3, y = -1.03 }, H = { nod = 33, tilt = 3 }, RA = { 84, -68, 24 }, LA = { 84, -67, 24 }, RL = { 44, -4 }, LL = { 32, -4 } },
	{ t = 0.5, dir = "In", T = { lean = 30, y = -1.1 }, H = { nod = 35 }, RA = { 85, -70, 26 }, LA = { 85, -70, 26 }, RL = { 46, -4 }, LL = { 34, -4 } }, -- curled
	{ t = 0.55, ease = "Linear", T = { lean = -30, y = 0.4 }, H = { nod = -30 }, RA = { -10, 130 }, LA = { -6, 128 }, RL = { -6, 28 }, LL = { 6, 28 } }, -- BURST
	{ t = 0.59, T = { lean = -31, y = 0.41 }, H = { nod = -31 }, RA = { -11, 131 }, LA = { -7, 129 }, RL = { -6, 28 }, LL = { 6, 28 } }, -- hit-stop
	{ t = 0.7, T = { lean = -38, tilt = 3, y = 0.48 }, H = { nod = -40, tilt = -4 }, RA = { -14, 140, 8 }, LA = { -10, 136, 6 }, RL = { -8, 31 }, LL = { 8, 31 } }, -- overshoot
	{ t = 0.86, dir = "InOut", T = { lean = -24, tilt = -2, y = 0.3 }, H = { nod = -26, tilt = 3 }, RA = { -4, 118 }, LA = { 0, 114 }, RL = { -6, 25 }, LL = { 6, 25 } },
	{ t = 1.12, dir = "InOut", T = { lean = -6, turn = 8, tilt = -3 }, H = { nod = -12, tilt = 5 }, RA = { 18, 62 }, LA = { 24, 56 }, RL = { -8, 10 }, LL = { 8, 10 } },
	{ t = 1.32, dir = "InOut", T = { lean = 6, y = -0.12 }, H = { nod = -6 }, RA = { 22, 22 }, LA = { 36, 22 }, RL = { -8, 5 }, LL = { 12, 5 } },
	stance(1.5),
})

-- Ult 4 Crimson Eclipse
-- Dash (0.45 s): the right hand loads across the body in a deep crouch, cut at 0.14 sweeping out,
-- hold, overshoot, settle low.
build("EclipseDash", false, {
	stance(0),
	{ t = 0.04, T = { lean = 16, turn = 6, y = -0.35 }, H = { nod = -16, tilt = 4 }, RA = { 10, 18 }, LA = { 24, 18 }, RL = { 8, 8 }, LL = { 6, 8 } },
	{ t = 0.1, dir = "In", T = { lean = 42, turn = 24, tilt = -4, y = -1.05 }, H = { nod = -26, turn = -18 }, RA = { 82, -68, 30 }, LA = { -80, 22 }, RL = { 57, 18 }, LL = { -3, 18 } }, -- load
	{ t = 0.14, ease = "Linear", T = { lean = 60, turn = -26, tilt = 4, y = -0.5 }, H = { nod = -44, turn = 14, tilt = -4 }, RA = { 100, 60, -30 }, LA = { -98, 22 }, RL = { -30, 8 }, LL = { -16, 8 } }, -- CUT
	{ t = 0.19, T = { lean = 61, turn = -27, tilt = 4, y = -0.5 }, H = { nod = -44, turn = 14, tilt = -4 }, RA = { 99, 62, -30 }, LA = { -99, 22 }, RL = { -30, 8 }, LL = { -16, 8 } }, -- hit-stop
	{ t = 0.27, T = { lean = 56, turn = -32, tilt = 6, y = -0.52 }, H = { nod = -38, turn = 16 }, RA = { 94, 76, -36 }, LA = { -102, 26 }, RL = { -26, 8 }, LL = { -12, 8 } }, -- overshoot
	{ t = 0.37, dir = "InOut", T = { lean = 30, turn = -12, y = -0.66 }, H = { nod = -16, turn = 4 }, RA = { 72, 66 }, LA = { -44, 30 }, RL = { 45, 16 }, LL = { -15, 16 } },
	{ t = 0.45, T = { lean = 20, turn = -4, y = -0.6 }, H = { nod = -10 }, RA = { 60, 60 }, LA = { -30, 30 }, RL = { 40, 14 }, LL = { -25, 14 } },
})

-- Charge (1.8 s): head turns to aim first, the right arm pulls back, then snaps to aim with the
-- left hand bracing its wrist (overshoot), then a slow building lean with a faint tremble.
build("EclipseCharge", false, {
	{ t = 0, T = { lean = 10, y = -0.2 }, H = { nod = 0 }, RA = { 30, 30 }, LA = { 30, 30 }, RL = { 20, 12 }, LL = { -15, 12 } },
	{ t = 0.12, dir = "In", T = { lean = 14, turn = 8, y = -0.3 }, H = { nod = -6, turn = -14, tilt = 3 }, RA = { -30, 36, -10 }, LA = { 40, 10 }, RL = { 26, 14 }, LL = { -20, 14 } },
	{ t = 0.22, T = { lean = -6, turn = 26, tilt = -3, y = -0.4 }, H = { nod = -8, turn = -20, tilt = 4 }, RA = { 98, 0 }, LA = { 82, -52, 28 }, RL = { 32, 18 }, LL = { -26, 18 } }, -- aim
	{ t = 0.3, T = { lean = -9, turn = 29, tilt = -4, y = -0.44 }, H = { nod = -10, turn = -22, tilt = 5 }, RA = { 101, -2 }, LA = { 84, -54, 30 }, RL = { 34, 18 }, LL = { -28, 18 } }, -- overshoot
	{ t = 0.45, dir = "InOut", T = { lean = -7, turn = 27, tilt = -2, y = -0.42 }, H = { nod = -8, turn = -20, tilt = 4 }, RA = { 95, 1 }, LA = { 83, -53, 30 }, RL = { 33, 18 }, LL = { -27, 18 } },
	{ t = 0.8, dir = "InOut", T = { lean = -9, turn = 28, tilt = 0, y = -0.46 }, H = { nod = -9, turn = -21, tilt = 6 }, RA = { 96, 3 }, LA = { 84, -53, 31 }, RL = { 34, 19 }, LL = { -28, 19 } },
	{ t = 1.2, dir = "InOut", T = { lean = -11, turn = 29, tilt = -3, y = -0.52 }, H = { nod = -10, turn = -22, tilt = 3 }, RA = { 96, 4 }, LA = { 84, -54, 32 }, RL = { 35, 19 }, LL = { -29, 19 } },
	{ t = 1.5, dir = "InOut", T = { lean = -13, turn = 30, tilt = -1, y = -0.58 }, H = { nod = -11, turn = -22, tilt = 6 }, RA = { 97, 3 }, LA = { 85, -54, 33 }, RL = { 37, 20 }, LL = { -31, 20 } },
	{ t = 1.8, T = { lean = -15, turn = 31, tilt = -1, y = -0.62 }, H = { nod = -12, turn = -23, tilt = 5 }, RA = { 97, 4 }, LA = { 85, -54, 34 }, RL = { 38, 20 }, LL = { -32, 20 } },
})

-- Fire (1.9 s): recoil at 0 (held, then overshoot), hold the beam with a tremble, slow lean back
-- (anticipation), final push snap at 1.4, hit-stop, overshoot, settle to stance.
build("EclipseFire", false, {
	{ t = 0, ease = "Linear", T = { lean = -24, turn = 32, tilt = -2, y = -0.66 }, H = { nod = -16, turn = -23, tilt = 6 }, RA = { 104, 6 }, LA = { 88, -54, 34 }, RL = { 42, 20 }, LL = { -38, 20 } }, -- recoil
	{ t = 0.06, T = { lean = -25, turn = 32, tilt = -2, y = -0.67 }, H = { nod = -17, turn = -23, tilt = 6 }, RA = { 105, 6 }, LA = { 88, -54, 34 }, RL = { 42, 20 }, LL = { -38, 20 } }, -- hit-stop
	{ t = 0.14, T = { lean = -30, turn = 34, tilt = -3, y = -0.7 }, H = { nod = -20, turn = -24, tilt = 8 }, RA = { 108, 8 }, LA = { 90, -55, 36 }, RL = { 44, 20 }, LL = { -40, 20 } }, -- overshoot
	{ t = 0.34, dir = "InOut", T = { lean = -12, turn = 30, y = -0.62 }, H = { nod = -8, turn = -22, tilt = 4 }, RA = { 95, 5 }, LA = { 85, -53, 32 }, RL = { 38, 20 }, LL = { -32, 20 } },
	{ t = 0.68, dir = "InOut", T = { lean = -14, turn = 31, tilt = 2, y = -0.64 }, H = { nod = -10, turn = -23, tilt = 6 }, RA = { 97, 4 }, LA = { 86, -54, 33 }, RL = { 38, 20 }, LL = { -32, 20 } },
	{ t = 1.0, dir = "InOut", T = { lean = -13, turn = 30, tilt = -2, y = -0.64 }, H = { nod = -9, turn = -22, tilt = 2 }, RA = { 96, 6 }, LA = { 85, -53, 32 }, RL = { 38, 20 }, LL = { -32, 20 } },
	{ t = 1.24, dir = "In", T = { lean = -20, turn = 34, tilt = -2, y = -0.7 }, H = { nod = -12, turn = -24, tilt = 3 }, RA = { 100, 6 }, LA = { 87, -54, 34 }, RL = { 40, 20 }, LL = { -36, 20 } },
	{ t = 1.36, dir = "In", T = { lean = -24, turn = 36, tilt = -3, y = -0.74 }, H = { nod = -16, turn = -24, tilt = 4 }, RA = { 102, 6 }, LA = { 88, -55, 35 }, RL = { 40, 20 }, LL = { -38, 20 } }, -- anticipation
	{ t = 1.4, ease = "Linear", T = { lean = 34, turn = 12, tilt = 4, y = -0.95 }, H = { nod = 4, turn = -8, tilt = -4 }, RA = { 88, 2 }, LA = { 80, -50, 30 }, RL = { 54, 24 }, LL = { -11, 24 } }, -- FINAL PUSH
	{ t = 1.46, T = { lean = 35, turn = 12, tilt = 4, y = -0.96 }, H = { nod = 5, turn = -8, tilt = -4 }, RA = { 87, 2 }, LA = { 80, -50, 30 }, RL = { 54, 24 }, LL = { -10, 24 } }, -- hit-stop
	{ t = 1.56, T = { lean = 40, turn = 8, tilt = 5, y = -1.0 }, H = { nod = 10, turn = -4, tilt = -6 }, RA = { 84, 0 }, LA = { 78, -50, 28 }, RL = { 56, 24 }, LL = { -5, 24 } }, -- overshoot
	{ t = 1.7, dir = "InOut", T = { lean = 20, turn = 4, y = -0.5 }, H = { nod = -2 }, RA = { 60, 16 }, LA = { 62, -8, 10 }, RL = { 35, 12 }, LL = { -14, 12 } },
	stance(1.9),
})

-- Victim (loop 1.2 s): pinned back by the beam, swaying. First = last frame.
build("EclipseVictim", true, {
	{ t = 0, ease = "Cubic", dir = "InOut", T = { lean = -26, tilt = 2, y = -0.1 }, H = { nod = -28, tilt = 4 }, RA = { 66, 56 }, LA = { 60, 60 }, RL = { 16, 10 }, LL = { -12, 10 } },
	{ t = 0.3, ease = "Cubic", dir = "InOut", T = { lean = -29, tilt = 4, y = -0.12 }, H = { nod = -32, tilt = 7 }, RA = { 70, 60 }, LA = { 62, 58 }, RL = { 18, 10 }, LL = { -13, 10 } },
	{ t = 0.6, ease = "Cubic", dir = "InOut", T = { lean = -31, tilt = 0, y = -0.15 }, H = { nod = -34, tilt = 0 }, RA = { 72, 62 }, LA = { 58, 56 }, RL = { 19, 10 }, LL = { -14, 10 } },
	{ t = 0.9, ease = "Cubic", dir = "InOut", T = { lean = -28, tilt = -3, y = -0.12 }, H = { nod = -30, tilt = -4 }, RA = { 68, 57 }, LA = { 64, 62 }, RL = { 17, 10 }, LL = { -12, 10 } },
	{ t = 1.2, ease = "Cubic", dir = "InOut", T = { lean = -26, tilt = 2, y = -0.1 }, H = { nod = -28, tilt = 4 }, RA = { 66, 56 }, LA = { 60, 60 }, RL = { 16, 10 }, LL = { -12, 10 } },
})

-- ================================================================================================
-- SHARED
-- ================================================================================================

-- Hit react (0.35 s): impact at 0.04 (head snaps first), hit-stop, overshoot, recover past
-- neutral with the head trailing, stance.
build("HitReact", false, {
	stance(0),
	{ t = 0.04, ease = "Linear", T = { lean = -32, turn = -12, tilt = 6, y = -0.2 }, H = { nod = -28, turn = 6, tilt = -8 }, RA = { 36, 56 }, LA = { 28, 48 }, RL = { -14, 10 }, LL = { 26, 10 } }, -- IMPACT
	{ t = 0.08, T = { lean = -33, turn = -12, tilt = 6, y = -0.21 }, H = { nod = -29, turn = 6, tilt = -8 }, RA = { 37, 57 }, LA = { 28, 49 }, RL = { -14, 10 }, LL = { 26, 10 } }, -- hit-stop
	{ t = 0.14, T = { lean = -36, turn = -14, tilt = 7, y = -0.26 }, H = { nod = -34, turn = 8, tilt = -10 }, RA = { 42, 62, 6 }, LA = { 32, 52 }, RL = { -16, 10 }, LL = { 28, 10 } }, -- overshoot
	{ t = 0.21, dir = "InOut", T = { lean = -12, turn = -4, tilt = 2, y = -0.26 }, H = { nod = -16, tilt = -4 }, RA = { 30, 36 }, LA = { 34, 32 }, RL = { -10, 8 }, LL = { 20, 8 } },
	{ t = 0.28, dir = "InOut", T = { lean = 12, y = -0.2 }, H = { nod = 2 }, RA = { 22, 14 }, LA = { 38, 16 }, RL = { -8, 5 }, LL = { 12, 5 } }, -- recover
	stance(0.35),
})

-- Block (loop 1.2 s): crossed guard breathing, slight weight shift. First = last frame.
build("BlockHold", true, {
	{ t = 0, ease = "Cubic", dir = "InOut", T = { lean = 14, turn = 6, y = -0.35 }, H = { nod = 10, tilt = 3 }, RA = { 84, -58, 25 }, LA = { 78, -54, 25 }, RL = { 24, 12 }, LL = { -12, 12 } },
	{ t = 0.3, ease = "Cubic", dir = "InOut", T = { lean = 15, turn = 7, tilt = 1.5, y = -0.39 }, H = { nod = 11, tilt = 4 }, RA = { 85, -59, 25 }, LA = { 79, -55, 26 }, RL = { 25, 12 }, LL = { -13, 12 } },
	{ t = 0.6, ease = "Cubic", dir = "InOut", T = { lean = 17, turn = 6, y = -0.42 }, H = { nod = 13, tilt = 3 }, RA = { 86, -60, 26 }, LA = { 80, -56, 25 }, RL = { 26, 12 }, LL = { -14, 12 } },
	{ t = 0.9, ease = "Cubic", dir = "InOut", T = { lean = 15, turn = 5, tilt = -1.5, y = -0.39 }, H = { nod = 11, tilt = 2 }, RA = { 85, -59, 25 }, LA = { 79, -55, 25 }, RL = { 25, 12 }, LL = { -13, 12 } },
	{ t = 1.2, ease = "Cubic", dir = "InOut", T = { lean = 14, turn = 6, y = -0.35 }, H = { nod = 10, tilt = 3 }, RA = { 84, -58, 25 }, LA = { 78, -54, 25 }, RL = { 24, 12 }, LL = { -12, 12 } },
})

-- Dummy punch (0.5 s): head turns, torso winds far back, PUNCH at 0.2, hit-stop, overshoot, settle.
build("DummyPunch", false, {
	stance(0),
	{ t = 0.08, T = { lean = 4, turn = 12, y = -0.2 }, H = { nod = -6, turn = -8 }, RA = { 10, 20, 6 }, LA = { 52, 12 }, RL = { 0, 8 }, LL = { -2, 8 } },
	{ t = 0.16, dir = "In", T = { lean = -8, turn = 36, tilt = -4, y = -0.28 }, H = { nod = -4, turn = -26, tilt = 4 }, RA = { -60, 24, 10 }, LA = { 66, 8 }, RL = { 14, 12 }, LL = { -12, 12 } }, -- wind-up
	{ t = 0.2, ease = "Linear", T = { lean = 22, turn = -30, tilt = 4, y = -0.4 }, H = { nod = 4, turn = 20, tilt = -4 }, RA = { 94, 0 }, LA = { -10, 24 }, RL = { 37, 14 }, LL = { -20, 14 } }, -- PUNCH
	{ t = 0.24, T = { lean = 23, turn = -31, tilt = 4, y = -0.41 }, H = { nod = 4, turn = 20, tilt = -4 }, RA = { 95, -1 }, LA = { -11, 24 }, RL = { 38, 14 }, LL = { -20, 14 } }, -- hit-stop
	{ t = 0.31, T = { lean = 26, turn = -36, tilt = 5, y = -0.44 }, H = { nod = 6, turn = 24, tilt = -5 }, RA = { 100, -6 }, LA = { -16, 26 }, RL = { 41, 14 }, LL = { -22, 14 } }, -- overshoot
	{ t = 0.4, dir = "InOut", T = { lean = 12, turn = -10, y = -0.24 }, H = { nod = -2, turn = 8 }, RA = { 60, 8 }, LA = { 28, 18 }, RL = { 6, 7 }, LL = { 4, 7 } },
	stance(0.5),
})

-- Dummy slam (0.95 s): deep crouch, hop with the arms up and a knee lift, SLAM at 0.55, hit-stop,
-- overshoot, settle.
build("DummySlam", false, {
	stance(0),
	{ t = 0.15, dir = "In", T = { lean = 32, y = -1.1 }, H = { nod = -18 }, RA = { -70, 24 }, LA = { -62, 20 }, RL = { 48, 16 }, LL = { -13, 16 } },
	{ t = 0.3, T = { lean = -18, y = 0.25 }, H = { nod = -24 }, RA = { 172, 10 }, LA = { 166, 14 }, RL = { 30, 8 }, LL = { 58, 8 } },
	{ t = 0.5, dir = "In", T = { lean = -24, tilt = 3, y = 0.3 }, H = { nod = -30 }, RA = { 182, 12 }, LA = { 176, 14 }, RL = { 30, 8 }, LL = { 60, 8 } }, -- wind-up
	{ t = 0.55, ease = "Linear", T = { lean = 56, y = -1.2 }, H = { nod = 14 }, RA = { 32, 24 }, LA = { 38, 22 }, RL = { 71, 24 }, LL = { 11, 24 } }, -- SLAM
	{ t = 0.6, T = { lean = 57, y = -1.22 }, H = { nod = 15 }, RA = { 31, 25 }, LA = { 37, 23 }, RL = { 72, 24 }, LL = { 12, 24 } }, -- hit-stop
	{ t = 0.68, T = { lean = 60, tilt = 4, y = -1.28 }, H = { nod = 22, tilt = 4 }, RA = { 24, 28 }, LA = { 28, 24 }, RL = { 75, 26 }, LL = { 15, 26 } }, -- overshoot
	{ t = 0.8, dir = "InOut", T = { lean = 34, tilt = -2, y = -0.66 }, H = { nod = 6 }, RA = { 32, 24 }, LA = { 38, 22 }, RL = { 49, 14 }, LL = { -12, 14 } },
	stance(0.95),
})

print(("[BuildUltimateAnimations] built %d KeyframeSequences in ReplicatedStorage.UltimateAnimations"):format(built))

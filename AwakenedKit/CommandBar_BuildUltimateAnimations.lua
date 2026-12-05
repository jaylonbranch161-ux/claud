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
-- EYE PATCH KANEKI · KAKUJA
-- ================================================================================================

-- G awakening (3.2 s). Head drops first, hand to the face, tremble, finger CRACK at 1.2 (head
-- whips with it), curl into a crossed crouch, then the SNAP at 1.9 when the mask + Centipede
-- Kagune attach, overshoot past the pose, settle back to stance.
build("KakujaAwaken", false, {
	stance(0),
	{ t = 0.2, T = { lean = 6, y = -0.12 }, H = { nod = 14, tilt = 4 }, RA = { 40, -6, 10 }, LA = { 30, 12 }, RL = { -6, 4 }, LL = { 10, 4 } }, -- head leads
	{ t = 0.5, T = { lean = 4, turn = -6, y = -0.1 }, H = { nod = 22, tilt = 6 }, RA = { 128, -38, 20 }, LA = { 12, 10 }, RL = { 0, 5 }, LL = { 4, 5 } }, -- hand to face
	{ t = 0.85, dir = "InOut", T = { lean = 5, turn = -4, y = -0.1 }, H = { nod = 24, tilt = 9 }, RA = { 134, -41, 28 }, LA = { 10, 9 }, RL = { 0, 5 }, LL = { 4, 5 } },
	{ t = 1.12, dir = "In", T = { lean = 7, turn = -8, y = -0.14 }, H = { nod = 28, tilt = 4 }, RA = { 142, -46, 38 }, LA = { 6, 12, -10 }, RL = { 0, 5 }, LL = { 4, 5 } }, -- anticipation
	{ t = 1.2, ease = "Linear", T = { lean = 3, turn = 2, y = -0.08 }, H = { nod = 16, turn = 6, tilt = 20 }, RA = { 110, -28, -14 }, LA = { 14, 6 }, RL = { 0, 5 }, LL = { 4, 5 } }, -- CRACK
	{ t = 1.3, T = { lean = 2, turn = 4, y = -0.08 }, H = { nod = 14, turn = 8, tilt = 24 }, RA = { 106, -26, -18 }, LA = { 14, 6 }, RL = { 0, 5 }, LL = { 4, 5 } }, -- overshoot
	{ t = 1.5, dir = "InOut", T = { lean = 8, y = -0.2 }, H = { nod = 20, tilt = 14 }, RA = { 116, -32, -2 }, LA = { 10, 8 }, RL = { 6, 6 }, LL = { 0, 6 } },
	{ t = 1.84, dir = "In", T = { lean = 34, y = -0.8 }, H = { nod = 32 }, RA = { 80, -62, 20 }, LA = { 84, -58, 20 }, RL = { 38, 12 }, LL = { -14, 12 } }, -- curled wind-up
	{ t = 1.9, ease = "Linear", T = { lean = -26, y = 0.25 }, H = { nod = -30 }, RA = { 20, 105 }, LA = { 26, 100, -10 }, RL = { -6, 16 }, LL = { 8, 16 } }, -- SNAP
	{ t = 2.0, T = { lean = -34, tilt = 3, y = 0.32 }, H = { nod = -40, tilt = -4 }, RA = { 26, 118, 10 }, LA = { 30, 112 }, RL = { -10, 18 }, LL = { 10, 18 } }, -- overshoot
	{ t = 2.25, dir = "InOut", T = { lean = -22, y = 0.2 }, H = { nod = -26 }, RA = { 22, 104 }, LA = { 20, 100 }, RL = { -8, 16 }, LL = { 8, 16 } },
	{ t = 2.65, T = { lean = -6, y = -0.05 }, H = { nod = -8, tilt = 4 }, RA = { 22, 58, 4 }, LA = { 26, 54 }, RL = { -6, 10 }, LL = { 8, 10 } },
	stance(3.2),
})

-- Ult 1 Rampage (1.6 s). Eyes on the target, deep crouch + pull (ends 0.45), rise with the arms
-- overhead (0.9, arched back), SLAM at 0.95 with feet planted, overshoot, rebound, settle.
build("Rampage", false, {
	stance(0),
	{ t = 0.12, T = { lean = 14, turn = 6, y = -0.3 }, H = { nod = -12 }, RA = { 30, 20 }, LA = { 40, 18 }, RL = { 6, 6 }, LL = { 8, 6 } }, -- head leads
	{ t = 0.35, dir = "In", T = { lean = 38, turn = 8, y = -0.95 }, H = { nod = -22 }, RA = { 55, 46, 10 }, LA = { 62, 40, 8 }, RL = { 44, 12 }, LL = { -22, 12 } },
	{ t = 0.45, T = { lean = 32, turn = 4, y = -0.88 }, H = { nod = -24 }, RA = { 72, 50, 20 }, LA = { 66, 48, 16 }, RL = { 42, 12 }, LL = { -20, 12 } }, -- crouch ends
	{ t = 0.65, dir = "InOut", T = { lean = 8, y = -0.3 }, H = { nod = -28 }, RA = { 130, 34, 10 }, LA = { 120, 36, 8 }, RL = { 14, 9 }, LL = { -6, 9 } }, -- rising
	{ t = 0.9, dir = "In", T = { lean = -18, y = 0.25 }, H = { nod = -32 }, RA = { 176, 18 }, LA = { 172, 22 }, RL = { 2, 7 }, LL = { -4, 7 } }, -- wind-up overhead
	{ t = 0.95, ease = "Linear", T = { lean = 48, y = -1.05 }, H = { nod = 10 }, RA = { 38, 30 }, LA = { 42, 28 }, RL = { 50, 14 }, LL = { -26, 14 } }, -- SLAM
	{ t = 1.02, T = { lean = 54, tilt = 3, y = -1.18 }, H = { nod = 18 }, RA = { 28, 36, -6 }, LA = { 32, 32 }, RL = { 56, 15 }, LL = { -30, 15 } }, -- overshoot
	{ t = 1.12, dir = "InOut", T = { lean = 46, y = -1.05 }, H = { nod = 4 }, RA = { 34, 32 }, LA = { 30, 34 }, RL = { 52, 14 }, LL = { -28, 14 } }, -- rebound
	{ t = 1.32, dir = "InOut", T = { lean = 26, tilt = -2, y = -0.55 }, H = { nod = -2 }, RA = { 30, 26 }, LA = { 38, 24 }, RL = { 28, 9 }, LL = { -10, 9 } },
	stance(1.6),
})

-- Ult 2 Kakuja Blitz (1.3 s). Coil (0.18), teleport snap (0.22), three slashes (0.34/0.46/0.58)
-- whipping the torso side to side with the head ahead of each cut, crouch, launch uppercut (0.78)
-- with a knee lift, hang, settle.
build("KakujaBlitz", false, {
	stance(0),
	{ t = 0.08, T = { lean = 16, y = -0.3 }, H = { nod = -14 }, RA = { 20, 14 }, LA = { 34, 16 }, RL = { 4, 5 }, LL = { 8, 5 } },
	{ t = 0.18, dir = "In", T = { lean = 44, y = -0.8 }, H = { nod = -26 }, RA = { -55, 22, -10 }, LA = { -50, 18 }, RL = { 48, 7 }, LL = { -30, 7 } }, -- coil
	{ t = 0.22, ease = "Linear", T = { lean = 52, y = -0.6 }, H = { nod = -32 }, RA = { -78, 26 }, LA = { -72, 22 }, RL = { 28, 6 }, LL = { -46, 6 } }, -- TELEPORT
	{ t = 0.3, dir = "In", T = { lean = 14, turn = 34, y = -0.3 }, H = { nod = -6, turn = -20 }, RA = { 152, 72, 30 }, LA = { 44, 18 }, RL = { 22, 9 }, LL = { -12, 9 } },
	{ t = 0.34, ease = "Linear", T = { lean = 26, turn = -38, y = -0.42 }, H = { nod = 2, turn = 14 }, RA = { 28, -48, -22 }, LA = { 36, 24 }, RL = { 26, 9 }, LL = { -16, 9 } }, -- SLASH 1
	{ t = 0.42, dir = "In", T = { lean = 14, turn = -32, y = -0.3 }, H = { nod = -4, turn = 18 }, RA = { 44, -28 }, LA = { 150, 72, 30 }, RL = { 20, 9 }, LL = { -10, 9 } },
	{ t = 0.46, ease = "Linear", T = { lean = 27, turn = 37, y = -0.42 }, H = { nod = 3, turn = -12 }, RA = { 38, -18 }, LA = { 30, -48, -20 }, RL = { 27, 9 }, LL = { -16, 9 } }, -- SLASH 2
	{ t = 0.54, dir = "In", T = { lean = 6, y = -0.18 }, H = { nod = -12 }, RA = { 164, 30 }, LA = { 158, 34 }, RL = { 18, 9 }, LL = { -8, 9 } },
	{ t = 0.58, ease = "Linear", T = { lean = 36, y = -0.52 }, H = { nod = 6 }, RA = { 40, -12 }, LA = { 44, -8 }, RL = { 32, 9 }, LL = { -20, 9 } }, -- SLASH 3 (X cut)
	{ t = 0.64, T = { lean = 40, y = -0.6 }, H = { nod = 10 }, RA = { 32, -16 }, LA = { 36, -12 }, RL = { 34, 9 }, LL = { -22, 9 } }, -- overshoot
	{ t = 0.73, dir = "In", T = { lean = 42, y = -0.98 }, H = { nod = -8 }, RA = { -24, 22 }, LA = { -18, 18 }, RL = { 52, 9 }, LL = { -32, 9 } }, -- crouch, eyes up
	{ t = 0.78, ease = "Linear", T = { lean = -22, y = 0.35 }, H = { nod = -36 }, RA = { 176, 10 }, LA = { 150, 30 }, RL = { -10, 6 }, LL = { 62, 6 } }, -- LAUNCH
	{ t = 0.88, T = { lean = -28, y = 0.42 }, H = { nod = -40 }, RA = { 180, 14 }, LA = { 156, 34 }, RL = { -14, 6 }, LL = { 66, 6 } }, -- overshoot
	{ t = 1.05, dir = "InOut", T = { lean = -6, y = 0.05 }, H = { nod = -12 }, RA = { 60, 30 }, LA = { 70, 28 }, RL = { -6, 6 }, LL = { 20, 6 } },
	stance(1.3),
})

-- Ult 3 Blood Roar (1.6 s). Deep inhale arching back (0.45), ROAR snaps forward (0.5), overshoot,
-- held with an alternating tremble, settle.
build("BloodRoar", false, {
	stance(0),
	{ t = 0.15, T = { lean = 4, y = -0.2 }, H = { nod = -10 }, RA = { 20, 10 }, LA = { 30, 10 }, RL = { -4, 5 }, LL = { 10, 5 } },
	{ t = 0.45, dir = "In", T = { lean = -20, y = -0.25 }, H = { nod = -30 }, RA = { 40, -14, 10 }, LA = { 36, -10, 6 }, RL = { 2, 6 }, LL = { 4, 6 } }, -- inhale
	{ t = 0.5, ease = "Linear", T = { lean = 22, y = -0.42 }, H = { nod = -12 }, RA = { -35, 76 }, LA = { -30, 72 }, RL = { 24, 15 }, LL = { -12, 15 } }, -- ROAR
	{ t = 0.58, T = { lean = 30, y = -0.55 }, H = { nod = -18 }, RA = { -44, 86, -8 }, LA = { -40, 82 }, RL = { 28, 16 }, LL = { -14, 16 } }, -- overshoot
	{ t = 0.72, dir = "InOut", T = { lean = 24, tilt = 2, y = -0.46 }, H = { nod = -9, tilt = 5 }, RA = { -36, 78 }, LA = { -34, 76 }, RL = { 24, 14 }, LL = { -12, 14 } },
	{ t = 0.86, dir = "InOut", T = { lean = 27, tilt = -2, y = -0.5 }, H = { nod = -14, tilt = -5 }, RA = { -40, 81 }, LA = { -36, 79 }, RL = { 25, 14 }, LL = { -13, 14 } },
	{ t = 1.0, dir = "InOut", T = { lean = 25, tilt = 2, y = -0.47 }, H = { nod = -10, tilt = 4 }, RA = { -37, 78 }, LA = { -35, 76 }, RL = { 24, 14 }, LL = { -12, 14 } },
	{ t = 1.15, dir = "InOut", T = { lean = 26, tilt = -1, y = -0.48 }, H = { nod = -13, tilt = -3 }, RA = { -38, 80 }, LA = { -36, 77 }, RL = { 24, 14 }, LL = { -12, 14 } },
	{ t = 1.3, dir = "InOut", T = { lean = 16, y = -0.3 }, H = { nod = -8 }, RA = { -10, 50 }, LA = { 0, 46 }, RL = { 14, 10 }, LL = { -6, 10 } },
	stance(1.6),
})

-- Ult 4 Calamity Execution
-- Grab (0.5 s): look, coil, lunge snap at 0.16, overshoot, settle into the barrage hold.
build("CalamityGrab", false, {
	stance(0),
	{ t = 0.06, T = { lean = 14, y = -0.3 }, H = { nod = -16 }, RA = { 18, 18 }, LA = { 30, 20 }, RL = { 10, 6 }, LL = { 6, 6 } },
	{ t = 0.12, dir = "In", T = { lean = 34, y = -0.62 }, H = { nod = -22 }, RA = { -42, 32 }, LA = { -36, 28 }, RL = { 42, 7 }, LL = { -26, 7 } },
	{ t = 0.16, ease = "Linear", T = { lean = 32, y = -0.3 }, H = { nod = -14 }, RA = { 98, 8, -20 }, LA = { 92, 4, -18 }, RL = { 36, 6 }, LL = { -44, 6 } }, -- LUNGE
	{ t = 0.24, T = { lean = 36, y = -0.34 }, H = { nod = -10 }, RA = { 102, 4, -24 }, LA = { 96, 0, -20 }, RL = { 38, 6 }, LL = { -46, 6 } }, -- overshoot
	{ t = 0.36, dir = "InOut", T = { lean = 20, y = -0.24 }, H = { nod = -8 }, RA = { 90, 4, -6 }, LA = { 86, 4, -4 }, RL = { 16, 6 }, LL = { -10, 6 } },
	{ t = 0.5, T = { lean = 10, y = -0.1 }, H = { nod = -6 }, RA = { 90, 4 }, LA = { 86, 4 }, RL = { 10, 6 }, LL = { -5, 6 } },
})

-- Barrage hold (loop 0.36 s): shaking squeeze, arms offset, torso rocks. First = last frame.
build("CalamityBarrage", true, {
	{ t = 0, ease = "Cubic", dir = "InOut", T = { lean = 10, y = -0.1 }, H = { nod = -6 }, RA = { 90, 4 }, LA = { 86, 4 }, RL = { 10, 6 }, LL = { -5, 6 } },
	{ t = 0.09, ease = "Cubic", dir = "InOut", T = { lean = 16, turn = 4, y = -0.18 }, H = { nod = -2 }, RA = { 84, 8 }, LA = { 90, 2 }, RL = { 12, 6 }, LL = { -6, 6 } },
	{ t = 0.18, ease = "Cubic", dir = "InOut", T = { lean = 20, turn = -3, y = -0.22 }, H = { nod = 2 }, RA = { 92, 2 }, LA = { 84, 8 }, RL = { 13, 6 }, LL = { -7, 6 } },
	{ t = 0.27, ease = "Cubic", dir = "InOut", T = { lean = 14, turn = 2, y = -0.15 }, H = { nod = -3 }, RA = { 86, 6 }, LA = { 90, 4 }, RL = { 11, 6 }, LL = { -6, 6 } },
	{ t = 0.36, ease = "Cubic", dir = "InOut", T = { lean = 10, y = -0.1 }, H = { nod = -6 }, RA = { 90, 4 }, LA = { 86, 4 }, RL = { 10, 6 }, LL = { -5, 6 } },
})

-- Slam (0.8 s): starts overhead, SLAM at 0.08 with feet planted, overshoot, rebound, settle.
build("CalamitySlam", false, {
	{ t = 0, dir = "In", T = { lean = -18, y = 0.22 }, H = { nod = -26 }, RA = { 174, 10 }, LA = { 170, 14 }, RL = { 0, 6 }, LL = { 12, 6 } },
	{ t = 0.08, ease = "Linear", T = { lean = 52, y = -1.05 }, H = { nod = 12 }, RA = { 40, 20 }, LA = { 44, 18 }, RL = { 55, 12 }, LL = { -25, 12 } }, -- SLAM
	{ t = 0.15, T = { lean = 58, tilt = 3, y = -1.2 }, H = { nod = 20 }, RA = { 30, 26 }, LA = { 34, 22 }, RL = { 60, 12 }, LL = { -30, 12 } }, -- overshoot
	{ t = 0.26, dir = "InOut", T = { lean = 50, y = -1.08 }, H = { nod = 8 }, RA = { 36, 22 }, LA = { 32, 24 }, RL = { 56, 12 }, LL = { -28, 12 } },
	{ t = 0.5, dir = "InOut", T = { lean = 28, tilt = -2, y = -0.6 }, H = { nod = 0 }, RA = { 32, 20 }, LA = { 40, 20 }, RL = { 30, 9 }, LL = { -10, 9 } },
	stance(0.8),
})

-- Victim (loop 0.5 s): limp, held up, lolling head. First = last frame.
build("CalamityVictim", true, {
	{ t = 0, ease = "Cubic", dir = "InOut", T = { lean = -12 }, H = { nod = 30, tilt = 8 }, RA = { 20, 40 }, LA = { 25, 36 }, RL = { 22, 6 }, LL = { -8, 6 } },
	{ t = 0.12, ease = "Cubic", dir = "InOut", T = { lean = -15, tilt = 2 }, H = { nod = 34, tilt = 0 }, RA = { 26, 44, 4 }, LA = { 20, 38 }, RL = { 14, 6 }, LL = { 0, 6 } },
	{ t = 0.25, ease = "Cubic", dir = "InOut", T = { lean = -16, tilt = -2 }, H = { nod = 36, tilt = -6 }, RA = { 28, 46 }, LA = { 18, 40 }, RL = { 10, 6 }, LL = { 4, 6 } },
	{ t = 0.38, ease = "Cubic", dir = "InOut", T = { lean = -14 }, H = { nod = 32, tilt = 2 }, RA = { 23, 42 }, LA = { 22, 37 }, RL = { 17, 6 }, LL = { -3, 6 } },
	{ t = 0.5, ease = "Cubic", dir = "InOut", T = { lean = -12 }, H = { nod = 30, tilt = 8 }, RA = { 20, 40 }, LA = { 25, 36 }, RL = { 22, 6 }, LL = { -8, 6 } },
})

-- ================================================================================================
-- BLACK RABBIT · YUKOKU
-- ================================================================================================

-- G awakening (3.4 s). Head drops, arms cross, slow gathering crouch, wings burst out at 1.8 with
-- arms flung wide, overshoot, settle.
build("YukokuAwaken", false, {
	stance(0),
	{ t = 0.25, T = { lean = 6, y = -0.15 }, H = { nod = 16 }, RA = { 40, -10 }, LA = { 48, -8 }, RL = { -4, 5 }, LL = { 8, 5 } }, -- head leads
	{ t = 0.6, T = { lean = 8, y = -0.2 }, H = { nod = 24 }, RA = { 92, -62, 20 }, LA = { 86, -58, 20 }, RL = { 4, 5 }, LL = { 2, 5 } }, -- arms cross
	{ t = 1.1, dir = "InOut", T = { lean = 14, y = -0.3 }, H = { nod = 26, tilt = 4 }, RA = { 94, -66, 24 }, LA = { 88, -62, 24 }, RL = { 14, 7 }, LL = { -4, 7 } },
	{ t = 1.5, T = { lean = 24, y = -0.48 }, H = { nod = 28, tilt = -3 }, RA = { 95, -70, 28 }, LA = { 90, -67, 28 }, RL = { 24, 8 }, LL = { -10, 8 } },
	{ t = 1.74, dir = "In", T = { lean = 32, y = -0.6 }, H = { nod = 32 }, RA = { 96, -73, 30 }, LA = { 92, -71, 30 }, RL = { 32, 9 }, LL = { -14, 9 } }, -- wind-up
	{ t = 1.8, ease = "Linear", T = { lean = -30, y = 0.3 }, H = { nod = -32 }, RA = { 10, 112 }, LA = { 14, 108 }, RL = { -6, 16 }, LL = { 6, 16 } }, -- SNAP (wings)
	{ t = 1.9, T = { lean = -38, y = 0.4 }, H = { nod = -42, tilt = 3 }, RA = { 16, 124, 8 }, LA = { 18, 120, 6 }, RL = { -9, 19 }, LL = { 9, 19 } }, -- overshoot
	{ t = 2.15, dir = "InOut", T = { lean = -28, y = 0.3 }, H = { nod = -30 }, RA = { 12, 110 }, LA = { 14, 106 }, RL = { -7, 17 }, LL = { 7, 17 } },
	{ t = 2.7, T = { lean = -6 }, H = { nod = -8, tilt = -3 }, RA = { 20, 56 }, LA = { 24, 52 }, RL = { -6, 8 }, LL = { 6, 8 } },
	stance(3.4),
})

-- Ult 1 Meteor Crystal Rain. Leap (0.5 s): sink, eyes up, launch snap at 0.12 with a knee lift,
-- overshoot, open into the hover pose MeteorCast starts from.
build("MeteorLeap", false, {
	{ t = 0, T = { lean = 30, y = -1.0 }, H = { nod = -22 }, RA = { -45, 20 }, LA = { -42, 24 }, RL = { 55, 6 }, LL = { 40, 6 } },
	{ t = 0.08, dir = "In", T = { lean = 34, y = -1.08 }, H = { nod = -28 }, RA = { -55, 22 }, LA = { -50, 26 }, RL = { 60, 6 }, LL = { 46, 6 } },
	{ t = 0.12, ease = "Linear", T = { lean = -10, y = 0.3 }, H = { nod = -32 }, RA = { 165, 28 }, LA = { 158, 32 }, RL = { 38, 6 }, LL = { 78, 6 } }, -- LAUNCH
	{ t = 0.2, T = { lean = -16, y = 0.36 }, H = { nod = -36 }, RA = { 172, 30 }, LA = { 166, 34 }, RL = { 30, 6 }, LL = { 84, 6 } }, -- overshoot
	{ t = 0.34, dir = "InOut", T = { lean = -2, y = 0.15 }, H = { nod = 0 }, RA = { 90, 60 }, LA = { 84, 64 }, RL = { 28, 8 }, LL = { 56, 8 } },
	{ t = 0.5, T = { lean = 5 }, H = { nod = 15 }, RA = { 40, 85 }, LA = { 40, 85 }, RL = { 25, 10 }, LL = { 45, 10 } }, -- hover
})

do
	-- alternating crystal throws while hovering (2.2 s), built in a loop: each throw is a
	-- wound-back frame (eased In, torso twisted away) then a Linear snap 0.05 s later.
	local frames = {
		{ t = 0, T = { lean = 5 }, H = { nod = 18 }, RA = { 40, 85 }, LA = { 40, 85 }, RL = { 25, 10 }, LL = { 45, 10 } },
	}
	local t = 0
	for i = 1, 8 do
		local right = i % 2 == 1
		t += 0.2
		table.insert(frames, {
			t = t,
			dir = "In",
			T = { lean = -4, turn = right and 22 or -22 },
			H = { nod = 14 },
			RA = right and { 165, 44 } or { 50, 76 },
			LA = right and { 50, 76 } or { 165, 44 },
			RL = { 22, 10 },
			LL = { 48, 10 },
		})
		t += 0.05
		table.insert(frames, {
			t = t,
			ease = "Linear",
			T = { lean = 24, turn = right and -14 or 14 },
			H = { nod = 34 },
			RA = right and { 18, 8 } or { 44, 78 },
			LA = right and { 44, 78 } or { 18, 8 },
			RL = { 30, 10 },
			LL = { 40, 10 },
		})
	end
	table.insert(frames, { t = 2.2, T = { lean = 5 }, H = { nod = 15 }, RA = { 40, 85 }, LA = { 40, 85 }, RL = { 25, 10 }, LL = { 45, 10 } })
	build("MeteorCast", false, frames)
end

-- Ult 2 Blazing Wing Dash (0.6 s). Look, crouch, snap into a low dive at 0.15, overshoot, hold the
-- dive with a slight roll to 0.48, brake at 0.6.
build("WingDash", false, {
	stance(0),
	{ t = 0.05, T = { lean = 14, y = -0.3 }, H = { nod = -16 }, RA = { 10, 16 }, LA = { 24, 16 }, RL = { 8, 5 }, LL = { 6, 5 } },
	{ t = 0.12, dir = "In", T = { lean = 34, y = -0.82 }, H = { nod = -22 }, RA = { -62, 22 }, LA = { -56, 18 }, RL = { 46, 7 }, LL = { -30, 7 } },
	{ t = 0.15, ease = "Linear", T = { lean = 72, y = -0.5 }, H = { nod = -55 }, RA = { -86, 22 }, LA = { -84, 24 }, RL = { -35, 6 }, LL = { -18, 6 } }, -- DIVE
	{ t = 0.22, T = { lean = 76, y = -0.48 }, H = { nod = -58 }, RA = { -90, 26, -6 }, LA = { -88, 28 }, RL = { -40, 6 }, LL = { -22, 6 } }, -- overshoot
	{ t = 0.36, dir = "InOut", T = { lean = 71, tilt = 2, y = -0.5 }, H = { nod = -54 }, RA = { -82, 24 }, LA = { -84, 22 }, RL = { -32, 6 }, LL = { -20, 6 } },
	{ t = 0.48, dir = "In", T = { lean = 70, tilt = -2, y = -0.5 }, H = { nod = -52 }, RA = { -80, 25 }, LA = { -78, 27 }, RL = { -30, 6 }, LL = { -16, 6 } },
	{ t = 0.6, T = { lean = -12, y = -0.4 }, H = { nod = 0 }, RA = { 40, 50 }, LA = { 46, 46 }, RL = { 30, 10 }, LL = { -20, 10 } }, -- brake
})

-- Ult 3 Nova Burst (1.3 s). Curl up gathering energy (0.35), explode outward at 0.4, overshoot.
build("NovaBurst", false, {
	stance(0),
	{ t = 0.12, T = { lean = 10, y = -0.4 }, H = { nod = 14 }, RA = { 60, -30, 10 }, LA = { 54, -26, 8 }, RL = { 20, 6 }, LL = { 14, 6 } },
	{ t = 0.3, T = { lean = 16, y = -0.85 }, H = { nod = 22 }, RA = { 80, -68, 22 }, LA = { 84, -64, 22 }, RL = { 42, 8 }, LL = { 28, 8 } },
	{ t = 0.35, dir = "In", T = { lean = 20, y = -0.95 }, H = { nod = 28 }, RA = { 84, -73, 26 }, LA = { 86, -70, 26 }, RL = { 48, 8 }, LL = { 32, 8 } }, -- curled
	{ t = 0.4, ease = "Linear", T = { lean = -26, y = 0.4 }, H = { nod = -28 }, RA = { -10, 122 }, LA = { -6, 118 }, RL = { -5, 25 }, LL = { 5, 25 } }, -- BURST
	{ t = 0.48, T = { lean = -34, y = 0.48 }, H = { nod = -38 }, RA = { -16, 132, 8 }, LA = { -12, 128, 6 }, RL = { -8, 28 }, LL = { 8, 28 } }, -- overshoot
	{ t = 0.65, dir = "InOut", T = { lean = -24, y = 0.36 }, H = { nod = -26 }, RA = { -8, 118 }, LA = { -4, 114 }, RL = { -5, 24 }, LL = { 5, 24 } },
	{ t = 0.95, T = { lean = -6 }, H = { nod = -8, tilt = 3 }, RA = { 15, 62 }, LA = { 20, 56 }, RL = { -6, 10 }, LL = { 6, 10 } },
	stance(1.3),
})

-- Ult 4 Crimson Eclipse
-- Dash (0.45 s): the right hand loads across the body, cut at 0.14 sweeping out, overshoot.
build("EclipseDash", false, {
	stance(0),
	{ t = 0.04, T = { lean = 14, y = -0.3 }, H = { nod = -14 }, RA = { 10, 16 }, LA = { 24, 16 }, RL = { 8, 5 }, LL = { 6, 5 } },
	{ t = 0.1, dir = "In", T = { lean = 36, turn = 18, y = -0.82 }, H = { nod = -22, turn = -14 }, RA = { 78, -62, 30 }, LA = { -48, 20 }, RL = { 46, 7 }, LL = { -30, 7 } }, -- load
	{ t = 0.14, ease = "Linear", T = { lean = 62, turn = -20, y = -0.5 }, H = { nod = -45, turn = 10 }, RA = { 100, 40, -30 }, LA = { -80, 22 }, RL = { -30, 6 }, LL = { -15, 6 } }, -- CUT
	{ t = 0.22, T = { lean = 58, turn = -26, y = -0.52 }, H = { nod = -40, turn = 12 }, RA = { 96, 58, -36 }, LA = { -84, 24 }, RL = { -26, 6 }, LL = { -12, 6 } }, -- overshoot
	{ t = 0.34, dir = "InOut", T = { lean = 30, turn = -10, y = -0.62 }, H = { nod = -16 }, RA = { 70, 62 }, LA = { -40, 28 }, RL = { 38, 10 }, LL = { -24, 10 } },
	{ t = 0.45, T = { lean = 20, y = -0.6 }, H = { nod = -10 }, RA = { 60, 60 }, LA = { -30, 30 }, RL = { 40, 10 }, LL = { -25, 10 } },
})

-- Charge (1.8 s): head turns to aim first, small pull-back, the right arm snaps to aim with the
-- left hand bracing its wrist, then a slow building lean with a faint tremble.
build("EclipseCharge", false, {
	{ t = 0, T = { lean = 10, y = -0.2 }, H = { nod = 0 }, RA = { 30, 30 }, LA = { 30, 30 }, RL = { 20, 10 }, LL = { -15, 10 } },
	{ t = 0.12, dir = "In", T = { lean = 12, turn = 6, y = -0.24 }, H = { nod = -6, turn = -12 }, RA = { 20, 36, -10 }, LA = { 40, 10 }, RL = { 24, 11 }, LL = { -18, 11 } },
	{ t = 0.32, T = { lean = -4, turn = 18, y = -0.28 }, H = { nod = -6, turn = -14 }, RA = { 97, 2 }, LA = { 80, -50, 28 }, RL = { 29, 12 }, LL = { -24, 12 } }, -- aim
	{ t = 0.45, dir = "InOut", T = { lean = -6, turn = 20, y = -0.3 }, H = { nod = -6, turn = -15 }, RA = { 92, 4 }, LA = { 82, -51, 30 }, RL = { 30, 12 }, LL = { -25, 12 } },
	{ t = 0.8, dir = "InOut", T = { lean = -7, turn = 21, tilt = 1, y = -0.32 }, H = { nod = -7, turn = -16 }, RA = { 93, 5 }, LA = { 83, -52, 31 }, RL = { 31, 12 }, LL = { -25, 12 } },
	{ t = 1.2, dir = "InOut", T = { lean = -8, turn = 22, tilt = -1, y = -0.35 }, H = { nod = -8, turn = -16 }, RA = { 94, 6 }, LA = { 84, -52, 32 }, RL = { 32, 12 }, LL = { -26, 12 } },
	{ t = 1.5, dir = "InOut", T = { lean = -9, turn = 23, tilt = 1, y = -0.38 }, H = { nod = -9, turn = -17 }, RA = { 95, 5 }, LA = { 84, -53, 33 }, RL = { 33, 12 }, LL = { -27, 12 } },
	{ t = 1.8, T = { lean = -10, turn = 24, y = -0.4 }, H = { nod = -10, turn = -18 }, RA = { 95, 6 }, LA = { 85, -53, 34 }, RL = { 34, 12 }, LL = { -28, 12 } },
})

-- Fire (1.9 s): recoil at 0 with overshoot, hold the beam with a tremble, lean back (anticipation),
-- final push snap at 1.4, overshoot, settle to stance.
build("EclipseFire", false, {
	{ t = 0, ease = "Linear", T = { lean = -18, turn = 22, y = -0.35 }, H = { nod = -12, turn = -16 }, RA = { 100, 6 }, LA = { 88, -52, 32 }, RL = { 36, 12 }, LL = { -32, 12 } }, -- recoil
	{ t = 0.08, T = { lean = -22, turn = 24, y = -0.38 }, H = { nod = -16, turn = -16, tilt = 3 }, RA = { 104, 8 }, LA = { 90, -53, 34 }, RL = { 38, 12 }, LL = { -34, 12 } }, -- overshoot
	{ t = 0.3, dir = "InOut", T = { lean = -8, turn = 22, y = -0.4 }, H = { nod = -6, turn = -16 }, RA = { 92, 6 }, LA = { 84, -51, 32 }, RL = { 32, 12 }, LL = { -26, 12 } },
	{ t = 0.65, dir = "InOut", T = { lean = -10, turn = 23, tilt = 1.5, y = -0.42 }, H = { nod = -7, turn = -17, tilt = 2 }, RA = { 94, 5 }, LA = { 85, -52, 33 }, RL = { 33, 12 }, LL = { -27, 12 } },
	{ t = 1.0, dir = "InOut", T = { lean = -9, turn = 22, tilt = -1.5, y = -0.42 }, H = { nod = -6, turn = -16, tilt = -2 }, RA = { 93, 7 }, LA = { 84, -51, 32 }, RL = { 33, 12 }, LL = { -27, 12 } },
	{ t = 1.3, T = { lean = -12, turn = 25, y = -0.44 }, H = { nod = -8, turn = -17 }, RA = { 95, 6 }, LA = { 86, -52, 34 }, RL = { 34, 12 }, LL = { -28, 12 } },
	{ t = 1.35, dir = "In", T = { lean = -16, turn = 27, y = -0.46 }, H = { nod = -10, turn = -18 }, RA = { 98, 6 }, LA = { 87, -53, 34 }, RL = { 35, 12 }, LL = { -29, 12 } }, -- anticipation
	{ t = 1.4, ease = "Linear", T = { lean = 28, turn = 10, y = -0.6 }, H = { nod = 6, turn = -6 }, RA = { 86, 2 }, LA = { 80, -50, 30 }, RL = { 46, 13 }, LL = { -36, 13 } }, -- FINAL PUSH
	{ t = 1.48, T = { lean = 34, turn = 6, y = -0.66 }, H = { nod = 10, turn = -4 }, RA = { 84, 0 }, LA = { 78, -50, 28 }, RL = { 50, 13 }, LL = { -38, 13 } }, -- overshoot
	{ t = 1.65, dir = "InOut", T = { lean = 20, turn = 4, y = -0.42 }, H = { nod = 0 }, RA = { 60, 14 }, LA = { 62, -10, 10 }, RL = { 24, 9 }, LL = { -14, 9 } },
	stance(1.9),
})

-- Victim (loop 1.2 s): pinned back by the beam, swaying. First = last frame.
build("EclipseVictim", true, {
	{ t = 0, ease = "Cubic", dir = "InOut", T = { lean = -20 }, H = { nod = -22 }, RA = { 60, 50 }, LA = { 56, 54 }, RL = { 15, 8 }, LL = { -10, 8 } },
	{ t = 0.3, ease = "Cubic", dir = "InOut", T = { lean = -22, tilt = 2 }, H = { nod = -25, tilt = 3 }, RA = { 63, 53 }, LA = { 58, 52 }, RL = { 16, 8 }, LL = { -11, 8 } },
	{ t = 0.6, ease = "Cubic", dir = "InOut", T = { lean = -24 }, H = { nod = -27 }, RA = { 65, 55 }, LA = { 55, 50 }, RL = { 17, 8 }, LL = { -12, 8 } },
	{ t = 0.9, ease = "Cubic", dir = "InOut", T = { lean = -22, tilt = -2 }, H = { nod = -24, tilt = -3 }, RA = { 62, 51 }, LA = { 59, 55 }, RL = { 16, 8 }, LL = { -11, 8 } },
	{ t = 1.2, ease = "Cubic", dir = "InOut", T = { lean = -20 }, H = { nod = -22 }, RA = { 60, 50 }, LA = { 56, 54 }, RL = { 15, 8 }, LL = { -10, 8 } },
})

-- ================================================================================================
-- SHARED
-- ================================================================================================

-- Hit react (0.35 s): impact at 0.04 (head snaps first), overshoot, recover past neutral, stance.
build("HitReact", false, {
	stance(0),
	{ t = 0.04, ease = "Linear", T = { lean = -24, turn = -8, tilt = 4, y = -0.15 }, H = { nod = -22, tilt = -6 }, RA = { 32, 48 }, LA = { 26, 42 }, RL = { -10, 8 }, LL = { 22, 8 } }, -- IMPACT
	{ t = 0.09, T = { lean = -28, turn = -10, tilt = 5, y = -0.2 }, H = { nod = -26, tilt = -8 }, RA = { 36, 54, 6 }, LA = { 30, 46 }, RL = { -12, 8 }, LL = { 24, 8 } }, -- overshoot
	{ t = 0.18, dir = "InOut", T = { lean = -12, tilt = 2, y = -0.22 }, H = { nod = -8 }, RA = { 28, 34 }, LA = { 32, 32 }, RL = { -8, 7 }, LL = { 18, 7 } },
	{ t = 0.26, dir = "InOut", T = { lean = 10, y = -0.18 }, H = { nod = 0 }, RA = { 24, 16 }, LA = { 36, 18 }, RL = { -8, 5 }, LL = { 12, 5 } }, -- recover
	stance(0.35),
})

-- Block (loop 1.2 s): crossed guard breathing, slight weight shift. First = last frame.
build("BlockHold", true, {
	{ t = 0, ease = "Cubic", dir = "InOut", T = { lean = 12, y = -0.25 }, H = { nod = 12 }, RA = { 82, -55, 25 }, LA = { 78, -52, 25 }, RL = { 22, 8 }, LL = { -10, 8 } },
	{ t = 0.3, ease = "Cubic", dir = "InOut", T = { lean = 13, tilt = 1, y = -0.28 }, H = { nod = 13 }, RA = { 83, -56, 25 }, LA = { 79, -52, 26 }, RL = { 23, 8 }, LL = { -11, 8 } },
	{ t = 0.6, ease = "Cubic", dir = "InOut", T = { lean = 14, y = -0.3 }, H = { nod = 14 }, RA = { 84, -57, 26 }, LA = { 80, -54, 25 }, RL = { 24, 8 }, LL = { -12, 8 } },
	{ t = 0.9, ease = "Cubic", dir = "InOut", T = { lean = 13, tilt = -1, y = -0.28 }, H = { nod = 13 }, RA = { 83, -56, 25 }, LA = { 79, -53, 25 }, RL = { 23, 8 }, LL = { -11, 8 } },
	{ t = 1.2, ease = "Cubic", dir = "InOut", T = { lean = 12, y = -0.25 }, H = { nod = 12 }, RA = { 82, -55, 25 }, LA = { 78, -52, 25 }, RL = { 22, 8 }, LL = { -10, 8 } },
})

-- Dummy punch (0.5 s): head turns, torso winds, PUNCH at 0.2, overshoot, settle.
build("DummyPunch", false, {
	stance(0),
	{ t = 0.08, T = { lean = 4, turn = 10, y = -0.18 }, H = { nod = -6, turn = -6 }, RA = { 10, 18, 6 }, LA = { 50, 12 }, RL = { 0, 5 }, LL = { -2, 5 } },
	{ t = 0.16, dir = "In", T = { lean = -6, turn = 30, y = -0.22 }, H = { nod = -4, turn = -22 }, RA = { -32, 22, 10 }, LA = { 62, 8 }, RL = { 12, 6 }, LL = { -10, 6 } }, -- wind-up
	{ t = 0.2, ease = "Linear", T = { lean = 16, turn = -24, y = -0.3 }, H = { nod = 2, turn = 16 }, RA = { 92, 0 }, LA = { 18, 22 }, RL = { 25, 6 }, LL = { -15, 6 } }, -- PUNCH
	{ t = 0.27, T = { lean = 20, turn = -30, y = -0.32 }, H = { nod = 4, turn = 20 }, RA = { 97, -5 }, LA = { 14, 24 }, RL = { 28, 6 }, LL = { -17, 6 } }, -- overshoot
	{ t = 0.37, dir = "InOut", T = { lean = 12, turn = -10, y = -0.22 }, H = { nod = -2, turn = 6 }, RA = { 60, 6 }, LA = { 30, 18 }, RL = { 6, 5 }, LL = { 4, 5 } },
	stance(0.5),
})

-- Dummy slam (0.95 s): crouch, hop with the arms up and a knee lift, SLAM at 0.55, overshoot.
build("DummySlam", false, {
	stance(0),
	{ t = 0.15, dir = "In", T = { lean = 26, y = -0.82 }, H = { nod = -14 }, RA = { -32, 22 }, LA = { -28, 18 }, RL = { 42, 7 }, LL = { -22, 7 } },
	{ t = 0.3, T = { lean = -15, y = 0.2 }, H = { nod = -20 }, RA = { 170, 10 }, LA = { 166, 14 }, RL = { 30, 6 }, LL = { 52, 6 } },
	{ t = 0.5, dir = "In", T = { lean = -20, y = 0.26 }, H = { nod = -24 }, RA = { 178, 12 }, LA = { 174, 14 }, RL = { 30, 6 }, LL = { 54, 6 } }, -- wind-up
	{ t = 0.55, ease = "Linear", T = { lean = 50, y = -1.05 }, H = { nod = 12 }, RA = { 36, 24 }, LA = { 40, 22 }, RL = { 50, 11 }, LL = { -25, 11 } }, -- SLAM
	{ t = 0.62, T = { lean = 56, tilt = 3, y = -1.16 }, H = { nod = 18 }, RA = { 28, 28 }, LA = { 32, 24 }, RL = { 55, 11 }, LL = { -28, 11 } }, -- overshoot
	{ t = 0.75, dir = "InOut", T = { lean = 36, y = -0.7 }, H = { nod = 4 }, RA = { 30, 24 }, LA = { 36, 22 }, RL = { 34, 9 }, LL = { -12, 9 } },
	stance(0.95),
})

print(("[BuildUltimateAnimations] built %d KeyframeSequences in ReplicatedStorage.UltimateAnimations"):format(built))

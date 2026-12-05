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

	ANTICIPATION + SNAP
	  Every attack follows the same recipe: a slow wind-up keyframe eased IN (the body pulls back),
	  then the impact keyframe only 0.04-0.06 s later with Linear easing (the snap), a small
	  overshoot, then an eased settle back to the fighting stance.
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

-- G awakening (3.2 s). Hand to the face, finger crack at 1.2, crouch, then the snap at 1.9 when the
-- mask + Centipede Kagune attach, overshoot, settle.
build("KakujaAwaken", false, {
	stance(0),
	{ t = 0.45, T = { lean = 4, y = -0.1 }, H = { nod = 22, tilt = 6 }, RA = { 128, -38, 20 }, LA = { 10, 8 }, RL = { 0, 4 }, LL = { 0, 4 } },
	{ t = 1.12, dir = "In", T = { lean = 6, y = -0.12 }, H = { nod = 26, tilt = 10 }, RA = { 140, -44, 35 }, LA = { 8, 8 }, RL = { 0, 4 }, LL = { 0, 4 } },
	{ t = 1.2, ease = "Linear", T = { lean = 4, y = -0.1 }, H = { nod = 18, tilt = 18 }, RA = { 112, -30, -10 }, LA = { 8, 8 }, RL = { 0, 4 }, LL = { 0, 4 } }, -- CRACK
	{ t = 1.45, T = { lean = 6 }, H = { nod = 20, tilt = 14 }, RA = { 118, -34, 0 }, LA = { 8, 8 }, RL = { 0, 4 }, LL = { 0, 4 } },
	{ t = 1.84, dir = "In", T = { lean = 30, y = -0.75 }, H = { nod = 30 }, RA = { 45, -25, 0 }, LA = { 45, -25, 0 }, RL = { 30, 8 }, LL = { -10, 8 } }, -- wind-up
	{ t = 1.9, ease = "Linear", T = { lean = -26, y = 0.25 }, H = { nod = -30 }, RA = { 20, 105, 0 }, LA = { 20, 105, 0 }, RL = { -6, 14 }, LL = { 6, 14 } }, -- SNAP
	{ t = 2.15, T = { lean = -30, y = 0.3 }, H = { nod = -34 }, RA = { 24, 112, 0 }, LA = { 24, 112, 0 }, RL = { -8, 16 }, LL = { 8, 16 } }, -- overshoot
	{ t = 2.6, T = { lean = -8, y = 0 }, H = { nod = -10 }, RA = { 20, 60 }, LA = { 20, 60 }, RL = { -6, 10 }, LL = { 6, 10 } },
	stance(3.2),
})

-- Ult 1 Rampage (1.6 s). Crouch + pull (0.45), arms rise while the tendrils pull (0.9), SLAM at 0.95.
build("Rampage", false, {
	stance(0),
	{ t = 0.35, dir = "In", T = { lean = 35, y = -0.9 }, H = { nod = -20 }, RA = { 60, 42 }, LA = { 60, 42 }, RL = { 40, 10 }, LL = { -20, 10 } },
	{ t = 0.45, T = { lean = 30, y = -0.85 }, H = { nod = -22 }, RA = { 70, 48, 20 }, LA = { 70, 48, 20 }, RL = { 40, 10 }, LL = { -20, 10 } },
	{ t = 0.9, dir = "In", T = { lean = -14, y = 0.2 }, H = { nod = -30 }, RA = { 172, 20 }, LA = { 172, 20 }, RL = { 0, 6 }, LL = { 0, 6 } }, -- wind-up overhead
	{ t = 0.95, ease = "Linear", T = { lean = 48, y = -1.05 }, H = { nod = 10 }, RA = { 38, 30 }, LA = { 38, 30 }, RL = { 50, 12 }, LL = { -25, 12 } }, -- SLAM
	{ t = 1.05, T = { lean = 52, y = -1.15 }, H = { nod = 14 }, RA = { 30, 34 }, LA = { 30, 34 }, RL = { 54, 12 }, LL = { -28, 12 } },
	{ t = 1.3, T = { lean = 30, y = -0.6 }, H = { nod = 0 }, RA = { 30, 25 }, LA = { 34, 25 }, RL = { 30, 8 }, LL = { -10, 8 } },
	stance(1.6),
})

-- Ult 2 Kakuja Blitz (1.3 s). Coil (0.18), teleport snap (0.22), three slashes (0.34/0.46/0.58), launch (0.78).
build("KakujaBlitz", false, {
	stance(0),
	{ t = 0.18, dir = "In", T = { lean = 42, y = -0.75 }, H = { nod = -25 }, RA = { -55, 20 }, LA = { -55, 20 }, RL = { 45, 6 }, LL = { -30, 6 } },
	{ t = 0.22, ease = "Linear", T = { lean = 50, y = -0.6 }, H = { nod = -30 }, RA = { -75, 25 }, LA = { -75, 25 }, RL = { 30, 6 }, LL = { -45, 6 } }, -- dash
	{ t = 0.3, dir = "In", T = { lean = 15, turn = 30, y = -0.3 }, RA = { 150, 70, 30 }, LA = { 40, 20 }, RL = { 20, 8 }, LL = { -10, 8 } }, -- wind-up slash 1
	{ t = 0.34, ease = "Linear", T = { lean = 25, turn = -35, y = -0.4 }, RA = { 30, -45, -20 }, LA = { 40, 20 }, RL = { 25, 8 }, LL = { -15, 8 } }, -- SLASH 1
	{ t = 0.42, dir = "In", T = { lean = 15, turn = -30, y = -0.3 }, RA = { 40, -30 }, LA = { 150, 70, 30 }, RL = { 20, 8 }, LL = { -10, 8 } },
	{ t = 0.46, ease = "Linear", T = { lean = 25, turn = 35, y = -0.4 }, RA = { 40, -20 }, LA = { 30, -45, -20 }, RL = { 25, 8 }, LL = { -15, 8 } }, -- SLASH 2
	{ t = 0.54, dir = "In", T = { lean = 10, turn = 0, y = -0.2 }, RA = { 160, 30 }, LA = { 160, 30 }, RL = { 20, 8 }, LL = { -10, 8 } },
	{ t = 0.58, ease = "Linear", T = { lean = 35, y = -0.5 }, RA = { 40, -10 }, LA = { 40, -10 }, RL = { 30, 8 }, LL = { -20, 8 } }, -- SLASH 3 (X cut)
	{ t = 0.72, dir = "In", T = { lean = 40, y = -0.95 }, H = { nod = 10 }, RA = { -20, 20 }, LA = { -20, 20 }, RL = { 50, 8 }, LL = { -30, 8 } }, -- crouch for the launch
	{ t = 0.78, ease = "Linear", T = { lean = -22, y = 0.35 }, H = { nod = -35 }, RA = { 175, 10 }, LA = { 175, 10 }, RL = { -10, 6 }, LL = { 30, 6 } }, -- LAUNCH
	{ t = 0.92, T = { lean = -26, y = 0.4 }, H = { nod = -38 }, RA = { 178, 14 }, LA = { 178, 14 }, RL = { -12, 6 }, LL = { 34, 6 } },
	stance(1.3),
})

-- Ult 3 Blood Roar (1.6 s). Deep inhale arching back (0.45), ROAR snaps forward (0.5), held with tremble.
build("BloodRoar", false, {
	stance(0),
	{ t = 0.45, dir = "In", T = { lean = -18, y = -0.25 }, H = { nod = -28 }, RA = { 35, -12 }, LA = { 35, -12 }, RL = { 0, 6 }, LL = { 0, 6 } },
	{ t = 0.5, ease = "Linear", T = { lean = 22, y = -0.4 }, H = { nod = -12 }, RA = { -35, 75 }, LA = { -35, 75 }, RL = { 22, 14 }, LL = { -12, 14 } }, -- ROAR
	{ t = 0.62, T = { lean = 28, y = -0.5 }, H = { nod = -16 }, RA = { -40, 82 }, LA = { -40, 82 }, RL = { 26, 15 }, LL = { -14, 15 } },
	{ t = 0.8, T = { lean = 24, y = -0.45 }, H = { nod = -10, tilt = 4 }, RA = { -36, 78 }, LA = { -36, 78 }, RL = { 24, 14 }, LL = { -12, 14 } },
	{ t = 1.0, T = { lean = 27, y = -0.48 }, H = { nod = -14, tilt = -4 }, RA = { -38, 80 }, LA = { -38, 80 }, RL = { 24, 14 }, LL = { -12, 14 } },
	{ t = 1.2, T = { lean = 22, y = -0.4 }, H = { nod = -10 }, RA = { -30, 70 }, LA = { -30, 70 }, RL = { 20, 12 }, LL = { -10, 12 } },
	stance(1.6),
})

-- Ult 4 Calamity Execution
build("CalamityGrab", false, {
	stance(0),
	{ t = 0.12, dir = "In", T = { lean = 32, y = -0.6 }, H = { nod = -20 }, RA = { -40, 30 }, LA = { -40, 30 }, RL = { 40, 6 }, LL = { -25, 6 } },
	{ t = 0.16, ease = "Linear", T = { lean = 30, y = -0.3 }, H = { nod = -15 }, RA = { 95, 6, -20 }, LA = { 95, 6, -20 }, RL = { 35, 6 }, LL = { -40, 6 } }, -- lunge
	{ t = 0.5, T = { lean = 15, y = -0.2 }, H = { nod = -8 }, RA = { 88, 4 }, LA = { 88, 4 }, RL = { 10, 6 }, LL = { -5, 6 } },
})

build("CalamityBarrage", true, {
	{ t = 0, ease = "Cubic", dir = "InOut", T = { lean = 10, y = -0.1 }, H = { nod = -6 }, RA = { 90, 4 }, LA = { 86, 4 }, RL = { 10, 6 }, LL = { -5, 6 } },
	{ t = 0.18, ease = "Cubic", dir = "InOut", T = { lean = 18, y = -0.2 }, H = { nod = 0 }, RA = { 84, 6 }, LA = { 92, 6 }, RL = { 12, 6 }, LL = { -6, 6 } },
	{ t = 0.36, ease = "Cubic", dir = "InOut", T = { lean = 10, y = -0.1 }, H = { nod = -6 }, RA = { 90, 4 }, LA = { 86, 4 }, RL = { 10, 6 }, LL = { -5, 6 } },
})

build("CalamitySlam", false, {
	{ t = 0, dir = "In", T = { lean = -16, y = 0.2 }, H = { nod = -25 }, RA = { 172, 10 }, LA = { 172, 10 }, RL = { 0, 6 }, LL = { 10, 6 } },
	{ t = 0.08, ease = "Linear", T = { lean = 52, y = -1.05 }, H = { nod = 12 }, RA = { 40, 20 }, LA = { 40, 20 }, RL = { 55, 10 }, LL = { -25, 10 } }, -- SLAM
	{ t = 0.25, T = { lean = 56, y = -1.15 }, H = { nod = 16 }, RA = { 32, 24 }, LA = { 32, 24 }, RL = { 58, 10 }, LL = { -28, 10 } },
	stance(0.8),
})

build("CalamityVictim", true, {
	{ t = 0, ease = "Cubic", dir = "InOut", T = { lean = -12 }, H = { nod = 30, tilt = 8 }, RA = { 20, 40 }, LA = { 25, 36 }, RL = { 22, 6 }, LL = { -8, 6 } },
	{ t = 0.25, ease = "Cubic", dir = "InOut", T = { lean = -16 }, H = { nod = 36, tilt = -6 }, RA = { 28, 46 }, LA = { 18, 40 }, RL = { 10, 6 }, LL = { 4, 6 } },
	{ t = 0.5, ease = "Cubic", dir = "InOut", T = { lean = -12 }, H = { nod = 30, tilt = 8 }, RA = { 20, 40 }, LA = { 25, 36 }, RL = { 22, 6 }, LL = { -8, 6 } },
})

-- ================================================================================================
-- BLACK RABBIT · YUKOKU
-- ================================================================================================

-- G awakening (3.4 s). Arms cross, crouch, wings burst out at 1.8 with arms flung wide.
build("YukokuAwaken", false, {
	stance(0),
	{ t = 0.5, T = { lean = 6 }, H = { nod = 22 }, RA = { 92, -62, 20 }, LA = { 88, -58, 20 }, RL = { 0, 4 }, LL = { 0, 4 } },
	{ t = 1.74, dir = "In", T = { lean = 30, y = -0.55 }, H = { nod = 30 }, RA = { 96, -72, 30 }, LA = { 92, -70, 30 }, RL = { 30, 8 }, LL = { -12, 8 } }, -- wind-up
	{ t = 1.8, ease = "Linear", T = { lean = -30, y = 0.3 }, H = { nod = -32 }, RA = { 10, 112 }, LA = { 10, 112 }, RL = { -6, 16 }, LL = { 6, 16 } }, -- SNAP
	{ t = 2.08, T = { lean = -34, y = 0.38 }, H = { nod = -36 }, RA = { 14, 120 }, LA = { 14, 120 }, RL = { -8, 18 }, LL = { 8, 18 } },
	{ t = 2.7, T = { lean = -6 }, H = { nod = -8 }, RA = { 20, 55 }, LA = { 20, 55 }, RL = { -6, 8 }, LL = { 6, 8 } },
	stance(3.4),
})

-- Ult 1 Meteor Crystal Rain
build("MeteorLeap", false, {
	{ t = 0, dir = "In", T = { lean = 30, y = -1.0 }, H = { nod = -20 }, RA = { -45, 20 }, LA = { -45, 20 }, RL = { 55, 6 }, LL = { 40, 6 } },
	{ t = 0.12, ease = "Linear", T = { lean = -10, y = 0.3 }, H = { nod = -30 }, RA = { 165, 28 }, LA = { 165, 28 }, RL = { 40, 6 }, LL = { 75, 6 } }, -- launch
	{ t = 0.5, T = { lean = 5 }, H = { nod = 15 }, RA = { 40, 85 }, LA = { 40, 85 }, RL = { 25, 10 }, LL = { 45, 10 } }, -- hover
})

do
	-- alternating crystal throws while hovering (2.2 s), built in a loop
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
			T = { lean = 0, turn = right and 18 or -18 },
			H = { nod = 20 },
			RA = right and { 160, 40 } or { 40, 80 },
			LA = right and { 40, 80 } or { 160, 40 },
			RL = { 25, 10 },
			LL = { 45, 10 },
		})
		t += 0.05
		table.insert(frames, {
			t = t,
			ease = "Linear",
			T = { lean = 22, turn = right and -12 or 12 },
			H = { nod = 32 },
			RA = right and { 20, 10 } or { 40, 80 },
			LA = right and { 40, 80 } or { 20, 10 },
			RL = { 25, 10 },
			LL = { 45, 10 },
		})
	end
	table.insert(frames, { t = 2.2, T = { lean = 5 }, H = { nod = 15 }, RA = { 40, 85 }, LA = { 40, 85 }, RL = { 25, 10 }, LL = { 45, 10 } })
	build("MeteorCast", false, frames)
end

-- Ult 2 Blazing Wing Dash (0.6 s). Crouch, snap into a low dive at 0.15, brake at the end.
build("WingDash", false, {
	stance(0),
	{ t = 0.12, dir = "In", T = { lean = 32, y = -0.8 }, H = { nod = -22 }, RA = { -60, 20 }, LA = { -60, 20 }, RL = { 45, 6 }, LL = { -30, 6 } },
	{ t = 0.15, ease = "Linear", T = { lean = 72, y = -0.5 }, H = { nod = -55 }, RA = { -85, 22 }, LA = { -85, 22 }, RL = { -35, 6 }, LL = { -20, 6 } }, -- DIVE
	{ t = 0.48, T = { lean = 70, y = -0.5 }, H = { nod = -52 }, RA = { -80, 25 }, LA = { -80, 25 }, RL = { -30, 6 }, LL = { -18, 6 } },
	{ t = 0.6, T = { lean = -12, y = -0.4 }, H = { nod = 0 }, RA = { 40, 50 }, LA = { 40, 50 }, RL = { 30, 10 }, LL = { -20, 10 } }, -- brake
})

-- Ult 3 Nova Burst (1.3 s). Curl up gathering energy (0.35), explode outward at 0.4.
build("NovaBurst", false, {
	stance(0),
	{ t = 0.35, dir = "In", T = { lean = 18, y = -0.9 }, H = { nod = 25 }, RA = { 82, -72, 25 }, LA = { 82, -72, 25 }, RL = { 45, 8 }, LL = { 30, 8 } },
	{ t = 0.4, ease = "Linear", T = { lean = -26, y = 0.4 }, H = { nod = -28 }, RA = { -10, 122 }, LA = { -10, 122 }, RL = { -5, 25 }, LL = { 5, 25 } }, -- BURST
	{ t = 0.55, T = { lean = -30, y = 0.45 }, H = { nod = -32 }, RA = { -14, 128 }, LA = { -14, 128 }, RL = { -6, 27 }, LL = { 6, 27 } },
	{ t = 0.9, T = { lean = -6 }, H = { nod = -8 }, RA = { 15, 60 }, LA = { 15, 60 }, RL = { -6, 10 }, LL = { 6, 10 } },
	stance(1.3),
})

-- Ult 4 Crimson Eclipse
build("EclipseDash", false, {
	stance(0),
	{ t = 0.1, dir = "In", T = { lean = 35, y = -0.8 }, H = { nod = -20 }, RA = { -50, 20 }, LA = { -50, 20 }, RL = { 45, 6 }, LL = { -30, 6 } },
	{ t = 0.14, ease = "Linear", T = { lean = 62, y = -0.5 }, H = { nod = -45 }, RA = { 100, -20, -30 }, LA = { -80, 20 }, RL = { -30, 6 }, LL = { -15, 6 } }, -- dash-through cut
	{ t = 0.45, T = { lean = 20, y = -0.6 }, H = { nod = -10 }, RA = { 60, 60 }, LA = { -30, 30 }, RL = { 40, 10 }, LL = { -25, 10 } },
})

build("EclipseCharge", false, {
	{ t = 0, T = { lean = 10, y = -0.2 }, H = { nod = 0 }, RA = { 30, 30 }, LA = { 30, 30 }, RL = { 20, 10 }, LL = { -15, 10 } },
	{ t = 0.4, T = { lean = -6, turn = 20, y = -0.3 }, H = { nod = -6, turn = -15 }, RA = { 92, 4, 0 }, LA = { 82, -42, 30 }, RL = { 30, 12 }, LL = { -25, 12 } }, -- aim
	{ t = 1.2, T = { lean = -8, turn = 22, y = -0.35 }, H = { nod = -8, turn = -16 }, RA = { 94, 6, 0 }, LA = { 84, -44, 32 }, RL = { 32, 12 }, LL = { -26, 12 } },
	{ t = 1.8, T = { lean = -10, turn = 24, y = -0.4 }, H = { nod = -10, turn = -18 }, RA = { 95, 6, 0 }, LA = { 85, -45, 34 }, RL = { 34, 12 }, LL = { -28, 12 } },
})

build("EclipseFire", false, {
	{ t = 0, ease = "Linear", T = { lean = -18, turn = 22, y = -0.35 }, H = { nod = -10, turn = -16 }, RA = { 98, 6 }, LA = { 86, -44, 32 }, RL = { 36, 12 }, LL = { -30, 12 } }, -- recoil
	{ t = 0.25, T = { lean = -8, turn = 22, y = -0.4 }, H = { nod = -6, turn = -16 }, RA = { 92, 6 }, LA = { 84, -44, 32 }, RL = { 32, 12 }, LL = { -26, 12 } },
	{ t = 1.34, dir = "In", T = { lean = -14, turn = 26, y = -0.45 }, H = { nod = -8, turn = -18 }, RA = { 96, 6 }, LA = { 86, -46, 34 }, RL = { 34, 12 }, LL = { -28, 12 } },
	{ t = 1.4, ease = "Linear", T = { lean = 28, turn = 10, y = -0.6 }, H = { nod = 6 }, RA = { 86, 2 }, LA = { 80, -40, 30 }, RL = { 45, 12 }, LL = { -35, 12 } }, -- FINAL PUSH
	stance(1.9),
})

build("EclipseVictim", true, {
	{ t = 0, ease = "Cubic", dir = "InOut", T = { lean = -20 }, H = { nod = -22 }, RA = { 60, 50 }, LA = { 60, 50 }, RL = { 15, 8 }, LL = { -10, 8 } },
	{ t = 0.6, ease = "Cubic", dir = "InOut", T = { lean = -23 }, H = { nod = -26 }, RA = { 64, 54 }, LA = { 58, 48 }, RL = { 17, 8 }, LL = { -12, 8 } },
	{ t = 1.2, ease = "Cubic", dir = "InOut", T = { lean = -20 }, H = { nod = -22 }, RA = { 60, 50 }, LA = { 60, 50 }, RL = { 15, 8 }, LL = { -10, 8 } },
})

-- ================================================================================================
-- SHARED
-- ================================================================================================
build("HitReact", false, {
	stance(0),
	{ t = 0.04, ease = "Linear", T = { lean = -22, y = -0.15 }, H = { nod = -18 }, RA = { 30, 45 }, LA = { 30, 45 }, RL = { -10, 8 }, LL = { 20, 8 } },
	{ t = 0.12, T = { lean = -16, y = -0.2 }, H = { nod = -12 }, RA = { 26, 38 }, LA = { 26, 38 }, RL = { -6, 8 }, LL = { 16, 8 } },
	stance(0.35),
})

build("BlockHold", true, {
	{ t = 0, ease = "Cubic", dir = "InOut", T = { lean = 12, y = -0.25 }, H = { nod = 12 }, RA = { 82, -55, 25 }, LA = { 78, -52, 25 }, RL = { 22, 8 }, LL = { -10, 8 } },
	{ t = 0.6, ease = "Cubic", dir = "InOut", T = { lean = 14, y = -0.3 }, H = { nod = 14 }, RA = { 84, -56, 25 }, LA = { 80, -54, 25 }, RL = { 24, 8 }, LL = { -12, 8 } },
	{ t = 1.2, ease = "Cubic", dir = "InOut", T = { lean = 12, y = -0.25 }, H = { nod = 12 }, RA = { 82, -55, 25 }, LA = { 78, -52, 25 }, RL = { 22, 8 }, LL = { -10, 8 } },
})

build("DummyPunch", false, {
	stance(0),
	{ t = 0.16, dir = "In", T = { lean = -6, turn = 28, y = -0.2 }, RA = { -30, 20, 10 }, LA = { 60, 10 }, RL = { 10, 6 }, LL = { -10, 6 } },
	{ t = 0.2, ease = "Linear", T = { lean = 16, turn = -24, y = -0.3 }, RA = { 92, 0, 0 }, LA = { 20, 20 }, RL = { 25, 6 }, LL = { -15, 6 } }, -- PUNCH
	{ t = 0.28, T = { lean = 18, turn = -28, y = -0.3 }, RA = { 96, -4 }, LA = { 18, 22 }, RL = { 27, 6 }, LL = { -16, 6 } },
	stance(0.5),
})

build("DummySlam", false, {
	stance(0),
	{ t = 0.15, dir = "In", T = { lean = 25, y = -0.8 }, RA = { -30, 20 }, LA = { -30, 20 }, RL = { 40, 6 }, LL = { -20, 6 } },
	{ t = 0.3, T = { lean = -15, y = 0.2 }, H = { nod = -20 }, RA = { 172, 10 }, LA = { 172, 10 }, RL = { 30, 6 }, LL = { 50, 6 } },
	{ t = 0.5, dir = "In", T = { lean = -18, y = 0.25 }, H = { nod = -22 }, RA = { 176, 12 }, LA = { 176, 12 }, RL = { 30, 6 }, LL = { 50, 6 } },
	{ t = 0.55, ease = "Linear", T = { lean = 50, y = -1.05 }, H = { nod = 12 }, RA = { 36, 24 }, LA = { 36, 24 }, RL = { 50, 10 }, LL = { -25, 10 } }, -- SLAM
	{ t = 0.65, T = { lean = 54, y = -1.12 }, H = { nod = 15 }, RA = { 30, 26 }, LA = { 30, 26 }, RL = { 54, 10 }, LL = { -27, 10 } },
	stance(0.95),
})

print(("[BuildUltimateAnimations] built %d KeyframeSequences in ReplicatedStorage.UltimateAnimations"):format(built))

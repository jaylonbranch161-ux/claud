--[[
	PosePlayer   (ReplicatedStorage > AwakenedKit > PosePlayer)   -- ModuleScript, used by the client

	Plays the KeyframeSequences that the command-bar script built in ReplicatedStorage.UltimateAnimations.
	It reads every Keyframe/Pose itself and writes Motor6D.Transform each frame (after the Animator has
	run), so the moves animate with NO uploading and NO animation ids. It works on R6 and R15 bodies:
	poses are stored for R6 and converted to whatever joints the body really has.

	Every client runs it for every character, so everybody sees the same animation.

	Also animates the awakened gear (kagune segments, wing feathers): any Motor6D inside a model tagged
	"AwakenedGear" with a WiggleAmp attribute sways on its own.

	API
	  PosePlayer.Play(character, animationName, { Speed = 1, FadeIn = 0.06, FadeOut = 0.15, Hold = false })
	      -> handle with handle:Stop(fadeOut?)
	  PosePlayer.Stop(character, fadeOut?)
	  PosePlayer.Length(animationName) -> seconds
	  PosePlayer.HitStop({ characters }, seconds)   freeze poses for an impact frame
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(script.Parent:WaitForChild("Config"))

local PosePlayer = {}

-- R6 joint frames (Motor6D.C0 on a standard R6 rig): used to turn the stored R6 poses back into
-- character space, so they can be re-applied to any rig.
local R6_C0 = {
	Torso = CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0),
	Head = CFrame.new(0, 1, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0),
	["Right Arm"] = CFrame.new(1, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0),
	["Left Arm"] = CFrame.new(-1, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0),
	["Right Leg"] = CFrame.new(1, -1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0),
	["Left Leg"] = CFrame.new(-1, -1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0),
}

-- Which R15 part each R6 pose drives.
local R15_PART = {
	Torso = "LowerTorso",
	Head = "Head",
	["Right Arm"] = "RightUpperArm",
	["Left Arm"] = "LeftUpperArm",
	["Right Leg"] = "RightUpperLeg",
	["Left Leg"] = "LeftUpperLeg",
}

local EASE_STYLE = {
	[Enum.PoseEasingStyle.Linear] = Enum.EasingStyle.Linear,
	[Enum.PoseEasingStyle.Cubic] = Enum.EasingStyle.Cubic,
	[Enum.PoseEasingStyle.Elastic] = Enum.EasingStyle.Elastic,
	[Enum.PoseEasingStyle.Bounce] = Enum.EasingStyle.Bounce,
}

local EASE_DIRECTION = {
	[Enum.PoseEasingDirection.In] = Enum.EasingDirection.In,
	[Enum.PoseEasingDirection.Out] = Enum.EasingDirection.Out,
	[Enum.PoseEasingDirection.InOut] = Enum.EasingDirection.InOut,
}

local function rotationOnly(cf: CFrame): CFrame
	return cf - cf.Position
end

-- Decoding -----------------------------------------------------------------------------------------
local cache: { [string]: any } = {}

local function decode(name: string)
	local cached = cache[name]
	if cached ~= nil then
		return cached or nil
	end
	local folder = ReplicatedStorage:FindFirstChild(Config.AnimationFolder)
	local sequence = folder and folder:FindFirstChild(name)
	if not sequence or not sequence:IsA("KeyframeSequence") then
		warn(("[PosePlayer] Missing animation '%s'. Run the BuildUltimateAnimations command-bar script."):format(name))
		cache[name] = false
		return nil
	end

	local frames = {}
	for _, keyframe in ipairs(sequence:GetChildren()) do
		if keyframe:IsA("Keyframe") then
			local poses = {}
			for _, pose in ipairs(keyframe:GetDescendants()) do
				if pose:IsA("Pose") and pose.Weight > 0 then
					local c0 = R6_C0[pose.Name]
					if c0 then
						local r = rotationOnly(c0)
						poses[pose.Name] = {
							CFrame = r * pose.CFrame * r:Inverse(), -- character space
							Style = pose.EasingStyle,
							Direction = pose.EasingDirection,
						}
					end
				end
			end
			table.insert(frames, { Time = keyframe.Time, Poses = poses })
		end
	end
	table.sort(frames, function(a, b)
		return a.Time < b.Time
	end)

	local data = {
		Frames = frames,
		Length = #frames > 0 and frames[#frames].Time or 0,
		Loop = sequence.Loop,
	}
	cache[name] = data
	return data
end

local function sample(data, t: number)
	local frames = data.Frames
	if #frames == 0 then
		return {}
	end
	if data.Loop and data.Length > 0 then
		t = t % data.Length
	end
	local a, b = frames[1], frames[1]
	for i = 1, #frames do
		if frames[i].Time <= t then
			a = frames[i]
			b = frames[i + 1] or frames[i]
		else
			break
		end
	end
	local out = {}
	for name, poseA in pairs(a.Poses) do
		local poseB = b.Poses[name]
		if not poseB or a == b or poseA.Style == Enum.PoseEasingStyle.Constant or b.Time <= a.Time then
			out[name] = poseA.CFrame
		else
			local alpha = math.clamp((t - a.Time) / (b.Time - a.Time), 0, 1)
			alpha = TweenService:GetValue(
				alpha,
				EASE_STYLE[poseA.Style] or Enum.EasingStyle.Linear,
				EASE_DIRECTION[poseA.Direction] or Enum.EasingDirection.Out
			)
			out[name] = poseA.CFrame:Lerp(poseB.CFrame, alpha)
		end
	end
	return out
end

-- Joints -------------------------------------------------------------------------------------------
local function jointsOf(character: Model)
	local joints = {}
	local isR15 = character:FindFirstChild("UpperTorso") ~= nil
	for _, motor in ipairs(character:GetDescendants()) do
		if motor:IsA("Motor6D") and motor.Part1 and not motor:GetAttribute("GearJoint") then
			for poseName in pairs(R6_C0) do
				local partName = isR15 and R15_PART[poseName] or poseName
				if motor.Part1.Name == partName then
					joints[poseName] = motor
				end
			end
		end
	end
	return joints
end

-- Playback -----------------------------------------------------------------------------------------
local active: { [Model]: any } = {}

function PosePlayer.Length(name: string): number
	local data = decode(name)
	return data and data.Length or 0
end

function PosePlayer.Play(character: Model?, name: string, options: { [string]: any }?)
	if not character then
		return nil
	end
	local data = decode(name)
	if not data then
		return nil
	end
	options = options or {}
	local track = {
		Name = name,
		Data = data,
		Start = os.clock(),
		Speed = options.Speed or 1,
		FadeIn = options.FadeIn or 0.06,
		FadeOut = options.FadeOut or 0.15,
		Hold = options.Hold == true,
		Joints = jointsOf(character),
		StopAt = nil,
	}
	function track:Stop(fadeOut: number?)
		if not self.StopAt then
			self.FadeOut = fadeOut or self.FadeOut
			self.StopAt = os.clock()
		end
	end
	active[character] = track
	return track
end

function PosePlayer.Stop(character: Model?, fadeOut: number?)
	local track = character and active[character]
	if track then
		track:Stop(fadeOut)
	end
end

function PosePlayer.SetSpeed(character: Model?, speed: number)
	local track = character and active[character]
	if track then
		-- keep the current position in the animation while changing speed
		local now = os.clock()
		local t = (now - track.Start) * track.Speed
		track.Speed = math.max(speed, 0.001)
		track.Start = now - t / track.Speed
	end
end

-- Freeze the current pose of these characters for a moment (anime hit-stop on heavy impacts).
function PosePlayer.HitStop(characters: { Model? }, duration: number)
	local now = os.clock()
	for _, character in ipairs(characters) do
		local track = character and active[character]
		if track and not track.StopAt then
			if not track.FreezeUntil or track.FreezeUntil < now then
				track.FrozenT = (now - track.Start) * track.Speed
			end
			track.FreezeUntil = now + duration
		end
	end
end

function PosePlayer.IsPlaying(character: Model?, name: string?): boolean
	local track = character and active[character]
	return track ~= nil and track.StopAt == nil and (name == nil or track.Name == name)
end

-- Gear wiggle ----------------------------------------------------------------------------------------
local gearMotors: { [Motor6D]: boolean } = {}

local function scanGear(model: Instance)
	for _, motor in ipairs(model:GetDescendants()) do
		if motor:IsA("Motor6D") and motor:GetAttribute("WiggleAmp") then
			gearMotors[motor] = true
		end
	end
end

for _, model in ipairs(CollectionService:GetTagged("AwakenedGear")) do
	scanGear(model)
end
CollectionService:GetInstanceAddedSignal("AwakenedGear"):Connect(function(model)
	scanGear(model)
	-- parts can stream in a moment later
	model.DescendantAdded:Connect(function(child)
		if child:IsA("Motor6D") and child:GetAttribute("WiggleAmp") then
			gearMotors[child] = true
		end
	end)
end)

-- The frame loop: runs after the Animator, so these Transforms are what gets drawn. -------------------
RunService.Stepped:Connect(function()
	local now = os.clock()

	for character, track in pairs(active) do
		if not character.Parent then
			active[character] = nil
			continue
		end
		if track.FreezeUntil then
			if now < track.FreezeUntil then
				track.Start = now - track.FrozenT / track.Speed -- time does not advance while frozen
			else
				track.FreezeUntil = nil
			end
		end
		local t = (now - track.Start) * track.Speed
		local weight = math.clamp((now - track.Start) / track.FadeIn, 0, 1)
		if not track.Hold and not track.Data.Loop and t >= track.Data.Length and not track.StopAt then
			track.StopAt = now
		end
		if track.StopAt then
			local k = 1 - (now - track.StopAt) / track.FadeOut
			if k <= 0 then
				active[character] = nil
				continue
			end
			weight = math.min(weight, k)
		end
		local sampleTime = track.Data.Loop and t or math.min(t, track.Data.Length)
		local pose = sample(track.Data, sampleTime)
		for poseName, characterSpace in pairs(pose) do
			local motor = track.Joints[poseName]
			if motor and motor.Parent then
				local r = rotationOnly(motor.C0)
				local target = r:Inverse() * characterSpace * r
				motor.Transform = motor.Transform:Lerp(target, weight)
			end
		end
	end

	for motor in pairs(gearMotors) do
		if not motor.Parent then
			gearMotors[motor] = nil
			continue
		end
		local amp = motor:GetAttribute("WiggleAmp") or 0
		local speed = motor:GetAttribute("WiggleSpeed") or 2
		-- while the owner is mid-move (Busy), the kagune / wings thrash harder and faster
		local gearModel = motor.Parent and motor.Parent.Parent
		local owner = gearModel and gearModel.Parent
		if owner and owner:GetAttribute("Busy") then
			amp *= 2.4
			speed *= 1.8
		end
		local phase = motor:GetAttribute("WigglePhase") or 0
		local s = now * speed + phase
		motor.Transform = CFrame.Angles(math.sin(s) * amp, math.sin(s * 0.7 + 1.3) * amp * 0.6, math.sin(s * 0.5) * amp * 0.3)
	end
end)

return PosePlayer

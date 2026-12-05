--[[
	MoveVisuals   (ReplicatedStorage > AwakenedKit > MoveVisuals)   -- ModuleScript, used by the client

	What every player SEES for each move. The server fires  Play(effectName, casterCharacter, data)
	to all clients; this module plays the pose (PosePlayer), the layered VFX (VFX) and the screen
	effects (CameraFX) on the exact same timeline the server uses for damage (Config.Moves).

	Cinematics (awakenings, Calamity Execution, Crimson Eclipse) take over the camera only for the
	players involved (caster, and the victim for the ult 4s). Everyone else watches it happen in the world.
]]

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Kit = script.Parent
local Config = require(Kit:WaitForChild("Config"))
local PosePlayer = require(Kit:WaitForChild("PosePlayer"))
local CameraFX = require(Kit:WaitForChild("CameraFX"))
local VFX = require(Kit:WaitForChild("VFX"))

local C = Config.Colors
local UP = Vector3.yAxis
local player = Players.LocalPlayer
local rand = VFX.Rand

local MoveVisuals = {}
local H = {}

-- Helpers ---------------------------------------------------------------------------------------------
local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function ease(t: number, style: Enum.EasingStyle?, direction: Enum.EasingDirection?): number
	return TweenService:GetValue(math.clamp(t, 0, 1), style or Enum.EasingStyle.Sine, direction or Enum.EasingDirection.InOut)
end

local function rootOf(character: Instance?): BasePart?
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function partOf(character: Instance?, r6: string, r15: string): BasePart?
	if not character then
		return nil
	end
	return (character:FindFirstChild(r6) or character:FindFirstChild(r15)) :: BasePart?
end

local function handPosition(character: Instance?, right: boolean): Vector3?
	local arm = partOf(character, right and "Right Arm" or "Left Arm", right and "RightHand" or "LeftHand")
	if arm then
		return (arm.CFrame * CFrame.new(0, -arm.Size.Y / 2, 0)).Position
	end
	local root = rootOf(character)
	return root and root.Position
end

local function headPosition(character: Instance?): Vector3?
	local head = character and character:FindFirstChild("Head") :: BasePart?
	if head then
		return head.Position
	end
	local root = rootOf(character)
	return root and root.Position + UP * 1.5
end

local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	if f.Magnitude < 1e-3 then
		return Vector3.new(0, 0, -1)
	end
	return f.Unit
end

local function isMe(character: Instance?): boolean
	return character ~= nil and character == player.Character
end

local function at(t: number, fn: () -> ())
	task.delay(t, function()
		local ok, err = pcall(fn)
		if not ok then
			warn("[MoveVisuals] " .. tostring(err))
		end
	end)
end

local function sound(key: string, position: Vector3?)
	local info = Config.Sounds[key]
	if not info or not info.Id or info.Id == "" or not position then
		return
	end
	local holder = VFX.Part({ Transparency = 1, Size = Vector3.one * 0.2, CFrame = CFrame.new(position) })
	local s = Instance.new("Sound")
	s.SoundId = info.Id
	s.Volume = info.Volume or 0.8
	s.PlaybackSpeed = (info.Pitch or 1) * rand(0.95, 1.05) -- random pitch so rapid hits never sound robotic
	s.RollOffMinDistance = 10
	s.RollOffMaxDistance = 160
	s.Parent = holder
	s:Play()
	Debris:AddItem(holder, 5)
end

local function near(position: Vector3, range: number): boolean
	local root = rootOf(player.Character)
	return root ~= nil and (root.Position - position).Magnitude <= range
end

-- Cinematic camera --------------------------------------------------------------------------------------
local CINEMATIC = "AwakenedCinematic"

local function cinematic(duration: number, shot: (number) -> (CFrame?, number?))
	local camera = workspace.CurrentCamera
	pcall(function()
		RunService:UnbindFromRenderStep(CINEMATIC)
	end)
	local originalFov = 70
	local start = os.clock()
	camera.CameraType = Enum.CameraType.Scriptable
	RunService:BindToRenderStep(CINEMATIC, Enum.RenderPriority.Camera.Value + 1, function()
		local t = os.clock() - start
		if t >= duration then
			RunService:UnbindFromRenderStep(CINEMATIC)
			camera.CameraType = Enum.CameraType.Custom
			local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			if humanoid then
				camera.CameraSubject = humanoid
			end
			camera.FieldOfView = originalFov
			return
		end
		local ok, cf, fov = pcall(shot, t)
		if ok and cf then
			camera.CFrame = cf
			if fov then
				camera.FieldOfView = fov
			end
		end
	end)
end

-- Big impact package used by every heavy hit: crater + 3 neon rings + dome + sparks + shake.
local function heavyImpact(position: Vector3, color: Color3, radius: number, options: { [string]: any }?)
	options = options or {}
	VFX.Crater(position, radius, color, options.Smoke ~= false)
	VFX.Shockwave(position, color, radius * 3.6, 0.6)
	VFX.Flare(position, C.White, radius * 0.6, 0.2)
	VFX.GroundRing(position, C.White, 1.5, radius * 2.8, 0.5, 1.6, 0.6)
	VFX.GroundRing(position, color, 1, radius * 2.2, 0.7, 1.3, 0.45)
	VFX.GroundRing(position, options.Dark or C.KakujaDark, 1, radius * 1.5, 0.9, 1.8, 0.35)
	VFX.Sparks(position + UP, color, 45, 48, 0.9)
	sound("Boom", position)
	sound("Punch", position)
	if near(position, 70) then
		CameraFX.SpeedLines(0.35, C.White, 1)
		CameraFX.Bloom(1.4, 0.04, 0.5)
	end
	CameraFX.ShakeAt(position, options.Shake or 1.0, 90)
	CameraFX.PunchAt(position, options.Punch or -11, 60)
	if options.Flash then
		CameraFX.Flash(position)
	end
end

-- ========================================================================================================
-- EYE PATCH KANEKI · KAKUJA
-- ========================================================================================================

H.KakujaAwaken = function(caster: Model)
	local kit = Config.Characters.Kaneki
	local root = rootOf(caster)
	if not root then
		return
	end
	local base = root.CFrame
	PosePlayer.Play(caster, "KakujaAwaken")

	VFX.Gather(root.Position, 10, C.Kakuja, kit.AttachAt)
	VFX.GroundRing(root.Position, C.KakujaDark, 11, 3, kit.AttachAt, 0.7, 0.15)

	at(kit.CrackAt, function()
		local hand = handPosition(caster, true)
		if hand then
			VFX.Sparks(hand, C.Kakuja, 20, 14, 0.4)
			VFX.Flare(hand, C.White, 0.9, 0.15)
			sound("Crack", hand)
			CameraFX.ShakeAt(hand, 0.25, 40)
		end
		if isMe(caster) then
			CameraFX.Punch(-6)
		end
	end)

	at(kit.AttachAt, function()
		local p = root.Position
		VFX.Shockwave(p, C.Kakuja, 36, 0.75)
		VFX.Flare(p, C.White, 6, 0.25)
		VFX.GroundRing(p, C.White, 2, 26, 0.6, 1.4, 0.5)
		VFX.GroundRing(p, C.Kakuja, 1, 20, 0.8, 1.2, 0.4)
		VFX.GroundRing(p, C.KakujaDark, 1, 14, 1.0, 1.6, 0.3)
		VFX.Crater(p, 7, C.Kakuja)
		VFX.Sparks(p, C.Kakuja, 45, 40, 0.8)
		VFX.ShardBurst(p + UP, C.Kakuja, 18, 16, 1.6)
		for i = 1, 6 do
			local angle = (i / 6) * math.pi * 2
			local target = p + Vector3.new(math.cos(angle) * 10, 5 + (i % 2) * 3, math.sin(angle) * 10)
			VFX.Tendril(function()
				local r = rootOf(caster)
				return r and (r.CFrame * CFrame.new(0, 0.3, 0.8)).Position
			end, function()
				return target
			end, { Duration = 0.75, Grow = 0.12, Retract = 0.3, Width = 0.9, Arc = 4 })
		end
		sound("Boom", p)
		sound("Shatter", p)
		VFX.Highlight(caster, C.Kakuja, 1.4)
		if near(p, 70) then
			CameraFX.Bloom(1.8, 0.05, 1.0)
			CameraFX.SpeedLines(0.5, C.Kakuja, 1.2)
		end
		CameraFX.ShakeAt(p, 0.85, 80)
		if near(p, 60) then
			CameraFX.Tint(C.Kakuja, 0.35, 0.05, 0.3, 0.6)
		end
	end)

	if isMe(caster) then
		local look, right = base.LookVector, base.RightVector
		local crack, attach, total = kit.CrackAt, kit.AttachAt, kit.CutsceneTime
		cinematic(total, function(t)
			local head = headPosition(caster) or base.Position + UP * 1.5
			local angle, dist, height, fov
			if t < crack then -- swing round from behind and zoom onto the face
				local u = ease(t / crack)
				angle, dist, height, fov = lerp(math.pi * 0.9, 0.35, u), lerp(12, 3.2, u), lerp(3, 0.15, u), lerp(70, 36, u)
			elseif t < attach then -- hold on the face through the finger crack
				local u = (t - crack) / (attach - crack)
				angle, dist, height, fov = 0.35 - 0.08 * u, lerp(3.2, 2.6, u), 0.15, lerp(36, 30, u)
			else -- snap zoom-out as the kagune bursts out, then a slow orbit
				local e = ease((t - attach) / 0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
				local u2 = math.clamp((t - attach - 0.4) / (total - attach - 0.4), 0, 1)
				angle, dist, height, fov = 0.27 + 0.7 * u2, lerp(2.6, 14, e), lerp(0.15, 3.4, e), lerp(30, 80, e) - 8 * u2
			end
			local position = head + (look * math.cos(angle) + right * math.sin(angle)) * dist + UP * height
			return CFrame.lookAt(position, head), fov
		end)
	end
end

H.Rampage = function(caster: Model, data)
	local cfg = Config.Moves.Rampage
	local root = rootOf(caster)
	if not root or not data.center then
		return
	end
	local center: Vector3 = data.center
	local slamAt = cfg.Windup + cfg.PullTime
	local moveStart = os.clock()
	PosePlayer.Play(caster, "Rampage")
	at(cfg.Windup, function()
		VFX.LimbTrail(caster, C.Kakuja, slamAt - cfg.Windup + 0.25)
	end)
	at(slamAt, function()
		PosePlayer.HitStop({ caster }, 0.08)
	end)

	VFX.Gather(root.Position, 6, C.Kakuja, cfg.Windup)
	VFX.GroundRing(center, C.Kakuja, cfg.SlamRadius, cfg.SlamRadius * 0.96, slamAt, 0.35, 0.1) -- warning circle

	-- 8 tendrils burst out of the ground around Kaneki, arch overhead, pull back (anticipation), then SNAP down.
	at(0.18, function()
		local p = root.Position
		for i = 1, 8 do
			local angle = (i / 8) * math.pi * 2
			local groundPoint = VFX.Ground(p + Vector3.new(math.cos(angle) * 4, 0, math.sin(angle) * 4))
			local high = p + Vector3.new(math.cos(angle) * 6, 12 + (i % 3) * 2, math.sin(angle) * 6)
			local reach = 3 + (i % 4) * 2.4
			local impact = VFX.Ground(center + Vector3.new(math.cos(angle) * reach, 0, math.sin(angle) * reach))
			VFX.Sparks(groundPoint, C.Kakuja, 8, 12)
			VFX.Debris(groundPoint, 3, C.Rock, 14)
			VFX.Tendril(function()
				return groundPoint
			end, function()
				local t = os.clock() - moveStart
				if t < slamAt - 0.3 then
					return high
				elseif t < slamAt - 0.05 then
					local u = (t - (slamAt - 0.3)) / 0.25
					return high + UP * 5 * ease(u, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
				end
				local u = math.clamp((t - (slamAt - 0.05)) / 0.05, 0, 1)
				return (high + UP * 5):Lerp(impact, u)
			end, { Duration = slamAt - 0.18 + 0.6, Grow = 0.22, Retract = 0.3, Width = 1.15, Arc = 5, Wobble = 1.2 })
		end
		sound("Slash", p)
	end)

	-- the pull: the ground rings rush inward
	at(cfg.Windup, function()
		VFX.GroundRing(center, C.KakujaDark, cfg.PullRadius, 4, cfg.PullTime, 1.0, 0.2)
		VFX.GroundRing(center, C.Kakuja, cfg.PullRadius * 0.8, 3, cfg.PullTime, 0.5, 0.2)
		sound("Whoosh", center)
	end)

	at(slamAt, function()
		heavyImpact(center, C.Kakuja, 9, { Flash = true }) -- heavy slam: B/W flash
		VFX.Shockwave(center, C.Kakuja, cfg.SlamRadius * 2.2, 0.6)
	end)
end

H.KakujaBlitz = function(caster: Model, data)
	local cfg = Config.Moves.KakujaBlitz
	local root = rootOf(caster)
	if not root then
		return
	end
	local target: Model? = data.target
	local start = root.Position
	PosePlayer.Play(caster, "KakujaBlitz")
	VFX.LimbTrail(caster, C.Kakuja, cfg.LaunchAt + 0.2)
	VFX.Gather(root.Position, 5, C.Kakuja, cfg.Windup)
	VFX.Sparks(root.Position, C.Kakuja, 10, 6, 0.4)

	at(cfg.Windup, function()
		VFX.Afterimage(caster, C.Kakuja, 0.45) -- red ghost left where Kaneki stood
		local tr = rootOf(target)
		if not tr then
			return
		end
		local behind = (tr.CFrame * CFrame.new(0, 0, 3.2)).Position
		local length = (behind - start).Magnitude
		if length > 0.5 then
			for _, offset in ipairs({ -1.0, 0, 1.0 }) do
				local side = flat(behind - start):Cross(UP) * offset
				local a, b = start + side + UP * offset * 0.4, behind + side + UP * offset * 0.4
				local streak = VFX.Part({ Color = offset == 0 and C.White or C.Kakuja, Size = Vector3.new(0.35, 0.35, length), CFrame = CFrame.lookAt((a + b) / 2, b) })
				VFX.Tween(streak, 0.3, { Transparency = 1, Size = Vector3.new(0.05, 0.05, length) })
				Debris:AddItem(streak, 0.35)
			end
		end
		VFX.Flare(behind, C.Kakuja, 3, 0.2)
		sound("Whoosh", start)
		CameraFX.ShakeAt(behind, 0.25, 50)
		if isMe(caster) then
			CameraFX.Punch(8)
			CameraFX.SpeedLines(0.3, C.Kakuja, 0.8)
		end
	end)

	for i = 1, cfg.Slashes do
		at(cfg.FirstSlash + (i - 1) * cfg.SlashGap, function()
			local tr = rootOf(target)
			local cr = rootOf(caster)
			if not tr or not cr then
				return
			end
			local p = tr.Position
			local facing = flat(p - cr.Position)
			local roll = ({ 35, -35, 90 })[i] or 0
			VFX.SlashArc(CFrame.lookAt(p, p + facing) * CFrame.Angles(0, 0, math.rad(roll)), 3.4, C.Kakuja, 150, 0.28, 0.75)
			VFX.Tendril(function()
				local r = rootOf(caster)
				return r and (r.CFrame * CFrame.new(i % 2 == 0 and -1.2 or 1.2, 1.2, 0.8)).Position
			end, function()
				local r = rootOf(target)
				return r and r.Position + UP * 0.5
			end, { Duration = 0.22, Grow = 0.06, Retract = 0.1, Width = 0.6, Arc = 2 })
			VFX.Sparks(p, C.Kakuja, 14, 22, 0.5)
			sound("Slash", p)
			CameraFX.ShakeAt(p, 0.18, 40)
		end)
	end

	at(cfg.LaunchAt, function()
		local tr = rootOf(target)
		local cr = rootOf(caster)
		if not tr or not cr then
			return
		end
		local p = tr.Position
		VFX.SlashArc(CFrame.lookAt(p, p + flat(p - cr.Position)), 4.2, C.Kakuja, 170, 0.35, 1.0)
		local ground = VFX.Ground(p)
		VFX.Tendril(function()
			return ground
		end, function()
			local r = rootOf(target)
			return r and r.Position + UP * 2
		end, { Duration = 0.4, Grow = 0.06, Retract = 0.2, Width = 1.0, Arc = 1 })
		VFX.GroundRing(p, C.Kakuja, 1, 9, 0.45, 1.0, 0.3)
		VFX.Flare(p, C.White, 2.5, 0.15)
		VFX.Sparks(p, C.Kakuja, 30, 30, 0.7)
		sound("Punch", p)
		CameraFX.ShakeAt(p, 0.5, 60)
		CameraFX.PunchAt(p, -6, 50)
	end)
end

H.BloodRoar = function(caster: Model)
	local cfg = Config.Moves.BloodRoar
	local root = rootOf(caster)
	if not root then
		return
	end
	PosePlayer.Play(caster, "BloodRoar")
	VFX.Gather(root.Position + UP * 1.5, 10, C.Kakuja, cfg.Windup)

	at(cfg.Windup, function()
		local p = root.Position
		local look = root.CFrame.LookVector
		VFX.Shockwave(p, C.Kakuja, cfg.Radius * 2, 0.7)
		VFX.Flare(p + UP * 1.5, C.White, 4, 0.2)
		for k = 0, 2 do
			at(k * 0.12, function()
				VFX.GroundRing(p, k == 0 and C.White or C.Kakuja, 2, cfg.Radius * (1.1 - k * 0.15), 0.7, 1.4 - k * 0.3, 0.45)
			end)
		end
		local head = headPosition(caster) or p
		for k = 0, 4 do
			at(k * 0.08, function()
				VFX.FacingRing(head + look * (2 + k * 2.5), look, C.Kakuja, 1, 4 + k * 1.6, 0.35, 0.4)
			end)
		end
		VFX.Smoke(VFX.Ground(p), cfg.Radius * 0.55, 30)
		VFX.Sparks(p + UP, C.Kakuja, 30, 40, 0.7)
		sound("Boom", p)
		CameraFX.ShakeAt(p, 0.75, 70)
		CameraFX.PunchAt(p, -8, 60)
		if near(p, 45) then
			CameraFX.Tint(C.Kakuja, 0.5, 0.05, 0.3, 0.7)
		end
	end)
end

H.Heal = function(caster: Model)
	local root = rootOf(caster)
	if not root then
		return
	end
	VFX.Gather(root.Position, 4, C.Heal, 0.6)
	VFX.Sparks(root.Position + UP * 2, C.Heal, 26, 6, 0.45)
	VFX.GroundRing(root.Position, C.Heal, 1, 5, 0.6, 0.5, 0.2)
end

H.CalamityGrab = function(caster: Model)
	local root = rootOf(caster)
	if not root then
		return
	end
	PosePlayer.Play(caster, "CalamityGrab", { Hold = true })
	VFX.LimbTrail(caster, C.Kakuja, 0.5)
	at(0.16, function()
		local p = root.Position + root.CFrame.LookVector * 2.5
		VFX.SlashArc(CFrame.lookAt(p, p + root.CFrame.LookVector) * CFrame.Angles(0, 0, math.rad(90)), 2.6, C.Kakuja, 120, 0.25, 0.6)
		sound("Whoosh", p)
	end)
end

H.CalamityMiss = function(caster: Model)
	PosePlayer.Stop(caster, 0.25)
end

H.CalamityExecution = function(caster: Model, data)
	local cfg = Config.Moves.CalamityExecution
	local victim: Model? = data.victim
	local base: CFrame? = data.base
	if not victim or not base then
		return
	end
	PosePlayer.Play(caster, "CalamityBarrage")
	PosePlayer.Play(victim, "CalamityVictim")

	-- the barrage: kagune stabs from Kaneki's back into the victim in rhythm
	for i = 0, cfg.Stabs - 1 do
		at(cfg.StabStart + i * cfg.StabGap, function()
			local side = i % 2 == 0 and 1 or -1
			local aim = Vector3.new(rand(-0.8, 0.8), rand(-0.6, 1.0), 0)
			local function from()
				local r = rootOf(caster)
				return r and (r.CFrame * CFrame.new(side * (1 + (i % 3) * 0.6), 1.5 + (i % 2), 1.2)).Position
			end
			local function to()
				local r = rootOf(victim)
				return r and (r.CFrame * CFrame.new(aim)).Position
			end
			VFX.Tendril(from, to, { Duration = 0.2, Grow = 0.05, Retract = 0.09, Width = 0.75, Arc = 3 + (i % 3), Wobble = 0.5 })
			at(0.05, function()
				local p = to()
				if p then
					VFX.Sparks(p, C.Kakuja, 10, 18, 0.5)
					VFX.Flare(p, C.White, 1.2, 0.1)
					sound("Slash", p)
					if isMe(caster) or isMe(victim) then
						CameraFX.Shake(0.12)
					end
				end
			end)
		end)
	end

	at(cfg.RiseStart, function()
		local cr = rootOf(caster)
		if cr then
			VFX.Gather(cr.Position + base.LookVector * 1.6, 8, C.Kakuja, cfg.DropStart - cfg.RiseStart)
		end
	end)

	at(cfg.DropStart, function()
		PosePlayer.Play(caster, "CalamitySlam")
	end)

	at(cfg.SlamAt, function()
		PosePlayer.HitStop({ caster }, 0.1)
		PosePlayer.Stop(victim, 0.3)
		heavyImpact(base.Position + base.LookVector * 1.6, C.Kakuja, 10, { Flash = true, Shake = 1.0, Punch = -13 }) -- final hit: B/W flash
	end)

	if isMe(caster) or isMe(victim) then
		local look, right = base.LookVector, base.RightVector
		local groundMid = base.Position + look * 1.65
		cinematic(cfg.Duration + 0.3, function(t)
			local cr, vr = rootOf(caster), rootOf(victim)
			local mid = (cr and vr) and (cr.Position + vr.Position) / 2 or groundMid
			if t < cfg.LiftEnd then -- low and close on the grab
				local u = ease(t / cfg.LiftEnd)
				local position = mid + right * lerp(7, -6, u) + UP * lerp(1.0, 2.4, u) + look * lerp(2, 4, u)
				return CFrame.lookAt(position, mid), lerp(48, 44, u)
			elseif t < cfg.RiseStart then -- orbit during the barrage
				local u = ease((t - cfg.LiftEnd) / (cfg.RiseStart - cfg.LiftEnd))
				local a = lerp(math.rad(30), math.rad(200), u)
				local r = lerp(12, 9, u)
				local position = mid + (right * math.cos(a) + look * math.sin(a)) * r + UP * lerp(2.5, 4, u)
				return CFrame.lookAt(position, mid), lerp(52, 44, u)
			elseif t < cfg.DropStart then -- low angle looking up as both rise
				local u = ease((t - cfg.RiseStart) / (cfg.DropStart - cfg.RiseStart))
				local position = groundMid - right * 12 - look * 8 + UP * 2
				return CFrame.lookAt(position, mid), lerp(50, 64, u)
			end
			local u = ease((t - cfg.DropStart) / (cfg.Duration + 0.3 - cfg.DropStart))
			local position = groundMid + right * 10 + look * 8 + UP * 1.6 -- ground-level wide on the slam
			return CFrame.lookAt(position, groundMid + UP * lerp(3, 1, u)), lerp(52, 46, u)
		end)
	end
end

-- ========================================================================================================
-- BLACK RABBIT · YUKOKU
-- ========================================================================================================

H.YukokuAwaken = function(caster: Model)
	local kit = Config.Characters.BlackRabbit
	local root = rootOf(caster)
	if not root then
		return
	end
	local base = root.CFrame
	PosePlayer.Play(caster, "YukokuAwaken")
	VFX.Gather(root.Position + UP, 9, C.Yukoku, kit.AttachAt)
	VFX.GroundRing(root.Position, C.YukokuHot, 10, 3, kit.AttachAt, 0.6, 0.15)

	at(kit.AttachAt, function()
		local p = root.Position
		VFX.Shockwave(p, C.Yukoku, 34, 0.7)
		VFX.Flare(p, C.White, 6, 0.25)
		VFX.GroundRing(p, C.White, 2, 24, 0.6, 1.4, 0.5)
		VFX.GroundRing(p, C.Yukoku, 1, 19, 0.8, 1.2, 0.4)
		VFX.GroundRing(p, C.YukokuHot, 1, 13, 1.0, 1.5, 0.3)
		VFX.Crater(p, 5, C.YukokuHot)
		VFX.ShardBurst(p + UP * 1.5, C.Yukoku, 40, 22, 2.2) -- feathers fly out
		VFX.Sparks(p + UP, C.YukokuHot, 40, 36, 0.8)
		local torso = partOf(caster, "Torso", "UpperTorso")
		if torso then
			VFX.Embers(torso, C.YukokuHot, 2.5, 60)
		end
		sound("Boom", p)
		sound("Shatter", p)
		VFX.Highlight(caster, C.Yukoku, 1.4)
		if near(p, 70) then
			CameraFX.Bloom(1.8, 0.05, 1.0)
			CameraFX.SpeedLines(0.5, C.Yukoku, 1.2)
		end
		CameraFX.ShakeAt(p, 0.8, 80)
		if near(p, 60) then
			CameraFX.Tint(C.Yukoku, 0.3, 0.05, 0.3, 0.6)
		end
	end)

	if isMe(caster) then
		local look, right = base.LookVector, base.RightVector
		local attach, total = kit.AttachAt, kit.CutsceneTime
		cinematic(total, function(t)
			local p = base.Position
			if t < attach then -- start low at the feet and pan up the body
				local u = ease(t / attach)
				local position = p + look * lerp(6, 10, u) + UP * lerp(-2.3, 1.2, u) + right * lerp(1.5, 0, u)
				return CFrame.lookAt(position, p + UP * lerp(-2.4, 3.2, u)), lerp(62, 52, u)
			end
			local e = ease((t - attach) / 0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
			local u2 = math.clamp((t - attach - 0.45) / (total - attach - 0.45), 0, 1)
			local a = lerp(0, -0.9, u2)
			local position = p + (look * math.cos(a) + right * math.sin(a)) * lerp(10, 17, e) + UP * lerp(1.2, 4.5, e)
			return CFrame.lookAt(position, p + UP * 3), lerp(52, 82, e) - 8 * u2
		end)
	end
end

H.MeteorCrystalRain = function(caster: Model, data)
	local cfg = Config.Moves.MeteorCrystalRain
	local root = rootOf(caster)
	if not root or not data.center or not data.shards then
		return
	end
	PosePlayer.Play(caster, "MeteorLeap", { Hold = true })
	at(cfg.RiseTime, function()
		PosePlayer.Play(caster, "MeteorCast", { Hold = true })
	end)
	at(cfg.RiseTime + cfg.RainTime + cfg.FallTime, function()
		PosePlayer.Stop(caster, 0.3)
	end)

	local p0 = root.Position
	VFX.GroundRing(p0, C.Yukoku, 1, 10, 0.4, 1.0, 0.3)
	VFX.Shockwave(p0, C.YukokuHot, 9, 0.35)
	VFX.Smoke(VFX.Ground(p0), 4, 10)
	sound("Whoosh", p0)
	if isMe(caster) then
		CameraFX.Zoom(10, 0.25, cfg.RainTime, 0.5)
	end

	local area = VFX.Ground(data.center)
	VFX.Ring(CFrame.new(area + UP * 0.12), C.YukokuHot, cfg.Radius, cfg.Radius, cfg.RiseTime + cfg.RainTime + cfg.FallTime, 0.5, 0.1)

	for index, shard in ipairs(data.shards) do
		at(shard.t, function()
			local target: Vector3 = shard.pos
			local from = target + Vector3.new(rand(-6, 6), 40, rand(-6, 6))
			local direction = (target - from).Unit
			local crystal = VFX.Part({ Color = C.Yukoku, Size = Vector3.new(0.9, 0.9, 3.8), CFrame = CFrame.lookAt(from, from + direction) })
			local glass = VFX.Part({ Material = Enum.Material.Glass, Color = C.White, Transparency = 0.45, Size = Vector3.new(1.3, 1.3, 4.4), CFrame = crystal.CFrame })
			local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
			a0.Position, a1.Position = Vector3.new(0.4, 0, 1.6), Vector3.new(-0.4, 0, 1.6)
			a0.Parent, a1.Parent = crystal, crystal
			local trail = Instance.new("Trail")
			trail.Attachment0, trail.Attachment1 = a0, a1
			trail.Color = ColorSequence.new(C.Yukoku, C.YukokuHot)
			trail.LightEmission = 1
			trail.Lifetime = 0.25
			trail.Transparency = NumberSequence.new(0.1, 1)
			trail.Parent = crystal
			VFX.Animate(cfg.FallTime, function(a)
				local position = from:Lerp(target, a * a)
				local cf = CFrame.lookAt(position, position + direction)
				crystal.CFrame = cf
				glass.CFrame = cf
				if a >= 1 then
					crystal:Destroy()
					glass:Destroy()
					VFX.Crater(target, 2.6, C.YukokuHot, index % 3 == 0)
					VFX.GroundRing(target, C.Yukoku, 0.5, 7, 0.4, 0.9, 0.3)
					VFX.Flare(target, C.YukokuHot, 3, 0.2)
					VFX.ShardBurst(target + UP * 0.5, C.Yukoku, 8, 10, 1.2)
					sound("Shatter", target)
					CameraFX.ShakeAt(target, 0.22, 50)
				end
			end)
		end)
	end
end

H.BlazingWingDash = function(caster: Model)
	local cfg = Config.Moves.BlazingWingDash
	local root = rootOf(caster)
	if not root then
		return
	end
	PosePlayer.Play(caster, "WingDash")
	VFX.Gather(root.Position, 5, C.YukokuHot, cfg.Windup)

	at(cfg.Windup, function()
		local p = root.Position
		local look = root.CFrame.LookVector
		VFX.FacingRing(p, look, C.Yukoku, 1, 6, 0.3, 0.6)
		VFX.Shockwave(p, C.YukokuHot, 10, 0.3)
		sound("Whoosh", p)
		VFX.LimbTrail(caster, C.YukokuHot, cfg.Time + 0.1, true)
		if isMe(caster) then
			CameraFX.Zoom(14, 0.08, cfg.Time, 0.35) -- zoom out while dashing
			CameraFX.Shake(0.2)
			CameraFX.SpeedLines(cfg.Time + 0.15, C.Yukoku, 1.2)
		end
		local last = p
		local started = os.clock()
		local lastGhost = 0
		local connection
		connection = RunService.Heartbeat:Connect(function()
			local r = rootOf(caster)
			local t = os.clock() - started
			if not r or t > cfg.Time + 0.05 then
				connection:Disconnect()
				if r then -- brake: dust + a ring
					VFX.Smoke(VFX.Ground(r.Position), 3, 8)
					VFX.GroundRing(r.Position, C.YukokuHot, 1, 6, 0.35, 0.8, 0.2)
				end
				return
			end
			local current = r.Position
			local segment = Vector3.new(current.X - last.X, 0, current.Z - last.Z)
			if segment.Magnitude > 2.2 then
				VFX.FlameStrip((last + current) / 2, segment, segment.Magnitude + 0.4, cfg.TrailWidth, cfg.TrailLife)
				last = current
			end
			if t - lastGhost > 0.06 then
				lastGhost = t
				VFX.Afterimage(caster, C.YukokuHot, 0.3, 0.45)
			end
		end)
	end)
end

H.NovaBurst = function(caster: Model)
	local cfg = Config.Moves.NovaBurst
	local root = rootOf(caster)
	if not root then
		return
	end
	PosePlayer.Play(caster, "NovaBurst")
	VFX.Gather(root.Position, 9, C.Yukoku, cfg.Windup)
	VFX.Highlight(caster, C.Yukoku, cfg.Windup + 0.3)
	local orb = VFX.Part({ Shape = Enum.PartType.Ball, Color = C.Yukoku, Size = Vector3.one * 0.4, CFrame = root.CFrame })
	VFX.Animate(cfg.Windup, function(a)
		local r = rootOf(caster)
		if r then
			orb.CFrame = r.CFrame * CFrame.new(0, 0.2, -0.9)
		end
		orb.Size = Vector3.one * (0.4 + 2.6 * a * a)
		if a >= 1 then
			orb:Destroy()
		end
	end)

	at(cfg.Windup, function()
		local p = root.Position
		VFX.Shockwave(p, C.Yukoku, cfg.Radius * 2.2, 0.55)
		heavyImpact(p, C.Yukoku, 7, { Dark = C.Crimson, Shake = 0.85, Punch = -10 })
		for i = 1, 22 do
			local direction = Vector3.new(rand(-1, 1), rand(-0.1, 1), rand(-1, 1))
			VFX.Spike(p + UP, direction, rand(6, 11), i % 2 == 0 and C.Yukoku or C.White, 0.9)
		end
		VFX.ShardBurst(p + UP, C.Yukoku, 24, 26, 1.6)
		sound("Shatter", p)
	end)
end

H.EclipseDash = function(caster: Model, data)
	local cfg = Config.Moves.CrimsonEclipse
	local root = rootOf(caster)
	if not root then
		return
	end
	PosePlayer.Play(caster, "EclipseDash")
	VFX.LimbTrail(caster, C.Yukoku, 0.5, true)
	if isMe(caster) then
		at(0.14, function()
			CameraFX.SpeedLines(0.4, C.Yukoku, 1)
		end)
	end
	local start = root.Position
	at(0.14, function()
		local tr = rootOf(data.target)
		local look = root.CFrame.LookVector
		local finish = tr and tr.Position + flat(tr.Position - start) * 6 or start + look * 20
		local length = (finish - start).Magnitude
		if length > 0.5 then
			local streak = VFX.Part({ Color = C.Yukoku, Size = Vector3.new(0.5, 0.5, length), CFrame = CFrame.lookAt((start + finish) / 2, finish) })
			VFX.Tween(streak, cfg.DashTime + 0.2, { Transparency = 1, Size = Vector3.new(0.05, 0.05, length) })
			Debris:AddItem(streak, cfg.DashTime + 0.25)
		end
		VFX.Afterimage(caster, C.Yukoku, 0.4)
		sound("Whoosh", start)
	end)
	at(cfg.DashTime, function()
		local tr = rootOf(data.target)
		if tr then
			VFX.SlashArc(CFrame.lookAt(tr.Position, tr.Position + root.CFrame.LookVector) * CFrame.Angles(0, 0, math.rad(20)), 3.8, C.Crimson, 160, 0.3, 0.8)
			VFX.Sparks(tr.Position, C.Yukoku, 20, 24, 0.6)
			sound("Slash", tr.Position)
			CameraFX.ShakeAt(tr.Position, 0.3, 50)
		end
	end)
end

H.CrimsonEclipse = function(caster: Model, data)
	local cfg = Config.Moves.CrimsonEclipse
	local victim: Model? = data.victim
	local cr, vr = rootOf(caster), rootOf(victim)
	if not cr or not vr then
		return
	end
	PosePlayer.Play(victim, "EclipseVictim", { Speed = 0.5 }) -- slow motion
	local d0 = flat(vr.Position - cr.Position)
	local mid0 = (cr.Position + vr.Position) / 2

	-- the eclipse in the sky: black sun with a blazing rim, facing the fight
	local sky = mid0 + d0 * 70 + UP * 40
	local rim = VFX.Part({ Shape = Enum.PartType.Cylinder, Color = C.Yukoku, Transparency = 1, Size = Vector3.new(0.5, 34, 34), CFrame = CFrame.lookAt(sky + d0 * 1.5, mid0) * CFrame.Angles(0, math.pi / 2, 0) })
	local sun = VFX.Part({ Shape = Enum.PartType.Ball, Material = Enum.Material.SmoothPlastic, Color = Color3.new(0, 0, 0), Transparency = 1, Size = Vector3.one * 28, CFrame = CFrame.new(sky) })
	VFX.Tween(rim, 1.0, { Transparency = 0.1 })
	VFX.Tween(sun, 1.0, { Transparency = 0 })
	at(cfg.Duration - 0.6, function()
		VFX.Tween(rim, 0.6, { Transparency = 1 })
		VFX.Tween(sun, 0.6, { Transparency = 1 })
		Debris:AddItem(rim, 0.7)
		Debris:AddItem(sun, 0.7)
	end)
	if near(mid0, 140) then
		CameraFX.Tint(C.Crimson, 0.45, 0.6, cfg.Duration - 1.2, 0.6, 0.22)
	end

	-- charge: golden orb grows in Kaneki-style aim pose, particles and rings collapse into the hand
	at(cfg.ChargeAt, function()
		PosePlayer.Play(caster, "EclipseCharge", { Hold = true })
		local orb = VFX.Part({ Shape = Enum.PartType.Ball, Color = C.Yukoku, Size = Vector3.one * 0.3, CFrame = cr.CFrame })
		local shell = VFX.Part({ Shape = Enum.PartType.Ball, Material = Enum.Material.ForceField, Color = C.Crimson, Size = Vector3.one * 0.5, CFrame = cr.CFrame })
		local chargeTime = cfg.BeamAt - cfg.ChargeAt
		VFX.Animate(chargeTime, function(a)
			local hand = handPosition(caster, true)
			if hand then
				orb.CFrame = CFrame.new(hand)
				shell.CFrame = CFrame.new(hand)
			end
			orb.Size = Vector3.one * (0.3 + 2.2 * a)
			shell.Size = Vector3.one * (0.5 + 3.6 * a)
			if a >= 1 then
				orb:Destroy()
				shell:Destroy()
			end
		end)
		local hand = handPosition(caster, true) or cr.Position
		VFX.Gather(hand, 7, C.Yukoku, chargeTime)
		for k = 0, 5 do
			at(k * chargeTime / 6, function()
				local h = handPosition(caster, true)
				if h then
					VFX.FacingRing(h, d0, C.Yukoku, 5, 0.6, 0.3, 0.3)
				end
			end)
		end
	end)

	-- the point-blank Yukoku beam
	at(cfg.BeamAt, function()
		PosePlayer.Play(caster, "EclipseFire", { Hold = true })
		local beamTime = cfg.BeamEnd - cfg.BeamAt
		VFX.Beam(function()
			return handPosition(caster, true)
		end, function()
			local h, v = handPosition(caster, true), rootOf(victim)
			return (h and v) and (v.Position - h) or d0
		end, {
			Duration = beamTime + 0.35,
			Length = 70,
			Width = 3.2,
			WidthAt = function(t)
				return t >= beamTime and 2.8 or 1
			end,
		})
		VFX.FlameStrip(VFX.Ground(mid0 + d0 * 12), d0, 30, 3, 3)
		sound("Beam", cr.Position)
		local ticks = math.floor(beamTime / cfg.BeamTick)
		for k = 1, ticks do
			at(k * cfg.BeamTick, function()
				local v = rootOf(victim)
				if v then
					VFX.Sparks(v.Position, C.Yukoku, 8, 20, 0.5)
				end
				if isMe(caster) or isMe(victim) then
					CameraFX.Shake(0.1)
				end
			end)
		end
	end)

	-- final hit: the beam swells, explosion, black-and-white flash
	at(cfg.BeamEnd, function()
		local v = rootOf(victim)
		local p = v and v.Position or mid0
		PosePlayer.HitStop({ caster }, 0.1)
		PosePlayer.Stop(victim, 0.2)
		VFX.Shockwave(p, C.Yukoku, 32, 0.6)
		heavyImpact(p, C.Yukoku, 8, { Flash = true, Dark = C.Crimson, Shake = 1.0, Punch = -12 })
		VFX.ShardBurst(p, C.Yukoku, 26, 28, 1.8)
	end)

	if isMe(caster) or isMe(victim) then
		cinematic(cfg.Duration, function(t)
			local a1, b1 = rootOf(caster), rootOf(victim)
			local mid = (a1 and b1) and (a1.Position + b1.Position) / 2 or mid0
			local side = d0:Cross(UP)
			if t < cfg.BeamEnd then -- slow-motion orbit round both frozen players
				local u = ease(t / 4.6)
				local a = lerp(math.rad(15), math.rad(305), u)
				local r = lerp(11.5, 8.5, t / cfg.Duration)
				local position = mid + (side * math.sin(a) - d0 * math.cos(a)) * r + UP * lerp(2, 5.2, u)
				return CFrame.lookAt(position, mid + UP * 0.5), lerp(52, 44, t / cfg.Duration)
			end
			local u = ease((t - cfg.BeamEnd) / (cfg.Duration - cfg.BeamEnd))
			local target = b1 and b1.Position or mid
			local position = mid + side * 16 + UP * 4 - d0 * 2
			return CFrame.lookAt(position, target), lerp(60, 55, u)
		end)
	end
end

-- ========================================================================================================
-- SHARED
-- ========================================================================================================

H.Hit = function(victim: Model, data)
	local root = rootOf(victim)
	if not root then
		return
	end
	local heavy = data.heavy == true
	local color = data.blocked and C.Guard or (data.color or C.White)
	VFX.Sparks(root.Position, color, heavy and 26 or 12, heavy and 30 or 18, heavy and 0.8 or 0.5)
	VFX.Flare(root.Position, color, heavy and 2.5 or 1.2, 0.12)
	if heavy then
		local camera = workspace.CurrentCamera
		VFX.FacingRing(root.Position, camera and (camera.CFrame.Position - root.Position) or UP, color, 0.5, 4, 0.25, 0.5)
	end
	if not data.blocked and not victim:GetAttribute("Busy") and not victim:GetAttribute("Grabbed") and not victim:GetAttribute("Frozen") then
		PosePlayer.Play(victim, "HitReact")
	end
	if heavy then
		PosePlayer.HitStop({ victim, data.attacker }, 0.07) -- impact freeze on both bodies
		VFX.Highlight(victim, color, 0.25)
	end
	sound("Punch", root.Position)
	if isMe(victim) then
		CameraFX.Shake(heavy and 0.45 or 0.2)
	elseif data.attacker ~= nil and data.attacker == player.Character then
		CameraFX.Shake(heavy and 0.3 or 0.12)
	end
end

H.GuardBreak = function(victim: Model)
	local root = rootOf(victim)
	if not root then
		return
	end
	VFX.ShardBurst(root.Position + UP, C.Guard, 16, 14, 1.2)
	VFX.Highlight(victim, C.Guard, 0.5)
	VFX.Flare(root.Position, C.Guard, 3, 0.2)
	VFX.GroundRing(root.Position, C.Guard, 1, 7, 0.4, 0.8, 0.3)
	sound("Shatter", root.Position)
	CameraFX.ShakeAt(root.Position, 0.35, 40)
end

H.AwakenEnd = function(caster: Model, data)
	local root = rootOf(caster)
	if not root then
		return
	end
	local color = data.color or C.White
	VFX.Smoke(root.Position, 3, 12)
	VFX.Sparks(root.Position + UP, color, 20, 12, 0.5)
end

H.DummyPunch = function(dummy: Model)
	local root = rootOf(dummy)
	if not root then
		return
	end
	PosePlayer.Play(dummy, "DummyPunch")
	VFX.LimbTrail(dummy, C.White, 0.4)
	at(0.2, function()
		local p = root.Position + root.CFrame.LookVector * 2.5
		VFX.SlashArc(CFrame.lookAt(p, p + root.CFrame.LookVector), 1.6, C.White, 90, 0.18, 0.35)
		sound("Whoosh", p)
	end)
end

H.DummySlam = function(dummy: Model, data)
	PosePlayer.Play(dummy, "DummySlam")
	at(0.55, function()
		local root = rootOf(dummy)
		local p = data.center or (root and root.Position)
		if p then
			heavyImpact(p, Color3.fromRGB(255, 200, 120), 3.5, { Flash = true, Shake = 0.6, Punch = -6, Dark = C.Rock }) -- heavy slam: B/W flash
		end
	end)
end

-- ========================================================================================================

function MoveVisuals.Run(name: string, caster: Model?, data: any)
	local handler = H[name]
	if not handler or not caster then
		return
	end
	local ok, err = pcall(handler, caster, data or {})
	if not ok then
		warn(("[MoveVisuals] %s: %s"):format(name, tostring(err)))
	end
end

return MoveVisuals

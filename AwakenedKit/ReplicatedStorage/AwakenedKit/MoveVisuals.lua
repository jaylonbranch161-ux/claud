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
	VFX.Sparks(position + UP, color, 30, 48, 0.9)
	VFX.Streaks(position + UP, color, 36, 70) -- long sparks: power
	VFX.Motes(position + UP * 2, color, 24, radius * 0.8, 2.6) -- slow motes that float up and linger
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
		for k = 1, 8 do
			local a = (k / 8) * math.pi * 2
			local g = VFX.Ground(p)
			VFX.Lightning(g + UP * 0.1, g + Vector3.new(math.cos(a) * 16, 0.1, math.sin(a) * 16), C.Kakuja, 0.6, 0.9, 0.16)
		end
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
		VFX.EyeTrail(caster, C.Kakuja, 1.0)
		VFX.Motes(p + UP * 2, C.Kakuja, 30, 6, 3)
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
	-- BUILD-UP: hands into the ground, kagune burrows (quiet).  CLIMAX: a snaking line of eruptions, then both
	-- tails crash down on the last one.  AFTERMATH: spikes sink, cracks cool, dust hangs.
	local cfg = Config.Moves.Rampage
	local root = rootOf(caster)
	if not root or not data.eruptions or not data.slam then
		return
	end
	local slam: Vector3 = data.slam
	PosePlayer.Play(caster, "Rampage")
	VFX.LimbTrail(caster, C.Kakuja, cfg.Windup + 0.1)
	at(cfg.SlamAt - 0.35, function()
		VFX.EyeTrail(caster, C.Kakuja, 0.6)
	end)
	at(cfg.SlamAt - 0.12, function()
		local h = headPosition(caster)
		if h then
			VFX.Glint(h + rootOf(caster).CFrame.LookVector * 0.7 + rootOf(caster).CFrame.RightVector * -0.25, C.Kakuja, 3)
		end
	end)

	at(cfg.Windup, function()
		local hands = handPosition(caster, true) or root.Position
		local g = VFX.Ground(hands)
		VFX.Sparks(g, C.Kakuja, 14, 16, 0.5)
		VFX.Smoke(g + UP * 0.3, 2.5, 8)
		VFX.Ring(CFrame.new(g + UP * 0.12), C.Kakuja, 0.5, 4, 0.3, 0.8, 0.2)
		sound("Crack", g)
		CameraFX.ShakeAt(g, 0.2, 40)
		-- the burrow line: red cracks racing forward to each eruption point
		local prev = g
		for _, e in ipairs(data.eruptions) do
			local from, to = prev, e.pos
			at(math.max(0, e.t - cfg.Windup - 0.06), function()
				VFX.Lightning(from + UP * 0.1, to + UP * 0.1, C.Kakuja, 0.25, 0.4, 0.14)
			end)
			prev = e.pos
		end
	end)

	for i, e in ipairs(data.eruptions) do
		at(e.t, function()
			VFX.Eruption(e.pos, cfg.EruptRadius, C.Kakuja)
			sound(i % 2 == 0 and "Punch" or "Slash", e.pos)
			CameraFX.ShakeAt(e.pos, 0.22, 60)
			if isMe(caster) then
				CameraFX.Punch(-2)
			end
		end)
	end

	-- both centipede tails rise behind him and come down on the slam point
	at(cfg.SlamAt - 0.3, function()
		for side = -1, 1, 2 do
			local function from()
				local r = rootOf(caster)
				return r and (r.CFrame * CFrame.new(side * 0.6, 0.2, 0.8)).Position
			end
			local started = os.clock()
			VFX.Tendril(from, function()
				local t = os.clock() - started
				local r = rootOf(caster)
				if not r then
					return slam
				end
				local high = (r.CFrame * CFrame.new(side * 4, 16, 3)).Position
				if t < 0.27 then
					return high
				end
				return high:Lerp(slam + Vector3.new(side * 2, 0.5, 0), math.clamp((t - 0.27) / 0.04, 0, 1))
			end, { Duration = 1.0, Grow = 0.15, Retract = 0.35, Width = 1.5, Arc = 6, Wobble = 1.0 })
		end
		sound("Whoosh", root.Position)
	end)

	at(cfg.SlamAt, function()
		heavyImpact(slam, C.Kakuja, 8, { Flash = true }) -- heavy slam: B/W flash
		VFX.Lightning(slam + UP * 30, slam, C.Kakuja, 0.18, 1.6, 0.5) -- a red streak marks the hit for a frame
		PosePlayer.HitStop({ caster }, 0.08)
	end)
end

H.KakujaBlitz = function(caster: Model, data)
	-- Three red blinks around the target, each leaving a crescent hanging in the air; Kaneki turns away and the
	-- cuts all detonate at once.
	local cfg = Config.Moves.KakujaBlitz
	local root = rootOf(caster)
	if not root then
		return
	end
	local target: Model? = data.target
	PosePlayer.Play(caster, "KakujaBlitz")
	VFX.EyeTrail(caster, C.Kakuja, cfg.DetonateAt + 0.2)
	at(cfg.DetonateAt - 0.1, function()
		local tr = rootOf(target)
		if tr then
			VFX.Glint(tr.Position + UP * 1.5, C.Kakuja, 4)
		end
	end)
	VFX.Gather(root.Position, 4, C.Kakuja, cfg.Blinks[1])
	VFX.LimbTrail(caster, C.Kakuja, cfg.DetonateAt)
	local hold = { cfg.DetonateAt - cfg.Blinks[1] - cfg.SlashDelay, cfg.DetonateAt - cfg.Blinks[2] - cfg.SlashDelay, cfg.DetonateAt - cfg.Blinks[3] - cfg.SlashDelay }
	local rolls = { 40, -40, 90 }

	for i, blinkAt in ipairs(cfg.Blinks) do
		at(blinkAt, function()
			-- red ghost where he was, a streak to where he lands (the server teleport arrives a moment later)
			VFX.Afterimage(caster, C.Kakuja, 0.35, 0.3)
			local r = rootOf(caster)
			local tr = rootOf(target)
			if r and tr then
				local from = r.Position
				local streak = VFX.Part({ Color = C.Kakuja, Size = Vector3.new(0.3, 0.3, (tr.Position - from).Magnitude), CFrame = CFrame.lookAt((from + tr.Position) / 2, tr.Position) })
				VFX.Tween(streak, 0.2, { Transparency = 1, Size = Vector3.new(0.05, 0.05, streak.Size.Z) })
				Debris:AddItem(streak, 0.25)
			end
			sound("Whoosh", r and r.Position)
			if isMe(caster) then
				CameraFX.SpeedLines(0.18, C.Kakuja, 0.6)
			end
		end)
		at(blinkAt + cfg.SlashDelay, function()
			local tr = rootOf(target)
			local r = rootOf(caster)
			if not tr or not r then
				return
			end
			local facing = flat(tr.Position - r.Position)
			local cf = CFrame.lookAt(tr.Position, tr.Position + facing) * CFrame.Angles(0, 0, math.rad(rolls[i]))
			VFX.HangingSlash(cf, 3.2, C.Kakuja, hold[i], 160)
			VFX.Sparks(tr.Position, C.Kakuja, 10, 18, 0.45)
			sound("Slash", tr.Position)
			CameraFX.ShakeAt(tr.Position, 0.15, 40)
		end)
	end

	at(cfg.DetonateAt, function()
		local tr = rootOf(target)
		if not tr then
			return
		end
		VFX.Shockwave(tr.Position, C.Kakuja, 12, 0.4)
		VFX.Flare(tr.Position, C.White, 3, 0.15)
		VFX.Lightning(tr.Position - UP * 3, tr.Position + UP * 14, C.Kakuja, 0.25, 0.8, 0.3)
		sound("Boom", tr.Position)
		CameraFX.ShakeAt(tr.Position, 0.5, 60)
		CameraFX.PunchAt(tr.Position, -7, 50)
		if near(tr.Position, 60) then
			CameraFX.SpeedLines(0.3, C.White, 0.9)
		end
	end)
end

H.BloodRoar = function(caster: Model)
	-- A deep inhale (red mist pulled in), then a forward CONE of sound walls; the kagune flare and the ground
	-- splits in a fan in front of him.
	local cfg = Config.Moves.BloodRoar
	local root = rootOf(caster)
	if not root then
		return
	end
	PosePlayer.Play(caster, "BloodRoar")
	VFX.Gather(root.Position + UP * 1.5, 12, C.Blood, cfg.Windup)
	at(cfg.Windup - 0.1, function()
		local h = headPosition(caster)
		if h then
			VFX.Glint(h + rootOf(caster).CFrame.LookVector * 0.8, C.Kakuja, 3.5)
		end
	end)
	if isMe(caster) then
		CameraFX.Zoom(-12, cfg.Windup, 0.05, 0.35) -- push in on the inhale, snap back on the roar
	end

	at(cfg.Windup, function()
		local p = root.Position
		local look = flat(root.CFrame.LookVector)
		local head = headPosition(caster) or p
		for k = 0, 3 do
			at(k * 0.09, function()
				VFX.ConeWave(head - UP * 1, look, cfg.ConeRange, cfg.ConeAngle * 0.75, k % 2 == 0 and C.Kakuja or C.White, 0.5)
			end)
		end
		-- fan of ground splits in the cone
		for i = -3, 3 do
			local dir = CFrame.fromAxisAngle(UP, math.rad(i * cfg.ConeAngle / 3.5)) * look
			local g0 = VFX.Ground(p + dir * 2)
			local g1 = VFX.Ground(p + dir * cfg.ConeRange * 0.8)
			VFX.Lightning(g0 + UP * 0.1, g1 + UP * 0.1, C.Kakuja, 0.35, 0.35, 0.18)
		end
		VFX.Ring(CFrame.new(VFX.Ground(p) + UP * 0.15), C.Kakuja, 1, cfg.Radius, 0.5, 1.0, 0.3)
		VFX.Smoke(VFX.Ground(p + look * 8), 8, 22)
		VFX.Flare(head, C.White, 2.5, 0.15)
		sound("Boom", p)
		CameraFX.ShakeAt(p, 0.8, 70)
		CameraFX.PunchAt(p, -6, 60)
		if near(p, 45) then
			CameraFX.Tint(C.Kakuja, 0.5, 0.05, 0.3, 0.7)
		end
	end)
end

H.Heal = function(caster: Model)
	-- the red mist flows back into him and turns green
	local root = rootOf(caster)
	if not root then
		return
	end
	VFX.Gather(root.Position, 6, C.Blood, 0.4)
	at(0.35, function()
		local r = rootOf(caster)
		if r then
			VFX.Sparks(r.Position + UP * 2, C.Heal, 26, 6, 0.45)
			VFX.Ring(CFrame.new(VFX.Ground(r.Position) + UP * 0.15), C.Heal, 1, 5, 0.6, 0.5, 0.2)
			VFX.Highlight(caster, C.Heal, 0.5)
		end
	end)
end

H.CalamityGrab = function(caster: Model)
	local root = rootOf(caster)
	if not root then
		return
	end
	PosePlayer.Play(caster, "CalamityGrab", { Hold = true })
	VFX.LimbTrail(caster, C.Kakuja, 0.5)
	VFX.EyeTrail(caster, C.Kakuja, 0.5)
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

	-- the kagune coil into a cocoon round the victim; every stab bursts a spike out of it
	VFX.Cocoon(function()
		local r = rootOf(victim)
		return r and r.Position
	end, C.Kakuja, cfg.SlamAt - 0.05, 2.2)
	for i = 0, cfg.Stabs - 1 do
		at(cfg.StabStart + i * cfg.StabGap + 0.05, function()
			local r = rootOf(victim)
			if r then
				local dir = Vector3.new(rand(-1, 1), rand(-0.4, 1), rand(-1, 1))
				VFX.Spike(r.Position, dir, rand(3.5, 6), i % 2 == 0 and C.Kakuja or C.Blood, 0.35)
			end
		end)
	end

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
		local h = headPosition(caster)
		if h then
			VFX.Glint(h, C.Kakuja, 4)
		end
		VFX.EyeTrail(caster, C.Kakuja, 0.3)
	end)

	at(cfg.SlamAt, function()
		PosePlayer.HitStop({ caster }, 0.1)
		PosePlayer.Stop(victim, 0.3)
		local g = base.Position + base.LookVector * 1.6
		heavyImpact(g, C.Kakuja, 10, { Flash = true, Shake = 1.0, Punch = -13 }) -- final hit: B/W flash
		-- a red pillar of light where they hit the ground
		local pillar = VFX.Part({ Shape = Enum.PartType.Cylinder, Color = C.Kakuja, Transparency = 0.1, Size = Vector3.new(60, 6, 6), CFrame = CFrame.new(VFX.Ground(g) + UP * 30) * CFrame.Angles(0, 0, math.pi / 2) })
		VFX.Tween(pillar, 0.6, { Size = Vector3.new(60, 0.2, 0.2), Transparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
		Debris:AddItem(pillar, 0.65)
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
				-- the camera twists as it circles (Naruto-Storm style), peaking mid-barrage
				return CFrame.lookAt(position, mid) * CFrame.Angles(0, 0, math.sin(u * math.pi) * 0.3), lerp(52, 44, u)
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
		for k = 0, 11 do
			at(k * 0.12, function()
				local r = rootOf(caster)
				if r then
					local a = Vector3.new(rand(-1.5, 1.5), rand(-2, 2.5), rand(-1.5, 1.5))
					VFX.Lightning(r.Position + a, r.Position + a * 3 + Vector3.new(0, rand(-1, 2), 0), C.Lightning, 0.12, 0.5, 0.09)
				end
			end)
		end
		sound("Boom", p)
		sound("Shatter", p)
		VFX.Highlight(caster, C.Yukoku, 1.4)
		VFX.Feathers(function()
			local r = rootOf(caster)
			return r and r.Position
		end, C.Yukoku, 2.0, 16)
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
	-- She leaps, draws a spinning crystal sigil in the sky; crystals form in it and fall in three closing rings,
	-- then a giant crystal drops into the centre.
	local cfg = Config.Moves.MeteorCrystalRain
	local root = rootOf(caster)
	if not root or not data.center or not data.shards or not data.big then
		return
	end
	PosePlayer.Play(caster, "MeteorLeap", { Hold = true })
	at(cfg.RiseTime, function()
		PosePlayer.Play(caster, "MeteorCast", { Hold = true })
	end)
	at(cfg.LandAt, function()
		PosePlayer.Stop(caster, 0.3)
	end)

	local p0 = root.Position
	VFX.Feathers(function()
		local r = rootOf(caster)
		return r and r.Position
	end, C.Yukoku, cfg.LandAt, 12)
	VFX.Ring(CFrame.new(VFX.Ground(p0) + UP * 0.15), C.Yukoku, 1, 10, 0.4, 1.0, 0.3)
	VFX.Shockwave(p0, C.YukokuHot, 9, 0.35)
	VFX.Smoke(VFX.Ground(p0), 4, 10)
	VFX.Lightning(p0, p0 + UP * cfg.Height, C.Lightning, 0.3, 1.2, 0.25)
	sound("Whoosh", p0)
	if isMe(caster) then
		CameraFX.Zoom(10, 0.25, cfg.LandAt - 0.25, 0.5)
	end

	local center: Vector3 = data.center
	local skyY = center.Y + cfg.Height + 8
	local sigilCenter = Vector3.new(center.X, skyY, center.Z)
	at(cfg.RiseTime - 0.1, function()
		VFX.Sigil(sigilCenter, cfg.Radius * 0.8, C.Yukoku, cfg.BigAt + cfg.BigFallTime - cfg.RiseTime + 0.4)
	end)
	VFX.Ring(CFrame.new(center + UP * 0.12), C.YukokuHot, cfg.Radius, cfg.Radius, cfg.LandAt, 0.4, 0.08) -- danger zone

	local function dropCrystal(target: Vector3, fallTime: number, size: number, onLand: () -> ())
		local from = Vector3.new(target.X, skyY, target.Z)
		local direction = Vector3.new(0, -1, 0)
		local crystal = VFX.Part({ Color = C.Yukoku, Size = Vector3.new(0.9, 0.9, 3.8) * size, CFrame = CFrame.lookAt(from, from + direction) })
		local glass = VFX.Part({ Material = Enum.Material.Glass, Color = C.White, Transparency = 0.45, Size = Vector3.new(1.3, 1.3, 4.4) * size, CFrame = crystal.CFrame })
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Position, a1.Position = Vector3.new(0.4 * size, 0, 1.6 * size), Vector3.new(-0.4 * size, 0, 1.6 * size)
		a0.Parent, a1.Parent = crystal, crystal
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = a0, a1
		trail.Color = ColorSequence.new(C.Yukoku, C.YukokuHot)
		trail.LightEmission = 1
		trail.Lifetime = 0.25
		trail.Transparency = NumberSequence.new(0.1, 1)
		trail.Parent = crystal
		VFX.Flare(from, C.Yukoku, 1.5 * size, 0.2) -- it forms in the sigil first
		VFX.Animate(fallTime, function(a)
			local position = from:Lerp(target, a * a)
			local cf = CFrame.lookAt(position, position + direction) * CFrame.Angles(0, 0, a * 4)
			crystal.CFrame = cf
			glass.CFrame = cf
			if a >= 1 then
				crystal:Destroy()
				glass:Destroy()
				onLand()
			end
		end)
	end

	for index, shard in ipairs(data.shards) do
		at(shard.t, function()
			dropCrystal(shard.pos, cfg.FallTime, 1, function()
				VFX.Crater(shard.pos, 2.4, C.YukokuHot, index % 3 == 0)
				VFX.Ring(CFrame.new(shard.pos + UP * 0.15), C.Yukoku, 0.5, 6, 0.4, 0.9, 0.3)
				VFX.ShardBurst(shard.pos + UP * 0.5, C.Yukoku, 8, 10, 1.2)
				VFX.Lightning(shard.pos + UP * 0.3, shard.pos + Vector3.new(rand(-5, 5), 0.3, rand(-5, 5)), C.Lightning, 0.2, 0.5, 0.12)
				sound("Shatter", shard.pos)
				CameraFX.ShakeAt(shard.pos, 0.2, 50)
			end)
		end)
	end

	at(data.big.t, function()
		VFX.Gather(sigilCenter, cfg.Radius * 0.5, C.Yukoku, 0.3)
		VFX.Glint(sigilCenter, C.Yukoku, 8)
		dropCrystal(data.big.pos, cfg.BigFallTime, 3.2, function()
			heavyImpact(data.big.pos, C.Yukoku, 7, { Dark = C.Crimson, Shake = 0.9, Punch = -10 })
			for i = 1, 10 do
				local dir = Vector3.new(rand(-1, 1), rand(0.2, 1), rand(-1, 1))
				VFX.Spike(data.big.pos + UP, dir, rand(4, 9), i % 2 == 0 and C.Yukoku or C.White, 1.2)
			end
			for i = 1, 6 do
				local a = (i / 6) * math.pi * 2
				local g = data.big.pos + Vector3.new(math.cos(a) * 14, 0.3, math.sin(a) * 14)
				VFX.Lightning(data.big.pos + UP * 0.3, g, C.Lightning, 0.35, 0.8, 0.18)
			end
			sound("Shatter", data.big.pos)
		end)
	end)
end

H.BlazingWingDash = function(caster: Model, data)
	-- A Z-shaped 3-step dash: lightning cracks at every corner, the whole Z left burning behind her.
	local cfg = Config.Moves.BlazingWingDash
	local root = rootOf(caster)
	if not root or not data.path then
		return
	end
	local path = data.path
	PosePlayer.Play(caster, "WingDash")
	VFX.Gather(root.Position, 5, C.YukokuHot, cfg.Windup)
	VFX.EyeTrail(caster, C.Yukoku, cfg.Windup + 3 * cfg.SegmentTime + 2 * cfg.TurnTime)
	local hg = headPosition(caster)
	if hg then
		VFX.Glint(hg + root.CFrame.LookVector * 0.7, C.Yukoku, 2.5)
	end
	VFX.LimbTrail(caster, C.YukokuHot, cfg.Windup + 3 * cfg.SegmentTime + 2 * cfg.TurnTime + 0.1, true)

	for i = 1, 3 do
		local legStart = cfg.Windup + (i - 1) * (cfg.SegmentTime + cfg.TurnTime)
		local a, b = path[i], path[i + 1]
		at(legStart, function()
			local dir = b - a
			if dir.Magnitude < 0.5 then
				return
			end
			VFX.FacingRing(a, dir, C.Yukoku, 1, 5, 0.25, 0.5)
			VFX.Shockwave(a, C.YukokuHot, 7, 0.25)
			sound("Whoosh", a)
			if isMe(caster) then
				CameraFX.Zoom(10, 0.05, cfg.SegmentTime, 0.2)
				CameraFX.SpeedLines(cfg.SegmentTime + 0.1, C.Yukoku, 1.0)
			end
			-- the burning trail for this leg, laid down as she travels
			local n = math.max(1, math.floor(dir.Magnitude / 2.2))
			for k = 1, n do
				at(cfg.SegmentTime * (k / n), function()
					local p0 = a:Lerp(b, (k - 1) / n)
					local p1 = a:Lerp(b, k / n)
					VFX.FlameStrip((p0 + p1) / 2, p1 - p0, (p1 - p0).Magnitude + 0.4, cfg.TrailWidth, cfg.TrailLife)
				end)
			end
			for k = 0, 2 do
				at(k * cfg.SegmentTime / 3, function()
					VFX.Afterimage(caster, C.YukokuHot, 0.3, 0.45)
				end)
			end
		end)
		if i < 3 then
			at(legStart + cfg.SegmentTime, function()
				-- the corner: she plants, lightning cracks out of her feet
				for k = 1, 4 do
					local d = Vector3.new(rand(-1, 1), 0, rand(-1, 1))
					if d.Magnitude > 0.1 then
						VFX.Lightning(b + Vector3.new(0, -2.5, 0), b + d.Unit * rand(4, 7) + Vector3.new(0, -2.6, 0), C.Lightning, 0.22, 0.5, 0.14)
					end
				end
				VFX.Ring(CFrame.new(VFX.Ground(b) + UP * 0.15), C.Lightning, 0.5, 5, 0.3, 0.7, 0.2)
				sound("Crack", b)
			end)
		end
	end

	at(cfg.Windup + 3 * cfg.SegmentTime + 2 * cfg.TurnTime, function()
		local r = rootOf(caster)
		if r then
			VFX.Smoke(VFX.Ground(r.Position), 3, 8)
			VFX.Ring(CFrame.new(VFX.Ground(r.Position) + UP * 0.15), C.YukokuHot, 1, 6, 0.35, 0.8, 0.2)
		end
	end)
end

H.NovaBurst = function(caster: Model, data)
	-- A crystal shell grows round her (quiet, tense), then shatters outward; spikes fire and lightning races
	-- along the ground in every direction.
	local cfg = Config.Moves.NovaBurst
	local root = rootOf(caster)
	if not root then
		return
	end
	PosePlayer.Play(caster, "NovaBurst")
	VFX.Highlight(caster, C.Yukoku, cfg.Windup + 0.3)
	local shell = VFX.CrystalShell(function()
		local r = rootOf(caster)
		return r and r.Position
	end, 2.6, C.Yukoku, cfg.Windup - 0.05)
	for k = 1, 3 do
		at(cfg.Windup * k / 4, function()
			local r = rootOf(caster)
			if r then
				VFX.Lightning(r.Position + Vector3.new(rand(-2, 2), 2.5, rand(-2, 2)), r.Position + Vector3.new(rand(-2, 2), -2.5, rand(-2, 2)), C.Lightning, 0.12, 0.6, 0.1)
			end
		end)
	end

	at(cfg.Windup - 0.1, function()
		local r = rootOf(caster)
		if r then
			VFX.Glint(r.Position + r.CFrame.LookVector * 2.8, C.Yukoku, 4)
		end
	end)
	at(cfg.Windup, function()
		local p = root.Position
		shell.Shatter()
		VFX.Feathers(function()
			return p + UP * 2
		end, C.Yukoku, 0.8, 30)
		VFX.Shockwave(p, C.Yukoku, cfg.Radius * 2.2, 0.55)
		heavyImpact(p, C.Yukoku, 6, { Dark = C.Crimson, Shake = 0.85, Punch = -10 })
		for i = 1, 18 do
			local direction = Vector3.new(rand(-1, 1), rand(-0.1, 1), rand(-1, 1))
			VFX.Spike(p + UP, direction, rand(6, 11), i % 2 == 0 and C.Yukoku or C.White, 0.9)
		end
		for _, dir in ipairs(data.arcs or {}) do
			local g = VFX.Ground(p)
			VFX.Lightning(g + UP * 0.2, g + dir * cfg.ArcLength + UP * 0.2, C.Lightning, 0.45, 1.0, 0.25)
			VFX.Lightning(g + UP * 0.2, g + dir * cfg.ArcLength * 0.7 + UP * 0.2, C.Yukoku, 0.3, 0.7, 0.15)
		end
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
	VFX.EyeTrail(caster, C.Yukoku, 0.5)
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
		for k = 0, 9 do
			at(k * chargeTime / 10, function()
				local h = handPosition(caster, true)
				if h then
					VFX.Lightning(h, h + Vector3.new(rand(-4, 4), rand(-3, 4), rand(-4, 4)), C.Lightning, 0.12, 0.6, 0.08)
				end
			end)
		end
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
	at(cfg.ChargeAt, function()
		VFX.Feathers(function()
			local r = rootOf(caster)
			return r and r.Position
		end, C.Yukoku, cfg.BeamEnd - cfg.ChargeAt, 10)
	end)
	at(cfg.BeamAt - 0.1, function()
		local h = handPosition(caster, true)
		if h then
			VFX.Glint(h, C.Yukoku, 5)
		end
	end)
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
				return CFrame.lookAt(position, mid + UP * 0.5) * CFrame.Angles(0, 0, math.sin(u * math.pi * 2) * 0.12), lerp(52, 44, t / cfg.Duration)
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

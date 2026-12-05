--[[
	VFX   (ReplicatedStorage > AwakenedKit > VFX)   -- ModuleScript, used by the client

	The layered effect library. Everything is built from neon parts, ForceField spheres and
	ParticleEmitters using textures that ship with Roblox, so it needs zero uploaded assets.
	All parts live in workspace.AwakenedFX on each client and clean themselves up.

	  VFX.Ring(cframe, color, fromRadius, toRadius, duration, thickness?, height?)   glowing neon shockwave ring
	  VFX.Shockwave(position, color, diameter, duration)    expanding ForceField dome + white core flash
	  VFX.Flare(position, color, diameter, duration)        neon flash ball with a light
	  VFX.Crater(position, radius, glowColor)               scorch disc, glowing cracks, rocks that pop up and sink, lingering smoke, flying debris
	  VFX.Smoke(position, radius, count?, color?)           lingering smoke clouds
	  VFX.Sparks(position, color, count, speed, size?)      bright sparks
	  VFX.Embers(part, color, duration, rate?)              rising embers on a part
	  VFX.Gather(position, radius, color, duration)         particles sucked inward (charging)
	  VFX.Debris(position, count, color, speed)             physical rock chunks
	  VFX.ShardBurst(position, color, count, speed, size)   neon crystal/feather shards flying out
	  VFX.Tendril(getStart, getEnd, options)                Centipede-kagune tendril that grows, whips and retracts
	  VFX.SlashArc(cframe, radius, color, sweepDeg, duration, width?)   anime slash arc
	  VFX.Beam(getOrigin, getDirection, options)            layered energy beam (gold core, crimson edge)
	  VFX.Afterimage(character, color, life)               neon ghost of a body
	  VFX.FlameStrip(position, direction, length, width, life)   burning ground trail segment
	  VFX.Spike(position, direction, length, color, life)   crystal spike that shoots out and retracts
	  VFX.LimbTrail(character, color, duration, legs?)   glowing trails on the arms (and legs) during attacks
	  VFX.Highlight(character, color, duration)       glowing outline + fill on a body (awakening, guard break)
	  VFX.Lightning(fromPos, toPos, color, duration, jag?, width?)   flickering jagged lightning bolt
	  VFX.Eruption(position, radius, color)            kagune bursting out of the ground: rock spikes, a rising tendril, dust
	  VFX.HangingSlash(cframe, radius, color, holdTime, sweepDeg?)   crescent cut that hangs in the air, then detonates
	  VFX.ConeWave(origin, direction, range, halfAngleDeg, color, duration)   a wall of sound travelling out in a cone
	  VFX.Cocoon(getCenter, color, duration, radius)   kagune strands spiralling shut around a body
	  VFX.Sigil(center, radius, color, duration)       spinning crystal hexagram in the sky
	  VFX.CrystalShell(getCenter, radius, color, growTime) -> { Shatter = fn }   crystal plates encase a body, then burst
	  VFX.Streaks(position, color, count, speed)       long power sparks that stretch with their speed and shrink to dots
	  VFX.Motes(position, color, count, radius, life?)  slow glowing motes that float up and linger after a big hit
	  VFX.Glint(position, color, size?)                 anime anticipation sparkle, a 4-point star just before the hit
	  VFX.EyeTrail(character, color, duration)          the glowing eye leaves a streak through fast motion
	  VFX.Feathers(getOrigin, color, duration, rate?)   crystal feathers shed and drift down
	  VFX.Ground(position) -> groundPosition, normal
	  VFX.Animate(duration, step(alpha, dt))
]]

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(script.Parent:WaitForChild("Config"))
local C = Config.Colors

local VFX = {}

local folder = workspace:FindFirstChild("AwakenedFX")
if not folder then
	folder = Instance.new("Folder")
	folder.Name = "AwakenedFX"
	folder.Parent = workspace
end
VFX.Folder = folder

local TEXTURE = {
	Smoke = "rbxasset://textures/particles/smoke_main.dds",
	Spark = "rbxasset://textures/particles/sparkles_main.dds",
	Fire = "rbxasset://textures/particles/fire_main.dds",
}

local rng = Random.new()
local function rand(a: number, b: number): number
	return rng:NextNumber(a, b)
end
VFX.Rand = rand

-- Easing
local function outCubic(a: number): number
	return 1 - (1 - a) ^ 3
end
local function outQuint(a: number): number
	return 1 - (1 - a) ^ 5
end
VFX.OutCubic = outCubic

-- Basics ---------------------------------------------------------------------------------------------
local function newPart(props: { [string]: any }): BasePart
	local className = props.ClassName or "Part"
	local p = Instance.new(className)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for key, value in pairs(props) do
		if key ~= "Parent" and key ~= "ClassName" then
			p[key] = value
		end
	end
	p.Parent = props.Parent or folder
	return p
end
VFX.Part = newPart

function VFX.Animate(duration: number, step: (number, number) -> ())
	local start = os.clock()
	local connection
	connection = RunService.Heartbeat:Connect(function(dt)
		local alpha = math.min((os.clock() - start) / duration, 1)
		local ok, err = pcall(step, alpha, dt)
		if not ok then
			connection:Disconnect()
			warn("[VFX] " .. tostring(err))
			return
		end
		if alpha >= 1 then
			connection:Disconnect()
		end
	end)
	return connection
end

local function tween(instance: Instance, time: number, goal: { [string]: any }, style: Enum.EasingStyle?, direction: Enum.EasingDirection?)
	local t = TweenService:Create(instance, TweenInfo.new(time, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out), goal)
	t:Play()
	return t
end
VFX.Tween = tween

function VFX.Ground(position: Vector3): (Vector3, Vector3)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = { folder }
	for _, model in ipairs(CollectionService:GetTagged("AKFighter")) do
		table.insert(ignore, model)
	end
	params.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(position + Vector3.new(0, 6, 0), Vector3.new(0, -80, 0), params)
	if hit then
		return hit.Position, hit.Normal
	end
	return position - Vector3.new(0, 3, 0), Vector3.yAxis
end

local function emitter(position: Vector3, props: { [string]: any }, count: number, life: number, holderSize: number?)
	local holder = newPart({ Transparency = 1, Size = Vector3.one * (holderSize or 0.2), CFrame = CFrame.new(position) })
	local pe = Instance.new("ParticleEmitter")
	pe.Enabled = false
	for key, value in pairs(props) do
		pe[key] = value
	end
	pe.Parent = holder
	if count > 0 then
		pe:Emit(count)
	end
	Debris:AddItem(holder, life)
	return pe, holder
end

local function seq(...)
	local values = { ... }
	local points = {}
	for i = 1, #values, 2 do
		table.insert(points, NumberSequenceKeypoint.new(values[i], values[i + 1]))
	end
	return NumberSequence.new(points)
end

-- Rings / spheres -----------------------------------------------------------------------------------
function VFX.Ring(cframe: CFrame, color: Color3, fromRadius: number, toRadius: number, duration: number, thickness: number?, height: number?)
	local n = 32
	local segments = {}
	for i = 1, n do
		segments[i] = newPart({ Color = color, Size = Vector3.new(0.2, 0.2, 0.2), CFrame = cframe })
	end
	thickness = thickness or 1
	height = height or 0.35
	VFX.Animate(duration, function(a)
		local r = fromRadius + (toRadius - fromRadius) * outQuint(a)
		local length = 2 * math.pi * r / n * 1.12
		local th = thickness * (1 - 0.75 * a)
		for i, seg in ipairs(segments) do
			seg.Size = Vector3.new(math.max(0.05, length), height * (1 - 0.5 * a), math.max(0.05, th))
			seg.CFrame = cframe * CFrame.Angles(0, (i / n) * math.pi * 2, 0) * CFrame.new(0, 0, -r)
			seg.Transparency = a ^ 1.4
		end
		if a >= 1 then
			for _, seg in ipairs(segments) do
				seg:Destroy()
			end
		end
	end)
end

-- Ring lying on the ground under a position.
function VFX.GroundRing(position: Vector3, color: Color3, fromRadius: number, toRadius: number, duration: number, thickness: number?, height: number?)
	local g = VFX.Ground(position)
	VFX.Ring(CFrame.new(g + Vector3.new(0, 0.15, 0)), color, fromRadius, toRadius, duration, thickness, height)
end

-- Ring standing up, facing a direction (roar waves, beam rings).
function VFX.FacingRing(position: Vector3, direction: Vector3, color: Color3, fromRadius: number, toRadius: number, duration: number, thickness: number?)
	if direction.Magnitude < 1e-3 then
		direction = Vector3.zAxis
	end
	local cf = CFrame.lookAt(position, position + direction.Unit) * CFrame.Angles(-math.pi / 2, 0, 0)
	VFX.Ring(cf, color, fromRadius, toRadius, duration, thickness, 0.25)
end

function VFX.Shockwave(position: Vector3, color: Color3, diameter: number, duration: number)
	local dome = newPart({ Shape = Enum.PartType.Ball, Material = Enum.Material.ForceField, Color = color, Size = Vector3.one, CFrame = CFrame.new(position), Transparency = 0 })
	local core = newPart({ Shape = Enum.PartType.Ball, Color = Color3.new(1, 1, 1), Size = Vector3.one * diameter * 0.15, CFrame = CFrame.new(position), Transparency = 0 })
	tween(dome, duration, { Size = Vector3.one * diameter, Transparency = 1 }, Enum.EasingStyle.Quint)
	tween(core, duration * 0.35, { Size = Vector3.one * diameter * 0.45, Transparency = 1 }, Enum.EasingStyle.Quad)
	Debris:AddItem(dome, duration + 0.1)
	Debris:AddItem(core, duration + 0.1)
end

function VFX.Flare(position: Vector3, color: Color3, diameter: number, duration: number)
	local ball = newPart({ Shape = Enum.PartType.Ball, Color = color, Size = Vector3.one * diameter, CFrame = CFrame.new(position) })
	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = 6
	light.Range = math.min(60, diameter * 4)
	light.Parent = ball
	tween(ball, duration, { Size = Vector3.one * diameter * 1.6, Transparency = 1 }, Enum.EasingStyle.Quad)
	tween(light, duration, { Brightness = 0 })
	Debris:AddItem(ball, duration + 0.1)
	return ball
end

-- Particles -----------------------------------------------------------------------------------------
function VFX.Smoke(position: Vector3, radius: number, count: number?, color: Color3?)
	emitter(position, {
		Texture = TEXTURE.Smoke,
		Color = ColorSequence.new(color or C.Smoke),
		LightEmission = 0,
		LightInfluence = 1,
		Size = seq(0, radius * 0.35, 1, radius * 0.9),
		Transparency = seq(0, 0.35, 0.6, 0.65, 1, 1),
		Lifetime = NumberRange.new(2.5, 4.2),
		Speed = NumberRange.new(radius * 0.35, radius * 1.1),
		SpreadAngle = Vector2.new(85, 85),
		EmissionDirection = Enum.NormalId.Top,
		Drag = 2.5,
		Acceleration = Vector3.new(0, 1.5, 0),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-35, 35),
	}, count or math.floor(radius * 2.2), 6)
end

function VFX.Sparks(position: Vector3, color: Color3, count: number, speed: number, size: number?)
	emitter(position, {
		Texture = TEXTURE.Spark,
		Color = ColorSequence.new(Color3.new(1, 1, 1), color),
		LightEmission = 1,
		LightInfluence = 0,
		Size = seq(0, size or 0.6, 1, 0),
		Transparency = seq(0, 0, 1, 1),
		Lifetime = NumberRange.new(0.25, 0.55),
		Speed = NumberRange.new(speed * 0.5, speed),
		SpreadAngle = Vector2.new(180, 180),
		Drag = 4,
		Rotation = NumberRange.new(0, 360),
	}, count, 1.5)
end

function VFX.Embers(part: BasePart, color: Color3, duration: number, rate: number?)
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = TEXTURE.Fire
	pe.Color = ColorSequence.new(Color3.new(1, 0.95, 0.75), color)
	pe.LightEmission = 1
	pe.Size = seq(0, 0.5, 1, 0)
	pe.Transparency = seq(0, 0.1, 1, 1)
	pe.Lifetime = NumberRange.new(0.6, 1.2)
	pe.Speed = NumberRange.new(2, 5)
	pe.SpreadAngle = Vector2.new(40, 40)
	pe.Acceleration = Vector3.new(0, 6, 0)
	pe.Rate = rate or 30
	pe.Parent = part
	task.delay(duration, function()
		pe.Enabled = false
		Debris:AddItem(pe, 1.5)
	end)
	return pe
end

function VFX.Gather(position: Vector3, radius: number, color: Color3, duration: number)
	local pe, holder = emitter(position, {
		Texture = TEXTURE.Spark,
		Color = ColorSequence.new(color, Color3.new(1, 1, 1)),
		LightEmission = 1,
		Size = seq(0, 0.25, 0.7, 0.6, 1, 0),
		Transparency = seq(0, 1, 0.2, 0, 1, 0),
		Lifetime = NumberRange.new(0.45, 0.55),
		Speed = NumberRange.new(radius / 0.5, radius / 0.5),
		Shape = Enum.ParticleEmitterShape.Sphere,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward,
		Rate = 70,
	}, 0, duration + 1, radius * 2)
	pe.Enabled = true
	task.delay(duration, function()
		pe.Enabled = false
	end)
	return holder
end

function VFX.Debris(position: Vector3, count: number, color: Color3, speed: number)
	for _ = 1, count do
		local s = rand(0.35, 1.1)
		local rock = newPart({
			Anchored = false,
			CanCollide = true,
			Material = Enum.Material.Slate,
			Color = color,
			Size = Vector3.new(s, s * rand(0.6, 1), s * rand(0.7, 1.2)),
			CFrame = CFrame.new(position + Vector3.new(rand(-1, 1), rand(0, 1), rand(-1, 1))) * CFrame.Angles(rand(0, 6), rand(0, 6), rand(0, 6)),
		})
		local dir = Vector3.new(rand(-1, 1), rand(0.8, 1.6), rand(-1, 1)).Unit
		rock.AssemblyLinearVelocity = dir * rand(speed * 0.5, speed)
		rock.AssemblyAngularVelocity = Vector3.new(rand(-12, 12), rand(-12, 12), rand(-12, 12))
		task.delay(2.0, function()
			if rock.Parent then
				tween(rock, 0.5, { Transparency = 1 })
			end
		end)
		Debris:AddItem(rock, 2.6)
	end
end

function VFX.ShardBurst(position: Vector3, color: Color3, count: number, speed: number, size: number)
	for _ = 1, count do
		local dir = Vector3.new(rand(-1, 1), rand(-0.2, 1), rand(-1, 1))
		if dir.Magnitude < 0.05 then
			dir = Vector3.yAxis
		end
		dir = dir.Unit
		local len = size * rand(0.7, 1.4)
		local shard = newPart({ Color = color, Size = Vector3.new(size * 0.18, size * 0.18, len), CFrame = CFrame.lookAt(position, position + dir) })
		local travel = rand(speed * 0.4, speed)
		local start = shard.CFrame
		VFX.Animate(0.55, function(a)
			local e = outCubic(a)
			shard.CFrame = start + dir * travel * e
			shard.Size = Vector3.new(size * 0.18 * (1 - a), size * 0.18 * (1 - a), len * (1 - 0.5 * a))
			shard.Transparency = a ^ 2
			if a >= 1 then
				shard:Destroy()
			end
		end)
	end
end

-- Crater --------------------------------------------------------------------------------------------
function VFX.Crater(position: Vector3, radius: number, glow: Color3?, withSmoke: boolean?)
	local g = VFX.Ground(position)
	glow = glow or C.Kakuja
	local up = Vector3.yAxis

	-- scorched disc and dark pit
	local disc = newPart({
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Slate,
		Color = C.Scorch,
		Size = Vector3.new(0.1, radius * 2.1, radius * 2.1),
		CFrame = CFrame.new(g + up * 0.03) * CFrame.Angles(0, 0, math.pi / 2),
	})
	local pit = newPart({
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Slate,
		Color = Color3.fromRGB(10, 8, 9),
		Size = Vector3.new(0.12, radius * 1.1, radius * 1.1),
		CFrame = CFrame.new(g + up * 0.05) * CFrame.Angles(0, 0, math.pi / 2),
	})

	-- glowing cracks that cool down
	local cracks = {}
	for i = 1, 10 do
		local angle = (i / 10) * math.pi * 2 + rand(-0.2, 0.2)
		local length = radius * rand(0.9, 1.6)
		local crack = newPart({
			Color = glow,
			Size = Vector3.new(rand(0.15, 0.3), 0.08, length),
			CFrame = CFrame.new(g + up * 0.08) * CFrame.Angles(0, angle, 0) * CFrame.new(0, 0, -(radius * 0.25 + length / 2)),
		})
		table.insert(cracks, crack)
		tween(crack, 1.6, { Color = C.Scorch }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end

	-- rocks punched up around the rim
	local rocks = {}
	local count = math.clamp(math.floor(radius * 1.4), 6, 18)
	for i = 1, count do
		local angle = (i / count) * math.pi * 2 + rand(-0.15, 0.15)
		local dist = radius * rand(0.8, 1.05)
		local s = radius * rand(0.13, 0.24)
		local final = CFrame.new(g) * CFrame.Angles(0, angle, 0) * CFrame.new(0, s * 0.25, -dist) * CFrame.Angles(math.rad(rand(25, 45)), rand(-0.4, 0.4), rand(-0.3, 0.3))
		local rock = newPart({
			Material = Enum.Material.Slate,
			Color = C.Rock:Lerp(C.Scorch, rand(0, 0.4)),
			Size = Vector3.new(s * rand(0.9, 1.4), s * rand(0.8, 1.3), s * rand(0.9, 1.5)),
			CFrame = final - up * s * 1.5,
		})
		tween(rock, 0.14, { CFrame = final }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		table.insert(rocks, rock)
	end

	if withSmoke ~= false then
		VFX.Smoke(g + up * 0.5, radius)
	end
	VFX.Debris(g + up * 1, math.floor(radius * 1.3), C.Rock, radius * 3)

	task.delay(3.6, function()
		for _, rock in ipairs(rocks) do
			if rock.Parent then
				tween(rock, 1.0, { CFrame = rock.CFrame - up * rock.Size.Y * 1.6, Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			end
		end
		for _, p in ipairs({ disc, pit, table.unpack(cracks) }) do
			if p.Parent then
				tween(p, 1.0, { Transparency = 1 })
			end
		end
		task.delay(1.1, function()
			for _, p in ipairs({ disc, pit, table.unpack(cracks) }) do
				p:Destroy()
			end
			for _, rock in ipairs(rocks) do
				rock:Destroy()
			end
		end)
	end)
end

-- Tendril -------------------------------------------------------------------------------------------
-- options: Duration, Grow, Retract, Width, Arc, Wobble, Segments, Color (neon spine), Flesh
function VFX.Tendril(getStart: () -> Vector3?, getEnd: () -> Vector3?, options: { [string]: any }?)
	options = options or {}
	local duration = options.Duration or 0.6
	local grow = options.Grow or 0.15
	local retract = options.Retract or 0.15
	local width = options.Width or 0.9
	local n = options.Segments or 10
	local spineColor = options.Color or C.Kakuja
	local fleshColor = options.Flesh or C.Flesh
	local seed = rand(0, 100)

	local flesh, spine = {}, {}
	for i = 1, n do
		flesh[i] = newPart({ Material = Enum.Material.SmoothPlastic, Color = fleshColor, Transparency = 1, Size = Vector3.one * 0.2 })
		spine[i] = newPart({ Color = spineColor, Transparency = 1, Size = Vector3.one * 0.2 })
	end
	local tip = newPart({ Color = spineColor, Transparency = 1, Size = Vector3.one * 0.2 })

	VFX.Animate(duration, function(a)
		local t = a * duration
		local visible = math.min(outCubic(math.clamp(t / grow, 0, 1)), math.clamp((duration - t) / retract, 0, 1))
		local A, B = getStart(), getEnd()
		if a >= 1 or not A or not B or visible <= 0.01 then
			for i = 1, n do
				flesh[i].Transparency = 1
				spine[i].Transparency = 1
			end
			tip.Transparency = 1
			if a >= 1 then
				for i = 1, n do
					flesh[i]:Destroy()
					spine[i]:Destroy()
				end
				tip:Destroy()
			end
			return
		end
		local d = B - A
		local len = d.Magnitude
		local side = Vector3.xAxis
		if len > 0.01 then
			local c = d.Unit:Cross(Vector3.yAxis)
			if c.Magnitude > 0.01 then
				side = c.Unit
			end
		end
		local control = (A + B) / 2 + Vector3.yAxis * (options.Arc or len * 0.3) + side * math.sin(os.clock() * 4 + seed) * (options.Wobble or 0.8)
		local function bezier(u: number): Vector3
			return A * (1 - u) ^ 2 + control * 2 * u * (1 - u) + B * u * u
		end
		local prev = A
		local w = width
		for i = 1, n do
			local p = bezier(visible * i / n)
			local segment = p - prev
			local L = segment.Magnitude
			w = width * (1 - 0.6 * (i - 1) / n)
			if L > 0.01 then
				local cf = CFrame.lookAt((prev + p) / 2, p)
				flesh[i].Size = Vector3.new(w, w, L + w * 0.45)
				flesh[i].CFrame = cf
				flesh[i].Transparency = 0
				spine[i].Size = Vector3.new(w * 0.35, w * 1.12, L * 0.62)
				spine[i].CFrame = cf
				spine[i].Transparency = 0.05
			end
			prev = p
		end
		local back = bezier(visible * (n - 1) / n)
		local dir = prev - back
		if dir.Magnitude > 0.01 then
			tip.Size = Vector3.new(w * 0.45, w * 0.45, w * 2.4)
			tip.CFrame = CFrame.lookAt(prev, prev + dir.Unit) * CFrame.new(0, 0, -w)
			tip.Transparency = 0
		end
	end)
end

-- Slash arc -----------------------------------------------------------------------------------------
function VFX.SlashArc(cframe: CFrame, radius: number, color: Color3, sweepDeg: number, duration: number, width: number?)
	local n = 16
	local sweep = math.rad(sweepDeg)
	width = width or 0.6
	local parts = {}
	for i = 1, n do
		parts[i] = newPart({ Color = i > n * 0.6 and Color3.new(1, 1, 1) or color, Transparency = 1, Size = Vector3.one * 0.2 })
	end
	VFX.Animate(duration, function(a)
		local reveal = math.clamp(a / 0.35, 0, 1)
		local fade = math.clamp((a - 0.35) / 0.65, 0, 1)
		for i, p in ipairs(parts) do
			local u = (i - 1) / (n - 1)
			if u <= reveal then
				local angle = -sweep / 2 + sweep * u
				local w = width * math.sin(math.pi * u) + 0.05
				p.Size = Vector3.new(radius * sweep / n * 1.2, w, 0.12)
				p.CFrame = cframe * CFrame.Angles(0, 0, angle) * CFrame.new(0, radius * (1 + 0.15 * fade), 0)
				p.Transparency = fade
			else
				p.Transparency = 1
			end
		end
		if a >= 1 then
			for _, p in ipairs(parts) do
				p:Destroy()
			end
		end
	end)
end

-- Beam ----------------------------------------------------------------------------------------------
-- options: Duration, Length, Width, OpenTime, CloseTime, WidthAt(t) -> multiplier, Outer, Middle, Core colors
function VFX.Beam(getOrigin: () -> Vector3?, getDirection: () -> Vector3?, options: { [string]: any }?)
	options = options or {}
	local duration = options.Duration or 1
	local length = options.Length or 60
	local width = options.Width or 3
	local layers = {
		{ Color = options.Outer or C.Crimson, Scale = 1.0, Transparency = 0.55 },
		{ Color = options.Middle or C.Yukoku, Scale = 0.62, Transparency = 0.15 },
		{ Color = options.Core or Color3.new(1, 1, 1), Scale = 0.3, Transparency = 0 },
	}
	for _, layer in ipairs(layers) do
		layer.Part = newPart({ Shape = Enum.PartType.Cylinder, Color = layer.Color, Transparency = 1, Size = Vector3.one })
	end
	local muzzle = newPart({ Shape = Enum.PartType.Ball, Color = options.Middle or C.Yukoku, Size = Vector3.one * width })
	local light = Instance.new("PointLight")
	light.Color = options.Middle or C.Yukoku
	light.Range = 40
	light.Brightness = 8
	light.Parent = muzzle
	local lastRing = 0

	VFX.Animate(duration, function(a)
		local t = a * duration
		local open = outCubic(math.clamp(t / (options.OpenTime or 0.12), 0, 1))
		local close = math.clamp((duration - t) / (options.CloseTime or 0.2), 0, 1)
		local mult = (options.WidthAt and options.WidthAt(t) or 1) * open * close * (1 + 0.07 * math.sin(t * 70))
		local o, d = getOrigin(), getDirection()
		if a >= 1 or not o or not d or d.Magnitude < 1e-3 then
			for _, layer in ipairs(layers) do
				layer.Part:Destroy()
			end
			muzzle:Destroy()
			return
		end
		d = d.Unit
		local mid = o + d * length / 2
		local cf = CFrame.lookAt(mid, mid + d) * CFrame.Angles(0, math.pi / 2, 0)
		for _, layer in ipairs(layers) do
			local w = math.max(0.05, width * layer.Scale * mult)
			layer.Part.Size = Vector3.new(length, w, w)
			layer.Part.CFrame = cf
			layer.Part.Transparency = layer.Transparency + (1 - layer.Transparency) * (1 - close)
		end
		muzzle.Size = Vector3.one * math.max(0.1, width * 1.3 * mult)
		muzzle.CFrame = CFrame.new(o)
		if t - lastRing > 0.06 and mult > 0.2 then
			lastRing = t
			local at = o + d * rand(2, length * 0.6)
			VFX.FacingRing(at, d, options.Middle or C.Yukoku, width * mult * 0.5, width * mult * 1.4, 0.25, 0.35)
		end
	end)
end

-- Bodies --------------------------------------------------------------------------------------------
function VFX.Afterimage(character: Model?, color: Color3, life: number, startTransparency: number?)
	if not character then
		return
	end
	for _, src in ipairs(character:GetDescendants()) do
		if src:IsA("BasePart") and src.Name ~= "HumanoidRootPart" and src.Transparency < 1 then
			local ghost = newPart({ Color = color, Size = src.Size, CFrame = src.CFrame, Transparency = startTransparency or 0.35 })
			tween(ghost, life, { Transparency = 1, Size = src.Size * 1.08 })
			Debris:AddItem(ghost, life + 0.05)
		end
	end
end

function VFX.FlameStrip(position: Vector3, direction: Vector3, length: number, width: number, life: number)
	local g = VFX.Ground(position)
	if direction.Magnitude < 1e-3 then
		direction = Vector3.zAxis
	end
	local cf = CFrame.lookAt(g, g + Vector3.new(direction.X, 0, direction.Z).Unit) + Vector3.new(0, 0.07, 0)
	local strip = newPart({ Color = C.YukokuHot, Size = Vector3.new(width, 0.1, length), CFrame = cf, Transparency = 0.15 })
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = TEXTURE.Fire
	pe.Color = ColorSequence.new(Color3.fromRGB(255, 240, 170), C.YukokuHot)
	pe.LightEmission = 1
	pe.Size = seq(0, width * 0.35, 1, 0)
	pe.Transparency = seq(0, 0.1, 1, 1)
	pe.Lifetime = NumberRange.new(0.35, 0.7)
	pe.Speed = NumberRange.new(3, 7)
	pe.EmissionDirection = Enum.NormalId.Top
	pe.SpreadAngle = Vector2.new(15, 15)
	pe.Rate = 18
	pe.Parent = strip
	task.delay(life - 0.5, function()
		pe.Enabled = false
		if strip.Parent then
			tween(strip, 0.5, { Transparency = 1, Color = C.Scorch })
		end
	end)
	Debris:AddItem(strip, life + 1)
end

function VFX.Spike(position: Vector3, direction: Vector3, length: number, color: Color3, life: number)
	if direction.Magnitude < 1e-3 then
		return
	end
	direction = direction.Unit
	local spike = newPart({ Color = color, Size = Vector3.new(0.6, 0.6, 0.1), CFrame = CFrame.lookAt(position, position + direction) })
	local glass = newPart({ Material = Enum.Material.Glass, Color = Color3.new(1, 1, 1), Transparency = 0.5, Size = Vector3.new(0.9, 0.9, 0.1), CFrame = spike.CFrame })
	VFX.Animate(life, function(a)
		local out = a < 0.15 and outCubic(a / 0.15) or (a < 0.6 and 1 or 1 - (a - 0.6) / 0.4)
		local L = math.max(0.1, length * out)
		local cf = CFrame.lookAt(position, position + direction) * CFrame.new(0, 0, -L / 2)
		spike.Size = Vector3.new(0.6 * (1 - 0.4 * a), 0.6 * (1 - 0.4 * a), L)
		spike.CFrame = cf
		glass.Size = Vector3.new(0.95, 0.95, L * 0.92)
		glass.CFrame = cf
		if a >= 1 then
			spike:Destroy()
			glass:Destroy()
		end
	end)
end

function VFX.LimbTrail(character: Model?, color: Color3, duration: number, legs: boolean?)
	if not character then
		return
	end
	local names = { "Right Arm", "Left Arm", "RightHand", "LeftHand" }
	if legs then
		for _, n in ipairs({ "Right Leg", "Left Leg", "RightFoot", "LeftFoot" }) do
			table.insert(names, n)
		end
	end
	for _, name in ipairs(names) do
		local limb = character:FindFirstChild(name) :: BasePart?
		if limb then
			local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
			a0.Name, a1.Name = "AKTrail0", "AKTrail1"
			a0.Position = Vector3.new(0, -limb.Size.Y / 2, 0)
			a1.Position = Vector3.new(0, -limb.Size.Y / 2 + math.min(1.1, limb.Size.Y * 0.6), 0)
			a0.Parent, a1.Parent = limb, limb
			local trail = Instance.new("Trail")
			trail.Attachment0, trail.Attachment1 = a0, a1
			trail.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
			trail.LightEmission = 1
			trail.Lifetime = 0.16
			trail.MinLength = 0.05
			trail.FaceCamera = true
			trail.Transparency = seq(0, 0.1, 1, 1)
			trail.WidthScale = seq(0, 1, 1, 0.2)
			trail.Parent = limb
			task.delay(duration, function()
				trail.Enabled = false
				Debris:AddItem(trail, 0.3)
				Debris:AddItem(a0, 0.3)
				Debris:AddItem(a1, 0.3)
			end)
		end
	end
end

function VFX.Highlight(character: Model?, color: Color3, duration: number)
	if not character then
		return
	end
	local h = Instance.new("Highlight")
	h.Name = "AKHighlight"
	h.FillColor = color
	h.OutlineColor = Color3.new(1, 1, 1)
	h.FillTransparency = 0.35
	h.OutlineTransparency = 0
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Parent = character
	tween(h, duration, { FillTransparency = 1, OutlineTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	Debris:AddItem(h, duration + 0.05)
end


-- Lightning --------------------------------------------------------------------------------------------
function VFX.Lightning(fromPos: Vector3, toPos: Vector3, color: Color3, duration: number, jag: number?, width: number?)
	local n = 8
	jag = jag or 1.2
	width = width or 0.22
	local parts = {}
	for i = 1, n do
		parts[i] = newPart({ Color = i % 3 == 0 and Color3.new(1, 1, 1) or color, Size = Vector3.one * 0.1 })
	end
	local seed = 0
	local points = {}
	local function regenerate()
		local d = toPos - fromPos
		local side = d.Magnitude > 0.01 and d.Unit:Cross(Vector3.yAxis) or Vector3.xAxis
		if side.Magnitude < 0.01 then
			side = Vector3.xAxis
		end
		side = side.Unit
		local up = side:Cross(d.Magnitude > 0.01 and d.Unit or Vector3.zAxis)
		points[1] = fromPos
		for i = 1, n - 1 do
			local u = i / n
			local amp = jag * math.sin(math.pi * u)
			points[i + 1] = fromPos + d * u + side * rand(-amp, amp) + up * rand(-amp, amp) * 0.6
		end
		points[n + 1] = toPos
	end
	VFX.Animate(duration, function(a)
		if a >= 1 then
			for _, part in ipairs(parts) do
				part:Destroy()
			end
			return
		end
		local step = math.floor(a * duration / 0.045)
		if step ~= seed or #points == 0 then
			seed = step
			regenerate()
		end
		local flicker = (step % 2 == 0) and 0 or 0.35
		for i = 1, n do
			local p0, p1 = points[i], points[i + 1]
			local L = (p1 - p0).Magnitude
			parts[i].Size = Vector3.new(width * (1 - a * 0.5), width * (1 - a * 0.5), L + width)
			parts[i].CFrame = CFrame.lookAt((p0 + p1) / 2, p1)
			parts[i].Transparency = math.min(1, flicker + a ^ 2)
		end
	end)
end

-- Kagune eruption ----------------------------------------------------------------------------------------
function VFX.Eruption(position: Vector3, radius: number, color: Color3)
	local g = VFX.Ground(position)
	local up = Vector3.yAxis
	-- cracked ground disc with glowing seams
	local disc = newPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Slate, Color = C.Scorch, Size = Vector3.new(0.1, radius * 1.4, radius * 1.4), CFrame = CFrame.new(g + up * 0.04) * CFrame.Angles(0, 0, math.pi / 2) })
	local seams = {}
	for i = 1, 6 do
		local angle = (i / 6) * math.pi * 2 + rand(-0.3, 0.3)
		local len = radius * rand(0.7, 1.1)
		local seam = newPart({ Color = color, Size = Vector3.new(0.18, 0.08, len), CFrame = CFrame.new(g + up * 0.08) * CFrame.Angles(0, angle, 0) * CFrame.new(0, 0, -len / 2) })
		table.insert(seams, seam)
		tween(seam, 1.2, { Color = C.Scorch }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end
	-- rock spikes punching up and tilting outward
	local spikes = {}
	for i = 1, 7 do
		local angle = (i / 7) * math.pi * 2 + rand(-0.2, 0.2)
		local h = radius * rand(0.5, 0.9)
		local base = CFrame.new(g) * CFrame.Angles(0, angle, 0) * CFrame.new(0, 0, -radius * rand(0.25, 0.5))
		local final = base * CFrame.Angles(math.rad(-rand(20, 35)), 0, 0) * CFrame.new(0, h / 2 - 0.3, 0)
		local spike = newPart({ Material = Enum.Material.Slate, Color = C.Rock:Lerp(C.Scorch, rand(0, 0.5)), Size = Vector3.new(radius * 0.22, h, radius * 0.22), CFrame = final - up * h })
		tween(spike, 0.1, { CFrame = final }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		table.insert(spikes, spike)
	end
	-- the kagune itself shoots up out of the ground and falls back in
	local top = g + up * radius * 2.6
	VFX.Tendril(function()
		return g - up * 0.5
	end, function()
		return top
	end, { Duration = 0.55, Grow = 0.08, Retract = 0.25, Width = radius * 0.26, Arc = 0.5, Wobble = 0.6, Color = color })
	VFX.Flare(g + up, Color3.new(1, 1, 1), radius * 0.5, 0.15)
	VFX.Ring(CFrame.new(g + up * 0.15), color, radius * 0.3, radius * 1.6, 0.4, 0.9, 0.3)
	VFX.Smoke(g + up * 0.4, radius * 0.6, 10)
	VFX.Debris(g + up, 6, C.Rock, radius * 4)
	task.delay(1.6, function()
		for _, spike in ipairs(spikes) do
			if spike.Parent then
				tween(spike, 0.7, { CFrame = spike.CFrame - up * spike.Size.Y, Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			end
		end
		tween(disc, 0.8, { Transparency = 1 })
		for _, seam in ipairs(seams) do
			tween(seam, 0.8, { Transparency = 1 })
		end
		task.delay(0.9, function()
			disc:Destroy()
			for _, x in ipairs(spikes) do
				x:Destroy()
			end
			for _, x in ipairs(seams) do
				x:Destroy()
			end
		end)
	end)
end

-- Hanging slash -----------------------------------------------------------------------------------------
function VFX.HangingSlash(cframe: CFrame, radius: number, color: Color3, holdTime: number, sweepDeg: number?)
	local n = 16
	local sweep = math.rad(sweepDeg or 150)
	local parts = {}
	for i = 1, n do
		parts[i] = newPart({ Color = i > n * 0.3 and i < n * 0.7 and Color3.new(1, 1, 1) or color, Transparency = 1, Size = Vector3.one * 0.1 })
	end
	local total = holdTime + 0.35
	VFX.Animate(total, function(a)
		local t = a * total
		local reveal = math.clamp(t / 0.07, 0, 1)
		local det = math.clamp((t - holdTime) / 0.35, 0, 1)
		for i, p in ipairs(parts) do
			local u = (i - 1) / (n - 1)
			if u <= reveal then
				local angle = -sweep / 2 + sweep * u
				local w = (0.55 * math.sin(math.pi * u) + 0.05) * (1 + det * 2.5)
				local r = radius * (1 + det * 0.5)
				p.Size = Vector3.new(r * sweep / n * 1.25, w, 0.12)
				p.CFrame = cframe * CFrame.Angles(0, 0, angle) * CFrame.new(0, r, 0)
				-- while hanging it pulses; on detonation it swells and fades
				local pulse = t < holdTime and 0.15 * (0.5 + 0.5 * math.sin(t * 40)) or 0
				p.Transparency = math.clamp(pulse + det ^ 0.8, 0, 1)
			else
				p.Transparency = 1
			end
		end
		if a >= 1 then
			for _, p in ipairs(parts) do
				p:Destroy()
			end
		end
	end)
	task.delay(holdTime, function()
		local c = cframe.Position
		VFX.Flare(c, color, radius * 0.9, 0.2)
		VFX.Sparks(c, color, 18, 28, 0.6)
		VFX.FacingRing(c, cframe.LookVector, Color3.new(1, 1, 1), radius * 0.4, radius * 1.8, 0.3, 0.6)
	end)
end

-- Cone wave ---------------------------------------------------------------------------------------------
function VFX.ConeWave(origin: Vector3, direction: Vector3, range: number, halfAngleDeg: number, color: Color3, duration: number)
	local look = Vector3.new(direction.X, 0, direction.Z)
	look = look.Magnitude > 0.01 and look.Unit or Vector3.new(0, 0, -1)
	local base = CFrame.lookAt(origin, origin + look)
	local n = 14
	local half = math.rad(halfAngleDeg)
	local parts = {}
	for i = 1, n do
		parts[i] = newPart({ Color = color, Material = Enum.Material.ForceField, Transparency = 1, Size = Vector3.one * 0.1 })
	end
	VFX.Animate(duration, function(a)
		local r = 2 + (range - 2) * (1 - (1 - a) ^ 2)
		local height = 2.2 + 3.5 * a
		for i, p in ipairs(parts) do
			local u = (i - 0.5) / n
			local angle = -half + 2 * half * u
			local seg = 2 * half * r / n * 1.15
			p.Size = Vector3.new(seg, height, 0.4)
			p.CFrame = base * CFrame.Angles(0, -angle, 0) * CFrame.new(0, 0, -r)
			p.Transparency = 0.15 + 0.85 * a
		end
		if a >= 1 then
			for _, p in ipairs(parts) do
				p:Destroy()
			end
		end
	end)
end

-- Cocoon ------------------------------------------------------------------------------------------------
function VFX.Cocoon(getCenter: () -> Vector3?, color: Color3, duration: number, radius: number)
	local strands, perStrand = 6, 10
	local parts = {}
	for s_ = 1, strands do
		parts[s_] = {}
		for k = 1, perStrand do
			parts[s_][k] = {
				Flesh = newPart({ Material = Enum.Material.SmoothPlastic, Color = C.Flesh, Transparency = 1, Size = Vector3.one * 0.1 }),
				Spine = newPart({ Color = color, Transparency = 1, Size = Vector3.one * 0.1 }),
			}
		end
	end
	VFX.Animate(duration, function(a)
		local c = getCenter()
		local t = a * duration
		local wrap = math.clamp(t / 0.6, 0, 1)
		local open = math.clamp((duration - t) / 0.25, 0, 1)
		local r = radius * (1.8 - 0.8 * (1 - (1 - wrap) ^ 3))
		for s_ = 1, strands do
			local prev = nil
			for k = 1, perStrand + 1 do
				local u = (k - 1) / perStrand
				local angle = (s_ / strands) * math.pi * 2 + u * math.pi * 1.6 * wrap + t * 1.5
				local y = (u - 0.5) * radius * 2.6
				local rr = r * math.sin(math.pi * (0.15 + 0.7 * u)) * open
				local p = c and (c + Vector3.new(math.cos(angle) * rr, y, math.sin(angle) * rr)) or nil
				if prev and p and k - 1 <= perStrand * wrap + 0.01 then
					local seg = parts[s_][k - 1]
					local L = (p - prev).Magnitude
					seg.Flesh.Size = Vector3.new(0.55, 0.55, L + 0.2)
					seg.Flesh.CFrame = CFrame.lookAt((prev + p) / 2, p)
					seg.Flesh.Transparency = 1 - open
					seg.Spine.Size = Vector3.new(0.2, 0.62, L * 0.6)
					seg.Spine.CFrame = seg.Flesh.CFrame
					seg.Spine.Transparency = 1 - open
				elseif k > 1 then
					parts[s_][k - 1].Flesh.Transparency = 1
					parts[s_][k - 1].Spine.Transparency = 1
				end
				prev = p
			end
		end
		if a >= 1 then
			for s_ = 1, strands do
				for k = 1, perStrand do
					parts[s_][k].Flesh:Destroy()
					parts[s_][k].Spine:Destroy()
				end
			end
		end
	end)
end

-- Sky sigil ---------------------------------------------------------------------------------------------
function VFX.Sigil(center: Vector3, radius: number, color: Color3, duration: number)
	local lines = {}
	local function add(a: number, b: number, r: number)
		table.insert(lines, { A = a, B = b, R = r, Part = newPart({ Color = color, Transparency = 1, Size = Vector3.one * 0.1 }) })
	end
	for i = 0, 2 do -- two triangles = hexagram
		add(i * 2 * math.pi / 3, (i + 1) * 2 * math.pi / 3, radius)
		add(math.pi / 3 + i * 2 * math.pi / 3, math.pi / 3 + (i + 1) * 2 * math.pi / 3, radius)
	end
	for i = 0, 23 do -- outer ring and inner ring as chords
		add(i * math.pi / 12, (i + 1) * math.pi / 12, radius * 1.12)
		if i % 2 == 0 then
			add(i * math.pi / 12, (i + 2) * math.pi / 12, radius * 0.55)
		end
	end
	local nodes = {}
	for i = 0, 5 do
		table.insert(nodes, { A = i * math.pi / 3, Part = newPart({ Color = C.White, Material = Enum.Material.Glass, Transparency = 1, Size = Vector3.new(1.2, 2.4, 1.2) }) })
	end
	VFX.Animate(duration, function(a)
		local t = a * duration
		local fade = math.min(math.clamp(t / 0.35, 0, 1), math.clamp((duration - t) / 0.4, 0, 1))
		local spin = t * 0.9
		for _, l in ipairs(lines) do
			local p0 = center + Vector3.new(math.cos(l.A + spin) * l.R, 0, math.sin(l.A + spin) * l.R)
			local p1 = center + Vector3.new(math.cos(l.B + spin) * l.R, 0, math.sin(l.B + spin) * l.R)
			l.Part.Size = Vector3.new(0.35, 0.2, (p1 - p0).Magnitude + 0.3)
			l.Part.CFrame = CFrame.lookAt((p0 + p1) / 2, p1)
			l.Part.Transparency = 1 - fade * 0.9
		end
		for _, node in ipairs(nodes) do
			local p = center + Vector3.new(math.cos(node.A + spin) * radius, -0.6, math.sin(node.A + spin) * radius)
			node.Part.CFrame = CFrame.new(p) * CFrame.Angles(0, t * 3, math.rad(15))
			node.Part.Transparency = 1 - fade * 0.6
		end
		if a >= 1 then
			for _, l in ipairs(lines) do
				l.Part:Destroy()
			end
			for _, node in ipairs(nodes) do
				node.Part:Destroy()
			end
		end
	end)
end

-- Crystal shell -----------------------------------------------------------------------------------------
function VFX.CrystalShell(getCenter: () -> Vector3?, radius: number, color: Color3, growTime: number)
	local plates = {}
	local golden = math.pi * (3 - math.sqrt(5))
	local count = 26
	for i = 0, count - 1 do
		local y = 1 - (i / (count - 1)) * 2
		local r = math.sqrt(1 - y * y)
		local th = golden * i
		local dir = Vector3.new(math.cos(th) * r, y * 1.25, math.sin(th) * r).Unit
		table.insert(plates, {
			Dir = dir,
			Delay = rand(0, growTime * 0.5),
			Part = newPart({ Color = i % 3 == 0 and Color3.new(1, 1, 1) or color, Material = i % 2 == 0 and Enum.Material.Glass or Enum.Material.Neon, Transparency = 1, Size = Vector3.one * 0.1 }),
		})
	end
	local shattered = false
	local connection = VFX.Animate(growTime + 5, function(a)
		if shattered then
			return
		end
		local t = a * (growTime + 5)
		local c = getCenter()
		if not c then
			return
		end
		for _, plate in ipairs(plates) do
			local k = math.clamp((t - plate.Delay) / (growTime * 0.5), 0, 1)
			local size = 1.6 * (1 - (1 - k) ^ 3)
			local pos = c + plate.Dir * radius
			plate.Part.Size = Vector3.new(size, size * 1.4, 0.25)
			plate.Part.CFrame = CFrame.lookAt(pos, pos + plate.Dir) * CFrame.Angles(0, 0, rand(-0.05, 0.05))
			plate.Part.Transparency = k > 0 and (plate.Part.Material == Enum.Material.Glass and 0.35 or 0.05) or 1
		end
	end)
	local handle = {}
	function handle.Shatter()
		if shattered then
			return
		end
		shattered = true
		connection:Disconnect()
		for _, plate in ipairs(plates) do
			local part = plate.Part
			local start = part.CFrame
			local speed = rand(22, 40)
			local spinAxis = Vector3.new(rand(-1, 1), rand(-1, 1), rand(-1, 1))
			VFX.Animate(0.6, function(a)
				part.CFrame = (start + plate.Dir * speed * (1 - (1 - a) ^ 2) * 0.6) * CFrame.fromAxisAngle(spinAxis.Magnitude > 0 and spinAxis.Unit or Vector3.yAxis, a * 6)
				part.Transparency = a
				if a >= 1 then
					part:Destroy()
				end
			end)
		end
	end
	return handle
end


-- Power streaks (elongated sparks read as speed/power; round sparks read as magic) ------------------------
function VFX.Streaks(position: Vector3, color: Color3, count: number, speed: number)
	emitter(position, {
		Texture = TEXTURE.Spark,
		Color = ColorSequence.new(Color3.new(1, 1, 1), color),
		LightEmission = 1,
		LightInfluence = 0,
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Size = seq(0, 0.35, 1, 0.05),
		Squash = seq(0, -2.5, 0.6, -1.2, 1, 0), -- stretched along the velocity, relaxing to a dot
		Transparency = seq(0, 0, 0.7, 0.2, 1, 1),
		Lifetime = NumberRange.new(0.25, 0.5),
		Speed = NumberRange.new(speed * 0.6, speed),
		SpreadAngle = Vector2.new(180, 180),
		Drag = 5,
		Acceleration = Vector3.new(0, -30, 0),
	}, count, 1.5)
end

-- Lingering motes (the "upward, floating" particle group that sells importance after an impact) --------
function VFX.Motes(position: Vector3, color: Color3, count: number, radius: number, life: number?)
	emitter(position, {
		Texture = TEXTURE.Spark,
		Color = ColorSequence.new(color, Color3.new(1, 1, 1)),
		LightEmission = 1,
		Size = seq(0, 0, 0.15, 0.35, 1, 0),
		Transparency = seq(0, 1, 0.15, 0.1, 1, 1),
		Lifetime = NumberRange.new((life or 2.5) * 0.6, life or 2.5),
		Speed = NumberRange.new(0.5, 2),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, 2.2, 0),
		Drag = 1,
		Shape = Enum.ParticleEmitterShape.Sphere,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		RotSpeed = NumberRange.new(-90, 90),
	}, count, (life or 2.5) + 1, radius * 2)
end

-- Anticipation glint -------------------------------------------------------------------------------------
function VFX.Glint(position: Vector3, color: Color3, size: number?)
	size = size or 3
	local camera = workspace.CurrentCamera
	local facing = camera and CFrame.lookAt(position, camera.CFrame.Position) or CFrame.new(position)
	local long = newPart({ Color = Color3.new(1, 1, 1), Size = Vector3.new(0.12, size, 0.05), CFrame = facing })
	local wide = newPart({ Color = color, Size = Vector3.new(size * 0.7, 0.1, 0.05), CFrame = facing })
	local core = newPart({ Shape = Enum.PartType.Ball, Color = Color3.new(1, 1, 1), Size = Vector3.one * size * 0.18, CFrame = facing })
	VFX.Animate(0.22, function(a)
		local k = a < 0.35 and a / 0.35 or 1 - (a - 0.35) / 0.65 -- pop in, fade out
		local spin = CFrame.Angles(0, 0, a * 1.2)
		long.Size = Vector3.new(0.12 * k + 0.02, size * k + 0.05, 0.05)
		wide.Size = Vector3.new(size * 0.7 * k + 0.05, 0.1 * k + 0.02, 0.05)
		long.CFrame, wide.CFrame = facing * spin, facing * spin
		core.Size = Vector3.one * (size * 0.18 * k + 0.02)
		if a >= 1 then
			long:Destroy()
			wide:Destroy()
			core:Destroy()
		end
	end)
end

-- Glowing eye streak ---------------------------------------------------------------------------------------
function VFX.EyeTrail(character: Model?, color: Color3, duration: number)
	local head = character and character:FindFirstChild("Head") :: BasePart?
	if not head then
		return
	end
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Name, a1.Name = "AKEye0", "AKEye1"
	a0.Position = Vector3.new(-0.22, 0.14, -0.62) -- the left eye (Kaneki's kakugan side)
	a1.Position = Vector3.new(-0.22, 0.06, -0.62)
	a0.Parent, a1.Parent = head, head
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a0, a1
	trail.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
	trail.LightEmission = 1
	trail.Lifetime = 0.22
	trail.MinLength = 0.02
	trail.FaceCamera = true
	trail.WidthScale = seq(0, 1, 1, 0)
	trail.Transparency = seq(0, 0, 1, 1)
	trail.Parent = head
	task.delay(duration, function()
		trail.Enabled = false
		Debris:AddItem(trail, 0.3)
		Debris:AddItem(a0, 0.3)
		Debris:AddItem(a1, 0.3)
	end)
end

-- Shedding crystal feathers ----------------------------------------------------------------------------------
function VFX.Feathers(getOrigin: () -> Vector3?, color: Color3, duration: number, rate: number?)
	local interval = 1 / (rate or 10)
	local elapsed = 0
	local connection
	connection = RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed > duration then
			connection:Disconnect()
			return
		end
		if math.random() > dt / interval then
			return
		end
		local o = getOrigin()
		if not o then
			return
		end
		local start = o + Vector3.new(rand(-2.5, 2.5), rand(0, 2), rand(-1, 2))
		local feather = newPart({ Color = math.random() < 0.3 and Color3.new(1, 1, 1) or color, Size = Vector3.new(0.12, 0.05, 0.9), CFrame = CFrame.new(start) * CFrame.Angles(rand(0, 6), rand(0, 6), 0) })
		local phase = rand(0, 6)
		VFX.Animate(1.6, function(a)
			local t = a * 1.6
			feather.CFrame = CFrame.new(start + Vector3.new(math.sin(t * 4 + phase) * 0.8, -t * 2.2, math.cos(t * 3 + phase) * 0.5)) * CFrame.Angles(t * 2 + phase, t * 3, math.sin(t * 5) * 0.6)
			feather.Transparency = a ^ 2
			if a >= 1 then
				feather:Destroy()
			end
		end)
	end)
end

return VFX

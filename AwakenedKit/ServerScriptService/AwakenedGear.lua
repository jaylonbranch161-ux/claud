--[[
	AwakenedGear   (ServerScriptService > AwakenedGear)   -- ModuleScript, server only

	Builds the awakened gear out of parts and attaches it to the player's OWN avatar with Motor6D
	joints (their Roblox avatar is never replaced). Built on the server so every player sees it.
	Each joint gets WiggleAmp / WiggleSpeed / WigglePhase attributes; PosePlayer on every client makes
	the kagune segments and wing feathers sway, so the gear looks alive.

	  AwakenedGear.Attach(character, "Kakuja" | "Yukoku")
	  AwakenedGear.Remove(character)
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("AwakenedKit"):WaitForChild("Config"))
local C = Config.Colors

local Gear = {}

local function newPart(model: Model, name: string, size: Vector3, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

-- Motor6D from part0 to part1. part1's pivot sits at C0; C1 offsets the part from that pivot.
local function joint(part0: BasePart, part1: BasePart, c0: CFrame, c1: CFrame?, wiggle: number?, speed: number?, phase: number?): Motor6D
	part1.CFrame = part0.CFrame * c0 * (c1 or CFrame.new()):Inverse()
	local m = Instance.new("Motor6D")
	m.Name = "GearJoint"
	m.Part0 = part0
	m.Part1 = part1
	m.C0 = c0
	m.C1 = c1 or CFrame.new()
	m:SetAttribute("GearJoint", true)
	if wiggle and wiggle > 0 then
		m:SetAttribute("WiggleAmp", wiggle)
		m:SetAttribute("WiggleSpeed", speed or 2)
		m:SetAttribute("WigglePhase", phase or 0)
	end
	m.Parent = part1
	return m
end

-- Fixed decoration welded to a gear part.
local function weld(part0: BasePart, part1: BasePart, offset: CFrame)
	part1.CFrame = part0.CFrame * offset
	local w = Instance.new("Weld")
	w.Part0 = part0
	w.Part1 = part1
	w.C0 = offset
	w.Parent = part1
end

local function torsoOf(character: Model): BasePart?
	return (character:FindFirstChild("Torso") or character:FindFirstChild("UpperTorso")) :: BasePart?
end

-- KAKUJA -------------------------------------------------------------------------------------------------
local function buildHalfKakujaMask(model: Model, head: BasePart)
	local plate = newPart(model, "KakujaMask", Vector3.new(0.62, 1.15, 0.14), Color3.fromRGB(18, 16, 20))
	joint(head, plate, CFrame.new(-0.3, 0.02, -0.6))
	for i = 0, 4 do
		local tooth = newPart(model, "Tooth", Vector3.new(0.08, 0.18, 0.06), Color3.fromRGB(238, 236, 228))
		weld(plate, tooth, CFrame.new(-0.22 + i * 0.11, -0.42, -0.08))
	end
	local eye = newPart(model, "KakuganEye", Vector3.new(0.22, 0.1, 0.06), C.Kakuja, Enum.Material.Neon)
	weld(plate, eye, CFrame.new(0.02, 0.18, -0.08))
	for i = 0, 2 do
		local vein = newPart(model, "Vein", Vector3.new(0.04, 0.38, 0.05), C.Kakuja, Enum.Material.Neon)
		weld(plate, vein, CFrame.new(-0.18 + i * 0.12, 0.05, -0.08) * CFrame.Angles(0, 0, math.rad(15 - i * 12)))
	end
	for i = 0, 2 do
		local horn = newPart(model, "Spike", Vector3.new(0.1, 0.42, 0.1), Color3.fromRGB(18, 16, 20))
		weld(plate, horn, CFrame.new(-0.25 + i * 0.12, 0.62, 0.02) * CFrame.Angles(0, 0, math.rad(20 - i * 10)))
	end
end

local function buildCentipede(model: Model, torso: BasePart)
	local SEGMENTS, LENGTH = 9, 1.35
	for k = 1, 4 do
		local side = (k % 2 == 1) and -1 or 1
		local tier = k <= 2 and 0 or 1
		local yaw = side * math.rad(28 + tier * 22)
		local pitch = math.rad(55 + tier * 12)
		local prev: BasePart = torso
		for i = 1, SEGMENTS do
			local scale = 1 - 0.55 * (i - 1) / SEGMENTS
			local seg = newPart(model, "KaguneSegment", Vector3.new(0.85 * scale, 0.75 * scale, LENGTH), Color3.fromRGB(40, 8, 14))
			local c0
			if i == 1 then
				-- out of the lower back, pointing backward, up and out to the side
				c0 = CFrame.new(side * 0.35, -0.55 + tier * 0.35, 0.5) * CFrame.Angles(0, math.pi + yaw, 0) * CFrame.Angles(pitch, 0, 0)
			else
				c0 = CFrame.new(0, 0, -LENGTH / 2) * CFrame.Angles(math.rad(-16), side * math.rad(4), 0)
			end
			joint(prev, seg, c0, CFrame.new(0, 0, LENGTH / 2), 0.05 + 0.012 * i, 2.2 + k * 0.2, k * 1.3 + i * 0.55)
			-- glowing centipede band + spine plate
			local band = newPart(model, "KaguneBand", Vector3.new(0.9 * scale, 0.12, 0.22), C.Kakuja, Enum.Material.Neon)
			weld(seg, band, CFrame.new(0, 0.4 * scale, 0))
			local leg = newPart(model, "KaguneLeg", Vector3.new(1.5 * scale, 0.08, 0.1), C.Kakuja, Enum.Material.Neon)
			weld(seg, leg, CFrame.new(0, -0.1, 0.25))
			prev = seg
		end
		local tip = newPart(model, "KaguneTip", Vector3.new(0.18, 0.18, 1.6), C.Kakuja, Enum.Material.Neon)
		joint(prev, tip, CFrame.new(0, 0, -LENGTH / 2), CFrame.new(0, 0, 0.8), 0.08, 3, k)
	end
end

-- YUKOKU -------------------------------------------------------------------------------------------------
local function buildRabbitMask(model: Model, head: BasePart)
	local plate = newPart(model, "RabbitMask", Vector3.new(1.15, 1.1, 0.14), Color3.fromRGB(238, 238, 240))
	joint(head, plate, CFrame.new(0, 0, -0.62))
	for _, side in ipairs({ -1, 1 }) do
		local eye = newPart(model, "EyeSlit", Vector3.new(0.3, 0.09, 0.05), Color3.fromRGB(10, 10, 14))
		weld(plate, eye, CFrame.new(side * 0.25, 0.15, -0.08) * CFrame.Angles(0, 0, math.rad(side * 12)))
		local ear = newPart(model, "RabbitEar", Vector3.new(0.22, 1.5, 0.12), Color3.fromRGB(238, 238, 240))
		joint(head, ear, CFrame.new(side * 0.32, 1.2, 0.05) * CFrame.Angles(math.rad(-10), 0, math.rad(-side * 10)), nil, 0.05, 2.5, side)
		local inner = newPart(model, "EarGlow", Vector3.new(0.08, 1.2, 0.05), C.Yukoku, Enum.Material.Neon)
		weld(ear, inner, CFrame.new(0, 0, -0.07))
	end
	for i = 0, 5 do
		local stitch = newPart(model, "Stitch", Vector3.new(0.03, 0.18, 0.05), Color3.fromRGB(10, 10, 14))
		weld(plate, stitch, CFrame.new(-0.28 + i * 0.11, -0.3, -0.08))
	end
end

local function buildWings(model: Model, torso: BasePart)
	local light = Instance.new("PointLight")
	light.Name = "AwakenedLight"
	light.Color = C.YukokuHot
	light.Brightness = 3
	light.Range = 14
	light.Parent = torso
	for _, side in ipairs({ -1, 1 }) do
		for i = 0, 5 do
			local frac = i / 5
			local angle = math.rad(18 + frac * 92) -- from nearly straight up to slightly down
			local direction = Vector3.new(side * math.sin(angle), math.cos(angle), 0.45).Unit
			local length = 5.6 * (1 - 0.32 * frac)
			local origin = Vector3.new(side * 0.35, 0.5 - frac * 0.25, 0.55)
			local c0 = CFrame.lookAt(origin, origin + direction)
			local color = C.Yukoku:Lerp(C.YukokuHot, frac)
			local feather = newPart(model, "YukokuFeather", Vector3.new(0.55, 0.12, length), color, Enum.Material.Neon)
			joint(torso, feather, c0, CFrame.new(0, 0, length / 2), 0.06, 3.2, side * 0.6 + frac * 1.2)
			local core = newPart(model, "FeatherCore", Vector3.new(0.14, 0.16, length * 0.9), C.White, Enum.Material.Neon)
			weld(feather, core, CFrame.new(0, 0.02, 0))
			local glass = newPart(model, "FeatherCrystal", Vector3.new(0.75, 0.2, length * 0.75), C.White, Enum.Material.Glass)
			glass.Transparency = 0.55
			weld(feather, glass, CFrame.new(0, 0, length * 0.08))
			if i % 2 == 0 then
				local fire = Instance.new("ParticleEmitter")
				fire.Texture = "rbxasset://textures/particles/fire_main.dds"
				fire.Color = ColorSequence.new(Color3.fromRGB(255, 240, 170), C.YukokuHot)
				fire.LightEmission = 1
				fire.Size = NumberSequence.new(0.8, 0)
				fire.Transparency = NumberSequence.new(0.2, 1)
				fire.Lifetime = NumberRange.new(0.3, 0.6)
				fire.Speed = NumberRange.new(1, 3)
				fire.Rate = 14
				fire.Parent = feather
			end
		end
	end
end

-- API ----------------------------------------------------------------------------------------------------
function Gear.Remove(character: Model)
	local old = character:FindFirstChild("AwakenedGear")
	if old then
		old:Destroy()
	end
	local torso = torsoOf(character)
	local light = torso and torso:FindFirstChild("AwakenedLight")
	if light then
		light:Destroy()
	end
end

function Gear.Attach(character: Model, kind: string)
	Gear.Remove(character)
	local torso = torsoOf(character)
	local head = character:FindFirstChild("Head") :: BasePart?
	if not torso or not head then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = "AwakenedGear"
	if kind == "Kakuja" then
		buildHalfKakujaMask(model, head)
		buildCentipede(model, torso)
	elseif kind == "Yukoku" then
		buildRabbitMask(model, head)
		buildWings(model, torso)
	end
	model.Parent = character
	CollectionService:AddTag(model, "AwakenedGear")
	return model
end

return Gear

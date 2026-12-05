--[[
	CameraFX   (ReplicatedStorage > AwakenedKit > CameraFX)   -- ModuleScript, used by the client

	Everything that happens to the local player's screen:
	  CameraFX.Shake(amount)                 trauma-based shake (0..1), stacks and decays smoothly
	  CameraFX.ShakeAt(position, amount, range)   same, fading with distance from your camera
	  CameraFX.Punch(degrees)                instant FOV kick that springs back (negative = zoom in)
	  CameraFX.Zoom(degrees, inTime, hold, outTime)   smooth FOV zoom-out/in envelope (awakenings, dashes)
	  CameraFX.Flash(position?)              0.06 s black-and-white high-contrast anime flash
	  CameraFX.Tint(color, strength, inTime, hold, outTime)   colour wash (red roar, eclipse darkness)
	  CameraFX.SpeedLines(duration, color?, intensity?)   anime speed lines rushing to the screen centre
	  CameraFX.Bloom(intensity, inTime, outTime)   glow pulse on neon

	Shake and FOV are applied on top of whatever the camera is doing (normal camera or a cinematic),
	in a RenderStep bound just after the camera scripts.
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(script.Parent:WaitForChild("Config"))

local player = Players.LocalPlayer
local CameraFX = {}

local trauma = 0
local kick = 0
local envelopes = {}
local fovBase = 70
local lastWritten = -1

function CameraFX.Shake(amount: number)
	trauma = math.clamp(trauma + amount, 0, 1)
end

local function focusPosition(): Vector3
	local camera = workspace.CurrentCamera
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root then
		return root.Position
	end
	return camera and camera.Focus.Position or Vector3.zero
end

function CameraFX.ShakeAt(position: Vector3, amount: number, range: number?)
	range = range or 60
	local d = (focusPosition() - position).Magnitude
	local falloff = math.clamp(1 - d / range, 0, 1)
	if falloff > 0 then
		CameraFX.Shake(amount * falloff)
	end
end

function CameraFX.Punch(degrees: number)
	kick += degrees
end

function CameraFX.PunchAt(position: Vector3, degrees: number, range: number?)
	range = range or 50
	local d = (focusPosition() - position).Magnitude
	local falloff = math.clamp(1 - d / range, 0, 1)
	if falloff > 0 then
		kick += degrees * falloff
	end
end

function CameraFX.Zoom(degrees: number, inTime: number, hold: number, outTime: number)
	table.insert(envelopes, { Degrees = degrees, In = math.max(inTime, 0.001), Hold = hold, Out = math.max(outTime, 0.001), Start = os.clock() })
end

-- Flash -------------------------------------------------------------------------------------------
local flash = Lighting:FindFirstChild("AwakenedFlash") or Instance.new("ColorCorrectionEffect")
flash.Name = "AwakenedFlash"
flash.Enabled = false
flash.Parent = Lighting

local lastFlash = -math.huge

function CameraFX.Flash(position: Vector3?)
	if player:GetAttribute("ReduceFlashing") then
		return
	end
	if position and (focusPosition() - position).Magnitude > Config.Flash.Range then
		return
	end
	local now = os.clock()
	if now - lastFlash < Config.Flash.MinGap then
		return
	end
	lastFlash = now

	local half = Config.Flash.Duration / 2
	flash.TintColor = Color3.new(1, 1, 1)
	flash.Saturation = -1
	flash.Contrast = 1
	flash.Brightness = 0.45 -- first half: blown-out white
	flash.Enabled = true

	local phase, phaseStart, frames = 1, now, 0
	local connection
	connection = RunService.RenderStepped:Connect(function()
		frames += 1
		local elapsed = os.clock() - phaseStart
		if elapsed < half or frames < 1 then
			return
		end
		if phase == 1 then
			phase, phaseStart, frames = 2, os.clock(), 0
			flash.Brightness = -0.35 -- second half: crushed black
		else
			flash.Enabled = false
			connection:Disconnect()
		end
	end)
end

-- Tint --------------------------------------------------------------------------------------------
local tint = Lighting:FindFirstChild("AwakenedTint") or Instance.new("ColorCorrectionEffect")
tint.Name = "AwakenedTint"
tint.Enabled = true
tint.TintColor = Color3.new(1, 1, 1)
tint.Parent = Lighting

local tintToken = 0
function CameraFX.Tint(color: Color3, strength: number, inTime: number, hold: number, outTime: number, darken: number?)
	tintToken += 1
	local token = tintToken
	local target = Color3.new(1, 1, 1):Lerp(color, strength)
	TweenService:Create(tint, TweenInfo.new(inTime, Enum.EasingStyle.Quad), {
		TintColor = target,
		Brightness = -(darken or 0),
		Contrast = 0.15 * strength,
	}):Play()
	task.delay(inTime + hold, function()
		if token ~= tintToken then
			return
		end
		TweenService:Create(tint, TweenInfo.new(outTime, Enum.EasingStyle.Quad), {
			TintColor = Color3.new(1, 1, 1),
			Brightness = 0,
			Contrast = 0,
		}):Play()
	end)
end

-- Speed lines ----------------------------------------------------------------------------------------
local linesGui = Instance.new("ScreenGui")
linesGui.Name = "AwakenedSpeedLines"
linesGui.IgnoreGuiInset = true
linesGui.ResetOnSpawn = false
linesGui.DisplayOrder = 5
linesGui.Parent = player:WaitForChild("PlayerGui")

function CameraFX.SpeedLines(duration: number, color: Color3?, intensity: number?)
	if player:GetAttribute("ReduceFlashing") then
		return
	end
	local count = math.floor(46 * (intensity or 1))
	local lines = {}
	for i = 1, count do
		local angle = (i / count) * math.pi * 2 + math.random() * 0.12
		local line = Instance.new("Frame")
		line.AnchorPoint = Vector2.new(0, 0.5)
		line.BorderSizePixel = 0
		line.BackgroundColor3 = color or Color3.new(1, 1, 1)
		line.BackgroundTransparency = 1
		line.Size = UDim2.new(0.25 + math.random() * 0.3, 0, 0, math.random(2, 6))
		line.Rotation = math.deg(angle)
		line.Parent = linesGui
		lines[i] = { Frame = line, Angle = angle, Radius = 0.42 + math.random() * 0.2, Speed = 0.2 + math.random() * 0.25 }
	end
	local start = os.clock()
	local connection
	connection = RunService.RenderStepped:Connect(function()
		local a = (os.clock() - start) / duration
		if a >= 1 then
			connection:Disconnect()
			for _, l in ipairs(lines) do
				l.Frame:Destroy()
			end
			return
		end
		local fade = a < 0.15 and a / 0.15 or 1 - (a - 0.15) / 0.85
		for _, l in ipairs(lines) do
			local r = l.Radius - l.Speed * a
			l.Frame.Position = UDim2.fromScale(0.5 + math.cos(l.Angle) * r * 0.75, 0.5 + math.sin(l.Angle) * r)
			l.Frame.BackgroundTransparency = 1 - 0.75 * fade
		end
	end)
end

-- Bloom -------------------------------------------------------------------------------------------
local bloom = Lighting:FindFirstChild("AwakenedBloom") or Instance.new("BloomEffect")
bloom.Name = "AwakenedBloom"
bloom.Intensity = 0.4
bloom.Size = 28
bloom.Threshold = 1.5
bloom.Parent = Lighting
local bloomToken = 0

function CameraFX.Bloom(intensity: number, inTime: number, outTime: number)
	bloomToken += 1
	local token = bloomToken
	TweenService:Create(bloom, TweenInfo.new(inTime, Enum.EasingStyle.Quad), { Intensity = intensity, Threshold = 0.9 }):Play()
	task.delay(inTime, function()
		if token == bloomToken then
			TweenService:Create(bloom, TweenInfo.new(outTime, Enum.EasingStyle.Quad), { Intensity = 0.4, Threshold = 1.5 }):Play()
		end
	end)
end

-- Per-frame application ------------------------------------------------------------------------------
RunService:BindToRenderStep("AwakenedCameraFX", Enum.RenderPriority.Camera.Value + 5, function(dt)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end

	-- FOV: work out the "real" FOV other scripts want, then add our offset on top.
	local fov = camera.FieldOfView
	if math.abs(fov - lastWritten) > 1e-3 then
		fovBase = fov
	end
	local offset = kick
	local now = os.clock()
	for i = #envelopes, 1, -1 do
		local e = envelopes[i]
		local t = now - e.Start
		local k
		if t < e.In then
			k = TweenService:GetValue(t / e.In, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		elseif t < e.In + e.Hold then
			k = 1
		elseif t < e.In + e.Hold + e.Out then
			k = 1 - TweenService:GetValue((t - e.In - e.Hold) / e.Out, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		else
			table.remove(envelopes, i)
			k = 0
		end
		offset += e.Degrees * k
	end
	kick *= math.exp(-dt * 9)
	if math.abs(kick) < 0.01 then
		kick = 0
	end
	lastWritten = math.clamp(fovBase + offset, 5, 120)
	camera.FieldOfView = lastWritten

	-- Shake: Perlin noise scaled by trauma squared (small hits wobble, big hits rattle).
	if trauma > 0 then
		local s = trauma * trauma
		local n = now * 26
		local rx = math.noise(n, 1.7) * s * 0.07
		local ry = math.noise(n, 9.1) * s * 0.07
		local rz = math.noise(n, 4.3) * s * 0.09
		local offsetPos = Vector3.new(math.noise(n, 2.2), math.noise(n, 5.5), 0) * s * 0.7
		camera.CFrame = camera.CFrame * CFrame.new(offsetPos) * CFrame.Angles(rx, ry, rz)
		trauma = math.max(0, trauma - dt * 1.5)
	end
end)

return CameraFX

--[[
	AwakenedClient   (StarterPlayer > StarterPlayerScripts > AwakenedClient)   -- LocalScript

	  · reads your keys (G awaken, 1-4 ultimates, F block) and sends them to the server
	  · plays every visual the server broadcasts (MoveVisuals -> poses, VFX, camera)
	  · draws the HUD: character picker, awaken status, 4-slot hotbar with cooldowns that swaps to the
	    ultimate moves (with an ULT badge and a pop) the moment you awaken
	  · shows the block pose on anyone holding block
	Hotbar slots and the awaken bar are also clickable/tappable, so it works on mobile.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Kit = ReplicatedStorage:WaitForChild("AwakenedKit")
local Config = require(Kit:WaitForChild("Config"))
local PosePlayer = require(Kit:WaitForChild("PosePlayer"))
require(Kit:WaitForChild("CameraFX")) -- starts the shake / FOV layer
local MoveVisuals = require(Kit:WaitForChild("MoveVisuals"))
local Request = Kit:WaitForChild("Request") :: RemoteEvent
local Play = Kit:WaitForChild("Play") :: RemoteEvent

local player = Players.LocalPlayer

-- Visuals from the server -------------------------------------------------------------------------------
Play.OnClientEvent:Connect(function(name: string, character: Model?, data: any)
	MoveVisuals.Run(name, character, data)
end)

-- Block pose on any fighter ------------------------------------------------------------------------------
local function watchFighter(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local function update()
		if model:GetAttribute("Blocking") then
			PosePlayer.Play(model, "BlockHold", { FadeIn = 0.08 })
		elseif PosePlayer.IsPlaying(model, "BlockHold") then
			PosePlayer.Stop(model, 0.12)
		end
	end
	model:GetAttributeChangedSignal("Blocking"):Connect(update)
	update()
end
for _, model in ipairs(CollectionService:GetTagged("AKFighter")) do
	watchFighter(model)
end
CollectionService:GetInstanceAddedSignal("AKFighter"):Connect(watchFighter)

-- HUD ----------------------------------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "AwakenedHUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player:WaitForChild("PlayerGui")

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function stroke(parent: Instance, color: Color3, thickness: number)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function label(parent: Instance, text: string, size: UDim2, position: UDim2, textSize: number, color: Color3?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Position = position
	l.Font = Enum.Font.GothamBold
	l.TextSize = textSize
	l.TextColor3 = color or Color3.new(1, 1, 1)
	l.TextStrokeTransparency = 0.5
	l.Text = text
	l.Parent = parent
	return l
end

-- character picker
local picker = Instance.new("Frame")
picker.Name = "Picker"
picker.BackgroundColor3 = Color3.fromRGB(14, 14, 18)
picker.BackgroundTransparency = 0.25
picker.Position = UDim2.fromOffset(16, 16)
picker.Size = UDim2.fromOffset(220, 40 + #Config.CharacterOrder * 44)
picker.Parent = gui
corner(picker, 10)
label(picker, "CHARACTER", UDim2.new(1, 0, 0, 28), UDim2.fromOffset(0, 6), 14, Color3.fromRGB(255, 214, 120))

local pickButtons = {}
for i, name in ipairs(Config.CharacterOrder) do
	local kit = Config.Characters[name]
	local b = Instance.new("TextButton")
	b.Name = name
	b.AutoButtonColor = true
	b.BackgroundColor3 = Color3.fromRGB(28, 28, 36)
	b.Position = UDim2.fromOffset(10, 34 + (i - 1) * 44)
	b.Size = UDim2.new(1, -20, 0, 38)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 15
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Text = kit.Display
	b.Parent = picker
	corner(b, 8)
	local s = stroke(b, kit.Color, 0)
	b.MouseButton1Click:Connect(function()
		Request:FireServer("Select", name)
	end)
	pickButtons[name] = s
end

-- hotbar
local bar = Instance.new("Frame")
bar.Name = "Hotbar"
bar.BackgroundTransparency = 1
bar.AnchorPoint = Vector2.new(0.5, 1)
bar.Position = UDim2.new(0.5, 0, 1, -18)
bar.Size = UDim2.fromOffset(4 * 108 + 3 * 10, 108)
bar.Parent = gui

local slots = {}
for i = 1, 4 do
	local button = Instance.new("TextButton")
	button.Name = "Slot" .. i
	button.Text = ""
	button.AutoButtonColor = false
	button.BackgroundColor3 = Color3.fromRGB(14, 14, 18)
	button.BackgroundTransparency = 0.15
	button.Position = UDim2.fromOffset((i - 1) * 118, 0)
	button.Size = UDim2.fromOffset(108, 108)
	button.ClipsDescendants = true
	button.Parent = bar
	corner(button, 12)
	local border = stroke(button, Color3.fromRGB(200, 200, 210), 1)
	local scale = Instance.new("UIScale")
	scale.Parent = button

	local key = label(button, tostring(i), UDim2.fromOffset(24, 22), UDim2.fromOffset(6, 4), 16, Color3.fromRGB(235, 235, 240))
	key.TextXAlignment = Enum.TextXAlignment.Left
	local ult = label(button, "ULT", UDim2.fromOffset(40, 20), UDim2.new(1, -44, 0, 5), 13)
	ult.TextXAlignment = Enum.TextXAlignment.Right
	ult.Visible = false
	local nameLabel = label(button, "", UDim2.new(1, -12, 0, 60), UDim2.fromOffset(6, 28), 16)
	nameLabel.TextWrapped = true
	local cooldown = Instance.new("Frame")
	cooldown.Name = "Cooldown"
	cooldown.BackgroundColor3 = Color3.new(0, 0, 0)
	cooldown.BackgroundTransparency = 0.45
	cooldown.BorderSizePixel = 0
	cooldown.AnchorPoint = Vector2.new(0, 1)
	cooldown.Position = UDim2.new(0, 0, 1, 0)
	cooldown.Size = UDim2.new(1, 0, 0, 0)
	cooldown.ZIndex = 2
	cooldown.Parent = button
	local timer = label(button, "", UDim2.new(1, 0, 0, 20), UDim2.new(0, 0, 1, -24), 15, Color3.fromRGB(255, 214, 120))
	timer.ZIndex = 3

	button.MouseButton1Click:Connect(function()
		Request:FireServer("Move", i)
	end)
	slots[i] = { Button = button, Border = border, Scale = scale, Ult = ult, Name = nameLabel, Cooldown = cooldown, Timer = timer }
end

-- awaken bar (also a button): a frame with a fill behind a transparent button
local awakenFrame = Instance.new("Frame")
awakenFrame.Name = "AwakenBar"
awakenFrame.AnchorPoint = Vector2.new(0.5, 1)
awakenFrame.Position = UDim2.new(0.5, 0, 1, -136)
awakenFrame.Size = UDim2.fromOffset(300, 34)
awakenFrame.BackgroundColor3 = Color3.fromRGB(14, 14, 18)
awakenFrame.BackgroundTransparency = 0.2
awakenFrame.ClipsDescendants = true
awakenFrame.Parent = gui
corner(awakenFrame, 10)
local awakenStroke = stroke(awakenFrame, Color3.fromRGB(255, 214, 120), 2)
local awakenFill = Instance.new("Frame")
awakenFill.Name = "Fill"
awakenFill.BackgroundColor3 = Color3.fromRGB(255, 214, 120)
awakenFill.BackgroundTransparency = 0.6
awakenFill.BorderSizePixel = 0
awakenFill.Size = UDim2.new(0, 0, 1, 0)
awakenFill.Parent = awakenFrame
corner(awakenFill, 10)
local awakenButton = Instance.new("TextButton")
awakenButton.Name = "Awaken"
awakenButton.BackgroundTransparency = 1
awakenButton.Size = UDim2.fromScale(1, 1)
awakenButton.Font = Enum.Font.GothamBold
awakenButton.TextSize = 16
awakenButton.TextColor3 = Color3.new(1, 1, 1)
awakenButton.TextStrokeTransparency = 0.5
awakenButton.Text = "G · AWAKEN"
awakenButton.Parent = awakenFrame
awakenButton.MouseButton1Click:Connect(function()
	Request:FireServer("Awaken")
end)

local hint = label(gui, "F · BLOCK", UDim2.fromOffset(200, 20), UDim2.new(0.5, 160, 1, -150), 13, Color3.fromRGB(200, 200, 210))
hint.AnchorPoint = Vector2.new(0, 1)

local warning = label(gui, "", UDim2.fromOffset(400, 30), UDim2.new(0.5, -200, 1, -178), 18, Color3.fromRGB(255, 120, 136))
local warningToken = 0
local function showWarning(text: string)
	warningToken += 1
	local token = warningToken
	warning.Text = text
	warning.TextTransparency = 0
	task.delay(1.2, function()
		if token == warningToken then
			TweenService:Create(warning, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
		end
	end)
end

-- HUD refresh ------------------------------------------------------------------------------------------------
local wasAwakened = false
local function refresh()
	local now = workspace:GetServerTimeNow()
	local character = player.Character
	local awakened = character ~= nil and character:GetAttribute("Awakened") == true
	local name = (awakened and character:GetAttribute("AwakenedAs")) or player:GetAttribute("UltimateCharacter") or Config.CharacterOrder[1]
	local kit = Config.Characters[name] or Config.Characters[Config.CharacterOrder[1]]

	for pickName, s in pairs(pickButtons) do
		s.Thickness = pickName == name and 2 or 0
	end

	for i, slot in ipairs(slots) do
		local moveName = kit.Moves[i]
		local move = Config.Moves[moveName]
		slot.Name.Text = move and move.Display or ""
		slot.Name.TextTransparency = awakened and 0 or 0.55
		slot.Ult.Visible = awakened
		slot.Ult.TextColor3 = kit.Color
		slot.Border.Color = awakened and kit.Color or Color3.fromRGB(110, 110, 120)
		slot.Border.Thickness = awakened and 2 or 1
		local remaining = (player:GetAttribute("CD_" .. moveName) or 0) - now
		local total = math.max(Config.Cooldown(moveName), 0.01)
		if remaining > 0 then
			slot.Cooldown.Size = UDim2.new(1, 0, math.clamp(remaining / total, 0, 1), 0)
			slot.Timer.Text = string.format("%.1f", remaining)
		else
			slot.Cooldown.Size = UDim2.new(1, 0, 0, 0)
			slot.Timer.Text = awakened and "" or "LOCKED"
		end
	end

	if awakened then
		local left = math.max(0, (character:GetAttribute("AwakenEnds") or now) - now)
		awakenButton.Text = string.format("%s · AWAKENED · %ds", string.upper(kit.Gear), math.ceil(left))
		awakenFill.Size = UDim2.new(math.clamp(left / Config.AwakenDuration, 0, 1), 0, 1, 0)
		awakenFill.BackgroundColor3 = kit.Color
		awakenStroke.Color = kit.Color
	else
		local cd = (player:GetAttribute("CD_Awaken") or 0) - now
		awakenButton.Text = cd > 0 and string.format("AWAKEN READY IN %ds", math.ceil(cd)) or "G · AWAKEN"
		awakenFill.Size = UDim2.new(cd > 0 and 0 or 1, 0, 1, 0)
		awakenFill.BackgroundColor3 = Color3.fromRGB(255, 214, 120)
		awakenStroke.Color = Color3.fromRGB(255, 214, 120)
	end

	-- the hotbar pops when it swaps to the ultimate moves
	if awakened and not wasAwakened then
		for i, slot in ipairs(slots) do
			slot.Scale.Scale = 0.55
			task.delay((i - 1) * 0.06, function()
				TweenService:Create(slot.Scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			end)
		end
	end
	wasAwakened = awakened
end

local accumulator = 0
RunService.Heartbeat:Connect(function(dt)
	accumulator += dt
	if accumulator >= 0.1 then
		accumulator = 0
		refresh()
	end
end)
refresh()

-- Input --------------------------------------------------------------------------------------------------------
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	local code = input.KeyCode
	if code == Config.Keys.Awaken then
		Request:FireServer("Awaken")
	elseif code == Config.Keys.Block then
		Request:FireServer("Block", true)
	else
		for i, key in ipairs(Config.Keys.Slots) do
			if code == key then
				local character = player.Character
				if not (character and character:GetAttribute("Awakened")) then
					showWarning("Press G to awaken first")
				end
				Request:FireServer("Move", i)
			end
		end
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == Config.Keys.Block then
		Request:FireServer("Block", false)
	end
end)

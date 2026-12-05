--[[
	AwakenedDummies   (ServerScriptService > AwakenedDummies)   -- Script (server)

	Spawns 3 combat test dummies built as standard R6 rigs (HumanoidRootPart, Torso, Head, arms, legs,
	the normal Motor6D joints), so grabs, welds, stuns, knockback and animations work on them exactly
	like on players:
	  Idle Dummy    stands still (best for testing cutscenes)
	  Block Dummy   holds block (test guard breaks: Rampage and Nova Burst break it)
	  Attack Dummy  punches anyone close, and sometimes jumps into a down slam
	Floating health bar above each head; each one respawns 3 seconds after reaching 0 HP.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Combat = require(script.Parent:WaitForChild("AwakenedCombat"))
local Config = Combat.Config

local MAX_HEALTH = 200
local RESPAWN_DELAY = 3

local folder = workspace:FindFirstChild("TestDummies") or Instance.new("Folder")
folder.Name = "TestDummies"
folder.Parent = workspace

local function spawnOrigin(): CFrame
	local spawn = workspace:FindFirstChildWhichIsA("SpawnLocation", true)
	local base = spawn and spawn.Position or Vector3.new(0, 0, 0)
	return CFrame.new(base + Vector3.new(0, 3, -24))
end

local SLOTS = {
	{ Name = "Idle Dummy", Offset = Vector3.new(-12, 0, 0), Color = Color3.fromRGB(170, 170, 178), Kind = "Idle" },
	{ Name = "Block Dummy", Offset = Vector3.new(0, 0, -4), Color = Color3.fromRGB(120, 160, 230), Kind = "Block" },
	{ Name = "Attack Dummy", Offset = Vector3.new(12, 0, 0), Color = Color3.fromRGB(220, 110, 110), Kind = "Attack" },
}

-- Health bar ---------------------------------------------------------------------------------------------
local function addHealthBar(dummy: Model, humanoid: Humanoid)
	local head = dummy:FindFirstChild("Head")
	local gui = Instance.new("BillboardGui")
	gui.Name = "HealthBar"
	gui.Size = UDim2.fromOffset(160, 46)
	gui.StudsOffset = Vector3.new(0, 2.6, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 120
	gui.Parent = head

	local nameLabel = Instance.new("TextLabel")
	nameLabel.BackgroundTransparency = 1
	nameLabel.Size = UDim2.new(1, 0, 0, 18)
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.TextScaled = true
	nameLabel.TextColor3 = Color3.new(1, 1, 1)
	nameLabel.TextStrokeTransparency = 0.4
	nameLabel.Text = dummy.Name
	nameLabel.Parent = gui

	local back = Instance.new("Frame")
	back.Position = UDim2.new(0, 0, 0, 22)
	back.Size = UDim2.new(1, 0, 0, 10)
	back.BackgroundColor3 = Color3.fromRGB(20, 20, 26)
	back.BorderSizePixel = 0
	back.Parent = gui
	Instance.new("UICorner", back).CornerRadius = UDim.new(1, 0)

	local fill = Instance.new("Frame")
	fill.Size = UDim2.new(1, 0, 1, 0)
	fill.BackgroundColor3 = Color3.fromRGB(80, 220, 120)
	fill.BorderSizePixel = 0
	fill.Parent = back
	Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)

	local state = Instance.new("TextLabel")
	state.Name = "State"
	state.BackgroundTransparency = 1
	state.Position = UDim2.new(0, 0, 0, 33)
	state.Size = UDim2.new(1, 0, 0, 13)
	state.Font = Enum.Font.GothamBold
	state.TextScaled = true
	state.TextColor3 = Color3.fromRGB(255, 214, 120)
	state.TextStrokeTransparency = 0.4
	state.Text = ""
	state.Parent = gui

	local function refresh()
		local f = math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1)
		fill.Size = UDim2.new(f, 0, 1, 0)
		fill.BackgroundColor3 = Color3.fromRGB(235, 60, 70):Lerp(Color3.fromRGB(80, 220, 120), f)
	end
	humanoid.HealthChanged:Connect(refresh)
	refresh()
	return state
end

-- Build one R6 dummy ---------------------------------------------------------------------------------------
local function build(slot): Model?
	local description = Instance.new("HumanoidDescription")
	for _, prop in ipairs({ "HeadColor", "TorsoColor", "LeftArmColor", "RightArmColor", "LeftLegColor", "RightLegColor" }) do
		description[prop] = slot.Color
	end
	local ok, dummy = pcall(function()
		return Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R6)
	end)
	if not ok or not dummy then
		warn("[AwakenedDummies] could not build an R6 rig: " .. tostring(dummy))
		return nil
	end
	dummy.Name = slot.Name
	local humanoid = dummy:FindFirstChildOfClass("Humanoid")
	humanoid.MaxHealth = MAX_HEALTH
	humanoid.Health = MAX_HEALTH
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.RequiresNeck = false
	local animate = dummy:FindFirstChild("Animate")
	if animate then
		animate:Destroy()
	end
	local cf = spawnOrigin() * CFrame.new(slot.Offset)
	dummy:PivotTo(CFrame.lookAt(cf.Position, cf.Position + Vector3.new(0, 0, 1)))
	dummy.Parent = folder
	local root = dummy:FindFirstChild("HumanoidRootPart")
	if root then
		root:SetNetworkOwner(nil) -- server physics, so knockback/launches look the same for everyone
	end
	Combat.RegisterFighter(dummy)
	return dummy
end

-- Behaviours ---------------------------------------------------------------------------------------------
local function blockBehaviour(dummy: Model, state: TextLabel)
	dummy:SetAttribute("Blocking", true)
	while dummy.Parent and Combat.Alive(dummy) do
		if Combat.IsStunned(dummy) then
			state.Text = "GUARD BROKEN"
		elseif not dummy:GetAttribute("Blocking") then
			task.wait(1.5) -- re-raise guard after a guard break
			if dummy.Parent and Combat.Alive(dummy) and not Combat.IsStunned(dummy) then
				dummy:SetAttribute("Blocking", true)
			end
		else
			state.Text = "BLOCKING"
		end
		task.wait(0.2)
	end
end

local function nearestPlayerCharacter(position: Vector3, range: number): Model?
	local best, bestDistance = nil, range
	for _, player in ipairs(Players:GetPlayers()) do
		local character = player.Character
		local root = Combat.RootOf(character)
		if root and Combat.Alive(character) then
			local d = (root.Position - position).Magnitude
			if d < bestDistance then
				best, bestDistance = character, d
			end
		end
	end
	return best
end

local function attackBehaviour(dummy: Model, state: TextLabel)
	local count = 0
	while dummy.Parent and Combat.Alive(dummy) do
		task.wait(1.4 + math.random() * 0.8)
		local root = Combat.RootOf(dummy)
		if not root or not Combat.Alive(dummy) then
			break
		end
		if Combat.IsStunned(dummy) or dummy:GetAttribute("Grabbed") or dummy:GetAttribute("Frozen") then
			state.Text = "STUNNED"
			continue
		end
		local target = nearestPlayerCharacter(root.Position, 9)
		if not target then
			state.Text = "WAITING"
			continue
		end
		local tr = Combat.RootOf(target)
		dummy:PivotTo(CFrame.lookAt(root.Position, Vector3.new(tr.Position.X, root.Position.Y, tr.Position.Z)))
		count += 1
		if count % 4 == 0 then
			-- down slam (heavy)
			state.Text = "DOWN SLAM"
			local center = root.Position + root.CFrame.LookVector * 3
			Combat.Broadcast("DummySlam", dummy, { center = Combat.Ground(center, { dummy }) })
			task.wait(0.55)
			if Combat.Alive(dummy) and not Combat.IsStunned(dummy) then
				for _, victim in ipairs(Combat.TargetsInRadius(center, 8, dummy)) do
					local away = Combat.Flat(Combat.RootOf(victim).Position - center)
					Combat.Damage(dummy, victim, 10, { Stun = 0.8, Velocity = away * 30 + Vector3.new(0, 25, 0), PushTime = 0.2, Heavy = true })
				end
			end
		else
			-- M1 punch
			state.Text = "M1"
			Combat.Broadcast("DummyPunch", dummy, {})
			task.wait(0.2)
			if Combat.Alive(dummy) and not Combat.IsStunned(dummy) then
				local front = root.CFrame * CFrame.new(0, 0, -3)
				for _, victim in ipairs(Combat.TargetsInBox(front, Vector3.new(5, 6, 5), dummy)) do
					Combat.Damage(dummy, victim, 5, { Stun = 0.35 })
				end
			end
		end
	end
end

-- Lifecycle ------------------------------------------------------------------------------------------------
local function run(slot)
	while true do
		local dummy = build(slot)
		if not dummy then
			task.wait(5)
			continue
		end
		local humanoid = dummy:FindFirstChildOfClass("Humanoid")
		local state = addHealthBar(dummy, humanoid)
		if slot.Kind == "Idle" then
			state.Text = "IDLE"
		elseif slot.Kind == "Block" then
			task.spawn(blockBehaviour, dummy, state)
		elseif slot.Kind == "Attack" then
			task.spawn(attackBehaviour, dummy, state)
		end

		-- keep it from wandering off forever after big knockbacks
		local home = dummy:GetPivot()
		local watchdog = RunService.Heartbeat:Connect(function()
			local root = Combat.RootOf(dummy)
			if root and (root.Position.Y < workspace.FallenPartsDestroyHeight + 20 or (root.Position - home.Position).Magnitude > 220) then
				dummy:PivotTo(home)
				root.AssemblyLinearVelocity = Vector3.zero
			end
		end)

		humanoid.Died:Wait()
		state.Text = "RESPAWNING"
		watchdog:Disconnect()
		task.wait(RESPAWN_DELAY)
		dummy:Destroy()
	end
end

for _, slot in ipairs(SLOTS) do
	task.spawn(run, slot)
end

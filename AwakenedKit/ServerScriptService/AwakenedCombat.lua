--[[
	AwakenedCombat   (ServerScriptService > AwakenedCombat)   -- ModuleScript, server only

	Shared server combat helpers used by AwakenedServer and AwakenedDummies:
	  remotes, hit detection, damage (block / guard break / invulnerable), stun, knockback,
	  movement locking, and the broadcast that tells every client to play a visual.
]]

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Kit = ReplicatedStorage:WaitForChild("AwakenedKit")
local Config = require(Kit:WaitForChild("Config"))

local Combat = {}
Combat.Config = Config

-- Remotes (created once, here) -------------------------------------------------------------------------
local function remote(name: string): RemoteEvent
	local existing = Kit:FindFirstChild(name)
	if existing then
		return existing :: RemoteEvent
	end
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = Kit
	return r
end
Combat.Request = remote("Request") -- client -> server: ("Select", name) ("Awaken") ("Move", slot) ("Block", on)
Combat.Play = remote("Play") -- server -> clients: (visualName, character, data)

function Combat.Broadcast(name: string, character: Model?, data: { [string]: any }?)
	Combat.Play:FireAllClients(name, character, data or {})
end

-- Basics --------------------------------------------------------------------------------------------------
function Combat.Now(): number
	return workspace:GetServerTimeNow()
end

function Combat.RootOf(character: Instance?): BasePart?
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

function Combat.HumanoidOf(character: Instance?): Humanoid?
	return character and character:FindFirstChildOfClass("Humanoid")
end

function Combat.Alive(character: Instance?): boolean
	local h = Combat.HumanoidOf(character)
	return h ~= nil and h.Health > 0 and Combat.RootOf(character) ~= nil
end

function Combat.Flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	if f.Magnitude < 1e-3 then
		return Vector3.new(0, 0, -1)
	end
	return f.Unit
end

function Combat.RegisterFighter(character: Model)
	CollectionService:AddTag(character, "AKFighter")
	local humanoid = Combat.HumanoidOf(character)
	if humanoid then
		character:SetAttribute("BaseWalkSpeed", humanoid.WalkSpeed)
		character:SetAttribute("BaseJumpPower", humanoid.JumpPower)
		character:SetAttribute("BaseJumpHeight", humanoid.JumpHeight)
	end
end

-- Hit detection ------------------------------------------------------------------------------------------
local function characterFromPart(part: BasePart): Model?
	local model = part.Parent
	for _ = 1, 3 do
		if not model then
			return nil
		end
		if model:IsA("Model") and model:FindFirstChildOfClass("Humanoid") then
			return model
		end
		model = model.Parent
	end
	return nil
end

local function collect(parts: { BasePart }, exclude: Model?): { Model }
	local found, list = {}, {}
	for _, part in ipairs(parts) do
		local character = characterFromPart(part)
		if character and character ~= exclude and not found[character] and Combat.Alive(character) then
			found[character] = true
			table.insert(list, character)
		end
	end
	return list
end

local function overlap(exclude: Model?): OverlapParams
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude and { exclude } or {}
	return params
end

function Combat.TargetsInRadius(center: Vector3, radius: number, exclude: Model?): { Model }
	return collect(workspace:GetPartBoundsInRadius(center, radius, overlap(exclude)), exclude)
end

function Combat.TargetsInBox(cframe: CFrame, size: Vector3, exclude: Model?): { Model }
	return collect(workspace:GetPartBoundsInBox(cframe, size, overlap(exclude)), exclude)
end

function Combat.Nearest(character: Model, range: number): Model?
	local root = Combat.RootOf(character)
	if not root then
		return nil
	end
	local best, bestDistance = nil, math.huge
	for _, target in ipairs(Combat.TargetsInRadius(root.Position, range, character)) do
		local tr = Combat.RootOf(target)
		if tr and not target:GetAttribute("Invulnerable") then
			local d = (tr.Position - root.Position).Magnitude
			if d < bestDistance then
				best, bestDistance = target, d
			end
		end
	end
	return best
end

function Combat.Ground(position: Vector3, exclude: { Instance }?): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = exclude or {}
	for _, fighter in ipairs(CollectionService:GetTagged("AKFighter")) do
		table.insert(ignore, fighter)
	end
	params.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(position + Vector3.new(0, 8, 0), Vector3.new(0, -120, 0), params)
	return hit and hit.Position or position - Vector3.new(0, 3, 0)
end

-- Movement -------------------------------------------------------------------------------------------------
function Combat.Push(root: BasePart, velocity: Vector3, duration: number)
	local attachment = Instance.new("Attachment")
	attachment.Name = "AKPush"
	attachment.Parent = root
	local mover = Instance.new("LinearVelocity")
	mover.Name = "AKPush"
	mover.Attachment0 = attachment
	mover.RelativeTo = Enum.ActuatorRelativeTo.World
	mover.MaxForce = 1e7
	mover.VectorVelocity = velocity
	mover.Parent = root
	Debris:AddItem(mover, duration)
	Debris:AddItem(attachment, duration)
	return mover
end

function Combat.ClearPush(root: BasePart?)
	if not root then
		return
	end
	for _, child in ipairs(root:GetChildren()) do
		if child.Name == "AKPush" then
			child:Destroy()
		end
	end
end

function Combat.Stun(character: Model, duration: number)
	local untilTime = Combat.Now() + duration
	if (character:GetAttribute("StunUntil") or 0) < untilTime then
		character:SetAttribute("StunUntil", untilTime)
	end
end

function Combat.IsStunned(character: Model): boolean
	return (character:GetAttribute("StunUntil") or 0) > Combat.Now()
end

-- Damage ---------------------------------------------------------------------------------------------------
-- options: BreaksBlock, Unblockable, Stun, Velocity, PushTime, Heavy, Color
function Combat.Damage(attacker: Model?, victim: Model, amount: number, options: { [string]: any }?): boolean
	options = options or {}
	local humanoid, root = Combat.HumanoidOf(victim), Combat.RootOf(victim)
	if not humanoid or humanoid.Health <= 0 or not root then
		return false
	end
	if victim:GetAttribute("Invulnerable") then
		return false
	end
	local blocked = false
	if victim:GetAttribute("Blocking") and not options.Unblockable then
		if options.BreaksBlock then
			victim:SetAttribute("Blocking", false)
			Combat.Stun(victim, Config.Block.GuardBreakStun)
			Combat.Broadcast("GuardBreak", victim, {})
		else
			amount *= 1 - Config.Block.Reduction
			blocked = true
		end
	end
	humanoid:TakeDamage(amount)
	if attacker then
		local tag = humanoid:FindFirstChild("creator") or Instance.new("ObjectValue")
		tag.Name = "creator"
		local attackerPlayer = game:GetService("Players"):GetPlayerFromCharacter(attacker)
		tag.Value = attackerPlayer
		tag.Parent = humanoid
		Debris:AddItem(tag, 5)
	end
	if not blocked then
		if options.Stun then
			Combat.Stun(victim, options.Stun)
		end
		if options.Velocity and not root.Anchored then
			Combat.ClearPush(root)
			Combat.Push(root, options.Velocity, options.PushTime or 0.22)
		end
	end
	Combat.Broadcast("Hit", victim, { heavy = options.Heavy == true, blocked = blocked, color = options.Color, attacker = attacker })
	return true
end

-- Movement lock loop: stun / busy / block / awakening speed boost all decided here, 10x a second.
local accumulator = 0
RunService.Heartbeat:Connect(function(dt)
	accumulator += dt
	if accumulator < 0.1 then
		return
	end
	accumulator = 0
	local now = Combat.Now()
	for _, character in ipairs(CollectionService:GetTagged("AKFighter")) do
		local humanoid = Combat.HumanoidOf(character)
		if humanoid and humanoid.Health > 0 then
			local base = character:GetAttribute("BaseWalkSpeed") or 16
			local speed = base * (character:GetAttribute("SpeedBoost") or 1)
			local jumpPower = character:GetAttribute("BaseJumpPower") or 50
			local jumpHeight = character:GetAttribute("BaseJumpHeight") or 7.2
			if character:GetAttribute("Blocking") then
				speed = math.min(speed, Config.Block.WalkSpeed)
				jumpPower, jumpHeight = 0, 0
			end
			if (character:GetAttribute("StunUntil") or 0) > now or character:GetAttribute("Busy") then
				speed, jumpPower, jumpHeight = 0, 0, 0
			end
			if humanoid.WalkSpeed ~= speed then
				humanoid.WalkSpeed = speed
			end
			if humanoid.UseJumpPower then
				humanoid.JumpPower = jumpPower
			else
				humanoid.JumpHeight = jumpHeight
			end
		end
	end
end)

return Combat

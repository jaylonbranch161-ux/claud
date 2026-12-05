--[[
	AwakenedServer   (ServerScriptService > AwakenedServer)   -- Script (server)

	The authority for the awakened ultimates. Clients only send key presses; this script checks
	cooldowns / stun / busy, runs every move on its timeline, finds targets, deals damage, moves
	bodies (pulls, dashes, launches, grabs with a WeldConstraint, freezes) and tells every client
	which visual to play (AwakenedCombat.Broadcast -> MoveVisuals on each client).

	Keys (client):  G awaken · 1-4 ultimate moves (only while awakened) · F block
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local Combat = require(script.Parent:WaitForChild("AwakenedCombat"))
local Gear = require(script.Parent:WaitForChild("AwakenedGear"))
local Config = Combat.Config
local C = Config.Colors
local UP = Vector3.yAxis

local Moves = {}
local lastRequest: { [Player]: number } = {}
local awakenToken: { [Model]: any } = {}

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

local function kitName(player: Player): string
	local name = player:GetAttribute("UltimateCharacter")
	if typeof(name) == "string" and Config.Characters[name] then
		return name
	end
	return Config.CharacterOrder[1]
end

local function cooldownReady(player: Player, key: string): boolean
	return (player:GetAttribute("CD_" .. key) or 0) <= Combat.Now()
end

local function setCooldown(player: Player, key: string, seconds: number)
	player:SetAttribute("CD_" .. key, Combat.Now() + seconds)
end

local function canAct(character: Model): boolean
	return Combat.Alive(character) and not character:GetAttribute("Busy") and not Combat.IsStunned(character)
end

-- Moves an anchored root smoothly from a to b (anything welded to it comes along).
local function moveRoot(root: BasePart, a: CFrame, b: CFrame, duration: number, easing: (number) -> number)
	local start = os.clock()
	while root.Parent do
		local u = math.min((os.clock() - start) / duration, 1)
		root.CFrame = a:Lerp(b, easing(u))
		if u >= 1 then
			break
		end
		RunService.Heartbeat:Wait()
	end
end

-- =========================================================================================================
-- AWAKENING (G)
-- =========================================================================================================
local function revert(character: Model, player: Player?, startCooldown: boolean)
	awakenToken[character] = nil
	Gear.Remove(character)
	local name = character:GetAttribute("AwakenedAs")
	character:SetAttribute("Awakened", false)
	character:SetAttribute("SpeedBoost", 1)
	character:SetAttribute("AwakenEnds", nil)
	if player and startCooldown then
		setCooldown(player, "Awaken", Config.AwakenCooldown)
	end
	local kit = name and Config.Characters[name]
	Combat.Broadcast("AwakenEnd", character, { color = kit and kit.Color or C.White })
end

local function awaken(player: Player, character: Model)
	if character:GetAttribute("Awakened") or not cooldownReady(player, "Awaken") or not canAct(character) then
		return
	end
	local name = kitName(player)
	local kit = Config.Characters[name]
	local root = Combat.RootOf(character)
	if not root then
		return
	end

	character:SetAttribute("Busy", true)
	character:SetAttribute("Invulnerable", true)
	character:SetAttribute("Blocking", false)
	character:SetAttribute("AwakenedAs", name)
	Combat.ClearPush(root)
	root.Anchored = true
	Combat.Broadcast(kit.Awaken, character, {})

	task.wait(kit.AttachAt)
	if Combat.Alive(character) then
		Gear.Attach(character, kit.Gear) -- Motor6D onto the player's own avatar
		character:SetAttribute("Awakened", true)
		character:SetAttribute("SpeedBoost", kit.WalkBoost)
		character:SetAttribute("AwakenEnds", Combat.Now() + Config.AwakenDuration)
		local token = {}
		awakenToken[character] = token
		task.delay(Config.AwakenDuration, function()
			if awakenToken[character] == token and character.Parent then
				revert(character, player, true)
			end
		end)
		task.wait(kit.CutsceneTime - kit.AttachAt)
	end

	if root.Parent then
		root.Anchored = false
	end
	if character.Parent then
		character:SetAttribute("Busy", false)
		character:SetAttribute("Invulnerable", false)
	end
end

-- =========================================================================================================
-- EYE PATCH KANEKI · KAKUJA
-- =========================================================================================================

-- 1 · Rampage: tentacles erupt, pull every nearby enemy in, heavy slam that breaks blocks.
Moves.Rampage = function(_player, character, cfg)
	local root = Combat.RootOf(character)
	local look = Combat.Flat(root.CFrame.LookVector)
	local center = Combat.Ground(root.Position + look * cfg.CenterAhead, { character }) + UP * 2
	Combat.Broadcast("Rampage", character, { center = center })

	task.wait(cfg.Windup)
	if not Combat.Alive(character) then
		return
	end
	for _, victim in ipairs(Combat.TargetsInRadius(root.Position, cfg.PullRadius, character)) do
		local vr = Combat.RootOf(victim)
		if vr and not victim:GetAttribute("Invulnerable") and not vr.Anchored then
			local offset = Vector3.new(center.X - vr.Position.X, 0, center.Z - vr.Position.Z)
			local distance = offset.Magnitude
			if distance > 3 then
				Combat.ClearPush(vr)
				Combat.Push(vr, offset.Unit * ((distance - 2.5) / cfg.PullTime), cfg.PullTime)
			end
			Combat.Stun(victim, cfg.PullTime + 0.3)
		end
	end

	task.wait(cfg.PullTime)
	if not Combat.Alive(character) then
		return
	end
	for _, victim in ipairs(Combat.TargetsInRadius(center, cfg.SlamRadius, character)) do
		local vr = Combat.RootOf(victim)
		local away = Combat.Flat(vr.Position - center)
		Combat.Damage(character, victim, cfg.Damage, {
			BreaksBlock = cfg.BreaksBlock,
			Stun = cfg.Stun,
			Velocity = away * 25 + UP * cfg.Launch,
			PushTime = 0.2,
			Heavy = true,
			Color = C.Kakuja,
		})
	end
	task.wait(0.45)
end

-- 2 · Kakuja Blitz: teleport behind the nearest enemy, three slashes, launch them into the air.
Moves.KakujaBlitz = function(_player, character, cfg)
	local root = Combat.RootOf(character)
	local target = Combat.Nearest(character, cfg.Range)
	Combat.Broadcast("KakujaBlitz", character, { target = target })

	task.wait(cfg.Windup)
	if not target or not Combat.Alive(target) or not Combat.Alive(character) then
		task.wait(0.4)
		return "miss"
	end
	local tr = Combat.RootOf(target)
	local behind = (tr.CFrame * CFrame.new(0, 0, 3.2)).Position
	Combat.ClearPush(root)
	character:PivotTo(CFrame.lookAt(behind, Vector3.new(tr.Position.X, behind.Y, tr.Position.Z)))
	Combat.Stun(target, 1.2)

	task.wait(cfg.FirstSlash - cfg.Windup)
	for i = 1, cfg.Slashes do
		if i > 1 then
			task.wait(cfg.SlashGap)
		end
		if not Combat.Alive(target) or not Combat.Alive(character) then
			return
		end
		Combat.Damage(character, target, cfg.SlashDamage, { Stun = 0.6, Color = C.Kakuja })
	end

	task.wait(cfg.LaunchAt - (cfg.FirstSlash + (cfg.Slashes - 1) * cfg.SlashGap))
	if Combat.Alive(target) and Combat.Alive(character) then
		local push = Combat.Flat(Combat.RootOf(target).Position - root.Position)
		Combat.Damage(character, target, cfg.LaunchDamage, {
			Stun = cfg.Stun,
			Velocity = UP * cfg.LaunchUp + push * 8,
			PushTime = 0.25,
			Heavy = true,
			Color = C.Kakuja,
		})
	end
	task.wait(0.4)
end

-- 3 · Blood Roar: shockwave roar knocks everyone back, heals 15% max HP.
Moves.BloodRoar = function(_player, character, cfg)
	local root = Combat.RootOf(character)
	Combat.Broadcast("BloodRoar", character, {})
	task.wait(cfg.Windup)
	if not Combat.Alive(character) then
		return
	end
	for _, victim in ipairs(Combat.TargetsInRadius(root.Position, cfg.Radius, character)) do
		local away = Combat.Flat(Combat.RootOf(victim).Position - root.Position)
		Combat.Damage(character, victim, cfg.Damage, {
			Stun = cfg.Stun,
			Velocity = away * cfg.Knockback + UP * 25,
			PushTime = 0.22,
			Color = C.Kakuja,
		})
	end
	local humanoid = Combat.HumanoidOf(character)
	humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + humanoid.MaxHealth * cfg.Heal)
	Combat.Broadcast("Heal", character, {})
	task.wait(0.6)
end

-- 4 · Calamity Execution: lunge-grab, WeldConstraint both players together, 4 s cinematic barrage, slam.
Moves.CalamityExecution = function(_player, character, cfg)
	local root = Combat.RootOf(character)
	local look = Combat.Flat(root.CFrame.LookVector)
	Combat.Broadcast("CalamityGrab", character, {})

	task.wait(0.12) -- wind-up before the lunge (matches the CalamityGrab keyframes)
	Combat.Push(root, look * (cfg.GrabRange / cfg.GrabTime), cfg.GrabTime)
	local victim: Model? = nil
	local started = os.clock()
	while os.clock() - started < cfg.GrabTime and not victim do
		for _, candidate in ipairs(Combat.TargetsInRadius(root.Position + look * 2.5, 4.5, character)) do
			if not candidate:GetAttribute("Invulnerable") then
				victim = candidate
				break
			end
		end
		if not victim then
			RunService.Heartbeat:Wait()
		end
	end
	Combat.ClearPush(root)
	if not victim or not Combat.Alive(character) then
		Combat.Broadcast("CalamityMiss", character, {})
		task.wait(0.3)
		return "miss"
	end

	local vr, vh = Combat.RootOf(victim), Combat.HumanoidOf(victim)
	character:SetAttribute("Invulnerable", true)
	victim:SetAttribute("Grabbed", true)
	victim:SetAttribute("Blocking", false)
	Combat.Stun(victim, cfg.Duration + 0.8)
	Combat.ClearPush(vr)

	local base = CFrame.lookAt(root.Position, root.Position + look)
	root.Anchored = true
	character:PivotTo(base)
	victim:PivotTo(base * CFrame.new(0, 0, -3.3) * CFrame.Angles(0, math.pi, 0))
	vh.PlatformStand = true
	local weld = Instance.new("WeldConstraint")
	weld.Name = "CalamityWeld"
	weld.Part0 = root
	weld.Part1 = vr
	weld.Parent = root
	Combat.Broadcast("CalamityExecution", character, { victim = victim, base = base })

	local function cleanup()
		if weld then
			weld:Destroy()
			weld = nil
		end
		if root.Parent then
			root.Anchored = false
		end
		if vh.Parent then
			vh.PlatformStand = false
		end
		if victim.Parent then
			victim:SetAttribute("Grabbed", false)
		end
	end

	local function heightAt(c: number): number
		if c < cfg.LiftEnd then
			return 2.4 * smooth(c / cfg.LiftEnd)
		elseif c < cfg.RiseStart then
			return 2.4
		elseif c < cfg.DropStart then
			return 2.4 + 6 * smooth((c - cfg.RiseStart) / (cfg.DropStart - cfg.RiseStart))
		elseif c < cfg.SlamAt then
			local u = (c - cfg.DropStart) / (cfg.SlamAt - cfg.DropStart)
			return 8.4 * (1 - u * u)
		end
		return 0
	end

	local start = os.clock()
	local stabs, slammed = 0, false
	while true do
		local c = os.clock() - start
		if not Combat.Alive(character) or (not slammed and not Combat.Alive(victim)) then
			break
		end
		if not slammed then
			root.CFrame = base + UP * heightAt(c)
		end
		while stabs < cfg.Stabs and c >= cfg.StabStart + stabs * cfg.StabGap do
			stabs += 1
			Combat.Damage(character, victim, cfg.StabDamage, { Unblockable = true, Color = C.Kakuja })
		end
		if not slammed and c >= cfg.SlamAt then
			slammed = true
			root.CFrame = base
			cleanup()
			Combat.Damage(character, victim, cfg.SlamDamage, {
				Unblockable = true,
				Stun = 1.2,
				Velocity = look * 12 + UP * 18,
				PushTime = 0.2,
				Heavy = true,
				Color = C.Kakuja,
			})
		end
		if c >= cfg.Duration then
			break
		end
		RunService.Heartbeat:Wait()
	end
	cleanup()
end

-- =========================================================================================================
-- BLACK RABBIT · YUKOKU
-- =========================================================================================================

-- 1 · Meteor Crystal Rain: launch into the air and rain exploding crystal shards over a wide area.
Moves.MeteorCrystalRain = function(_player, character, cfg)
	local root = Combat.RootOf(character)
	local look = Combat.Flat(root.CFrame.LookVector)
	local center = Combat.Ground(root.Position + look * cfg.AimDistance, { character })
	local shards = {}
	for i = 1, cfg.Shards do
		local angle = math.random() * math.pi * 2
		local radius = math.sqrt(math.random()) * cfg.Radius
		local position = Combat.Ground(center + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius), { character })
		table.insert(shards, { pos = position, t = cfg.RiseTime + (i - 1) / cfg.Shards * cfg.RainTime + math.random() * 0.05 })
	end
	Combat.Broadcast("MeteorCrystalRain", character, { center = center, shards = shards })

	for _, shard in ipairs(shards) do
		task.delay(shard.t + cfg.FallTime, function()
			if not character.Parent then
				return
			end
			for _, victim in ipairs(Combat.TargetsInRadius(shard.pos + UP * 2, cfg.ShardRadius, character)) do
				local away = Combat.Flat(Combat.RootOf(victim).Position - shard.pos)
				Combat.Damage(character, victim, cfg.ShardDamage, { Stun = 0.5, Velocity = away * 10 + UP * 14, PushTime = 0.15, Color = C.Yukoku })
			end
		end)
	end

	local start = root.CFrame
	local top = start + UP * cfg.Height
	Combat.ClearPush(root)
	root.Anchored = true
	moveRoot(root, start, top, cfg.RiseTime, function(u)
		return 1 - (1 - u) ^ 3
	end)
	task.wait(cfg.RainTime + cfg.FallTime)
	moveRoot(root, top, start, cfg.LandTime, function(u)
		return u * u
	end)
	if root.Parent then
		root.Anchored = false
	end
end

-- 2 · Blazing Wing Dash: 3x dash distance, burning trail that damages anyone who touches it.
Moves.BlazingWingDash = function(_player, character, cfg)
	local root = Combat.RootOf(character)
	Combat.Broadcast("BlazingWingDash", character, {})
	task.wait(cfg.Windup)
	if not Combat.Alive(character) then
		return
	end

	local look = Combat.Flat(root.CFrame.LookVector)
	local distance = cfg.BaseDistance * cfg.Multiplier
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = CollectionService:GetTagged("AKFighter")
	local wall = workspace:Raycast(root.Position, look * distance, params)
	if wall then
		distance = math.max(0, (wall.Position - root.Position).Magnitude - 2.5)
	end

	local startPos = root.Position
	Combat.ClearPush(root)
	if distance > 1 then
		Combat.Push(root, look * (distance / cfg.Time), cfg.Time)
	end
	local hit = {}
	local started = os.clock()
	while os.clock() - started < cfg.Time do
		for _, victim in ipairs(Combat.TargetsInRadius(root.Position, 5, character)) do
			if not hit[victim] then
				hit[victim] = true
				local side = Combat.Flat(Combat.RootOf(victim).Position - root.Position)
				Combat.Damage(character, victim, cfg.PassDamage, { Stun = 0.5, Velocity = side * 20 + UP * 12, PushTime = 0.18, Color = C.YukokuHot })
			end
		end
		RunService.Heartbeat:Wait()
	end
	Combat.ClearPush(root)
	local endPos = root.Position

	task.spawn(function()
		local flatLength = Vector3.new(endPos.X - startPos.X, 0, endPos.Z - startPos.Z).Magnitude
		if flatLength < 1 then
			return
		end
		local mid = (startPos + endPos) / 2
		local box = CFrame.lookAt(mid, Vector3.new(endPos.X, mid.Y, endPos.Z))
		local elapsed = 0
		while elapsed < cfg.TrailLife do
			task.wait(cfg.TrailTick)
			elapsed += cfg.TrailTick
			if not character.Parent then
				return
			end
			for _, victim in ipairs(Combat.TargetsInBox(box, Vector3.new(cfg.TrailWidth, 7, flatLength + 2), character)) do
				Combat.Damage(character, victim, cfg.TrailDamage, { Color = C.YukokuHot })
			end
		end
	end)
	task.wait(0.15)
end

-- 3 · Nova Burst: instant full-body crystal explosion that breaks blocks and knocks back everyone near.
Moves.NovaBurst = function(_player, character, cfg)
	local root = Combat.RootOf(character)
	Combat.Broadcast("NovaBurst", character, {})
	task.wait(cfg.Windup)
	if not Combat.Alive(character) then
		return
	end
	for _, victim in ipairs(Combat.TargetsInRadius(root.Position, cfg.Radius, character)) do
		local away = Combat.Flat(Combat.RootOf(victim).Position - root.Position)
		Combat.Damage(character, victim, cfg.Damage, {
			BreaksBlock = cfg.BreaksBlock,
			Stun = cfg.Stun,
			Velocity = away * cfg.Knockback + UP * 30,
			PushTime = 0.22,
			Heavy = true,
			Color = C.Yukoku,
		})
	end
	task.wait(0.5)
end

-- 4 · Crimson Eclipse: dash through the enemy, freeze both, slow-motion orbit, point-blank Yukoku beam.
Moves.CrimsonEclipse = function(_player, character, cfg)
	local root = Combat.RootOf(character)
	local target = Combat.Nearest(character, cfg.Range)
	Combat.Broadcast("EclipseDash", character, { target = target })
	task.wait(0.14) -- anticipation (matches the EclipseDash keyframes)

	local look = Combat.Flat(root.CFrame.LookVector)
	if not target then
		Combat.Push(root, look * (20 / cfg.DashTime), cfg.DashTime)
		task.wait(cfg.DashTime + 0.2)
		return "miss"
	end
	local tr = Combat.RootOf(target)
	local dir = Combat.Flat(tr.Position - root.Position)
	local finish = tr.Position + dir * 5
	local distance = Vector3.new(finish.X - root.Position.X, 0, finish.Z - root.Position.Z).Magnitude
	Combat.ClearPush(root)
	Combat.Push(root, dir * (distance / cfg.DashTime), cfg.DashTime)
	task.wait(cfg.DashTime)
	Combat.ClearPush(root)
	if not Combat.Alive(character) or not Combat.Alive(target) then
		return "miss"
	end
	Combat.Damage(character, target, cfg.DashDamage, { Unblockable = true, Color = C.Crimson })

	-- freeze both players facing each other
	tr = Combat.RootOf(target)
	local casterPos = Vector3.new(tr.Position.X, root.Position.Y, tr.Position.Z) + dir * 5
	character:PivotTo(CFrame.lookAt(casterPos, Vector3.new(tr.Position.X, casterPos.Y, tr.Position.Z)))
	target:PivotTo(CFrame.lookAt(tr.Position, Vector3.new(casterPos.X, tr.Position.Y, casterPos.Z)))
	Combat.ClearPush(tr)
	root.Anchored = true
	tr.Anchored = true
	character:SetAttribute("Invulnerable", true)
	target:SetAttribute("Frozen", true)
	target:SetAttribute("Blocking", false)
	Combat.Stun(target, cfg.Duration + 0.8)
	Combat.Broadcast("CrimsonEclipse", character, { victim = target })

	local start = os.clock()
	local function cleanup()
		if root.Parent then
			root.Anchored = false
		end
		if tr.Parent then
			tr.Anchored = false
		end
		if target.Parent then
			target:SetAttribute("Frozen", false)
		end
	end
	local function waitUntil(c: number): boolean
		while os.clock() - start < c do
			if not Combat.Alive(character) then
				return false
			end
			RunService.Heartbeat:Wait()
		end
		return true
	end

	local tickTime = cfg.BeamAt
	while tickTime < cfg.BeamEnd - 1e-3 do
		if not waitUntil(tickTime) then
			cleanup()
			return
		end
		if Combat.Alive(target) then
			Combat.Damage(character, target, cfg.BeamTickDamage, { Unblockable = true, Color = C.Yukoku })
		end
		tickTime += cfg.BeamTick
	end
	if not waitUntil(cfg.BeamEnd) then
		cleanup()
		return
	end
	cleanup()
	if Combat.Alive(target) then
		local away = Combat.Flat(Combat.RootOf(target).Position - root.Position)
		Combat.Damage(character, target, cfg.FinalDamage, {
			Unblockable = true,
			Stun = 1.2,
			Velocity = away * 60 + UP * 30,
			PushTime = 0.25,
			Heavy = true,
			Color = C.Yukoku,
		})
	end
	waitUntil(cfg.Duration)
end

-- =========================================================================================================
-- Running a move
-- =========================================================================================================
local function runMove(player: Player, character: Model, slot: number)
	if not character:GetAttribute("Awakened") then
		return
	end
	local name = character:GetAttribute("AwakenedAs") or kitName(player)
	local kit = Config.Characters[name]
	local moveName = kit and kit.Moves[slot]
	local fn = moveName and Moves[moveName]
	if not fn or not canAct(character) or not cooldownReady(player, moveName) then
		return
	end
	local cfg = Config.Moves[moveName]
	setCooldown(player, moveName, Config.Cooldown(moveName))
	character:SetAttribute("Busy", true)
	character:SetAttribute("Blocking", false)

	local ok, result = pcall(fn, player, character, cfg)
	if not ok then
		warn(("[AwakenedServer] %s failed: %s"):format(moveName, tostring(result)))
	elseif result == "miss" and cfg.MissRefund then
		setCooldown(player, moveName, Config.Cooldown(moveName) * (1 - cfg.MissRefund))
	end

	local root = Combat.RootOf(character)
	if root and root.Parent then
		root.Anchored = false -- safety: no move ever leaves you anchored
	end
	if character.Parent then
		character:SetAttribute("Busy", false)
		character:SetAttribute("Invulnerable", false)
	end
end

-- =========================================================================================================
-- Players
-- =========================================================================================================
local function onCharacter(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not humanoid then
		return
	end
	character:WaitForChild("HumanoidRootPart", 10)
	Combat.RegisterFighter(character)
	character:SetAttribute("Awakened", false)
	character:SetAttribute("SpeedBoost", 1)
	character:SetAttribute("Busy", false)
	character:SetAttribute("Blocking", false)
	humanoid.Died:Connect(function()
		if character:GetAttribute("Awakened") then
			revert(character, player, false)
		end
		awakenToken[character] = nil
	end)
end

local function onPlayer(player: Player)
	if player:GetAttribute("UltimateCharacter") == nil then
		player:SetAttribute("UltimateCharacter", Config.CharacterOrder[1])
	end
	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end
end

Players.PlayerAdded:Connect(onPlayer)
for _, player in ipairs(Players:GetPlayers()) do
	onPlayer(player)
end
Players.PlayerRemoving:Connect(function(player)
	lastRequest[player] = nil
end)

Combat.Request.OnServerEvent:Connect(function(player: Player, action: any, arg: any)
	if typeof(action) ~= "string" then
		return
	end
	local now = os.clock()
	if action ~= "Block" then
		if now - (lastRequest[player] or 0) < Config.RequestGap then
			return
		end
		lastRequest[player] = now
	end
	local character = player.Character
	if not character or not Combat.Alive(character) then
		return
	end

	if action == "Select" then
		if typeof(arg) == "string" and Config.Characters[arg] and not character:GetAttribute("Awakened") and not character:GetAttribute("Busy") then
			player:SetAttribute("UltimateCharacter", arg)
		end
	elseif action == "Awaken" then
		task.spawn(awaken, player, character)
	elseif action == "Move" then
		if typeof(arg) == "number" and arg % 1 == 0 and arg >= 1 and arg <= 4 then
			task.spawn(runMove, player, character, arg)
		end
	elseif action == "Block" then
		local on = arg == true
		if on and (character:GetAttribute("Busy") or Combat.IsStunned(character)) then
			return
		end
		character:SetAttribute("Blocking", on)
	end
end)

print("[AwakenedServer] ready · G awaken · 1-4 ultimates · F block")

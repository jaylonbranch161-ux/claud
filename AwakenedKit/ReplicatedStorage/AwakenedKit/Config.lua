--[[
	Config   (ReplicatedStorage > AwakenedKit > Config)   -- ModuleScript

	Every number for the awakened ultimates lives here. The server (hit timings, damage, cooldowns)
	and every client (poses, VFX, camera) read the same table, so they always line up.
	Change numbers here, not in the other scripts.
]]

local Config = {}

-- Keys ---------------------------------------------------------------------------------------------
Config.Keys = {
	Awaken = Enum.KeyCode.G,
	Block = Enum.KeyCode.F,
	Slots = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four },
}

-- General ------------------------------------------------------------------------------------------
Config.TestMode = true -- true = every cooldown is cut to 25% so you can test quickly. Set false for the real game.
Config.AwakenDuration = 75 -- seconds you stay awakened
Config.AwakenCooldown = 20 -- seconds after the awakening ends before G works again
Config.RequestGap = 0.1 -- anti-spam: minimum seconds between two key requests from one player
Config.AnimationFolder = "UltimateAnimations" -- ReplicatedStorage folder the command-bar script builds

Config.Colors = {
	Kakuja = Color3.fromRGB(235, 30, 55),
	KakujaDark = Color3.fromRGB(45, 6, 12),
	Flesh = Color3.fromRGB(105, 12, 24),
	Yukoku = Color3.fromRGB(255, 205, 60),
	YukokuHot = Color3.fromRGB(255, 125, 30),
	Crimson = Color3.fromRGB(220, 30, 60),
	White = Color3.fromRGB(255, 255, 255),
	Heal = Color3.fromRGB(110, 255, 140),
	Guard = Color3.fromRGB(130, 200, 255),
	Rock = Color3.fromRGB(78, 72, 70),
	Scorch = Color3.fromRGB(24, 20, 22),
	Smoke = Color3.fromRGB(120, 112, 116),
	Lightning = Color3.fromRGB(200, 235, 255),
	Blood = Color3.fromRGB(150, 0, 20),
}

-- Characters ---------------------------------------------------------------------------------------
Config.CharacterOrder = { "Kaneki", "BlackRabbit" }

Config.Characters = {
	Kaneki = {
		Display = "Eye Patch Kaneki",
		Color = Config.Colors.Kakuja,
		Gear = "Kakuja", -- AwakenedGear builds the half Kakuja mask + Centipede Kagune
		Awaken = "KakujaAwaken", -- visual + animation name
		CutsceneTime = 3.2,
		CrackAt = 1.2, -- finger crack
		AttachAt = 1.9, -- mask + kagune attach (Motor6D)
		WalkBoost = 1.2,
		Moves = { "Rampage", "KakujaBlitz", "BloodRoar", "CalamityExecution" },
	},
	BlackRabbit = {
		Display = "Black Rabbit",
		Color = Config.Colors.Yukoku,
		Gear = "Yukoku", -- AwakenedGear builds the blazing Yukoku wings + rabbit mask
		Awaken = "YukokuAwaken",
		CutsceneTime = 3.4,
		AttachAt = 1.8,
		WalkBoost = 1.45,
		Moves = { "MeteorCrystalRain", "BlazingWingDash", "NovaBurst", "CrimsonEclipse" },
	},
}

-- Moves --------------------------------------------------------------------------------------------
-- Times are seconds from the moment the move starts. The animation keyframes in the command-bar
-- script were built around these exact times (wind-up ends -> snap -> impact).
Config.Moves = {
	-- EYE PATCH KANEKI · KAKUJA -------------------------------------------------------------------
	Rampage = {
		Display = "Rampage",
		Cooldown = 11,
		-- Kaneki plunges his hands into the ground; his kagune burrows and ERUPTS in a snaking line of pillars,
		-- then both centipede tails come down together on the last pillar.
		Windup = 0.40, -- plunge
		Eruptions = 6,
		EruptStart = 0.45,
		EruptGap = 0.10,
		EruptRadius = 5,
		EruptDamage = 4,
		EruptLaunch = 22,
		PathLength = 16, -- the pillars march this far forward
		PathSway = 4, -- and snake left/right this much
		SlamAt = 1.30,
		SlamAhead = 14,
		SlamRadius = 12,
		SlamDamage = 16,
		Stun = 1.2,
		Launch = 35,
		BreaksBlock = true,
	},
	KakujaBlitz = {
		Display = "Kakuja Blitz",
		Cooldown = 9,
		Range = 60,
		-- Three red-blur blinks around the nearest enemy (left, right, behind), each leaving a crescent cut
		-- hanging in the air; Kaneki turns away and every cut detonates at once, launching them.
		Blinks = { 0.15, 0.32, 0.49 },
		SlashDelay = 0.07, -- slash lands this long after each blink
		BlinkRadius = 3.6,
		SlashDamage = 3,
		DetonateAt = 0.80,
		DetonateDamage = 15,
		LaunchUp = 70,
		Stun = 1.4,
		MissRefund = 0.5,
	},
	BloodRoar = {
		Display = "Blood Roar",
		Cooldown = 16,
		Windup = 0.6, -- inhale
		-- A forward cone of sound waves hits hard; everyone else close by gets a weaker shove.
		ConeRange = 26,
		ConeAngle = 70, -- half-angle in degrees
		ConeDamage = 14,
		ConeKnockback = 95,
		Radius = 12,
		Damage = 6,
		Knockback = 40,
		Heal = 0.15, -- 15% of max HP
		Stun = 0.8,
	},
	CalamityExecution = {
		Display = "Calamity Execution",
		Cooldown = 30,
		Cinematic = true,
		GrabRange = 14,
		GrabTime = 0.35,
		Duration = 4.0, -- cinematic length after the grab lands
		LiftEnd = 0.8,
		StabStart = 0.8,
		Stabs = 12,
		StabGap = 0.175,
		StabDamage = 2.5,
		RiseStart = 2.9,
		DropStart = 3.52,
		SlamAt = 3.6,
		SlamDamage = 25,
		MissRefund = 0.5,
	},

	-- BLACK RABBIT · YUKOKU -----------------------------------------------------------------------
	MeteorCrystalRain = {
		Display = "Meteor Crystal Rain",
		Cooldown = 14,
		-- She leaps up and draws a spinning crystal sigil in the sky over the target area; crystals form in it and
		-- fall in three ring-shaped waves, then one giant crystal drops in the centre.
		RiseTime = 0.5,
		Height = 34,
		AimDistance = 24,
		Radius = 24,
		Waves = { 0.9, 1.4, 1.9 },
		ShardsPerWave = 6,
		FallTime = 0.45,
		ShardRadius = 6,
		ShardDamage = 4,
		BigAt = 2.4,
		BigFallTime = 0.5,
		BigRadius = 10,
		BigDamage = 12,
		LandAt = 3.0,
		LandTime = 0.35,
	},
	BlazingWingDash = {
		Display = "Blazing Wing Dash",
		Cooldown = 9,
		-- A Z-shaped 3-step dash (3 x a normal 20-stud dash), lightning at every corner, a burning trail behind.
		Windup = 0.15,
		BaseDistance = 20,
		Multiplier = 3,
		SegmentTime = 0.14,
		TurnTime = 0.06,
		ZigAngle = 32, -- degrees left/right of your facing
		PassDamage = 6,
		TrailLife = 3,
		TrailTick = 0.5,
		TrailDamage = 4,
		TrailWidth = 6,
	},
	NovaBurst = {
		Display = "Nova Burst",
		Cooldown = 12,
		-- A crystal shell grows around her, then shatters outward while lightning arcs race along the ground.
		Windup = 0.55,
		Radius = 18,
		Damage = 18,
		Knockback = 90,
		Stun = 1.0,
		BreaksBlock = true,
		Arcs = 8,
		ArcLength = 20,
		ArcWidth = 3,
		ArcDamage = 6,
	},
	CrimsonEclipse = {
		Display = "Crimson Eclipse",
		Cooldown = 30,
		Cinematic = true,
		Range = 40,
		DashTime = 0.35,
		DashDamage = 6,
		Duration = 5.2, -- cinematic length after the freeze
		ChargeAt = 1.2,
		BeamAt = 3.0,
		BeamEnd = 4.4,
		BeamTick = 0.1,
		BeamTickDamage = 2,
		FinalDamage = 20,
		MissRefund = 0.5,
	},
}

Config.Block = {
	Reduction = 0.8, -- blocked hits deal 20%
	WalkSpeed = 8,
	GuardBreakStun = 1.5,
}

-- Black-and-white anime flash on heavy slams and the final hit of each ult 4.
Config.Flash = {
	Duration = 0.06,
	MinGap = 0.25, -- never flash more often than this (photosensitivity)
	Range = 90,
}

-- Sounds. The rbxasset sounds ship with every Roblox install so they work with zero uploads.
-- Swap any id for your own "rbxassetid://123..." when you have better sounds.
Config.Sounds = {
	Punch = { Id = "rbxasset://sounds/collide.wav", Volume = 0.9 },
	Slash = { Id = "rbxasset://sounds/swordslash.wav", Volume = 0.8 },
	Whoosh = { Id = "rbxasset://sounds/swordlunge.wav", Volume = 0.7 },
	Crack = { Id = "rbxasset://sounds/collide.wav", Volume = 0.5 },
	Boom = { Id = "rbxasset://sounds/collide.wav", Volume = 1.0, Pitch = 0.45 },
	Shatter = { Id = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.5, Pitch = 1.6 },
	Beam = { Id = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.6, Pitch = 0.6 },
}

function Config.Cooldown(name: string): number
	local move = Config.Moves[name]
	local seconds = move and move.Cooldown or 0
	if Config.TestMode then
		seconds *= 0.25
	end
	return seconds
end

return Config

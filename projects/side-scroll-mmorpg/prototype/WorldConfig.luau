-- Solbaram. Shared map geometry, art and action definitions.
-- Coordinates use studs on a flat XY plane; Y is feet height.
local Config = {
	Bounds = {
		Left = -32,
		Right = 32,
	},
	Platforms = {
		{ Id = "LOWER_MEADOW", Left = -32, Right = 32, Top = 0 },
		{ Id = "MIDDLE_RIDGE", Left = -12, Right = 31, Top = 6, Drop = true },
		{ Id = "UPPER_LEDGE", Left = -31, Right = 0, Top = 12, Drop = true },
	},
	Ladders = {
		{ Id = "LOWER_VINE", X = 8, Low = 0, High = 6 },
		{ Id = "UPPER_VINE", X = -8, Low = 6, High = 12 },
	},
	Anchors = {
		PlayerSpawn = { X = -22, Y = 0 },
		LowerLadderFoot = { X = 8, Y = 0 },
		LowerLadderTop = { X = 8, Y = 6 },
		UpperLadderFoot = { X = -8, Y = 6 },
		UpperLadderTop = { X = -8, Y = 12 },
		MonsterSpawn = { X = -13, Y = 0 },
	},
	Movement = {
		Speed = 10,
		Gravity = 54,
		JumpSpeed = 27,
		ClimbSpeed = 7.5,
		BodyHalfWidth = 0.42,
	},
	InteractRange = 3.8,
	Actions = {
		Attack = { Cooldown = 0.42, Cost = 0, Range = 4.8, Bonus = 0, Duration = 0.22 },
		Skill = { Cooldown = 3.4, Cost = 18, Range = 6.2, Bonus = 18, Duration = 0.28 },
		Arc = { Cooldown = 7, Cost = 30, Range = 7.4, Bonus = 8, Duration = 0.35 },
		Dodge = { Cooldown = 5, Cost = 0, Distance = 4.3, Grace = 0.68 },
	},
	Art = {
		Character = {
			Image = "rbxassetid://115252094729058",
			-- Roblox downscales the uploaded 4x2 sheet to 1024x512; each cell is 256px.
			CellSize = Vector2.new(256, 256),
			Frames = {
				Idle = Vector2.new(0, 0),
				Move = Vector2.new(1, 0),
				Attack = Vector2.new(2, 0),
				Hit = Vector2.new(3, 0),
				IdleLeft = Vector2.new(0, 1),
				MoveLeft = Vector2.new(1, 1),
				AttackLeft = Vector2.new(2, 1),
				HitLeft = Vector2.new(3, 1),
			},
		},
		Traversal = {
			Image = "rbxassetid://130308330109600",
			CellSize = Vector2.new(512, 512),
			Frames = {
				Jump = Vector2.new(0, 0),
				Fall = Vector2.new(1, 0),
				ClimbUp = Vector2.new(0, 1),
				ClimbDown = Vector2.new(1, 1),
			},
		},
		Monster = {
			Image = "rbxassetid://113466496880798",
			-- The 3x2 sheet is downscaled to about 1024x683 on Roblox delivery.
			CellSize = Vector2.new(341, 341),
			Frames = {
				Idle = Vector2.new(0, 0),
				Move = Vector2.new(1, 0),
				Attack = Vector2.new(2, 0),
				Hit = Vector2.new(0, 1),
				Death = Vector2.new(1, 1),
			},
		},
		Weapon = {
			Image = "rbxassetid://122307006309017",
			CellSize = Vector2.new(512, 512),
		},
		Background = {
			Far = "rbxassetid://113099392481980",
			Mid = "rbxassetid://79361414297135",
			Foreground = "rbxassetid://135516847764749",
		},
	},
}

Config.Regions = {
	Village = {
		Name = "솔바람 마을",
		Bounds = { Left = -24, Right = 24 },
		Platforms = { { Id = "VILLAGE_SQUARE", Left = -24, Right = 24, Top = 0 } },
		Ladders = {},
		Spawn = { X = -17, Y = 0 },
		Interactables = {
			{ Id = "Guide", X = -14, Y = 0, Label = "안내자", Icon = "?" },
			{ Id = "Quartermaster", X = -3, Y = 0, Label = "보급 상점", Icon = "상점" },
			{ Id = "Smith", X = 7, Y = 0, Label = "장비 강화", Icon = "강화" },
			{ Id = "FieldGate", X = 18, Y = 0, Label = "솔바람 들판", Icon = "포탈" },
		},
	},
	Field = {
		Name = "솔바람 들판",
		Bounds = Config.Bounds,
		Platforms = Config.Platforms,
		Ladders = Config.Ladders,
		Spawn = Config.Anchors.PlayerSpawn,
		Interactables = {
			{ Id = "FieldReturn", X = -28, Y = 0, Label = "마을 귀환", Icon = "포탈" },
			{ Id = "BossGate", X = 27, Y = 6, Label = "숲 수호자", Icon = "보스" },
		},
	},
	Boss = {
		Name = "숲의 수호자 전당",
		Bounds = { Left = -32, Right = 32 },
		Platforms = { { Id = "BOSS_ARENA", Left = -32, Right = 32, Top = 0 } },
		Ladders = {},
		Spawn = { X = -18, Y = 0 },
		Interactables = {
			{ Id = "BossReturn", X = -29, Y = 0, Label = "들판 복귀", Icon = "포탈" },
		},
	},
}

-- Each spawn owns its own patrol and respawn clock. A player can hunt on the move.
local function spawn(id, kind, x, y)
	local leaf = kind == "leafback"
	return {
		Id = id, Kind = kind, Name = if leaf then "잎등이" else "이끼벌레",
		Region = "Field", X = x, Y = y, MaxHealth = if leaf then 60 else 84,
		AttackDamage = if leaf then 7 else 9, AttackRange = if leaf then 2.1 else 4.6,
		AttackCooldown = if leaf then 1.6 else 2.6,
		PatrolRadius = 1.4, PatrolSpeed = if leaf then 0.9 else 0.55,
		Xp = if leaf then 24 else 32, Gold = if leaf then 3 else 5, RespawnDelay = 7,
	}
end

Config.Enemies = {
	spawn("leafback_lower", "leafback", Config.Anchors.MonsterSpawn.X, 0),
	spawn("leafback_grove", "leafback", -6, 0),
	spawn("leafback_vine", "leafback", 1, 0),
	spawn("moss_middle_a", "moss", 14, 6),
	spawn("moss_middle_b", "moss", 20, 6),
	spawn("moss_upper", "moss", -15, 12),
	spawn("moss_upper_b", "moss", -22, 12),
}

Config.Boss = {
	Id = "forest_warden",
	Name = "숲의 수호자",
	X = 10,
	Y = 0,
	MaxHealth = 650,
	AttackDamage = 22,
	AttackRadius = 9,
	AttackInterval = 3.6,
	TellDuration = 0.85,
	Xp = 160,
	Gold = 40,
}

Config.Progression = {
	Quest1Target = 3,
	Quest1RewardXp = 120,
	Quest1RewardGold = 30,
	Quest2Target = 4,
	Quest2RewardXp = 280,
	Quest2RewardGold = 40,
	BossRewardXp = 160,
	BossRewardGold = 40,
	BasicPotionHeal = 45,
	PotionPrice = 5,
	UpgradeGoldCost = 20,
	UpgradeShardCost = 1,
}

-- Both the prompt and the server resolve the same target, including the floor check.
function Config.nearest(regionName, x, y)
	local closest, distance = nil, Config.InteractRange
	for _, target in ipairs(Config.Regions[regionName].Interactables) do
		local dx, dy = x - target.X, y - target.Y
		local d = math.sqrt(dx * dx + dy * dy)
		if math.abs(dy) <= 2 and d <= distance then
			closest, distance = target, d
		end
	end
	return closest
end

return Config

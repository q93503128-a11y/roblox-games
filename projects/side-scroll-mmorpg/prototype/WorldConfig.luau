-- Named 2D anchors and measured graybox geometry for the disposable P0 slice.
-- Coordinates use studs on a flat XY plane; Y is feet height.
local Config = {
	Version = "p0-graybox-2026-12-31",
	Bounds = {
		Left = -34,
		Right = 34,
	},
	Platforms = {
		{ Id = "LOWER_MEADOW", Left = -32, Right = 14, Top = 0 },
		{ Id = "MIDDLE_RIDGE", Left = 1, Right = 31, Top = 6 },
		{ Id = "UPPER_LEDGE", Left = -31, Right = -5, Top = 12 },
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
		MonsterSpawn = { X = 10, Y = 0 },
	},
	Movement = {
		Speed = 10,
		Gravity = 54,
		JumpSpeed = 27,
		ClimbSpeed = 5.5,
		BodyHalfWidth = 0.42,
	},
	Monster = {
		Name = "잎등이",
		MaxHealth = 60,
		PatrolRadius = 2.4,
		PatrolSpeed = 0.7,
		AttackRange = 3.2,
		AttackCooldown = 1.4,
		AttackDamage = 7,
	},
	Art = {
		Character = {
			Image = "rbxassetid://115252094729058",
			CellSize = Vector2.new(256, 256),
			Frames = {
				Idle = Vector2.new(0, 0),
				Run = Vector2.new(1, 0),
				Attack = Vector2.new(2, 0),
				Hit = Vector2.new(3, 0),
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
			CellSize = Vector2.new(341, 341),
			Frames = {
				Idle = Vector2.new(0, 0),
				Move = Vector2.new(1, 0),
				Attack = Vector2.new(2, 0),
				Hit = Vector2.new(0, 1),
				Defeat = Vector2.new(1, 1),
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
		Platform = {
			Image = "rbxassetid://130539791420652",
			SourceOffset = Vector2.new(0, 74),
			SourceRectSize = Vector2.new(1024, 222),
			TileAspect = 1024 / 222,
			VisualHeightInWorld = 1.45,
		},
	},
}

return Config

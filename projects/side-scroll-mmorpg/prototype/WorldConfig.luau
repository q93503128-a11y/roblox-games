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
}

return Config

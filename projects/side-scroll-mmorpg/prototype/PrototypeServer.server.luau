--!strict
-- Small server-owned 2D simulation. The client owns only presentation and input intent.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config =
	require(ReplicatedStorage:WaitForChild("PrototypeWorldConfig")) :: typeof(require(ReplicatedStorage.PrototypeWorldConfig))
local Simulation =
	require(ReplicatedStorage:WaitForChild("PrototypeWorldSimulation")) :: typeof(require(ReplicatedStorage.PrototypeWorldSimulation))
Players.CharacterAutoLoads = false

local existingRemote = ReplicatedStorage:FindFirstChild("PrototypeNet")
if existingRemote then
	existingRemote:Destroy()
end
local remote = Instance.new("RemoteEvent")
remote.Name = "PrototypeNet"
remote.Parent = ReplicatedStorage

local existingAnchorsFolder = workspace:FindFirstChild("PrototypeAnchors")
if existingAnchorsFolder then
	existingAnchorsFolder:Destroy()
end
local anchorsFolder = Instance.new("Folder")
anchorsFolder.Name = "PrototypeAnchors"
anchorsFolder.Parent = workspace

for name, position in pairs(Config.Anchors) do
	local anchor = Instance.new("Vector3Value")
	anchor.Name = name
	anchor.Value = Vector3.new(position.X, position.Y, 0)
	anchor.Parent = anchorsFolder
end

local states: { [Player]: any } = {}
local joinOrder = 0
local monster = {
	x = Config.Anchors.MonsterSpawn.X,
	y = Config.Anchors.MonsterSpawn.Y,
	hp = Config.Monster.MaxHealth,
	maxHp = Config.Monster.MaxHealth,
	flashUntil = 0,
	attackUntil = 0,
	nextAttackAt = 0,
	respawnAt = 0,
}

local function worldPacket()
	return {
		version = Config.Version,
		bounds = Config.Bounds,
		platforms = Config.Platforms,
		ladders = Config.Ladders,
		anchors = Config.Anchors,
		monster = {
			name = Config.Monster.Name,
			maxHp = Config.Monster.MaxHealth,
		},
	}
end

local function playerPacket(player: Player, state)
	return {
		userId = player.UserId,
		name = player.DisplayName,
		x = state.x,
		y = state.y,
		hp = state.hp,
		maxHp = state.maxHp,
		facing = state.facing,
		action = state.action,
		equipped = state.equipped,
		hurt = state.hitUntil > os.clock(),
		attacking = state.attackUntil > os.clock(),
	}
end

local function snapshot()
	local list = {}
	for player, state in pairs(states) do
		if player.Parent == Players then
			table.insert(list, playerPacket(player, state))
		end
	end
	return {
		players = list,
		monster = {
			x = monster.x,
			y = monster.y,
			hp = monster.hp,
			maxHp = monster.maxHp,
			flashUntil = monster.flashUntil,
			attackUntil = monster.attackUntil,
		},
		serverTime = workspace:GetServerTimeNow(),
	}
end

local function sendSnapshot()
	remote:FireAllClients("Snapshot", snapshot())
end

local function createState(player: Player)
	if states[player] then
		return
	end
	joinOrder += 1
	local spawn = Config.Anchors.PlayerSpawn
	states[player] = {
		x = spawn.X - math.max(0, joinOrder - 1) * 1.4,
		y = spawn.Y,
		vx = 0,
		vy = 0,
		hp = 100,
		maxHp = 100,
		facing = 1,
		action = "idle",
		equipped = 0,
		grounded = true,
		onLadder = false,
		ladderId = nil,
		dropPlatformId = nil,
		dropTimer = 0,
		hitUntil = 0,
		nextAttackAt = 0,
		attackUntil = 0,
		nextSkillAt = 0,
		nextJumpAt = 0,
		nextMonsterHitAt = 0,
		lastInputAt = 0,
		respawnAt = 0,
		input = { left = false, right = false, up = false, down = false },
	}
end

local function damageMonster(player: Player, state, amount: number, range: number)
	local now = os.clock()
	local dx = monster.x - state.x
	local dy = math.abs(monster.y - state.y)
	if monster.hp <= 0 or math.abs(dx) > range or dy > 2.2 then
		remote:FireClient(player, "Miss")
		return
	end
	state.facing = if dx >= 0 then 1 else -1
	monster.hp = math.max(0, monster.hp - amount)
	monster.flashUntil = workspace:GetServerTimeNow() + 0.16
	if monster.hp == 0 then
		monster.respawnAt = now + 2.2
	end
	remote:FireAllClients("Hit", {
		source = player.UserId,
		target = "monster",
		damage = amount,
		hp = monster.hp,
		x = monster.x,
		y = monster.y,
	})
end

remote.OnServerEvent:Connect(function(player: Player, action: any, payload: any)
	local state = states[player]
	if not state or type(action) ~= "string" then
		return
	end
	local now = os.clock()

	if action == "Ready" then
		remote:FireClient(player, "Init", worldPacket())
		remote:FireClient(player, "Snapshot", snapshot())
	elseif action == "Input" and type(payload) == "table" then
		if now - state.lastInputAt < 0.015 then
			return
		end
		state.lastInputAt = now
		state.input.left = payload.left == true
		state.input.right = payload.right == true
		state.input.up = payload.up == true
		state.input.down = payload.down == true
	elseif action == "Jump" then
		if now < state.nextJumpAt then
			return
		end
		state.nextJumpAt = now + 0.12
		if state.onLadder then
			state.onLadder = false
			state.ladderId = nil
			state.vy = Config.Movement.JumpSpeed * 0.72
			state.grounded = false
		elseif state.grounded and state.input.down then
			local platform = Simulation.platformAt(Config, state.x, state.y)
			if platform then
				state.dropPlatformId = platform.Id
				state.dropTimer = 0.48
				state.y -= 0.18
				state.vy = -4
				state.grounded = false
			end
		elseif state.grounded then
			state.vy = Config.Movement.JumpSpeed
			state.grounded = false
		end
	elseif action == "Attack" then
		if now >= state.nextAttackAt then
			state.nextAttackAt = now + 0.42
			state.attackUntil = now + 0.16
			damageMonster(player, state, 12, 4.6)
		end
	elseif action == "Skill" then
		if now >= state.nextSkillAt then
			state.nextSkillAt = now + 3.0
			state.attackUntil = now + 0.24
			damageMonster(player, state, 26, 5.5)
		end
	elseif action == "Equip" then
		state.equipped = if state.equipped == 0 then 1 else 0
	end
end)

local function updatePlayer(player: Player, state, dt: number, now: number)
	Simulation.step(Config, state, dt, now)
	if state.respawnAt > 0 then
		return
	end

	local sameFloor = math.abs(state.y - monster.y) < 1.6
	if
		monster.hp > 0
		and sameFloor
		and math.abs(state.x - monster.x) < Config.Monster.AttackRange
		and now >= state.nextMonsterHitAt
	then
		state.nextMonsterHitAt = now + Config.Monster.AttackCooldown
		monster.attackUntil = workspace:GetServerTimeNow() + 0.24
		state.hp = math.max(0, state.hp - Config.Monster.AttackDamage)
		state.hitUntil = now + 0.18
		if state.hp == 0 then
			state.respawnAt = now + 1.0
		end
		remote:FireAllClients("Hit", {
			source = 0,
			target = tostring(player.UserId),
			damage = Config.Monster.AttackDamage,
			hp = state.hp,
			x = state.x,
			y = state.y,
		})
	end
end

local snapshotElapsed = 0
RunService.Heartbeat:Connect(function(dt)
	local clampedDt = math.min(dt, 1 / 20)
	local now = os.clock()
	monster.x = Config.Anchors.MonsterSpawn.X + math.sin(now * Config.Monster.PatrolSpeed) * Config.Monster.PatrolRadius
	if monster.hp <= 0 and monster.respawnAt > 0 and now >= monster.respawnAt then
		monster.hp = monster.maxHp
		monster.respawnAt = 0
	end
	for player, state in pairs(states) do
		if player.Parent == Players then
			updatePlayer(player, state, clampedDt, now)
		end
	end
	snapshotElapsed += clampedDt
	if snapshotElapsed >= 1 / 15 then
		snapshotElapsed = 0
		sendSnapshot()
	end
end)

local function addPlayer(player: Player)
	createState(player)
	remote:FireClient(player, "Init", worldPacket())
end

Players.PlayerAdded:Connect(addPlayer)
Players.PlayerRemoving:Connect(function(player)
	states[player] = nil
end)
for _, player in ipairs(Players:GetPlayers()) do
	addPlayer(player)
end

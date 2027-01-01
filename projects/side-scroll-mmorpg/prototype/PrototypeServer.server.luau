-- Server-owned P0 world, combat, quest and item state. The client sends intent only.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("PrototypeWorldConfig"))
local Simulation = require(ReplicatedStorage:WaitForChild("PrototypeWorldSimulation"))
Players.CharacterAutoLoads = false

local existingRemote = ReplicatedStorage:FindFirstChild("PrototypeNet")
local remote: RemoteEvent
if existingRemote and existingRemote:IsA("RemoteEvent") then
	remote = existingRemote
else
	if existingRemote then
		existingRemote:Destroy()
	end
	remote = Instance.new("RemoteEvent")
	remote.Name = "PrototypeNet"
	remote.Parent = ReplicatedStorage
end

local oldAnchors = workspace:FindFirstChild("PrototypeAnchors")
if oldAnchors then
	oldAnchors:Destroy()
end
local anchorsFolder = Instance.new("Folder")
anchorsFolder.Name = "PrototypeAnchors"
anchorsFolder.Parent = workspace
for regionName, region in pairs(Config.Regions) do
	local regionFolder = Instance.new("Folder")
	regionFolder.Name = regionName
	regionFolder.Parent = anchorsFolder
	for _, target in ipairs(region.Interactables) do
		local anchor = Instance.new("Vector3Value")
		anchor.Name = target.Id
		anchor.Value = Vector3.new(target.X, target.Y, 0)
		anchor.Parent = regionFolder
	end
	local spawn = Instance.new("Vector3Value")
	spawn.Name = "Spawn"
	spawn.Value = Vector3.new(region.Spawn.X, region.Spawn.Y, 0)
	spawn.Parent = regionFolder
end

local itemDefs = {
	potion_basic = { name = "회복 물약", kind = "consumable" },
	weapon_practice = { name = "수련 장검", kind = "weapon", artColumn = 0, attack = 18 },
	weapon_warden = { name = "수호자의 검", kind = "weapon", artColumn = 1, attack = 30 },
	forest_shard = { name = "숲의 파편", kind = "material" },
	forest_seal = { name = "숲의 인장", kind = "material" },
}

local states: { [Player]: any } = {}
local joinOrder = 0
local enemies = {}
for index, definition in ipairs(Config.Enemies) do
	table.insert(enemies, {
		id = definition.Id,
		kind = definition.Kind,
		name = definition.Name,
		region = definition.Region,
		spawnX = definition.X,
		x = definition.X,
		y = definition.Y,
		maxHp = definition.MaxHealth,
		hp = definition.MaxHealth,
		attackDamage = definition.AttackDamage,
		attackRange = definition.AttackRange,
		attackCooldown = definition.AttackCooldown,
		patrolRadius = definition.PatrolRadius,
		patrolSpeed = definition.PatrolSpeed,
		phase = index * 0.9,
		xp = definition.Xp,
		gold = definition.Gold,
		respawnDelay = definition.RespawnDelay,
		flashUntil = 0,
		attackUntil = 0,
		telegraphUntil = 0,
		attackResolveAt = 0,
		nextAttackAt = 0,
		respawnAt = 0,
	})
end

local boss = {
	active = false,
	x = Config.Boss.X,
	y = Config.Boss.Y,
	hp = Config.Boss.MaxHealth,
	maxHp = Config.Boss.MaxHealth,
	flashUntil = 0,
	attackUntil = 0,
	telegraphUntil = 0,
	attackResolveAt = 0,
	nextAttackAt = 0,
	respawnAt = 0,
}

local function sendNotice(player: Player, text: string, tone: string?)
	remote:FireClient(player, "Notice", { text = text, tone = tone or "normal" })
end

local function fireRegion(regionName: string, message: string, payload)
	for player, state in pairs(states) do
		if player.Parent == Players and state.region == regionName then
			remote:FireClient(player, message, payload)
		end
	end
end

local function addItem(state, id: string, amount: number)
	state.inventory[id] = math.max(0, (state.inventory[id] or 0) + amount)
	if state.inventory[id] == 0 then
		state.inventory[id] = nil
	end
end

local function addExperience(player: Player, state, amount: number)
	state.xp += amount
	local levelUps = 0
	while state.xp >= state.xpToNext do
		state.xp -= state.xpToNext
		state.level += 1
		levelUps += 1
		state.maxHp += 10
		state.maxMp += 5
		state.hp = math.min(state.maxHp, state.hp + 20)
		state.mp = math.min(state.maxMp, state.mp + 10)
		state.xpToNext = 80 + state.level * 40
	end
	if levelUps > 0 then
		sendNotice(player, string.format("레벨 업! Lv.%d", state.level), "level")
	end
end

local function addGold(state, amount: number)
	state.gold = math.max(0, state.gold + amount)
end

local function questPacket(state)
	if not state.q1Accepted then
		return { id = "Q01", title = "첫 사냥 준비", objective = "안내자에게 사냥 의뢰를 받으세요", progress = 0, target = 1 }
	elseif not state.q1Complete then
		return {
			id = "Q01",
			title = "잎등이 토벌",
			objective = "잎등이 처치",
			progress = state.q1Kills,
			target = Config.Progression.Quest1Target,
		}
	elseif not state.q2Accepted then
		return { id = "Q02", title = "들판의 위협", objective = "마을 안내자와 다시 대화하세요", progress = 0, target = 1 }
	elseif not state.q2Complete then
		return {
			id = "Q02",
			title = "이끼벌레 토벌",
			objective = "이끼벌레 처치",
			progress = state.q2Kills,
			target = Config.Progression.Quest2Target,
		}
	elseif not state.bossRewardClaimed then
		return { id = "Q03", title = "숲의 수호자", objective = "수호자 전당에서 보스를 처치하세요", progress = 0, target = 1 }
	end
	return { id = "DONE", title = "초록 들판의 수호자", objective = "마을로 돌아가 모험을 이어가세요", progress = 1, target = 1 }
end

local function inventoryPacket(state)
	local packet = {}
	for id, quantity in pairs(state.inventory) do
		local definition = itemDefs[id]
		if definition and quantity > 0 then
			table.insert(packet, {
				id = id,
				name = definition.name,
				kind = definition.kind,
				quantity = quantity,
				equipped = state.weaponId == id,
				upgrade = if state.weaponId == id then state.weaponUpgrade else 0,
			})
		end
	end
	table.sort(packet, function(a, b)
		if a.kind == b.kind then
			return a.name < b.name
		end
		return a.kind < b.kind
	end)
	return packet
end

local function playerPacket(player: Player, state)
	local weapon = itemDefs[state.weaponId or ""]
	return {
		userId = player.UserId,
		name = player.DisplayName,
		region = state.region,
		x = state.x,
		y = state.y,
		hp = state.hp,
		maxHp = state.maxHp,
		mp = state.mp,
		maxMp = state.maxMp,
		level = state.level,
		xp = state.xp,
		xpToNext = state.xpToNext,
		gold = state.gold,
		shards = state.inventory.forest_shard or 0,
		facing = state.facing,
		action = state.action,
		weaponId = state.weaponId,
		weaponColumn = if weapon then (weapon.artColumn or 0) + state.weaponUpgrade else -1,
		hurt = state.hitUntil > os.clock(),
		attacking = state.attackUntil > os.clock(),
		quest = questPacket(state),
		inventory = inventoryPacket(state),
	}
end

local function enemyPacket(enemy)
	return {
		id = enemy.id,
		kind = enemy.kind,
		name = enemy.name,
		x = enemy.x,
		y = enemy.y,
		hp = enemy.hp,
		maxHp = enemy.maxHp,
		flashUntil = enemy.flashUntil,
		attackUntil = enemy.attackUntil,
		telegraphUntil = enemy.telegraphUntil,
		dead = enemy.hp <= 0,
	}
end

local function snapshot(regionName: string)
	local regionPlayers = {}
	for player, state in pairs(states) do
		if player.Parent == Players and state.region == regionName then
			table.insert(regionPlayers, playerPacket(player, state))
		end
	end
	local visibleEnemies = {}
	for _, enemy in ipairs(enemies) do
		if enemy.region == regionName then
			table.insert(visibleEnemies, enemyPacket(enemy))
		end
	end
	if regionName == "Boss" and boss.active then
		table.insert(visibleEnemies, {
			id = Config.Boss.Id,
			kind = "boss",
			name = Config.Boss.Name,
			x = boss.x,
			y = boss.y,
			hp = boss.hp,
			maxHp = boss.maxHp,
			flashUntil = boss.flashUntil,
			attackUntil = boss.attackUntil,
			telegraphUntil = boss.telegraphUntil,
			dead = boss.hp <= 0,
		})
	end
	return { region = regionName, players = regionPlayers, enemies = visibleEnemies, serverTime = workspace:GetServerTimeNow() }
end

local function worldPacket(regionName: string)
	local region = Config.Regions[regionName]
	return {
		region = regionName,
		name = region.Name,
		bounds = region.Bounds,
		platforms = region.Platforms,
		ladders = region.Ladders,
		interactables = region.Interactables,
	}
end

local function sendSnapshot(player: Player, state)
	remote:FireClient(player, "Snapshot", snapshot(state.region))
end

local function createState(player: Player)
	if states[player] then
		return
	end
	joinOrder += 1
	local spawn = Config.Regions.Village.Spawn
	states[player] = {
		region = "Village",
		x = spawn.X - math.max(0, joinOrder - 1) * 1.4,
		y = spawn.Y,
		vx = 0,
		vy = 0,
		hp = 100,
		maxHp = 100,
		mp = 80,
		maxMp = 80,
		level = 1,
		xp = 0,
		xpToNext = 120,
		gold = 0,
		facing = 1,
		action = "idle",
		weaponId = nil,
		weaponUpgrade = 0,
		inventory = { potion_basic = 2 },
		q1Accepted = false,
		q1Kills = 0,
		q1Complete = false,
		q2Accepted = false,
		q2Kills = 0,
		q2Complete = false,
		bossRewardClaimed = false,
		grounded = true,
		onLadder = false,
		ladderId = nil,
		dropPlatformId = nil,
		dropTimer = 0,
		hitUntil = 0,
		invulnerableUntil = 0,
		nextAttackAt = 0,
		attackUntil = 0,
		nextSkillAt = 0,
		nextArcAt = 0,
		nextDodgeAt = 0,
		nextJumpAt = 0,
		lastInputAt = 0,
		respawnAt = 0,
		input = { left = false, right = false, up = false, down = false },
	}
end

local function setRegion(player: Player, state, regionName: string)
	local region = Config.Regions[regionName]
	if not region then
		return
	end
	state.region = regionName
	state.x = region.Spawn.X
	state.y = region.Spawn.Y
	state.vx = 0
	state.vy = 0
	state.grounded = true
	state.onLadder = false
	state.ladderId = nil
	state.input = { left = false, right = false, up = false, down = false }
	state.action = "idle"
	if regionName == "Boss" then
		boss.active = true
		if boss.hp <= 0 and boss.respawnAt <= os.clock() then
			boss.hp = boss.maxHp
		end
	end
	remote:FireClient(player, "Region", worldPacket(regionName))
	sendNotice(player, "이동: " .. region.Name, "region")
end

local function awardMonsterKill(player: Player, state, enemy)
	addExperience(player, state, enemy.xp)
	addGold(state, enemy.gold)
	state.totalKills = (state.totalKills or 0) + 1
	if enemy.kind == "leafback" and state.q1Accepted and not state.q1Complete then
		state.q1Kills += 1
		if state.q1Kills >= Config.Progression.Quest1Target then
			state.q1Complete = true
			addExperience(player, state, Config.Progression.Quest1RewardXp)
			addGold(state, Config.Progression.Quest1RewardGold)
			addItem(state, "weapon_practice", 1)
			addItem(state, "forest_shard", 1)
			sendNotice(player, "의뢰 완료 · 수련 장검과 숲의 파편 획득", "reward")
		end
	elseif enemy.kind == "moss" and state.q2Accepted and not state.q2Complete then
		state.q2Kills += 1
		if state.q2Kills >= Config.Progression.Quest2Target then
			state.q2Complete = true
			addExperience(player, state, Config.Progression.Quest2RewardXp)
			addGold(state, Config.Progression.Quest2RewardGold)
			addItem(state, "forest_seal", 1)
			sendNotice(player, "의뢰 완료 · 숲 수호자의 전당이 열렸습니다", "reward")
		end
	end
	if state.totalKills % 2 == 0 then
		addItem(state, "potion_basic", 1)
		sendNotice(player, "회복 물약을 획득했습니다", "loot")
	end
	remote:FireClient(player, "Gain", { xp = enemy.xp, gold = enemy.gold })
end

local function damageEnemy(player: Player, state, enemy, amount: number, range: number)
	if enemy.hp <= 0 or enemy.region ~= state.region then
		return false
	end
	local dx = enemy.x - state.x
	if math.abs(dx) > range or math.abs(enemy.y - state.y) > 2.2 then
		return false
	end
	state.facing = if dx >= 0 then 1 else -1
	enemy.hp = math.max(0, enemy.hp - amount)
	enemy.flashUntil = workspace:GetServerTimeNow() + 0.18
	if enemy.hp == 0 then
		enemy.respawnAt = os.clock() + enemy.respawnDelay
		awardMonsterKill(player, state, enemy)
	end
	fireRegion(enemy.region, "Hit", {
		source = player.UserId,
		target = enemy.id,
		damage = amount,
		hp = enemy.hp,
		x = enemy.x,
		y = enemy.y,
	})
	return true
end

local function damageBoss(player: Player, state, amount: number, range: number)
	if state.region ~= "Boss" or not boss.active or boss.hp <= 0 then
		return false
	end
	local dx = boss.x - state.x
	if math.abs(dx) > range or math.abs(boss.y - state.y) > 2.2 then
		return false
	end
	state.facing = if dx >= 0 then 1 else -1
	boss.hp = math.max(0, boss.hp - amount)
	boss.flashUntil = workspace:GetServerTimeNow() + 0.18
	if boss.hp == 0 then
		boss.respawnAt = os.clock() + 20
		boss.telegraphUntil = 0
		if not state.bossRewardClaimed then
			state.bossRewardClaimed = true
			addExperience(player, state, Config.Progression.BossRewardXp)
			addGold(state, Config.Progression.BossRewardGold)
			addItem(state, "weapon_warden", 1)
			addItem(state, "forest_seal", 1)
			sendNotice(player, "수호자 처치 · 수호자의 검과 숲의 인장 획득", "reward")
		end
	end
	fireRegion("Boss", "Hit", {
		source = player.UserId,
		target = Config.Boss.Id,
		damage = amount,
		hp = boss.hp,
		x = boss.x,
		y = boss.y,
	})
	return true
end

local function equippedAttack(state)
	local definition = itemDefs[state.weaponId or ""]
	if not definition then
		return 10
	end
	return definition.attack + (if state.weaponId == "weapon_practice" then state.weaponUpgrade * 5 else 0)
end

local function damageTargets(player: Player, state, amount: number, range: number, areaAttack: boolean?)
	local hit = false
	if state.region == "Boss" then
		hit = damageBoss(player, state, amount, range)
	else
		for _, enemy in ipairs(enemies) do
			if damageEnemy(player, state, enemy, amount, range) then
				hit = true
				if not areaAttack then
					break
				end
			end
		end
	end
	if not hit then
		remote:FireClient(player, "Miss")
	end
end

local function nearestInteractable(state)
	local region = Config.Regions[state.region]
	local best = nil
	local bestDistance = 4.2
	for _, target in ipairs(region.Interactables) do
		local dx = target.X - state.x
		local dy = math.abs(target.Y - state.y)
		local distance = math.sqrt(dx * dx + dy * dy)
		if dy <= 2 and distance <= bestDistance then
			best = target
			bestDistance = distance
		end
	end
	return best
end

local function interact(player: Player, state)
	local target = nearestInteractable(state)
	if not target then
		sendNotice(player, "가까이 다가가서 상호작용하세요", "hint")
		return
	end
	if target.Id == "Guide" then
		if not state.q1Accepted then
			state.q1Accepted = true
			sendNotice(player, "의뢰 수락 · 잎등이 3마리를 처치하세요", "quest")
		elseif state.q1Complete and not state.q2Accepted then
			state.q2Accepted = true
			sendNotice(player, "새 의뢰 · 이끼벌레 4마리를 처치하세요", "quest")
		elseif state.q2Complete then
			sendNotice(player, "숲의 수호자가 기다리고 있어요. 들판 위층 포탈로 가세요.", "quest")
		else
			sendNotice(player, "의뢰 진행: " .. questPacket(state).progress .. "/" .. questPacket(state).target, "quest")
		end
	elseif target.Id == "Quartermaster" then
		remote:FireClient(player, "Open", { screen = "Shop" })
	elseif target.Id == "Smith" then
		remote:FireClient(player, "Open", { screen = "Upgrade" })
	elseif target.Id == "FieldGate" then
		setRegion(player, state, "Field")
	elseif target.Id == "FieldReturn" then
		setRegion(player, state, "Village")
	elseif target.Id == "BossGate" then
		if not state.q2Complete then
			sendNotice(player, "이끼벌레 의뢰를 먼저 완료하세요", "hint")
		else
			setRegion(player, state, "Boss")
		end
	elseif target.Id == "BossReturn" then
		setRegion(player, state, "Field")
	end
end

local function canUseNpc(player: Player, state, targetId: string)
	local target = nearestInteractable(state)
	return state.region == "Village" and target and target.Id == targetId
end

local function createStateAndInit(player: Player)
	createState(player)
	local state = states[player]
	remote:FireClient(player, "Init", worldPacket(state.region))
end

remote.OnServerEvent:Connect(function(player: Player, action: any, payload: any)
	local state = states[player]
	if not state or type(action) ~= "string" then
		return
	end
	local now = os.clock()
	if action == "Ready" then
		remote:FireClient(player, "Init", worldPacket(state.region))
		sendSnapshot(player, state)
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
			local platform = Simulation.platformAt(Config, state.x, state.y, state.region)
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
			state.attackUntil = now + 0.22
			damageTargets(player, state, equippedAttack(state), 4.8)
		end
	elseif action == "Skill" then
		if now >= state.nextSkillAt and state.mp >= 18 then
			state.nextSkillAt = now + 3.4
			state.mp -= 18
			state.attackUntil = now + 0.28
			damageTargets(player, state, equippedAttack(state) + 18, 6.2)
		else
			sendNotice(player, "MP 또는 기술 재사용 대기시간을 확인하세요", "hint")
		end
	elseif action == "Arc" then
		if now >= state.nextArcAt and state.mp >= 30 then
			state.nextArcAt = now + 7
			state.mp -= 30
			state.attackUntil = now + 0.35
			damageTargets(player, state, equippedAttack(state) + 8, 7.4, true)
		else
			sendNotice(player, "MP 또는 기술 재사용 대기시간을 확인하세요", "hint")
		end
	elseif action == "Dodge" then
		if now >= state.nextDodgeAt then
			state.nextDodgeAt = now + 5
			local region = Config.Regions[state.region]
			state.x = math.clamp(state.x + state.facing * 4.3, region.Bounds.Left, region.Bounds.Right)
			state.invulnerableUntil = now + 0.68
			state.attackUntil = now + 0.18
			state.action = "move"
		end
	elseif action == "Interact" then
		interact(player, state)
	elseif action == "OpenInventory" then
		remote:FireClient(player, "Open", { screen = "Inventory" })
	elseif action == "EquipItem" and type(payload) == "table" and type(payload.id) == "string" then
		local definition = itemDefs[payload.id]
		if definition and definition.kind == "weapon" and (state.inventory[payload.id] or 0) > 0 then
			state.weaponId = payload.id
			state.weaponUpgrade = if payload.id == "weapon_practice" then state.weaponUpgrade else 0
			sendNotice(player, definition.name .. " 장착", "equip")
		end
	elseif action == "UsePotion" then
		if (state.inventory.potion_basic or 0) <= 0 then
			sendNotice(player, "회복 물약이 없습니다", "hint")
		elseif state.hp >= state.maxHp then
			sendNotice(player, "HP가 이미 가득 찼습니다", "hint")
		else
			addItem(state, "potion_basic", -1)
			state.hp = math.min(state.maxHp, state.hp + Config.Progression.BasicPotionHeal)
			sendNotice(player, "HP 회복", "heal")
		end
	elseif action == "BuyPotion" then
		if not canUseNpc(player, state, "Quartermaster") then
			sendNotice(player, "보급 상점 가까이에서 이용하세요", "hint")
		elseif state.gold < Config.Progression.PotionPrice then
			sendNotice(player, "Gold가 부족합니다", "hint")
		else
			state.gold -= Config.Progression.PotionPrice
			addItem(state, "potion_basic", 1)
			sendNotice(player, "회복 물약 구매 완료", "loot")
		end
	elseif action == "UpgradeWeapon" then
		local cost = Config.Progression
		if not canUseNpc(player, state, "Smith") then
			sendNotice(player, "대장장이 가까이에서 이용하세요", "hint")
		elseif (state.inventory.weapon_practice or 0) <= 0 then
			sendNotice(player, "강화할 수련 장검이 없습니다", "hint")
		elseif state.weaponUpgrade >= 1 then
			sendNotice(player, "수련 장검은 이미 최대 강화입니다", "hint")
		elseif state.gold < cost.UpgradeGoldCost or (state.inventory.forest_shard or 0) < cost.UpgradeShardCost then
			sendNotice(player, string.format("강화에는 %d Gold와 숲의 파편 1개가 필요합니다", cost.UpgradeGoldCost), "hint")
		else
			state.gold -= cost.UpgradeGoldCost
			addItem(state, "forest_shard", -cost.UpgradeShardCost)
			state.weaponUpgrade = 1
			sendNotice(player, "수련 장검 +1 강화 성공", "reward")
		end
	end
end)

local function damagePlayer(player: Player, state, amount: number, sourceId: string, x: number, y: number)
	local now = os.clock()
	if state.invulnerableUntil > now or state.respawnAt > 0 then
		return
	end
	state.hp = math.max(0, state.hp - amount)
	state.hitUntil = now + 0.22
	state.action = if state.hp <= 0 then "dead" else "hit"
	if state.hp <= 0 then
		state.respawnAt = now + 1.5
		sendNotice(player, "쓰러졌습니다 · 마을에서 회복합니다", "hint")
	end
	fireRegion(state.region, "Hit", {
		source = 0,
		target = tostring(player.UserId),
		damage = amount,
		x = x,
		y = y,
		attacker = sourceId,
	})
end

local function updateEnemyAttacks(player: Player, state, now: number)
	if state.respawnAt > 0 then
		return
	end
	if state.region == "Field" then
		for _, enemy in ipairs(enemies) do
			if enemy.region == state.region and enemy.hp > 0 then
				local dx = math.abs(enemy.x - state.x)
				local sameFloor = math.abs(enemy.y - state.y) < 1.55
				if enemy.kind == "leafback" and sameFloor and dx < enemy.attackRange and now >= enemy.nextAttackAt then
					enemy.nextAttackAt = now + enemy.attackCooldown
					enemy.attackUntil = workspace:GetServerTimeNow() + 0.25
					damagePlayer(player, state, enemy.attackDamage, enemy.id, state.x, state.y)
				elseif enemy.kind == "moss" and sameFloor and dx < enemy.attackRange + 1.5 then
					if enemy.attackResolveAt == 0 and now >= enemy.nextAttackAt then
						enemy.nextAttackAt = now + enemy.attackCooldown
						enemy.telegraphUntil = workspace:GetServerTimeNow() + 0.7
						enemy.attackResolveAt = now + 0.7
					end
					if enemy.attackResolveAt > 0 and now >= enemy.attackResolveAt then
						enemy.attackResolveAt = 0
						enemy.attackUntil = workspace:GetServerTimeNow() + 0.25
						if math.abs(enemy.x - state.x) < enemy.attackRange and math.abs(enemy.y - state.y) < 1.55 then
							damagePlayer(player, state, enemy.attackDamage, enemy.id, state.x, state.y)
						end
					end
				end
			end
		end
	elseif state.region == "Boss" and boss.active and boss.hp > 0 then
		local nowServer = workspace:GetServerTimeNow()
		if boss.attackResolveAt == 0 and now >= boss.nextAttackAt then
			boss.nextAttackAt = now + Config.Boss.AttackInterval
			boss.telegraphUntil = nowServer + Config.Boss.TellDuration
			boss.attackResolveAt = now + Config.Boss.TellDuration
		end
		if boss.attackResolveAt > 0 and now >= boss.attackResolveAt then
			boss.attackResolveAt = 0
			boss.attackUntil = nowServer + 0.42
			if state.grounded and math.abs(boss.x - state.x) < Config.Boss.AttackRadius then
				damagePlayer(player, state, Config.Boss.AttackDamage, Config.Boss.Id, state.x, state.y)
			end
		end
	end
end

local function updatePlayer(player: Player, state, dt: number, now: number)
	local previousRegion = state.region
	Simulation.step(Config, state, dt, now)
	if state.region ~= previousRegion then
		remote:FireClient(player, "Region", worldPacket(state.region))
	end
	if state.respawnAt > 0 then
		return
	end
	state.mp = math.min(state.maxMp, state.mp + dt * 1.2)
	updateEnemyAttacks(player, state, now)
	if state.hitUntil > now then
		state.action = "hit"
	elseif state.attackUntil > now then
		state.action = "attack"
	end
end

local snapshotElapsed = 0
RunService.Heartbeat:Connect(function(dt)
	local clampedDt = math.min(dt, 1 / 20)
	local now = os.clock()
	local nowServer = workspace:GetServerTimeNow()
	for _, enemy in ipairs(enemies) do
		if enemy.hp <= 0 and enemy.respawnAt > 0 and now >= enemy.respawnAt then
			enemy.hp = enemy.maxHp
			enemy.respawnAt = 0
			enemy.attackResolveAt = 0
		elseif enemy.hp > 0 then
			enemy.x = enemy.spawnX + math.sin(now * enemy.patrolSpeed + enemy.phase) * enemy.patrolRadius
		end
	end
	if boss.hp <= 0 and boss.respawnAt > 0 and now >= boss.respawnAt then
		boss.hp = boss.maxHp
		boss.respawnAt = 0
		boss.nextAttackAt = now + 1
	end
	for player, state in pairs(states) do
		if player.Parent == Players then
			updatePlayer(player, state, clampedDt, now)
		end
	end
	snapshotElapsed += clampedDt
	if snapshotElapsed >= 1 / 15 then
		snapshotElapsed = 0
		for player, state in pairs(states) do
			if player.Parent == Players then
				sendSnapshot(player, state)
			end
		end
	end
end)

Players.PlayerAdded:Connect(createStateAndInit)
Players.PlayerRemoving:Connect(function(player)
	states[player] = nil
end)
for _, player in ipairs(Players:GetPlayers()) do
	createStateAndInit(player)
end

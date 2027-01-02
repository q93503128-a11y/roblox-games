-- Deterministic XY movement and one-way platform rules shared by runtime and server checks.
local Simulation = {}

local function regionConfig(config, regionName)
	if config.Regions and regionName and config.Regions[regionName] then
		return config.Regions[regionName]
	end
	return config
end

function Simulation.platformAt(config, x, y, regionName)
	local region = regionConfig(config, regionName)
	for _, platform in ipairs(region.Platforms) do
		if
			math.abs(platform.Top - y) < 0.2
			and x + config.Movement.BodyHalfWidth >= platform.Left
			and x - config.Movement.BodyHalfWidth <= platform.Right
		then
			return platform
		end
	end
	return nil
end

function Simulation.findLadder(config, x, y, regionName)
	local region = regionConfig(config, regionName)
	for _, ladder in ipairs(region.Ladders) do
		if math.abs(x - ladder.X) <= 1.15 and y >= ladder.Low - 0.35 and y <= ladder.High + 0.35 then
			return ladder
		end
	end
	return nil
end

function Simulation.step(config, state, dt, now)
	local region = regionConfig(config, state.region)
	if state.respawnAt > 0 then
		if now >= state.respawnAt then
			state.region = "Village"
			region = regionConfig(config, state.region)
			local spawn = region.Spawn
			state.x = spawn.X
			state.y = spawn.Y
			state.vx = 0
			state.vy = 0
			state.hp = state.maxHp
			state.respawnAt = 0
			state.grounded = true
			state.onLadder = false
			state.ladderId = nil
			state.dropPlatformId = nil
			state.dropTimer = 0
			state.hitUntil = 0
			state.invulnerableUntil = now + 0.75
			state.input = { left = false, right = false, up = false, down = false }
			state.action = "idle"
		end
		return state
	end

	local horizontal = (if state.input.right then 1 else 0) - (if state.input.left then 1 else 0)
	local vertical = (if state.input.up then 1 else 0) - (if state.input.down then 1 else 0)
	if horizontal ~= 0 then
		state.facing = horizontal
	end
	state.vx = horizontal * config.Movement.Speed
	state.x = math.clamp(state.x + state.vx * dt, region.Bounds.Left, region.Bounds.Right)

	if state.dropTimer > 0 then
		state.dropTimer = math.max(0, state.dropTimer - dt)
		if state.dropTimer == 0 then
			state.dropPlatformId = nil
		end
	end

	local ladder = Simulation.findLadder(config, state.x, state.y, state.region)
	local canClimb = ladder and ((vertical > 0 and state.y < ladder.High) or (vertical < 0 and state.y > ladder.Low))
	if ladder and canClimb and state.dropTimer <= 0 and now >= (state.ladderLockUntil or 0) then
		state.x = ladder.X
		state.vx = 0
		state.onLadder = true
		state.ladderId = ladder.Id
		state.grounded = false
		state.vy = 0
		state.y = math.clamp(state.y + vertical * config.Movement.ClimbSpeed * dt, ladder.Low, ladder.High)
		if state.y <= ladder.Low or state.y >= ladder.High then
			state.grounded = Simulation.platformAt(config, state.x, state.y, state.region) ~= nil
			state.onLadder = false
			state.ladderId = nil
		end
	elseif state.onLadder and horizontal == 0 and vertical == 0 then
		state.vy = 0
	elseif state.onLadder then
		state.onLadder = false
		state.ladderId = nil
	else
		state.vy -= config.Movement.Gravity * dt
		local previousY = state.y
		local nextY = previousY + state.vy * dt
		local landing = nil
		if state.vy <= 0 then
			for _, platform in ipairs(region.Platforms) do
				local isDroppedPlatform = state.dropPlatformId == platform.Id and state.dropTimer > 0
				local overlapsX = state.x + config.Movement.BodyHalfWidth >= platform.Left
					and state.x - config.Movement.BodyHalfWidth <= platform.Right
				if not isDroppedPlatform and overlapsX and previousY >= platform.Top and nextY <= platform.Top then
					if not landing or platform.Top > landing.Top then
						landing = platform
					end
				end
			end
		end
		if landing then
			state.y = landing.Top
			state.vy = 0
			state.grounded = true
		else
			state.y = nextY
			state.grounded = false
		end
	end

	if state.y < -12 then
		state.respawnAt = now + 0.6
		state.action = "hit"
		return state
	end

	if state.hp <= 0 then
		state.hp = 0
		state.respawnAt = now + 1.0
	end

	if state.hitUntil > now then
		state.action = "hit"
	elseif state.attackUntil > now then
		state.action = "attack"
	elseif state.onLadder then
		state.action = if vertical == 0 then "climb_idle" elseif vertical > 0 then "climb_up" else "climb_down"
	elseif not state.grounded then
		state.action = if state.vy > 1 then "jump" else "fall"
	elseif math.abs(state.vx) > 0 then
		state.action = "move"
	else
		state.action = "idle"
	end
	return state
end

return Simulation

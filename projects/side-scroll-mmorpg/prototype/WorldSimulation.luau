-- Deterministic XY movement and one-way platform rules shared by runtime and server checks.
local Simulation = {}

function Simulation.platformAt(config, x, y)
	for _, platform in ipairs(config.Platforms) do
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

function Simulation.findLadder(config, x, y)
	for _, ladder in ipairs(config.Ladders) do
		if math.abs(x - ladder.X) <= 0.9 and y >= ladder.Low - 0.35 and y <= ladder.High + 0.35 then
			return ladder
		end
	end
	return nil
end

function Simulation.step(config, state, dt, now)
	if state.respawnAt > 0 then
		if now >= state.respawnAt then
			local spawn = config.Anchors.PlayerSpawn
			state.x = spawn.X
			state.y = spawn.Y
			state.vx = 0
			state.vy = 0
			state.hp = state.maxHp
			state.respawnAt = 0
			state.grounded = true
			state.onLadder = false
			state.ladderId = nil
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
	state.x = math.clamp(state.x + state.vx * dt, config.Bounds.Left, config.Bounds.Right)

	if state.dropTimer > 0 then
		state.dropTimer = math.max(0, state.dropTimer - dt)
		if state.dropTimer == 0 then
			state.dropPlatformId = nil
		end
	end

	local ladder = Simulation.findLadder(config, state.x, state.y)
	if vertical ~= 0 and ladder and state.dropTimer <= 0 then
		state.onLadder = true
		state.ladderId = ladder.Id
		state.grounded = false
		state.vy = 0
		state.y = math.clamp(state.y + vertical * config.Movement.ClimbSpeed * dt, ladder.Low, ladder.High)
		if state.y <= ladder.Low or state.y >= ladder.High then
			state.grounded = Simulation.platformAt(config, state.x, state.y) ~= nil
			state.onLadder = false
			state.ladderId = nil
		end
	elseif state.onLadder and horizontal == 0 and vertical == 0 then
		state.vy = 0
	elseif state.onLadder and horizontal ~= 0 then
		state.onLadder = false
		state.ladderId = nil
	else
		state.vy -= config.Movement.Gravity * dt
		local previousY = state.y
		local nextY = previousY + state.vy * dt
		local landing = nil
		if state.vy <= 0 then
			for _, platform in ipairs(config.Platforms) do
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

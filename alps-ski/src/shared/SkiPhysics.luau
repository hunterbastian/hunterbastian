--!native
--!strict
-- The skiing model. No Roblox services in here: it only asks its `World` for the
-- ground and for obstacles, so the same code runs in game and in the tests.

local Config = require(script.Parent.Config)

local SkiPhysics = {}

local P = Config.Physics
local GRAVITY = Vector3.new(0, -P.gravity, 0)

export type Input = {
	steer: number, -- -1 left, 1 right
	tuck: boolean,
	brake: boolean,
	jump: boolean,
}

export type World = {
	ground: (position: Vector3) -> (number?, Vector3, string),
	obstacle: ((position: Vector3, move: Vector3) -> Vector3?)?,
}

export type State = {
	position: Vector3, -- where the skis touch
	velocity: Vector3,
	yaw: number, -- 0 faces +Z, straight down the mountain
	up: Vector3,
	surface: string,
	grounded: boolean,
	edge: number, -- smoothed steering
	skid: number, -- sideways speed, for spray and sound
	airTime: number,
	airSpin: number,
	crashTimer: number,
}

export type Event = { kind: "jump" } | { kind: "land", airTime: number, spins: number } | { kind: "crash" }

function SkiPhysics.new(position: Vector3, yaw: number): State
	return {
		position = position,
		velocity = Vector3.zero,
		yaw = yaw,
		up = Vector3.yAxis,
		surface = "powder",
		grounded = true,
		edge = 0,
		skid = 0,
		airTime = 0,
		airSpin = 0,
		crashTimer = 0,
	}
end

function SkiPhysics.forward(yaw: number): Vector3
	return Vector3.new(math.sin(yaw), 0, math.cos(yaw))
end

local function ease(rate: number, dt: number): number
	return 1 - math.exp(-rate * dt)
end

local function wrap(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

local function towardZero(value: number, amount: number): number
	return if value > 0 then math.max(value - amount, 0) else math.min(value + amount, 0)
end

function SkiPhysics.crash(state: State, events: { Event })
	if state.crashTimer <= 0 then
		state.crashTimer = P.crashTime
		state.velocity *= 0.55
		state.edge = 0
		table.insert(events, { kind = "crash" })
	end
end

local function slideOnSnow(state: State, input: Input, dt: number)
	local surface = P.surfaces[state.surface] or P.surfaces.powder
	local n = state.up
	local speed = state.velocity.Magnitude

	local turnRate = P.turnRateSlow + (P.turnRateFast - P.turnRateSlow) * math.clamp(speed / 120, 0, 1)
	if input.brake then
		turnRate *= 1.25
	elseif input.tuck and speed > P.pushMaxSpeed then
		turnRate *= 0.72
	end
	state.yaw -= state.edge * turnRate * dt

	local flat = SkiPhysics.forward(state.yaw)
	local forward = (flat - n * flat:Dot(n)).Unit
	local side = forward:Cross(n)

	local along = state.velocity:Dot(forward)
	local across = state.velocity:Dot(side)
	local lift = state.velocity:Dot(n)

	-- Edges kill sideways speed. A clean carve turns most of it into forward speed.
	local held = across * math.exp(-surface.grip * dt)
	if not input.brake then
		local kept = surface.carve * (across * across - held * held)
		along = (if along < 0 then -1 else 1) * math.sqrt(along * along + kept)
	end
	across = held

	local pull = GRAVITY - n * GRAVITY:Dot(n)
	along += pull:Dot(forward) * dt
	across += pull:Dot(side) * 0.15 * dt

	local drag = if input.tuck and not input.brake then P.dragTucked else P.dragStanding
	local slow = surface.friction * P.gravity * n.Y + drag * along * along
	if input.brake then
		slow += P.brakeDecel
	end
	along = towardZero(along, slow * dt)
	across = towardZero(across, surface.friction * P.gravity * n.Y * dt)

	if input.tuck and not input.brake and along < P.pushMaxSpeed then
		along += P.pushAccel * dt
	end

	-- Pointing uphill: don't slide backwards for long, swing round to the fall line.
	if along < 0 then
		along *= math.exp(-6 * dt)
	end
	if
		along < 3
		and pull:Dot(forward) < -0.3 * pull.Magnitude
		and pull.Magnitude > 4
		and math.abs(state.edge) < 0.2
	then
		local fallLine = math.atan2(pull.X, pull.Z)
		state.yaw += math.clamp(wrap(fallLine - state.yaw), -1.6 * dt, 1.6 * dt)
	end

	state.skid = math.abs(across)
	state.velocity = forward * along + side * across + n * lift
end

function SkiPhysics.step(state: State, input: Input, dt: number, world: World): { Event }
	local events: { Event } = {}
	local crashed = state.crashTimer > 0
	state.edge += ((if crashed then 0 else math.clamp(input.steer, -1, 1)) - state.edge) * ease(9, dt)

	if crashed then
		state.crashTimer -= dt
		state.velocity *= math.exp(-2.4 * dt)
		if state.crashTimer <= 0 then
			state.crashTimer = 0
			state.velocity = Vector3.zero
		end
	elseif state.grounded then
		slideOnSnow(state, input, dt)
		if input.jump then
			state.velocity += Vector3.new(0, P.jumpSpeed, 0)
			state.grounded = false
			state.airTime = 0
			state.airSpin = 0
			table.insert(events, { kind = "jump" })
		end
	else
		local turn = -state.edge * P.airSpinRate * dt
		state.yaw += turn
		state.airSpin += turn
		state.skid = 0
	end

	if not state.grounded then
		state.airTime += dt
	end
	-- On snow, slideOnSnow has already applied the downhill part of gravity.
	state.velocity += (if state.grounded and not crashed then state.up * GRAVITY:Dot(state.up) else GRAVITY) * dt

	local speed = state.velocity.Magnitude
	if speed > P.maxSpeed then
		state.velocity *= P.maxSpeed / speed
	end

	local move = state.velocity * dt
	if world.obstacle then
		local hit = world.obstacle(state.position, move)
		if hit then
			local into = -state.velocity:Dot(hit)
			if into > 0 then
				state.velocity += hit * into
				if into > P.crashObstacleSpeed then
					state.velocity += hit * into * 0.3
					SkiPhysics.crash(state, events)
				end
				move = state.velocity * dt
			end
		end
	end
	state.position += move

	local groundY, normal, surface = world.ground(state.position)
	if not groundY then
		state.grounded = false
		return events
	end

	local gap = (state.position.Y - groundY) * normal.Y
	local landing = not state.grounded and gap <= 0 and state.velocity:Dot(normal) < 0
	if landing then
		state.up = normal
	elseif state.grounded or gap < 6 then
		state.up = state.up:Lerp(normal, ease(if state.grounded then 16 else 5, dt)).Unit
	end

	if gap <= 0 then
		state.position = Vector3.new(state.position.X, groundY, state.position.Z)
		state.surface = surface
		local into = -state.velocity:Dot(normal)
		if into > 0 then
			state.velocity += normal * into
		end
		if landing then
			local travel = Vector3.new(state.velocity.X, 0, state.velocity.Z)
			local offLine = 0
			if travel.Magnitude > 25 then
				offLine = math.abs(wrap(math.atan2(travel.X, travel.Z) - state.yaw))
				if offLine > math.rad(140) then
					-- Landed backwards: ride it out by hopping round to face forward.
					state.yaw += math.pi
					offLine = math.pi - offLine
				end
			end
			if not crashed and (into > P.hardLanding or offLine > math.rad(65)) then
				SkiPhysics.crash(state, events)
			elseif state.airTime > 0.25 then
				table.insert(events, {
					kind = "land",
					airTime = state.airTime,
					spins = math.floor(math.abs(state.airSpin) / (2 * math.pi) + 0.2),
				})
			end
		end
		state.grounded = true
		state.airTime = 0
		state.airSpin = 0
	elseif state.grounded then
		if gap > P.contactGap then
			state.grounded = false
			state.airTime = 0
			state.airSpin = 0
		else
			-- Legs still reach the snow: press down so small bumps don't throw you.
			state.velocity += normal * GRAVITY:Dot(normal) * 1.2 * dt
		end
	end

	return events
end

return SkiPhysics

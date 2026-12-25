-- A steady skier that aims for the gates. Used to prove runs work and to set medal times.
local Harness = require("./harness")
local Config = Harness.load("shared/Config")
local Mountain = Harness.load("shared/Mountain")
local SkiPhysics = Harness.load("shared/SkiPhysics")
local RunTracker = Harness.load("shared/RunTracker")
local Vector3 = Harness.environment.Vector3

local Bot = {}

Bot.world = {
	ground = function(p)
		return Mountain.height(p.X, p.Z), Mountain.normal(p.X, p.Z, 2.4), Mountain.surface(p.X, p.Z)
	end,
}

function Bot.ski(runId, options)
	options = options or {}
	local gates = Mountain.gates(runId)
	local x0 = Mountain.center(runId, 158)
	local state = SkiPhysics.new(Vector3.new(x0, Mountain.height(x0, 158), 158), 0)
	local tracker = RunTracker.new()
	local log = { events = {}, top = 0, crashes = 0, airs = {}, path = {}, slowest = math.huge }
	local dt, now, frame = 1 / 60, 0, 0
	while now < 240 do
		now += dt
		frame += 1
		local p = state.position
		local tx, tz = Mountain.center(runId, p.Z + 60), p.Z + 60
		if not options.ignoreGates then
			for _, gate in gates do
				if gate.z > p.Z + 4 then
					local ahead = math.clamp((gate.z - p.Z) / 150, 0, 1)
					tx = gate.x + (Mountain.center(runId, p.Z + 60) - gate.x) * ahead * 0.35
					tz = math.max(gate.z, p.Z + 25)
					break
				end
			end
		end
		local want = math.atan2(tx - p.X, tz - p.Z)
		local off = (want - state.yaw + math.pi) % (2 * math.pi) - math.pi
		local input = {
			steer = math.clamp(-off * 3.2, -1, 1),
			tuck = if options.tuck == false
				then state.velocity.Magnitude < 15
				else math.abs(off) < (options.nerve or 0.12),
			brake = false,
			jump = false,
		}
		if options.input then
			options.input(input, state, now)
		end
		for _ = 1, 2 do
			for _, event in SkiPhysics.step(state, input, dt / 2, Bot.world) do
				if event.kind == "crash" then
					log.crashes += 1
				elseif event.kind == "land" then
					table.insert(log.airs, { z = state.position.Z, time = event.airTime })
				end
			end
		end
		log.top = math.max(log.top, state.velocity.Magnitude)
		if now > 6 and p.Z < 4000 then
			log.slowest = math.min(log.slowest, state.velocity.Magnitude)
		end
		if frame % 6 == 0 then
			table.insert(log.path, { state.position.X, state.position.Y, state.position.Z })
		end
		for _, event in RunTracker.update(tracker, state.position, now) do
			table.insert(log.events, event)
			if event.kind == "finish" or event.kind == "cancel" then
				log.result = event
				return log
			end
		end
	end
	return log
end

return Bot

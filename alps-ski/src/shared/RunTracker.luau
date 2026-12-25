--!strict
-- Turns a stream of positions into run starts, gates and finishes.
-- The server runs one per player for official times; the client runs its own for the HUD.

local Config = require(script.Parent.Config)
local Mountain = require(script.Parent.Mountain)

local RunTracker = {}

export type Tracker = {
	last: Vector3?,
	lastTime: number,
	runId: string?,
	startTime: number,
	nextGate: number,
	missed: number,
}

export type Event =
	{ kind: "start", runId: string }
	| { kind: "gate", runId: string, index: number, passed: boolean, split: number }
	| { kind: "finish", runId: string, time: number, missed: number }
	| { kind: "cancel", runId: string }

local START_HALF_WIDTH = 40

function RunTracker.new(): Tracker
	return { last = nil, lastTime = 0, runId = nil, startTime = 0, nextGate = 1, missed = 0 }
end

function RunTracker.cancel(tracker: Tracker)
	tracker.runId = nil
	tracker.last = nil
end

function RunTracker.update(tracker: Tracker, position: Vector3, now: number): { Event }
	local events: { Event } = {}
	local last = tracker.last
	local lastTime = tracker.lastTime
	tracker.last = position
	tracker.lastTime = now
	if not last then
		return events
	end

	local dt = now - lastTime
	local moved = position - last
	-- Faster than any skier: a teleport, a respawn or a cheat. Never a valid run.
	if moved.Magnitude > Config.Physics.maxSpeed * 1.5 * dt + 45 then
		if tracker.runId then
			table.insert(events, { kind = "cancel", runId = tracker.runId })
			tracker.runId = nil
		end
		return events
	end
	if moved.Z <= 0 then
		return events
	end

	-- Exact x and time at which this step crossed a line of constant z.
	local function crossing(z: number): (number?, number)
		if last.Z < z and position.Z >= z then
			local t = (z - last.Z) / moved.Z
			return last.X + moved.X * t, lastTime + dt * t
		end
		return nil, 0
	end

	local startX, startTime = crossing(Config.StartZ)
	if startX then
		for _, run in Config.Runs do
			if math.abs(startX - Mountain.center(run.id, Config.StartZ)) <= START_HALF_WIDTH then
				tracker.runId = run.id
				tracker.startTime = startTime
				tracker.nextGate = 1
				tracker.missed = 0
				table.insert(events, { kind = "start", runId = run.id })
			end
		end
	end

	local runId = tracker.runId
	if not runId then
		return events
	end

	local gates = Mountain.gates(runId)
	while tracker.nextGate <= #gates do
		local gate = gates[tracker.nextGate]
		local x, time = crossing(gate.z)
		if not x then
			break
		end
		local passed = math.abs(x - gate.x) <= gate.halfWidth
		if not passed then
			tracker.missed += 1
		end
		table.insert(events, {
			kind = "gate",
			runId = runId,
			index = tracker.nextGate,
			passed = passed,
			split = time - tracker.startTime,
		})
		tracker.nextGate += 1
	end

	local finishX, finishTime = crossing(Config.FinishZ)
	if finishX then
		tracker.runId = nil
		local onLine = math.abs(finishX - Mountain.center(runId, Config.FinishZ)) <= Config.FinishHalfWidth
		if onLine and tracker.nextGate > #gates then
			table.insert(events, {
				kind = "finish",
				runId = runId,
				time = finishTime - tracker.startTime + tracker.missed * Config.MissedGatePenalty,
				missed = tracker.missed,
			})
		else
			table.insert(events, { kind = "cancel", runId = runId })
		end
	end
	return events
end

function RunTracker.medal(runId: string, time: number): string?
	local run = Config.getRun(runId)
	if not run then
		return nil
	elseif time <= run.gold then
		return "Gold"
	elseif time <= run.silver then
		return "Silver"
	elseif time <= run.bronze then
		return "Bronze"
	end
	return nil
end

return RunTracker

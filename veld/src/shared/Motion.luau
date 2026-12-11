--[[
	Motion: makes a Body walk. Call update() once per frame with the
	creature's root CFrame (ground level under it, facing its heading) and it
	fills self.out with one CFrame per part in body.parts.

	The movement itself comes from outside (a Humanoid in the game, a test
	script in tests/). Motion only decides how a body would look doing it:

	  feet      stay planted in the world. When one falls too far behind its
	            rest spot it steps, but only while the other gait group is on
	            the ground, so legs alternate the way the gait says.
	  legs      two-bone IK from hip to ankle; the knee bends toward a pole
	            (forward, back, or up for insect legs).
	  body      dips a little while feet are in the air, sways side to side in
	            time with the steps, and banks into turns.
	  neck/tail damped springs chase their rest pose with segment lengths
	            kept fixed, so they lag, swing and settle (follow-through).

	It uses only Vector3 and CFrame, so it runs unchanged in Lune for tests.
]]

local Motion = {}
Motion.__index = Motion

local ZERO = Vector3.new(0, 0, 0)
local UP = Vector3.new(0, 1, 0)

local function damp(a, b, k, dt)
	return a + (b - a) * (1 - math.exp(-k * dt))
end

local function wrapAngle(a)
	a = (a + math.pi) % (2 * math.pi)
	if a < 0 then
		a += 2 * math.pi
	end
	return a - math.pi
end

local function yawOf(cf)
	local look = cf.LookVector
	return math.atan2(-look.X, -look.Z)
end

local function flatDist(a, b)
	local dx, dz = a.X - b.X, a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end

-- Catmull-Rom through a list of Vector3 nodes, with mirrored phantom ends.
local function vnode(list, k, n)
	if k < 1 then
		return list[1] * 2 - list[2]
	elseif k > n then
		return list[n] * 2 - list[n - 1]
	end
	return list[k]
end

local function sampleV(list, n, u)
	local i = math.clamp(math.floor(u), 0, n - 2)
	local t = math.clamp(u - i, 0, 1)
	local p0, p1, p2, p3 = vnode(list, i, n), vnode(list, i + 1, n), vnode(list, i + 2, n), vnode(list, i + 3, n)
	local a = p1 * 2
	local b = p2 - p0
	local c = p0 * 2 - p1 * 5 + p2 * 4 - p3
	local d = p1 * 3 - p0 - p2 * 3 + p3
	local t2 = t * t
	local pos = (a + b * t + c * t2 + d * (t2 * t)) * 0.5
	local tan = (b + c * (2 * t) + d * (3 * t2)) * 0.5
	if tan.Magnitude < 1e-6 then
		tan = p2 - p1
	end
	return pos, tan.Unit
end
Motion.sampleV = sampleV

-- A CFrame whose X axis runs from a to b (Roblox cylinders lie along X).
local function segment(a, b)
	local d = b - a
	local len = d.Magnitude
	local x = if len > 1e-5 then d / len else Vector3.new(1, 0, 0)
	local ref = if math.abs(x.Y) < 0.95 then UP else Vector3.new(1, 0, 0)
	local z = x:Cross(ref).Unit
	local y = z:Cross(x)
	return CFrame.fromMatrix((a + b) * 0.5, x, y, z)
end

-- Two-bone IK. Returns the knee and the (reach-clamped) ankle.
local function solveIK(hip, target, l1, l2, pole)
	local d = target - hip
	local dist = d.Magnitude
	local dir = if dist > 1e-5 then d / dist else Vector3.new(0, -1, 0)
	dist = math.clamp(dist, math.abs(l1 - l2) + 0.02, (l1 + l2) * 0.999)
	local a = (l1 * l1 - l2 * l2 + dist * dist) / (2 * dist)
	local h = math.sqrt(math.max(l1 * l1 - a * a, 0))
	local q = pole - dir * pole:Dot(dir)
	if q.Magnitude < 1e-4 then
		local ref = if math.abs(dir.Y) < 0.9 then UP else Vector3.new(1, 0, 0)
		q = ref - dir * ref:Dot(dir)
	end
	return hip + dir * a + q.Unit * h, hip + dir * dist
end
Motion.solveIK = solveIK

function Motion.new(body)
	local self = setmetatable({}, Motion)
	self.body = body
	self.out = table.create(#body.parts, CFrame.new())
	local n = body.n
	self.nodes = table.create(n, ZERO)
	self.vel = table.create(n, ZERO)
	self.final = table.create(n, ZERO)
	self.targets = table.create(n, ZERO)
	self.prevTargets = table.create(n, ZERO)
	self.feet = {}
	for i = 1, #body.legs do
		self.feet[i] = { pos = ZERO, from = ZERO, t = -1, target = ZERO, hip = ZERO }
	end
	self.velocity = ZERO
	self.speed = 0
	self.angVel = 0
	self.walkPhase = 0
	self.bob = 0
	self.bank = 0
	self.airborne = false
	self.ready = false
	self.onStep = nil -- optional function(legIndex, worldPos)
	return self
end

function Motion:reset(rootCF, ground)
	local body = self.body
	for i, rest in body.restNodes do
		local p = rootCF:PointToWorldSpace(rest)
		self.nodes[i] = p
		self.vel[i] = ZERO
		self.final[i] = p
		self.targets[i] = p
		self.prevTargets[i] = p
	end
	local y = rootCF.Position.Y
	for i, leg in body.legs do
		local f = self.feet[i]
		local p = rootCF:PointToWorldSpace(leg.home)
		local gy = ground(p.X, p.Z, y + leg.L) or y
		f.pos = Vector3.new(p.X, gy, p.Z)
		f.from = f.pos
		f.target = f.pos
		f.t = -1
	end
	self.lastPos = rootCF.Position
	self.lastYaw = yawOf(rootCF)
	self.velocity = ZERO
	self.speed = 0
	self.angVel = 0
	self.bob = 0
	self.bank = 0
	self.ready = true
end

-- True when no leg of another gait group is in the air (early in its swing).
function Motion:_groupFree(group)
	for j, leg in self.body.legs do
		if leg.group ~= group then
			local t = self.feet[j].t
			if t >= 0 and t < 0.8 then
				return false
			end
		end
	end
	return true
end

-- Spring chain for the tail (dir = -1, towards the tip) or neck (dir = 1).
function Motion:_chain(from, to, dir, stiffness, damping, dt)
	local body = self.body
	if from < 1 or from > body.n then
		return
	end
	local count = math.abs(to - from) + 1
	local j = 0
	for i = from, to, dir do
		j += 1
		local parent = self.final[i - dir]
		local seg = if dir < 0 then body.segLen[i] else body.segLen[i - 1]
		-- stiffer near the body, looser toward the tip, so it whips
		local k = stiffness * (1 - 0.55 * (j - 1) / math.max(count - 1, 1))
		local p, v = self.nodes[i], self.vel[i]
		local target = self.targets[i]
		local targetVel = (target - self.prevTargets[i]) / dt
		v += (target - p) * (k * dt)
		v = targetVel + (v - targetVel) * math.exp(-damping * dt)
		local q = p + v * dt
		local d = q - parent
		local len = d.Magnitude
		if len > 1e-5 then
			q = parent + d * (seg / len)
		end
		self.vel[i] = (q - p) / dt
		self.nodes[i] = q
		self.final[i] = q
	end
end

function Motion:update(dt, rootCF, ground, tuning)
	local body = self.body
	tuning = tuning or {}
	if not self.ready or (rootCF.Position - self.lastPos).Magnitude > 30 then
		self:reset(rootCF, ground)
	end
	dt = math.clamp(dt, 1 / 480, 1 / 15)

	local pos = rootCF.Position
	local yaw = yawOf(rootCF)

	-- how fast, and how sharply turning
	local raw = (pos - self.lastPos) / dt
	raw = Vector3.new(raw.X, 0, raw.Z)
	self.velocity = self.velocity:Lerp(raw, 1 - math.exp(-12 * dt))
	local speed = self.velocity.Magnitude
	if speed < 0.05 then
		speed = 0
	end
	self.speed = speed
	self.angVel = damp(self.angVel, math.clamp(wrapAngle(yaw - self.lastYaw) / dt, -8, 8), 8, dt)
	self.lastPos, self.lastYaw = pos, yaw

	local gait = math.min(speed / body.walkSpeed, 1.5)
	self.walkPhase += dt / body.stepDur * math.pi * math.min(gait, 1.2)

	local groundHere = ground(pos.X, pos.Z, pos.Y + 2)
	local airborne = groundHere == nil or pos.Y - groundHere > 0.8
	local landed = self.airborne and not airborne
	self.airborne = airborne

	-- body frame: bob and bank into turns
	self.bank = damp(self.bank, math.clamp(self.angVel * gait * (tuning.TurnBank or 0.08), -0.3, 0.3), 6, dt)
	local bodyCF = rootCF * CFrame.new(0, self.bob, 0) * CFrame.Angles(0, 0, self.bank)
	local fwd, right = bodyCF.LookVector, bodyCF.RightVector

	-- spine targets: rest pose plus a travelling side-to-side wave, and the
	-- tail swung toward the outside of a turn
	local swayAmp = (tuning.SwayAmount or 1) * 0.05 * body.legLength * math.min(gait, 1)
	local lean = self.angVel * (tuning.TurnLean or 0.35) * 0.25 * body.legLength * math.min(gait + 0.3, 1)
	for i, rest in body.restNodes do
		local lat = swayAmp * math.sin(self.walkPhase - body.nodeS[i] * 5) * body.swayWeight[i] + lean * body.leanWeight[i]
		self.prevTargets[i] = self.targets[i]
		self.targets[i] = bodyCF:PointToWorldSpace(rest + Vector3.new(lat, 0, 0))
	end

	-- torso follows exactly; neck and tail chase with springs
	for i = body.tailEnd + 1, body.neckStart - 1 do
		local p = self.targets[i]
		self.vel[i] = (p - self.nodes[i]) / dt
		self.nodes[i] = p
		self.final[i] = p
	end
	self:_chain(body.tailEnd, 1, -1, tuning.TailStiffness or 55, tuning.TailDamping or 7, dt)
	self:_chain(body.neckStart, body.n, 1, tuning.NeckStiffness or 120, tuning.NeckDamping or 11, dt)

	local final, n, out = self.final, body.n, self.out

	-- body beads along the animated spine
	for b, bead in body.beads do
		local p = sampleV(final, n, bead.u)
		out[b] = CFrame.new(p)
	end

	-- eyes
	do
		local c, T = sampleV(final, n, body.headU)
		local up = right:Cross(T).Unit
		local rt = T:Cross(up).Unit
		local k = body.eyeStart
		for _, side in { -1, 1 } do
			local eye = c + (up * 0.42 + rt * (side * 0.78)).Unit * (body.headR * 0.86) + T * (body.headR * 0.2)
			local pupil = eye + (T * 0.55 + rt * (side * 0.6) + up * 0.08).Unit * (body.eyeR * 0.62)
			out[k] = CFrame.new(eye)
			out[k + 1] = CFrame.new(pupil)
			k += 2
		end
	end

	-- legs: hips on the animated spine, then where each foot should be
	local stepHeight = tuning.StepHeight or 0.16
	local trigger = tuning.StepTrigger or 0.95
	local lead = tuning.LeadTime or 1
	local settle = tuning.SettleDistance or 0.22
	local stepSpeed = tuning.StepSpeed or 1
	local legs, feet = body.legs, self.feet

	local targets = self.targets
	for i, leg in legs do
		local f = feet[i]
		-- hips ride the torso's pose, not the springy neck and tail
		local c, T = sampleV(targets, n, leg.u)
		local up = right:Cross(T).Unit
		local rt = T:Cross(up).Unit
		local dir = up * math.cos(leg.hipAngle) + rt * (leg.side * math.sin(leg.hipAngle))
		f.hip = c + dir * leg.socketDepth
		if not airborne then
			local home = rootCF:PointToWorldSpace(leg.home)
			local target = home + self.velocity * (body.stepDur * lead)
			local gy = ground(target.X, target.Z, pos.Y + leg.L) or pos.Y
			f.target = Vector3.new(target.X, gy, target.Z)
		end
	end

	if airborne then
		-- legs hang and paddle a little
		for i, leg in legs do
			local f = feet[i]
			local hang = f.hip - UP * (leg.L * 0.78) + fwd * (leg.L * 0.1) + right * (leg.side * leg.L * 0.12)
			f.pos = f.pos:Lerp(hang, 1 - math.exp(-14 * dt))
			f.t = -1
		end
	else
		local started = {}
		for i, leg in legs do
			local f = feet[i]
			if landed then
				f.t = 0
				f.from = f.pos
			elseif f.t < 0 then
				local d = flatDist(f.pos, f.target)
				local trig = math.max(leg.L * settle, speed * body.stepDur * 2 * trigger)
				if d > leg.L * 3 then
					f.pos = f.target
				elseif d > trig and (self:_groupFree(leg.group) or d > trig * 1.7) then
					f.t = 0
					f.from = f.pos
					started[leg.group] = trig
				end
			end
		end
		-- legs in the same group step together, which keeps the gait tidy
		for i, leg in legs do
			local f = feet[i]
			local trig = started[leg.group]
			if trig and f.t < 0 and flatDist(f.pos, f.target) > trig * 0.35 then
				f.t = 0
				f.from = f.pos
			end
		end
		for i, leg in legs do
			local f = feet[i]
			if f.t >= 0 then
				f.t += dt / body.stepDur * stepSpeed
				local k = math.min(f.t, 1)
				local e = k * k * (3 - 2 * k)
				f.pos = f.from:Lerp(f.target, e) + UP * (math.sin(math.pi * k) * leg.L * stepHeight)
				if f.t >= 1 then
					f.t = -1
					f.pos = f.target
					if self.onStep then
						self.onStep(i, f.pos)
					end
				end
			end
		end
	end

	-- body dips while feet are lifted
	local lift = 0
	if not airborne then
		for i = 1, #legs do
			local t = feet[i].t
			if t >= 0 then
				lift += math.sin(math.pi * math.min(t, 1))
			end
		end
		lift /= math.max(#legs, 1)
	end
	self.bob = damp(self.bob, -(tuning.BobAmount or 0.05) * body.legLength * lift * 2, 12, dt)

	-- IK and leg parts
	local flatRot = rootCF - rootCF.Position
	for i, leg in legs do
		local f = feet[i]
		local pole
		if leg.knee == "back" then
			pole = -fwd + UP * 0.25
		elseif leg.knee == "up" then
			pole = UP + right * (leg.side * 0.6)
		else
			pole = fwd + UP * 0.25
		end
		local ankleTarget = f.pos + UP * leg.ankle
		local knee, ankle = solveIK(f.hip, ankleTarget, leg.upper, leg.lower, pole)
		local footGround = ankle - UP * leg.ankle
		local base = body.legStart + (i - 1) * 5
		out[base] = segment(f.hip, knee)
		out[base + 1] = segment(knee, ankle)
		out[base + 2] = CFrame.new(knee)
		out[base + 3] = CFrame.new(ankle)
		local footRot = flatRot * CFrame.Angles(0, -leg.side * 0.18, 0)
		local footFwd = footRot.LookVector
		out[base + 4] = CFrame.new(footGround + footFwd * (leg.foot * 0.28) + UP * (leg.thickness * 0.55)) * footRot
		f.knee = knee
		f.ankle = ankle
	end

	return out
end

return Motion

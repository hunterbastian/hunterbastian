--[[
	Headless tests for the creature code, run with Lune (no Roblox needed):

	    lune run tests/run

	Loads src/shared with Lune's copies of Roblox's Vector3 and CFrame, builds
	every preset plus a spread of random slider settings, and walks each one
	through a scripted course: stand, walk, turn, stop, jump. Fails on bad
	numbers, sliding feet, stretched bones, legs that cannot reach, or gaits
	that fall out of step.
]]

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local process = require("@lune/process")

local Vector3, CFrame = roblox.Vector3, roblox.CFrame
local env = setmetatable({ Vector3 = Vector3, CFrame = CFrame, Color3 = roblox.Color3 }, { __index = _G })

local function load(name)
	local src = fs.readFile("src/shared/" .. name .. ".luau")
	return luau.load(src, { debugName = name, environment = env })()
end

local Def = load("Def")
local Body = load("Body")
local Motion = load("Motion")
local Tuning = load("TuningDefaults")

local failures = 0
local checks = 0
local function check(ok, msg)
	checks += 1
	if not ok then
		failures += 1
		print("  FAIL " .. msg)
	end
end

local function finite(x)
	return x == x and x ~= math.huge and x ~= -math.huge
end
local function finiteV(v)
	return finite(v.X) and finite(v.Y) and finite(v.Z)
end

local function flatGround(_x, _z, _fromY)
	return 0
end

-- A stand-in for the Humanoid: velocity eases toward the input, the body
-- turns to face where it is going, and Space makes it jump.
local function drive(body, script, onFrame)
	local motion = Motion.new(body)
	local pos = Vector3.new(0, 0, 0)
	local vel = Vector3.new(0, 0, 0)
	local yaw = 0
	local vy = 0
	local dt = 1 / 60
	local t = 0
	for _, seg in script do
		local frames = math.floor(seg.time / dt + 0.5)
		for _ = 1, frames do
			t += dt
			local want = Vector3.new(0, 0, 0)
			if seg.dir then
				local a = seg.dir + (seg.turn or 0) * t
				want = Vector3.new(-math.sin(a), 0, -math.cos(a)) * body.walkSpeed * (seg.speed or 1)
			end
			vel = vel:Lerp(want, 1 - math.exp(-18 * dt))
			if seg.jump and pos.Y <= 0 and vy <= 0 then
				vy = 16
			end
			vy -= 60 * dt
			pos += vel * dt + Vector3.new(0, vy * dt, 0)
			if pos.Y < 0 then
				pos = Vector3.new(pos.X, 0, pos.Z)
				vy = 0
			end
			if vel.Magnitude > 0.5 then
				local wantYaw = math.atan2(-vel.X, -vel.Z)
				local d = (wantYaw - yaw + math.pi) % (2 * math.pi) - math.pi
				yaw += math.clamp(d, -10 * dt, 10 * dt)
			end
			local rootCF = CFrame.new(pos) * CFrame.Angles(0, yaw, 0)
			motion:update(dt, rootCF, flatGround, Tuning)
			onFrame(motion, seg.name, t)
		end
	end
	return motion
end

local COURSE = {
	{ name = "stand", time = 1.0 },
	{ name = "walk", time = 5.0, dir = 0 },
	{ name = "turn", time = 4.0, dir = 0, turn = 0.9 },
	{ name = "stop", time = 2.5 },
	{ name = "jump", time = 1.6, jump = true },
	{ name = "settle", time = 1.5 },
}

local function runCourse(label, params)
	local def = Def.build(params)
	local body = Body.build(def, Tuning)
	local stats = { frames = 0, walkFrames = 0, clamped = 0, bothGroups = 0, slides = 0, maxSlide = 0, badBone = 0, nan = 0, steps = {} }
	local prevFeet = {}
	local tailLag = 0

	-- static checks on the derived body
	check(finite(body.rideHeight) and body.rideHeight > 0, label .. ": ride height " .. tostring(body.rideHeight))
	check(body.stepDur >= 0.08 and body.stepDur <= 0.4, label .. ": step time " .. body.stepDur)
	check(body.walkSpeed >= 5 and body.walkSpeed <= 22, label .. ": walk speed " .. body.walkSpeed)
	check(#body.parts == #body.beads + 4 + #body.legs * 5, label .. ": part count")
	check(#body.parts < 160, label .. ": too many parts (" .. #body.parts .. ")")
	for i, leg in body.legs do
		local reach = (leg.restHip - (leg.home + Vector3.new(0, leg.ankle, 0))).Magnitude
		check(reach <= leg.L * 1.0, string.format("%s: leg %d cannot reach its rest spot (%.2f > %.2f)", label, i, reach, leg.L))
		stats.steps[i] = 0
	end
	for i = 1, #body.legs, 2 do
		check(body.legs[i].group ~= body.legs[i + 1].group, label .. ": left and right of a pair share a gait group")
	end

	drive(body, COURSE, function(m, phase, _t)
		stats.frames += 1
		for _, cf in m.out do
			if not finiteV(cf.Position) or not finiteV(cf.LookVector) then
				stats.nan += 1
				break
			end
		end
		local swingA, swingB = false, false
		for i, leg in body.legs do
			local f = m.feet[i]
			local prev = prevFeet[i]
			-- bones keep their length
			local l1 = (f.knee - f.hip).Magnitude
			local l2 = (f.ankle - f.knee).Magnitude
			if math.abs(l1 - leg.upper) > 0.01 or math.abs(l2 - leg.lower) > 0.01 then
				stats.badBone += 1
			end
			if not m.airborne then
				-- a planted foot must not slide
				if prev and prev.t < 0 and f.t < 0 then
					local s = (f.pos - prev.pos).Magnitude
					if s > 1e-4 then
						stats.slides += 1
						stats.maxSlide = math.max(stats.maxSlide, s)
					end
				end
				if phase == "walk" or phase == "turn" then
					local want = (f.pos + Vector3.new(0, leg.ankle, 0) - f.ankle).Magnitude
					if want > 0.05 then
						stats.clamped += 1
					end
					if f.t >= 0 and f.t < 0.8 then
						if leg.group == 0 then
							swingA = true
						else
							swingB = true
						end
					end
				end
			end
			if prev ~= nil and prev.t >= 0 and f.t < 0 then
				stats.steps[i] += 1
			end
			prevFeet[i] = { t = f.t, pos = f.pos }
		end
		if phase == "walk" or phase == "turn" then
			stats.walkFrames += 1
			if swingA and swingB then
				stats.bothGroups += 1
			end
		end
		if phase == "stop" and body.tailEnd >= 1 then
			-- follow-through: the tail tip trails its rest pose after a stop
			tailLag = math.max(tailLag, (m.final[1] - m.targets[1]).Magnitude)
		end
	end)

	local legSamples = stats.walkFrames * #body.legs
	check(stats.nan == 0, label .. ": NaN in part CFrames")
	check(stats.badBone == 0, label .. ": bone length drifted in " .. stats.badBone .. " leg-frames")
	check(stats.slides == 0, string.format("%s: planted feet slid %d times (max %.4f)", label, stats.slides, stats.maxSlide))
	check(stats.clamped / math.max(legSamples, 1) < 0.08, string.format("%s: feet out of reach %.1f%% of walking", label, 100 * stats.clamped / math.max(legSamples, 1)))
	check(stats.bothGroups / math.max(stats.walkFrames, 1) < 0.15, string.format("%s: both gait groups airborne %.1f%% of walking", label, 100 * stats.bothGroups / math.max(stats.walkFrames, 1)))
	for i, n in stats.steps do
		check(n >= 12, string.format("%s: leg %d only stepped %d times", label, i, n))
	end
	if body.tailEnd >= 2 then
		check(tailLag > 0.05, string.format("%s: no follow-through on the tail (lag %.3f)", label, tailLag))
	end
	return body, stats, tailLag
end

-- sanitize
do
	local p = Def.sanitize({ preset = "nope", legPairs = 99, legLength = -5, spineLength = 0 / 0, thickness = "x" })
	check(p.preset == "quadruped", "sanitize: unknown preset falls back")
	check(p.legPairs == 4, "sanitize: leg pairs clamp to 4")
	check(p.legLength == 0.5, "sanitize: leg length clamps")
	check(p.spineLength == 1, "sanitize: NaN spine length falls back")
	check(p.thickness == 1, "sanitize: non-number thickness falls back")
	check(Def.sanitize(nil).preset == "quadruped", "sanitize: nil params")
end

print("presets")
for _, name in Def.PRESET_ORDER do
	local body, stats, lag = runCourse(name, Def.defaultParams(name))
	local steps = {}
	for _, n in stats.steps do
		table.insert(steps, tostring(n))
	end
	print(string.format(
		"  %-10s %2d legs  %3d parts  ride %.2f  step %.3fs  speed %.1f  gait %-16s  reach-clamped %.1f%%  overlap %.1f%%  tail lag %.2f  steps %s",
		name, #body.legs, #body.parts, body.rideHeight, body.stepDur, body.walkSpeed, Def.gaitName(#body.legs // 2),
		100 * stats.clamped / math.max(stats.walkFrames * #body.legs, 1), 100 * stats.bothGroups / math.max(stats.walkFrames, 1), lag, table.concat(steps, ",")
	))
end

print("slider sweep")
local seed = 7
local function rnd()
	seed = (seed * 1103515245 + 12345) % 2147483648
	return seed / 2147483648
end
local sweep = 0
for _, name in Def.PRESET_ORDER do
	for k = 1, 4 do
		for _ = 1, 3 do
			local L = Def.LIMITS
			local params = {
				preset = name,
				legPairs = k,
				legLength = L.legLength[1] + rnd() * (L.legLength[2] - L.legLength[1]),
				spineLength = L.spineLength[1] + rnd() * (L.spineLength[2] - L.spineLength[1]),
				thickness = L.thickness[1] + rnd() * (L.thickness[2] - L.thickness[1]),
			}
			local before = failures
			runCourse(string.format("%s/%d pairs/legs %.2f spine %.2f thick %.2f", name, k, params.legLength, params.spineLength, params.thickness), params)
			sweep += 1
			if failures > before then
				print("    (that was " .. name .. " with " .. k .. " pairs)")
			end
		end
	end
end
print(string.format("  %d random bodies walked", sweep))

print(string.format("%d checks, %d failed", checks, failures))
if failures > 0 then
	process.exit(1)
end

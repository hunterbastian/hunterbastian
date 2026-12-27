-- lune run tests/run
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local Harness = require("./harness")
local Bot = require("./bot")

local Config = Harness.load("shared/Config")
local Mountain = Harness.load("shared/Mountain")
local SkiPhysics = Harness.load("shared/SkiPhysics")
local RunTracker = Harness.load("shared/RunTracker")
local LiftPath = Harness.load("shared/LiftPath")
local Format = Harness.load("shared/Format")
local Forest = Harness.load("shared/Forest")
local Vector3 = Harness.environment.Vector3

local failures = 0
local function check(name, ok, detail)
	if not ok then
		failures += 1
	end
	print(
		string.format(
			"%s  %s%s",
			if ok then "ok  " else "FAIL",
			name,
			if detail then "  (" .. detail .. ")" else ""
		)
	)
end

-- Every script at least compiles ---------------------------------------------
for _, folder in { "shared", "shared/Relief", "server", "client", "first" } do
	for _, file in fs.readDir("src/" .. folder) do
		if not string.find(file, "%.luau$") then
			continue
		end
		local ok, problem = pcall(luau.compile, fs.readFile(`src/{folder}/{file}`))
		if not ok then
			check(`{folder}/{file} compiles`, false, tostring(problem))
		end
	end
end

-- Terrain -------------------------------------------------------------------
for _, run in Config.Runs do
	local steepest, uphill, crossfall, turn = 0, 0, 0, 0
	for z = Config.StartZ, Config.FinishZ, 10 do
		local x = Mountain.center(run.id, z)
		local nx = Mountain.center(run.id, z + 10)
		local drop = Mountain.height(x, z) - Mountain.height(nx, z + 10)
		local grade = math.deg(math.atan2(drop, math.sqrt((nx - x) ^ 2 + 100)))
		local onKicker = false
		for _, kicker in Mountain.kickers(run.id) do
			onKicker = onKicker or (math.abs(kicker.side) < 0.3 and z > kicker.z - 60 and z < kicker.z + 20)
		end
		if not onKicker then
			steepest = math.max(steepest, grade)
			uphill = math.max(uphill, -grade)
		end
		turn = math.max(turn, math.abs(nx - x) / 10)
	end
	check(
		run.name .. " never climbs",
		uphill < 1,
		string.format("steepest %.0f deg, max traverse %.2f", steepest, turn)
	)
end

local worst, spot = 0, ""
for z = -300, 4600, 13 do
	for x = -950, 950, 17 do
		local step = math.abs(Mountain.height(x + 1, z) - Mountain.height(x, z))
		if step > worst then
			worst, spot = step, `{x}, {z}`
		end
	end
end
check(
	"no vertical tears in the terrain",
	worst < 10, -- the steepest ledges on the cliffs are about 7
	string.format("max %.1f studs per stud at %s", worst, spot)
)

-- Skiing --------------------------------------------------------------------
for _, run in Config.Runs do
	local fast = Bot.ski(run.id)
	local calm = Bot.ski(run.id, { tuck = false })
	for label, log in { racing = fast, cruising = calm } do
		local r = log.result
		local airs = {}
		for _, air in log.airs do
			table.insert(airs, string.format("%.1fs@%d", air.time, air.z))
		end
		check(
			`{run.name} {label} finishes`,
			r ~= nil and r.kind == "finish",
			r
					and r.kind == "finish"
					and string.format(
						"%s %s, missed %d, top %d, slowest %d, crashes %d, air %s",
						Format.time(r.time),
						RunTracker.medal(run.id, r.time) or "no medal",
						r.missed,
						log.top,
						log.slowest,
						log.crashes,
						table.concat(airs, " ")
					)
				or "did not finish"
		)
		check(`{run.name} {label} keeps moving`, log.slowest > 25)
	end
end

for _, run in Config.Runs do
	for index, kicker in Mountain.kickers(run.id) do
		-- Drop in 150 studs above the kicker, at cruising speed, pointed at it.
		local x = Mountain.center(run.id, kicker.z) + kicker.side * run.halfWidth
		local z = kicker.z - 150
		local from = Mountain.center(run.id, z) + kicker.side * run.halfWidth
		local yaw = math.atan2(x - from, 150)
		local state = SkiPhysics.new(Vector3.new(from, Mountain.height(from, z), z), yaw)
		state.velocity = Vector3.new(math.sin(yaw), 0, math.cos(yaw)) * 80
		local result = nil
		for _ = 1, 120 * 6 do
			local input = { steer = 0, tuck = false, brake = false, jump = false }
			for _, event in SkiPhysics.step(state, input, 1 / 120, Bot.world) do
				if not result and state.position.Z > kicker.z then
					result = event
				end
			end
		end
		check(
			`{run.name} kicker {index} throws you and lands clean`,
			result ~= nil and result.kind == "land" and result.airTime > 0.6 and result.airTime < 3.5,
			result and `{result.kind} {result.airTime and string.format("%.1f s", result.airTime) or ""}`
				or "no air"
		)
	end
end

-- Physics details -----------------------------------------------------------
local function slope(angle)
	local t = math.tan(math.rad(angle))
	return {
		ground = function(p)
			return -p.Z * t, Vector3.new(0, 1, t).Unit, "groomed"
		end,
	}
end
local function simulate(world, seconds, input, state)
	local events = {}
	for _ = 1, seconds * 120 do
		for _, event in SkiPhysics.step(state, input, 1 / 120, world) do
			table.insert(events, event)
		end
	end
	return state, events
end
local none = { steer = 0, tuck = false, brake = false, jump = false }
local tuck = { steer = 0, tuck = true, brake = false, jump = false }

local upright = simulate(slope(20), 20, none, SkiPhysics.new(Vector3.zero, 0))
local tucked = simulate(slope(20), 20, tuck, SkiPhysics.new(Vector3.zero, 0))
check(
	"tucking is faster",
	tucked.velocity.Magnitude > upright.velocity.Magnitude * 1.25,
	string.format("%d vs %d km/h", tucked.velocity.Magnitude, upright.velocity.Magnitude)
)
check("smooth slopes never launch you", tucked.grounded)

local braked = simulate(slope(15), 4, { steer = 0, tuck = false, brake = true, jump = false }, upright)
check("braking stops you", braked.velocity.Magnitude < 1, string.format("%.1f", braked.velocity.Magnitude))

local parked = simulate(slope(15), 5, none, SkiPhysics.new(Vector3.zero, math.pi / 2))
check(
	"standing across the slope holds",
	parked.velocity.Magnitude < 6,
	string.format("%.1f", parked.velocity.Magnitude)
)

local uphill = simulate(slope(15), 8, none, SkiPhysics.new(Vector3.zero, math.pi))
check(
	"pointing uphill swings you round instead of sliding back",
	SkiPhysics.forward(uphill.yaw).Z > -0.35 and uphill.position.Z < 1 and uphill.velocity.Magnitude < 6,
	string.format("facing %.2f", SkiPhysics.forward(uphill.yaw).Z)
)

local flat = simulate(slope(0), 5, tuck, SkiPhysics.new(Vector3.zero, 0))
check(
	"you can push along the flat",
	flat.velocity.Magnitude > 18,
	string.format("%.1f", flat.velocity.Magnitude)
)

local turning = SkiPhysics.new(Vector3.zero, 0)
turning.velocity = Vector3.new(0, 0, 80)
simulate(slope(0), 0.6, { steer = 1, tuck = false, brake = false, jump = false }, turning)
check(
	"steering right goes right (-X)",
	turning.velocity.X < -20,
	string.format("x %.0f, speed %.0f", turning.velocity.X, turning.velocity.Magnitude)
)
check("a carve keeps most of its speed", turning.velocity.Magnitude > 60)

local hop, hopEvents = SkiPhysics.new(Vector3.zero, 0), nil
SkiPhysics.step(hop, { steer = 0, tuck = false, brake = false, jump = true }, 1 / 120, slope(0))
_, hopEvents = simulate(slope(0), 2, none, hop)
check(
	"a jump lands cleanly",
	#hopEvents == 1 and hopEvents[1].kind == "land",
	string.format("%.2f s", hopEvents[1] and hopEvents[1].airTime or -1)
)

local fall = SkiPhysics.new(Vector3.new(0, 60, 0), 0)
fall.grounded = false
local _, fallEvents = simulate(slope(0), 5, none, fall)
check(
	"a huge drop to flat crashes, then recovers",
	#fallEvents == 1 and fallEvents[1].kind == "crash" and fall.crashTimer == 0
)

local tree = SkiPhysics.new(Vector3.zero, 0)
tree.velocity = Vector3.new(0, 0, 70)
local treeWorld = slope(0)
treeWorld.obstacle = function(p, move)
	return if p.Z + move.Z > 20 then Vector3.new(0, 0, -1) else nil
end
local _, treeEvents = simulate(treeWorld, 3, none, tree)
check(
	"hitting a tree crashes and stops you",
	#treeEvents == 1 and tree.position.Z < 21,
	string.format("z %.1f", tree.position.Z)
)

-- Timing --------------------------------------------------------------------
local tracker = RunTracker.new()
RunTracker.update(tracker, Vector3.new(0, 1390, 190), 0)
local started = RunTracker.update(tracker, Vector3.new(0, 1390, 210), 1)
check("start time is interpolated", started[1].kind == "start" and math.abs(tracker.startTime - 0.5) < 1e-9)
local teleport = RunTracker.update(tracker, Vector3.new(0, 20, 4100), 2)
check("teleporting to the finish cancels", teleport[1].kind == "cancel" and tracker.runId == nil)
check(
	"time format",
	Format.time(72.418) == "1:12.41" and Format.time(59.999) == "0:59.99" and Format.time(5) == "0:05.00"
)

-- Lift ----------------------------------------------------------------------
local lowest, where = math.huge, 0
-- The cable bends over each tower, which is worth a few studs/s in one frame.
local nearest, fastest, sharpest = math.huge, 0, 0
local step = 1 / 60
local last = LiftPath.cabinCFrame(LiftPath.loopPosition(1, 0))
local lastSpeed = Config.Lift.stationSpeed
for tick = 1, math.ceil(LiftPath.period / step) do
	local now = tick * step
	local place = LiftPath.loopPosition(1, now)
	local cabin = LiftPath.cabinCFrame(place)
	for _, corner in { { -4, -4.7 }, { 4, -4.7 }, { -4, 4.7 }, { 4, 4.7 }, { 0, 0 } } do
		local p = cabin * Vector3.new(corner[1], -0.3, corner[2])
		local gap = p.Y - Mountain.height(p.X, p.Z)
		if gap < lowest then
			lowest, where = gap, place
		end
	end
	local speed = (cabin.Position - last.Position).Magnitude / step
	fastest = math.max(fastest, speed)
	sharpest = math.max(sharpest, math.abs(speed - lastSpeed))
	nearest = math.min(
		nearest,
		(cabin.Position - LiftPath.cabinCFrame(LiftPath.loopPosition(2, now)).Position).Magnitude
	)
	last, lastSpeed = cabin, speed
end
check("cabins clear the ground", lowest > 0.6, string.format("lowest %.1f studs at %d", lowest, where))
check(
	"cabins move smoothly all the way round",
	fastest < Config.Lift.speed + 1 and sharpest < 5,
	string.format("top %.0f, biggest change in a frame %.2f", fastest, sharpest)
)
check("cabins keep apart in the stations", nearest > 14, string.format("%.0f studs", nearest))
for _, station in { "valley", "summit" } do
	local cabin, at = LiftPath.nextCabin(station, 1000)
	local place = LiftPath.loopPosition(cabin, at)
	local gap = LiftPath.platform(station).Position - LiftPath.cabinCFrame(place).Position
	check(
		`a cabin meets the {station} platform, doors open`,
		at - 1000 < 6 and gap.Magnitude < 10 and math.abs(gap.Y) < 0.5 and LiftPath.doors(place) == 1,
		string.format("in %.1f s, %.1f studs away, step %.1f", at - 1000, gap.Magnitude, gap.Y)
	)
	-- The doors are on the right of the cabin, and so must the platform be.
	check(`the {station} doors face the platform`, LiftPath.cabinCFrame(place).RightVector:Dot(gap) > 5)
end
local open = 0
for d = 60, LiftPath.length - 60, 20 do
	open = math.max(open, LiftPath.doors(d))
end
check("doors stay shut on the line", open == 0)
for index, pylon in LiftPath.pylons do
	local foot = pylon.foot
	check(
		`pylon {index} stands off-piste`,
		Mountain.pisteDistance(foot.X, foot.Z) > 4,
		string.format("%.0f away, %.0f tall", Mountain.pisteDistance(foot.X, foot.Z), pylon.height)
	)
end

-- Scenery -------------------------------------------------------------------
local spots = Forest.spots()
local blocked = 0
for _, spot in spots do
	if Mountain.pisteDistance(spot.x, spot.z) < 10 then
		blocked += 1
	end
end
check(
	"trees keep off the pistes",
	blocked == 0 and #spots > 400 and #spots <= Config.MaxTrees,
	`{#spots} trees`
)

-- The Roblox-facing controller ----------------------------------------------
require("./controller")(check)
require("./hud")(check)
require("./scenery")(check)
require("./gear")(check)

print(if failures == 0 then "\nAll passed" else `\n{failures} failed`)
process.exit(if failures == 0 then 0 else 1)

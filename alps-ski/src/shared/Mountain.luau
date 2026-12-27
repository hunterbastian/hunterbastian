--!native
--!strict
-- The ski area as pure maths: height(x, z) for any point, plus where the pistes,
-- gates and trees go. The server turns it into Terrain; tests ski it directly.
-- Pistes are cut into the wider Landscape along the splines in Pistes.
--
-- +Z runs downhill, from the summit station (z = 0) to the village (z ~ 4300).
-- Facing downhill, -X is on your right.

local Config = require(script.Parent.Config)
local Landscape = require(script.Parent.Landscape)
local Pistes = require(script.Parent.Pistes) :: { [string]: { Vector3 } }

local Mountain = {}

export type Gate = { x: number, z: number, halfWidth: number }
export type Surface = "groomed" | "powder" | "ice" | "rock"

local MAP = Config.Map
local SHOULDER = 64

local function clamp01(value: number): number
	return if value < 0 then 0 elseif value > 1 then 1 else value
end

local function smooth(a: number, b: number, value: number): number
	local t = clamp01((value - a) / (b - a))
	return t * t * (3 - 2 * t)
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- Monotone cubic through {z, height} points: no overshoot, so no surprise dips.
local function profile(points: { { number } }): (number) -> number
	local count = #points
	local slopes = table.create(count, 0)
	local tangents = table.create(count, 0)
	for i = 1, count - 1 do
		slopes[i] = (points[i + 1][2] - points[i][2]) / (points[i + 1][1] - points[i][1])
	end
	tangents[1] = slopes[1]
	tangents[count] = slopes[count - 1]
	for i = 2, count - 1 do
		local before, after = slopes[i - 1], slopes[i]
		tangents[i] = if before * after <= 0 then 0 else 2 * before * after / (before + after)
	end
	return function(z: number): number
		if z <= points[1][1] then
			return points[1][2]
		elseif z >= points[count][1] then
			return points[count][2]
		end
		local i = 1
		while z > points[i + 1][1] do
			i += 1
		end
		local width = points[i + 1][1] - points[i][1]
		local t = (z - points[i][1]) / width
		local t2, t3 = t * t, t * t * t
		return (2 * t3 - 3 * t2 + 1) * points[i][2]
			+ (t3 - 2 * t2 + t) * width * tangents[i]
			+ (3 * t2 - 2 * t3) * points[i + 1][2]
			+ (t3 - t2) * width * tangents[i + 1]
	end
end

-- Smoothest curve through {z, x} points, so a piste never kinks at a control point.
local function curve(points: { { number } }): (number) -> number
	local count = #points
	local bend, right = table.create(count, 0), table.create(count, 0)
	for i = 2, count - 1 do
		local before, after = points[i][1] - points[i - 1][1], points[i + 1][1] - points[i][1]
		local kink = (points[i + 1][2] - points[i][2]) / after - (points[i][2] - points[i - 1][2]) / before
		local pivot = 2 * (before + after) - before * right[i - 1]
		right[i] = after / pivot
		bend[i] = (6 * kink - before * bend[i - 1]) / pivot
	end
	for i = count - 1, 2, -1 do
		bend[i] -= right[i] * bend[i + 1]
	end
	return function(z: number): number
		local at = math.clamp(z, points[1][1], points[count][1])
		local i = 1
		while i < count - 1 and at > points[i + 1][1] do
			i += 1
		end
		local width = points[i + 1][1] - points[i][1]
		local b = (at - points[i][1]) / width
		local a = 1 - b
		return a * points[i][2]
			+ b * points[i + 1][2]
			+ ((a ^ 3 - a) * bend[i] + (b ^ 3 - b) * bend[i + 1]) * width * width / 6
	end
end

type Kicker = { z: number, side: number, height: number }
local KICKERS: { [string]: { Kicker } } = {
	blue = { { z = 2380, side = -0.45, height = 7 } },
	red = { { z = 1500, side = 0.45, height = 8 }, { z = 2700, side = -0.45, height = 9 } },
	black = { { z = 1420, side = 0, height = 8 }, { z = 2560, side = 0.4, height = 9 } },
}
local ORDER = { "blue", "red", "black" }

-- Per-stud lookup tables: height() runs hundreds of thousands of times at start-up.
local FIRST = MAP.minZ - 256
local LAST = MAP.maxZ + 256
local SIZE = LAST - FIRST + 1
local centers: { { number } } = {}
local slants: { { number } } = {}
local heights: { { number } } = {}
local gateCache: { [string]: { Gate } } = {}

-- Lays the pistes along new control points. The spline tool calls this again.
function Mountain.setPistes(lines: { [string]: { Vector3 } })
	table.clear(gateCache)
	for index, id in ORDER do
		local line, fall = {}, {}
		for _, point in lines[id] do
			table.insert(line, { point.Z, point.X })
			table.insert(fall, { point.Z, point.Y })
		end
		local center, drop = curve(line), profile(fall)
		local c, s, h = table.create(SIZE, 0), table.create(SIZE, 0), table.create(SIZE, 0)
		for i = 1, SIZE do
			local z = FIRST + i - 1
			c[i] = center(z)
			s[i] = center(z + 0.5) - center(z - 0.5)
			h[i] = drop(z)
		end
		centers[index], slants[index], heights[index] = c, s, h
	end
end
Mountain.setPistes(Pistes)

local function sample(values: { number }, z: number): number
	local position = z - FIRST + 1
	if position <= 1 then
		return values[1]
	elseif position >= SIZE then
		return values[SIZE]
	end
	local i = position // 1
	local a = values[i]
	return a + (values[i + 1] - a) * (position - i)
end

local halfWidths: { number } = {}
for index, id in ORDER do
	halfWidths[index] = (Config.getRun(id) :: Config.Run).halfWidth
end

local function halfWidthAt(index: number, z: number): number
	-- Narrower just below the summit so the three starts stay separate.
	return lerp(34, halfWidths[index], smooth(200, 700, z))
end

local function noise(x: number, z: number, scale: number, seed: number): number
	return math.noise(x / scale + seed, z / scale - seed * 0.37, seed * 1.91)
end

-- Kicker: a ramp across part of the piste that rises, then stops.
local RAMP = 44
local KICKER_HALF_WIDTH = 13
local function kickerLift(index: number, x: number, z: number): number
	for _, kicker in KICKERS[ORDER[index]] do
		local t = (z - (kicker.z - RAMP)) / RAMP
		if t > 0 and t < 1.12 then
			local cx = sample(centers[index], z) + kicker.side * halfWidths[index]
			local edge = 1 - smooth(KICKER_HALF_WIDTH, KICKER_HALF_WIDTH + 7, math.abs(x - cx))
			local rise = if t <= 1 then t * t * (0.55 + 0.45 * t) else 1 - (t - 1) / 0.12
			return kicker.height * rise * edge
		end
	end
	return 0
end

-- Natural mountain between and outside the pistes.
local function wildHeight(x: number, z: number, away: number): number
	local wild = smooth(20, 170, away)
		* (1 - 0.8 * smooth(3800, 4100, z) * (1 - smooth(500, 900, math.abs(x))))
	local height = Landscape.height(x, z, wild)
	-- Craggy knolls break through the snow between the runs.
	local knoll = smooth(0.2, 0.46, noise(x, z, 175, 51)) * wild * smooth(330, 700, z)
	if knoll > 0 then
		local rib = 1 - math.abs(noise(x, z, 38, 29)) * 2.4
		height += knoll * (30 + rib * 15 + noise(x, z, 15, 67) * 7)
	end
	return height
end

function Mountain.height(x: number, z: number): number
	local best, total, sum = 0, 0, 0
	local away = math.huge
	for index = 1, 3 do
		local offset = x - sample(centers[index], z)
		local slant = sample(slants[index], z)
		local scale = 1 / (1 + slant * slant)
		local distance = math.abs(offset) * math.sqrt(scale)
		local half = halfWidthAt(index, z)
		away = math.min(away, distance - half)
		if distance < half + SHOULDER then
			local weight = 1 - smooth(half, half + SHOULDER, distance)
			-- Height is read from the closest point on the centre line, which keeps
			-- the piste level from side to side while it traverses.
			local along = z + offset * slant * scale
			sum += weight * (sample(heights[index], along) + kickerLift(index, x, z))
			total += weight
			if weight > best then
				best = weight
			end
		end
	end

	local height = if best >= 1 then sum / total else wildHeight(x, z, away)
	if best > 0 and best < 1 then
		height = lerp(height, sum / total, best)
	end

	-- Summit plateau.
	if z < 190 then
		local plateau = (1 - smooth(230, 380, math.abs(x))) * (1 - smooth(70, 150, z)) * smooth(-250, -90, z)
		height = lerp(height, 1400, plateau)
	end

	-- Village floor.
	if z > 4080 then
		local flat = smooth(4090, 4200, z) * (1 - smooth(560, 1000, math.abs(x)))
		height = lerp(height, 8, flat)
	end
	return height
end

function Mountain.normal(x: number, z: number, reach: number?): Vector3
	local d = reach or 2
	local dx = Mountain.height(x + d, z) - Mountain.height(x - d, z)
	local dz = Mountain.height(x, z + d) - Mountain.height(x, z - d)
	return Vector3.new(-dx, 2 * d, -dz).Unit
end

function Mountain.center(id: string, z: number): number
	return sample(centers[table.find(ORDER, id) :: number], z)
end

-- Snow height along the middle of a piste, before kickers.
function Mountain.pisteProfile(id: string, z: number): number
	return sample(heights[table.find(ORDER, id) :: number], z)
end

function Mountain.pisteHalfWidth(id: string, z: number): number
	return halfWidthAt(table.find(ORDER, id) :: number, z)
end

-- Distance to the nearest groomed edge: negative means on a piste.
function Mountain.pisteDistance(x: number, z: number): number
	local nearest = math.huge
	if z < 120 or z > 4240 then
		return nearest
	end
	for index = 1, 3 do
		local slant = sample(slants[index], z)
		local distance = math.abs(x - sample(centers[index], z)) / math.sqrt(1 + slant * slant)
		nearest = math.min(nearest, distance - halfWidthAt(index, z))
	end
	return nearest
end

-- `steepness` is rise over run at the point, when the caller already knows it.
function Mountain.surface(x: number, z: number, steepness: number?): Surface
	if Mountain.pisteDistance(x, z) < 0 then
		local isBlackFace = math.abs(x - sample(centers[3], z)) < halfWidths[3] and z > 800 and z < 2200
		if isBlackFace and noise(x, z, 55, 97) > 0.3 then
			return "ice"
		end
		return "groomed"
	end
	local rise = steepness
	if not rise then
		local n = Mountain.normal(x, z)
		rise = math.sqrt(1 - n.Y * n.Y) / n.Y
	end
	return if Landscape.bare(x, z, 0, rise :: number) > 0.5 then "rock" else "powder"
end

function Mountain.gates(id: string): { Gate }
	if gateCache[id] then
		return gateCache[id]
	end
	local run = Config.getRun(id) :: Config.Run
	local gates: { Gate } = {}
	local z = Config.StartZ + run.gateSpacing * 1.2
	local side = 1
	while z < Config.FinishZ - run.gateSpacing * 0.6 do
		table.insert(gates, {
			x = Mountain.center(id, z) + side * 0.34 * Mountain.pisteHalfWidth(id, z),
			z = z,
			halfWidth = run.gateHalfWidth,
		})
		side = -side
		z += run.gateSpacing
	end
	gateCache[id] = gates
	return gates
end

function Mountain.kickers(id: string): { Kicker }
	return KICKERS[id]
end

return Mountain

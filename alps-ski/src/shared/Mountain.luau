--!native
--!strict
-- The mountain as pure maths: height(x, z) for any point, plus where the pistes,
-- gates and trees go. The server turns it into Terrain; tests ski it directly.
--
-- +Z runs downhill, from the summit station (z = 0) to the village (z ~ 4300).
-- Facing downhill, -X is on your right.

local Config = require(script.Parent.Config)

local Mountain = {}

export type Gate = { x: number, z: number, halfWidth: number }
export type Surface = "groomed" | "powder" | "ice" | "rock"

local MAP = Config.Map
local SHOULDER = 46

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

type Kicker = { z: number, side: number, height: number }
type Shape = {
	center: (number) -> number,
	profile: (number) -> number,
	kickers: { Kicker },
}

-- Each piste is a centre line x(z) that starts at `top`, swings out to `mid`
-- and comes home to `bottom`, plus its own height profile.
local function centerLine(
	top: number,
	mid: number,
	bottom: number,
	swing: number,
	period: number,
	phase: number
)
	return function(z: number): number
		local out = lerp(top, mid, smooth(190, 760, z))
		local home = lerp(out, bottom, smooth(3300, 4060, z))
		local envelope = smooth(620, 1000, z) * (1 - smooth(3300, 3900, z))
		return home + math.sin((z - 620) / period * 2 * math.pi + phase) * swing * envelope
	end
end

local SHAPES: { [string]: Shape } = {
	blue = {
		center = centerLine(-150, -590, -240, 135, 1050, 0),
		profile = profile({
			{ 0, 1400 },
			{ 90, 1399 },
			{ 160, 1390 },
			{ 900, 1130 },
			{ 1800, 800 },
			{ 2700, 480 },
			{ 3500, 205 },
			{ 4100, 18 },
			{ 4250, 8 },
			{ 4736, 8 },
		}),
		kickers = { { z = 2380, side = -0.45, height = 7 } },
	},
	red = {
		center = centerLine(0, -10, 0, 95, 820, 0.6),
		profile = profile({
			{ 0, 1400 },
			{ 90, 1399 },
			{ 160, 1390 },
			{ 600, 1235 },
			{ 1000, 1020 },
			{ 1350, 930 },
			{ 1650, 770 },
			{ 2150, 600 },
			{ 2500, 430 },
			{ 2950, 330 },
			{ 3400, 160 },
			{ 4100, 18 },
			{ 4250, 8 },
			{ 4736, 8 },
		}),
		kickers = { { z = 1500, side = 0.45, height = 8 }, { z = 2700, side = -0.45, height = 9 } },
	},
	black = {
		center = centerLine(150, 540, 240, 60, 700, 2),
		profile = profile({
			{ 0, 1400 },
			{ 90, 1399 },
			{ 160, 1390 },
			{ 620, 1275 },
			{ 1150, 850 },
			{ 1650, 680 },
			{ 2100, 390 },
			{ 2700, 265 },
			{ 3100, 130 },
			{ 4100, 18 },
			{ 4250, 8 },
			{ 4736, 8 },
		}),
		kickers = { { z = 1420, side = 0, height = 8 }, { z = 2560, side = 0.4, height = 9 } },
	},
}
local ORDER = { "blue", "red", "black" }

-- Per-stud lookup tables: height() runs hundreds of thousands of times at start-up.
local FIRST = MAP.minZ - 256
local LAST = MAP.maxZ + 256
local SIZE = LAST - FIRST + 1
local centers: { { number } } = {}
local slants: { { number } } = {}
local heights: { { number } } = {}
for index, id in ORDER do
	local shape = SHAPES[id]
	local c, s, h = table.create(SIZE, 0), table.create(SIZE, 0), table.create(SIZE, 0)
	for i = 1, SIZE do
		local z = FIRST + i - 1
		c[i] = shape.center(z)
		s[i] = shape.center(z + 0.5) - shape.center(z - 0.5)
		h[i] = shape.profile(z)
	end
	centers[index], slants[index], heights[index] = c, s, h
end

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
	for _, kicker in SHAPES[ORDER[index]].kickers do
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
local function wildHeight(x: number, z: number): number
	local b, r, k = sample(centers[1], z), sample(centers[2], z), sample(centers[3], z)
	local hb, hr, hk = sample(heights[1], z), sample(heights[2], z), sample(heights[3], z)
	local height: number
	local away: number

	if x > b and x < k then
		local left, right, hl, hh = b, r, hb, hr
		if x >= r then
			left, right, hl, hh = r, k, hr, hk
		end
		local gap = right - left
		local u = (x - left) / gap
		away = math.min(x - left, right - x)
		-- A ridge rises between neighbouring pistes once they are far enough apart.
		local arch = math.sin(math.pi * u)
		local room = smooth(230, 520, gap)
		height = lerp(hl, hh, u * u * (3 - 2 * u))
			+ arch * arch * room * (58 + 55 * noise(x, z, 420, 3)) * (1 - smooth(3500, 4000, z))
	else
		local outerHeight = if x <= b then hb else hk
		away = if x <= b then b - x else x - k
		-- The summit's shoulders fall away gently; lower down the valley walls climb.
		local wall = lerp(-0.13, 0.36, smooth(150, 1100, z))
		height = outerHeight + wall * away * smooth(30, 260, away)
	end

	local rough = smooth(35, 260, away)
		* lerp(0.35, 1, smooth(200, 900, z))
		* (1 - 0.75 * smooth(3700, 4050, z))
	height += noise(x, z, 330, 11) * 60 * rough
	height += noise(x, z, 120, 23) * 24 * rough
	height += noise(x, z, 42, 37) * 6 * (0.25 + 0.75 * rough)

	-- Cliff bands: sharp steps that break through the snow on the ridges.
	local crag = math.abs(noise(x, z, 210, 51))
	height += smooth(0.12, 0.28, crag) * 42 * rough * smooth(120, 260, away)

	return height
end

function Mountain.height(x: number, z: number): number
	local best, total, sum = 0, 0, 0
	for index = 1, 3 do
		local offset = x - sample(centers[index], z)
		local slant = sample(slants[index], z)
		local scale = 1 / (1 + slant * slant)
		local distance = math.abs(offset) * math.sqrt(scale)
		local half = halfWidthAt(index, z)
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

	local height = if best >= 1 then sum / total else wildHeight(x, z)
	if best > 0 and best < 1 then
		height = lerp(height, sum / total, best)
	end

	-- Summit plateau, with a rocky peak standing behind the lift station.
	if z < 190 then
		local plateau = (1 - smooth(230, 330, math.abs(x))) * (1 - smooth(70, 150, z))
		height = lerp(height, 1400, plateau)
		if z < -70 then
			local peak = smooth(-70, -330, z) * math.exp(-(x / 230) ^ 2)
			height += peak * (290 + 90 * noise(x, z, 70, 71) + 40 * noise(x, z, 28, 83))
		end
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
	return if rise :: number > 1.05 then "rock" else "powder"
end

local gateCache: { [string]: { Gate } } = {}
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
	return SHAPES[id].kickers
end

return Mountain

--!native
--!strict
-- The whole range as one surface, from the slopes you ski to the far skyline.
--
-- tools/sculpt.py bakes the big shapes into Relief: ridges, spurs and valleys, one
-- height every 30 studs. This module smooths between those and adds what is too
-- small to bake: ledges and ribs in the rock, wind-rolled snow.

local Relief = require(script.Parent.Relief)

local Landscape = {}

local SIZE, STEP = Relief.size, Relief.step
local MIN_X, MIN_Z = Relief.minX, Relief.minZ
Landscape.minX, Landscape.minZ = MIN_X, MIN_Z
Landscape.maxX, Landscape.maxZ = MIN_X + SIZE * STEP, MIN_Z + SIZE * STEP

-- Reading the bake ------------------------------------------------------------
local digits = buffer.create(256)
do
	local value = 0
	for code = 35, 126 do
		if code ~= 92 and code ~= 93 then
			buffer.writeu8(digits, code, value)
			value += 1
		end
	end
end

local heights = buffer.create(SIZE * SIZE * 4)
local sunlight = buffer.create(SIZE * SIZE)
local openSky = buffer.create(SIZE * SIZE)
do
	local parts = script.Parent.Relief
	local at = 0
	local scale = Relief.maxHeight / (90 * 90 - 1)
	for part = 1, Relief.heightParts do
		local text = buffer.fromstring(require(parts["Height" .. part]) :: any)
		for i = 0, buffer.len(text) - 2, 2 do
			local high = buffer.readu8(digits, buffer.readu8(text, i))
			local low = buffer.readu8(digits, buffer.readu8(text, i + 1))
			buffer.writef32(heights, at, (high * 90 + low) * scale)
			at += 4
		end
	end
	at = 0
	for part = 1, Relief.lightParts do
		local text = buffer.fromstring(require(parts["Light" .. part]) :: any)
		for i = 0, buffer.len(text) - 1 do
			local value = buffer.readu8(digits, buffer.readu8(text, i))
			buffer.writeu8(sunlight, at, value // 10)
			buffer.writeu8(openSky, at, value % 10)
			at += 1
		end
	end
end

local function smooth(a: number, b: number, value: number): number
	local t = math.clamp((value - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

-- Baked height, with its slope along x and z. Catmull-Rom in both directions, so
-- light rolls over the snow without showing the grid.
function Landscape.relief(x: number, z: number): (number, number, number)
	local u = math.clamp((x - MIN_X) / STEP, 1, SIZE - 2.001)
	local v = math.clamp((z - MIN_Z) / STEP, 1, SIZE - 2.001)
	local i, j = u // 1, v // 1
	local s, t = u - i, v - j
	local s2, t2 = s * s, t * t
	local s3, t3 = s2 * s, t2 * t
	local a0, a1 = (-s3 + 2 * s2 - s) / 2, (3 * s3 - 5 * s2 + 2) / 2
	local a2, a3 = (-3 * s3 + 4 * s2 + s) / 2, (s3 - s2) / 2
	local d0, d1 = (-3 * s2 + 4 * s - 1) / 2, (9 * s2 - 10 * s) / 2
	local d2, d3 = (-9 * s2 + 8 * s + 1) / 2, (3 * s2 - 2 * s) / 2

	local at = ((j - 1) * SIZE + i - 1) * 4
	local row = SIZE * 4
	local h0, h1, h2, h3, g0, g1, g2, g3
	do
		local a, b = buffer.readf32(heights, at), buffer.readf32(heights, at + 4)
		local c, d = buffer.readf32(heights, at + 8), buffer.readf32(heights, at + 12)
		h0, g0 = a * a0 + b * a1 + c * a2 + d * a3, a * d0 + b * d1 + c * d2 + d * d3
		at += row
		a, b = buffer.readf32(heights, at), buffer.readf32(heights, at + 4)
		c, d = buffer.readf32(heights, at + 8), buffer.readf32(heights, at + 12)
		h1, g1 = a * a0 + b * a1 + c * a2 + d * a3, a * d0 + b * d1 + c * d2 + d * d3
		at += row
		a, b = buffer.readf32(heights, at), buffer.readf32(heights, at + 4)
		c, d = buffer.readf32(heights, at + 8), buffer.readf32(heights, at + 12)
		h2, g2 = a * a0 + b * a1 + c * a2 + d * a3, a * d0 + b * d1 + c * d2 + d * d3
		at += row
		a, b = buffer.readf32(heights, at), buffer.readf32(heights, at + 4)
		c, d = buffer.readf32(heights, at + 8), buffer.readf32(heights, at + 12)
		h3, g3 = a * a0 + b * a1 + c * a2 + d * a3, a * d0 + b * d1 + c * d2 + d * d3
	end
	local b0, b1 = (-t3 + 2 * t2 - t) / 2, (3 * t3 - 5 * t2 + 2) / 2
	local b2, b3 = (-3 * t3 + 4 * t2 + t) / 2, (t3 - t2) / 2
	local e0, e1 = (-3 * t2 + 4 * t - 1) / 2, (9 * t2 - 10 * t) / 2
	local e2, e3 = (-9 * t2 + 8 * t + 1) / 2, (3 * t2 - 2 * t) / 2
	return h0 * b0 + h1 * b1 + h2 * b2 + h3 * b3,
		(g0 * b0 + g1 * b1 + g2 * b2 + g3 * b3) / STEP,
		(h0 * e0 + h1 * e1 + h2 * e2 + h3 * e3) / STEP
end

-- What the bake is too coarse to hold. `amount` fades it out beside a piste.
local BED = 64 -- thickness of the rock beds that weather into ledges
function Landscape.height(x: number, z: number, amount: number?): number
	local h, gx, gz = Landscape.relief(x, z)
	local fade = amount or 1
	if fade <= 0 then
		return h
	end
	local steep = math.sqrt(gx * gx + gz * gz)
	local rock = smooth(0.55, 1.05, steep)
	local drift = math.noise(x / 150, z / 150, 11.3) * 7 + math.noise(x / 47, z / 47, 23.9) * 1.8
	local extra = drift * (1 - rock) * smooth(0.02, 0.25, steep)
	if rock > 0 then
		-- Ribs run down the face; broken beds cut across it and leave ledges for snow.
		local broad = math.noise(x / 125, z / 125, 37.1)
		local rib = 1 - math.abs(math.noise(x / 74, z / 74, 51.7)) * 2.6
		local chip = math.noise(x / 23, z / 23, 83.2)
		local bed = (h + x * 0.31 - z * 0.22 + broad * 95) / BED
		local step = bed % 1
		local ledge = smooth(0.2, 0.85, step) - step
		extra += rock * (broad * 26 + rib * 16 + chip * 7 + ledge * BED * math.max(0, 0.16 + broad * 0.7))
	end
	return h + extra * fade
end

-- 0 where snow lies, 1 where the face is too steep to hold it.
function Landscape.bare(x: number, z: number, h: number, steep: number): number
	local wind = math.noise(x / 130, z / 130, 97.4) * 0.55 + math.noise(x / 34, z / 34, 71.8) * 0.4
	local plaster = 0.14 * smooth(1500, 2400, h) -- snow sticks better up high
	return smooth(1.32, 1.62, steep + wind - plaster)
end

-- Direct sun and open sky at a point, 0 to 1, from the bake.
function Landscape.light(x: number, z: number): (number, number)
	local u = math.clamp((x - MIN_X) / STEP, 0, SIZE - 1.001)
	local v = math.clamp((z - MIN_Z) / STEP, 0, SIZE - 1.001)
	local i, j = u // 1, v // 1
	local s, t = u - i, v - j
	local at = j * SIZE + i
	local a, b, c, d = (1 - s) * (1 - t), s * (1 - t), (1 - s) * t, s * t
	local below = at + SIZE
	return (buffer.readu8(sunlight, at) * a + buffer.readu8(sunlight, at + 1) * b + buffer.readu8(
		sunlight,
		below
	) * c + buffer.readu8(sunlight, below + 1) * d) / 8,
		(
			buffer.readu8(openSky, at) * a
			+ buffer.readu8(openSky, at + 1) * b
			+ buffer.readu8(openSky, below) * c
			+ buffer.readu8(openSky, below + 1) * d
		) / 9
end

return Landscape

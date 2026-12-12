--!strict
-- HeightField: the pure math that shapes Edelvale, a frozen northern valley.
-- Nothing Roblox-specific lives here, so the same code runs in a live server,
-- in Studio's command bar (to bake the terrain), and in offline tests.

local WorldConfig = require(script.Parent.WorldConfig)

local noise = math.noise
local abs, sqrt, sin, max, min = math.abs, math.sqrt, math.sin, math.max, math.min

local WATER = WorldConfig.WaterLevel
local SNOW = WorldConfig.SnowLine

-- Each noise layer reads its own slice of the 3D noise volume.
local base = (WorldConfig.Seed % 1000) * 0.0137
local SLICE_ROLL = base + 0.11
local SLICE_DETAIL = base + 3.71
local SLICE_RIDGE_A = base + 7.29
local SLICE_RIDGE_B = base + 11.53
local SLICE_ROCK = base + 15.07
local SLICE_FOREST = base + 19.41
local SLICE_MAT = base + 23.89
local SLICE_WARP = base + 27.13
local SLICE_HALF = base + 31.67
local SLICE_CRAG = base + 35.21
local SLICE_PATCH = base + 39.83

local HeightField = {}

local function clamp01(t: number): number
	if t < 0 then
		return 0
	elseif t > 1 then
		return 1
	end
	return t
end

local function smoothstep(e0: number, e1: number, x: number): number
	local t = clamp01((x - e0) / (e1 - e0))
	return t * t * (3 - 2 * t)
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- Fractal noise, normalized to roughly -1..1.
local function fbm(x: number, z: number, octaves: number, slice: number): number
	local sum, amp, freq, norm = 0, 1, 1, 0
	for i = 1, octaves do
		sum += noise(x * freq + 0.31 * i, z * freq + 0.17 * i, slice + i * 1.7) * amp
		norm += amp
		amp *= 0.5
		freq *= 2.03
	end
	return math.clamp(sum / norm * 2, -1, 1)
end

HeightField.smoothstep = smoothstep
HeightField.lerp = lerp
HeightField.fbm = fbm
HeightField.WaterLevel = WATER

----------------------------------------------------------------------------
-- Valley, trail and lake
----------------------------------------------------------------------------

-- The valley's centerline wanders east and west as it runs north to the lake.
local function valleyX(z: number): number
	return 70 * sin(z / 210 + 0.6) + 24 * sin(z / 97 + 2.1)
end

-- The trail weaves across the valley floor.
local function trailX(z: number): number
	return valleyX(z) + 26 * sin(z / 71 + 1.3) + 7 * sin(z / 23 + 0.4)
end

HeightField.valleyX = valleyX
HeightField.trailX = trailX

local TRAIL_START = WorldConfig.TrailStartZ
local TRAIL_END = WorldConfig.TrailEndZ

-- Distance across the trail, and how far "along" its length (0 off either end, 1 on it).
local function trailDistance(x: number, z: number): (number, number)
	local tx = trailX(z)
	local dxdz = (trailX(z + 1) - trailX(z - 1)) * 0.5
	local d = abs(x - tx) / sqrt(1 + dxdz * dxdz)
	local along = smoothstep(TRAIL_END - 12, TRAIL_END - 2, z) * smoothstep(TRAIL_START + 6, TRAIL_START - 8, z)
	return d, along
end
HeightField.trailDistance = trailDistance

local LX = valleyX(WorldConfig.LakeZ) + 10
local LZ = WorldConfig.LakeZ
local LR = WorldConfig.LakeRadius
HeightField.lake = { x = LX, z = LZ, radius = LR }

-- Distance from the lake center, warped so the shoreline wobbles naturally.
local function lakeDistance(x: number, z: number): number
	local wx = x + 22 * noise(x / 80, z / 80, SLICE_WARP)
	local wz = z + 22 * noise(z / 80 + 5.3, x / 80 + 1.1, SLICE_WARP)
	local dx, dz = wx - LX, wz - LZ
	return sqrt(dx * dx + dz * dz)
end

----------------------------------------------------------------------------
-- Height
----------------------------------------------------------------------------

local function floorLow(x: number, z: number, dValley: number): number
	local rolling = fbm(x / 240, z / 240, 3, SLICE_ROLL)
	local tilt = 16 * smoothstep(-320, 460, z) -- the valley climbs gently toward the trailhead
	local sides = 14 * smoothstep(70, 190, dValley) -- a soft U-shape before the mountains
	return 38 + tilt + sides + rolling * 9
end

local function ridge(x: number, z: number, scale: number, slice: number): number
	local n = abs(noise(x / scale + 0.31, z / scale + 0.77, slice))
	local r = 1 - min(1, n * 1.8)
	return r * r
end

-- 0 on the valley floor, 1 deep in the mountains.
local function mountainness(z: number, dValley: number): number
	local half = 150 + 30 * noise(z / 170 + 0.4, 0.5, SLICE_HALF)
	local tSide = smoothstep(half, half + 300, dValley)
	local tSouth = smoothstep(505, 636, z)
	local tNorth = smoothstep(-522, -636, z)
	return max(tSide, tSouth, tNorth)
end

-- Jagged northern peaks: broad ridges, sharper sub-ridges and a layer of crags on top.
local function mountainHeight(x: number, z: number): number
	return 60
		+ 190 * ridge(x, z, 250, SLICE_RIDGE_A)
		+ 40 * ridge(x, z, 96, SLICE_RIDGE_B)
		+ 22 * ridge(x, z, 34, SLICE_CRAG)
		+ 12 * fbm(x / 46, z / 46, 3, SLICE_ROCK)
end

-- Raw shape before landmark pads are flattened in.
-- Returns height, mountainness, trail distance, trail along-ness, lake bowl weight.
local function shape(x: number, z: number): (number, number, number, number, number)
	local dValley = abs(x - valleyX(z))
	local ground = floorLow(x, z, dValley)

	local dTrail, along = trailDistance(x, z)
	local trailW = smoothstep(13, 4.5, dTrail) * along
	ground += fbm(x / 36, z / 36, 2, SLICE_DETAIL) * 1.8 * (1 - trailW) - 0.6 * trailW

	local ld = lakeDistance(x, z)
	local bowl = smoothstep(LR + 36, LR - 26, ld)
	if bowl > 0 then
		local bottom = WATER - 2 - 12 * smoothstep(LR - 6, LR * 0.25, ld)
		ground = lerp(ground, bottom, bowl)
	end

	local tm = mountainness(z, dValley)
	if tm > 0 then
		ground += mountainHeight(x, z) * tm ^ 1.55
	end
	return ground, tm, dTrail, along, bowl
end

----------------------------------------------------------------------------
-- Landmark pads (flat ground for the trailhead and the cabin)
----------------------------------------------------------------------------

type Pad = { name: string, x: number, z: number, radius: number, falloff: number, height: number }

local pads: { Pad } = {}

local function addPad(name: string, x: number, z: number, radius: number, falloff: number, lift: number): Pad
	local h = shape(x, z)
	local pad = { name = name, x = x, z = z, radius = radius, falloff = falloff, height = h + lift }
	table.insert(pads, pad)
	return pad
end

HeightField.cabin = addPad("Cabin", trailX(TRAIL_END), TRAIL_END - 18, 28, 14, 0.4)
HeightField.spawn = addPad("Trailhead", trailX(WorldConfig.SpawnZ), WorldConfig.SpawnZ, 16, 12, 0.2)

local function applyPads(x: number, z: number, h: number): number
	for _, pad in pads do
		local dx, dz = x - pad.x, z - pad.z
		local reach = pad.radius + pad.falloff
		if abs(dx) < reach and abs(dz) < reach then
			local d = sqrt(dx * dx + dz * dz)
			if d < reach then
				h = lerp(h, pad.height, smoothstep(reach, pad.radius, d))
			end
		end
	end
	return h
end

----------------------------------------------------------------------------
-- Public sampling
----------------------------------------------------------------------------

-- Full sample: height, mountainness, trail distance, trail along-ness, lake bowl weight.
function HeightField.sample(x: number, z: number): (number, number, number, number, number)
	local h, tm, dTrail, along, bowl = shape(x, z)
	return applyPads(x, z, h), tm, dTrail, along, bowl
end

function HeightField.height(x: number, z: number): number
	local h = shape(x, z)
	return applyPads(x, z, h)
end

-- Ground slope in degrees.
function HeightField.slope(x: number, z: number): number
	local e = 2
	local height = HeightField.height
	local gx = (height(x + e, z) - height(x - e, z)) / (2 * e)
	local gz = (height(x, z + e) - height(x, z - e)) / (2 * e)
	return math.deg(math.atan(sqrt(gx * gx + gz * gz)))
end

-- Forest density: > 0.1 reads as woodland.
function HeightField.forest(x: number, z: number): number
	local f = fbm(x / 190 + 4.1, z / 190 + 2.3, 3, SLICE_FOREST)
	-- A grove the trail is guaranteed to pass through.
	local dT, along = trailDistance(x, z)
	local grove = smoothstep(60, 16, dT) * along * smoothstep(250, 150, z) * smoothstep(-40, 40, z)
	return f + 0.6 * grove
end

-- Terrain material name for a surface point (mapped to Enum.Material by the builder).
-- The valley is a frozen tundra: snowfields with dry grass and bare earth showing through,
-- an old cobbled road, frost-grey rock on the slopes and glacier ice up high.
function HeightField.material(
	x: number,
	z: number,
	h: number,
	slope: number,
	tm: number,
	dTrail: number,
	along: number,
	bowl: number
): string
	local n = noise(x / 27 + 0.5, z / 27 + 0.5, SLICE_MAT)

	if bowl > 0.05 and h < WATER + 1.6 + n * 1.5 then
		if h < WATER - 3 then
			return "Slate" -- the lake bed, under the ice
		end
		return "Sand" -- frozen gravel shore
	end
	if along > 0.5 and dTrail < 4.3 + n * 1.6 then
		return "Cobblestone" -- the old road
	end
	if slope > 52 then
		return "Slate"
	end
	if slope > 38 + n * 5 then
		return "Rock"
	end

	if h > SNOW + n * 22 then -- the high country: snow, with glacier ice on the steeper faces
		if slope > 28 then
			return "Glacier"
		end
		return "Snow"
	end
	if tm > 0.2 and n > 0.3 then
		return "Rock" -- frost-shattered scree on the lower slopes
	end

	-- The valley floor: mostly snow, with tundra grass and frozen earth in wind-scoured patches.
	if tm < 0.5 and HeightField.forest(x, z) > 0.1 then
		return "Snow" -- deep snow under the pines
	end
	local patch = noise(x / 64 + 3.3, z / 64 + 1.7, SLICE_PATCH) + n * 0.25
	if patch > 0.3 then
		return "Grass"
	elseif patch > 0.2 then
		return "Ground"
	end
	return "Snow"
end

-- Heights and surface materials for an n×n block of terrain columns whose
-- lower corner is at (x0, z0). Column (i, k) is centered at
-- (x0 + (i - 0.5) * VoxelSize, z0 + (k - 0.5) * VoxelSize).
-- Shared by the terrain builder and the offline preview, so both see the same world.
function HeightField.block(x0: number, z0: number, n: number): ({ { number } }, { { string } }, number)
	local s = WorldConfig.VoxelSize
	local heights: { { number } } = {}
	local tms: { { number } } = {}
	local dTrails: { { number } } = {}
	local alongs: { { number } } = {}
	local bowls: { { number } } = {}

	-- one ring of extra columns so slopes at the edges are correct
	for i = 0, n + 1 do
		local hRow, tRow, dRow, aRow, bRow = {}, {}, {}, {}, {}
		local x = x0 + (i - 0.5) * s
		for k = 0, n + 1 do
			local z = z0 + (k - 0.5) * s
			local h, tm, dTrail, along, bowl = HeightField.sample(x, z)
			hRow[k], tRow[k], dRow[k], aRow[k], bRow[k] = h, tm, dTrail, along, bowl
		end
		heights[i], tms[i], dTrails[i], alongs[i], bowls[i] = hRow, tRow, dRow, aRow, bRow
	end

	local mats: { { string } } = {}
	local maxH = -math.huge
	for i = 1, n do
		local row = {}
		local x = x0 + (i - 0.5) * s
		for k = 1, n do
			local z = z0 + (k - 0.5) * s
			local h = heights[i][k]
			local gx = (heights[i + 1][k] - heights[i - 1][k]) / (2 * s)
			local gz = (heights[i][k + 1] - heights[i][k - 1]) / (2 * s)
			local slope = math.deg(math.atan(sqrt(gx * gx + gz * gz)))
			row[k] = HeightField.material(x, z, h, slope, tms[i][k], dTrails[i][k], alongs[i][k], bowls[i][k])
			if h > maxH then
				maxH = h
			end
		end
		mats[i] = row
	end
	return heights, mats, maxH
end

return HeightField

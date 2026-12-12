--!strict
-- Scatter: decides where every tree, boulder, cairn, edelweiss and forage node goes.
-- Fully deterministic (same seed, same valley) and free of Roblox-only APIs.

local WorldConfig = require(script.Parent.WorldConfig)
local HeightField = require(script.Parent.HeightField)
local Zones = require(script.Parent.Zones)

local sqrt, floor = math.sqrt, math.floor
local smoothstep = HeightField.smoothstep
local WATER = WorldConfig.WaterLevel

export type Tree = { kind: string, x: number, z: number, scale: number, yaw: number, variant: number }
export type Boulder = { x: number, z: number, radius: number }
export type Cairn = { x: number, z: number, yaw: number }
export type Flower = { id: number, x: number, z: number, where: string }
export type ForageNode = { id: number, kind: string, x: number, z: number, where: string }
export type Point = { x: number, z: number }
export type Plan = {
	trees: { Tree },
	boulders: { Boulder },
	cairns: { Cairn },
	flowers: { Flower },
	forage: { ForageNode },
}

local Scatter = {}

----------------------------------------------------------------------------
-- Deterministic randomness
----------------------------------------------------------------------------

-- 32-bit multiply without losing precision in doubles.
local function mul32(a: number, b: number): number
	local ah, al = bit32.rshift(a, 16), bit32.band(a, 0xFFFF)
	return bit32.band(al * b + bit32.lshift(bit32.band(ah * b, 0xFFFF), 16), 0xFFFFFFFF)
end

-- mulberry32: tiny, fast, well-mixed PRNG.
local function rng(seed: number): () -> number
	local a = bit32.band(seed, 0xFFFFFFFF)
	return function(): number
		a = bit32.band(a + 0x6D2B79F5, 0xFFFFFFFF)
		local t = mul32(bit32.bxor(a, bit32.rshift(a, 15)), bit32.bor(a, 1))
		t = bit32.bxor(t, bit32.band(t + mul32(bit32.bxor(t, bit32.rshift(t, 7)), bit32.bor(t, 61)), 0xFFFFFFFF))
		return bit32.bxor(t, bit32.rshift(t, 14)) / 4294967296
	end
end

local function cellRng(cx: number, cz: number, salt: number): () -> number
	local h = bit32.bxor(
		mul32(cx + 50000, 73856093),
		mul32(cz + 50000, 19349663),
		mul32(salt + WorldConfig.Seed, 83492791)
	)
	return rng(h)
end

Scatter.rng = rng

----------------------------------------------------------------------------
-- Helpers
----------------------------------------------------------------------------

local CABIN, SPAWN, LAKE = HeightField.cabin, HeightField.spawn, HeightField.lake
local HALF = WorldConfig.HalfSize - 24

local function dist(ax: number, az: number, bx: number, bz: number): number
	local dx, dz = ax - bx, az - bz
	return sqrt(dx * dx + dz * dz)
end

local function farFrom(list: { Point }, x: number, z: number, gap: number): boolean
	for _, p in list do
		local dx, dz = p.x - x, p.z - z
		if dx * dx + dz * dz < gap * gap then
			return false
		end
	end
	return true
end

-- Keep scenery clear of the cabin yard, the trailhead and the dock lane.
local function inReservedArea(x: number, z: number, margin: number): boolean
	if dist(x, z, CABIN.x, CABIN.z) < 44 + margin then
		return true
	end
	if dist(x, z, SPAWN.x, SPAWN.z) < 26 + margin then
		return true
	end
	if dist(x, z, Zones.perch.x, Zones.perch.z) < 10 + margin then
		return true -- the summit cairn on Eagle's Perch
	end
	-- the lawn and dock between the cabin and the lake
	local toLakeX, toLakeZ = LAKE.x - CABIN.x, LAKE.z - CABIN.z
	local len = sqrt(toLakeX * toLakeX + toLakeZ * toLakeZ)
	local ux, uz = toLakeX / len, toLakeZ / len
	local px, pz = x - CABIN.x, z - CABIN.z
	local along = px * ux + pz * uz
	local across = math.abs(px * uz - pz * ux)
	return along > 0 and along < 120 and across < 20 + margin
end

----------------------------------------------------------------------------
-- Edelweiss: spread across five kinds of place so finding them all means
-- exploring the whole valley.
----------------------------------------------------------------------------

local FLOWER_QUOTAS = {
	{ where = "Ridge", count = 5 },
	{ where = "Lakeshore", count = 4 },
	{ where = "Forest", count = 5 },
	{ where = "Meadow", count = 6 },
	{ where = "Trailside", count = 2 },
}

local function classify(x: number, z: number): string?
	local h, tm, dTrail, along, bowl = HeightField.sample(x, z)
	if h < WATER + 0.8 then
		return nil
	end
	local slope = HeightField.slope(x, z)
	if inReservedArea(x, z, 0) then
		return nil
	end
	if tm > 0.25 and tm < 0.8 and h > 70 and h < 215 and slope < 38 then
		return "Ridge"
	end
	if slope > 30 then
		return nil
	end
	if bowl > 0.05 and h < WATER + 7 then
		return "Lakeshore"
	end
	if along > 0.8 and dTrail > 6.5 and dTrail < 12 and tm < 0.1 then
		return "Trailside"
	end
	if tm < 0.1 and dTrail > 14 then
		local f = HeightField.forest(x, z)
		if f > 0.15 then
			return "Forest"
		elseif f < 0 then
			return "Meadow"
		end
	end
	return nil
end

local function planFlowers(): { Flower }
	local flowers: { Flower } = {}
	local points: { Point } = {}
	local random = rng(WorldConfig.Seed * 7 + 11)
	local id = 0
	for _, quota in FLOWER_QUOTAS do
		local placed, tries = 0, 0
		while placed < quota.count and tries < 6000 do
			tries += 1
			local x = (random() * 2 - 1) * HALF
			local z = (random() * 2 - 1) * HALF
			local gap = if quota.where == "Trailside" then 90 else 64
			if farFrom(points, x, z, gap) and classify(x, z) == quota.where then
				id += 1
				placed += 1
				table.insert(flowers, { id = id, x = x, z = z, where = quota.where })
				table.insert(points, { x = x, z = z })
			end
		end
	end
	return flowers
end

----------------------------------------------------------------------------
-- Forage: chanterelles in the woods, blue gentians on meadows and ridges.
-- Repeatable XP that respawns per player.
----------------------------------------------------------------------------

local function planForage(occupied: { Point }): { ForageNode }
	local nodes: { ForageNode } = {}
	local spaced: { Point } = {}
	local random = rng(WorldConfig.Seed * 13 + 5)
	local quotas = {
		{ kind = "Chanterelle", where = "Forest", count = WorldConfig.ChanterelleCount },
		{ kind = "Gentian", where = "Meadow", count = math.ceil(WorldConfig.GentianCount * 0.6) },
		{ kind = "Gentian", where = "Ridge", count = math.floor(WorldConfig.GentianCount * 0.4) },
	}
	for _, quota in quotas do
		local placed, tries = 0, 0
		while placed < quota.count and tries < 8000 do
			tries += 1
			local x = (random() * 2 - 1) * HALF
			local z = (random() * 2 - 1) * HALF
			if farFrom(spaced, x, z, 36) and farFrom(occupied, x, z, 12) and classify(x, z) == quota.where then
				placed += 1
				table.insert(nodes, { id = #nodes + 1, kind = quota.kind, x = x, z = z, where = quota.where })
				table.insert(spaced, { x = x, z = z })
				table.insert(occupied, { x = x, z = z })
			end
		end
	end
	return nodes
end

----------------------------------------------------------------------------
-- Vegetation, rocks and cairns
----------------------------------------------------------------------------

local function jitteredGrid(cell: number, salt: number, visit: (x: number, z: number, r: () -> number) -> ())
	local n = floor(HALF / cell)
	for cx = -n, n - 1 do
		for cz = -n, n - 1 do
			local r = cellRng(cx, cz, salt)
			local x = (cx + 0.15 + r() * 0.7) * cell
			local z = (cz + 0.15 + r() * 0.7) * cell
			visit(x, z, r)
		end
	end
end

local function planTrees(occupied: { Point }): { Tree }
	local trees: { Tree } = {}

	-- Snow-laden firs in groves on the valley floor, with the odd dead tree out on the tundra.
	jitteredGrid(20, 101, function(x, z, r)
		local h, tm, dTrail, along, bowl = HeightField.sample(x, z)
		if tm > 0.12 or bowl > 0.3 or h < WATER + 2.5 then
			return
		end
		if along > 0.3 and dTrail < 8 then
			return
		end
		if inReservedArea(x, z, 6) or not farFrom(occupied, x, z, 8) then
			return
		end
		local f = HeightField.forest(x, z)
		local inForest = f > 0.1
		local chance = if inForest then math.min(0.7, (f - 0.1) * 2.1) else 0.03
		if r() < chance and HeightField.slope(x, z) < 32 then
			local dead = r() < (if inForest then 0.08 else 0.35)
			table.insert(trees, {
				kind = if dead then "Dead" else "Fir",
				x = x,
				z = z,
				scale = 0.8 + r() * 0.5,
				yaw = r() * math.pi * 2,
				variant = 1 + floor(r() * 3),
			})
		end
	end)

	-- Pines climbing the lower mountain slopes and ringing the lake.
	jitteredGrid(24, 202, function(x, z, r)
		local h, tm, _, _, bowl = HeightField.sample(x, z)
		if h < WATER + 2 or h > 190 then
			return
		end
		if inReservedArea(x, z, 6) or not farFrom(occupied, x, z, 8) then
			return
		end
		local chance = 0
		if tm > 0.03 and tm < 0.65 then
			chance = 0.6 * smoothstep(0.03, 0.12, tm) * (1 - smoothstep(150, 190, h))
		end
		local lakeD = dist(x, z, LAKE.x, LAKE.z)
		if bowl < 0.5 and lakeD > LAKE.radius - 4 and lakeD < LAKE.radius + 80 then
			chance = math.max(chance, 0.4)
		end
		if chance > 0 and r() < chance and HeightField.slope(x, z) < 40 then
			table.insert(trees, {
				kind = "Pine",
				x = x,
				z = z,
				scale = 0.75 + r() * 0.6,
				yaw = r() * math.pi * 2,
				variant = 1 + floor(r() * 4),
			})
		end
	end)

	-- Frost-bitten shrubs along the forest edges.
	jitteredGrid(30, 303, function(x, z, r)
		local h, tm, dTrail, along = HeightField.sample(x, z)
		if tm > 0.15 or h < WATER + 2 or (along > 0.3 and dTrail < 7) then
			return
		end
		if inReservedArea(x, z, 2) or not farFrom(occupied, x, z, 5) then
			return
		end
		local f = HeightField.forest(x, z)
		if f > -0.08 and f < 0.2 and r() < 0.3 then
			table.insert(trees, {
				kind = "Shrub",
				x = x,
				z = z,
				scale = 0.8 + r() * 0.6,
				yaw = r() * math.pi * 2,
				variant = 1 + floor(r() * 3),
			})
		end
	end)

	return trees
end

local function planBoulders(occupied: { Point }): { Boulder }
	local boulders: { Boulder } = {}
	jitteredGrid(44, 404, function(x, z, r)
		local h, tm, dTrail, along = HeightField.sample(x, z)
		if tm > 0.6 or h < WATER + 1 then
			return
		end
		if (along > 0.3 and dTrail < 11) or inReservedArea(x, z, 4) or not farFrom(occupied, x, z, 10) then
			return
		end
		if r() < 0.26 then
			table.insert(boulders, { x = x, z = z, radius = 2.5 + r() * r() * 7 })
		end
	end)
	return boulders
end

local function planCairns(): { Cairn }
	local cairns: { Cairn } = {}
	local side = 1
	local z = WorldConfig.SpawnZ - 70
	while z > WorldConfig.TrailEndZ + 50 do
		local x = HeightField.trailX(z) + side * 6.5
		table.insert(cairns, { x = x, z = z, yaw = z * 0.37 })
		side = -side
		z -= 115
	end
	return cairns
end

----------------------------------------------------------------------------

local cached: Plan? = nil

function Scatter.plan(): Plan
	if cached then
		return cached
	end
	local flowers = planFlowers()
	local occupied: { Point } = {}
	for _, f in flowers do
		table.insert(occupied, { x = f.x, z = f.z })
	end
	local forage = planForage(occupied)
	local plan: Plan = {
		flowers = flowers,
		forage = forage,
		trees = planTrees(occupied),
		boulders = planBoulders(occupied),
		cairns = planCairns(),
	}
	cached = plan
	return plan
end

return Scatter

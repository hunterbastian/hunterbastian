--!strict
-- TerrainBuilder: writes the HeightField into smooth Roblox terrain, chunk by chunk.
-- The lake freezes over: a sheet of ice on top, dark water in a few open leads.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WorldConfig = require(Shared:WaitForChild("WorldConfig"))
local HeightField = require(Shared:WaitForChild("HeightField"))
local Scatter = require(Shared:WaitForChild("Scatter"))

local TerrainBuilder = {}

local MATERIALS: { [string]: Enum.Material } = {
	Grass = Enum.Material.Grass,
	LeafyGrass = Enum.Material.LeafyGrass,
	Ground = Enum.Material.Ground,
	Rock = Enum.Material.Rock,
	Slate = Enum.Material.Slate,
	Snow = Enum.Material.Snow,
	Glacier = Enum.Material.Glacier,
	Sand = Enum.Material.Sand,
	Mud = Enum.Material.Mud,
	Cobblestone = Enum.Material.Cobblestone,
}

-- A frozen northern palette: blue-white snow, straw-coloured tundra grass, frost-grey stone,
-- pale glacier ice and a worn grey road.
local PALETTE: { [Enum.Material]: Color3 } = {
	[Enum.Material.Snow] = Color3.fromRGB(226, 233, 242),
	[Enum.Material.Glacier] = Color3.fromRGB(170, 204, 228),
	[Enum.Material.Ice] = Color3.fromRGB(168, 200, 222),
	[Enum.Material.Grass] = Color3.fromRGB(150, 138, 96),
	[Enum.Material.LeafyGrass] = Color3.fromRGB(104, 104, 80),
	[Enum.Material.Ground] = Color3.fromRGB(104, 94, 84),
	[Enum.Material.Rock] = Color3.fromRGB(120, 124, 130),
	[Enum.Material.Slate] = Color3.fromRGB(84, 88, 96),
	[Enum.Material.Sand] = Color3.fromRGB(140, 140, 138),
	[Enum.Material.Mud] = Color3.fromRGB(70, 66, 62),
	[Enum.Material.Cobblestone] = Color3.fromRGB(128, 126, 122),
}

function TerrainBuilder.applyPalette()
	local terrain = workspace.Terrain
	for material, color in PALETTE do
		terrain:SetMaterialColor(material, color)
	end
	terrain.WaterColor = Color3.fromRGB(22, 52, 66)
	terrain.WaterTransparency = 0.35
	terrain.WaterReflectance = 0.4
	terrain.WaterWaveSize = 0.04
	terrain.WaterWaveSpeed = 3
end

-- A few dark open leads in the lake ice.
local function openWater(x: number, z: number): boolean
	return math.noise(x / 18 + 0.37, z / 18 + 0.61, 91.7) > 0.6
end

-- Generates the whole valley. `onProgress` receives 0..1; pass `yieldBetweenChunks`
-- in a live server so it keeps breathing while it works.
function TerrainBuilder.generate(onProgress: ((number) -> ())?, yieldBetweenChunks: boolean?)
	local terrain = workspace.Terrain
	terrain:Clear()

	local s = WorldConfig.VoxelSize
	local n = WorldConfig.ChunkColumns
	local half = WorldConfig.HalfSize
	local water = WorldConfig.WaterLevel
	local chunks = (half * 2) // (n * s)
	local total = chunks * chunks
	local done = 0

	local AIR, WATER, ROCK, ICE = Enum.Material.Air, Enum.Material.Water, Enum.Material.Rock, Enum.Material.Ice

	for cx = 0, chunks - 1 do
		for cz = 0, chunks - 1 do
			local x0 = -half + cx * n * s
			local z0 = -half + cz * n * s
			local heights, surfaceNames, maxH = HeightField.block(x0, z0, n)
			local ny = math.ceil(math.max(maxH, water) / s) + 1

			local materials: { { { Enum.Material } } } = table.create(n)
			local occupancy: { { { number } } } = table.create(n)

			for i = 1, n do
				local matsX: { { Enum.Material } } = table.create(ny)
				local occX: { { number } } = table.create(ny)
				for j = 1, ny do
					matsX[j] = table.create(n, AIR)
					occX[j] = table.create(n, 0)
				end
				materials[i], occupancy[i] = matsX, occX

				local colX = x0 + (i - 0.5) * s
				for k = 1, n do
					local h = heights[i][k]
					local surface = MATERIALS[surfaceNames[i][k]]
					-- the top layer of the lake is ice, except in the open leads
					local lakeTop = if openWater(colX, z0 + (k - 0.5) * s) then WATER else ICE
					for j = 1, ny do
						local y0 = (j - 1) * s
						local y1 = y0 + s
						if y1 <= h then
							-- Solid. Deeper voxels are rock, so cliff faces show stone beneath the turf.
							matsX[j][k] = if h - y1 < 6 then surface else ROCK
							occX[j][k] = 1
						elseif y0 < h then
							local fill = (h - y0) / s
							if y1 <= water then
								-- Underwater surface voxel: round to solid or water so no air hides under the lake.
								matsX[j][k] = if fill >= 0.5 then surface elseif y1 > water - s then lakeTop else WATER
								occX[j][k] = 1
							else
								matsX[j][k] = surface
								occX[j][k] = fill
							end
						elseif y0 < water then
							matsX[j][k] = if y1 > water - s then lakeTop else WATER
							occX[j][k] = math.min(1, (water - y0) / s)
						else
							break -- everything above is air
						end
					end
				end
			end

			local region = Region3.new(Vector3.new(x0, 0, z0), Vector3.new(x0 + n * s, ny * s, z0 + n * s))
			terrain:WriteVoxels(region:ExpandToGrid(s), s, materials, occupancy)

			done += 1
			if onProgress then
				onProgress(done / total)
			end
			if yieldBetweenChunks then
				task.wait()
			end
		end
	end

	-- Boulders, half-buried so they read as part of the land.
	for _, boulder in Scatter.plan().boulders do
		local y = HeightField.height(boulder.x, boulder.z)
		local material = if boulder.radius > 5.5 then Enum.Material.Slate else Enum.Material.Rock
		terrain:FillBall(Vector3.new(boulder.x, y - boulder.radius * 0.35, boulder.z), boulder.radius, material)
	end
end

return TerrainBuilder

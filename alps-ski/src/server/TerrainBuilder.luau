--!native
--!strict
-- Writes the mountain into Roblox Terrain.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Mountain = require(Shared.Mountain)

local TerrainBuilder = {}

local VOXEL = 4
local CHUNK = 32
local DEPTH = 4 -- voxels kept under the lowest surface in a chunk

-- Sand is recoloured to near-white: its fine ripples read as groomed corduroy,
-- and the ski controller tells pistes from powder by this material.
local MATERIALS = {
	groomed = Enum.Material.Sand,
	powder = Enum.Material.Snow,
	ice = Enum.Material.Glacier,
	rock = Enum.Material.Slate,
}

local function colours(terrain: Terrain)
	terrain:SetMaterialColor(Enum.Material.Sand, Color3.fromRGB(226, 235, 244))
	terrain:SetMaterialColor(Enum.Material.Snow, Color3.fromRGB(246, 249, 252))
	terrain:SetMaterialColor(Enum.Material.Glacier, Color3.fromRGB(176, 208, 226))
	terrain:SetMaterialColor(Enum.Material.Slate, Color3.fromRGB(98, 101, 108))
end

function TerrainBuilder.build(terrain: Terrain, onProgress: ((number) -> ())?)
	colours(terrain)

	local map = Config.Map
	local columnsX = (map.maxX - map.minX) // VOXEL
	local columnsZ = (map.maxZ - map.minZ) // VOXEL
	local air = Enum.Material.Air
	local clock = os.clock()

	for startX = 0, columnsX - 1, CHUNK do
		for startZ = 0, columnsZ - 1, CHUNK do
			-- One extra column on every side, so steepness needs no more height calls.
			local surface: { { number } } = table.create(CHUNK + 2)
			local low, high = math.huge, -math.huge
			for ix = 0, CHUNK + 1 do
				local row = table.create(CHUNK + 2, 0)
				local x = map.minX + (startX + ix - 0.5) * VOXEL
				for iz = 0, CHUNK + 1 do
					local h = Mountain.height(x, map.minZ + (startZ + iz - 0.5) * VOXEL)
					row[iz + 1] = h
					low = math.min(low, h)
					high = math.max(high, h)
				end
				surface[ix + 1] = row
			end

			local bottom = low // VOXEL - DEPTH
			local layers = high // VOXEL + 2 - bottom
			local materials = table.create(CHUNK)
			local occupancy = table.create(CHUNK)
			for ix = 1, CHUNK do
				local materialRows, occupancyRows = table.create(layers), table.create(layers)
				for iy = 1, layers do
					materialRows[iy] = table.create(CHUNK, air)
					occupancyRows[iy] = table.create(CHUNK, 0)
				end
				local x = map.minX + (startX + ix - 0.5) * VOXEL
				for iz = 1, CHUNK do
					local h = surface[ix + 1][iz + 1]
					local dx = (surface[ix + 2][iz + 1] - surface[ix][iz + 1]) / (2 * VOXEL)
					local dz = (surface[ix + 1][iz + 2] - surface[ix + 1][iz]) / (2 * VOXEL)
					local z = map.minZ + (startZ + iz - 0.5) * VOXEL
					local material = MATERIALS[Mountain.surface(x, z, math.sqrt(dx * dx + dz * dz))]
					local filled = h / VOXEL - bottom
					for iy = 1, layers do
						local amount = filled - (iy - 1)
						if amount <= 0 then
							break
						end
						materialRows[iy][iz] = material
						occupancyRows[iy][iz] = math.min(amount, 1)
					end
				end
				materials[ix] = materialRows
				occupancy[ix] = occupancyRows
			end

			local corner = Vector3.new(map.minX + startX * VOXEL, bottom * VOXEL, map.minZ + startZ * VOXEL)
			local size = Vector3.new(CHUNK, layers, CHUNK) * VOXEL
			terrain:WriteVoxels(Region3.new(corner, corner + size), VOXEL, materials, occupancy)

			if os.clock() - clock > 0.08 then
				if onProgress then
					onProgress((startX + startZ / columnsZ * CHUNK) / columnsX)
				end
				task.wait()
				clock = os.clock()
			end
		end
	end
end

return TerrainBuilder

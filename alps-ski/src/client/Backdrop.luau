--!native
--!strict
-- The rest of the Alps. The Landscape is cut into tiles, like a world partition grid:
-- each is one smooth mesh with its own painted texture. Tiles under the ski area sit
-- just below the real Terrain and stand in for it wherever it has not streamed in.
-- Made on each client, so it costs the server and the network nothing.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Landscape = require(Shared.Landscape)
local Mountain = require(Shared.Mountain)
local FrameBudget = require(script.Parent.FrameBudget)
local MeshKit = require(script.Parent.MeshKit)

local Backdrop = {}

local MAP = Config.Map
local TILE = 1920
local TILES = (Landscape.maxX - Landscape.minX) // TILE
local HOLLOW = 37 -- studs looked at to each side, to tell a gully from a rib
local BORDER = 1 / 64 -- share of a texture that overlaps the next tile's, to hide seams

local function smooth(a: number, b: number, value: number): number
	local t = math.clamp((value - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

-- Studs inside the ski area's Terrain; negative outside it.
local function inside(x: number, z: number): number
	return math.min(x - MAP.minX, MAP.maxX - x, z - MAP.minZ, MAP.maxZ - z)
end

local function ground(x: number, z: number): number
	return if inside(x, z) > -60 then Mountain.height(x, z) else Landscape.height(x, z)
end

-- Under the Terrain, take the lowest snow nearby so the mesh never pokes through.
local function meshHeight(x: number, z: number, spacing: number): number
	local depth = inside(x, z)
	if depth <= 0 then
		return ground(x, z)
	end
	local reach = spacing * 0.75
	local lowest = ground(x, z)
	for ox = -1, 1 do
		for oz = -1, 1 do
			lowest = math.min(lowest, ground(x + ox * reach, z + oz * reach))
		end
	end
	return lowest - 5
end

-- Paint ----------------------------------------------------------------------
local SNOW = { 0.955, 0.968, 0.985 }
local ROCKS = { { 0.35, 0.36, 0.39 }, { 0.24, 0.255, 0.295 }, { 0.44, 0.435, 0.44 } }
local FOREST = { 0.155, 0.215, 0.205 }
local SHADE = { 0.55, 0.63, 0.76 } -- what sky light alone does to a colour

local SUN = Vector3.new(0.764, 0.617, -0.182).Unit -- Lighting's sun at start-up
function Backdrop.setSun(direction: Vector3)
	SUN = direction.Unit
end

local function paint(minX: number, minZ: number, res: number): buffer
	local PAD = res * BORDER
	local texel = TILE / (res - 2 * PAD)
	local RING = math.max(1, math.round(HOLLOW / texel))
	local wide = res + 2 * RING
	local hs = buffer.create(wide * wide * 4)
	for row = 0, wide - 1 do
		local z = minZ + (row - RING + 0.5 - PAD) * texel
		for column = 0, wide - 1 do
			local x = minX + (column - RING + 0.5 - PAD) * texel
			buffer.writef32(hs, (row * wide + column) * 4, ground(x, z))
		end
		FrameBudget.breathe()
	end
	local pixels = buffer.create(res * res * 4)
	local sx, sy, sz = SUN.X, SUN.Y, SUN.Z
	for row = 0, res - 1 do
		local z = minZ + (row + 0.5 - PAD) * texel
		for column = 0, res - 1 do
			local x = minX + (column + 0.5 - PAD) * texel
			local at = ((row + RING) * wide + column + RING) * 4
			local h = buffer.readf32(hs, at)
			local gx = (buffer.readf32(hs, at + 4) - buffer.readf32(hs, at - 4)) / (2 * texel)
			local gz = (buffer.readf32(hs, at + wide * 4) - buffer.readf32(hs, at - wide * 4)) / (2 * texel)
			local steep = math.sqrt(gx * gx + gz * gz)
			local _, mx, mz = Landscape.relief(x, z)
			local slab = math.sqrt(mx * mx + mz * mz)
			-- Gullies fill with snow; ribs are blown clear.
			local round = (
				buffer.readf32(hs, at + RING * 4)
				+ buffer.readf32(hs, at - RING * 4)
				+ buffer.readf32(hs, at + RING * wide * 4)
				+ buffer.readf32(hs, at - RING * wide * 4)
			) / 4
			local hollow = math.clamp((round - h) / (RING * texel) * 2.4, -0.7, 0.9)
			local bare = Landscape.bare(x, z, h, slab * 0.62 + steep * 0.38 - hollow)

			-- Up high, wind plasters snow into every crack and small ledge of the rock.
			if bare > 0 then
				local high = smooth(700, 2100, h + math.noise(x / 520, z / 520, 61.3) * 700)
				local grain = math.noise(x / 44, h / 27, z / 44) + math.noise(x / 17, h / 13, z / 17) * 0.8
				bare *= 1 - high * smooth(-0.12, 0.42, grain + hollow * 0.8) * 0.85
			end

			-- Rock: beds of slightly different stone, stained darker down the face.
			local bed = math.noise(h / 210 + x / 340, z / 340, 5.3)
			local stain = math.noise(x / 29, z / 29, h / 120)
			local tone = math.clamp(0.5 + bed * 1.3, 0, 1)
			local first, second = ROCKS[1], if bed > 0 then ROCKS[3] else ROCKS[2]
			local mix = math.abs(tone - 0.5) * 2
			local light = 1 + stain * 0.3
			local r = (first[1] + (second[1] - first[1]) * mix) * light
			local g = (first[2] + (second[2] - first[2]) * mix) * light
			local b = (first[3] + (second[3] - first[3]) * mix) * light

			r += (SNOW[1] - r) * (1 - bare)
			g += (SNOW[2] - g) * (1 - bare)
			b += (SNOW[3] - b) * (1 - bare)

			-- Forest climbs the lower slopes, thinning towards the tree line.
			local line = Config.TreeLine + math.noise(x / 420, z / 420, 2.2) * 260
			local woods = smooth(line, line - 260, h)
				* smooth(0.1, 0.24, steep)
				* (1 - smooth(1.05, 1.35, steep))
			if woods > 0 and inside(x, z) < 0 then
				local stand = math.noise(x / 240, z / 240, 7.7) + math.noise(x / 17, z / 17, 3.1) * 0.8
				woods *= smooth(-0.32, 0.12, stand) * 0.92
				local leaf = 1 + math.noise(x / 9, z / 9, 13.7) * 0.7
				r += (FOREST[1] * leaf - r) * woods
				g += (FOREST[2] * leaf - g) * woods
				b += (FOREST[3] * leaf - b) * woods
			end

			-- The mesh is lit by the engine at its own coarse slope. Paint in what
			-- the finer slope would have caught, and the shadows of other peaks.
			local fine = math.max((sy - gx * sx - gz * sz) / math.sqrt(1 + steep * steep), 0)
			local coarse = math.max((sy - mx * sx - mz * sz) / math.sqrt(1 + mx * mx + mz * mz), 0)
			local relight = math.clamp((0.42 + fine) / (0.42 + coarse), 0.55, 1.35)
			local sun, sky = Landscape.light(x, z)
			local dark = (1 - sun) * smooth(0, 0.35, coarse)
			local open = relight * (0.62 + 0.38 * sky)
			r = math.clamp(r * open * (1 + (SHADE[1] - 1) * dark), 0, 1)
			g = math.clamp(g * open * (1 + (SHADE[2] - 1) * dark), 0, 1)
			b = math.clamp(b * open * (1 + (SHADE[3] - 1) * dark), 0, 1)
			buffer.writeu32(
				pixels,
				(row * res + column) * 4,
				bit32.bor(
					math.round(r * 255),
					math.round(g * 255) * 256,
					math.round(b * 255) * 65536,
					0xFF000000
				)
			)
		end
		FrameBudget.breathe()
	end
	return pixels
end

-- Mesh -----------------------------------------------------------------------
-- Cells along a tile's side. Tiles on and next to the ski area are the finest.
local function detail(i: number, j: number): number
	if i < 0 or j < 0 or i >= TILES or j >= TILES then
		return 32
	end
	local x, z = Landscape.minX + (i + 0.5) * TILE, Landscape.minZ + (j + 0.5) * TILE
	local fine = math.abs(x) < TILE and z > -TILE and z < 6100
	return if fine then (if FrameBudget.handheld then 32 else 64) else 32
end

type Piece = { vertices: { MeshKit.Vertex }, corners: { number } }

-- Parts can be at most 2048 studs tall, and some of these faces are taller. Those are
-- cut in two by height; shared normals keep the join invisible.
local function split(vertices: { MeshKit.Vertex }, corners: { number }): { Piece }
	local low, high = math.huge, -math.huge
	for _, vertex in vertices do
		low, high = math.min(low, vertex.position.Y), math.max(high, vertex.position.Y)
	end
	if high - low < 2000 then
		return { { vertices = vertices, corners = corners } }
	end
	local pieces: { Piece } = { { vertices = {}, corners = {} }, { vertices = {}, corners = {} } }
	local moved: { { [number]: number } } = { {}, {} }
	for at = 1, #corners, 3 do
		local height = 0
		for offset = 0, 2 do
			height += vertices[corners[at + offset]].position.Y / 3
		end
		local side = if height < (low + high) / 2 then 1 else 2
		local piece = pieces[side]
		for offset = 0, 2 do
			local old = corners[at + offset]
			if not moved[side][old] then
				table.insert(piece.vertices, vertices[old])
				moved[side][old] = #piece.vertices
			end
			table.insert(piece.corners, moved[side][old])
		end
	end
	return pieces
end

function Backdrop.build(tile: Tile): { MeshPart }?
	local i, j = tile.i, tile.j
	local minX, minZ = Landscape.minX + i * TILE, Landscape.minZ + j * TILE
	local cells = detail(i, j)
	local spacing = TILE / cells
	local wide = cells + 3 -- one extra ring, for normals that match the next tile's

	local hs = table.create(wide * wide, 0)
	for row = 0, wide - 1 do
		for column = 0, wide - 1 do
			local x, z = minX + (column - 1) * spacing, minZ + (row - 1) * spacing
			hs[row * wide + column + 1] = meshHeight(x, z, spacing)
		end
		FrameBudget.breathe()
	end
	local function h(column: number, row: number): number
		return hs[(row + 1) * wide + column + 2]
	end

	-- Where a coarser tile joins on, bring every other vertex onto its edge.
	local sides = {
		left = detail(i - 1, j) < cells,
		right = detail(i + 1, j) < cells,
		back = detail(i, j - 1) < cells,
		front = detail(i, j + 1) < cells,
	}
	local function y(column: number, row: number): number
		if row % 2 == 1 and ((column == 0 and sides.left) or (column == cells and sides.right)) then
			return (h(column, row - 1) + h(column, row + 1)) / 2
		elseif column % 2 == 1 and ((row == 0 and sides.back) or (row == cells and sides.front)) then
			return (h(column - 1, row) + h(column + 1, row)) / 2
		end
		return h(column, row)
	end

	local vertices: { MeshKit.Vertex } = table.create((cells + 1) ^ 2)
	local corners: { number } = table.create(cells * cells * 6)
	local inner = 1 - 2 * BORDER
	for row = 0, cells do
		for column = 0, cells do
			-- Weighted normal: every face round the vertex counts by its area. On a
			-- grid that comes down to the slope between the neighbours each side.
			local slopeX = h(column + 1, row) - h(column - 1, row)
			local slopeZ = h(column, row + 1) - h(column, row - 1)
			table.insert(vertices, {
				position = Vector3.new(minX + column * spacing, y(column, row), minZ + row * spacing),
				normal = Vector3.new(-slopeX, 2 * spacing, -slopeZ).Unit,
				uv = Vector2.new(BORDER + column / cells * inner, BORDER + row / cells * inner),
			})
			if column < cells and row < cells then
				local a = row * (cells + 1) + column + 1
				local b, c = a + cells + 1, a + 1
				local d = b + 1
				-- Split each square along its flatter diagonal, which keeps crests sharp.
				if
					math.abs(h(column, row) - h(column + 1, row + 1))
					< math.abs(h(column + 1, row) - h(column, row + 1))
				then
					for _, corner in { a, b, d, a, d, c } do
						table.insert(corners, corner)
					end
				else
					for _, corner in { a, b, c, c, b, d } do
						table.insert(corners, corner)
					end
				end
			end
		end
	end

	local parts = {}
	for _, piece in split(vertices, corners) do
		local part = MeshKit.part(piece.vertices, piece.corners)
		if not part then
			return nil
		end
		part.Name = `Tile{i}_{j}`
		part.Color = Color3.fromRGB(226, 232, 242)
		table.insert(parts, part)
	end
	return parts
end

-- Without mesh permission: the same range in big flat facets, made of wedges.
local function triangle(parent: Instance, a: Vector3, b: Vector3, c: Vector3, color: Color3)
	local ab, ac, bc = b - a, c - a, c - b
	local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if abd > acd and abd > bcd then
		c, a = a, c
	elseif acd > bcd and acd > abd then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local right = ac:Cross(ab).Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local tall = math.abs(ab:Dot(up))
	for index = 1, 2 do
		local wedge = Instance.new("WedgePart")
		wedge.Anchored = true
		wedge.CanCollide = false
		wedge.CanQuery = false
		wedge.CanTouch = false
		wedge.CastShadow = false
		wedge.TopSurface = Enum.SurfaceType.Smooth
		wedge.BottomSurface = Enum.SurfaceType.Smooth
		wedge.Color = color
		wedge.Material = Enum.Material.SmoothPlastic
		local edge = if index == 1 then ab else ac
		local far = if index == 1 then b else c
		wedge.Size = Vector3.new(4, tall, math.abs(edge:Dot(back)))
		wedge.CFrame = CFrame.fromMatrix(
			(a + far) / 2,
			if index == 1 then right else -right,
			up,
			if index == 1 then back else -back
		)
		wedge.Parent = parent
	end
end

local function facets(folder: Instance)
	local step = 320
	local snow, rock = Color3.fromRGB(240, 245, 250), Color3.fromRGB(112, 110, 114)
	for x = Landscape.minX + 960, Landscape.maxX - 960 - step, step do
		for z = Landscape.minZ + 1920, Landscape.maxZ - 960 - step, step do
			if inside(x + step / 2, z + step / 2) < step / 2 then
				local function at(ox: number, oz: number): Vector3
					return Vector3.new(x + ox, Landscape.relief(x + ox, z + oz) - 6, z + oz)
				end
				local a, b, c, d = at(0, 0), at(step, 0), at(0, step), at(step, step)
				for _, face in { { a, b, c }, { b, d, c } } do
					local up = math.abs((face[2] - face[1]):Cross(face[3] - face[1]).Unit.Y)
					triangle(folder, face[1], face[2], face[3], if up < 0.76 then rock else snow)
				end
			end
		end
		FrameBudget.breathe()
	end
end

export type Tile = { i: number, j: number, far: number, res: number }

-- Every tile, with what the start gates look at first.
function Backdrop.tiles(): { Tile }
	local tiles = {}
	for i = 0, TILES - 1 do
		for j = 0, TILES - 1 do
			local x, z = Landscape.minX + (i + 0.5) * TILE, Landscape.minZ + (j + 0.5) * TILE
			local far = math.max(-inside(x, z), 0)
			local detailed = far < 2600 or (z > MAP.maxZ and far < 4900)
			local res = if inside(x, z) > 0
				then 128
				elseif far < 1900 then 384
				elseif detailed then 256
				else 128
			if FrameBudget.handheld then
				res //= 2
			end
			table.insert(tiles, { i = i, j = j, far = far, res = res })
		end
	end
	table.sort(tiles, function(a, b)
		-- The start gates look south, so that side is painted first.
		return a.far - a.j * 700 < b.far - b.j * 700
	end)
	return tiles
end

function Backdrop.dress(parts: { MeshPart }, tile: Tile, res: number)
	local minX, minZ = Landscape.minX + tile.i * TILE, Landscape.minZ + tile.j * TILE
	local texture = MeshKit.image(res, res, paint(minX, minZ, res))
	if texture then
		for _, part in parts do
			part.Color = Color3.new(1, 1, 1);
			(part :: any).TextureContent = texture
		end
	end
end

function Backdrop.create(parent: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "Backdrop"
	folder.Parent = parent

	local built: { [number]: { MeshPart } } = {}
	local tiles = Backdrop.tiles()
	for index, tile in tiles do
		local parts = Backdrop.build(tile)
		if parts then
			for _, part in parts do
				part.Parent = folder
			end
			built[index] = parts
		elseif index == 1 then
			warn("FIRN: for the full mountains, allow Mesh / Image APIs in Experience Settings > Security.")
			facets(folder)
			parent:SetAttribute("HorizonReady", true)
			return
		end
	end
	-- A quick coat over everything first, so play can start; then the fine one.
	for index, tile in tiles do
		if built[index] then
			Backdrop.dress(built[index], tile, 64)
		end
	end
	parent:SetAttribute("HorizonReady", true)
	for index, tile in tiles do
		if built[index] and tile.res > 64 then
			Backdrop.dress(built[index], tile, tile.res)
		end
	end
end

return Backdrop

--!native
--!strict
-- A sea of cloud lying in the valleys, below the peaks and clear of the runs. Two
-- parts make up its volume: a stack of thin, rolling sheets for the body, seen from
-- above, and soft puffs that turn to face you, which carry it when seen side-on.
-- The sky's own clouds are the engine's, set in default.project.json.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Landscape = require(Shared.Landscape)
local Rng = require(Shared.Rng)
local FrameBudget = require(script.Parent.FrameBudget)
local MeshKit = require(script.Parent.MeshKit)

local CloudSea = {}

local TILE, CELLS = 1920, 26
local SHEETS = 5
local BASE, GAP = 205, 34
-- A touch of part transparency is what makes the engine use each point's own.
local CLEAR = 0.02
local SUNLIT = Color3.fromRGB(255, 251, 244)
local SHADED = Color3.fromRGB(178, 196, 222)

export type Tile = { i: number, j: number, sheet: number }

local function smooth(a: number, b: number, value: number): number
	local t = math.clamp((value - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

local function billow(x: number, z: number): number
	return math.noise(x / 760, z / 760, 3.7) * 1.1
		+ math.noise(x / 290, z / 290, 9.1) * 0.55
		+ math.noise(x / 120, z / 120, 17.3) * 0.22
end

-- How far a point is outside the ski area, which stays clear.
local function outside(x: number, z: number): number
	local map = Config.Map
	local dx = math.max(map.minX - x, x - map.maxX, 0)
	local dz = math.max(map.minZ - z, z - map.maxZ, 0)
	return math.sqrt(dx * dx + dz * dz)
end

function CloudSea.tiles(): { Tile }
	local tiles = {}
	for sheet = 1, SHEETS do
		for i = 0, (Landscape.maxX - Landscape.minX) // TILE - 1 do
			for j = 0, (Landscape.maxZ - Landscape.minZ) // TILE - 1 do
				table.insert(tiles, { i = i, j = j, sheet = sheet })
			end
		end
	end
	return tiles
end

-- One sheet over one tile, or nil if there is no cloud there.
function CloudSea.build(tile: Tile): MeshPart?
	local minX, minZ = Landscape.minX + tile.i * TILE, Landscape.minZ + tile.j * TILE
	local spacing = TILE / CELLS
	local rise = (tile.sheet - 1) / (SHEETS - 1)
	local wide = CELLS + 1
	local vertices: { MeshKit.Vertex } = table.create(wide * wide)
	local corners: { number } = {}
	for row = 0, CELLS do
		for column = 0, CELLS do
			local x, z = minX + column * spacing, minZ + row * spacing
			local roll = billow(x, z)
			local y = BASE + (tile.sheet - 1) * GAP + roll * (18 + 34 * rise)
			local away = outside(x, z)
			local alpha = 0
			if away > 60 then
				local ground = Landscape.relief(x, z)
				-- Thick low down; only the tops of the billows reach the upper sheets.
				local body = roll + 0.62 * smooth(60, 900, away) - rise * 0.95
				alpha = smooth(-0.1, 0.42, body) * smooth(-10, 75, y - ground) * (0.72 - 0.2 * rise)
			end
			local slopeX = (billow(x + 40, z) - billow(x - 40, z)) * 0.9
			local slopeZ = (billow(x, z + 40) - billow(x, z - 40)) * 0.9
			local lit = math.clamp(0.25 + 0.75 * rise - slopeX * 0.8 + slopeZ * 0.25, 0, 1)
			table.insert(vertices, {
				position = Vector3.new(x, y, z),
				normal = Vector3.new(-slopeX, 1, -slopeZ).Unit,
				color = SHADED:Lerp(SUNLIT, lit),
				alpha = alpha,
			})
		end
	end
	for row = 0, CELLS - 1 do
		for column = 0, CELLS - 1 do
			local a = row * wide + column + 1
			local b, c, d = a + wide, a + 1, a + wide + 1
			local most = 0
			for _, corner in { a, b, c, d } do
				most = math.max(most, vertices[corner].alpha :: number)
			end
			if most > 0.02 then
				-- Both sides, so the cloud is there from the village too.
				for _, corner in { a, b, d, a, d, c, d, b, a, c, d, a } do
					table.insert(corners, corner)
				end
			end
		end
	end
	if #corners == 0 then
		return nil
	end
	return MeshKit.part(vertices, corners, { transparency = CLEAR })
end

export type Puff = { position: Vector3, width: number, height: number, model: number }

function CloudSea.puffs(): { Puff }
	local random = Rng.new(4103)
	local puffs = {}
	local cell = 340
	for x = Landscape.minX + 900, Landscape.maxX - 900, cell do
		for z = Landscape.minZ + 900, Landscape.maxZ - 900, cell do
			local px, pz = x + random(-150, 150), z + random(-150, 150)
			local width, squash, pick = random(620, 1150), random(0.4, 0.58), random()
			local away = outside(px, pz)
			local body = billow(px, pz) + 0.62 * smooth(60, 900, away)
			local ground = Landscape.relief(px, pz)
			if away > width * 0.55 and body > 0.3 and ground < BASE then
				local y = BASE + 20 + 70 * smooth(0.3, 1.2, body)
				table.insert(puffs, {
					position = Vector3.new(px, y, pz),
					width = width,
					height = width * squash,
					model = pick * 3 // 1 + 1,
				})
			end
		end
	end
	return puffs
end

-- A soft, lumpy disc one stud across, facing -Z: solid in the middle, nothing at the rim.
function CloudSea.puffModel(variant: number): MeshPart?
	local spokes, rings = 28, 7
	local vertices: { MeshKit.Vertex } = {}
	local corners: { number } = {}
	for ring = 0, rings do
		local r = ring / rings
		for spoke = 0, spokes - 1 do
			local angle = spoke / spokes * math.pi * 2
			local cx, cy = math.cos(angle), math.sin(angle)
			-- Billowed along the top, flatter underneath.
			local lump = math.noise(cx * 1.6, cy * 1.6, variant * 5.3) * 0.3
				+ math.noise(cx * 3.7, cy * 3.7, variant * 9.1) * 0.16
			local reach = 0.4 * r * (1 + lump * (if cy > 0 then 1 else 0.4))
			local px, py = cx * reach, cy * reach
			local grain = math.noise(px * 7, py * 7, variant * 3.1)
			local lit = math.clamp(0.66 + py * 1.7 + grain * 0.7, 0, 1)
			table.insert(vertices, {
				position = Vector3.new(px, py, 0),
				normal = Vector3.new(px, 1, -0.4).Unit,
				color = SHADED:Lerp(SUNLIT, lit),
				alpha = (1 - smooth(0.3, 1, r)) * math.clamp(0.8 + grain * 0.6, 0, 0.95),
			})
		end
	end
	for ring = 0, rings - 1 do
		for spoke = 0, spokes - 1 do
			local a, b = ring * spokes + spoke + 1, ring * spokes + (spoke + 1) % spokes + 1
			local c, d = a + spokes, b + spokes
			for _, corner in { a, d, c, a, b, d } do
				table.insert(corners, corner)
			end
		end
	end
	return MeshKit.part(vertices, corners, { transparency = CLEAR })
end

-- Sheets seen edge-on would show as lines, so they fade out as you drop towards their
-- level, and are gone by the time you are under them.
function CloudSea.sheetFade(camera: Vector3, sheet: Vector3): number
	local flat = Vector3.new(camera.X - sheet.X, 0, camera.Z - sheet.Z).Magnitude
	return smooth(0.09, 0.2, (camera.Y - sheet.Y) / (flat + TILE / 2))
end

function CloudSea.create(parent: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "CloudSea"
	folder.Parent = parent

	local sheets: { MeshPart } = {}
	local homes: { CFrame } = {}
	local layers: { number } = {}
	for _, tile in CloudSea.tiles() do
		local part = CloudSea.build(tile)
		if part then
			part.Name = "Sheet" .. tile.sheet
			part.Transparency = 1
			table.insert(sheets, part)
			table.insert(homes, part.CFrame)
			table.insert(layers, tile.sheet)
			part.Parent = folder
		end
	end
	if #sheets == 0 then
		return -- meshes are not allowed here
	end

	local models = {}
	for variant = 1, 3 do
		models[variant] = CloudSea.puffModel(variant)
	end
	local puffs: { MeshPart } = {}
	local places: { Vector3 } = {}
	for index, puff in CloudSea.puffs() do
		local model = models[puff.model]
		if model then
			local part = model:Clone()
			part.Name = "Puff"
			part.Size = Vector3.new(model.Size.X * puff.width, model.Size.Y * puff.height, 0.05)
			part.Position = puff.position
			table.insert(puffs, part)
			table.insert(places, puff.position)
			part.Parent = folder
		end
		if index % 10 == 0 then
			FrameBudget.breathe()
		end
	end

	-- Fewer of both on machines that are struggling.
	local level = FrameBudget.level
	FrameBudget.onLevel(function(now)
		level = now
		for index, part in puffs do
			part.Transparency = if index % 3 < level then CLEAR else 1
		end
	end)

	local parts: { BasePart } = {}
	table.move(sheets, 1, #sheets, 1, parts :: any)
	table.move(puffs, 1, #puffs, #parts + 1, parts :: any)
	local frames: { CFrame } = table.create(#parts)
	local sinceFade = 1
	RunService.PreRender:Connect(function(dt)
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local eye = camera.CFrame.Position
		local now = Workspace:GetServerTimeNow() % 3600
		for index, home in homes do
			-- The sheets slide past each other, so the billows slowly change shape.
			local phase = now / 47 + layers[index] * 1.3
			frames[index] = home
				+ Vector3.new(math.sin(phase) * 26, math.sin(phase * 0.7) * 5, math.cos(phase) * 18)
		end
		for index, place in places do
			local phase = now / 61 + index
			local at = place + Vector3.new(math.sin(phase) * 40, math.cos(phase * 1.3) * 7, 0)
			frames[#homes + index] = CFrame.lookAt(at, eye)
		end
		Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)

		sinceFade += dt
		if sinceFade > 0.1 then
			sinceFade = 0
			for index, part in sheets do
				local shown = level == 3 or layers[index] % 2 == 1
				local fade = if shown then CloudSea.sheetFade(eye, homes[index].Position) else 0
				local wanted = 1 - fade * (1 - CLEAR)
				if math.abs(part.Transparency - wanted) > 0.01 then
					part.Transparency = wanted
				end
			end
		end
	end)
end

return CloudSea

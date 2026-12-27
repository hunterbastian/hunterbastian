-- The horizon, forest, clouds, spline tool and frame budget, built by the real client
-- code against a stand-in AssetService that enforces Roblox's published limits.
local fs = require("@lune/fs")
local Harness = require("./harness")
local E = Harness.environment
local Vector3, Color3 = E.Vector3, E.Color3

local MAX_VERTICES, MAX_TRIANGLES, MAX_IMAGE, MAX_PART = 60000, 20000, 1024, 2048

return function(check)
	local allowed = true
	local open, mostOpen = 0, 0 -- editable objects alive at once
	local function editable(object)
		open += 1
		mostOpen = math.max(mostOpen, open)
		object.Destroy = function()
			open -= 1
		end
		return object
	end
	local saved = {}
	for _, name in { "AssetService", "RunService", "UserInputService", "Workspace", "Players" } do
		saved[name] = Harness.services[name]
	end
	local realEnum = E.Enum
	E.Enum = setmetatable({ CreateContentResult = { Success = 1 } }, {
		__index = function(_, key)
			return realEnum[key]
		end,
	})
	E.Content = {
		fromObject = function(object)
			return object
		end,
	}
	E.warn = function() end
	Harness.services.Players = {}
	Harness.services.RunService = {}
	Harness.services.UserInputService = { TouchEnabled = false, MouseEnabled = true }
	Harness.services.Workspace = {
		GetAttribute = function() end,
	}
	Harness.services.AssetService = {
		CreateDataModelContentAsync = function(_, content)
			return 1, content
		end,
		CreateEditableImage = function(_, options)
			assert(allowed, "not permitted")
			assert(options.Size.X <= MAX_IMAGE and options.Size.Y <= MAX_IMAGE, "image too big")
			return editable({
				WritePixelsBuffer = function(self, _, size, pixels)
					assert(buffer.len(pixels) == size.X * size.Y * 4, "wrong pixel count")
					self.pixels, self.size = pixels, size
				end,
			})
		end,
		CreateEditableMesh = function()
			assert(allowed, "not permitted")
			local mesh = { points = {}, normals = {}, uvs = {}, colors = {}, faces = {} }
			local function adder(list)
				return function(self, value, extra)
					table.insert(self[list], if extra then { value, extra } else value)
					return #self[list]
				end
			end
			mesh.AddVertex, mesh.AddNormal = adder("points"), adder("normals")
			mesh.AddUV, mesh.AddColor = adder("uvs"), adder("colors")
			mesh.AddTriangle = function(self, a, b, c)
				table.insert(self.faces, { a, b, c })
				return #self.faces
			end
			mesh.SetFaceNormals = function(self, face, ids)
				assert(#ids == 3 and self.faces[face])
			end
			mesh.SetFaceUVs, mesh.SetFaceColors = mesh.SetFaceNormals, mesh.SetFaceNormals
			return editable(mesh)
		end,
		CreateMeshPartAsync = function(_, mesh)
			assert(#mesh.points <= MAX_VERTICES and #mesh.faces <= MAX_TRIANGLES, "mesh too big")
			local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
			for _, point in mesh.points do
				low, high = low:Min(point), high:Max(point)
			end
			local size = high - low
			assert(math.max(size.X, size.Y, size.Z) <= MAX_PART, "part too big")
			assert((low + high).Magnitude < 0.1, "mesh is not centred")
			return { mesh = mesh, Size = size }
		end,
	}

	local Mountain = Harness.load("shared/Mountain")
	local Landscape = Harness.load("shared/Landscape")
	local Backdrop = Harness.load("client/Backdrop")
	local CloudSea = Harness.load("client/CloudSea")
	local FrameBudget = Harness.load("client/FrameBudget")
	local MeshKit = Harness.load("client/MeshKit")
	local Trees = Harness.load("client/Trees")

	-- Share of triangles that face the way their normals point.
	local function facing(mesh)
		local good = 0
		for _, face in mesh.faces do
			local a, b, c = mesh.points[face[1]], mesh.points[face[2]], mesh.points[face[3]]
			local out = mesh.normals[face[1]] + mesh.normals[face[2]] + mesh.normals[face[3]]
			if (b - a):Cross(c - a):Dot(out) > 0 then
				good += 1
			end
		end
		return good / #mesh.faces
	end

	-- Tiles. Neighbours must meet exactly, whatever their detail.
	local tiles = Backdrop.tiles()
	local edges: { [string]: { { number } } } = {}
	local worstFacing, above, checked = 1, -math.huge, 0
	for _, tile in tiles do
		-- The ski area and everything touching it, which has both kinds of join.
		if tile.i >= 2 and tile.i <= 5 and tile.j >= 1 and tile.j <= 6 then
			local parts = Backdrop.build(tile)
			assert(parts, "a tile failed")
			local x0, z0 = Landscape.minX + tile.i * 1920, Landscape.minZ + tile.j * 1920
			local points = {}
			for _, part in parts do
				worstFacing = math.min(worstFacing, facing(part.mesh))
				for _, point in part.mesh.points do
					local p = point + part.CFrame.Position
					points[`{math.round(p.X)}_{math.round(p.Z)}`] = p -- once, if both halves have it
				end
			end
			for _, p in points do
				if math.abs(p.X) < 1000 and p.Z > -360 and p.Z < 4700 then
					above = math.max(above, p.Y - Mountain.height(p.X, p.Z))
					checked += 1
				end
				for _, edge in
					{
						{ math.abs(p.X - x0), `x{tile.i}_{tile.j}`, p.Z },
						{ math.abs(p.X - x0 - 1920), `x{tile.i + 1}_{tile.j}`, p.Z },
						{ math.abs(p.Z - z0), `z{tile.i}_{tile.j}`, p.X },
						{ math.abs(p.Z - z0 - 1920), `z{tile.i}_{tile.j + 1}`, p.X },
					}
				do
					if edge[1] < 0.01 then
						edges[edge[2]] = edges[edge[2]] or {}
						table.insert(edges[edge[2]], { edge[3], p.Y })
					end
				end
			end
		end
	end
	-- Along each shared edge, every point must lie on the coarser side's line.
	local gap = 0
	for _, points in edges do
		local at: { [number]: { number } } = {}
		for _, point in points do
			local key = math.round(point[1])
			at[key] = at[key] or {}
			table.insert(at[key], point[2])
		end
		for key, ys in at do
			if #ys == 2 then
				gap = math.max(gap, math.abs(ys[1] - ys[2]))
			elseif at[key - 30] and at[key + 30] and #at[key - 30] == 2 and #at[key + 30] == 2 then
				gap = math.max(gap, math.abs(ys[1] - (at[key - 30][1] + at[key + 30][1]) / 2))
			end
		end
	end
	check("horizon tiles meet without cracks", gap < 0.05, string.format("biggest gap %.3f", gap))
	check("horizon faces point up at the sky", worstFacing > 0.995, string.format("%.3f", worstFacing))
	check(
		"the horizon stays under the ski area's snow",
		checked > 1000 and above < 0,
		string.format("%.1f studs at the closest", above)
	)

	local parts = Backdrop.build(tiles[1])
	Backdrop.dress(parts, tiles[1], 64)
	local pixels = parts[1].TextureContent.pixels
	local low, high, solid = 255, 0, true
	for at = 0, buffer.len(pixels) - 4, 4 do
		low = math.min(low, buffer.readu8(pixels, at))
		high = math.max(high, buffer.readu8(pixels, at))
		solid = solid and buffer.readu8(pixels, at + 3) == 255
	end
	check("tiles are painted with rock and snow", solid and low < 90 and high > 200, `red {low} to {high}`)

	-- Forest and clouds.
	local spruce = Trees.model(1)
	check(
		"a spruce is one light mesh",
		spruce and facing(spruce.mesh) > 0.99 and #spruce.mesh.faces < 450,
		spruce and `{#spruce.mesh.faces} triangles`
	)
	local sheets, stray, sheetFaces = 0, 0, 0
	for _, tile in CloudSea.tiles() do
		local sheet = CloudSea.build(tile)
		if sheet then
			sheets += 1
			sheetFaces += #sheet.mesh.faces
			for index, point in sheet.mesh.points do
				local p = point + sheet.CFrame.Position
				if sheet.mesh.colors[index][2] > 0.01 and Mountain.pisteDistance(p.X, p.Z) < 100 then
					stray += 1
				end
			end
		end
	end
	local puffs = CloudSea.puffs()
	for _, puff in puffs do
		if Mountain.pisteDistance(puff.position.X, puff.position.Z) < puff.width / 2 then
			stray += 1
		end
	end
	check(
		"clouds keep clear of the runs",
		stray == 0 and sheets > 50 and #puffs > 50,
		`{sheets} sheets, {sheetFaces} triangles, {#puffs} puffs`
	)
	local sheet = Vector3.new(0, 300, 0)
	check(
		"cloud sheets show from above and hide from their own level",
		CloudSea.sheetFade(Vector3.new(0, 1400, 2000), sheet) > 0.95
			and CloudSea.sheetFade(Vector3.new(0, 310, 2000), sheet) == 0
			and CloudSea.sheetFade(Vector3.new(0, 20, 500), sheet) == 0
	)
	check("only one editable asset is open at a time", mostOpen == 1 and open == 0, `{mostOpen} at once`)

	allowed = false
	local one = { position = Vector3.zero, normal = Vector3.yAxis, color = Color3.new() }
	check(
		"without mesh permission nothing breaks",
		MeshKit.part({ one }, {}) == nil and MeshKit.image(4, 4, buffer.create(64)) == nil
	)

	-- The governor: drops when slow, climbs back when fast, and settles.
	local function run(ms, seconds)
		for _ = 1, seconds * 1000 / ms do
			FrameBudget.sample(ms / 1000)
		end
		return FrameBudget.level
	end
	local start, slow, stillSlow = FrameBudget.level, run(30, 5), run(40, 10)
	local soon, later = run(16, 15), run(16, 400)
	check(
		"scenery steps down when frames run long, and back up",
		start == 3 and slow < 3 and stillSlow == 1 and soon == 1 and later == 3,
		`{start} > {slow} > {stillSlow} > {soon} > {later}`
	)

	-- Spline tool: what it saves must read back as the same pistes.
	Harness.services.Workspace.Terrain = {}
	local SplineTool = Harness.load("server/SplineTool")
	local Pistes = Harness.load("shared/Pistes")
	local source = SplineTool.toSource(Pistes)
	check(
		"the spline tool saves pistes exactly as they are",
		source == fs.readFile("src/shared/Pistes.luau") and SplineTool.problem(Pistes) == nil
	)
	local bent = table.clone(Pistes)
	bent.red = table.clone(Pistes.red)
	bent.red[10] += Vector3.new(60, 0, 0)
	local z = Pistes.red[10].Z
	local before = Mountain.center("red", z)
	Mountain.setPistes(bent)
	local after = Mountain.center("red", z)
	Mountain.setPistes(Pistes)
	check(
		"moving a control point moves the piste",
		math.abs(after - before - 60) < 0.5 and math.abs(Mountain.center("red", z) - before) < 1e-6
	)
	bent.red[10] = bent.red[9]
	check("the spline tool refuses points out of order", SplineTool.problem(bent) ~= nil)

	E.Enum = realEnum
	for name, service in saved do
		Harness.services[name] = service
	end
end

--!strict
-- Builds scenery meshes and textures while the game runs. Each one is made in an
-- editable copy, baked to static content, and the editable copy is thrown away, so
-- only one is ever held in the small memory budget Roblox gives editable assets.
--
-- Published games must allow this: Studio > Experience Settings > Security >
-- "Allow Mesh / Image APIs". When it is off, every function here returns nil.

local AssetService = game:GetService("AssetService")

local FrameBudget = require(script.Parent.FrameBudget)

local MeshKit = {}

export type Options = { lod: boolean?, shadow: boolean?, transparency: number? }
export type Vertex = { position: Vector3, normal: Vector3, uv: Vector2?, color: Color3?, alpha: number? }

-- Static content if it can be baked, otherwise the live editable object.
local function finish(object: any): Content
	local ok, result, content = pcall(function()
		return (AssetService :: any):CreateDataModelContentAsync(Content.fromObject(object))
	end)
	if ok and result == Enum.CreateContentResult.Success then
		object:Destroy()
		return content
	end
	return Content.fromObject(object)
end

function MeshKit.image(width: number, height: number, pixels: buffer): Content?
	local ok, content = pcall(function()
		local size = Vector2.new(width, height)
		local image = (AssetService :: any):CreateEditableImage({ Size = size })
		assert(image, "out of editable memory")
		image:WritePixelsBuffer(Vector2.zero, size, pixels)
		return finish(image)
	end)
	return if ok then content else nil
end

-- `corners` lists vertex numbers, three to a triangle, counter-clockwise from outside.
function MeshKit.part(vertices: { Vertex }, corners: { number }, options: Options?): MeshPart?
	local wanted: Options = options or {}
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, vertex in vertices do
		low, high = low:Min(vertex.position), high:Max(vertex.position)
	end
	-- A MeshPart sits at the middle of its mesh, so build the mesh round that point.
	local middle = (low + high) / 2
	local ok, part = pcall(function()
		local mesh = (AssetService :: any):CreateEditableMesh()
		assert(mesh, "out of editable memory")
		local ids, normals, uvs, colors = {}, {}, {}, {}
		for index, vertex in vertices do
			ids[index] = mesh:AddVertex(vertex.position - middle)
			normals[index] = mesh:AddNormal(vertex.normal)
			if vertex.uv then
				uvs[index] = mesh:AddUV(vertex.uv)
			end
			if vertex.color then
				colors[index] = mesh:AddColor(vertex.color, vertex.alpha or 1)
			end
			if index % 200 == 0 then
				FrameBudget.breathe()
			end
		end
		for at = 1, #corners, 3 do
			local a, b, c = corners[at], corners[at + 1], corners[at + 2]
			local face = mesh:AddTriangle(ids[a], ids[b], ids[c])
			mesh:SetFaceNormals(face, { normals[a], normals[b], normals[c] })
			if uvs[a] then
				mesh:SetFaceUVs(face, { uvs[a], uvs[b], uvs[c] })
			end
			if colors[a] then
				mesh:SetFaceColors(face, { colors[a], colors[b], colors[c] })
			end
			if at % 300 == 1 then
				FrameBudget.breathe()
			end
		end
		return AssetService:CreateMeshPartAsync(finish(mesh), {
			CollisionFidelity = Enum.CollisionFidelity.Box,
			RenderFidelity = if wanted.lod
				then Enum.RenderFidelity.Automatic
				else Enum.RenderFidelity.Precise,
		})
	end)
	if not ok or not part then
		return nil
	end
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = wanted.shadow == true
	part.Transparency = wanted.transparency or 0
	part.Material = Enum.Material.SmoothPlastic
	part.CFrame = CFrame.new(middle)
	return part
end

return MeshKit

--!strict
-- Snow-laden spruces. Three shapes are modelled once and copied to every trunk, so
-- the engine can draw the whole forest in a few batches.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Build = require(Shared.Build)
local Forest = require(Shared.Forest)
local Rng = require(Shared.Rng)
local FrameBudget = require(script.Parent.FrameBudget)
local MeshKit = require(script.Parent.MeshKit)

local Trees = {}

local NEEDLE = Color3.fromRGB(34, 62, 50)
local DEEP = Color3.fromRGB(16, 30, 28)
local SNOW = Color3.fromRGB(240, 245, 251)
local CROWN, FOOT, WIDTH = 28, 3, 6.6

-- One spruce, standing at the origin.
function Trees.model(variant: number): MeshPart?
	local random = Rng.new(500 + variant * 77)
	local tiers = if FrameBudget.handheld then 5 else 7
	local spokes = if FrameBudget.handheld then 6 else 9
	local vertices: { MeshKit.Vertex } = {}
	local corners: { number } = {}

	local function add(position: Vector3, normal: Vector3, color: Color3): number
		table.insert(vertices, { position = position, normal = normal.Unit, color = color })
		return #vertices
	end
	-- Adds a triangle facing the way its normals do.
	local function face(a: number, b: number, c: number)
		local pa, pb, pc = vertices[a].position, vertices[b].position, vertices[c].position
		local out = vertices[a].normal + vertices[b].normal + vertices[c].normal
		if (pb - pa):Cross(pc - pa):Dot(out) < 0 then
			b, c = c, b
		end
		table.insert(corners, a)
		table.insert(corners, b)
		table.insert(corners, c)
	end

	local lean = Vector3.new(random(-0.5, 0.5), 0, random(-0.5, 0.5))
	for tier = 0, tiers - 1 do
		local up = tier / tiers
		local radius = WIDTH * (1 - up) ^ 0.9 * random(0.9, 1.1) + 0.35
		local low = FOOT + (CROWN - FOOT) * up ^ 0.94
		local rise = (CROWN - FOOT) / tiers * 1.75
		local axis = lean * up
		local top = add(axis + Vector3.new(0, low + rise, 0), Vector3.yAxis, SNOW:Lerp(NEEDLE, 0.6))
		local under = add(axis + Vector3.new(0, low + rise * 0.3, 0), -Vector3.yAxis, DEEP)
		local turn = random(0, 6.28)
		local middle, tips, below = {}, {}, {}
		for spoke = 1, spokes * 2 do
			-- Every other point is a gap between two branches.
			local gap = spoke % 2 == 0
			local angle = turn + spoke / (spokes * 2) * math.pi * 2
			local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
			local reach = radius * (if gap then random(0.6, 0.72) else random(0.9, 1.12))
			local tip = axis
				+ out * reach
				+ Vector3.new(0, low + (if gap then rise * 0.2 else random(-0.5, 0.2)), 0)
			local snow = if gap then random(0, 0.08) else random(0, 0.35)
			tips[spoke] = add(tip, out + Vector3.yAxis * 0.75, NEEDLE:Lerp(SNOW, snow))
			below[spoke] = add(tip, out * 0.4 - Vector3.yAxis, DEEP)
			if not gap then
				-- Snow lies thick halfway along each branch and bends it.
				middle[spoke] = add(
					axis + out * reach * 0.55 + Vector3.new(0, low + rise * 0.5, 0),
					out * 0.6 + Vector3.yAxis,
					SNOW:Lerp(NEEDLE, random(0, 0.75))
				)
			end
		end
		for spoke = 1, spokes * 2, 2 do
			local gap = spoke + 1
			local after = (spoke + 1) % (spokes * 2) + 1
			face(top, middle[spoke], middle[after])
			face(middle[spoke], tips[spoke], tips[gap])
			face(middle[spoke], tips[gap], middle[after])
			face(middle[after], tips[gap], tips[after])
			face(under, below[spoke], below[gap])
			face(under, below[gap], below[after])
		end
	end
	return MeshKit.part(vertices, corners, { lod = true, shadow = true })
end

-- Without mesh permission: two stacked pyramids.
local function plain(folder: Instance, spot: Forest.Spot)
	local s = spot.scale
	local base = CFrame.new(spot.x, spot.y, spot.z) * CFrame.Angles(0, spot.shade * 6, 0)
	local ghost = { CanCollide = false, CanQuery = false, CanTouch = false }
	Build.pyramid(folder, 13 * s, 15 * s, base * CFrame.new(0, 4 * s, 0), NEEDLE, ghost)
	Build.pyramid(folder, 9 * s, 15 * s, base * CFrame.new(0, 12 * s, 0), NEEDLE:Lerp(SNOW, 0.55), ghost)
end

function Trees.create(parent: Instance)
	local folder = Build.folder(parent, "Forest")
	local models = {}
	for variant = 1, 3 do
		models[variant] = Trees.model(variant)
	end
	for index, spot in Forest.spots() do
		local model = models[index % 3 + 1]
		if model then
			local tree = model:Clone()
			local s = spot.scale
			tree.Size = model.Size * s
			tree.Color = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(196, 206, 214), spot.shade)
			tree.CFrame = CFrame.new(spot.x, spot.y, spot.z)
				* CFrame.Angles(0, spot.shade * 6.28, 0)
				* CFrame.new(model.Position * s)
			tree.Parent = folder
		else
			plain(folder, spot)
		end
		if index % 10 == 0 then
			FrameBudget.breathe()
		end
	end
end

return Trees

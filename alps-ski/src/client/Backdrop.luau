--!strict
-- The rest of the Alps: a low-poly ring of peaks around the playable mountain.
-- Made on each client, so it costs the server nothing.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Mountain = require(Shared.Mountain)

local Backdrop = {}

local MAP = Config.Map
local INSET = 56
local REACH = 5200

local function smooth(a: number, b: number, value: number): number
	local t = math.clamp((value - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

local function height(x: number, z: number): number
	local cx = math.clamp(x, MAP.minX + INSET, MAP.maxX - INSET)
	local cz = math.clamp(z, MAP.minZ + INSET, MAP.maxZ - INSET)
	local away = math.sqrt((x - cx) ^ 2 + (z - cz) ^ 2)
	local edge = Mountain.height(cx, cz) - 14
	if away < 1 then
		return edge
	end
	-- A main valley runs across the foot of the mountain, with ranges beyond it.
	local valley = 1 - 0.8 * smooth(4300, 4900, z) * (1 - smooth(5900, 7600, z))
	local ridges = 1 - math.abs(math.noise(x / 1900, z / 1900, 4.2)) * 2
	local peaks = math.noise(x / 640, z / 640, 9.1)
	local teeth = math.noise(x / 270, z / 270, 6.6)
	local tall = 560 + 820 * ridges + 620 * peaks + 300 * teeth
	local far = math.max(tall, 60) * valley
	-- Slopes drop away from the resort first, so its own summit keeps its skyline.
	local blend = smooth(0, 1500, away)
	return edge + (far - edge) * blend - 260 * math.sin(math.pi * blend) * (1 - smooth(3900, 4500, z))
end

-- Any triangle is two right-angled wedges.
local function triangle(
	parent: Instance,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	color: Color3,
	material: Enum.Material
)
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
		wedge.Material = material
		if index == 1 then
			wedge.Size = Vector3.new(4, tall, math.abs(ab:Dot(back)))
			wedge.CFrame = CFrame.fromMatrix((a + b) / 2, right, up, back)
		else
			wedge.Size = Vector3.new(4, tall, math.abs(ac:Dot(back)))
			wedge.CFrame = CFrame.fromMatrix((a + c) / 2, -right, up, -back)
		end
		wedge.Parent = parent
	end
end

-- Grid lines that hug the map's edges and spread out toward the horizon.
local function lines(low: number, high: number, inner: number): { number }
	local result = {}
	for _, distance in { REACH, 4500, 3850, 3250, 2700, 2200, 1750, 1350, 980, 640, 360, 150 } do
		table.insert(result, low - distance)
	end
	for i = 0, inner do
		table.insert(result, low + (high - low) * i / inner)
	end
	for _, distance in { 150, 360, 640, 980, 1350, 1750, 2200, 2700, 3250, 3850, 4500, REACH } do
		table.insert(result, high + distance)
	end
	return result
end

function Backdrop.create(parent: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "Backdrop"
	local minX, maxX = MAP.minX + INSET, MAP.maxX - INSET
	local minZ, maxZ = MAP.minZ + INSET, MAP.maxZ - INSET
	local xs, zs = lines(minX, maxX, 6), lines(minZ, maxZ, 14)

	local points: { { Vector3 } } = {}
	for i, x in xs do
		points[i] = {}
		for j, z in zs do
			points[i][j] = Vector3.new(x, height(x, z), z)
		end
	end

	local snow, shade = Color3.fromRGB(240, 245, 250), Color3.fromRGB(214, 225, 237)
	local rock, dark = Color3.fromRGB(122, 126, 136), Color3.fromRGB(92, 97, 108)
	local forest = Color3.fromRGB(74, 92, 92)
	local function face(a: Vector3, b: Vector3, c: Vector3)
		local normal = (b - a):Cross(c - a).Unit
		local flatness = math.abs(normal.Y)
		local tint = math.clamp(0.5 + math.noise(a.X / 300, a.Z / 300, 2.2), 0, 1)
		local y = (a.Y + b.Y + c.Y) / 3
		if flatness < 0.66 then
			triangle(folder, a, b, c, rock:Lerp(dark, tint), Enum.Material.Slate)
		elseif y < 620 and flatness < 0.96 and tint > 0.45 then
			triangle(folder, a, b, c, forest:Lerp(shade, 0.25), Enum.Material.SmoothPlastic)
		else
			triangle(folder, a, b, c, snow:Lerp(shade, tint), Enum.Material.SmoothPlastic)
		end
	end
	for i = 1, #xs - 1 do
		for j = 1, #zs - 1 do
			local inside = xs[i] >= minX - 1
				and xs[i + 1] <= maxX + 1
				and zs[j] >= minZ - 1
				and zs[j + 1] <= maxZ + 1
			if not inside then
				local a, b = points[i][j], points[i + 1][j]
				local c, d = points[i][j + 1], points[i + 1][j + 1]
				if (i + j) % 2 == 0 then
					face(a, b, c)
					face(b, d, c)
				else
					face(a, b, d)
					face(a, d, c)
				end
			end
		end
	end
	folder.Parent = parent
end

return Backdrop

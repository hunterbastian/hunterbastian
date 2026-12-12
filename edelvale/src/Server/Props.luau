--!strict
-- Props: everything built from parts — snowy trees, the lake cabin, the dock, the campfire,
-- trail cairns, the trailhead sign, the aurora and the invisible edge of the world.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WorldConfig = require(Shared:WaitForChild("WorldConfig"))
local HeightField = require(Shared:WaitForChild("HeightField"))
local Scatter = require(Shared:WaitForChild("Scatter"))
local Zones = require(Shared:WaitForChild("Zones"))

local Props = {}

local WATER = WorldConfig.WaterLevel
local rad = math.rad

type Fields = { [string]: any }

----------------------------------------------------------------------------
-- Building blocks
----------------------------------------------------------------------------

local function new(className: string, fields: Fields?, parent: Instance?): any
	local inst: any = Instance.new(className :: any)
	if inst:IsA("BasePart") then
		inst.Anchored = true
		inst.TopSurface = Enum.SurfaceType.Smooth
		inst.BottomSurface = Enum.SurfaceType.Smooth
	end
	if fields then
		for key, value in fields do
			inst[key] = value
		end
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

local function block(parent: Instance, cf: CFrame, size: Vector3, color: Color3, material: Enum.Material, extra: Fields?): BasePart
	local p = new("Part", extra, nil)
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Parent = parent
	return p
end

-- A vertical cylinder standing on `cf`'s position (Roblox cylinders run along X).
local function column(parent: Instance, cf: CFrame, height: number, diameter: number, color: Color3, material: Enum.Material, extra: Fields?): BasePart
	local p = new("Part", extra, nil)
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(height, diameter, diameter)
	p.CFrame = cf * CFrame.Angles(0, 0, rad(90))
	p.Color = color
	p.Material = material
	p.Parent = parent
	return p
end

local function ball(parent: Instance, position: Vector3, diameter: number, color: Color3, material: Enum.Material, extra: Fields?): BasePart
	local p = new("Part", extra, nil)
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.new(diameter, diameter, diameter)
	p.CFrame = CFrame.new(position)
	p.Color = color
	p.Material = material
	p.Parent = parent
	return p
end

-- A triangle made from two wedges (verified against WedgePart geometry).
local function triangle(parent: Instance, a: Vector3, b: Vector3, c: Vector3, thickness: number, fields: Fields)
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
	local height = math.abs(ab:Dot(up))

	local w1 = new("WedgePart", fields, nil)
	w1.Size = Vector3.new(thickness, height, math.abs(ab:Dot(back)))
	w1.CFrame = CFrame.fromMatrix((a + b) / 2, right, up, back)
	w1.Parent = parent

	local w2 = new("WedgePart", fields, nil)
	w2.Size = Vector3.new(thickness, height, math.abs(ac:Dot(back)))
	w2.CFrame = CFrame.fromMatrix((a + c) / 2, -right, up, -back)
	w2.Parent = parent
end

local function tag(inst: Instance, name: string)
	CollectionService:AddTag(inst, name)
end

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- Scenery that players never need to touch: cheaper physics, no accidental bumps.
local FOLIAGE: Fields = { CanCollide = false, CanQuery = false, CanTouch = false }
local DECOR: Fields = { CanTouch = false }

local function groundAt(x: number, z: number): number
	return HeightField.height(x, z)
end

-- An invisible seat with a "Sit" prompt (wired up in Props.wire).
local function seat(parent: Instance, cf: CFrame, label: string)
	local s = new("Seat", {
		Name = "Seat",
		Size = Vector3.new(2, 0.4, 2),
		CFrame = cf,
		Transparency = 1,
		CanCollide = false,
		CanTouch = false, -- sitting happens through the prompt, never by walking into it
	}, parent)
	new("ProximityPrompt", {
		Name = "SitPrompt",
		ActionText = "Sit",
		ObjectText = label,
		HoldDuration = 0,
		MaxActivationDistance = 8,
		RequiresLineOfSight = false,
	}, s)
end

local function lantern(parent: Instance, position: Vector3, nightOnly: boolean, shadows: boolean?): PointLight
	local body = block(parent, CFrame.new(position), Vector3.new(0.7, 0.9, 0.7), rgb(255, 205, 140), Enum.Material.Neon, DECOR)
	block(parent, CFrame.new(position + Vector3.new(0, 0.6, 0)), Vector3.new(0.95, 0.25, 0.95), rgb(40, 36, 34), Enum.Material.Metal, DECOR)
	local light = new("PointLight", {
		Color = rgb(255, 190, 120),
		Range = 16,
		Brightness = 1.3,
		Shadows = if shadows == nil then true else shadows,
		Enabled = not nightOnly,
	}, body)
	if nightOnly then
		tag(light, "NightLight")
	end
	return light
end

-- Parts that glow warm at night and go back to their own material by day (see DayCycle).
local function nightGlow(part: BasePart)
	part:SetAttribute("DayMaterial", part.Material.Name)
	tag(part, "NightGlow")
end

-- A soft, looping fire crackle that fades out with distance.
local FIRE_SOUND = "rbxassetid://90029322038324" -- "Fireplace Crackle", free on the Creator Store
local function crackle(parent: Instance, volume: number, reach: number)
	new("Sound", {
		Name = "Crackle",
		SoundId = FIRE_SOUND,
		Looped = true,
		Volume = volume,
		RollOffMode = Enum.RollOffMode.InverseTapered,
		RollOffMinDistance = 6,
		RollOffMaxDistance = reach,
		Playing = true,
	}, parent)
end

----------------------------------------------------------------------------
-- Tree templates (built once, cloned everywhere)
----------------------------------------------------------------------------

local SNOW_WHITE = rgb(236, 242, 250)

-- A white cone laid over the top of each green tier, so every bough carries snow.
local function snowCap(model: Model, y0: number, top: number, r: number, sides: number, turn: number)
	local fields = table.clone(FOLIAGE)
	fields.Color = SNOW_WHITE
	fields.Material = Enum.Material.Snow
	local t = 0.42 -- the snow covers the upper 58% of the tier
	local capY = y0 + (top - y0) * t
	local capR = r * (1 - t) + 0.6
	local apex = Vector3.new(0, top + 0.6, 0)
	for s = 0, sides - 1 do
		local a0 = turn + s / sides * math.pi * 2
		local a1 = turn + (s + 1) / sides * math.pi * 2
		local p0 = Vector3.new(math.cos(a0) * capR, capY, math.sin(a0) * capR)
		local p1 = Vector3.new(math.cos(a1) * capR, capY, math.sin(a1) * capR)
		triangle(model, apex, p0, p1, 0.3, fields)
	end
end

local function conifer(name: string, h: number, trunkWidth: number, tiers: { { base: number, top: number, radius: number } }, colors: { Color3 }, variant: number): Model
	local model = Instance.new("Model")
	model.Name = name
	column(model, CFrame.new(0, h * 0.14 - 1.5, 0), h * 0.28 + 3, trunkWidth, rgb(78, 58, 44), Enum.Material.Wood, DECOR)
	local sides = 5
	for t, tier in tiers do
		local fields = table.clone(FOLIAGE)
		fields.Color = colors[(t - 1) % #colors + 1]
		fields.Material = Enum.Material.LeafyGrass
		local y0, top, r = tier.base * h, tier.top * h, tier.radius * h
		local apex = Vector3.new(0, top, 0)
		local turn = variant * 0.7 + t * 0.6
		for s = 0, sides - 1 do
			local a0 = turn + s / sides * math.pi * 2
			local a1 = turn + (s + 1) / sides * math.pi * 2
			local p0 = Vector3.new(math.cos(a0) * r, y0, math.sin(a0) * r)
			local p1 = Vector3.new(math.cos(a1) * r, y0, math.sin(a1) * r)
			triangle(model, apex, p0, p1, 0.3, fields)
		end
		snowCap(model, y0, top, r, sides, turn)
	end
	model.WorldPivot = CFrame.new()
	return model
end

-- Cold, dark northern greens.
local PINE_COLORS = {
	{ rgb(34, 60, 48), rgb(38, 66, 52), rgb(44, 74, 58) },
	{ rgb(30, 54, 46), rgb(34, 60, 50), rgb(40, 68, 54) },
	{ rgb(40, 62, 46), rgb(46, 70, 50), rgb(52, 78, 56) },
	{ rgb(34, 56, 56), rgb(40, 64, 62), rgb(46, 72, 68) }, -- blue spruce
}

local function buildPine(variant: number): Model
	return conifer("Pine", 34, 34 * 0.07, {
		{ base = 0.2, top = 0.62, radius = 0.34 },
		{ base = 0.42, top = 0.84, radius = 0.26 },
		{ base = 0.62, top = 1.0, radius = 0.18 },
	}, PINE_COLORS[variant], variant)
end

-- Tall, narrow firs for the valley groves.
local function buildFir(variant: number): Model
	return conifer("Fir", 44, 2.2, {
		{ base = 0.14, top = 0.46, radius = 0.21 },
		{ base = 0.32, top = 0.64, radius = 0.17 },
		{ base = 0.5, top = 0.82, radius = 0.13 },
		{ base = 0.68, top = 1.0, radius = 0.09 },
	}, PINE_COLORS[variant], variant + 2)
end

-- A dead, wind-stripped tree standing alone on the tundra.
local function buildDead(variant: number): Model
	local model = Instance.new("Model")
	model.Name = "Dead"
	local bark = rgb(96, 88, 80)
	local lean = CFrame.Angles(math.rad(4 * variant - 8), 0, math.rad(3 - variant * 2))
	local h = 14 + variant * 2
	column(model, lean * CFrame.new(0, h / 2 - 1, 0), h + 2, 1.3, bark, Enum.Material.Wood, DECOR)
	for i, branch in { { y = 0.55, yaw = 0.4, len = 5.5 }, { y = 0.7, yaw = 2.6, len = 4.5 }, { y = 0.82, yaw = 4.4, len = 3.5 }, { y = 0.62, yaw = 5.6, len = 3 } } do
		local yaw = branch.yaw + variant
		local cf = lean * CFrame.new(0, h * branch.y, 0) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(0, 0, math.rad(40 + i * 6))
		local p = new("Part", FOLIAGE, nil)
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(branch.len, 0.45, 0.45)
		p.CFrame = cf * CFrame.new(branch.len / 2, 0, 0)
		p.Color = bark
		p.Material = Enum.Material.Wood
		p.Parent = model
	end
	model.WorldPivot = CFrame.new()
	return model
end

-- Juniper-like shrubs half buried in snow.
local function buildShrub(variant: number): Model
	local model = Instance.new("Model")
	model.Name = "Shrub"
	local greens = { rgb(74, 88, 70), rgb(86, 98, 78), rgb(66, 80, 64) }
	local shift = variant - 1
	ball(model, Vector3.new(0, 1.0, 0), 4.0, greens[(shift % 3) + 1], Enum.Material.LeafyGrass, FOLIAGE)
	ball(model, Vector3.new(1.8, 0.7, 0.7), 2.9, greens[((shift + 1) % 3) + 1], Enum.Material.LeafyGrass, FOLIAGE)
	ball(model, Vector3.new(-1.4, 0.6, -0.9), 3.1, greens[((shift + 2) % 3) + 1], Enum.Material.LeafyGrass, FOLIAGE)
	ball(model, Vector3.new(0.2, 1.75, 0.1), 3.1, SNOW_WHITE, Enum.Material.Snow, FOLIAGE)
	ball(model, Vector3.new(1.7, 1.35, 0.6), 2.0, SNOW_WHITE, Enum.Material.Snow, FOLIAGE)
	model.WorldPivot = CFrame.new()
	return model
end

----------------------------------------------------------------------------
-- The lake cabin (local space: floor at y = 0, lake to the north at -Z)
----------------------------------------------------------------------------

local LOG = rgb(138, 96, 62)
local DARK_WOOD = rgb(92, 62, 42)
local TRIM = rgb(70, 48, 34)
local STONE = rgb(128, 124, 118)
local ROOF = rgb(74, 66, 62)
local FLOOR = rgb(160, 120, 82)
local WINDOW_GLOW = rgb(255, 196, 128) -- lamplight through the glass

-- `outside` is the face of the pane that looks out of the cabin.
local function window(parent: Instance, cf: CFrame, w: number, h: number, outside: Enum.NormalId)
	-- The glass holds a little warm light by day; after dark it glows like a lamp-lit room and
	-- spills a pool of light onto the snow outside.
	local glass = block(parent, cf, Vector3.new(w, h, 0.2), WINDOW_GLOW, Enum.Material.Glass, { Transparency = 0.35, CanTouch = false })
	nightGlow(glass)
	tag(new("SurfaceLight", {
		Face = outside,
		Color = rgb(255, 176, 100),
		Brightness = 1.6,
		Range = 16,
		Angle = 80,
		Shadows = false,
		Enabled = false,
	}, glass), "NightLight")
	local frame = { CanTouch = false }
	block(parent, cf * CFrame.new(0, h / 2 + 0.2, 0), Vector3.new(w + 0.8, 0.4, 1.3), TRIM, Enum.Material.Wood, frame)
	block(parent, cf * CFrame.new(0, -h / 2 - 0.2, 0), Vector3.new(w + 1.2, 0.4, 1.8), TRIM, Enum.Material.Wood, frame)
	block(parent, cf * CFrame.new(w / 2 + 0.2, 0, 0), Vector3.new(0.4, h, 1.3), TRIM, Enum.Material.Wood, frame)
	block(parent, cf * CFrame.new(-w / 2 - 0.2, 0, 0), Vector3.new(0.4, h, 1.3), TRIM, Enum.Material.Wood, frame)
	block(parent, cf, Vector3.new(0.25, h, 0.45), TRIM, Enum.Material.Wood, frame)
	block(parent, cf, Vector3.new(w, 0.25, 0.45), TRIM, Enum.Material.Wood, frame)
end

local function buildCabin(parent: Instance, base: CFrame): Model
	local cabin = Instance.new("Model")
	cabin.Name = "LakeCabin"
	local function at(x: number, y: number, z: number): CFrame
		return base * CFrame.new(x, y, z)
	end

	-- Foundation and floor
	block(cabin, at(0, -4.4, 0), Vector3.new(24, 8, 18), STONE, Enum.Material.Cobblestone)
	block(cabin, at(0, -0.2, 0), Vector3.new(21.6, 0.4, 15.6), FLOOR, Enum.Material.WoodPlanks)

	-- Walls: {xmin, xmax, ymin, ymax} on the north (z = -7.5) and south (z = 7.5) sides
	local northWall = { { -11, -7, 0, 11 }, { -3, 3, 0, 11 }, { 7, 11, 0, 11 }, { -7, -3, 0, 3.5 }, { -7, -3, 8, 11 }, { 3, 7, 0, 3.5 }, { 3, 7, 8, 11 } }
	local southWall = { { -11, -2, 0, 11 }, { -2, 2, 8, 11 }, { 2, 4, 0, 11 }, { 4, 8, 0, 3.5 }, { 4, 8, 8, 11 }, { 8, 11, 0, 11 } }
	for _, w in northWall do
		block(cabin, at((w[1] + w[2]) / 2, (w[3] + w[4]) / 2, -7.5), Vector3.new(w[2] - w[1], w[4] - w[3], 1), LOG, Enum.Material.Wood)
	end
	for _, w in southWall do
		block(cabin, at((w[1] + w[2]) / 2, (w[3] + w[4]) / 2, 7.5), Vector3.new(w[2] - w[1], w[4] - w[3], 1), LOG, Enum.Material.Wood)
	end
	-- {zmin, zmax, ymin, ymax} on the west (x = -10.5) side; the east side is solid
	for _, w in { { -7, -2, 0, 11 }, { 2, 7, 0, 11 }, { -2, 2, 0, 3.5 }, { -2, 2, 8, 11 } } do
		block(cabin, at(-10.5, (w[3] + w[4]) / 2, (w[1] + w[2]) / 2), Vector3.new(1, w[4] - w[3], w[2] - w[1]), LOG, Enum.Material.Wood)
	end
	block(cabin, at(10.5, 5.5, 0), Vector3.new(1, 11, 14), LOG, Enum.Material.Wood)

	-- Corner posts and a band of trim under the eaves
	for _, c in { { -11, -8 }, { 11, -8 }, { -11, 8 }, { 11, 8 } } do
		block(cabin, at(c[1], 5.6, c[2]), Vector3.new(1.6, 11.6, 1.6), DARK_WOOD, Enum.Material.Wood)
	end
	block(cabin, at(0, 10.8, -8.1), Vector3.new(22, 0.5, 0.4), TRIM, Enum.Material.Wood, DECOR)
	block(cabin, at(0, 10.8, 8.1), Vector3.new(22, 0.5, 0.4), TRIM, Enum.Material.Wood, DECOR)

	-- Windows
	window(cabin, at(-5, 5.75, -7.5), 4, 4.5, Enum.NormalId.Front)
	window(cabin, at(5, 5.75, -7.5), 4, 4.5, Enum.NormalId.Front)
	window(cabin, at(6, 5.75, 7.5), 4, 4.5, Enum.NormalId.Back)
	window(cabin, at(-10.5, 5.75, 0) * CFrame.Angles(0, rad(90), 0), 4, 4.5, Enum.NormalId.Front)

	-- Window box under the front window — one edelweiss grows here
	block(cabin, at(6, 2.85, 8.75), Vector3.new(4.6, 1.1, 1.5), DARK_WOOD, Enum.Material.WoodPlanks)
	block(cabin, at(6, 3.42, 8.75), Vector3.new(4.2, 0.1, 1.2), rgb(70, 52, 38), Enum.Material.Ground, DECOR)
	for i, dx in { -1.6, -0.9, 0.9, 1.6 } do
		ball(cabin, (at(6 + dx, 3.75 + (i % 2) * 0.15, 8.75)).Position, 0.45, rgb(200, 64, 70), Enum.Material.Fabric, FOLIAGE)
	end
	new("Part", {
		Name = "Spot_Cabin",
		Size = Vector3.new(0.5, 0.5, 0.5),
		CFrame = at(6, 3.45, 8.75),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	}, cabin):SetAttribute("Where", "Cabin")

	-- Door (swung open), frame and steps
	block(cabin, at(-2.25, 4.2, 7.5), Vector3.new(0.5, 8.4, 1.4), TRIM, Enum.Material.Wood)
	block(cabin, at(2.25, 4.2, 7.5), Vector3.new(0.5, 8.4, 1.4), TRIM, Enum.Material.Wood)
	block(cabin, at(0, 8.25, 7.5), Vector3.new(5, 0.5, 1.4), TRIM, Enum.Material.Wood)
	block(cabin, at(1.6, 3.9, 5.2), Vector3.new(0.35, 7.8, 3.6), DARK_WOOD, Enum.Material.WoodPlanks)
	ball(cabin, (at(1.35, 3.8, 3.8)).Position, 0.35, rgb(40, 36, 34), Enum.Material.Metal, DECOR)
	block(cabin, at(0, -0.75, 9.6), Vector3.new(4.4, 0.5, 1.2), STONE, Enum.Material.Slate)
	block(cabin, at(0, -1.25, 10.8), Vector3.new(4.4, 0.5, 1.2), STONE, Enum.Material.Slate)

	-- Gable roof along X
	local rise, run = 6, 9.5
	local theta = math.atan(rise / run)
	local slabLength = math.sqrt(rise * rise + run * run)
	for _, sideSign in { -1, 1 } do
		local tilt = CFrame.Angles(sideSign * theta, 0, 0)
		local cf = at(0, 11 + rise / 2, sideSign * run / 2) * tilt * CFrame.new(0, 0.4, 0)
		block(cabin, cf, Vector3.new(25, 0.8, slabLength), ROOF, Enum.Material.RoofShingles)
	end
	block(cabin, at(0, 17.5, 0), Vector3.new(25.4, 0.8, 1.4), TRIM, Enum.Material.Wood)
	-- a thick blanket of snow on both slopes and along the ridge
	local snowy = { CanTouch = false }
	for _, sideSign in { -1, 1 } do
		local tilt = CFrame.Angles(sideSign * theta, 0, 0)
		local cf = at(0, 11 + rise / 2, sideSign * run / 2) * tilt * CFrame.new(0, 1.05, 0)
		block(cabin, cf, Vector3.new(25.4, 0.6, slabLength + 0.2), SNOW_WHITE, Enum.Material.Snow, snowy)
	end
	block(cabin, at(0, 18.1, 0), Vector3.new(25.6, 0.5, 1.8), SNOW_WHITE, Enum.Material.Snow, snowy)
	-- icicles hanging from both eaves
	local iceFields = { CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 0.15 }
	for _, sideSign in { -1, 1 } do
		for k = 0, 14 do
			local x = -11.6 + k * 1.66 + math.sin(k * 2.3) * 0.3
			local len = 0.8 + ((k * 7 + (sideSign + 1) * 3) % 5) * 0.35
			local top = at(x, 10.75, sideSign * 9.95)
			block(cabin, top * CFrame.new(0, -len / 2, 0), Vector3.new(0.32, len, 0.32), rgb(206, 230, 244), Enum.Material.Ice, iceFields)
			block(cabin, top * CFrame.new(0, -len - 0.3, 0), Vector3.new(0.16, 0.6, 0.16), rgb(206, 230, 244), Enum.Material.Ice, iceFields)
		end
	end
	-- Warm string lights drooping along both eaves, tucked between the icicles
	local bulbFields = { CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }
	local cordFields = { CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }
	local BULB_COLORS = { rgb(255, 214, 150), rgb(255, 170, 92) }
	for _, sideSign in { -1, 1 } do
		local last: Vector3? = nil
		for k = 0, 13 do
			local x = -10.77 + k * 1.66
			local sag = math.sin(((k % 4) + 0.5) / 4 * math.pi) * 0.45 -- hooks every four bulbs
			local pos = at(x, 10.3 - sag, sideSign * 9.7).Position
			local bulb = ball(cabin, pos, 0.42, BULB_COLORS[k % 2 + 1], Enum.Material.SmoothPlastic, bulbFields)
			nightGlow(bulb)
			if k % 3 == 1 then
				tag(new("PointLight", { Color = rgb(255, 184, 110), Range = 7, Brightness = 0.9, Shadows = false, Enabled = false }, bulb), "NightLight")
			end
			local prev = last
			if prev then
				local mid = (prev + pos) / 2
				block(cabin, CFrame.lookAt(mid, pos) * CFrame.new(0, 0.18, 0), Vector3.new(0.07, 0.07, (pos - prev).Magnitude), rgb(30, 30, 28), Enum.Material.SmoothPlastic, cordFields)
			end
			last = pos
		end
	end

	local gable = { Color = LOG, Material = Enum.Material.Wood }
	for _, x in { -10.5, 10.5 } do
		triangle(cabin, at(x, 11, -9.5).Position, at(x, 11, 9.5).Position, at(x, 17, 0).Position, 1, gable)
	end
	for _, z in { -4, 0, 4 } do
		block(cabin, at(0, 10.6, z), Vector3.new(21, 0.7, 0.7), DARK_WOOD, Enum.Material.Wood, DECOR)
	end

	-- Chimney with a lazy curl of smoke
	block(cabin, at(12.6, 9.1, 2.5), Vector3.new(3.2, 21, 3.4), STONE, Enum.Material.Cobblestone)
	local cap = block(cabin, at(12.6, 19.9, 2.5), Vector3.new(3.8, 0.6, 4), rgb(90, 88, 84), Enum.Material.Slate)
	block(cabin, at(12.6, 20.4, 2.5), Vector3.new(3.9, 0.4, 4.1), SNOW_WHITE, Enum.Material.Snow, DECOR)
	new("ParticleEmitter", {
		Name = "ChimneySmoke",
		Texture = "rbxasset://textures/particles/smoke_main.dds",
		Color = ColorSequence.new(rgb(206, 206, 212)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(1, 8) }),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.55),
			NumberSequenceKeypoint.new(0.4, 0.7),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Lifetime = NumberRange.new(7, 10),
		Rate = 5,
		Speed = NumberRange.new(4, 6),
		SpreadAngle = Vector2.new(8, 8),
		Acceleration = Vector3.new(0.9, 0.2, 0.45), -- leans away on the same wind as the snow
		Drag = 0.3,
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-12, 12),
		LightInfluence = 0.9,
		EmissionDirection = Enum.NormalId.Top,
	}, cap)

	-- Fireplace (hollow so the fire shows)
	block(cabin, at(9.7, 3, 2.5), Vector3.new(0.6, 6, 5.4), STONE, Enum.Material.Cobblestone)
	block(cabin, at(9.0, 1.5, 0.4), Vector3.new(1.6, 3, 1.2), STONE, Enum.Material.Cobblestone)
	block(cabin, at(9.0, 1.5, 4.6), Vector3.new(1.6, 3, 1.2), STONE, Enum.Material.Cobblestone)
	block(cabin, at(9.0, 4.5, 2.5), Vector3.new(1.6, 3, 5.4), STONE, Enum.Material.Cobblestone)
	block(cabin, at(8.7, 0.15, 2.5), Vector3.new(2.6, 0.3, 5.8), rgb(96, 94, 92), Enum.Material.Slate)
	block(cabin, at(8.9, 6.2, 2.5), Vector3.new(2.4, 0.4, 6), DARK_WOOD, Enum.Material.Wood)
	block(cabin, at(9.3, 8.7, 2.5), Vector3.new(1.4, 4.6, 4.2), STONE, Enum.Material.Cobblestone)
	column(cabin, at(9.0, 0.6, 2.5) * CFrame.Angles(rad(90), 0, 0), 2.6, 0.6, DARK_WOOD, Enum.Material.Wood, DECOR)
	local hearth = block(cabin, at(9.0, 0.9, 2.5), Vector3.new(0.5, 0.5, 0.5), rgb(0, 0, 0), Enum.Material.SmoothPlastic, {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
	new("Fire", { Size = 2.5, Heat = 5, Color = rgb(255, 140, 60), SecondaryColor = rgb(255, 210, 120) }, hearth)
	tag(new("PointLight", { Color = rgb(255, 150, 70), Range = 18, Brightness = 1.6, Shadows = true }, hearth), "Flicker")
	crackle(hearth, 0.45, 40)

	-- Interior: rug, table, bed, bookshelf, armchair and a hanging lantern
	block(cabin, at(0, 0.04, 0.5), Vector3.new(9, 0.08, 6), rgb(148, 62, 50), Enum.Material.Fabric, DECOR)
	block(cabin, at(-5.5, 3, -4), Vector3.new(5, 0.35, 3), FLOOR, Enum.Material.WoodPlanks)
	for _, leg in { { -7.6, -5.2 }, { -3.4, -5.2 }, { -7.6, -2.8 }, { -3.4, -2.8 } } do
		block(cabin, at(leg[1], 1.4, leg[2]), Vector3.new(0.35, 2.8, 0.35), DARK_WOOD, Enum.Material.Wood)
	end
	for _, z in { -6.2, -1.8 } do
		block(cabin, at(-5.5, 1.8, z), Vector3.new(1.8, 0.3, 1.6), DARK_WOOD, Enum.Material.Wood)
		block(cabin, at(-5.5, 0.85, z), Vector3.new(1.4, 1.7, 1.2), DARK_WOOD, Enum.Material.Wood)
	end
	block(cabin, at(-8.2, 0.7, 3.6), Vector3.new(4.6, 1.4, 7.2), DARK_WOOD, Enum.Material.Wood)
	block(cabin, at(-8.2, 1.75, 3.6), Vector3.new(4.2, 0.7, 6.8), rgb(236, 230, 214), Enum.Material.Fabric)
	block(cabin, at(-8.2, 2.2, 4.9), Vector3.new(4.3, 0.25, 4.6), rgb(70, 110, 80), Enum.Material.Fabric, DECOR)
	block(cabin, at(-8.2, 2.35, 1.1), Vector3.new(3.2, 0.6, 1.4), rgb(246, 244, 238), Enum.Material.Fabric, DECOR)
	block(cabin, at(-8.2, 1.9, 0.15), Vector3.new(4.6, 3.4, 0.4), DARK_WOOD, Enum.Material.Wood)
	block(cabin, at(9.4, 3.5, -4.8), Vector3.new(1.2, 7, 4), DARK_WOOD, Enum.Material.Wood)
	local bookColors = { rgb(150, 60, 50), rgb(60, 90, 120), rgb(200, 170, 90), rgb(70, 110, 70), rgb(120, 80, 110) }
	for row = 0, 1 do
		for i = 0, 5 do
			local h = 1.3 + ((i * 7 + row * 3) % 4) * 0.15
			block(cabin, at(8.7, 2.2 + row * 2.6 + h / 2, -6.4 + i * 0.62), Vector3.new(0.9, h, 0.5), bookColors[(i + row * 2) % 5 + 1], Enum.Material.Fabric, DECOR)
		end
	end
	block(cabin, at(5.5, 0.9, 4.6), Vector3.new(2.8, 1.8, 2.6), rgb(116, 74, 56), Enum.Material.Fabric)
	block(cabin, at(5.5, 2.4, 5.7), Vector3.new(2.8, 2.6, 0.6), rgb(116, 74, 56), Enum.Material.Fabric)
	block(cabin, at(0, 9.8, 0), Vector3.new(0.15, 1.6, 0.15), rgb(40, 36, 34), Enum.Material.Metal, DECOR)
	lantern(cabin, at(0, 8.6, 0).Position, false)

	-- Deck facing the lake
	block(cabin, at(0, -0.3, -13), Vector3.new(24, 0.6, 8), FLOOR, Enum.Material.WoodPlanks)
	for _, p in { { -11.5, -10 }, { 0, -10 }, { 11.5, -10 }, { -11.5, -16.5 }, { 0, -16.5 }, { 11.5, -16.5 } } do
		block(cabin, at(p[1], -4.45, p[2]), Vector3.new(0.8, 7.7, 0.8), DARK_WOOD, Enum.Material.Wood)
	end
	for _, p in { { -11.75, -16.75 }, { -6.5, -16.75 }, { -2.25, -16.75 }, { 2.25, -16.75 }, { 6.5, -16.75 }, { 11.75, -16.75 }, { -11.75, -12.9 }, { 11.75, -12.9 } } do
		block(cabin, at(p[1], 1.7, p[2]), Vector3.new(0.5, 3.4, 0.5), DARK_WOOD, Enum.Material.Wood)
	end
	for _, y in { 1.6, 3.2 } do
		for _, x in { -7, 7 } do
			block(cabin, at(x, y, -16.75), Vector3.new(9.5, 0.3, 0.3), DARK_WOOD, Enum.Material.Wood)
		end
		for _, x in { -11.75, 11.75 } do
			block(cabin, at(x, y, -12.875), Vector3.new(0.3, 0.3, 7.75), DARK_WOOD, Enum.Material.Wood)
		end
	end
	block(cabin, at(0, -0.75, -17.6), Vector3.new(4, 0.5, 1.2), FLOOR, Enum.Material.WoodPlanks)
	block(cabin, at(0, -1.25, -18.8), Vector3.new(4, 0.5, 1.2), FLOOR, Enum.Material.WoodPlanks)
	lantern(cabin, at(-11.75, 3.9, -16.75).Position, true)
	lantern(cabin, at(11.75, 3.9, -16.75).Position, true)

	-- Two chairs facing the water, with a little table and a mug of something warm
	for _, x in { -6, 6 } do
		local chair = at(x, 0, -13.5)
		block(cabin, chair * CFrame.new(0, 0.9, 0) * CFrame.Angles(rad(-6), 0, 0), Vector3.new(2.6, 0.4, 2.6), rgb(176, 120, 74), Enum.Material.WoodPlanks)
		block(cabin, chair * CFrame.new(0, 2.6, 1.5) * CFrame.Angles(rad(-18), 0, 0), Vector3.new(2.6, 3.4, 0.4), rgb(176, 120, 74), Enum.Material.WoodPlanks)
		for _, side in { -1.45, 1.45 } do
			block(cabin, chair * CFrame.new(side, 1.75, 0.2), Vector3.new(0.4, 0.25, 2.8), rgb(160, 106, 64), Enum.Material.Wood)
			block(cabin, chair * CFrame.new(side, 0.85, -0.9), Vector3.new(0.35, 1.7, 0.35), rgb(160, 106, 64), Enum.Material.Wood)
		end
		seat(cabin, chair * CFrame.new(0, 1.2, 0.1), "Deck chair")
	end
	column(cabin, at(0, 0.8, -13.5), 1.6, 0.3, DARK_WOOD, Enum.Material.Wood)
	block(cabin, at(0, 1.7, -13.5), Vector3.new(1.6, 0.25, 1.6), rgb(176, 120, 74), Enum.Material.WoodPlanks)
	column(cabin, at(0.2, 2.07, -13.4), 0.5, 0.42, rgb(220, 220, 214), Enum.Material.SmoothPlastic, DECOR)

	cabin.WorldPivot = base
	cabin.Parent = parent
	return cabin
end

----------------------------------------------------------------------------
-- Dock, stepping stones and campfire
----------------------------------------------------------------------------

local function buildDock(parent: Instance)
	local cabin, lake = HeightField.cabin, HeightField.lake
	local origin = Vector3.new(cabin.x, 0, cabin.z)
	local dir = Vector3.new(lake.x - cabin.x, 0, lake.z - cabin.z).Unit
	local deckY = WATER + 1.8

	-- Walk toward the lake until the ground drops to dock height.
	local startDist = 30
	for d = 20, 220 do
		local p = origin + dir * d
		if HeightField.height(p.X, p.Z) < deckY - 0.3 then
			startDist = d
			break
		end
	end

	local dock = Instance.new("Model")
	dock.Name = "Dock"
	local start = origin + dir * (startDist - 5)
	local frame = CFrame.lookAt(Vector3.new(start.X, deckY, start.Z), Vector3.new(start.X, deckY, start.Z) + dir)
	local length = 46

	local plankColors = { rgb(150, 112, 76), rgb(140, 104, 70), rgb(158, 118, 80) }
	local count = math.floor(length / 1.3)
	for i = 0, count - 1 do
		block(dock, frame * CFrame.new(0, -0.175, -(i * 1.3 + 0.65)), Vector3.new(6.4, 0.35, 1.15), plankColors[i % 3 + 1], Enum.Material.WoodPlanks)
	end
	for _, x in { -2.4, 2.4 } do
		block(dock, frame * CFrame.new(x, -0.65, -length / 2), Vector3.new(0.6, 0.6, length), DARK_WOOD, Enum.Material.Wood, DECOR)
	end
	for k = 0, math.floor(length / 8) do
		for _, x in { -3, 3 } do
			local top = frame * CFrame.new(x, -0.3, -(2 + k * 8))
			local bottom = HeightField.height(top.Position.X, top.Position.Z) - 1.5
			local h = top.Position.Y - bottom
			if h > 0.5 then
				column(dock, top * CFrame.new(0, -h / 2, 0), h, 0.7, DARK_WOOD, Enum.Material.Wood)
			end
		end
	end

	-- The end of the dock: a bench, a lantern and a planter with an edelweiss in it
	local tip = frame * CFrame.new(0, 0, -length + 2.5)
	block(dock, tip * CFrame.new(0, 0.9, 0), Vector3.new(4.5, 0.35, 1.4), rgb(160, 120, 82), Enum.Material.WoodPlanks)
	for _, x in { -1.9, 1.9 } do
		block(dock, tip * CFrame.new(x, 0.45, 0), Vector3.new(0.35, 0.9, 1.2), DARK_WOOD, Enum.Material.Wood)
	end
	seat(dock, tip * CFrame.new(0, 1.2, 0), "Dock bench")
	column(dock, frame * CFrame.new(2.9, 2.2, -length + 0.4), 4.4, 0.45, DARK_WOOD, Enum.Material.Wood)
	lantern(dock, (frame * CFrame.new(2.9, 4.8, -length + 0.4)).Position, true)
	block(dock, frame * CFrame.new(-2.2, 0.5, -length + 0.8), Vector3.new(1.6, 1, 1.6), DARK_WOOD, Enum.Material.WoodPlanks)
	block(dock, frame * CFrame.new(-2.2, 1.02, -length + 0.8), Vector3.new(1.3, 0.06, 1.3), rgb(70, 52, 38), Enum.Material.Ground, DECOR)
	new("Part", {
		Name = "Spot_Dock",
		Size = Vector3.new(0.5, 0.5, 0.5),
		CFrame = frame * CFrame.new(-2.2, 1.05, -length + 0.8),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	}, dock):SetAttribute("Where", "Dock")

	-- Stepping stones from the deck stairs down to the dock
	local stairs = Vector3.new(cabin.x, 0, cabin.z - 19.5)
	local target = Vector3.new(start.X, 0, start.Z)
	local span = (target - stairs).Magnitude
	local steps = math.floor(span / 3.4)
	for i = 1, steps do
		local p = stairs:Lerp(target, i / (steps + 1))
		local sway = math.sin(i * 1.7) * 0.8
		local side = Vector3.new(-dir.Z, 0, dir.X) * sway
		local x, z = p.X + side.X, p.Z + side.Z
		column(dock, CFrame.new(x, groundAt(x, z) + 0.05, z), 0.5, 2.4 + (i % 2) * 0.4, rgb(132, 128, 122), Enum.Material.Slate, DECOR)
	end

	dock.Parent = parent
end

local function buildCampfire(parent: Instance)
	local cabin = HeightField.cabin
	local cx, cz = cabin.x - 17, cabin.z - 24
	local cy = groundAt(cx, cz)
	local fire = Instance.new("Model")
	fire.Name = "Campfire"
	local center = CFrame.new(cx, cy, cz)

	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		ball(fire, (center * CFrame.new(math.cos(a) * 2.4, 0.2, math.sin(a) * 2.4)).Position, 1.3, rgb(112 + (i % 3) * 8, 110, 106), Enum.Material.Slate)
	end
	for i, yaw in { 0.3, 2.4, 4.4 } do
		column(fire, center * CFrame.new(0, 0.6, 0) * CFrame.Angles(0, yaw, rad(70)), 3.2, 0.55, rgb(96 - i * 6, 66, 44), Enum.Material.Wood, DECOR)
	end
	local core = block(fire, center * CFrame.new(0, 1, 0), Vector3.new(0.5, 0.5, 0.5), rgb(0, 0, 0), Enum.Material.SmoothPlastic, {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
	new("Fire", { Size = 4, Heat = 8, Color = rgb(255, 140, 50), SecondaryColor = rgb(255, 214, 120) }, core)
	new("Smoke", { Color = rgb(190, 190, 190), Opacity = 0.06, RiseVelocity = 3, Size = 1.2 }, core)
	tag(new("PointLight", { Color = rgb(255, 160, 80), Range = 24, Brightness = 2.2, Shadows = true }, core), "Flicker")
	-- Embers drifting up off the logs
	new("ParticleEmitter", {
		Name = "Embers",
		Color = ColorSequence.new(rgb(255, 196, 110), rgb(255, 92, 40)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.22), NumberSequenceKeypoint.new(1, 0.04) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.8, 0.2), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(1.5, 3),
		Rate = 9,
		Speed = NumberRange.new(4, 7),
		SpreadAngle = Vector2.new(22, 22),
		Acceleration = Vector3.new(0.6, 0, 0.3),
		Drag = 0.9,
		LightEmission = 1,
		LightInfluence = 0,
		EmissionDirection = Enum.NormalId.Top,
	}, core)
	crackle(core, 0.7, 55)

	-- Log benches around the fire
	for i, a in { math.rad(200), math.rad(300), math.rad(60) } do
		local r = 6.2
		local x, z = cx + math.cos(a) * r, cz + math.sin(a) * r
		local y = groundAt(x, z)
		local facing = CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(cx, y, cz))
		local log = new("Part", { Shape = Enum.PartType.Cylinder }, nil)
		log.Size = Vector3.new(6, 1.5, 1.5)
		log.CFrame = facing * CFrame.new(0, 0.7, 0)
		log.Color = rgb(104 - i * 6, 74, 50)
		log.Material = Enum.Material.Wood
		log.Parent = fire
		seat(fire, facing * CFrame.new(0, 1.6, 0), "Log by the fire")
	end

	fire.Parent = parent
end

----------------------------------------------------------------------------
-- Trail cairns, the trailhead sign and fireflies
----------------------------------------------------------------------------

local function buildCairn(parent: Instance, x: number, z: number, yaw: number)
	local y = groundAt(x, z)
	local cairn = Instance.new("Model")
	cairn.Name = "Cairn"
	local stones = { { 3.2, 1.0 }, { 2.6, 0.9 }, { 2.0, 0.8 }, { 1.3, 0.9 } }
	local h = -0.3
	for i, s in stones do
		local diameter, thickness = s[1], s[2]
		local cf = CFrame.new(x, y + h + thickness / 2, z) * CFrame.Angles(0, yaw + i, 0) * CFrame.Angles(rad((i % 2) * 4 - 2), 0, 0)
		column(cairn, cf, thickness, diameter, rgb(120 + i * 6, 118 + i * 5, 112 + i * 4), Enum.Material.Slate)
		h += thickness * 0.92
	end
	cairn.Parent = parent
end

-- Eagle's Perch: a summit cairn and a pennant snapping in the wind.
local function buildPerch(parent: Instance)
	local group = Instance.new("Model")
	group.Name = "EaglesPerch"
	local x, z = Zones.perch.x, Zones.perch.z
	buildCairn(group, x + 2.5, z - 1.5, 0.6)
	buildCairn(group, x - 3, z + 2, 2.1)
	local y = groundAt(x, z)
	column(group, CFrame.new(x, y + 4.2, z), 9.4, 0.35, DARK_WOOD, Enum.Material.Wood)
	triangle(group, Vector3.new(x, y + 8.7, z), Vector3.new(x, y + 6.5, z), Vector3.new(x + 3.8, y + 7.6, z + 0.6), 0.1, {
		Color = rgb(186, 58, 50),
		Material = Enum.Material.Fabric,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
	group.Parent = parent
end

local function buildTrailhead(parent: Instance)
	local spawnPad = HeightField.spawn
	local y = spawnPad.height
	local group = Instance.new("Model")
	group.Name = "Trailhead"

	-- The sign stands up the trail, facing whoever just arrived.
	local sx, sz = spawnPad.x + 7, spawnPad.z - 9
	local signCf = CFrame.new(sx, y, sz) * CFrame.Angles(0, rad(-12), 0)
	for _, dx in { -4.2, 4.2 } do
		block(group, signCf * CFrame.new(dx, 3.2, 0), Vector3.new(0.7, 7.2, 0.7), DARK_WOOD, Enum.Material.Wood)
	end
	local board = block(group, signCf * CFrame.new(0, 4.6, 0), Vector3.new(8.6, 3.8, 0.4), rgb(96, 66, 44), Enum.Material.WoodPlanks)
	block(group, signCf * CFrame.new(0, 6.75, 0), Vector3.new(9.6, 0.4, 1), TRIM, Enum.Material.Wood)

	local gui = new("SurfaceGui", {
		Face = Enum.NormalId.Back,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = 50,
		LightInfluence = 1,
	}, board)
	local cream = rgb(243, 232, 208)
	new("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 0.42),
		Position = UDim2.fromScale(0, 0.1),
		Text = "EDELVALE",
		Font = Enum.Font.Merriweather,
		TextScaled = true,
		TextColor3 = cream,
	}, gui)
	new("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(0.9, 0.17),
		Position = UDim2.fromScale(0.05, 0.56),
		Text = "Lake Cabin  ·  follow the old road north",
		Font = Enum.Font.BuilderSansMedium,
		TextScaled = true,
		TextColor3 = cream,
	}, gui)
	new("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(0.9, 0.14),
		Position = UDim2.fromScale(0.05, 0.76),
		Text = "24 edelweiss bloom in the snow",
		Font = Enum.Font.BuilderSans,
		TextScaled = true,
		TextColor3 = cream,
		TextTransparency = 0.25,
	}, gui)

	-- A bench to sit and take in the view
	local benchCf = CFrame.new(spawnPad.x - 8, y, spawnPad.z - 4) * CFrame.Angles(0, rad(15), 0)
	block(group, benchCf * CFrame.new(0, 1.2, 0), Vector3.new(5, 0.4, 1.6), rgb(150, 110, 74), Enum.Material.WoodPlanks)
	for _, dx in { -2, 2 } do
		block(group, benchCf * CFrame.new(dx, 0.5, 0), Vector3.new(0.5, 1.4, 1.4), DARK_WOOD, Enum.Material.Wood)
	end
	seat(group, benchCf * CFrame.new(0, 1.5, 0), "Bench")

	-- Where players appear, facing up the trail
	local ahead = Vector3.new(HeightField.trailX(spawnPad.z - 40), y + 3, spawnPad.z - 40)
	new("Part", {
		Name = "SpawnMarker",
		Size = Vector3.new(1, 1, 1),
		CFrame = CFrame.lookAt(Vector3.new(spawnPad.x, y + 3, spawnPad.z + 2), ahead),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	}, group)

	group.Parent = parent
end

-- The aurora: long curtains of green and violet light over the northern peaks, lit at night.
local function buildAurora(parent: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "Aurora"
	local anchor = new("Part", {
		Name = "AuroraAnchor",
		Size = Vector3.new(1, 1, 1),
		CFrame = CFrame.new(),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	}, folder)
	local curtains = {
		{ a = Vector3.new(-700, 330, -560), b = Vector3.new(500, 360, -760), width = 190, bend = 260 },
		{ a = Vector3.new(-420, 400, -820), b = Vector3.new(760, 380, -640), width = 150, bend = -220 },
		{ a = Vector3.new(-800, 300, -380), b = Vector3.new(-120, 420, -900), width = 120, bend = 180 },
		{ a = Vector3.new(200, 310, -520), b = Vector3.new(900, 350, -300), width = 110, bend = -160 },
	}
	for i, c in curtains do
		local a0 = new("Attachment", { Name = "A" .. i, Position = c.a, Axis = Vector3.new(0, 0, 1) }, anchor)
		local a1 = new("Attachment", { Name = "B" .. i, Position = c.b, Axis = Vector3.new(0, 0, 1) }, anchor)
		local beam = new("Beam", {
			Name = "Curtain" .. i,
			Attachment0 = a0,
			Attachment1 = a1,
			Width0 = c.width,
			Width1 = c.width * 0.8,
			CurveSize0 = c.bend,
			CurveSize1 = -c.bend,
			Segments = 40,
			FaceCamera = true,
			LightEmission = 1,
			LightInfluence = 0,
			Brightness = 4,
			Texture = "rbxasset://textures/particles/smoke_main.dds", -- soft, streaky light
			TextureMode = Enum.TextureMode.Stretch,
			TextureLength = 1,
			TextureSpeed = 0.05, -- the curtains slowly ripple
			Enabled = false,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, rgb(80, 255, 170)),
				ColorSequenceKeypoint.new(0.45, rgb(70, 230, 210)),
				ColorSequenceKeypoint.new(0.8, rgb(120, 150, 255)),
				ColorSequenceKeypoint.new(1, rgb(170, 110, 255)),
			}),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.15, 0.35),
				NumberSequenceKeypoint.new(0.5, 0.2),
				NumberSequenceKeypoint.new(0.85, 0.4),
				NumberSequenceKeypoint.new(1, 1),
			}),
		}, anchor)
		tag(beam, "NightFX")
	end
	folder.Parent = parent
end

-- Lanterns on wooden posts all the way down the old road, lit at dusk.
local function buildRoadLanterns(parent: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "RoadLanterns"
	local side = 1
	for z = WorldConfig.TrailStartZ - 40, WorldConfig.TrailEndZ + 10, -42 do
		local x = HeightField.trailX(z) + side * 9
		local y = groundAt(x, z)
		local post = Instance.new("Model")
		post.Name = "RoadLantern"
		block(post, CFrame.new(x, y + 2.6, z), Vector3.new(0.6, 6.4, 0.6), DARK_WOOD, Enum.Material.Wood)
		block(post, CFrame.new(x - side * 0.7, y + 5.6, z), Vector3.new(1.8, 0.3, 0.3), DARK_WOOD, Enum.Material.Wood, DECOR)
		block(post, CFrame.new(x, y + 5.88, z), Vector3.new(0.75, 0.25, 0.75), SNOW_WHITE, Enum.Material.Snow, DECOR)
		local at = Vector3.new(x - side * 1.4, y + 4.8, z)
		block(post, CFrame.new(at + Vector3.new(0, 0.55, 0)), Vector3.new(0.08, 0.5, 0.08), rgb(40, 36, 34), Enum.Material.Metal, DECOR)
		local light = lantern(post, at, true, false) -- no shadows: there are a lot of these
		light.Range = 18
		block(post, CFrame.new(at + Vector3.new(0, 0.8, 0)), Vector3.new(1.0, 0.2, 1.0), SNOW_WHITE, Enum.Material.Snow, DECOR)
		post.Parent = folder
		side = -side
	end
	folder.Parent = parent
end

local function buildWorldEdge(parent: Instance)
	local edge = WorldConfig.HalfSize - 6
	local walls = Instance.new("Folder")
	walls.Name = "WorldEdge"
	for _, w in {
		{ Vector3.new(edge, 400, 0), Vector3.new(4, 900, edge * 2) },
		{ Vector3.new(-edge, 400, 0), Vector3.new(4, 900, edge * 2) },
		{ Vector3.new(0, 400, edge), Vector3.new(edge * 2, 900, 4) },
		{ Vector3.new(0, 400, -edge), Vector3.new(edge * 2, 900, 4) },
	} do
		new("Part", {
			Size = w[2],
			CFrame = CFrame.new(w[1]),
			Transparency = 1,
			CanQuery = false,
			CanTouch = false,
		}, walls)
	end
	walls.Parent = parent
end

----------------------------------------------------------------------------
-- Public API
----------------------------------------------------------------------------

-- Builds every prop into a single folder in Workspace. `onProgress` receives 0..1.
function Props.build(onProgress: ((number) -> ())?, yieldBetweenSteps: boolean?): Folder
	local old = workspace:FindFirstChild("EdelvaleWorld")
	if old then
		old:Destroy()
	end
	local world = Instance.new("Folder")
	world.Name = "EdelvaleWorld"

	local function progress(p: number)
		if onProgress then
			onProgress(p)
		end
		if yieldBetweenSteps then
			task.wait()
		end
	end

	local templates: { [string]: { Model } } = { Pine = {}, Fir = {}, Dead = {}, Shrub = {} }
	for v = 1, 4 do
		templates.Pine[v] = buildPine(v)
	end
	for v = 1, 3 do
		templates.Fir[v] = buildFir(v)
		templates.Dead[v] = buildDead(v)
		templates.Shrub[v] = buildShrub(v)
	end

	local trees = Instance.new("Folder")
	trees.Name = "Trees"
	local plan = Scatter.plan()
	for i, tree in plan.trees do
		local variants = templates[tree.kind]
		local template = variants[math.clamp(tree.variant, 1, #variants)]
		local clone = template:Clone()
		clone:PivotTo(CFrame.new(tree.x, HeightField.height(tree.x, tree.z), tree.z) * CFrame.Angles(0, tree.yaw, 0))
		clone:ScaleTo(tree.scale)
		clone.Parent = trees
		if i % 60 == 0 then
			progress(0.8 * i / #plan.trees)
		end
	end
	trees.Parent = world

	local cabin = HeightField.cabin
	buildCabin(world, CFrame.new(cabin.x, cabin.height + 1.5, cabin.z))
	buildDock(world)
	buildCampfire(world)
	progress(0.9)

	local cairns = Instance.new("Folder")
	cairns.Name = "Cairns"
	for _, c in plan.cairns do
		buildCairn(cairns, c.x, c.z, c.yaw)
	end
	cairns.Parent = world

	buildTrailhead(world)
	buildRoadLanterns(world)
	buildPerch(world)
	buildAurora(world)
	buildWorldEdge(world)

	world.Parent = workspace
	progress(1)
	return world
end

-- Spots reserved for hand-placed edelweiss (the dock planter, the cabin window box).
function Props.specialSpots(world: Instance): { { cframe: CFrame, where: string } }
	local spots = {}
	for _, d in world:GetDescendants() do
		if d:IsA("BasePart") and d.Name:sub(1, 5) == "Spot_" then
			local where = d:GetAttribute("Where")
			table.insert(spots, { cframe = d.CFrame, where = if type(where) == "string" then where else "Somewhere" })
		end
	end
	table.sort(spots, function(a, b)
		return a.where < b.where
	end)
	return spots
end

function Props.spawnCFrame(world: Instance): CFrame
	local marker = world:FindFirstChild("SpawnMarker", true)
	if marker and marker:IsA("BasePart") then
		return marker.CFrame
	end
	local s = HeightField.spawn
	return CFrame.new(s.x, s.height + 3, s.z)
end

-- Hooks up every "Sit" prompt. Runs at server start whether the world was built or baked.
function Props.wire(world: Instance)
	for _, d in world:GetDescendants() do
		if d:IsA("ProximityPrompt") and d.Name == "SitPrompt" then
			local seatPart = d.Parent
			if seatPart and seatPart:IsA("Seat") then
				d.Triggered:Connect(function(player: Player)
					local character = player.Character
					local humanoid = character and character:FindFirstChildOfClass("Humanoid")
					if humanoid and humanoid.Health > 0 and not seatPart.Occupant then
						seatPart:Sit(humanoid)
					end
				end)
			end
		end
	end
end

return Props

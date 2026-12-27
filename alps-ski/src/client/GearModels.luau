--!strict
-- Models every piece of gear. Each item is built once, the first time somebody wears it
-- or opens the locker, and copied after that.
--
-- Each slot is modelled round its own origin, facing -Z:
--   skis     the sole of one boot; one ski
--   poles    the middle of one hand, pole hanging down
--   goggles  the middle of a head 1.2 studs across
--   helmet   the same
--   pack     the middle of a chest 2 x 1.6 x 1

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GearCatalog = require(Shared.GearCatalog)
local GearArt = require(script.Parent.GearArt)
local MeshKit = require(script.Parent.MeshKit)
local Shape = require(script.Parent.Shape)

local GearModels = {}

type Item = GearCatalog.Item

local RUBBER = Color3.fromRGB(30, 33, 38)
local WHITE = Color3.new(1, 1, 1)
local TIP, TAIL = -3.6, 2.6
local SHINE = { Bronze = 0.04, Silver = 0.14, Gold = 0.22 }

local function finish(part: MeshPart?, shine: number, texture: Content?): MeshPart
	assert(part, "no mesh")
	part.Reflectance = shine
	if texture then
		(part :: any).TextureContent = texture
	end
	return part
end

local function painted(width: number, height: number, at: (number, number) -> Color3): Content
	local content = MeshKit.image(width, height, GearArt.paint(width, height, at))
	assert(content, "no image")
	return content
end

-- Skis ----------------------------------------------------------------------
-- Wide shovel, narrow waist, rounded ends, tip turned up out of the snow.
local function skiWidth(t: number): number
	local half = 0.19 + 0.085 * ((t - 0.57) / 0.5) ^ 2
	if t < 0.09 then
		half *= math.sqrt(math.max(1 - ((0.09 - t) / 0.09) ^ 2, 0))
	elseif t > 0.975 then
		half *= math.sqrt(math.max(1 - 0.75 * ((t - 0.975) / 0.025) ^ 2, 0))
	end
	return half
end

local function skiBase(t: number): number
	local tip = math.max(0.24 - t, 0) / 0.24
	local tail = math.max(t - 0.92, 0) / 0.08
	return -0.05 + 0.6 * tip ^ 2.1 + 0.07 * tail ^ 2
end

local TOP_SHARE = 0.84 -- of the picture's width; the rest is sidewall, edge and base

local function skis(item: Item): { BasePart }
	local ski = Shape.new()
	local function z(t: number): number
		return TIP + (TAIL - TIP) * t
	end
	-- Closer rows at the tip, where it curves most.
	local function along(row: number): number
		return row ^ 1.5
	end
	local function thick(t: number): number
		return 0.045 + 0.075 * math.sin(math.pi * math.clamp(t, 0, 1)) ^ 0.7
	end
	ski:sheet(26, 2, Vector3.new(0, -9, 0), function(row, column)
		local t = along(row)
		local x = column * 2 - 1
		return {
			at = Vector3.new(x * skiWidth(t), skiBase(t) + thick(t) - math.abs(x) * 0.012, z(t)),
			uv = Vector2.new((x + 1) / 2 * TOP_SHARE, t),
		}
	end)
	for side = -1, 1, 2 do
		ski:sheet(26, 1, Vector3.new(-side * 9, 0, 0), function(row, column)
			local t = along(row)
			return {
				at = Vector3.new(side * skiWidth(t), skiBase(t) + (thick(t) - 0.012) * column, z(t)),
				uv = Vector2.new(0.99 - column * 0.12, t),
			}
		end)
	end
	ski:sheet(26, 1, Vector3.new(0, 9, 0), function(row, column)
		local t = along(row)
		return {
			at = Vector3.new((column * 2 - 1) * skiWidth(t), skiBase(t), z(t)),
			uv = Vector2.new(0.9, t),
		}
	end)
	local look, metal = item.look, item.metal
	local length = TAIL - TIP
	local picture = painted(128, 512, function(u, v)
		if u > TOP_SHARE then
			return if u > 0.965 then Color3.fromRGB(150, 158, 166) else look.deep:Lerp(RUBBER, 0.4)
		end
		local across = u / TOP_SHARE * 2 - 1
		local color = GearArt.color(look, across * skiWidth(v), v * length, v, 0.012)
		-- The tier's metal: a line round the edge, and two bars framing the boot.
		local rim = math.clamp((math.abs(across) - 0.9) / 0.03, 0, 1)
		local bar = math.max(
			math.clamp((0.0035 - math.abs(v - 0.41)) / 0.001, 0, 1),
			math.clamp((0.0035 - math.abs(v - 0.755)) / 0.001, 0, 1)
		)
		return color:Lerp(metal, math.max(rim * (if item.tier == "Bronze" then 0.6 else 1), bar))
	end)

	local housing = Shape.new()
	housing:block(CFrame.new(0, 0.1, 0), Vector3.new(0.34, 0.07, 2.2), 0.4, RUBBER, 1)
	housing:block(
		CFrame.new(0, 0.2, -0.86),
		Vector3.new(0.38, 0.22, 0.46),
		0.55,
		look.deep:Lerp(RUBBER, 0.5),
		2
	)
	housing:block(CFrame.new(0, 0.24, 0.86), Vector3.new(0.34, 0.3, 0.5), 0.5, look.deep:Lerp(RUBBER, 0.5), 2)
	local bits = Shape.new()
	for side = -1, 1, 2 do
		bits:block(
			CFrame.new(side * 0.19, 0.22, -0.64) * CFrame.Angles(0, side * 0.5, 0),
			Vector3.new(0.09, 0.16, 0.24),
			0.5,
			metal,
			1
		)
		-- Brake arms, held up while you ski.
		bits:tube({
			Vector3.new(side * 0.2, 0.12, 0.5),
			Vector3.new(side * 0.25, 0.14, 0.9),
			Vector3.new(side * 0.25, 0.22, 1.25),
		}, 0.024, 5, metal)
	end
	bits:block(
		CFrame.new(0, 0.42, 0.98) * CFrame.Angles(-0.5, 0, 0),
		Vector3.new(0.16, 0.06, 0.46),
		0.6,
		metal,
		1
	)
	return {
		finish(ski:part({ shadow = true }), SHINE[item.tier] * 0.5, picture),
		finish(housing:part(), 0),
		finish(bits:part(), SHINE[item.tier] + 0.08),
	}
end

-- Poles ---------------------------------------------------------------------
local function poles(item: Item): { BasePart }
	local look, metal = item.look, item.metal
	local shaft = Shape.new()
	local path, radii, colors = {}, {}, {}
	local function ring(y: number, radius: number, color: Color3)
		table.insert(path, Vector3.new(0, y, 0))
		table.insert(radii, radius)
		table.insert(colors, color)
	end
	-- Colour changes need two rings close together to stay crisp.
	local bands = {
		{ -0.3, look.main },
		{ -0.95, metal },
		{ -1.02, look.second },
		{ -1.55, metal },
		{ -1.62, look.main },
		{ -3.0, look.deep },
	}
	for at, band in bands do
		local y, below = band[1] :: number, if bands[at + 1] then bands[at + 1][1] :: number else -3.62
		local color = band[2] :: Color3
		ring(y, 0.062 + y * 0.006, color)
		ring(below + 0.004, 0.062 + below * 0.006, color)
	end
	ring(-3.64, 0.03, metal)
	ring(-3.86, 0.012, metal)
	shaft:tube(path, radii, 8, colors)

	local grip = Shape.new()
	local handle, sizes, shades = {}, {}, {}
	for _, spot in
		{
			{ 0.46, 0.05, 0 },
			{ 0.42, 0.115, 0 },
			{ 0.34, 0.125, 0 },
			{ 0.3, 0.09, 1 },
			{ 0.12, 0.1, 1 },
			{ 0, 0.088, 1 },
			{ -0.12, 0.1, 1 },
			{ -0.24, 0.088, 1 },
			{ -0.32, 0.115, 0 },
			{ -0.38, 0.06, 0 },
		}
	do
		table.insert(handle, Vector3.new(0, spot[1], 0))
		table.insert(sizes, spot[2])
		table.insert(shades, if spot[3] == 1 then RUBBER else look.main)
	end
	grip:tube(handle, sizes, 10, shades)
	-- Strap, round the back of the wrist.
	local strap = {}
	for at = 0, 10 do
		local angle = at / 10 * math.pi * 2
		table.insert(
			strap,
			Vector3.new(
				math.sin(angle) * 0.2,
				0.3 - 0.36 * (1 - math.cos(angle)) / 2,
				0.08 + 0.42 * (1 - math.cos(angle)) / 2
			)
		)
	end
	grip:tube(strap, 0.028, 5, look.deep:Lerp(WHITE, 0.12))
	-- Basket: a dished star that stops the pole sinking.
	grip:sheet(3, 24, Vector3.new(0, -3.46, 0), function(row, column)
		local angle = column * math.pi * 2
		local star = 0.27 + 0.05 * math.cos(angle * 6)
		local radius = ({ 0.03, star, star, 0.03 })[math.round(row * 3) + 1]
		local y = ({ -3.38, -3.44, -3.47, -3.5 })[math.round(row * 3) + 1]
		return { at = Vector3.new(math.cos(angle) * radius, y, math.sin(angle) * radius), color = RUBBER }
	end)
	return {
		finish(shaft:part({ shadow = true }), SHINE[item.tier]),
		finish(grip:part(), 0),
	}
end

-- Goggles -------------------------------------------------------------------
-- A point on the curve of the face: `turn` round from the nose, `y` up.
local function onFace(turn: number, y: number, radius: number): Vector3
	return Vector3.new(math.sin(turn) * radius, y, -math.cos(turn) * radius)
end

-- The outline of the lens: wide and soft-cornered, with a dip for the nose.
local function outline(angle: number): (number, number)
	local c, s = math.cos(angle), math.sin(angle)
	local turn = 0.98 * math.sign(c) * math.abs(c) ^ 0.62
	local y = 0.235 * math.sign(s) * math.abs(s) ^ 0.62
	if y < 0 then
		y *= 1 - 0.42 * math.exp(-(turn / 0.24) ^ 2)
	end
	return turn, y
end

local LENS: { [string]: { Color3 } } = {
	Bronze = { Color3.fromRGB(66, 46, 34), Color3.fromRGB(150, 92, 48) },
	Silver = { Color3.fromRGB(40, 78, 116), Color3.fromRGB(176, 214, 232) },
	Gold = { Color3.fromRGB(196, 74, 92), Color3.fromRGB(255, 206, 96) },
}

local function goggles(item: Item): { BasePart }
	local look = item.look
	local frame = Shape.new()
	-- Foam against the face, out to a rounded rim, in to the lens.
	local rim = { { 0.98, 0.58 }, { 1.12, 0.64 }, { 1.13, 0.7 }, { 1.05, 0.735 }, { 0.95, 0.725 } }
	frame:sheet(#rim - 1, 36, Vector3.new(0, 0, -0.2), function(row, column)
		local ring = rim[math.round(row * (#rim - 1)) + 1]
		local turn, y = outline(column * math.pi * 2)
		return {
			at = onFace(turn * (1 + (ring[1] - 1) * 0.55), y * ring[1], ring[2]),
			color = if row < 0.3 then RUBBER elseif row > 0.7 then item.metal else look.main,
		}
	end)
	-- Strap, all the way round behind, with a stripe down its middle.
	local band = {
		{ -0.1, 0.61 },
		{ -0.1, 0.645 },
		{ -0.035, 0.65 },
		{ -0.03, 0.65 },
		{ 0.03, 0.65 },
		{ 0.035, 0.65 },
		{ 0.1, 0.645 },
		{ 0.1, 0.61 },
	}
	frame:sheet(#band - 1, 24, Vector3.new(0, 0, 0), function(row, column)
		local at = math.round(row * (#band - 1)) + 1
		local turn = 0.9 + column * (math.pi * 2 - 1.8)
		return {
			at = onFace(turn, band[at][1], band[at][2]),
			color = if at == 4 or at == 5 then look.second else look.main:Lerp(look.deep, 0.35),
		}
	end)
	for side = -1, 1, 2 do
		frame:block(
			CFrame.new(onFace(side * 1.02, 0, 0.675)) * CFrame.Angles(0, -side * 1.02, 0),
			Vector3.new(0.1, 0.26, 0.07),
			0.4,
			item.metal,
			1
		)
	end

	local lens = Shape.new()
	local low, high = LENS[item.tier][1], LENS[item.tier][2]
	lens:sheet(5, 36, Vector3.zero, function(row, column)
		local turn, y = outline(column * math.pi * 2)
		return {
			at = onFace(turn * row * 0.98, y * row * 0.97, 0.725 + 0.03 * (1 - row * row)),
			color = low:Lerp(high, math.clamp(0.5 + y * row / 0.47, 0, 1)),
		}
	end)
	return { finish(frame:part(), 0), finish(lens:part(), SHINE[item.tier] + 0.06) }
end

-- Helmet --------------------------------------------------------------------
local CROWN = Vector3.new(0.75, 0.81, 0.79)

-- How far down the shell comes, `turn` round from the front: above the eyes, over the ears.
local function brim(turn: number): number
	local round = math.abs((turn + math.pi) % (math.pi * 2) - math.pi)
	local side = math.clamp((round - 0.85) / 0.55, 0, 1)
	return 0.25 - 0.62 * side * side * (3 - 2 * side) + 0.06 * math.clamp((round - 2.2) / 0.9, 0, 1)
end

local function helmet(item: Item): { BasePart }
	local look, metal = item.look, item.metal
	local shell = Shape.new()
	local outer, inner = 14, 4
	shell:sheet(outer + inner, 40, Vector3.new(0, -0.1, 0), function(row, column)
		local at = math.round(row * (outer + inner))
		local turn = column * math.pi * 2
		local bottom = math.acos(brim(turn) / CROWN.Y)
		local polar, size, v = 0, 1, 0
		if at <= outer then
			polar = bottom * at / outer
			-- A low ridge from front to back gives the shell its shape.
			local ridge = math.exp(-(math.sin(turn) * math.sin(polar) / 0.32) ^ 2)
			size = 1 + 0.035 * ridge * math.sin(polar * 0.9 + 0.5)
			v = polar / math.pi
		else
			-- Round the lip and up inside, where the padding shows.
			local turnIn = at - outer
			polar = bottom + ({ 0.035, 0.02, -0.12, -0.4 })[turnIn]
			size = ({ 0.965, 0.9, 0.87, 0.86 })[turnIn]
			v = 0.97
		end
		return {
			at = Vector3.new(
				math.sin(turn) * math.sin(polar) * CROWN.X,
				math.cos(polar) * CROWN.Y,
				-math.cos(turn) * math.sin(polar) * CROWN.Z
			) * size,
			uv = Vector2.new(column, v),
		}
	end)
	local picture = painted(256, 160, function(u, v)
		if v > 0.94 then
			return RUBBER
		end
		local turn, polar = u * math.pi * 2, v * math.pi
		local bottom = math.acos(brim(turn) / CROWN.Y)
		local x = math.sin(turn) * math.sin(polar)
		local z = -math.cos(turn) * math.sin(polar)
		local color = GearArt.color(look, x * 0.7, z * 0.9 + 1.5, math.clamp((z + 1) / 2, 0, 1), 0.02)
		-- Vents: three slots either side of the ridge.
		for slot = -1, 1 do
			local dx, dz = (math.abs(x) - 0.4) / 0.075, (z - slot * 0.36 - 0.05) / 0.13
			if math.cos(polar) > 0.3 then
				color = color:Lerp(RUBBER, math.clamp((1 - math.sqrt(dx * dx + dz * dz)) * 5, 0, 1))
			end
		end
		-- Padding over the ears, then the tier's trim along the edge.
		color = color:Lerp(look.deep, math.clamp((-0.1 - math.cos(polar) * CROWN.Y) / 0.02, 0, 1))
		return color:Lerp(metal, math.clamp((0.045 - math.abs(bottom - polar - 0.05)) / 0.02, 0, 1))
	end)
	return { finish(shell:part({ shadow = true }), SHINE[item.tier] * 0.6, picture) }
end

-- Pack ----------------------------------------------------------------------
local function pack(item: Item): { BasePart }
	local look, metal = item.look, item.metal
	local cloth, bits = Shape.new(), Shape.new()
	local shade = look.main:Lerp(look.deep, 0.45)
	cloth:block(CFrame.new(0, -0.05, 0.83), Vector3.new(1.42, 1.72, 0.66), 0.6, look.main)
	cloth:block(
		CFrame.new(0, 0.86, 0.86) * CFrame.Angles(0.12, 0, 0),
		Vector3.new(1.46, 0.44, 0.78),
		0.8,
		look.second
	)
	cloth:block(CFrame.new(0, -0.32, 1.18), Vector3.new(1.06, 0.84, 0.3), 0.7, shade)
	for side = -1, 1, 2 do
		cloth:block(CFrame.new(side * 0.74, -0.4, 0.82), Vector3.new(0.2, 0.8, 0.46), 0.8, shade, 2)
		-- Over the shoulder, down the chest, back under the arm.
		cloth:tube({
			Vector3.new(side * 0.5, 0.62, 0.62),
			Vector3.new(side * 0.52, 0.84, 0.3),
			Vector3.new(side * 0.54, 0.87, -0.2),
			Vector3.new(side * 0.55, 0.7, -0.53),
			Vector3.new(side * 0.6, 0.1, -0.55),
			Vector3.new(side * 0.78, -0.42, -0.5),
			Vector3.new(side * 1.0, -0.62, 0),
			Vector3.new(side * 0.7, -0.68, 0.56),
		}, 0.07, 6, look.deep)
		bits:block(CFrame.new(side * 0.59, 0.12, -0.61), Vector3.new(0.2, 0.13, 0.07), 0.5, metal, 1)
		bits:block(CFrame.new(side * 0.36, 0.56, 1.21), Vector3.new(0.12, 0.2, 0.06), 0.5, metal, 1)
		cloth:tube(
			{ Vector3.new(side * 0.36, 0.95, 1.24), Vector3.new(side * 0.36, 0.05, 1.3) },
			0.026,
			5,
			look.deep
		)
	end
	cloth:tube(
		{ Vector3.new(-0.58, 0.32, -0.56), Vector3.new(0, 0.3, -0.58), Vector3.new(0.58, 0.32, -0.56) },
		0.035,
		5,
		look.deep
	)
	bits:block(CFrame.new(0, 0.3, -0.61), Vector3.new(0.16, 0.12, 0.06), 0.5, metal, 1)

	if item.tier == "Silver" then
		-- A rolled mat, strapped underneath.
		cloth:tube(
			{ Vector3.new(-0.78, -1.06, 0.86), Vector3.new(0, -1.06, 0.86), Vector3.new(0.78, -1.06, 0.86) },
			0.2,
			12,
			look.second
		)
		for side = -1, 1, 2 do
			cloth:tube(
				{ Vector3.new(side * 0.4, -1.06, 0.86), Vector3.new(side * 0.46, -1.06, 0.86) },
				0.222,
				12,
				look.deep
			)
		end
	elseif item.tier == "Gold" then
		-- A coiled rope over the front pocket.
		for loop = 1, 3 do
			local coil = {}
			for at = 0, 22 do
				local angle = at / 22 * math.pi * 2
				table.insert(
					coil,
					Vector3.new(
						math.sin(angle) * (0.27 + loop * 0.07),
						0.02 - math.cos(angle) * (0.38 + loop * 0.06),
						1.4 + math.sin(angle * 2 + loop * 2.1) * 0.05
					)
				)
			end
			cloth:tube(coil, 0.045, 6, if loop == 2 then look.second:Lerp(WHITE, 0.35) else look.second)
		end
		bits:block(CFrame.new(0, 0.52, 1.44), Vector3.new(0.16, 0.34, 0.16), 0.5, metal, 1)
	end
	return { finish(cloth:part({ shadow = true }), 0), finish(bits:part(), SHINE[item.tier] + 0.08) }
end

-- Plain parts, for games where the mesh switch is off -----------------------
local function box(size: Vector3, frame: CFrame, color: Color3, shape: Enum.PartType?): BasePart
	local part = Instance.new("Part")
	part.Shape = shape or Enum.PartType.Block
	part.Size = size
	part.CFrame = frame
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	return part
end

local PLAIN: { [string]: (Item) -> { BasePart } } = {
	skis = function(item)
		return {
			box(Vector3.new(0.44, 0.12, 5), CFrame.new(0, 0.01, 0.1), item.look.main),
			box(
				Vector3.new(0.42, 0.1, 1.3),
				CFrame.new(0, 0.01, -2.4) * CFrame.Angles(0.42, 0, 0) * CFrame.new(0, 0, -0.62),
				item.look.second
			),
			box(Vector3.new(0.38, 0.2, 2.1), CFrame.new(0, 0.12, 0), RUBBER),
			box(Vector3.new(0.46, 0.13, 0.12), CFrame.new(0, 0.01, 1.7), item.metal),
		}
	end,
	poles = function(item)
		return {
			box(Vector3.new(0.2, 0.8, 0.2), CFrame.new(), RUBBER),
			box(Vector3.new(0.11, 3.4, 0.11), CFrame.new(0, -2, 0), item.look.main),
			box(Vector3.new(0.13, 0.3, 0.13), CFrame.new(0, -1.2, 0), item.metal),
			box(Vector3.new(0.5, 0.08, 0.5), CFrame.new(0, -3.5, 0), RUBBER),
		}
	end,
	goggles = function(item)
		return {
			box(Vector3.new(1.3, 0.18, 1.3), CFrame.new(), item.look.main),
			box(Vector3.new(1.1, 0.44, 0.16), CFrame.new(0, 0, -0.64), item.look.deep),
			box(Vector3.new(0.98, 0.34, 0.12), CFrame.new(0, 0, -0.68), LENS[item.tier][2]),
		}
	end,
	helmet = function(item)
		return {
			box(Vector3.new(1.4, 0.5, 1.45), CFrame.new(0, 0.5, 0), item.look.main),
			box(Vector3.new(1.42, 0.12, 1.47), CFrame.new(0, 0.3, 0), item.metal),
			box(Vector3.new(1.4, 0.6, 0.8), CFrame.new(0, 0, 0.33), item.look.deep),
		}
	end,
	pack = function(item)
		return {
			box(Vector3.new(1.4, 1.7, 0.64), CFrame.new(0, -0.05, 0.83), item.look.main),
			box(Vector3.new(1.44, 0.4, 0.76), CFrame.new(0, 0.86, 0.86), item.look.second),
			box(Vector3.new(0.2, 0.2, 0.1), CFrame.new(0, 0.5, 1.2), item.metal),
			box(Vector3.new(0.16, 1.4, 0.08), CFrame.new(-0.55, 0.1, -0.53), item.look.deep),
			box(Vector3.new(0.16, 1.4, 0.08), CFrame.new(0.55, 0.1, -0.53), item.look.deep),
		}
	end,
}

local BUILD: { [string]: (Item) -> { BasePart } } =
	{ skis = skis, poles = poles, goggles = goggles, helmet = helmet, pack = pack }

local ready: { [Item]: { BasePart } } = {}
local busy: { [Item]: boolean } = {}

-- The item's parts, or nil while they are still being made. Copy them, never move them.
function GearModels.get(item: Item): { BasePart }?
	if not ready[item] and not busy[item] then
		busy[item] = true
		task.spawn(function()
			local ok, parts = pcall(BUILD[item.slot], item)
			ready[item] = if ok then parts else PLAIN[item.slot](item)
			busy[item] = nil
		end)
	end
	return ready[item]
end

GearModels.build = BUILD
GearModels.plain = PLAIN

return GearModels

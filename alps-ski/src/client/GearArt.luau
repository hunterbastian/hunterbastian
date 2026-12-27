--!strict
-- Paints the graphics on skis and helmets. Sizes are in studs, so a line is the same
-- width on everything it is drawn on.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GearCatalog = require(Shared.GearCatalog)
local FrameBudget = require(script.Parent.FrameBudget)

local GearArt = {}

-- 1 inside a line of this half-width, 0 outside, soft over one pixel.
local function line(distance: number, half: number, pixel: number): number
	return math.clamp((half - math.abs(distance)) / pixel + 0.5, 0, 1)
end

local function step(value: number, edge: number, soft: number): number
	return math.clamp((value - edge) / soft + 0.5, 0, 1)
end

type Art = (look: GearCatalog.Look, x: number, z: number, along: number, pixel: number) -> Color3

local ART: { [string]: Art } = {}

function ART.band(look, x, z, along, pixel)
	local slant = z + x * 0.8
	local color = look.main:Lerp(look.second, line(slant - 1.05, 0.3, pixel))
	color = color:Lerp(look.deep, line(slant - 1.5, 0.06, pixel))
	return color:Lerp(look.deep, step(along, 0.86, 0.01) * 0.85)
end

function ART.stripe(look, x, _, along, pixel)
	local color = look.main:Lerp(look.second, line(x, 0.05, pixel))
	return color:Lerp(look.deep, step(math.abs(along - 0.5), 0.38, 0.01))
end

function ART.split(look, x, z, along, pixel)
	local color = look.main:Lerp(look.second, step(x * 0.9 - z + 1.35, 0, pixel))
	color = color:Lerp(look.deep, line(x * 0.9 - z + 1.25, 0.04, pixel))
	return color:Lerp(look.second, line(along - 0.88, 0.02, 0.004))
end

function ART.ice(look, x, z, _, pixel)
	local drift = math.noise(x * 1.3, z * 0.5, 4.2) + 0.5
	local color = look.main:Lerp(look.second, math.clamp(drift, 0, 1))
	for layer = 1, 2 do
		local crack = math.noise(x * 1.7 * layer + 9, z * 0.95 * layer, layer * 3.7)
		color = color:Lerp(look.deep, line(crack, 0.022, pixel * 1.5) * (1.05 - layer * 0.3))
	end
	return color
end

-- A sky over layers of ridges, each darker than the one behind.
function ART.ridge(look, x, z, along, pixel)
	local color = look.main:Lerp(look.second, math.clamp(1 - math.abs(along - 0.3) * 3.4, 0, 1))
	color = color:Lerp(
		look.second:Lerp(Color3.new(1, 1, 1), 0.5),
		line(math.sqrt(x * x + (z - 1.45) ^ 2), 0.13, pixel)
	)
	for layer = 1, 4 do
		local crest = 1.35
			+ layer * 0.42
			- math.abs(math.noise(x * 2.6 + layer * 5.3, layer * 1.7) + 0.12) * 0.9
			- math.noise(x * 8, layer * 4.1) * 0.12
		color = color:Lerp(look.second:Lerp(look.deep, 0.25 + layer * 0.19), step(z, crest, pixel))
	end
	return color
end

function ART.map(look, x, z, _, pixel)
	local function rise(px: number, pz: number): number
		return math.noise(px * 1.3 + 3, pz * 0.75, 1.3) * 11 + math.noise(px * 2.4, pz * 1.6, 7) * 1.2
	end
	local height = rise(x, z)
	local ring = height - math.floor(height + 0.5)
	local tall = math.floor(height + 0.5) % 4 == 0
	-- How fast the ground climbs, so lines stay one width on steep and flat alike.
	local ahead, aside = rise(x, z + 0.02), rise(x + 0.02, z)
	local slope = math.max(math.sqrt((ahead - height) ^ 2 + (aside - height) ^ 2) / 0.02, 0.6)
	local dark = look.main.R + look.main.G < 1
	local ink = if dark or tall then look.second else look.deep
	return look.main:Lerp(
		ink,
		line(ring / slope, if tall then 0.014 else 0.007, pixel) * (if tall then 1 else 0.8)
	)
end

function ART.facet(look, x, z)
	local size = 0.5
	local column, row = math.floor(x / size + 0.5), math.floor(z / size)
	local fx, fz = x / size + 0.5 - column, z / size - row
	local side = if (fx + fz < 1) == ((column + row) % 2 == 0) then 0 else 1
	local pick = math.noise(column * 3.3 + side * 0.9, row * 2.7 + side * 1.7, 8.8) + 0.5
	if pick > 0.72 then
		return look.second
	elseif pick < 0.27 then
		return look.deep
	end
	return look.main:Lerp(look.deep, 0.04 + pick * 0.16)
end

function GearArt.color(look: GearCatalog.Look, x: number, z: number, along: number, pixel: number): Color3
	return ART[look.pattern](look, x, z, along, pixel)
end

-- Runs `at(u, v)` over every pixel.
function GearArt.paint(width: number, height: number, at: (number, number) -> Color3): buffer
	local pixels = buffer.create(width * height * 4)
	for row = 0, height - 1 do
		for column = 0, width - 1 do
			local color = at((column + 0.5) / width, (row + 0.5) / height)
			local place = (row * width + column) * 4
			buffer.writeu8(pixels, place, math.clamp(color.R * 255 + 0.5, 0, 255) // 1)
			buffer.writeu8(pixels, place + 1, math.clamp(color.G * 255 + 0.5, 0, 255) // 1)
			buffer.writeu8(pixels, place + 2, math.clamp(color.B * 255 + 0.5, 0, 255) // 1)
			buffer.writeu8(pixels, place + 3, 255)
		end
		FrameBudget.breathe()
	end
	return pixels
end

return GearArt

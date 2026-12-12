--!strict
-- Zones: the named places of Edelvale. Walking into one for the first time
-- "discovers" it for XP, MMO-style. Pure data, shared by server and client.

local WorldConfig = require(script.Parent.WorldConfig)
local HeightField = require(script.Parent.HeightField)

export type Zone = { id: string, name: string, x: number, z: number, radius: number, xp: number }

local Zones = {}

local XP = WorldConfig.Xp

-- Eagle's Perch: the highest comfortable spot on the eastern ridge, found by search
-- so it stays on a real summit whatever the seed.
local function findPerch(): (number, number)
	local bestX, bestZ, bestH = 300, 0, -math.huge
	for x = 200, 440, 8 do
		for z = -260, 300, 8 do
			local h, tm = HeightField.sample(x, z)
			if tm < 0.85 and h < 235 and h > bestH and HeightField.slope(x, z) < 30 then
				bestX, bestZ, bestH = x, z, h
			end
		end
	end
	return bestX, bestZ
end

local perchX, perchZ = findPerch()
Zones.perch = { x = perchX, z = perchZ }

local cabin, spawnPad, lake = HeightField.cabin, HeightField.spawn, HeightField.lake

local LIST: { Zone } = {
	{ id = "trailhead", name = "Edelvale Trailhead", x = spawnPad.x, z = spawnPad.z, radius = 26, xp = XP.Trailhead },
	{ id = "grove", name = "Frostpine Grove", x = HeightField.trailX(95), z = 95, radius = 70, xp = XP.Discovery },
	{ id = "meadow", name = "Windswept Flats", x = 150, z = 60, radius = 80, xp = XP.Discovery },
	{ id = "hollow", name = "Hollow Wood", x = -170, z = -120, radius = 75, xp = XP.Discovery },
	{ id = "cabin", name = "The Lake Cabin", x = cabin.x, z = cabin.z, radius = 30, xp = XP.Discovery },
	{ id = "tarn", name = "Frozen Tarn", x = lake.x, z = lake.z, radius = lake.radius + 18, xp = XP.Discovery },
	{ id = "perch", name = "Eagle's Perch", x = perchX, z = perchZ, radius = 18, xp = XP.Perch },
}

function Zones.list(): { Zone }
	return LIST
end

return Zones

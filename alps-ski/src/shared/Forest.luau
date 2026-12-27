--!strict
-- Where every tree stands. The server puts a solid trunk at each spot and each
-- client dresses it, so both work from this one list.

local Config = require(script.Parent.Config)
local LiftPath = require(script.Parent.LiftPath)
local Mountain = require(script.Parent.Mountain)
local Rng = require(script.Parent.Rng)

local Forest = {}

export type Spot = { x: number, y: number, z: number, scale: number, shade: number }

local function liftDistance(x: number, z: number): number
	local offset = Vector3.new(x, 0, z) - LiftPath.Base
	return math.abs(offset:Dot(LiftPath.side))
end

function Forest.spots(): { Spot }
	local random = Rng.new(20714)
	local spots: { Spot } = {}
	local cell = 40
	for z = 700, 4640, cell do
		for x = Config.Map.minX + 40, Config.Map.maxX - 40, cell do
			local tx = x + random(-17, 17)
			local tz = z + random(-17, 17)
			local roll, scale, shade = random(), random(0.7, 1.4), random()
			local y = Mountain.height(tx, tz)
			local density = 0.5 + 0.95 * math.noise(tx / 260, tz / 260, 7.7)
			density *= 1 - math.clamp((y - (Config.TreeLine - 240)) / 240, 0, 1)
			local nearPiste = Mountain.pisteDistance(tx, tz)
			if nearPiste < 90 then
				density *= 1.7 -- forest edges frame the runs
			end
			local inVillage = tz > 4040 and tz < 4570 and tx > -470 and tx < 500
			if
				roll < density
				and nearPiste > 16
				and not inVillage
				and liftDistance(tx, tz) > 30
				and Mountain.normal(tx, tz, 4).Y > 0.8
			then
				table.insert(spots, { x = tx, y = y, z = tz, scale = scale, shade = shade })
			end
		end
	end
	-- Thin evenly to the cap instead of cutting off one end of the mountain.
	local kept: { Spot } = {}
	local step = math.max(1, #spots / Config.MaxTrees)
	local index = 1
	while index <= #spots do
		table.insert(kept, spots[index // 1])
		index += step
	end
	return kept
end

return Forest

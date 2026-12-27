--!strict
-- Small seeded generator, so scenery is identical on every server.

local Rng = {}

function Rng.new(seed: number): (min: number?, max: number?) -> number
	local state = seed % 2147483647
	if state <= 0 then
		state += 2147483646
	end
	return function(min: number?, max: number?): number
		state = (state * 16807) % 2147483647
		local unit = (state - 1) / 2147483646
		local low = min or 0
		local high = max or 1
		return low + (high - low) * unit
	end
end

return Rng

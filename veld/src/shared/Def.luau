--[[
	Def: a creature, as data.

	A creature is a spine plus leg pairs. Nothing about how it moves is stored
	here; Body derives ride height, gait and step timing from the shape.

	  spine   ordered tail tip -> nose. Each point is { x, y, r } in studs:
	          x forward, y up (a side view), r the body radius there.
	  legs    one entry per mirrored pair:
	            t          where it attaches along the spine, 0 = tail tip, 1 = nose
	            upper      hip to knee length
	            lower      knee to ankle length
	            thickness  leg radius at the hip
	            hipAngle   degrees around the body, 0 = spine, 180 = belly
	            splay      how far out the foot rests, as a share of leg length
	            knee       "forward", "back" (bird-style) or "up" (insect-style)
	            stance     how straight the leg stands, 0..1
	            foot       foot length

	The debug panel does not edit these directly. It sends a small params
	table (preset + four sliders) and Def.build turns that into a creature, so
	the server only ever validates five numbers.
]]

local Def = {}

-- Slider ranges. legLength, spineLength and thickness are multipliers.
Def.LIMITS = {
	legPairs = { 1, 4 },
	legLength = { 0.5, 1.8 },
	spineLength = { 0.6, 1.6 },
	thickness = { 0.5, 1.8 },
}

Def.PRESET_ORDER = { "biped", "quadruped", "hexapod" }

Def.PRESETS = {
	-- A long-tailed strider on two bird-like legs.
	biped = {
		label = "Biped",
		legPairs = 1,
		spine = {
			{ -4.6, 3.10, 0.12 },
			{ -3.6, 3.15, 0.22 },
			{ -2.5, 3.25, 0.38 },
			{ -1.4, 3.35, 0.62 },
			{ -0.3, 3.45, 0.80 },
			{ 0.8, 3.65, 0.78 },
			{ 1.6, 4.10, 0.55 },
			{ 2.1, 4.90, 0.36 },
			{ 2.4, 5.80, 0.34 },
			{ 2.9, 6.30, 0.48 },
			{ 3.6, 6.20, 0.30 },
		},
		legZone = { rear = 0.32, front = 0.6, solo = 0.44 },
		leg = { upper = 1.9, lower = 2.2, thickness = 0.34, hipAngle = 115, splay = 0.05, knee = "back", stance = 0.86, foot = 1.0 },
		colors = { body = "#8f9d5e", tail = "#5f6b3c", head = "#a7b06c", leg = "#77844b", foot = "#4c5531", eye = "#f6f1e3", pupil = "#1c1b17" },
	},

	-- A long-necked grazer on four legs.
	quadruped = {
		label = "Quadruped",
		legPairs = 2,
		spine = {
			{ -4.8, 2.60, 0.12 },
			{ -4.0, 2.75, 0.22 },
			{ -3.1, 2.95, 0.42 },
			{ -2.1, 3.10, 0.72 },
			{ -0.9, 3.20, 0.92 },
			{ 0.4, 3.25, 0.92 },
			{ 1.6, 3.40, 0.78 },
			{ 2.4, 4.00, 0.50 },
			{ 2.9, 4.90, 0.42 },
			{ 3.3, 5.80, 0.40 },
			{ 3.9, 6.20, 0.55 },
			{ 4.6, 6.00, 0.34 },
		},
		legZone = { rear = 0.33, front = 0.58, solo = 0.45 },
		leg = { upper = 1.5, lower = 1.6, thickness = 0.36, hipAngle = 120, splay = 0.06, knee = "mixed", stance = 0.88, foot = 0.8 },
		colors = { body = "#c08a5b", tail = "#8a5a3a", head = "#d3a274", leg = "#a8774d", foot = "#5c3c28", eye = "#f6f1e3", pupil = "#1c1b17" },
	},

	-- A low, wide-stanced crawler on six legs.
	hexapod = {
		label = "Hexapod",
		legPairs = 3,
		spine = {
			{ -3.8, 1.70, 0.18 },
			{ -3.0, 1.80, 0.48 },
			{ -2.0, 1.90, 0.66 },
			{ -0.9, 1.95, 0.70 },
			{ 0.2, 2.00, 0.66 },
			{ 1.2, 2.05, 0.55 },
			{ 2.0, 2.15, 0.50 },
			{ 2.6, 2.30, 0.56 },
			{ 3.2, 2.20, 0.32 },
		},
		legZone = { rear = 0.28, front = 0.72, solo = 0.5 },
		leg = { upper = 1.5, lower = 2.1, thickness = 0.2, hipAngle = 95, splay = 0.55, knee = "up", stance = 0.42, foot = 0.5 },
		colors = { body = "#5f7f8f", tail = "#3e5866", head = "#7d9cab", leg = "#4c6977", foot = "#2c3e47", eye = "#f6f1e3", pupil = "#1c1b17" },
	},
}

local function clampNumber(v, range, fallback)
	if type(v) ~= "number" or v ~= v then
		return fallback
	end
	return math.clamp(v, range[1], range[2])
end

function Def.defaultParams(preset: string?)
	local name = preset
	if not name or not Def.PRESETS[name] then
		name = "quadruped"
	end
	return {
		preset = name,
		legPairs = Def.PRESETS[name].legPairs,
		legLength = 1,
		spineLength = 1,
		thickness = 1,
	}
end

-- Accepts anything (it may come from a client) and returns safe params.
function Def.sanitize(params)
	if type(params) ~= "table" then
		return Def.defaultParams()
	end
	local base = Def.defaultParams(if type(params.preset) == "string" then params.preset else nil)
	local L = Def.LIMITS
	return {
		preset = base.preset,
		legPairs = math.floor(clampNumber(params.legPairs, L.legPairs, base.legPairs) + 0.5),
		legLength = clampNumber(params.legLength, L.legLength, 1),
		spineLength = clampNumber(params.spineLength, L.spineLength, 1),
		thickness = clampNumber(params.thickness, L.thickness, 1),
	}
end

function Def.build(params)
	params = Def.sanitize(params)
	local P = Def.PRESETS[params.preset]

	local minX, maxX = math.huge, -math.huge
	for _, n in P.spine do
		minX = math.min(minX, n[1])
		maxX = math.max(maxX, n[1])
	end
	local cx = (minX + maxX) / 2

	local spine = {}
	for i, n in P.spine do
		spine[i] = { x = (n[1] - cx) * params.spineLength, y = n[2], r = n[3] * params.thickness }
	end

	local legs = {}
	local count = params.legPairs
	local zone = P.legZone
	for k = 1, count do
		local t = if count == 1 then zone.solo else zone.rear + (zone.front - zone.rear) * (k - 1) / (count - 1)
		local knee = P.leg.knee
		if knee == "mixed" then
			-- quadruped style: the front pair's elbows point back, the rest forward
			knee = if count > 1 and k == count then "back" else "forward"
		end
		legs[k] = {
			t = t,
			upper = P.leg.upper * params.legLength,
			lower = P.leg.lower * params.legLength,
			thickness = P.leg.thickness * math.sqrt(params.thickness),
			hipAngle = P.leg.hipAngle,
			splay = P.leg.splay,
			knee = knee,
			stance = P.leg.stance,
			foot = P.leg.foot * math.sqrt(params.legLength),
		}
	end

	return {
		name = P.label,
		preset = params.preset,
		params = params,
		spine = spine,
		legs = legs,
		colors = P.colors,
	}
end

local GAITS = { "alternating walk", "trot", "tripod", "ripple" }

function Def.gaitName(legPairs: number): string
	return GAITS[math.clamp(legPairs, 1, #GAITS)]
end

return Def

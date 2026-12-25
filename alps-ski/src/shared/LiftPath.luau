--!strict
-- The gondola: one straight line of pylons, with cabins looping around it.
-- Cabin positions depend only on the shared clock, so every client agrees
-- without any network traffic.

local Config = require(script.Parent.Config)
local Mountain = require(script.Parent.Mountain)

local LiftPath = {}

LiftPath.Base = Vector3.new(420, 0, 4270)
LiftPath.Top = Vector3.new(196, 0, 40)
local flat = (LiftPath.Top - LiftPath.Base).Unit
LiftPath.direction = flat
LiftPath.side = Vector3.new(-flat.Z, 0, flat.X)

local STATION_CABLE = 22
local MIN_PYLON = 46
local HEADROOM = Config.Lift.cabinDrop + 14 -- cable to snow, everywhere between stations
-- How far up the line each pylon stands. They crowd together where the summit rolls over.
local PYLONS = { 0.04, 0.115, 0.24, 0.36, 0.47, 0.58, 0.69, 0.79, 0.88, 0.95, 0.985 }

local points: { Vector3 } = {}
local pylons: { { foot: Vector3, height: number } } = {}

do
	local function ground(p: Vector3): Vector3
		return Vector3.new(p.X, Mountain.height(p.X, p.Z), p.Z)
	end
	local base, top = LiftPath.Base, LiftPath.Top
	local fractions = { 0, table.unpack(PYLONS) }
	table.insert(fractions, 1)
	for i, fraction in fractions do
		local foot = ground(base:Lerp(top, fraction))
		local isStation = i == 1 or i == #fractions
		points[i] = foot + Vector3.new(0, if isStation then STATION_CABLE else MIN_PYLON, 0)
		if not isStation then
			table.insert(pylons, { foot = foot, height = MIN_PYLON })
		end
	end

	-- Highest snow under the full width of both lanes.
	local function snowUnder(p: Vector3): number
		local highest = -math.huge
		for wide = -18, 18, 6 do
			local q = p + LiftPath.side * wide
			highest = math.max(highest, Mountain.height(q.X, q.Z))
		end
		return highest
	end

	-- Raise pylons until every span clears the ridges under it.
	for _ = 1, 40 do
		local clear = true
		for i = 1, #points - 1 do
			for step = 1, 19 do
				local t = step / 20
				local spot = points[i]:Lerp(points[i + 1], t)
				local short = snowUnder(spot) + HEADROOM - spot.Y
				local besideStation = (i == 1 and t < 0.5) or (i == #points - 1 and t > 0.5)
				if short > 0 and not besideStation then
					clear = false
					local lift = Vector3.new(0, short + 1, 0)
					if i > 1 then
						points[i] += lift
					end
					if i < #points - 1 then
						points[i + 1] += lift
					end
				end
			end
		end
		if clear then
			break
		end
	end
	for i, pylon in pylons do
		pylon.height = points[i + 1].Y - pylon.foot.Y
	end
end

local lengths = { 0 }
for i = 2, #points do
	lengths[i] = lengths[i - 1] + (points[i] - points[i - 1]).Magnitude
end

LiftPath.points = points
LiftPath.pylons = pylons
LiftPath.length = lengths[#lengths]

function LiftPath.cableAt(distance: number): Vector3
	local d = math.clamp(distance, 0, LiftPath.length)
	local i = 1
	while i < #points - 1 and d > lengths[i + 1] do
		i += 1
	end
	return points[i]:Lerp(points[i + 1], (d - lengths[i]) / (lengths[i + 1] - lengths[i]))
end

-- Loop position 0..2*length: up one side, down the other.
function LiftPath.loopPosition(cabin: number, now: number): number
	local loop = LiftPath.length * 2
	return (now * Config.Lift.speed + (cabin - 1) / Config.Lift.cabins * loop) % loop
end

-- CFrame of the cabin floor's centre, facing the way it travels.
function LiftPath.cabinCFrame(loopPosition: number): CFrame
	local goingUp = loopPosition < LiftPath.length
	local along = if goingUp then loopPosition else 2 * LiftPath.length - loopPosition
	local lane = if goingUp then 1 else -1
	local position = LiftPath.cableAt(along)
		+ LiftPath.side * (lane * Config.Lift.laneOffset)
		- Vector3.new(0, Config.Lift.cabinDrop, 0)
	return CFrame.lookAt(position, position + LiftPath.direction * lane)
end

return LiftPath

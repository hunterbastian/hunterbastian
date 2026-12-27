--!strict
-- The gondola: one straight line of pylons, with cabins looping around it. They slow
-- down through each station, round the wheel, and speed up again on the line.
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

local DECK = 0.6 -- station deck above the snow
local STATION_CABLE = Config.Lift.cabinDrop + DECK + 0.4 -- cabin floors skim the deck
local PORTAL = 21 -- the cable runs level this far out from each station's wheel
local MIN_PYLON = 46
local HEADROOM = Config.Lift.cabinDrop + 14 -- cable to snow, everywhere between stations
-- How far up the line each pylon stands. They crowd together near the summit.
local PYLONS = { 0.04, 0.115, 0.24, 0.36, 0.47, 0.58, 0.69, 0.79, 0.88, 0.955, 0.972 }

local points: { Vector3 } = {}
local pylons: { { foot: Vector3, height: number } } = {}

do
	local function ground(p: Vector3): Vector3
		return Vector3.new(p.X, Mountain.height(p.X, p.Z), p.Z)
	end
	local base, top = LiftPath.Base, LiftPath.Top
	local portal = PORTAL / (top - base).Magnitude
	local fractions = { 0, portal, table.unpack(PYLONS) }
	table.insert(fractions, 1 - portal)
	table.insert(fractions, 1)
	for i, fraction in fractions do
		local foot = ground(base:Lerp(top, fraction))
		local inStation = i <= 2 or i >= #fractions - 1
		points[i] = foot + Vector3.new(0, if inStation then STATION_CABLE else MIN_PYLON, 0)
		if not inStation then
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
		for i = 2, #points - 2 do
			for step = 1, 19 do
				local t = step / 20
				local spot = points[i]:Lerp(points[i + 1], t)
				local short = snowUnder(spot) + HEADROOM - spot.Y
				local besideStation = (i == 2 and t < 0.5) or (i == #points - 2 and t > 0.5)
				if short > 0 and not besideStation then
					clear = false
					local lift = Vector3.new(0, short + 1, 0)
					if i > 2 then
						points[i] += lift
					end
					if i < #points - 2 then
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
		pylon.height = points[i + 2].Y - pylon.foot.Y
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

-- Motion ---------------------------------------------------------------------
-- Distance round the loop starts at the valley wheel: up one side, round the summit
-- wheel, down the other, round the valley wheel. The two halves are identical, so
-- one speed profile serves both.

local lane = Config.Lift.laneOffset
local TURN = math.pi * lane
local HALF = LiftPath.length + TURN
local SLOW = 22 -- slow distance on the open side of each wheel

local cruise, crawl, accel = Config.Lift.speed, Config.Lift.stationSpeed, Config.Lift.acceleration
local RAMP = (cruise ^ 2 - crawl ^ 2) / (2 * accel)
local rampTime = (cruise - crawl) / accel
local leaveTime = SLOW / crawl
local cruiseTime = (LiftPath.length - 2 * SLOW - 2 * RAMP) / cruise
local HALF_TIME = 2 * leaveTime + 2 * rampTime + cruiseTime + TURN / crawl

LiftPath.halfTime = HALF_TIME
LiftPath.period = HALF_TIME * 2

-- Distance covered in the first `t` seconds of a half loop.
local function travelled(t: number): number
	if t < leaveTime then
		return t * crawl
	end
	t -= leaveTime
	if t < rampTime then
		return SLOW + crawl * t + accel * t * t / 2
	end
	t -= rampTime
	if t < cruiseTime then
		return SLOW + RAMP + cruise * t
	end
	t -= cruiseTime
	if t < rampTime then
		return LiftPath.length - SLOW - RAMP + cruise * t - accel * t * t / 2
	end
	return LiftPath.length - SLOW + crawl * (t - rampTime)
end

local function phase(cabin: number, now: number): number
	return (now + (cabin - 1) / Config.Lift.cabins * LiftPath.period) % LiftPath.period
end

function LiftPath.loopPosition(cabin: number, now: number): number
	local t = phase(cabin, now)
	return if t < HALF_TIME then travelled(t) else HALF + travelled(t - HALF_TIME)
end

-- CFrame of the cabin floor's centre, facing the way it travels.
function LiftPath.cabinCFrame(loopPosition: number): CFrame
	local returning = loopPosition >= HALF
	local along = if returning then loopPosition - HALF else loopPosition
	-- Which way "out of this half's first station" points, and the lane it uses.
	local sign = if returning then -1 else 1
	local out, across = LiftPath.direction * sign, LiftPath.side * sign
	local position, heading
	if along <= LiftPath.length then
		position = LiftPath.cableAt(if returning then LiftPath.length - along else along) + across * lane
		heading = out
	else
		local angle = (along - LiftPath.length) / lane
		position = LiftPath.cableAt(if returning then 0 else LiftPath.length)
			+ (across * math.cos(angle) + out * math.sin(angle)) * lane
		heading = out * math.cos(angle) - across * math.sin(angle)
	end
	position -= Vector3.new(0, Config.Lift.cabinDrop, 0)
	return CFrame.lookAt(position, position + heading)
end

-- How far a cabin's doors stand open, 0..1. They face outward, away from the wheel.
function LiftPath.doors(loopPosition: number): number
	local along = loopPosition % HALF
	local fromStation = if along < HALF / 2 then along else LiftPath.length - along
	return math.clamp((18 - fromStation) / 5, 0, 1)
end

-- Getting on and off -----------------------------------------------------------
-- Both happen at the same place: just after a cabin has come round the wheel.

export type Station = "valley" | "summit"

local GATE = 2 -- studs past the wheel where the hop begins
local SEATS = { 0, -2.4, 2.4 }

-- The next cabin through a station's gate after `now`, and the moment it gets there.
function LiftPath.nextCabin(station: Station, now: number): (number, number)
	local gate = GATE / crawl + (if station == "summit" then HALF_TIME else 0)
	local best, wait = 1, math.huge
	for cabin = 1, Config.Lift.cabins do
		local left = (gate - phase(cabin, now)) % LiftPath.period
		if left < wait then
			best, wait = cabin, left
		end
	end
	return best, now + wait
end

-- Where skiers stand to get on or off: on the deck beside the gate, facing out.
function LiftPath.platform(station: Station): CFrame
	local valley = station == "valley"
	local out = if valley then LiftPath.direction else -LiftPath.direction
	local across = if valley then LiftPath.side else -LiftPath.side
	local centre = if valley then points[1] else points[#points]
	local spot = centre - Vector3.new(0, STATION_CABLE - DECK, 0) + out * (GATE + 3) + across * 20
	return CFrame.lookAt(spot, spot + out)
end

-- Where a rider's feet go. Spread by user id so friends stand side by side.
function LiftPath.seat(cabin: number, now: number, userId: number): CFrame
	return LiftPath.cabinCFrame(LiftPath.loopPosition(cabin, now))
		* CFrame.new(SEATS[userId % #SEATS + 1], 0.2, 0.3)
end

return LiftPath

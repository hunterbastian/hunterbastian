--!strict
-- Every number you are likely to tune lives here.
--
-- Scale: 1 stud is about 0.28 m, which makes 1 stud/s almost exactly 1 km/h.
-- The HUD relies on that, so speeds in this file read as km/h.

local Config = {}

export type RunId = "blue" | "red" | "black"

export type Run = {
	id: RunId,
	name: string,
	grade: string,
	color: Color3,
	halfWidth: number,
	gateHalfWidth: number,
	gateSpacing: number,
	-- Target times in seconds.
	gold: number,
	silver: number,
	bronze: number,
}

Config.GameName = "FIRN"
Config.SummitAltitude = 3214 -- metres shown on the HUD at the summit station

Config.Map = {
	minX = -1024,
	maxX = 1024,
	minZ = -384,
	maxZ = 4736,
}

Config.StartZ = 200
Config.FinishZ = 4080
Config.FinishHalfWidth = 70
Config.MissedGatePenalty = 3
Config.TreeLine = 960
Config.MaxTrees = 1400

Config.Physics = {
	gravity = 60,
	maxSpeed = 175,
	dragStanding = 0.0024,
	dragTucked = 0.0012,
	pushAccel = 26,
	pushMaxSpeed = 24,
	brakeDecel = 44,
	turnRateSlow = 2.6,
	turnRateFast = 1.15,
	airSpinRate = 4.2,
	jumpSpeed = 27,
	contactGap = 1.1, -- how far the legs can extend before you are airborne
	hardLanding = 62,
	crashObstacleSpeed = 30,
	crashTime = 1.7,
	surfaces = {
		groomed = { friction = 0.04, grip = 5.5, carve = 0.88 },
		powder = { friction = 0.1, grip = 4, carve = 0.72 },
		ice = { friction = 0.015, grip = 1.7, carve = 0.92 },
		rock = { friction = 0.9, grip = 6, carve = 0.2 },
	},
}

Config.Lift = {
	speed = 100,
	stationSpeed = 12, -- slow enough to step on and off
	acceleration = 25,
	cabins = 24,
	laneOffset = 11,
	cabinDrop = 13, -- cabin floor below the cable
}

Config.Palette = {
	bone = Color3.fromRGB(244, 242, 236),
	mist = Color3.fromRGB(176, 188, 199),
	ink = Color3.fromRGB(22, 28, 35),
	dusk = Color3.fromRGB(255, 122, 61),
	gold = Color3.fromRGB(226, 184, 92),
	silver = Color3.fromRGB(196, 206, 214),
	bronze = Color3.fromRGB(190, 128, 88),
}

Config.Runs = {
	{
		id = "blue",
		name = "Edelweiss",
		grade = "Blue",
		color = Color3.fromRGB(46, 116, 196),
		halfWidth = 60,
		gateHalfWidth = 19,
		gateSpacing = 270,
		gold = 54,
		silver = 62,
		bronze = 80,
	},
	{
		id = "red",
		name = "Murmeltier",
		grade = "Red",
		color = Color3.fromRGB(205, 52, 48),
		halfWidth = 50,
		gateHalfWidth = 16,
		gateSpacing = 235,
		gold = 50,
		silver = 58,
		bronze = 75,
	},
	{
		id = "black",
		name = "Nordwand",
		grade = "Black",
		color = Color3.fromRGB(28, 30, 34),
		halfWidth = 42,
		gateHalfWidth = 14,
		gateSpacing = 205,
		gold = 59,
		silver = 67,
		bronze = 85,
	},
} :: { Run }

function Config.getRun(id: string): Run?
	for _, run in Config.Runs do
		if run.id == id then
			return run
		end
	end
	return nil
end

function Config.altitude(y: number): number
	return Config.SummitAltitude + (y - 1400)
end

return Config

--!strict
-- Every tunable number for Edelvale lives here.
-- Studs are Roblox units; +Z is south (trailhead), -Z is north (lake).

local WorldConfig = {
	Name = "Edelvale",
	Seed = 7319,

	-- Terrain grid
	VoxelSize = 4,
	HalfSize = 640, -- the world spans -640..640 on X and Z
	ChunkColumns = 32, -- columns per WriteVoxels call (32 * 4 = 128 studs)

	WaterLevel = 28, -- keep this a multiple of VoxelSize; the lake freezes over at this height
	SnowLine = 150, -- above this the mountains are deep snow and glacier ice

	-- Landmarks
	SpawnZ = 438,
	TrailStartZ = 452,
	TrailEndZ = -200, -- the trail ends at the cabin's front door
	LakeZ = -385,
	LakeRadius = 118,

	-- Gameplay
	EdelweissCount = 24,
	DayLengthMinutes = 18, -- minutes per 24 in-game hours at daytime pace (nights run 2x, so a full cycle is ~13 min)
	StartClockTime = 14.5,
	RespawnDelay = 3,
	WalkSpeed = 16,
	RunSpeed = 26, -- fallback; each rank sets its own run speed in Levels

	-- Progression (ranks and the XP curve live in Levels)
	Xp = {
		Edelweiss = 60,
		Discovery = 80,
		Trailhead = 25,
		Perch = 150,
		Chanterelle = 15,
		Gentian = 20,
	},
	ForageRespawnSeconds = 90, -- per player
	ChanterelleCount = 28,
	GentianCount = 28,
	StudioXpMultiplier = 1, -- set to 10 to race to Adept while testing in Studio (ignored in live games)
}

return WorldConfig

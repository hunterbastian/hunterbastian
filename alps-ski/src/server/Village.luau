--!strict
-- The valley village, the summit station, and the gondola's pylons and cable.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Mountain = require(Shared.Mountain)
local LiftPath = require(Shared.LiftPath)
local Rng = require(Shared.Rng)
local Build = require(script.Parent.Build)

local Village = {}

local PALETTE = Config.Palette
local SNOW = Color3.fromRGB(244, 248, 252)
local STONE = Color3.fromRGB(146, 146, 148)
local PLASTER = Color3.fromRGB(232, 226, 214)
local STEEL = Color3.fromRGB(92, 100, 108)
local GLOW = Color3.fromRGB(255, 205, 138)
local TIMBERS = {
	Color3.fromRGB(112, 78, 54),
	Color3.fromRGB(92, 64, 46),
	Color3.fromRGB(134, 98, 68),
	Color3.fromRGB(74, 58, 48),
}
local WOOD = { Material = Enum.Material.WoodPlanks }
local GLASS = { Material = Enum.Material.Glass, Transparency = 0.45 }
local GHOST = { CanCollide = false, CanQuery = false, CanTouch = false }

-- Two sloping slabs meeting at a ridge that runs along the base's Z axis.
local function gableRoof(
	parent: Instance,
	base: CFrame,
	width: number,
	depth: number,
	rise: number,
	color: Color3
)
	local slope = math.atan2(rise, width / 2)
	local length = (width / 2) / math.cos(slope)
	for side = -1, 1, 2 do
		local tilt = base * CFrame.new(side * width / 4, rise / 2, 0) * CFrame.Angles(0, 0, -side * slope)
		Build.part(parent, Vector3.new(length + 0.6, 0.8, depth), tilt, color, WOOD)
		Build.part(
			parent,
			Vector3.new(length + 0.9, 1.5, depth - 0.8),
			tilt * CFrame.new(0, 1.05, 0),
			SNOW,
			{ Material = Enum.Material.Snow }
		)
	end
end

-- Triangular wall that fills the end of a gable.
local function gableEnd(
	parent: Instance,
	base: CFrame,
	width: number,
	rise: number,
	depth: number,
	color: Color3
)
	for side = -1, 1, 2 do
		local turn = CFrame.Angles(0, -side * math.pi / 2, 0)
		Build.shape(
			"WedgePart",
			parent,
			Vector3.new(depth, rise, width / 2),
			base * CFrame.new(side * width / 4, rise / 2, 0) * turn,
			color,
			WOOD
		)
	end
end

local function window(parent: Instance, cframe: CFrame, size: Vector3)
	Build.part(parent, size + Vector3.new(0.7, 0.7, -0.1), cframe, PLASTER, GHOST)
	Build.part(parent, size, cframe * CFrame.new(0, 0, -0.1), GLOW, {
		Material = Enum.Material.Neon,
		CanCollide = false,
	})
end

-- Front door faces the base's -Z.
local function chalet(parent: Instance, base: CFrame, width: number, depth: number, timber: Color3)
	local model = Build.model(parent, "Chalet")
	Build.part(model, Vector3.new(width, 12, depth), base * CFrame.new(0, 4, 0), PLASTER)
	Build.part(model, Vector3.new(width + 1, 3, depth + 1), base * CFrame.new(0, 0.5, 0), STONE, {
		Material = Enum.Material.Cobblestone,
	})
	Build.part(model, Vector3.new(width + 0.6, 9, depth + 0.6), base * CFrame.new(0, 14.5, 0), timber, WOOD)

	local rise = width * 0.3
	gableEnd(model, base * CFrame.new(0, 19, 0), width + 0.6, rise, depth + 0.6, timber)
	gableRoof(model, base * CFrame.new(0, 18.2, 0), width + 9, depth + 9, (width + 9) * 0.3, timber)

	-- Balcony across the front.
	local front = -depth / 2
	Build.part(model, Vector3.new(width + 2, 0.6, 4), base * CFrame.new(0, 10.4, front - 2), timber, WOOD)
	Build.part(model, Vector3.new(width + 2, 2.4, 0.4), base * CFrame.new(0, 11.9, front - 3.8), timber, WOOD)

	Build.part(model, Vector3.new(4, 7, 0.4), base * CFrame.new(0, 5, front - 0.2), timber, WOOD)
	for side = -1, 1, 2 do
		window(model, base * CFrame.new(side * width * 0.31, 6, front - 0.15), Vector3.new(3.4, 3.4, 0.4))
		window(model, base * CFrame.new(side * width * 0.24, 15, front - 0.45), Vector3.new(3.4, 4, 0.4))
	end
	window(model, base * CFrame.new(0, 21, front - 0.45), Vector3.new(2.6, 2.6, 0.4))

	local chimney = base * CFrame.new(width * 0.22, 18 + rise, depth * 0.2)
	Build.part(model, Vector3.new(3, 9, 3), chimney, STONE, { Material = Enum.Material.Cobblestone })
	Build.part(model, Vector3.new(3.6, 0.9, 3.6), chimney * CFrame.new(0, 4.8, 0), SNOW)
end

local function church(parent: Instance, base: CFrame)
	local model = Build.model(parent, "Church")
	Build.part(model, Vector3.new(26, 22, 46), base * CFrame.new(0, 9, 0), PLASTER)
	gableEnd(model, base * CFrame.new(0, 20, 0), 26, 13, 46, PLASTER)
	gableRoof(model, base * CFrame.new(0, 19, 0), 32, 50, 16, TIMBERS[4])
	local tower = base * CFrame.new(0, 0, -29)
	Build.part(model, Vector3.new(14, 48, 14), tower * CFrame.new(0, 22, 0), PLASTER)
	Build.pyramid(model, 17, 34, tower * CFrame.new(0, 46, 0), Color3.fromRGB(96, 60, 54))
	Build.part(model, Vector3.new(0.6, 6, 0.6), tower * CFrame.new(0, 82, 0), PALETTE.gold)
	Build.part(model, Vector3.new(3, 0.6, 0.6), tower * CFrame.new(0, 83, 0), PALETTE.gold)
	Build.part(model, Vector3.new(5, 9, 0.4), tower * CFrame.new(0, 4.5, -7.1), TIMBERS[2], WOOD)
	window(model, tower * CFrame.new(0, 36, -7.1), Vector3.new(4, 6, 0.4))
	for i = -1, 1 do
		for side = -1, 1, 2 do
			local wall = base * CFrame.new(side * 13.1, 11, i * 13) * CFrame.Angles(0, -side * math.pi / 2, 0)
			window(model, wall, Vector3.new(3, 9, 0.4))
		end
	end
end

local function lamp(parent: Instance, position: Vector3)
	local base = CFrame.new(position)
	Build.part(parent, Vector3.new(0.5, 11, 0.5), base * CFrame.new(0, 5, 0), STEEL, GHOST)
	local bulb = Build.part(parent, Vector3.new(1.5, 1.8, 1.5), base * CFrame.new(0, 11, 0), GLOW, {
		Material = Enum.Material.Neon,
		CanCollide = false,
	})
	local light = Instance.new("PointLight")
	light.Color = GLOW
	light.Range = 26
	light.Brightness = 0.8
	light.Parent = bulb
end

-- Open-ended hall over the end of the cable. Cabins come round the wheel to a deck that
-- is level with their floors. `townSide` is the side people arrive from, -1 or 1.
local function station(
	parent: Instance,
	name: string,
	foot: Vector3,
	outward: Vector3,
	townSide: number,
	action: string
)
	local model = Build.model(parent, name)
	local base = CFrame.lookAt(foot, foot + outward)
	Build.part(
		model,
		Vector3.new(58, 3, 48),
		base * CFrame.new(0, -0.9, 0),
		STONE,
		{ Material = Enum.Material.Concrete }
	)
	for x = -1, 1, 2 do
		for z = -1, 1, 2 do
			Build.part(model, Vector3.new(2.4, 24, 2.4), base * CFrame.new(x * 26, 12, z * 21), STEEL)
		end
	end
	gableRoof(model, base * CFrame.new(0, 23, 0), 64, 54, 9, TIMBERS[2])
	-- Bullwheel under the roof, at the height of the cable, and the beam the cable leaves over.
	Build.part(
		model,
		Vector3.new(1.2, Config.Lift.laneOffset * 2, Config.Lift.laneOffset * 2),
		base * CFrame.new(0, 14.9, 0) * CFrame.Angles(0, 0, math.pi / 2),
		STEEL,
		{
			Shape = Enum.PartType.Cylinder,
			CanCollide = false,
		}
	)
	Build.part(model, Vector3.new(50, 1.4, 1.4), base * CFrame.new(0, 15.6, -21), STEEL, GHOST)
	-- Glass side walls.
	for x = -1, 1, 2 do
		Build.part(model, Vector3.new(0.5, 11, 40), base * CFrame.new(x * 26, 6, 0), PALETTE.mist, GLASS)
	end

	for _, face in
		{
			base * CFrame.new(0, 20, -21.8),
			base * CFrame.new(townSide * 27.4, 17, 0) * CFrame.Angles(0, -townSide * math.pi / 2, 0),
		}
	do
		Build.sign(
			Build.part(model, Vector3.new(26, 5, 0.6), face, PALETTE.ink, GHOST),
			"GONDOLA",
			PALETTE.bone
		)
	end

	local kiosk = Build.part(
		model,
		Vector3.new(4, 6, 1.2),
		base * CFrame.new(-20, 3.6, 16),
		PALETTE.dusk,
		{ Name = "Boarding" }
	)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Board"
	prompt.ActionText = action
	prompt.ObjectText = "Gondola"
	prompt.MaxActivationDistance = 46
	prompt.RequiresLineOfSight = false
	prompt.HoldDuration = 0
	prompt.Parent = kiosk
end

local function gondola(world: Instance)
	local folder = Build.folder(world, "Gondola")
	for _, pylon in LiftPath.pylons do
		local foot, top = pylon.foot, pylon.height
		local base = CFrame.lookAt(foot, foot + LiftPath.direction)
		Build.part(folder, Vector3.new(4, top + 10, 4), base * CFrame.new(0, top / 2 - 5, 0), STEEL)
		Build.part(
			folder,
			Vector3.new(Config.Lift.laneOffset * 2 + 4, 1.6, 3),
			base * CFrame.new(0, top + 0.9, 0),
			STEEL,
			GHOST
		)
	end
	for lane = -1, 1, 2 do
		local offset = LiftPath.side * (lane * Config.Lift.laneOffset)
		for i = 1, #LiftPath.points - 1 do
			local a, b = LiftPath.points[i] + offset, LiftPath.points[i + 1] + offset
			Build.part(
				folder,
				Vector3.new(0.35, 0.35, (b - a).Magnitude),
				CFrame.lookAt((a + b) / 2, b),
				Color3.fromRGB(40, 44, 50),
				GHOST
			)
		end
	end

	local function foot(point: Vector3): Vector3
		return Vector3.new(point.X, Mountain.height(point.X, point.Z), point.Z)
	end
	local bottom, top = foot(LiftPath.Base), foot(LiftPath.Top)
	station(folder, "ValleyStation", bottom, LiftPath.direction, -1, "Ride to the summit")
	station(folder, "SummitStation", top, -LiftPath.direction, 1, "Ride to the village")
end

local function records(parent: Instance, base: CFrame)
	local board = Build.model(parent, "Leaderboards")
	for index, run in Config.Runs do
		local panel = base * CFrame.new((2 - index) * 22, 0, 0)
		for side = -1, 1, 2 do
			Build.part(board, Vector3.new(0.8, 20, 0.8), panel * CFrame.new(side * 9, 8, 0.3), STEEL)
		end
		local face = Build.part(board, Vector3.new(19, 13, 0.8), panel * CFrame.new(0, 11, 0), PALETTE.ink, {
			Name = run.id,
		})
		local label = Build.sign(face, string.upper(run.name), PALETTE.bone)
		label.Name = "Title"
		label.Size = UDim2.fromScale(1, 0.24)
		local list = label:Clone()
		list.Name = "List"
		list.Position = UDim2.fromScale(0.06, 0.26)
		list.Size = UDim2.fromScale(0.88, 0.7)
		list.Font = Enum.Font.BuilderSansMedium
		list.TextXAlignment = Enum.TextXAlignment.Left
		list.TextYAlignment = Enum.TextYAlignment.Top
		list.TextColor3 = PALETTE.mist
		list.TextScaled = false
		list.TextSize = 56
		list.Text = "No times yet"
		list.Parent = label.Parent
		Build.part(board, Vector3.new(19, 0.5, 1), panel * CFrame.new(0, 14.2, -0.1), run.color, GHOST)
	end
end

local function summit(world: Instance)
	local model = Build.folder(world, "Summit")
	local ground = Mountain.height(0, 60)

	-- Gipfelkreuz: every Alpine summit has its cross.
	local cross = CFrame.new(-72, ground, 40) * CFrame.Angles(0, 0.35, 0)
	Build.part(
		model,
		Vector3.new(9, 4, 9),
		cross * CFrame.new(0, 1, 0),
		STONE,
		{ Material = Enum.Material.Rock }
	)
	Build.part(model, Vector3.new(1.5, 24, 1.5), cross * CFrame.new(0, 13, 0), TIMBERS[3], WOOD)
	Build.part(model, Vector3.new(11, 1.5, 1.5), cross * CFrame.new(0, 18.5, 0), TIMBERS[3], WOOD)

	records(model, CFrame.lookAt(Vector3.new(0, ground, 14), Vector3.new(0, ground, 60)))

	-- Signpost pointing at each start.
	local post = Vector3.new(30, Mountain.height(30, 150), 150)
	Build.part(model, Vector3.new(0.9, 15, 0.9), CFrame.new(post + Vector3.new(0, 6.5, 0)), TIMBERS[2], WOOD)
	for index, run in Config.Runs do
		local target = Vector3.new(Mountain.center(run.id, Config.StartZ), 0, Config.StartZ)
		local flat = Vector3.new(target.X - post.X, 0, target.Z - post.Z).Unit
		local at = post + Vector3.new(0, 13.6 - index * 2.3, 0)
		-- The arm runs along +X; its readable side faces the plateau.
		local arm = CFrame.fromMatrix(at + flat * 4.5, flat, Vector3.yAxis)
		local plank = Build.part(model, Vector3.new(9.5, 1.9, 0.4), arm, run.color, GHOST)
		Build.sign(plank, run.name, PALETTE.bone)
		Build.sign(plank, run.name, PALETTE.bone, Enum.NormalId.Back)
	end

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "SummitSpawn"
	spawn.Anchored = true
	spawn.CanCollide = false
	spawn.CanQuery = false
	spawn.Transparency = 1
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Size = Vector3.new(60, 1, 10)
	local edge = Vector3.new(0, Mountain.height(0, 122) + 0.6, 122)
	spawn.CFrame = CFrame.lookAt(edge, edge + Vector3.zAxis)
	spawn.Parent = model
end

function Village.build(world: Instance)
	local folder = Build.folder(world, "Village")
	local random = Rng.new(88)
	local function place(x: number, z: number, toward: Vector3): CFrame
		local position = Vector3.new(x, Mountain.height(x, z), z)
		return CFrame.lookAt(position, Vector3.new(toward.X, position.Y, toward.Z))
	end

	local square = Vector3.new(-40, 0, 4330)
	-- Two loose streets round the square, all looking toward the finish area.
	local plots = {
		{ -330, 4390 },
		{ -262, 4420 },
		{ -196, 4400 },
		{ -128, 4432 },
		{ 60, 4430 },
		{ 128, 4405 },
		{ 196, 4432 },
		{ 264, 4408 },
		{ -300, 4500 },
		{ -226, 4512 },
		{ -150, 4522 },
		{ 96, 4520 },
		{ 170, 4516 },
		{ 246, 4506 },
		{ 322, 4480 },
		{ -400, 4440 },
	}
	for index, plot in plots do
		local width, depth = random(24, 34), random(24, 32)
		local toward = Vector3.new(plot[1] * 0.75 + square.X * 0.25, 0, 4200)
		chalet(folder, place(plot[1], plot[2], toward), width, depth, TIMBERS[index % #TIMBERS + 1])
	end
	church(folder, place(-34, 4500, Vector3.new(-34, 0, 4200)))
	for x = -300, 300, 75 do
		lamp(folder, Vector3.new(x, Mountain.height(x, 4350), 4350))
	end

	summit(world)
	gondola(world)

	-- Unseen walls keep everyone on the map.
	local bounds = Build.folder(world, "Bounds")
	local map = Config.Map
	local midX, midZ = (map.minX + map.maxX) / 2, (map.minZ + map.maxZ) / 2
	local spanX, spanZ = map.maxX - map.minX, map.maxZ - map.minZ
	local hidden = { Transparency = 1, CastShadow = false }
	for segment = 0, 2 do
		local z = map.minZ + spanZ * (segment + 0.5) / 3
		for side = -1, 1, 2 do
			local x = midX + side * (spanX / 2 - 12)
			Build.part(bounds, Vector3.new(4, 2040, spanZ / 3), CFrame.new(x, 900, z), STONE, hidden)
		end
	end
	for side = -1, 1, 2 do
		local z = midZ + side * (spanZ / 2 - 12)
		Build.part(bounds, Vector3.new(spanX, 2040, 4), CFrame.new(midX, 900, z), STONE, hidden)
	end
end

return Village

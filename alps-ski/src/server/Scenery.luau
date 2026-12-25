--!strict
-- Trees, piste markers, gates, and the start and finish arches.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Mountain = require(Shared.Mountain)
local LiftPath = require(Shared.LiftPath)
local Rng = require(Shared.Rng)
local Build = require(script.Parent.Build)

local Scenery = {}

local PALETTE = Config.Palette
local BARK = Color3.fromRGB(78, 62, 52)
local STEEL = Color3.fromRGB(120, 128, 136)
local GHOST = { CanCollide = false, CanQuery = false, CanTouch = false }

local function onGround(x: number, z: number): Vector3
	return Vector3.new(x, Mountain.height(x, z), z)
end

-- CFrame on the snow at a piste point, looking back up at arriving skiers.
local function facingUphill(x: number, z: number): CFrame
	local position = onGround(x, z)
	return CFrame.lookAt(position, position - Vector3.zAxis)
end

local function liftDistance(x: number, z: number): number
	local offset = Vector3.new(x, 0, z) - LiftPath.Base
	return math.abs(offset:Dot(LiftPath.side))
end

-- Exposed so the tests can check no tree stands on a piste or under the lift.
function Scenery.treeSpots(): { { x: number, z: number, scale: number, shade: number } }
	local random = Rng.new(20714)
	local spots = {}
	local cell = 46
	for z = 700, 4640, cell do
		for x = Config.Map.minX + 40, Config.Map.maxX - 40, cell do
			local tx = x + random(-19, 19)
			local tz = z + random(-19, 19)
			local roll, scale, shade = random(), random(0.75, 1.35), random()
			local y = Mountain.height(tx, tz)
			local density = 0.52 + 0.75 * math.noise(tx / 260, tz / 260, 7.7)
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
				table.insert(spots, { x = tx, z = tz, scale = scale, shade = shade })
			end
		end
	end
	-- Thin evenly to the cap instead of cutting off one end of the mountain.
	local kept = {}
	local step = math.max(1, #spots / Config.MaxTrees)
	local index = 1
	while index <= #spots do
		table.insert(kept, spots[index // 1])
		index += step
	end
	return kept
end

local function trees(parent: Instance)
	local folder = Build.folder(parent, "Trees")
	for _, spot in Scenery.treeSpots() do
		local tree = Build.model(folder, "Spruce")
		local s = spot.scale
		local base = CFrame.new(onGround(spot.x, spot.z)) * CFrame.Angles(0, spot.shade * 6, 0)
		local green = Color3.fromRGB(38, 62, 58):Lerp(Color3.fromRGB(64, 88, 74), spot.shade)
		local frosted = green:Lerp(Color3.fromRGB(226, 234, 240), 0.55)
		-- The trunk is taller than it looks, so skiers hit it cleanly at any height.
		Build.part(
			tree,
			Vector3.new(2 * s, 16 * s, 2 * s),
			base * CFrame.new(0, 5 * s, 0),
			BARK,
			{ Name = "Trunk" }
		)
		Build.pyramid(tree, 15 * s, 15 * s, base * CFrame.new(0, 4 * s, 0), green, GHOST)
		Build.pyramid(
			tree,
			11 * s,
			15 * s,
			base * CFrame.new(0, 12 * s, 0) * CFrame.Angles(0, 0.7, 0),
			frosted,
			GHOST
		)
	end
end

local function markers(parent: Instance, run: Config.Run)
	local folder = Build.folder(parent, "Markers")
	for z = Config.StartZ + 80, Config.FinishZ - 40, 80 do
		local center = Mountain.center(run.id, z)
		local half = Mountain.pisteHalfWidth(run.id, z) + 3
		for side = -1, 1, 2 do
			local base = CFrame.new(onGround(center + side * half, z))
			Build.part(folder, Vector3.new(0.5, 8, 0.5), base * CFrame.new(0, 3, 0), run.color, GHOST)
			-- As on real European pistes, the skier's right-hand poles have orange tops.
			local tip = if side == -1 then PALETTE.dusk else run.color
			Build.part(folder, Vector3.new(0.7, 1.8, 0.7), base * CFrame.new(0, 7.6, 0), tip, GHOST)
		end
	end
end

local function gates(parent: Instance, run: Config.Run)
	local folder = Build.folder(parent, "Gates")
	for index, gate in Mountain.gates(run.id) do
		local color = if index % 2 == 1 then run.color else PALETTE.dusk
		local model = Build.model(folder, "Gate" .. index)
		for side = -1, 1, 2 do
			local base = facingUphill(gate.x + side * gate.halfWidth, gate.z)
			Build.part(model, Vector3.new(0.4, 9, 0.4), base * CFrame.new(-1.6, 4, 0), PALETTE.bone, GHOST)
			Build.part(model, Vector3.new(0.4, 9, 0.4), base * CFrame.new(1.6, 4, 0), PALETTE.bone, GHOST)
			Build.part(model, Vector3.new(3.4, 3.6, 0.15), base * CFrame.new(0, 6.4, 0), color, GHOST)
		end
	end
end

local function arch(
	parent: Instance,
	name: string,
	text: string,
	x: number,
	z: number,
	half: number,
	color: Color3
)
	local model = Build.model(parent, name)
	local base = facingUphill(x, z)
	local ground = base.Position.Y
	for side = -1, 1, 2 do
		local foot = onGround(x + side * half, z)
		local top = ground + 23
		local height = top - foot.Y + 4
		Build.part(model, Vector3.new(1.6, height, 1.6), CFrame.new(foot.X, top - height / 2, z), STEEL)
	end
	local banner =
		Build.part(model, Vector3.new(half * 2 + 1.6, 6, 0.8), base * CFrame.new(0, 21, 0), color, {
			Name = "Banner",
			CanCollide = false,
		})
	Build.sign(banner, text, PALETTE.bone)
	Build.sign(banner, text, PALETTE.bone, Enum.NormalId.Back)
end

local function kickers(parent: Instance, run: Config.Run)
	-- Blue-dyed lines mark each take-off, the way park crews paint them.
	local folder = Build.folder(parent, "Kickers")
	for _, kicker in Mountain.kickers(run.id) do
		local lipZ = kicker.z - 2
		local x = Mountain.center(run.id, lipZ) + kicker.side * run.halfWidth
		local lip = onGround(x, lipZ)
		local back = onGround(x, lipZ - 6)
		Build.part(
			folder,
			Vector3.new(24, 0.3, 1),
			CFrame.lookAt(lip, back) * CFrame.new(0, 0.1, 0),
			Color3.fromRGB(70, 140, 210),
			GHOST
		)
	end
end

function Scenery.build(world: Instance)
	trees(world)
	local pistes = Build.folder(world, "Pistes")
	for _, run in Config.Runs do
		local folder = Build.folder(pistes, run.name)
		markers(folder, run)
		gates(folder, run)
		kickers(folder, run)
		local startX = Mountain.center(run.id, Config.StartZ)
		arch(folder, "Start", string.upper(run.name), startX, Config.StartZ, 30, run.color)
		local finishX = Mountain.center(run.id, Config.FinishZ)
		arch(folder, "Finish", "ZIEL  ·  FINISH", finishX, Config.FinishZ, Config.FinishHalfWidth, run.color)
	end
end

return Scenery

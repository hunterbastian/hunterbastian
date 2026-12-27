--!strict
-- Tree trunks, piste markers, gates, and the start and finish arches.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Forest = require(Shared.Forest)
local Mountain = require(Shared.Mountain)
local Build = require(Shared.Build)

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

local function trunks(parent: Instance)
	local folder = Build.folder(parent, "Trees")
	for _, spot in Forest.spots() do
		local s = spot.scale
		-- Taller than it looks, so skiers hit it cleanly at any height. Each client
		-- adds the branches; see src/client/Trees.luau.
		Build.part(
			folder,
			Vector3.new(1.7 * s, 16 * s, 1.7 * s),
			CFrame.new(spot.x, spot.y + 5 * s, spot.z) * CFrame.Angles(0, spot.shade * 6, 0),
			BARK,
			{ Name = "Trunk" }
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
	trunks(world)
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

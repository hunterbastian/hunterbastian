--!strict
-- Draws the cabins. Their positions come from the shared clock (see LiftPath).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local LiftPath = require(Shared.LiftPath)

local Gondola = {}

local parts: { BasePart } = {}
local offsets: { CFrame } = {}
local owners: { number } = {}
local frames: { CFrame } = {}

local function add(
	parent: Instance,
	cabin: number,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	glass: boolean?
)
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = size
	part.Color = color
	part.Material = if glass then Enum.Material.Glass else Enum.Material.SmoothPlastic
	part.Transparency = if glass then 0.7 else 0
	part.Parent = parent
	table.insert(parts, part)
	table.insert(offsets, offset)
	table.insert(owners, cabin)
	table.insert(frames, CFrame.identity)
end

function Gondola.create(parent: Instance?)
	local folder = Instance.new("Folder")
	folder.Name = "Cabins"
	local bone, ink = Config.Palette.bone, Config.Palette.ink
	local drop = Config.Lift.cabinDrop
	for cabin = 1, Config.Lift.cabins do
		local accent = Config.Runs[(cabin - 1) % #Config.Runs + 1].color
		add(folder, cabin, Vector3.new(8, 0.5, 9.5), CFrame.new(0, -0.05, 0), ink)
		add(folder, cabin, Vector3.new(8, 2.2, 9.5), CFrame.new(0, 1.2, 0) * CFrame.new(0, -0.1, 0), accent)
		add(folder, cabin, Vector3.new(7.8, 5.2, 9.3), CFrame.new(0, 4.8, 0), Config.Palette.mist, true)
		add(folder, cabin, Vector3.new(8.4, 0.7, 9.9), CFrame.new(0, 7.7, 0), bone)
		for x = -1, 1, 2 do
			for z = -1, 1, 2 do
				add(folder, cabin, Vector3.new(0.35, 5.4, 0.35), CFrame.new(x * 3.85, 4.8, z * 4.6), ink)
			end
		end
		add(folder, cabin, Vector3.new(0.5, drop - 8, 0.8), CFrame.new(0, 8 + (drop - 8) / 2, 0), ink)
		add(folder, cabin, Vector3.new(0.9, 0.9, 3.4), CFrame.new(0, drop, 0), ink)
	end
	folder.Parent = parent or Workspace
end

function Gondola.update()
	local now = Workspace:GetServerTimeNow()
	local cabinFrames = table.create(Config.Lift.cabins)
	for cabin = 1, Config.Lift.cabins do
		cabinFrames[cabin] = LiftPath.cabinCFrame(LiftPath.loopPosition(cabin, now))
	end
	for index, offset in offsets do
		frames[index] = cabinFrames[owners[index]] * offset
	end
	Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- The next cabin to come round into the valley station, and how long until it does.
function Gondola.nextCabin(now: number): (number, number)
	local loop = LiftPath.length * 2
	local best, wait = 1, math.huge
	for cabin = 1, Config.Lift.cabins do
		local remaining = (loop - LiftPath.loopPosition(cabin, now)) / Config.Lift.speed
		if remaining < wait then
			best, wait = cabin, remaining
		end
	end
	return best, wait
end

return Gondola

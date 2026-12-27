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
local slides: { number } = {} -- which way a part slides as the doors open: -1, 0 or 1

local function add(
	parent: Instance,
	cabin: number,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	glass: boolean?,
	slide: number?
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
	table.insert(slides, slide or 0)
end

function Gondola.create(parent: Instance?)
	local folder = Instance.new("Folder")
	folder.Name = "Cabins"
	local bone, ink, mist = Config.Palette.bone, Config.Palette.ink, Config.Palette.mist
	local drop = Config.Lift.cabinDrop
	for cabin = 1, Config.Lift.cabins do
		local accent = Config.Runs[(cabin - 1) % #Config.Runs + 1].color
		add(folder, cabin, Vector3.new(8, 0.5, 9.5), CFrame.new(0, -0.05, 0), ink)
		add(folder, cabin, Vector3.new(8.4, 0.7, 9.9), CFrame.new(0, 7.7, 0), bone)
		-- Each wall is a coloured panel with glass above it.
		local function wall(width: number, depth: number, x: number, z: number, slide: number?)
			local low, high = CFrame.new(x, 1.2, z), CFrame.new(x, 4.8, z)
			add(folder, cabin, Vector3.new(width, 2, depth), low, accent, false, slide)
			add(folder, cabin, Vector3.new(width, 5.2, depth), high, mist, true, slide)
		end
		wall(0.3, 9.3, -3.85, 0)
		wall(7.6, 0.3, 0, -4.6)
		wall(7.6, 0.3, 0, 4.6)
		for z = -1, 1, 2 do
			wall(0.3, 2, 3.85, z * 3.6)
			wall(0.2, 2.65, 4.15, z * 1.3, z) -- sliding door
		end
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

function Gondola.update(now: number)
	local cabinFrames = table.create(Config.Lift.cabins)
	local doors = table.create(Config.Lift.cabins)
	for cabin = 1, Config.Lift.cabins do
		local place = LiftPath.loopPosition(cabin, now)
		cabinFrames[cabin] = LiftPath.cabinCFrame(place)
		doors[cabin] = LiftPath.doors(place)
	end
	for index, offset in offsets do
		local cabin = owners[index]
		local frame = cabinFrames[cabin] * offset
		if slides[index] ~= 0 then
			frame *= CFrame.new(0, 0, slides[index] * doors[cabin] * 2.4)
		end
		frames[index] = frame
	end
	Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

return Gondola

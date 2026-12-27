--!strict
-- Shapes the pistes by hand in Studio. From the command bar, in edit mode:
--     require(game.ServerScriptService.Server.SplineTool).edit()
-- Raises the mountain with a ball on every control point. Drag the balls, then:
--     require(game.ServerScriptService.Server.SplineTool).apply()
-- Rebuilds the mountain round the new lines and saves them to Shared.Pistes. Repeat
-- until it is right, and clear up with:
--     require(game.ServerScriptService.Server.SplineTool).done()

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Build = require(Shared.Build)
local Config = require(Shared.Config)
local Mountain = require(Shared.Mountain)
local Pistes = require(Shared.Pistes) :: { [string]: { Vector3 } }
local TerrainBuilder = require(script.Parent.TerrainBuilder)

local SplineTool = {}

local HANDLES = "PisteHandles"
local HEADER = [[
--!strict
-- The pistes as splines: the middle of each run, top to bottom. y is the height of
-- the snow. To reshape them in Studio, see src/server/SplineTool.luau.

return {
]]

type Lines = { [string]: { Vector3 } }

function SplineTool.toSource(lines: Lines): string
	local out = { HEADER }
	for _, run in Config.Runs do
		table.insert(out, `\t{run.id} = \{\n`)
		for _, point in lines[run.id] do
			table.insert(
				out,
				string.format("\t\tVector3.new(%.0f, %.0f, %.0f),\n", point.X, point.Y, point.Z)
			)
		end
		table.insert(out, "\t},\n")
	end
	table.insert(out, "}\n")
	return table.concat(out)
end

-- Points must run down the hill. Returns what is wrong, or nil.
function SplineTool.problem(lines: Lines): string?
	for _, run in Config.Runs do
		local points = lines[run.id]
		if not points or #points < 4 then
			return `{run.name} needs at least 4 points`
		end
		for index = 2, #points do
			if points[index].Z - points[index - 1].Z < 20 then
				return `{run.name}: point {index} must be further down the hill than point {index - 1}`
			end
		end
	end
	return nil
end

local function draw(lines: Lines)
	local old = Workspace:FindFirstChild(HANDLES)
	if old then
		old:Destroy()
	end
	local folder = Build.folder(Workspace, HANDLES)
	for _, run in Config.Runs do
		local group = Build.folder(folder, run.id)
		for index, point in lines[run.id] do
			local ball = Build.part(group, Vector3.one * 16, CFrame.new(point), run.color, {
				Name = tostring(index),
				Shape = Enum.PartType.Ball,
				Material = Enum.Material.Neon,
				CanCollide = false,
			})
			ball.Parent = group
		end
		local from: Vector3? = nil
		for z = Config.Map.minZ, Config.Map.maxZ, 32 do
			local to = Vector3.new(Mountain.center(run.id, z), Mountain.pisteProfile(run.id, z) + 3, z)
			if from then
				local size = Vector3.new(2, 2, (to - from).Magnitude)
				local middle = CFrame.lookAt((from + to) / 2, to)
				Build.part(
					folder,
					size,
					middle,
					run.color,
					{ Name = "Line", Locked = true, CanCollide = false }
				)
			end
			from = to
		end
	end
end

local function read(): Lines
	local folder = Workspace:FindFirstChild(HANDLES)
	assert(folder, "Run edit() first")
	local lines: Lines = {}
	for _, run in Config.Runs do
		local points = {}
		local group = folder:FindFirstChild(run.id)
		if group then
			for _, ball in group:GetChildren() do
				table.insert(points, (ball :: BasePart).Position)
			end
		end
		table.sort(points, function(a, b)
			return a.Z < b.Z
		end)
		lines[run.id] = points
	end
	return lines
end

local function raise()
	Workspace.Terrain:Clear()
	TerrainBuilder.build(Workspace.Terrain)
end

function SplineTool.edit()
	assert(
		not Workspace:FindFirstChild("Mountain"),
		"This place has a saved Mountain. Delete it to edit the splines."
	)
	raise()
	draw(Pistes)
	print("Drag the balls, then run apply().")
end

function SplineTool.apply()
	local lines = read()
	local problem = SplineTool.problem(lines)
	if problem then
		warn(problem)
		return
	end
	Mountain.setPistes(lines)
	raise()
	draw(lines)
	local source = SplineTool.toSource(lines);
	(Shared.Pistes :: any).Source = source
	print("Saved to Shared.Pistes. If you use Rojo, copy its text into src/shared/Pistes.luau.")
end

function SplineTool.done()
	local folder = Workspace:FindFirstChild(HANDLES)
	if folder then
		folder:Destroy()
	end
	Workspace.Terrain:Clear()
end

return SplineTool

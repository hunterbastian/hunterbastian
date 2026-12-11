-- Where the ground is under a point, ignoring creatures and characters.

local Workspace = game:GetService("Workspace")

local Ground = {}

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = false

function Ground.setIgnore(list)
	params.FilterDescendantsInstances = list
end

-- Height of the ground at (x, z), searching down from fromY. nil if none.
function Ground.at(x: number, z: number, fromY: number): number?
	local origin = Vector3.new(x, fromY + 1, z)
	local hit = Workspace:Raycast(origin, Vector3.new(0, -80, 0), params)
	return if hit then hit.Position.Y else nil
end

return Ground

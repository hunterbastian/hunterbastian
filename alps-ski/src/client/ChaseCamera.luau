--!strict
-- Follows behind the skier, widening and dropping back with speed.

local Workspace = game:GetService("Workspace")

local ChaseCamera = {}

local heading = Vector3.zAxis
local distance = 16
local fov = 70
local roll = 0
local active = false
local orbit, tilt = 0, 0 -- how far the rider has looked round, on the gondola
local course = Vector3.zAxis

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true

function ChaseCamera.ignore(instances: { Instance })
	params.FilterDescendantsInstances = instances
end

function ChaseCamera.release()
	if active then
		active = false
		local camera = Workspace.CurrentCamera
		if camera then
			camera.CameraType = Enum.CameraType.Custom
			camera.FieldOfView = 70
		end
	end
end

function ChaseCamera.snap(direction: Vector3)
	heading = direction
end

function ChaseCamera.update(target: Vector3, forward: Vector3, velocity: Vector3, lean: number, dt: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	if not active then
		active = true
		heading = forward
	end
	camera.CameraType = Enum.CameraType.Scriptable

	local speed = velocity.Magnitude
	-- Look where you are going more than where the skis point, once you are moving.
	local aim = forward
	if speed > 12 then
		aim = forward:Lerp(velocity.Unit, math.clamp(speed / 60, 0, 0.75))
	end
	if aim.Magnitude > 0.05 then
		local eased = heading:Lerp(aim.Unit, 1 - math.exp(-5.5 * dt))
		if eased.Magnitude > 0.05 then
			heading = eased.Unit
		end
	end

	local rush = math.clamp(speed / 140, 0, 1)
	local ease = 1 - math.exp(-3 * dt)
	distance += (15 + 7 * rush - distance) * ease
	fov += (68 + 24 * rush - fov) * ease
	roll += (lean * 0.16 - roll) * ease

	local focus = target + Vector3.new(0, 2.5, 0)
	local wanted = focus - heading * distance + Vector3.new(0, 4.6, 0)
	local offset = wanted - focus
	local hit = Workspace:Spherecast(focus, 0.8, offset, params)
	if hit then
		wanted = focus + offset.Unit * math.max(hit.Distance - 0.3, 3)
	end
	camera.FieldOfView = fov
	camera.CFrame = CFrame.lookAt(wanted, focus + heading * 16) * CFrame.Angles(0, 0, -roll)
	camera.Focus = CFrame.new(focus)
end

function ChaseCamera.startRide(travel: Vector3)
	-- Begin off to one side, so the cabin does not block the view.
	orbit, tilt = 0.55, 0.24
	course = travel
end

-- Circles the gondola cabin. `look` is the thumbstick or keys.
function ChaseCamera.ride(target: Vector3, travel: Vector3, look: Vector3, dt: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	active = true
	camera.CameraType = Enum.CameraType.Scriptable
	orbit -= look.X * 1.7 * dt
	tilt = math.clamp(tilt - look.Z * 0.9 * dt, -0.25, 1.1)

	local eased = course:Lerp(travel, 1 - math.exp(-2.5 * dt))
	if eased.Magnitude > 0.05 then
		course = eased.Unit
	end
	heading = CFrame.Angles(0, orbit, 0):VectorToWorldSpace(course)
	local ease = 1 - math.exp(-3 * dt)
	distance += (24 - distance) * ease
	fov += (70 - fov) * ease
	roll -= roll * ease

	local focus = target + Vector3.new(0, 2, 0)
	local offset = (Vector3.yAxis * math.sin(tilt) - heading * math.cos(tilt)) * distance
	local hit = Workspace:Spherecast(focus, 0.8, offset, params)
	if hit then
		offset = offset.Unit * math.max(hit.Distance - 0.3, 3)
	end
	camera.FieldOfView = fov
	camera.CFrame = CFrame.lookAt(focus + offset, focus) * CFrame.Angles(0, 0, -roll)
	camera.Focus = CFrame.new(focus)
end

return ChaseCamera

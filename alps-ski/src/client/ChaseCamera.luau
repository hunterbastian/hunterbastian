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

-- The gear locker. Each slot has its own view: turned from the front, up from the middle
-- of what it looks at, distance back.
local VIEWS: { [string]: { turn: number, up: number, far: number } } = {
	skis = { turn = 0.6, up = -0.7, far = 11.5 },
	poles = { turn = 0.75, up = -0.2, far = 10.5 },
	goggles = { turn = 0.4, up = 0, far = 5.4 },
	helmet = { turn = 0.7, up = 0, far = 5.8 },
	pack = { turn = 2.45, up = 0.4, far = 8.8 },
}
local spin = 0 -- added by dragging
local lockerTurn, lockerFar, lockerTilt = 0.6, 11, 0.12
local lockerFocus = Vector3.zero
local lockerTime = 0

function ChaseCamera.startLocker(focus: Vector3)
	spin, lockerTime, lockerFocus = 0, 0, focus
	lockerFar = 14
end

function ChaseCamera.dragLocker(across: number, down: number)
	spin -= across * 0.009
	lockerTilt = math.clamp(lockerTilt + down * 0.005, -0.05, 0.7)
end

-- `target` is what the slot sits on, `facing` where the skier looks, and `share` how much
-- of the right of the screen the panel covers, so the skier stands in the middle of the rest.
function ChaseCamera.locker(target: Vector3, facing: Vector3, slot: string, share: number, dt: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	active = true
	camera.CameraType = Enum.CameraType.Scriptable
	lockerTime += dt
	local view = VIEWS[slot] or VIEWS.skis
	local ease = 1 - math.exp(-5 * dt)
	lockerTurn += (view.turn + spin - lockerTurn) * ease
	lockerFar += (view.far - lockerFar) * ease
	lockerFocus = lockerFocus:Lerp(target + Vector3.new(0, view.up, 0), ease)
	fov += (42 - fov) * ease
	roll -= roll * ease

	local flat = Vector3.new(facing.X, 0, facing.Z)
	flat = if flat.Magnitude > 0.05 then flat.Unit else Vector3.zAxis
	-- A slow sway either way, so you see the gear from more than one side.
	local turn = lockerTurn + math.sin(lockerTime * 0.45) * 0.3
	local out = CFrame.Angles(0, turn, 0):VectorToWorldSpace(flat) * math.cos(lockerTilt)
		+ Vector3.yAxis * math.sin(lockerTilt)
	local hit = Workspace:Spherecast(lockerFocus, 0.5, out * lockerFar, params)
	local far = if hit then math.max(hit.Distance - 0.3, 2.5) else lockerFar
	local frame = CFrame.lookAt(lockerFocus + out * far, lockerFocus)
	local screen = camera.ViewportSize
	local half = far * math.tan(math.rad(fov / 2)) * screen.X / math.max(screen.Y, 1)
	camera.FieldOfView = fov
	camera.CFrame = frame * CFrame.new(half * share, 0, 0)
	camera.Focus = CFrame.new(lockerFocus)
end

return ChaseCamera

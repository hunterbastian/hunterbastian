--!strict
-- Drives the local player's character: skiing, or riding the gondola.
-- SkiPhysics decides where the skier is; this feeds it input and the real world.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Body = require(Shared.Body)
local Config = require(Shared.Config)
local LiftPath = require(Shared.LiftPath)
local Mountain = require(Shared.Mountain)
local SkiPhysics = require(Shared.SkiPhysics)

local SkiController = {}

local player = Players.LocalPlayer
local SUBSTEP = 1 / 120
local REACH = 2.4 -- half the ski length used to read the slope
local STANCE_LIFT = 0.45

local SURFACES: { [Enum.Material]: string } = {
	[Enum.Material.Sand] = "groomed",
	[Enum.Material.Snow] = "powder",
	[Enum.Material.Glacier] = "ice",
	[Enum.Material.Ice] = "ice",
	[Enum.Material.Slate] = "rock",
	[Enum.Material.Rock] = "rock",
}

SkiController.mode = "none" -- "none" | "walk" | "ski" | "ride"
SkiController.state = SkiPhysics.new(Vector3.zero, 0)
SkiController.input = { steer = 0, tuck = false, brake = false, jump = false } :: SkiPhysics.Input
SkiController.lean = 0
SkiController.autoBrake = false
SkiController.paused = false -- standing still, in the gear locker

local character: Model? = nil
local root: BasePart? = nil
local humanoid: Humanoid? = nil
local rideHeight = 3

-- A gondola trip, laid out in shared-clock time: glide to the platform, wait for the
-- cabin, step in, ride, step out.
type Ride = {
	cabin: number,
	to: LiftPath.Station,
	from: CFrame,
	platform: CFrame,
	landing: CFrame,
	calledAt: number,
	boardAt: number,
	leaveAt: number,
}
local GLIDE = 0.7
local HOP = 0.5
local ride: Ride? = nil
SkiController.rideSpeed = 0

local tumble = 0
local lostTime = 0
local jumpQueued = 0
local letGo = false

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true

local controls: any = nil
task.spawn(function()
	-- The stock control module already merges keyboard, gamepad and touch thumbstick.
	local ok, module = pcall(function()
		return require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule") :: any)
	end)
	if ok then
		controls = (module :: any):GetControls()
	end
end)

UserInputService.JumpRequest:Connect(function()
	jumpQueued = 0.12
end)

local function readInput(dt: number): SkiPhysics.Input
	local move = Vector3.zero
	if controls then
		move = controls:GetMoveVector()
	end
	jumpQueued = math.max(jumpQueued - dt, 0)
	local input = SkiController.input
	if SkiController.paused then
		input.steer, input.tuck, input.brake, input.jump = 0, false, true, false
		return input
	end
	input.steer = math.clamp(move.X, -1, 1)
	input.tuck = move.Z < -0.45
	input.brake = move.Z > 0.45
	input.jump = jumpQueued > 0
	if SkiController.autoBrake then
		-- Most people cross the finish still holding forward. Hold the brake until
		-- they have let go and pushed off again on purpose.
		if not input.tuck then
			letGo = true
		end
		if letGo and input.tuck and SkiController.state.velocity.Magnitude < 6 then
			SkiController.autoBrake = false
		else
			input.brake = true
			input.tuck = false
		end
	else
		letGo = false
	end
	return input
end

local function castDown(position: Vector3): RaycastResult?
	return Workspace:Raycast(position + Vector3.new(0, 7, 0), Vector3.new(0, -420, 0), rayParams)
end

local world: SkiPhysics.World = {
	ground = function(position: Vector3): (number?, Vector3, string)
		local hit = castDown(position)
		if not hit then
			-- The snow here has not streamed in yet. Ski the maths it is made from.
			local map = Config.Map
			local x, z = position.X, position.Z
			if x > map.minX + 8 and x < map.maxX - 8 and z > map.minZ + 8 and z < map.maxZ - 8 then
				return Mountain.height(x, z), Mountain.normal(x, z, REACH), Mountain.surface(x, z)
			end
			return nil, Vector3.yAxis, "powder"
		end
		local surface = SURFACES[hit.Material] or "groomed"
		-- Read the slope over the length of the skis, which irons out voxel bumps.
		local px, nx = castDown(position + Vector3.xAxis * REACH), castDown(position - Vector3.xAxis * REACH)
		local pz, nz = castDown(position + Vector3.zAxis * REACH), castDown(position - Vector3.zAxis * REACH)
		if px and nx and pz and nz then
			local dx, dz = px.Position.Y - nx.Position.Y, pz.Position.Y - nz.Position.Y
			if math.abs(dx) < 14 and math.abs(dz) < 14 then
				return hit.Position.Y, Vector3.new(-dx, 2 * REACH, -dz).Unit, surface
			end
		end
		return hit.Position.Y, hit.Normal, surface
	end,
	obstacle = function(position: Vector3, move: Vector3): Vector3?
		if move.Magnitude < 1e-3 then
			return nil
		end
		local reach = move + move.Unit * 1.2
		local hit = Workspace:Spherecast(position + Vector3.new(0, 3, 0), 0.9, reach, rayParams)
		if not hit or hit.Normal.Y > 0.35 then
			return nil
		end
		local flat = Vector3.new(hit.Normal.X, 0, hit.Normal.Z)
		return if flat.Magnitude > 0.01 then flat.Unit else nil
	end,
}

local function setMode(mode: string)
	SkiController.mode = mode
	if mode ~= "ride" then
		ride = nil
	end
	if not humanoid then
		return
	end
	local controlled = mode == "ski" or mode == "ride"
	humanoid.PlatformStand = controlled
	humanoid.AutoRotate = not controlled
	if mode == "walk" and root then
		local look = root.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		local position = root.Position + Vector3.new(0, 1, 0)
		root.CFrame =
			CFrame.lookAt(position, position + (if flat.Magnitude > 0.01 then flat else Vector3.zAxis))
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
end

local function startSkiingHere()
	if not root then
		return
	end
	local look = root.CFrame.LookVector
	local feet = root.Position - Vector3.new(0, rideHeight, 0)
	local hit = castDown(feet)
	local position = if hit and math.abs(hit.Position.Y - feet.Y) < 12 then hit.Position else feet
	SkiController.state = SkiPhysics.new(position, math.atan2(look.X, look.Z))
	SkiController.autoBrake = false
	tumble = 0
	setMode("ski")
end

function SkiController.bind(newCharacter: Model)
	character = newCharacter
	humanoid = newCharacter:WaitForChild("Humanoid") :: Humanoid
	root = newCharacter:WaitForChild("HumanoidRootPart") :: BasePart
	SkiController.mode = "none"
	ride = nil

	local function sync()
		if character ~= newCharacter or not humanoid or not root then
			return
		end
		if newCharacter:GetAttribute("Skiing") then
			rideHeight = Body.height(humanoid, root)
			if SkiController.mode ~= "ride" then
				startSkiingHere()
			end
		elseif SkiController.mode ~= "ride" then
			setMode("walk")
		end
	end
	newCharacter:GetAttributeChangedSignal("Skiing"):Connect(sync)
	sync()
end

function SkiController.placeAt(position: Vector3, yaw: number)
	if not root then
		return
	end
	local forward = SkiPhysics.forward(yaw)
	root.CFrame = CFrame.lookAt(
		position + Vector3.new(0, rideHeight, 0),
		position + Vector3.new(0, rideHeight, 0) + forward
	)
	root.AssemblyLinearVelocity = Vector3.zero
	if character and character:GetAttribute("Skiing") then
		startSkiingHere()
	else
		setMode("walk")
	end
end

function SkiController.goToStart(runId: string)
	local z = 158
	local x = Mountain.center(runId, z)
	SkiController.placeAt(Vector3.new(x, Mountain.height(x, z), z), 0)
end

-- Head for the next cabin at a station. Returns the seconds until it arrives.
function SkiController.board(station: LiftPath.Station): number
	if not root then
		return 0
	end
	local now = Workspace:GetServerTimeNow()
	local cabin, boardAt = LiftPath.nextCabin(station, now + GLIDE + 0.2)
	local lift = CFrame.new(0, rideHeight, 0)
	local platform = LiftPath.platform(station) * lift
	local to: LiftPath.Station = if station == "valley" then "summit" else "valley"
	local landing = LiftPath.platform(to).Position
	-- Far across the village, skip the trudge and start on the platform.
	local near = (root.Position - platform.Position).Magnitude < 90
	setMode("ride")
	ride = {
		cabin = cabin,
		to = to,
		from = if near then root.CFrame else platform,
		platform = platform,
		landing = CFrame.lookAt(landing, landing + Vector3.zAxis) * lift,
		calledAt = now,
		boardAt = boardAt,
		leaveAt = boardAt + LiftPath.halfTime,
	}
	return boardAt - now
end

-- The cabin you are in, or 0.
function SkiController.cabin(): number
	if not ride then
		return 0
	end
	local now = Workspace:GetServerTimeNow()
	return if now >= ride.boardAt + HOP and now < ride.leaveAt then ride.cabin else 0
end

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function rideCFrame(trip: Ride, now: number): CFrame
	if now < trip.boardAt then
		return trip.from:Lerp(trip.platform, smooth((now - trip.calledAt) / GLIDE))
	end
	local seat = LiftPath.seat(trip.cabin, now, player.UserId) * CFrame.new(0, rideHeight, 0)
	if now < trip.boardAt + HOP then
		return trip.platform:Lerp(seat, smooth((now - trip.boardAt) / HOP))
	elseif now > trip.leaveAt then
		return seat:Lerp(trip.landing, smooth((now - trip.leaveAt) / HOP))
	end
	return seat
end

-- Puts the rider where they belong at `now`. Called again just before drawing with the
-- same clock reading as the cabins, or the two would shake against each other.
function SkiController.follow(now: number)
	if ride and root then
		root.CFrame = rideCFrame(ride, now)
	end
end

-- Stops the player where they are, and hides the thumbstick, or lets them go again.
function SkiController.setPaused(paused: boolean)
	SkiController.paused = paused
	jumpQueued = 0
	if controls then
		if paused then
			controls:Disable()
		else
			controls:Enable()
		end
	end
end

-- Thumbstick or keys, for looking around on the way up.
function SkiController.look(): Vector3
	return if controls then controls:GetMoveVector() else Vector3.zero
end

local function stepRide()
	local trip = ride
	if not trip then
		return
	end
	local body = root :: BasePart
	local now = Workspace:GetServerTimeNow()
	if now >= trip.leaveAt + HOP then
		SkiController.placeAt(trip.landing.Position - Vector3.new(0, rideHeight, 0), 0)
		SkiController.rideSpeed = 0
		if SkiController.mode == "ski" then
			-- A little glide, clear of the doors.
			SkiController.state.velocity = Vector3.zAxis * 14
		end
		return
	end
	local frame = rideCFrame(trip, now)
	local velocity = (frame.Position - rideCFrame(trip, now - 1 / 60).Position) * 60
	body.CFrame = frame
	body.AssemblyLinearVelocity = velocity
	body.AssemblyAngularVelocity = Vector3.zero
	SkiController.rideSpeed = velocity.Magnitude
end

local function stepSki(dt: number): { SkiPhysics.Event }
	local state = SkiController.state
	local input = readInput(dt)
	local events: { SkiPhysics.Event } = {}
	local steps = math.clamp(math.ceil(dt / SUBSTEP), 1, 8)
	for _ = 1, steps do
		for _, event in SkiPhysics.step(state, input, dt / steps, world) do
			table.insert(events, event)
			if event.kind == "jump" then
				jumpQueued = 0
			end
		end
		input.jump = false
	end

	-- Safety net: under or off the map.
	lostTime = if world.ground(state.position) then 0 else lostTime + dt
	if lostTime > 1.5 or state.position.Y < -200 then
		lostTime = 0
		SkiController.goToStart("red")
		return events
	end

	local speed = state.velocity.Magnitude
	local wanted = if state.grounded
		then state.edge * math.clamp(speed / 75, 0, 1) * 0.62
		else state.edge * 0.2
	SkiController.lean += (wanted - SkiController.lean) * (1 - math.exp(-9 * dt))

	local up = state.up
	local flat = SkiPhysics.forward(state.yaw)
	local forward = (flat - up * flat:Dot(up)).Unit
	local frame = CFrame.fromMatrix(state.position, forward:Cross(up), up, -forward)

	if state.crashTimer > 0 then
		tumble += dt * 11 * (state.crashTimer / Config.Physics.crashTime)
		frame *= CFrame.new(0, 1.6, 0) * CFrame.Angles(-tumble, 0, tumble * 0.35) * CFrame.new(0, -1.6, 0)
	else
		tumble = 0
		local lift = math.abs(math.sin(SkiController.lean)) * STANCE_LIFT
		frame *= CFrame.new(0, lift, 0) * CFrame.Angles(0, 0, -SkiController.lean)
	end

	local body = root :: BasePart
	body.CFrame = frame * CFrame.new(0, rideHeight, 0)
	body.AssemblyLinearVelocity = state.velocity
	body.AssemblyAngularVelocity = Vector3.zero
	return events
end

-- Runs after the engine's physics each frame, so what we set is what gets drawn.
function SkiController.step(dt: number): { SkiPhysics.Event }
	if not root or not root.Parent or not humanoid or humanoid.Health <= 0 then
		return {}
	end
	if SkiController.mode == "ride" then
		stepRide()
	elseif SkiController.mode == "ski" then
		return stepSki(math.min(dt, 1 / 15))
	end
	return {}
end

function SkiController.root(): BasePart?
	return root
end

function SkiController.ignoreInRaycasts(instances: { Instance })
	rayParams.FilterDescendantsInstances = instances
end

return SkiController

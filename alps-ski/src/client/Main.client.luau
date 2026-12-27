--!strict
if not game:IsLoaded() then
	game.Loaded:Wait()
end

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Body = require(Shared.Body)
local Config = require(Shared.Config)
local LiftPath = require(Shared.LiftPath)
local Mountain = require(Shared.Mountain)
local RunTracker = require(Shared.RunTracker)
local SkiPhysics = require(Shared.SkiPhysics)

local Backdrop = require(script.Parent.Backdrop)
local ChaseCamera = require(script.Parent.ChaseCamera)
local CloudSea = require(script.Parent.CloudSea)
local Effects = require(script.Parent.Effects)
local FrameBudget = require(script.Parent.FrameBudget)
local Gondola = require(script.Parent.Gondola)
local Hud = require(script.Parent.Hud)
local LockerScreen = require(script.Parent.LockerScreen)
local SkiController = require(script.Parent.SkiController)
local SkierGear = require(script.Parent.SkierGear)
local SkierPose = require(script.Parent.SkierPose)
local Trees = require(script.Parent.Trees)
local Wardrobe = require(script.Parent.Wardrobe)

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local toggleSkis = remotes:WaitForChild("ToggleSkis") :: RemoteEvent
local runResult = remotes:WaitForChild("RunResult") :: RemoteEvent
local prefetch = remotes:WaitForChild("Prefetch") :: RemoteEvent
local inCabin = remotes:WaitForChild("InCabin") :: RemoteEvent
local setGear = remotes:WaitForChild("SetGear") :: RemoteEvent

local tracker = RunTracker.new()
local lastRun = "red"
local finished = false
local cabin = 0

local function closeLocker()
	if LockerScreen.isOpen() then
		LockerScreen.close()
		SkiController.setPaused(false)
		Hud.setEnabled(true)
	end
end

local function canOpenLocker(): boolean
	local mode, state = SkiController.mode, SkiController.state
	return mode == "walk"
		or mode == "ski" and state.velocity.Magnitude < 10 and state.grounded and state.crashTimer <= 0
end

-- From the button or the B key.
local function toggleLocker()
	local root = SkiController.root()
	if LockerScreen.isOpen() then
		closeLocker()
	elseif root and canOpenLocker() then
		SkiController.setPaused(true)
		Hud.setEnabled(false)
		LockerScreen.open()
		ChaseCamera.startLocker(root.Position)
	elseif SkiController.mode == "ski" then
		Hud.toast("Stop to change your gear")
	end
end

local function restart(runId: string)
	closeLocker()
	lastRun = runId
	finished = false
	Hud.hideResult()
	RunTracker.cancel(tracker)
	prefetch:FireServer("summit")
	SkiController.goToStart(runId)
	ChaseCamera.snap(Vector3.zAxis)
end

-- From a station prompt, the button or the G key.
local function rideLift()
	local root = SkiController.root()
	if not root or SkiController.mode == "ride" or SkiController.mode == "none" then
		return
	end
	local z = root.Position.Z
	if z > Config.StartZ and z < Config.FinishZ then
		Hud.toast("Ski to the village for a lift")
		return
	end
	closeLocker()
	finished = false
	Hud.hideResult()
	Hud.hideHints()
	RunTracker.cancel(tracker)
	local station: LiftPath.Station = if z >= Config.FinishZ then "valley" else "summit"
	prefetch:FireServer(station)
	local wait = SkiController.board(station)
	ChaseCamera.startRide(LiftPath.platform(station).LookVector)
	Hud.toast(string.format("Next cabin in %d s", math.ceil(wait)))
end

Hud.create(player:WaitForChild("PlayerGui"), {
	pickRun = restart,
	rideLift = rideLift,
	restart = function()
		restart(lastRun)
	end,
	openGear = toggleLocker,
})
LockerScreen.create(player:WaitForChild("PlayerGui"), closeLocker)
Wardrobe.start(function(packed)
	setGear:FireServer(packed)
end)
Gondola.create()
FrameBudget.start()
FrameBudget.onLevel(function(level)
	-- Costly light goes first when frames run long.
	Lighting.GlobalShadows = level > 1
	for _, effect in Lighting:GetChildren() do
		if effect:IsA("SunRaysEffect") or effect:IsA("BloomEffect") then
			effect.Enabled = level > 1
		end
	end
end)
Backdrop.setSun(Lighting:GetSunDirection())
task.spawn(function()
	Backdrop.create(Workspace)
end)
task.spawn(function()
	Trees.create(Workspace)
	CloudSea.create(Workspace)
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	local key = input.KeyCode
	if LockerScreen.isOpen() and key == Enum.KeyCode.ButtonB then
		closeLocker()
	elseif key == Enum.KeyCode.R or key == Enum.KeyCode.ButtonY then
		restart(lastRun)
	elseif key == Enum.KeyCode.F or key == Enum.KeyCode.ButtonB then
		if SkiController.mode ~= "ride" then
			toggleSkis:FireServer()
		end
	elseif key == Enum.KeyCode.G then
		rideLift()
	elseif key == Enum.KeyCode.B or key == Enum.KeyCode.DPadUp and not LockerScreen.isOpen() then
		toggleLocker()
	elseif key == Enum.KeyCode.One then
		restart("blue")
	elseif key == Enum.KeyCode.Two then
		restart("red")
	elseif key == Enum.KeyCode.Three then
		restart("black")
	end
end)

-- Drag anywhere off the panel to turn round and look at yourself.
local dragging: InputObject? = nil
local dragFrom = Vector3.zero
UserInputService.InputBegan:Connect(function(input, processed)
	local press = input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch
	if press and not processed and LockerScreen.isOpen() then
		dragging, dragFrom = input, input.Position
	end
end)
UserInputService.InputChanged:Connect(function(input)
	local mouse = input.UserInputType == Enum.UserInputType.MouseMovement
	if dragging and LockerScreen.isOpen() and (mouse or input == dragging) then
		local moved = input.Position - dragFrom
		dragFrom = input.Position
		ChaseCamera.dragLocker(moved.X, moved.Y)
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input == dragging then
		dragging = nil
	end
end)

ProximityPromptService.PromptTriggered:Connect(function(prompt, who)
	if who == player and prompt.Name == "Board" then
		rideLift()
	end
end)

runResult.OnClientEvent:Connect(function(result: Hud.Result)
	if finished then
		Hud.result(result)
	end
end)

-- Skiers are ignored by every raycast.
local function refreshIgnored()
	local ignored: { Instance } = {}
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(ignored, other.Character)
		end
	end
	SkiController.ignoreInRaycasts(ignored)
	ChaseCamera.ignore(ignored)
end

local function watch(other: Player)
	other.CharacterAdded:Connect(refreshIgnored)
	other.CharacterRemoving:Connect(function(character)
		Effects.clear(character)
		SkierPose.forget(character)
		SkierGear.remove(character)
		if other == player then
			closeLocker()
		end
	end)
end
for _, other in Players:GetPlayers() do
	watch(other)
end
Players.PlayerAdded:Connect(watch)
refreshIgnored()

local function onCharacter(character: Model)
	refreshIgnored()
	SkiController.bind(character)
	Effects.bindSound(character:WaitForChild("HumanoidRootPart") :: BasePart)
end
player.CharacterAdded:Connect(onCharacter)
if player.Character then
	task.spawn(onCharacter, player.Character)
end

local function announce(events: { SkiPhysics.Event })
	for _, event in events do
		if event.kind == "crash" then
			Hud.toast("Wipeout")
			if player.Character then
				Effects.burst(player.Character, 60)
			end
		elseif event.kind == "land" then
			if player.Character then
				Effects.burst(player.Character, 14)
			end
			if event.spins > 0 then
				Hud.toast(string.format("%d°  ·  %.1f s of air", event.spins * 360, event.airTime))
			elseif event.airTime > 1.1 then
				Hud.toast(string.format("%.1f s of air", event.airTime))
			end
		end
	end
end

local function track(position: Vector3)
	for _, event in RunTracker.update(tracker, position, os.clock()) do
		if event.kind == "start" then
			lastRun = event.runId
			finished = false
			Hud.hideResult()
			Hud.hideHints()
		elseif event.kind == "gate" and not event.passed then
			Hud.toast(`Missed gate, +{Config.MissedGatePenalty} s`, Config.Palette.dusk)
		elseif event.kind == "finish" then
			finished = true
			prefetch:FireServer("summit") -- most people go straight back up
			SkiController.autoBrake = true
		elseif event.kind == "cancel" and position.Z > Config.FinishZ then
			SkiController.autoBrake = true
			Hud.toast("Wrong finish, run not counted", Config.Palette.dusk)
		end
	end
end

-- Tell the server, and through it everyone else, which cabin we are in.
local function reportCabin()
	local now = SkiController.cabin()
	if now == cabin then
		return
	end
	cabin = now
	inCabin:FireServer(cabin)
	if cabin > 0 then
		Hud.toast(
			if UserInputService.KeyboardEnabled then "A D looks round · R skips" else "Stick looks round"
		)
	end
end

RunService.PostSimulation:Connect(function(dt)
	announce(SkiController.step(dt))
	reportCabin()
	local inLocker = LockerScreen.isOpen()
	ProximityPromptService.Enabled = SkiController.mode ~= "ride" and not inLocker
	if inLocker then
		LockerScreen.update()
	end
	Hud.showGear(canOpenLocker())
	local root = SkiController.root()
	if not root or not root.Parent then
		return
	end
	local state = SkiController.state
	local skiing = SkiController.mode == "ski"
	if skiing then
		track(root.Position)
	end

	local speed = if skiing then state.velocity.Magnitude else 0
	Effects.sound(speed, state.skid, skiing and state.grounded, dt)
	Hud.showDash(skiing or SkiController.mode == "ride")
	Hud.update(
		if SkiController.mode == "ride" then SkiController.rideSpeed else speed,
		Config.altitude(root.Position.Y),
		math.deg(math.acos(math.clamp(state.up.Y, -1, 1))),
		root.Position.Z / Config.FinishZ
	)
	local runId = tracker.runId
	local run = if runId and skiing then Config.getRun(runId) else nil
	local gates = if run then #Mountain.gates(run.id) else 0
	Hud.clock(run, os.clock() - tracker.startTime, tracker.nextGate, gates, tracker.missed)
	local atSummit = root.Position.Z < Config.StartZ - 10 and speed < 30
	local atBottom = root.Position.Z > Config.FinishZ and speed < 30
	Hud.showPicker(SkiController.mode ~= "ride" and not run and (atSummit or atBottom), atBottom)
end)

RunService.PreRender:Connect(function(dt)
	-- One clock reading for cabins and riders alike.
	local now = Workspace:GetServerTimeNow()
	Gondola.update(now)
	SkiController.follow(now)
	for _, other in Players:GetPlayers() do
		-- Other riders arrive late over the network, so put them in their cabin ourselves.
		local character = other.Character
		local seat = character and character:GetAttribute("Cabin")
		if other ~= player and character and typeof(seat) == "number" then
			local body = character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			if body and humanoid then
				local height = Body.height(humanoid, body)
				body.CFrame = LiftPath.seat(seat, now, other.UserId) * CFrame.new(0, height, 0)
			end
		end
	end

	local root = SkiController.root()
	if not root or not root.Parent then
		return
	end
	if LockerScreen.isOpen() then
		local slot = LockerScreen.slot
		local head = root.Parent:FindFirstChild("Head")
		local on = if (slot == "goggles" or slot == "helmet")
				and head
				and head:IsA("BasePart")
			then head.Position
			else root.Position
		ChaseCamera.locker(on, root.CFrame.LookVector, slot, LockerScreen.share, dt)
	elseif SkiController.mode == "ski" then
		local state = SkiController.state
		local flat = SkiPhysics.forward(state.yaw)
		local forward = (flat - state.up * flat:Dot(state.up)).Unit
		if state.crashTimer > 0 then
			forward = Vector3.new(flat.X, -0.25, flat.Z).Unit
		end
		local middle = state.position + Vector3.new(0, 3, 0)
		ChaseCamera.update(middle, forward, state.velocity, SkiController.lean, dt)
	elseif SkiController.mode == "ride" then
		ChaseCamera.ride(root.Position, root.CFrame.LookVector, SkiController.look(), dt)
	else
		ChaseCamera.release()
	end
end)

-- Poses go on after the Animator and before the joints are solved.
RunService.PreSimulation:Connect(function(dt)
	for _, other in Players:GetPlayers() do
		local character = other.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if character and root then
			local skiing = character:GetAttribute("Skiing") == true
			SkierGear.update(character, Wardrobe.packed(other), skiing, os.clock())
			if skiing then
				local speed = root.AssemblyLinearVelocity.Magnitude
				local lean = math.asin(math.clamp(-root.CFrame.RightVector.Y, -1, 1))
				local look: SkierPose.Look
				if other == player and SkiController.mode == "ski" then
					local input, state = SkiController.input, SkiController.state
					look = {
						crouch = if LockerScreen.isOpen()
							then 0.12
							elseif input.tuck and speed > 24 then 0.95
							elseif input.brake then 0.6
							else 0.32 + 0.25 * math.abs(state.edge),
						tuck = if input.tuck and speed > 24 then 1 else 0.1,
						lean = SkiController.lean,
						air = if state.grounded then 0 else 1,
						speed = speed,
					}
					Effects.update(character, speed, state.skid, state.grounded and state.crashTimer <= 0)
				elseif
					(other == player and SkiController.mode == "ride") or character:GetAttribute("Cabin")
				then
					look = { crouch = 0.05, tuck = 0, lean = 0, air = 0 }
					Effects.update(character, 0, 0, false)
				else
					-- Other skiers: read the pose from how they move.
					local quick = math.clamp((speed - 85) / 30, 0, 1)
					local ground = Mountain.height(root.Position.X, root.Position.Z)
					local low = root.Position.Y - ground < 6
					look = {
						crouch = 0.35 + 0.55 * quick,
						tuck = if low then quick else 0,
						lean = lean,
						air = if low then 0 else 1,
						speed = speed,
					}
					Effects.update(character, speed, math.abs(lean) * 18, low)
				end
				SkierPose.apply(character, look, dt)
			else
				Effects.clear(character)
			end
		end
	end
end)

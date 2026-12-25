--!strict
if not game:IsLoaded() then
	game.Loaded:Wait()
end

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Mountain = require(Shared.Mountain)
local RunTracker = require(Shared.RunTracker)
local SkiPhysics = require(Shared.SkiPhysics)

local Backdrop = require(script.Parent.Backdrop)
local ChaseCamera = require(script.Parent.ChaseCamera)
local Effects = require(script.Parent.Effects)
local Gondola = require(script.Parent.Gondola)
local Hud = require(script.Parent.Hud)
local SkiController = require(script.Parent.SkiController)
local SkierPose = require(script.Parent.SkierPose)

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local toggleSkis = remotes:WaitForChild("ToggleSkis") :: RemoteEvent
local runResult = remotes:WaitForChild("RunResult") :: RemoteEvent

local tracker = RunTracker.new()
local lastRun = "red"
local finished = false
local boarding = false

local function restart(runId: string)
	lastRun = runId
	finished = false
	boarding = false
	Hud.hideResult()
	RunTracker.cancel(tracker)
	SkiController.goToStart(runId)
	ChaseCamera.snap(Vector3.zAxis)
end

-- From the kiosk, the button or the G key: wait for the next cabin, then get in.
local function rideUp()
	local root = SkiController.root()
	if boarding or SkiController.mode == "ride" or not root or root.Position.Z < Config.FinishZ then
		return
	end
	boarding = true
	local cabin, wait = Gondola.nextCabin(Workspace:GetServerTimeNow())
	Hud.toast("Next cabin is arriving")
	task.wait(wait + 0.15)
	if boarding then
		boarding = false
		finished = false
		Hud.hideResult()
		RunTracker.cancel(tracker)
		SkiController.board(cabin)
		Hud.toast(
			if UserInputService.KeyboardEnabled then "Press R to skip the ride" else "Restart skips the ride"
		)
	end
end

Hud.create(player:WaitForChild("PlayerGui"), {
	pickRun = restart,
	rideUp = rideUp,
	restart = function()
		restart(lastRun)
	end,
})
Gondola.create()
task.spawn(Backdrop.create, Workspace)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	local key = input.KeyCode
	if key == Enum.KeyCode.R or key == Enum.KeyCode.ButtonY then
		restart(lastRun)
	elseif key == Enum.KeyCode.F or key == Enum.KeyCode.ButtonB then
		if SkiController.mode ~= "ride" then
			toggleSkis:FireServer()
		end
	elseif key == Enum.KeyCode.G then
		rideUp()
	elseif key == Enum.KeyCode.One then
		restart("blue")
	elseif key == Enum.KeyCode.Two then
		restart("red")
	elseif key == Enum.KeyCode.Three then
		restart("black")
	end
end)

ProximityPromptService.PromptTriggered:Connect(function(prompt, who)
	if who == player and prompt.Name == "Board" then
		rideUp()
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
			SkiController.autoBrake = true
		elseif event.kind == "cancel" and position.Z > Config.FinishZ then
			SkiController.autoBrake = true
			Hud.toast("Wrong finish, run not counted", Config.Palette.dusk)
		end
	end
end

RunService.PostSimulation:Connect(function(dt)
	announce(SkiController.step(dt))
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
		if SkiController.mode == "ride" then Config.Lift.speed else speed,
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
	Gondola.update()
	local root = SkiController.root()
	if not root or not root.Parent then
		return
	end
	if SkiController.mode == "ski" then
		local state = SkiController.state
		local flat = SkiPhysics.forward(state.yaw)
		local forward = (flat - state.up * flat:Dot(state.up)).Unit
		if state.crashTimer > 0 then
			forward = Vector3.new(flat.X, -0.25, flat.Z).Unit
		end
		local middle = state.position + Vector3.new(0, 3, 0)
		ChaseCamera.update(middle, forward, state.velocity, SkiController.lean, dt)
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
			if character:GetAttribute("Skiing") then
				local speed = root.AssemblyLinearVelocity.Magnitude
				local lean = math.asin(math.clamp(-root.CFrame.RightVector.Y, -1, 1))
				local look: SkierPose.Look
				if other == player and SkiController.mode == "ski" then
					local input, state = SkiController.input, SkiController.state
					look = {
						crouch = if input.tuck and speed > 24
							then 0.95
							elseif input.brake then 0.6
							else 0.32 + 0.25 * math.abs(state.edge),
						tuck = if input.tuck and speed > 24 then 1 else 0.1,
						lean = SkiController.lean,
						air = if state.grounded then 0 else 1,
					}
					Effects.update(character, speed, state.skid, state.grounded and state.crashTimer <= 0)
				elseif other == player and SkiController.mode == "ride" then
					look = { crouch = 0.05, tuck = 0, lean = 0, air = 0 }
					Effects.update(character, 0, 0, false)
				else
					-- Other skiers: read the pose from how they move.
					local quick = math.clamp((speed - 85) / 30, 0, 1)
					look = { crouch = 0.35 + 0.55 * quick, tuck = quick, lean = lean, air = 0 }
					local ground = Mountain.height(root.Position.X, root.Position.Z)
					local low = root.Position.Y - ground < 6
					Effects.update(character, speed, math.abs(lean) * 18, low)
				end
				SkierPose.apply(character, look, dt)
			else
				Effects.clear(character)
			end
		end
	end
end)

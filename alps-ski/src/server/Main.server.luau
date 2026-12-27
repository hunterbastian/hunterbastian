--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local LiftPath = require(Shared.LiftPath)
local RunTracker = require(Shared.RunTracker)

local Gear = require(script.Parent.Gear)
local Locker = require(script.Parent.Locker)
local Records = require(script.Parent.Records)
local World = require(script.Parent.World)

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
local toggleSkis = Instance.new("RemoteEvent")
toggleSkis.Name = "ToggleSkis"
toggleSkis.Parent = remotes
local runResult = Instance.new("RemoteEvent")
runResult.Name = "RunResult"
runResult.Parent = remotes
local inCabin = Instance.new("RemoteEvent")
inCabin.Name = "InCabin"
inCabin.Parent = remotes
local prefetch = Instance.new("RemoteEvent")
prefetch.Name = "Prefetch"
prefetch.Parent = remotes
local setGear = Instance.new("RemoteEvent")
setGear.Name = "SetGear"
setGear.Parent = remotes
remotes.Parent = ReplicatedStorage

Players.CharacterAutoLoads = false
Gear.setup()

local ready = false
local trackers: { [Player]: RunTracker.Tracker } = {}
local lastToggle: { [Player]: number } = {}
local lastPrefetch: { [Player]: number } = {}

local function onCharacter(player: Player, character: Model)
	trackers[player] = RunTracker.new()
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	character:WaitForChild("HumanoidRootPart")
	if not player:HasAppearanceLoaded() then
		-- Body scale arrives with the avatar, and sets how high the skier rides.
		local deadline = os.clock() + 6
		while not player:HasAppearanceLoaded() and os.clock() < deadline and character.Parent do
			task.wait()
		end
	end
	if character.Parent then
		Gear.setSkiing(character, true)
	end
	humanoid.Died:Once(function()
		task.wait(2)
		if player.Parent then
			player:LoadCharacterAsync()
		end
	end)
end

local function onPlayer(player: Player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local runs = Instance.new("IntValue")
	runs.Name = "Runs"
	runs.Parent = stats
	stats.Parent = player

	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	task.spawn(Records.load, player)
	task.spawn(Locker.load, player)
	if ready then
		player:LoadCharacterAsync()
	end
end

Players.PlayerAdded:Connect(onPlayer)
Players.PlayerRemoving:Connect(function(player)
	trackers[player] = nil
	lastToggle[player] = nil
	lastPrefetch[player] = nil
	Locker.leave(player)
end)
game:BindToClose(function()
	Locker.finish(Players:GetPlayers())
end)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayer, player)
end

toggleSkis.OnServerEvent:Connect(function(player)
	local now = os.clock()
	if now - (lastToggle[player] or 0) < 0.4 then
		return
	end
	lastToggle[player] = now
	local character = player.Character
	if not character then
		return
	end
	Gear.setSkiing(character, not character:GetAttribute("Skiing"))
end)

setGear.OnServerEvent:Connect(function(player, packed: unknown)
	Locker.set(player, packed, os.clock())
end)
task.spawn(function()
	while task.wait(45) do
		for _, player in Players:GetPlayers() do
			Locker.save(player)
		end
	end
end)

-- Streams in the far end of the mountain before a player is sent there.
prefetch.OnServerEvent:Connect(function(player, station: unknown)
	local now = os.clock()
	if (station ~= "summit" and station ~= "valley") or now - (lastPrefetch[player] or 0) < 0.5 then
		return
	end
	lastPrefetch[player] = now
	local at = LiftPath.platform(station :: LiftPath.Station).Position
	pcall(player.RequestStreamAroundAsync, player, at, 5)
end)

-- Lets every client draw gondola riders inside their cabin. Purely for show.
inCabin.OnServerEvent:Connect(function(player, cabin: unknown)
	local character = player.Character
	if not character or typeof(cabin) ~= "number" then
		return
	end
	local real = cabin % 1 == 0 and cabin >= 1 and cabin <= Config.Lift.cabins
	character:SetAttribute("Cabin", if real then cabin else nil)
end)

-- Official timing. The server watches positions itself, so no client can report a time.
RunService.Heartbeat:Connect(function()
	local now = os.clock()
	for player, tracker in trackers do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local skiing = character and character:GetAttribute("Skiing") and not character:GetAttribute("Cabin")
		if root and skiing then
			for _, event in RunTracker.update(tracker, root.Position, now) do
				if event.kind == "finish" then
					local previous = Records.best(player, event.runId)
					local isBest = Records.submit(player, event.runId, event.time)
					local stats = player:FindFirstChild("leaderstats")
					local runs = stats and stats:FindFirstChild("Runs")
					if runs and runs:IsA("IntValue") then
						runs.Value += 1
					end
					local medal = RunTracker.medal(event.runId, event.time)
					if medal and character then
						-- Everyone nearby sees the winner's arms go up.
						character:SetAttribute("Cheer", Workspace:GetServerTimeNow() + 0.6)
					end
					runResult:FireClient(player, {
						runId = event.runId,
						time = event.time,
						missed = event.missed,
						medal = medal,
						isBest = isBest,
						best = if isBest then event.time else previous,
						previous = previous,
					})
				end
			end
		else
			RunTracker.cancel(tracker)
		end
	end
end)

local started = os.clock()
local world = World.build(function(progress)
	Workspace:SetAttribute("BuildProgress", progress)
end)
Records.start(world)
ready = true
Workspace:SetAttribute("WorldReady", true)
print(string.format("%s: mountain ready in %.1f s", Config.GameName, os.clock() - started))

for _, player in Players:GetPlayers() do
	if not player.Character then
		task.spawn(player.LoadCharacterAsync, player)
	end
end

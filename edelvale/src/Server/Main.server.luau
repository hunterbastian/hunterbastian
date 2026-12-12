--!strict
-- Edelvale server entry point.
-- Builds the valley (or uses a baked one), places edelweiss and forage, starts
-- progression, then lets players in.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("WorldConfig"))
local Environment = require(script.Parent.Environment)
local TerrainBuilder = require(script.Parent.TerrainBuilder)
local Props = require(script.Parent.Props)
local Profiles = require(script.Parent.Profiles)
local Progression = require(script.Parent.Progression)
local Nameplates = require(script.Parent.Nameplates)
local Edelweiss = require(script.Parent.Edelweiss)
local Forage = require(script.Parent.Forage)
local Discovery = require(script.Parent.Discovery)
local DayCycle = require(script.Parent.DayCycle)

Players.CharacterAutoLoads = false
workspace:SetAttribute("WorldReady", false)
workspace:SetAttribute("WorldProgress", 0)

local ready = false

local function spawnPlayer(player: Player)
	if ready and player.Parent then
		local ok, err = pcall(function()
			player:LoadCharacterAsync()
		end)
		if not ok then
			warn("[Edelvale] Couldn't spawn", player.Name, err)
		end
	end
end

local function onPlayer(player: Player)
	player.CharacterAdded:Connect(function(character)
		local humanoid = character:WaitForChild("Humanoid")
		if humanoid:IsA("Humanoid") then
			humanoid.Died:Connect(function()
				task.delay(WorldConfig.RespawnDelay, spawnPlayer, player)
			end)
		end
	end)
	spawnPlayer(player)
end

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
remotes.Parent = ReplicatedStorage

-- Players can arrive while the valley is still being made; they wait on the loading screen.
Progression.start(remotes)
Profiles.start()
Nameplates.start()
Edelweiss.start(remotes)
Players.PlayerAdded:Connect(onPlayer)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayer, player)
end

local started = os.clock()
Environment.apply()
TerrainBuilder.applyPalette()

local world = workspace:FindFirstChild("EdelvaleWorld")
if not (world and workspace:GetAttribute("EdelvaleBaked")) then
	TerrainBuilder.generate(function(p: number)
		workspace:SetAttribute("WorldProgress", p * 0.75)
	end, true)
	world = Props.build(function(p: number)
		workspace:SetAttribute("WorldProgress", 0.75 + p * 0.2)
	end, true)
end
assert(world, "EdelvaleWorld missing")

Props.wire(world)
Edelweiss.spawn(Props.specialSpots(world))
Forage.spawn(remotes)
Discovery.start(remotes)

local spawnLocation = Instance.new("SpawnLocation")
spawnLocation.Name = "Trailhead"
spawnLocation.Size = Vector3.new(6, 1, 6)
spawnLocation.CFrame = Props.spawnCFrame(world) - Vector3.new(0, 2.5, 0)
spawnLocation.Anchored = true
spawnLocation.Transparency = 1
spawnLocation.CanCollide = false
spawnLocation.CanQuery = false
spawnLocation.Duration = 0
spawnLocation.Neutral = true
spawnLocation.Parent = world

DayCycle.start()

workspace:SetAttribute("WorldProgress", 1)
workspace:SetAttribute("WorldReady", true)
ready = true
print(string.format("[Edelvale] Valley ready in %.1fs", os.clock() - started))

for _, player in Players:GetPlayers() do
	if not player.Character then
		spawnPlayer(player)
	end
end

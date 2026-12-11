--[[
	Server: gives every player an invisible creature capsule and keeps it
	sized to their creature.

	Roblox moves the capsule (a Humanoid with only a root part), which gets
	us walking, jumping, physics, networking and the built-in keyboard,
	gamepad and touch controls for free. Each client then draws every
	creature on top of its capsule (see StarterPlayerScripts.Client).

	A player's creature is stored as a small JSON attribute on the Player,
	"CreatureParams" (preset plus four sliders), so every client can build the
	same body. The server validates anything a client sends before storing it.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local HttpService = game:GetService("HttpService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Def = require(Shared:WaitForChild("Def"))
local Body = require(Shared:WaitForChild("Body"))
local TuningDefaults = require(Shared:WaitForChild("TuningDefaults"))

-- Tuning: make sure every value exists as an attribute so it shows up in
-- the Properties panel, even if the project file left some out.
local tuningConfig = ReplicatedStorage:FindFirstChild("Tuning")
if not tuningConfig then
	tuningConfig = Instance.new("Configuration")
	tuningConfig.Name = "Tuning"
	tuningConfig.Parent = ReplicatedStorage
end
for key, value in TuningDefaults do
	if type(tuningConfig:GetAttribute(key)) ~= "number" then
		tuningConfig:SetAttribute(key, value)
	end
end

local function readTuning()
	local t = {}
	for key, value in TuningDefaults do
		local a = tuningConfig:GetAttribute(key)
		t[key] = if type(a) == "number" then a else value
	end
	return t
end

local remotes = ReplicatedStorage:FindFirstChild("Remotes")
if not remotes then
	remotes = Instance.new("Folder")
	remotes.Name = "Remotes"
	remotes.Parent = ReplicatedStorage
end
local setCreature = remotes:FindFirstChild("SetCreature")
if not setCreature then
	setCreature = Instance.new("RemoteEvent")
	setCreature.Name = "SetCreature"
	setCreature.Parent = remotes
end

-- The character every player spawns as: a root part, an invisible head (so
-- Roblox's camera and character code have what they expect) and a Humanoid.
local function buildCharacterTemplate()
	local old = StarterPlayer:FindFirstChild("StarterCharacter")
	if old then
		old:Destroy()
	end
	local model = Instance.new("Model")
	model.Name = "StarterCharacter"

	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 1, 2)
	root.Transparency = 1
	root.CanCollide = true
	root.CFrame = CFrame.new(0, 0, 0)
	root.Parent = model

	local head = Instance.new("Part")
	head.Name = "Head"
	head.Size = Vector3.new(1, 1, 1)
	head.Transparency = 1
	head.CanCollide = false
	head.CanQuery = false
	head.CanTouch = false
	head.Massless = true
	head.CFrame = CFrame.new(0, 1, 0)
	head.Parent = model

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = head
	weld.Parent = root

	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.HipHeight = 2
	humanoid.RequiresNeck = false
	humanoid.BreakJointsOnDeath = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.Parent = model

	model.PrimaryPart = root
	model.Parent = StarterPlayer
end

local function paramsOf(player)
	local raw = player:GetAttribute("CreatureParams")
	if type(raw) == "string" then
		local ok, decoded = pcall(HttpService.JSONDecode, HttpService, raw)
		if ok then
			return Def.sanitize(decoded)
		end
	end
	return Def.defaultParams()
end

-- Size the capsule to the creature: the root rides at the body's height,
-- and walk speed comes from leg length.
local function fitCharacter(player, character)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root then
		return
	end
	local body = Body.build(Def.build(paramsOf(player)), readTuning())
	local w = math.clamp(body.width, 1, 3)
	root.Size = Vector3.new(w, 1, w)
	humanoid.HipHeight = math.max(body.centerY - root.Size.Y / 2, 0.4)
	humanoid.WalkSpeed = body.walkSpeed
end

local function spawnPoint()
	local a = math.random() * math.pi * 2
	local r = 6 + math.random() * 10
	return CFrame.new(math.cos(a) * r, 8, math.sin(a) * r)
end

local lastChange = {}

setCreature.OnServerEvent:Connect(function(player, params)
	local now = os.clock()
	if lastChange[player] and now - lastChange[player] < 0.05 then
		return
	end
	lastChange[player] = now
	local clean = Def.sanitize(params)
	player:SetAttribute("CreatureParams", HttpService:JSONEncode(clean))
	if player.Character then
		fitCharacter(player, player.Character)
	end
end)

local joined = 0
local function onPlayerAdded(player)
	-- give each new player the next preset, so a group starts out varied
	joined += 1
	local preset = Def.PRESET_ORDER[((joined - 1) % #Def.PRESET_ORDER) + 1]
	if player:GetAttribute("CreatureParams") == nil then
		player:SetAttribute("CreatureParams", HttpService:JSONEncode(Def.defaultParams(preset)))
	end

	player.CharacterAdded:Connect(function(character)
		fitCharacter(player, character)
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.Died:Connect(function()
				task.wait(2)
				if player.Parent then
					player:LoadCharacter()
				end
			end)
		end
		task.defer(function()
			if character.Parent then
				character:PivotTo(spawnPoint())
			end
		end)
	end)
	player:LoadCharacter()
end

Players.PlayerRemoving:Connect(function(player)
	lastChange[player] = nil
end)

-- A few rocks to walk past and climb, so steps and foot planting read.
local function buildTestProps()
	if Workspace:FindFirstChild("TestProps") then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "TestProps"
	local rng = Random.new(7)
	local placed = 0
	local guard = 0
	while placed < 70 and guard < 400 do
		guard += 1
		local x, z = rng:NextNumber(-140, 140), rng:NextNumber(-140, 140)
		if math.sqrt(x * x + z * z) > 22 then
			placed += 1
			local rock = Instance.new("Part")
			rock.Name = "Rock"
			rock.Anchored = true
			rock.Material = Enum.Material.Slate
			local s = rng:NextNumber(1.2, 5)
			rock.Size = Vector3.new(s * rng:NextNumber(0.8, 1.4), s * rng:NextNumber(0.35, 0.8), s * rng:NextNumber(0.8, 1.4))
			rock.CFrame = CFrame.new(x, rock.Size.Y * 0.3, z)
				* CFrame.Angles(rng:NextNumber(-0.25, 0.25), rng:NextNumber(0, math.pi * 2), rng:NextNumber(-0.25, 0.25))
			local shade = rng:NextNumber(0.55, 0.72)
			rock.Color = Color3.new(shade, shade * 0.97, shade * 0.9)
			rock.TopSurface = Enum.SurfaceType.Smooth
			rock.BottomSurface = Enum.SurfaceType.Smooth
			rock.Parent = folder
		end
	end
	-- a low ramp and some steps to test uneven ground
	local ramp = Instance.new("WedgePart")
	ramp.Name = "Ramp"
	ramp.Anchored = true
	ramp.Size = Vector3.new(12, 3, 16)
	ramp.CFrame = CFrame.new(0, 1.5, -34)
	ramp.Material = Enum.Material.Sandstone
	ramp.Color = Color3.fromRGB(214, 196, 158)
	ramp.Parent = folder
	for i = 1, 4 do
		local step = Instance.new("Part")
		step.Name = "Step"
		step.Anchored = true
		step.Size = Vector3.new(12, 0.6 * i, 3)
		step.CFrame = CFrame.new(18, 0.3 * i, -26 - i * 3)
		step.Material = Enum.Material.Sandstone
		step.Color = Color3.fromRGB(205, 186, 148)
		step.TopSurface = Enum.SurfaceType.Smooth
		step.Parent = folder
	end
	folder.Parent = Workspace
end

buildCharacterTemplate()
buildTestProps()
Players.CharacterAutoLoads = false
Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

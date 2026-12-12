--!strict
-- Edelweiss: the flowers and who has picked which. Every player can find every flower;
-- each pick is saved in the player's profile and is worth XP.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WorldConfig = require(Shared:WaitForChild("WorldConfig"))
local HeightField = require(Shared:WaitForChild("HeightField"))
local Scatter = require(Shared:WaitForChild("Scatter"))
local Profiles = require(script.Parent.Profiles)
local Progression = require(script.Parent.Progression)

local Edelweiss = {}

export type Spot = { cframe: CFrame, where: string }

local PETAL = Color3.fromRGB(246, 246, 238)
local CENTER = Color3.fromRGB(226, 206, 132)
local STEM = Color3.fromRGB(122, 146, 104)
local LEAF = Color3.fromRGB(62, 92, 66)

local total = WorldConfig.EdelweissCount
local whereById: { [number]: string } = {}
local pickedEvent: RemoteEvent
local getState: RemoteFunction

----------------------------------------------------------------------------
-- The flower
----------------------------------------------------------------------------

local function piece(parent: Instance, size: Vector3, cf: CFrame, color: Color3, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Material = Enum.Material.Fabric -- edelweiss are fuzzy
	p.Color = color
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.CFrame = cf
	p.Parent = parent
	return p
end

local function buildFlower(): Model
	local model = Instance.new("Model")
	model.Name = "Edelweiss"
	local s = 1.5 -- a touch larger than life so they can be spotted in the grass
	local headY = 1.45 * s

	piece(model, Vector3.new(1.4 * s, 0.14 * s, 0.14 * s), CFrame.new(0, 0.7 * s, 0) * CFrame.Angles(0, 0, math.rad(90)), STEM, Enum.PartType.Cylinder)
	for _, a in { 0.4, 3.4 } do
		piece(model, Vector3.new(0.16 * s, 0.05 * s, 0.6 * s), CFrame.new(0, 0.35 * s, 0) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -0.25 * s) * CFrame.Angles(math.rad(35), 0, 0), STEM)
	end
	-- a dark rosette of leaves at the base, so the white flower stands out against the snow
	for i = 0, 5 do
		local cf = CFrame.new(0, 0.06 * s, 0) * CFrame.Angles(0, i / 6 * math.pi * 2 + 0.3, 0) * CFrame.new(0, 0, -0.3 * s) * CFrame.Angles(math.rad(-6), 0, 0)
		piece(model, Vector3.new(0.24 * s, 0.05 * s, 0.6 * s), cf, LEAF)
	end

	local head = CFrame.new(0, headY, 0)
	for i = 0, 7 do
		local cf = head * CFrame.Angles(0, i / 8 * math.pi * 2, 0) * CFrame.new(0, 0, -0.38 * s) * CFrame.Angles(math.rad(14), 0, 0)
		piece(model, Vector3.new(0.26 * s, 0.07 * s, 0.62 * s), cf, PETAL)
	end
	for i = 0, 5 do
		local cf = head * CFrame.Angles(0, (i + 0.5) / 6 * math.pi * 2, 0) * CFrame.new(0, 0.04 * s, -0.22 * s) * CFrame.Angles(math.rad(28), 0, 0)
		piece(model, Vector3.new(0.2 * s, 0.06 * s, 0.36 * s), cf, PETAL)
	end

	local core = piece(model, Vector3.new(0.42, 0.42, 0.42) * s, head * CFrame.new(0, 0.06 * s, 0), CENTER, Enum.PartType.Ball)
	core.Name = "Core"
	-- No PrimaryPart: it would override WorldPivot, and the pivot must stay at the stem's base.

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 248, 225)
	light.Range = 8
	light.Brightness = 0.9
	light.Parent = core

	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Name = "Sparkles"
	sparkles.Rate = 2
	sparkles.Lifetime = NumberRange.new(1.5, 2.5)
	sparkles.Speed = NumberRange.new(0.5, 1)
	sparkles.SpreadAngle = Vector2.new(40, 40)
	sparkles.Acceleration = Vector3.new(0, 0.6, 0)
	sparkles.LightEmission = 1
	sparkles.Color = ColorSequence.new(Color3.fromRGB(255, 250, 220), Color3.fromRGB(255, 220, 140))
	sparkles.Size = NumberSequence.new(0.18, 0)
	sparkles.Parent = core

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PickPrompt"
	prompt.ActionText = "Pick"
	prompt.ObjectText = "Edelweiss"
	prompt.HoldDuration = 0.35
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = core

	model.WorldPivot = CFrame.new()
	return model
end

----------------------------------------------------------------------------
-- Rewards
----------------------------------------------------------------------------

-- A ring of tiny edelweiss for anyone who finds them all.
local function addCrown(character: Model)
	local head = character:WaitForChild("Head", 10)
	if not (head and head:IsA("BasePart")) or character:FindFirstChild("EdelweissCrown") then
		return
	end
	local crown = Instance.new("Model")
	crown.Name = "EdelweissCrown"
	local radius = math.max(head.Size.X, head.Size.Z) * 0.52
	local lift = head.Size.Y * 0.32
	for i = 0, 9 do
		local a = i / 10 * math.pi * 2
		local cf = head.CFrame * CFrame.new(math.cos(a) * radius, lift, math.sin(a) * radius)
		for _, layer in { { size = 0.38, color = PETAL, lift = 0 }, { size = 0.18, color = CENTER, lift = 0.13 } } do
			local bloom = Instance.new("Part")
			bloom.Shape = Enum.PartType.Ball
			bloom.Size = Vector3.one * layer.size
			bloom.Color = layer.color
			bloom.Material = Enum.Material.Fabric
			bloom.CFrame = cf * CFrame.new(0, layer.lift, 0)
			bloom.Anchored = false
			bloom.Massless = true
			bloom.CanCollide = false
			bloom.CanQuery = false
			bloom.CanTouch = false
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = head
			weld.Part1 = bloom
			weld.Parent = bloom
			bloom.Parent = crown
		end
	end
	crown.Parent = character
end

----------------------------------------------------------------------------
-- Player state
----------------------------------------------------------------------------

local function countOf(set: { [number]: boolean }): number
	local n = 0
	for _ in set do
		n += 1
	end
	return n
end

local function refresh(player: Player)
	local profile = Profiles.get(player)
	if not profile then
		return
	end
	local count = countOf(profile.edelweiss)
	player:SetAttribute("Edelweiss", count)
	if count >= total and not player:GetAttribute("Crowned") then
		player:SetAttribute("Crowned", true)
		if player.Character then
			task.spawn(addCrown, player.Character)
		end
	end
end

local function pick(player: Player, id: number, model: Model)
	local profile = Profiles.get(player)
	if not profile or profile.edelweiss[id] then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return
	end
	if (root.Position - model:GetPivot().Position).Magnitude > 18 then
		return -- too far away to have really picked it
	end
	profile.edelweiss[id] = true
	Profiles.markDirty(player)
	local count = countOf(profile.edelweiss)
	pickedEvent:FireClient(player, id, count, total, whereById[id])
	refresh(player)
	Progression.award(player, WorldConfig.Xp.Edelweiss, "Edelweiss")
end

----------------------------------------------------------------------------
-- Public API
----------------------------------------------------------------------------

function Edelweiss.start(remotes: Folder)
	pickedEvent = Instance.new("RemoteEvent")
	pickedEvent.Name = "EdelweissPicked"
	pickedEvent.Parent = remotes
	getState = Instance.new("RemoteFunction")
	getState.Name = "GetEdelweiss"
	getState.Parent = remotes

	getState.OnServerInvoke = function(player: Player)
		local ids = {}
		local profile = Profiles.waitFor(player, 20)
		if profile then
			for id in profile.edelweiss do
				table.insert(ids, id)
			end
		end
		return { ids = ids, total = total }
	end

	local function watch(player: Player)
		player.CharacterAdded:Connect(function(character)
			if player:GetAttribute("Crowned") then
				addCrown(character)
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Profiles.Loaded:Connect(function(player: Player)
		refresh(player)
	end)
end

-- Places every flower: the scattered ones plus the hand-placed special spots.
function Edelweiss.spawn(specialSpots: { Spot })
	local old = workspace:FindFirstChild("Edelweiss")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Edelweiss"

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	params.IgnoreWater = true

	local list: { { id: number, cframe: CFrame, where: string } } = {}
	local plan = Scatter.plan()
	for _, f in plan.flowers do
		local hit = workspace:Raycast(Vector3.new(f.x, 900, f.z), Vector3.new(0, -1200, 0), params)
		local y = if hit then hit.Position.Y else HeightField.height(f.x, f.z)
		table.insert(list, { id = f.id, cframe = CFrame.new(f.x, y - 0.15, f.z), where = f.where })
	end
	for i, spot in specialSpots do
		table.insert(list, { id = #plan.flowers + i, cframe = spot.cframe, where = spot.where })
	end

	local template = buildFlower()
	for _, f in list do
		local model = template:Clone()
		model.Name = string.format("Edelweiss_%02d", f.id)
		model:SetAttribute("Id", f.id)
		model:SetAttribute("Where", f.where)
		model:PivotTo(f.cframe * CFrame.Angles(0, f.id * 2.399, 0))
		local prompt = model:FindFirstChild("PickPrompt", true)
		if prompt and prompt:IsA("ProximityPrompt") then
			local id = f.id
			prompt.Triggered:Connect(function(player: Player)
				pick(player, id, model)
			end)
		end
		whereById[f.id] = f.where
		model.Parent = folder
	end
	folder.Parent = workspace

	total = #list
	workspace:SetAttribute("EdelweissTotal", total)
	for _, player in Players:GetPlayers() do
		refresh(player)
	end
end

return Edelweiss

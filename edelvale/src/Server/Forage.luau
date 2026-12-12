--!strict
-- Forage: chanterelles in the woods and blue gentians on meadows and ridges.
-- Gathering one is worth XP; it regrows for that player after a while.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WorldConfig = require(Shared:WaitForChild("WorldConfig"))
local HeightField = require(Shared:WaitForChild("HeightField"))
local Scatter = require(Shared:WaitForChild("Scatter"))
local Profiles = require(script.Parent.Profiles)
local Progression = require(script.Parent.Progression)

local Forage = {}

local LABELS: { [string]: string } = { Chanterelle = "Chanterelles", Gentian = "Gentian" }
local XP: { [string]: number } = { Chanterelle = WorldConfig.Xp.Chanterelle, Gentian = WorldConfig.Xp.Gentian }

local function piece(parent: Instance, shape: Enum.PartType, size: Vector3, cf: CFrame, color: Color3): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Material = Enum.Material.Fabric
	p.Shape = shape
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Parent = parent
	return p
end

local CYL, BALL = Enum.PartType.Cylinder, Enum.PartType.Ball
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90)) -- cylinders run along X; stand them up

local function core(model: Model, kind: string, height: number)
	local c = piece(model, Enum.PartType.Block, Vector3.new(0.5, 0.5, 0.5), CFrame.new(0, height, 0), Color3.new(1, 1, 1))
	c.Name = "Core"
	c.Transparency = 1
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "ForagePrompt"
	prompt.ActionText = "Forage"
	prompt.ObjectText = LABELS[kind] or kind
	prompt.HoldDuration = 0.8
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = c
	-- No PrimaryPart: it would override WorldPivot, and the pivot must stay at ground level.
end

-- A little cluster of golden chanterelles.
local function buildChanterelle(): Model
	local model = Instance.new("Model")
	model.Name = "Chanterelle"
	local stem = Color3.fromRGB(236, 214, 170)
	local cap = Color3.fromRGB(230, 156, 52)
	for i, m in {
		{ x = 0, z = 0, h = 1.1, d = 1.5 },
		{ x = 0.9, z = 0.5, h = 0.8, d = 1.1 },
		{ x = -0.7, z = 0.7, h = 0.65, d = 0.9 },
		{ x = 0.2, z = -0.9, h = 0.55, d = 0.8 },
	} do
		local base = CFrame.new(m.x, 0, m.z) * CFrame.Angles(math.rad((i % 2) * 8 - 4), i, 0)
		piece(model, CYL, Vector3.new(m.h, m.d * 0.3, m.d * 0.3), base * CFrame.new(0, m.h / 2, 0) * UPRIGHT, stem)
		piece(model, CYL, Vector3.new(m.d * 0.18, m.d, m.d), base * CFrame.new(0, m.h, 0) * UPRIGHT, cap)
		piece(model, BALL, Vector3.one * m.d * 0.5, base * CFrame.new(0, m.h + 0.05, 0), cap)
	end
	core(model, "Chanterelle", 1)
	model.WorldPivot = CFrame.new()
	return model
end

-- A clump of deep-blue trumpet gentians.
local function buildGentian(): Model
	local model = Instance.new("Model")
	model.Name = "Gentian"
	local green = Color3.fromRGB(96, 136, 72)
	local blue = Color3.fromRGB(46, 80, 196)
	local throat = Color3.fromRGB(150, 176, 238)
	for i, f in {
		{ x = 0, z = 0, h = 1.2 },
		{ x = 0.7, z = 0.4, h = 0.95 },
		{ x = -0.6, z = 0.5, h = 1.05 },
	} do
		local base = CFrame.new(f.x, 0, f.z) * CFrame.Angles(math.rad(6 - i * 4), i * 2, 0)
		piece(model, CYL, Vector3.new(f.h, 0.12, 0.12), base * CFrame.new(0, f.h / 2, 0) * UPRIGHT, green)
		-- a slim tube that flares into five pointed lobes
		piece(model, CYL, Vector3.new(0.6, 0.34, 0.34), base * CFrame.new(0, f.h + 0.3, 0) * UPRIGHT, blue)
		for k = 0, 4 do
			local lobe = base * CFrame.new(0, f.h + 0.58, 0) * CFrame.Angles(0, k / 5 * math.pi * 2, 0) * CFrame.new(0, 0, -0.2) * CFrame.Angles(math.rad(40), 0, 0)
			piece(model, Enum.PartType.Block, Vector3.new(0.24, 0.05, 0.36), lobe * CFrame.new(0, 0, -0.12), blue)
		end
		piece(model, BALL, Vector3.one * 0.22, base * CFrame.new(0, f.h + 0.56, 0), throat)
	end
	for _, a in { 0.3, 2.4, 4.2 } do
		piece(model, Enum.PartType.Block, Vector3.new(0.18, 0.06, 0.7), CFrame.Angles(0, a, 0) * CFrame.new(0, 0.15, -0.35) * CFrame.Angles(math.rad(25), 0, 0), green)
	end
	core(model, "Gentian", 1)
	model.WorldPivot = CFrame.new()
	return model
end

function Forage.spawn(remotes: Folder)
	local foragedEvent = Instance.new("RemoteEvent")
	foragedEvent.Name = "Foraged"
	foragedEvent.Parent = remotes

	local old = workspace:FindFirstChild("Forage")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Forage"

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	params.IgnoreWater = true

	local templates: { [string]: Model } = { Chanterelle = buildChanterelle(), Gentian = buildGentian() }
	local cooldowns: { [Player]: { [number]: number } } = {}
	local respawn = WorldConfig.ForageRespawnSeconds

	for _, node in Scatter.plan().forage do
		local hit = workspace:Raycast(Vector3.new(node.x, 900, node.z), Vector3.new(0, -1200, 0), params)
		local y = if hit then hit.Position.Y else HeightField.height(node.x, node.z)
		local model = templates[node.kind]:Clone()
		model.Name = string.format("Forage_%02d", node.id)
		model:SetAttribute("Id", node.id)
		model:SetAttribute("Kind", node.kind)
		model:PivotTo(CFrame.new(node.x, y - 0.1, node.z) * CFrame.Angles(0, node.id * 1.7, 0))
		model:ScaleTo(1.35)

		local prompt = model:FindFirstChild("ForagePrompt", true)
		if prompt and prompt:IsA("ProximityPrompt") then
			local id, kind = node.id, node.kind
			prompt.Triggered:Connect(function(player: Player)
				local profile = Profiles.get(player)
				local mine = cooldowns[player]
				if not mine then
					mine = {}
					cooldowns[player] = mine
				end
				if not profile or (mine[id] and os.clock() < mine[id]) then
					return
				end
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart")
				if not (root and root:IsA("BasePart")) or (root.Position - model:GetPivot().Position).Magnitude > 16 then
					return
				end
				mine[id] = os.clock() + respawn
				profile.foraged[kind] = (profile.foraged[kind] or 0) + 1
				Profiles.markDirty(player)
				foragedEvent:FireClient(player, id, respawn)
				Progression.award(player, XP[kind] or 10, LABELS[kind] or kind)
			end)
		end
		model.Parent = folder
	end
	folder.Parent = workspace

	Players.PlayerRemoving:Connect(function(player)
		cooldowns[player] = nil
	end)
end

return Forage

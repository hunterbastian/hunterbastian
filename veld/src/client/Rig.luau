--[[
	Rig: one creature's parts in the world, driven by shared/Motion.

	Every part is anchored and non-colliding; the player's invisible capsule
	does the physics. Each frame the rig reads the capsule, works out the
	ground point and heading under it, asks Motion for a pose and moves all
	parts in one BulkMoveTo call.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Def = require(Shared:WaitForChild("Def"))
local Body = require(Shared:WaitForChild("Body"))
local Motion = require(Shared:WaitForChild("Motion"))

local Rig = {}
Rig.__index = Rig

local function makePart(spec)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = true
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Color = Color3.fromHex(spec.color)
	if spec.shape == "ball" then
		p.Shape = Enum.PartType.Ball
		p.Size = Vector3.new(spec.size.X, spec.size.X, spec.size.X)
	elseif spec.shape == "cyl" then
		p.Shape = Enum.PartType.Cylinder -- Roblox cylinders run along X
		p.Size = spec.size
	else
		p.Size = spec.size
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere -- stretches to the part's size
		mesh.Parent = p
	end
	return p
end

function Rig.new(name: string, params, container: Instance, tuning)
	local self = setmetatable({}, Rig)
	self.params = Def.sanitize(params)
	self.def = Def.build(self.params)
	self.body = Body.build(self.def, tuning)
	self.motion = Motion.new(self.body)
	self.model = Instance.new("Model")
	self.model.Name = name
	self.parts = table.create(#self.body.parts)
	for i, spec in self.body.parts do
		local p = makePart(spec)
		p.Name = if i < self.body.eyeStart then "Body" elseif i < self.body.legStart then "Eye" else "Leg"
		p.Parent = self.model
		self.parts[i] = p
	end
	self.model.Parent = container
	return self
end

-- The ground point under the capsule, facing its heading.
function Rig.rootOf(character: Model): CFrame?
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then
		return nil
	end
	local cf = root.CFrame
	local floorY = cf.Position.Y - humanoid.HipHeight - root.Size.Y / 2
	local look = cf.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	return CFrame.new(cf.Position.X, floorY, cf.Position.Z) * CFrame.Angles(0, yaw, 0)
end

function Rig:update(dt: number, character: Model, groundAt, tuning)
	local rootCF = Rig.rootOf(character)
	if not rootCF then
		return
	end
	local out = self.motion:update(dt, rootCF, groundAt, tuning)
	Workspace:BulkMoveTo(self.parts, out, Enum.BulkMoveMode.FireCFrameChanged)
end

function Rig:destroy()
	self.model:Destroy()
end

return Rig

--!strict
-- Puts skis and poles on a character, and takes them off.
-- Built on the server so everyone sees them.

local PhysicsService = game:GetService("PhysicsService")

local Gear = {}

Gear.Group = "Skiers"

local TOP_SHEETS = {
	Color3.fromRGB(255, 122, 61),
	Color3.fromRGB(236, 232, 222),
	Color3.fromRGB(64, 116, 140),
	Color3.fromRGB(226, 184, 92),
	Color3.fromRGB(116, 142, 122),
}
local DARK = Color3.fromRGB(28, 32, 38)

function Gear.setup()
	-- Skiers are moved by the ski controller, so the engine must not also push them
	-- around. Players still pass through each other rather than causing pile-ups.
	PhysicsService:RegisterCollisionGroup(Gear.Group)
	PhysicsService:CollisionGroupSetCollidable(Gear.Group, "Default", false)
	PhysicsService:CollisionGroupSetCollidable(Gear.Group, Gear.Group, false)
end

local function piece(
	parent: Instance,
	name: string,
	size: Vector3,
	color: Color3,
	to: BasePart,
	offset: CFrame
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Massless = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CollisionGroup = Gear.Group
	part.CFrame = to.CFrame * offset
	local weld = Instance.new("Weld")
	weld.Part0 = to
	weld.Part1 = part
	weld.C0 = offset
	weld.Parent = part
	part.Parent = parent
	return part
end

local function setGroup(character: Model, group: string)
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.CollisionGroup = group
		end
	end
end

function Gear.equip(character: Model, colorSeed: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or character:FindFirstChild("Skis") then
		return
	end
	local color = TOP_SHEETS[colorSeed % #TOP_SHEETS + 1]
	local model = Instance.new("Model")
	model.Name = "Skis"

	local sole = -(humanoid.HipHeight + root.Size.Y / 2)
	local stance = root.Size.X * 0.27
	for side = -1, 1, 2 do
		local name = if side == -1 then "Left" else "Right"
		local bed = CFrame.new(side * stance, sole + 0.09, 0)
		piece(model, name .. "Ski", Vector3.new(0.42, 0.12, 6.2), color, root, bed)
		piece(model, name .. "Binding", Vector3.new(0.46, 0.14, 1.6), DARK, root, bed * CFrame.new(0, 0.1, 0))
		-- Upturned tip.
		local tip = bed * CFrame.new(0, 0, -3.05) * CFrame.Angles(0.42, 0, 0) * CFrame.new(0, 0, -0.36)
		piece(model, name .. "Tip", Vector3.new(0.4, 0.1, 0.8), color, root, tip)

		local hand = character:FindFirstChild(name .. "Hand") :: BasePart?
		if hand then
			local grip = CFrame.Angles(math.rad(-58), 0, 0)
			piece(model, name .. "Grip", Vector3.new(0.2, 0.7, 0.2), DARK, hand, grip)
			piece(model, name .. "Pole", Vector3.new(0.11, 4, 0.11), color, hand, grip * CFrame.new(0, -2, 0))
			piece(
				model,
				name .. "Basket",
				Vector3.new(0.5, 0.08, 0.5),
				DARK,
				hand,
				grip * CFrame.new(0, -3.7, 0)
			)
		end
	end

	-- Effects on each client hang from these.
	local tails = Instance.new("Attachment")
	tails.Name = "SkiTails"
	tails.Position = Vector3.new(0, sole + 0.1, 1.6)
	tails.Parent = root
	model.Parent = character

	setGroup(character, Gear.Group)
	character:SetAttribute("Skiing", true)
end

function Gear.remove(character: Model)
	character:SetAttribute("Skiing", false)
	local model = character:FindFirstChild("Skis")
	if model then
		model:Destroy()
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	local tails = root and root:FindFirstChild("SkiTails")
	if tails then
		tails:Destroy()
	end
	setGroup(character, "Default")
end

return Gear

--!strict
-- Skis on or off. What everyone wears is drawn by each client (see SkierGear); the
-- server only decides who is skiing and keeps skiers from bumping into things twice.

local PhysicsService = game:GetService("PhysicsService")

local Gear = {}

Gear.Group = "Skiers"

function Gear.setup()
	-- Skiers are moved by the ski controller, so the engine must not also push them
	-- around. Players still pass through each other rather than causing pile-ups.
	PhysicsService:RegisterCollisionGroup(Gear.Group)
	PhysicsService:CollisionGroupSetCollidable(Gear.Group, "Default", false)
	PhysicsService:CollisionGroupSetCollidable(Gear.Group, Gear.Group, false)
end

function Gear.setSkiing(character: Model, skiing: boolean)
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.CollisionGroup = if skiing then Gear.Group else "Default"
		end
	end
	character:SetAttribute("Skiing", skiing)
end

return Gear

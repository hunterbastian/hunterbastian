--!strict
-- Breath: in the cold, everyone's breath clouds in front of their face every few seconds, a
-- little faster when they're running. Indoors, where it's warm, it stops. Runs on each
-- player's own machine for every character nearby.

local Players = game:GetService("Players")

local camera = workspace.CurrentCamera

local RANGE = 70 -- studs from the camera
local CHECK_EVERY = 0.25

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function makeEmitter(head: BasePart): ParticleEmitter
	local mouth = Instance.new("Attachment")
	mouth.Name = "Breath"
	mouth.CFrame = CFrame.new(0, -0.25, -0.65) -- just in front of the face
	mouth.Parent = head

	local puff = Instance.new("ParticleEmitter")
	puff.Name = "BreathPuff"
	puff.Texture = "rbxasset://textures/particles/smoke_main.dds"
	puff.Color = ColorSequence.new(Color3.fromRGB(238, 243, 250))
	puff.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1.3) })
	puff.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.5),
		NumberSequenceKeypoint.new(0.35, 0.65),
		NumberSequenceKeypoint.new(1, 1),
	})
	puff.Lifetime = NumberRange.new(1.2, 1.8)
	puff.Speed = NumberRange.new(1.2, 2.2)
	puff.SpreadAngle = Vector2.new(15, 15)
	puff.Drag = 2
	puff.Acceleration = Vector3.new(0, 0.4, 0)
	puff.Rotation = NumberRange.new(0, 360)
	puff.RotSpeed = NumberRange.new(-30, 30)
	puff.LightInfluence = 0.7
	puff.EmissionDirection = Enum.NormalId.Front
	puff.Rate = 0 -- puffs are emitted by hand, one breath at a time
	puff.Parent = mouth
	return puff
end

type Breather = { puff: ParticleEmitter, nextAt: number }
local breathers: { [Model]: Breather } = {}

local function watch(player: Player)
	player.CharacterRemoving:Connect(function(character: Model)
		breathers[character] = nil
	end)
end
for _, player in Players:GetPlayers() do
	watch(player)
end
Players.PlayerAdded:Connect(watch)

-- Under a roof (or anything that isn't open sky) it's warm enough not to see your breath.
local function indoors(head: BasePart, character: Model): boolean
	rayParams.FilterDescendantsInstances = { character }
	local hit = workspace:Raycast(head.Position, Vector3.new(0, 30, 0), rayParams)
	return hit ~= nil and hit.Instance ~= workspace.Terrain
end

while true do
	local now = os.clock()
	local eye = camera.CFrame.Position
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local head = character and character:FindFirstChild("Head")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not (character and head and head:IsA("BasePart") and humanoid) or humanoid.Health <= 0 then
			continue
		end
		if (head.Position - eye).Magnitude > RANGE then
			continue
		end
		local b = breathers[character]
		if not b then
			b = { puff = makeEmitter(head), nextAt = now + math.random() * 3 }
			breathers[character] = b
		end
		if now >= b.nextAt then
			local running = humanoid.MoveDirection.Magnitude > 0.1 and humanoid.WalkSpeed > 20
			b.nextAt = now + (if running then 1.4 + math.random() * 0.5 else 2.6 + math.random() * 1.0)
			if not indoors(head, character) then
				b.puff:Emit(4)
			end
		end
	end
	task.wait(CHECK_EVERY)
end

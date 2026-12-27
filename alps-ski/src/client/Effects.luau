--!strict
-- Snow spray, tracks in the snow, and wind. Uses only files that ship with Roblox.

local SoundService = game:GetService("SoundService")

local FrameBudget = require(script.Parent.FrameBudget)

local Effects = {}

type Kit = { spray: ParticleEmitter, tracks: { Trail }, parts: { Instance } }
local kits: { [Model]: Kit } = {}

local function build(character: Model): Kit?
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local tails = root and root:FindFirstChild("SkiTails") :: Attachment?
	if not root or not tails then
		return nil
	end
	local parts: { Instance } = {}

	local spray = Instance.new("ParticleEmitter")
	spray.Texture = "rbxasset://textures/particles/smoke_main.dds"
	spray.Color = ColorSequence.new(Color3.fromRGB(248, 251, 255))
	spray.LightInfluence = 1
	spray.Lifetime = NumberRange.new(0.35, 0.8)
	spray.Speed = NumberRange.new(6, 16)
	spray.SpreadAngle = Vector2.new(38, 38)
	spray.Acceleration = Vector3.new(0, -22, 0)
	spray.Rotation = NumberRange.new(0, 360)
	spray.VelocityInheritance = 0.35
	spray.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.7),
		NumberSequenceKeypoint.new(1, 3.4),
	})
	spray.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	spray.Rate = 0
	spray.Parent = tails
	table.insert(parts, spray)

	local tracks = {}
	local stance = root.Size.X * 0.27
	for side = -1, 1, 2 do
		local ends = {}
		for edge = -1, 1, 2 do
			local attachment = Instance.new("Attachment")
			attachment.Position = Vector3.new(side * stance + edge * 0.24, tails.Position.Y, 2.2)
			attachment.Parent = root
			table.insert(ends, attachment)
			table.insert(parts, attachment)
		end
		local trail = Instance.new("Trail")
		trail.Attachment0 = ends[1]
		trail.Attachment1 = ends[2]
		trail.Color = ColorSequence.new(Color3.fromRGB(150, 176, 204))
		trail.Transparency = NumberSequence.new(0.45, 1)
		trail.LightInfluence = 1
		trail.Lifetime = 6
		trail.MinLength = 0.6
		trail.FaceCamera = false
		trail.Enabled = false
		trail.Parent = root
		table.insert(tracks, trail)
		table.insert(parts, trail)
	end
	local kit = { spray = spray, tracks = tracks, parts = parts }
	kits[character] = kit
	return kit
end

function Effects.update(character: Model, speed: number, skid: number, grounded: boolean)
	local kit = kits[character]
	if kit and not kit.spray:IsDescendantOf(character) then
		Effects.clear(character)
		kit = nil :: any
	end
	kit = kit or build(character) :: any
	if not kit then
		return
	end
	for _, trail in kit.tracks do
		trail.Enabled = grounded
	end
	if grounded and speed > 8 then
		kit.spray.Rate = math.clamp(speed * 0.25 + skid * 5, 0, 220) * FrameBudget.level / 3
	else
		kit.spray.Rate = 0
	end
end

function Effects.burst(character: Model, count: number)
	local kit = kits[character] or build(character)
	if kit then
		kit.spray:Emit(count)
	end
end

function Effects.clear(character: Model)
	local kit = kits[character]
	if kit then
		kits[character] = nil
		for _, part in kit.parts do
			part:Destroy()
		end
	end
end

local function loop(name: string, id: string): Sound
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = id
	sound.Looped = true
	sound.Volume = 0
	sound.Parent = SoundService
	sound:Play()
	return sound
end

local wind: Sound? = nil
local carve: Sound? = nil

-- Borrows the stock falling sound, which is a clean rush of air, from the character.
function Effects.bindSound(root: BasePart)
	if wind then
		return
	end
	local falling = root:WaitForChild("FreeFalling", 5)
	local id = if falling and falling:IsA("Sound")
		then falling.SoundId
		else "rbxasset://sounds/action_falling.ogg"
	wind = loop("Wind", id)
	carve = loop("Carve", id)
end

function Effects.sound(speed: number, skid: number, grounded: boolean, dt: number)
	if not wind or not carve then
		return
	end
	local t = 1 - math.exp(-7 * dt)
	local rush = math.clamp(speed / 150, 0, 1)
	wind.Volume += (0.04 + rush * rush * 0.75 - wind.Volume) * t
	wind.PlaybackSpeed = 0.7 + rush * 0.6
	local scrape = if grounded then math.clamp(speed / 500 + skid / 45, 0, 0.5) else 0
	carve.Volume += (scrape - carve.Volume) * t
	carve.PlaybackSpeed = 2.3 + rush * 0.5
end

return Effects

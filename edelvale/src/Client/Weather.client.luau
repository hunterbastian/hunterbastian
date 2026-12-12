--!strict
-- Weather: snow drifting down around the camera, pushed about by a slow, gusting wind; wisps of
-- snow blowing low across the ground on the gusts; diamond dust (tiny ice crystals) glinting in
-- the cold air; and the sound of the wind. Under a roof all of it stops and the wind drops to a
-- murmur.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local camera = workspace.CurrentCamera
local player = Players.LocalPlayer

local RATE = 340
local WIND_OUTSIDE, WIND_INSIDE = 0.4, 0.08
local HEIGHT = 32 -- flakes start this far above the camera and fall past it
local UPWIND = Vector3.new(-14, 0, -7) -- the wind carries flakes this way, so start them upwind
local WIND_DIR = Vector3.new(1, 0, 0.5).Unit -- the way the wind blows

local function emitterHost(name: string, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = size
	return part
end

local cloud = Instance.new("Part")
cloud.Name = "Snowfall"
cloud.Anchored = true
cloud.CanCollide = false
cloud.CanQuery = false
cloud.CanTouch = false
cloud.CastShadow = false
cloud.Transparency = 1
cloud.Size = Vector3.new(110, 1, 110)

local snow = Instance.new("ParticleEmitter")
snow.Name = "Snow"
snow.Texture = "rbxasset://textures/particles/smoke_main.dds" -- soft round flakes
snow.Shape = Enum.ParticleEmitterShape.Box
snow.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
snow.EmissionDirection = Enum.NormalId.Bottom
snow.Rate = RATE
snow.Lifetime = NumberRange.new(6, 8)
snow.Speed = NumberRange.new(7, 10) -- no drag, so they keep falling all the way down
snow.SpreadAngle = Vector2.new(20, 20)
snow.Rotation = NumberRange.new(0, 360)
snow.RotSpeed = NumberRange.new(-60, 60)
snow.Size = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.4),
	NumberSequenceKeypoint.new(1, 0.5),
})
-- The soft texture is mostly see-through already, so the flakes themselves stay fully opaque.
snow.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.08, 0),
	NumberSequenceKeypoint.new(0.9, 0.1),
	NumberSequenceKeypoint.new(1, 1),
})
snow.Color = ColorSequence.new(Color3.fromRGB(245, 248, 255))
snow.LightInfluence = 0.6
snow.LightEmission = 0.5
snow.Brightness = 1.5
snow.Parent = cloud
cloud.Parent = workspace -- created by this LocalScript, so it exists only for this player

-- Blowing snow: faint, flat wisps streaming low over the ground, thicker when the wind gusts.
local drift = emitterHost("BlowingSnow", Vector3.new(50, 1, 50))
local wisps = Instance.new("ParticleEmitter")
wisps.Name = "Wisps"
wisps.Texture = "rbxasset://textures/particles/smoke_main.dds"
wisps.Shape = Enum.ParticleEmitterShape.Box
wisps.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
wisps.EmissionDirection = Enum.NormalId.Front -- the host faces downwind
wisps.Rate = 0 -- set by the gusts below
wisps.Lifetime = NumberRange.new(2, 3.5)
wisps.Speed = NumberRange.new(14, 22)
wisps.SpreadAngle = Vector2.new(10, 4)
wisps.Drag = 0.5
wisps.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 4) })
wisps.Squash = NumberSequence.new(1.6) -- flattened into streaks
wisps.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.15, 0.55),
	NumberSequenceKeypoint.new(0.7, 0.65),
	NumberSequenceKeypoint.new(1, 1),
})
wisps.Color = ColorSequence.new(Color3.fromRGB(240, 245, 252))
wisps.LightInfluence = 0.8
wisps.Parent = drift
drift.Parent = workspace

-- Diamond dust: tiny ice crystals hanging in the air, twinkling as they turn. Brighter at night.
local air = emitterHost("DiamondDust", Vector3.new(50, 24, 50))
local dust = Instance.new("ParticleEmitter")
dust.Name = "Sparkles"
dust.Texture = "rbxasset://textures/particles/sparkles_main.dds"
dust.Shape = Enum.ParticleEmitterShape.Box
dust.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
dust.Rate = 45
dust.Lifetime = NumberRange.new(3, 5)
dust.Speed = NumberRange.new(0.2, 0.6)
dust.SpreadAngle = Vector2.new(180, 180)
dust.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 0.2) })
dust.Transparency = NumberSequence.new({ -- a slow twinkle as each crystal catches the light
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.2, 0.25),
	NumberSequenceKeypoint.new(0.45, 0.85),
	NumberSequenceKeypoint.new(0.7, 0.15),
	NumberSequenceKeypoint.new(1, 1),
})
dust.Rotation = NumberRange.new(0, 360)
dust.RotSpeed = NumberRange.new(-90, 90)
dust.Color = ColorSequence.new(Color3.fromRGB(222, 238, 255))
dust.LightEmission = 1
dust.LightInfluence = 0.2
dust.Parent = air
air.Parent = workspace

-- Is there a roof (or anything that isn't open sky) above the camera?
local roofParams = RaycastParams.new()
roofParams.FilterType = Enum.RaycastFilterType.Exclude
local sheltered = false
task.spawn(function()
	while true do
		local character = player.Character
		roofParams.FilterDescendantsInstances = if character then { cloud, character } else { cloud }
		local hit = workspace:Raycast(camera.CFrame.Position, Vector3.new(0, 40, 0), roofParams)
		local nowSheltered = hit ~= nil and hit.Instance ~= workspace.Terrain
		local clock = Lighting.ClockTime
		local night = clock >= 18.3 or clock < 6.2
		dust.Brightness = if night then 2.6 else 1.2
		dust.Rate = if sheltered then 0 elseif night then 70 else 45
		if nowSheltered ~= sheltered then
			sheltered = nowSheltered
			snow.Rate = if sheltered then 0 else RATE
			local wind = SoundService:FindFirstChild("Ambience")
			if wind and wind:IsA("Sound") then
				TweenService:Create(wind, TweenInfo.new(1.2), { Volume = if sheltered then WIND_INSIDE else WIND_OUTSIDE }):Play()
			end
		end
		task.wait(0.3)
	end
end)

RunService.RenderStepped:Connect(function()
	local p = camera.CFrame.Position
	cloud.CFrame = CFrame.new(p + UPWIND + Vector3.new(0, HEIGHT, 0))
	air.CFrame = CFrame.new(p)
	local t = os.clock()
	local gust = math.sin(t * 0.3)
	snow.Acceleration = Vector3.new(1 + 0.8 * gust, 0, 0.5 + 0.4 * math.sin(t * 0.21))

	-- The blowing snow starts upwind of your feet so it streams past you along the ground.
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local feet = if root and root:IsA("BasePart") then root.Position - Vector3.new(0, 2.4, 0) else p - Vector3.new(0, 4, 0)
	local origin = feet - WIND_DIR * 26
	drift.CFrame = CFrame.lookAt(origin, origin + WIND_DIR)
	wisps.Rate = if sheltered then 0 else 14 + 26 * math.max(0, gust)
end)

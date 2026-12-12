--!strict
-- Environment: the cold northern sky. A low sun, blue haze over the snowfields,
-- heavy cloud and a frosty colour grade. Applied when the server starts (and when baking),
-- so the place looks the same however it was built.

local Lighting = game:GetService("Lighting")

local Environment = {}

local function find(parent: Instance, className: string, name: string?): Instance
	local existing = if name then parent:FindFirstChild(name) else nil
	if existing and existing.ClassName == className then
		return existing
	end
	local byClass = parent:FindFirstChildOfClass(className :: any)
	if byClass then
		return byClass
	end
	local inst = Instance.new(className :: any)
	inst.Name = name or className
	inst.Parent = parent
	return inst
end

local rgb = Color3.fromRGB

-- Daytime is a pale, hazy overcast. Night clears the cloud and haze away so the stars and the
-- aurora show, and the snow drops into deep blue.
local DAY = {
	outdoor = rgb(138, 150, 170),
	ambient = rgb(78, 88, 104),
	density = 0.4,
	haze = 2.4,
	glare = 0.15,
	air = rgb(196, 210, 226),
	decay = rgb(120, 140, 168),
	cloudCover = 0.74,
	cloudColor = rgb(232, 236, 242),
}
local NIGHT = {
	outdoor = rgb(46, 58, 88),
	ambient = rgb(38, 44, 60),
	density = 0.3,
	haze = 0.6,
	glare = 0,
	air = rgb(64, 82, 118),
	decay = rgb(28, 38, 66),
	cloudCover = 0.35,
	cloudColor = rgb(120, 130, 150),
}

-- Dusk and dawn pass through a warm, rosy glow on the way between the two.
local DUSK = {
	outdoor = rgb(164, 128, 128),
	air = rgb(236, 170, 150),
	decay = rgb(176, 112, 120),
	cloudColor = rgb(250, 196, 176),
	tint = rgb(255, 226, 206),
}
local DAY_TINT = rgb(232, 242, 255)

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- Blend the sky between day (0) and night (1).
function Environment.setNight(k: number)
	local glow = 4 * k * (1 - k) -- 0 by day and by night, 1 halfway through dusk
	Lighting.OutdoorAmbient = DAY.outdoor:Lerp(NIGHT.outdoor, k):Lerp(DUSK.outdoor, glow * 0.35)
	Lighting.Ambient = DAY.ambient:Lerp(NIGHT.ambient, k)
	local atmosphere = find(Lighting, "Atmosphere") :: Atmosphere
	atmosphere.Density = lerp(DAY.density, NIGHT.density, k)
	atmosphere.Haze = lerp(DAY.haze, NIGHT.haze, k)
	atmosphere.Glare = lerp(DAY.glare, NIGHT.glare, k) + glow * 0.4
	atmosphere.Color = DAY.air:Lerp(NIGHT.air, k):Lerp(DUSK.air, glow * 0.55)
	atmosphere.Decay = DAY.decay:Lerp(NIGHT.decay, k):Lerp(DUSK.decay, glow * 0.5)
	local clouds = find(workspace.Terrain, "Clouds") :: Clouds
	clouds.Cover = lerp(DAY.cloudCover, NIGHT.cloudCover, k)
	clouds.Color = DAY.cloudColor:Lerp(NIGHT.cloudColor, k):Lerp(DUSK.cloudColor, glow * 0.6)
	local grade = find(Lighting, "ColorCorrectionEffect", "Grade") :: ColorCorrectionEffect
	grade.TintColor = DAY_TINT:Lerp(DUSK.tint, glow * 0.7)
end

-- How far into the night a clock time is: 0 by day, 1 at night, easing through dusk and dawn.
function Environment.nightness(clock: number): number
	local function smooth(a: number, b: number, x: number): number
		local t = math.clamp((x - a) / (b - a), 0, 1)
		return t * t * (3 - 2 * t)
	end
	if clock >= 12 then
		return smooth(17.4, 18.6, clock)
	end
	return 1 - smooth(5.8, 7.0, clock)
end

function Environment.apply()
	Lighting.Brightness = 2.1
	Lighting.GeographicLatitude = 64 -- a northern sun that never climbs far
	Lighting.EnvironmentDiffuseScale = 1
	Lighting.EnvironmentSpecularScale = 1
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.35

	local atmosphere = find(Lighting, "Atmosphere") :: Atmosphere
	atmosphere.Offset = 0.18

	local sky = find(Lighting, "Sky") :: Sky
	sky.StarCount = 3000

	local bloom = find(Lighting, "BloomEffect", "Bloom") :: BloomEffect
	bloom.Intensity = 0.5
	bloom.Size = 24
	bloom.Threshold = 1.4

	local rays = find(Lighting, "SunRaysEffect", "SunRays") :: SunRaysEffect
	rays.Intensity = 0.035
	rays.Spread = 0.5

	local grade = find(Lighting, "ColorCorrectionEffect", "Grade") :: ColorCorrectionEffect
	grade.Brightness = 0.02
	grade.Contrast = 0.1
	grade.Saturation = -0.14
	grade.TintColor = DAY_TINT

	local clouds = find(workspace.Terrain, "Clouds") :: Clouds
	clouds.Density = 0.62

	Environment.setNight(Environment.nightness(Lighting.ClockTime))
end

return Environment

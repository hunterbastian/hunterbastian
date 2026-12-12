--!strict
-- DayCycle: a slow sun, shorter nights, and lanterns, lit windows and the aurora that wake at dusk.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local WorldConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("WorldConfig"))
local Environment = require(script.Parent.Environment)

local DayCycle = {}

local DUSK, DAWN = 18.1, 6.3

local function isNight(clock: number): boolean
	return clock >= DUSK or clock < DAWN
end

local function setNight(night: boolean)
	for _, light in CollectionService:GetTagged("NightLight") do
		if light:IsA("Light") then
			light.Enabled = night
		end
	end
	for _, fx in CollectionService:GetTagged("NightFX") do
		if fx:IsA("ParticleEmitter") or fx:IsA("Beam") then
			fx.Enabled = night
		end
	end
	-- Lamp-lit windows and string-light bulbs glow after dark, then go back to their day material.
	for _, part in CollectionService:GetTagged("NightGlow") do
		if part:IsA("BasePart") then
			local day = part:GetAttribute("DayMaterial")
			local ok, material = pcall(function(): Enum.Material
				return (Enum.Material :: any)[day]
			end)
			part.Material = if night then Enum.Material.Neon elseif ok and material then material else Enum.Material.SmoothPlastic
		end
	end
end

function DayCycle.start()
	Lighting.ClockTime = WorldConfig.StartClockTime
	local hoursPerSecond = 24 / (WorldConfig.DayLengthMinutes * 60)
	local night = isNight(Lighting.ClockTime)
	setNight(night)
	local sky = Environment.nightness(Lighting.ClockTime)
	Environment.setNight(sky)

	RunService.Heartbeat:Connect(function(dt: number)
		local clock = Lighting.ClockTime
		local speed = if isNight(clock) then 2 else 1 -- nights pass twice as fast
		clock = (clock + dt * hoursPerSecond * speed) % 24
		Lighting.ClockTime = clock
		local nowNight = isNight(clock)
		if nowNight ~= night then
			night = nowNight
			setNight(night)
		end
		-- Only touch the sky while dusk or dawn is actually changing it.
		local k = Environment.nightness(clock)
		if math.abs(k - sky) > 0.004 or ((k == 0 or k == 1) and k ~= sky) then
			sky = k
			Environment.setNight(k)
		end
	end)
end

return DayCycle

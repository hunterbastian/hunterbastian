--!strict
-- Footprints: boots press prints into the snow (with a soft crunch and a little puff of powder
-- underfoot), and the snow slowly fills them back in.
-- Runs on each player's own machine for every character nearby, so the server does no work
-- and everyone sees everyone's trail. Only fresh snow takes a print: not the stone road,
-- the frozen lake, glacier ice or the tundra grass.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local STRIDE = 2.4 -- studs between prints, alternating feet
local FOOT_GAP = 0.42 -- how far each foot sits from the middle of the trail
local HOLD = 14 -- seconds a print stays crisp
local FADE = 6 -- then it fills in over this long
local MAX_PRINTS = 260 -- past this the oldest prints are reused
local RANGE = 160 -- only characters this close to the camera leave prints
local PRINT_COLOR = Color3.fromRGB(138, 156, 186) -- packed snow in shadow, bluer than fresh snow
local PRINT_TRANSPARENCY = 0.05

local camera = workspace.CurrentCamera

local folder = Instance.new("Folder")
folder.Name = "Footprints"
folder.Parent = workspace -- made by this LocalScript, so it exists only for this player

-- Powder kicked up by each step: one emitter, moved to each print just before a small burst.
local puffHost = Instance.new("Part")
puffHost.Name = "SnowPuffs"
puffHost.Anchored = true
puffHost.CanCollide = false
puffHost.CanQuery = false
puffHost.CanTouch = false
puffHost.Transparency = 1
puffHost.Size = Vector3.new(0.2, 0.2, 0.2)
puffHost.CFrame = CFrame.new(0, -500, 0)
local puffAt = Instance.new("Attachment")
puffAt.Parent = puffHost
local puff = Instance.new("ParticleEmitter")
puff.Name = "Powder"
puff.Texture = "rbxasset://textures/particles/smoke_main.dds"
puff.Rate = 0
puff.EmissionDirection = Enum.NormalId.Top
puff.SpreadAngle = Vector2.new(55, 55)
puff.Speed = NumberRange.new(2, 4)
puff.Drag = 3
puff.Acceleration = Vector3.new(0, -4, 0)
puff.Lifetime = NumberRange.new(0.6, 1.1)
puff.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1.6) })
puff.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
puff.Color = ColorSequence.new(Color3.fromRGB(240, 245, 252))
puff.LightInfluence = 1
puff.Parent = puffAt
puffHost.Parent = folder
local PUFF_RANGE = 60 -- studs from the camera

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.FilterDescendantsInstances = { workspace.Terrain }

-- A flat oval pressed into the snow.
local function oval(name: string, size: Vector3): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = PRINT_COLOR
	part.Transparency = 1
	part.Size = size
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	part.Parent = folder
	return part
end

-- A boot print is a sole and a heel. Prints are pooled and reused oldest-first.
type Print = { sole: BasePart, heel: BasePart, tweens: { Tween } }
local prints: { Print } = {}
local nextPrint = 1

local function takePrint(): Print
	local pr = prints[nextPrint]
	if not pr then
		pr = {
			sole = oval("Sole", Vector3.new(0.62, 0.08, 0.8)),
			heel = oval("Heel", Vector3.new(0.52, 0.08, 0.46)),
			tweens = {},
		}
		prints[nextPrint] = pr
	end
	nextPrint = nextPrint % MAX_PRINTS + 1
	for _, tween in pr.tweens do
		tween:Cancel()
	end
	table.clear(pr.tweens)
	return pr
end

local FILL_IN = TweenInfo.new(FADE, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, HOLD)

local function stamp(at: Vector3, normal: Vector3, forward: Vector3)
	-- Lay the print flat on the slope, toes pointing the way the walker was going.
	local along = forward - normal * forward:Dot(normal)
	if along.Magnitude < 1e-3 then
		return
	end
	along = along.Unit
	local base = CFrame.fromMatrix(at + normal * 0.08, along:Cross(normal), normal) -- just proud of the smoothed snow
	local pr = takePrint()
	pr.sole.CFrame = base * CFrame.new(0, 0, -0.28)
	pr.heel.CFrame = base * CFrame.new(0, 0, 0.42)
	for _, part in { pr.sole, pr.heel } do
		part.Transparency = PRINT_TRANSPARENCY
		local tween = TweenService:Create(part, FILL_IN, { Transparency = 1 })
		tween:Play()
		table.insert(pr.tweens, tween)
	end
end

-- Snow crunch: three short steps picked at random, a little higher or lower each time.
local CRUNCHES = {
	"rbxassetid://103816422099881",
	"rbxassetid://135918121539048",
	"rbxassetid://103079968724414",
}
local HEAR_STEPS = 45 -- studs; quieter characters further off aren't worth a sound

type Walker = { last: Vector3?, left: boolean, crunch: { Sound }?, running: Sound?, runningVolume: number? }
local walkers: { [Model]: Walker } = {}

local function crunchSounds(root: BasePart): { Sound }
	local list = {}
	for i, id in CRUNCHES do
		local s = Instance.new("Sound")
		s.Name = "SnowCrunch" .. i
		s.SoundId = id
		s.Volume = 0.55
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMinDistance = 6
		s.RollOffMaxDistance = HEAR_STEPS
		s.Parent = root
		table.insert(list, s)
	end
	return list
end

-- On snow, Roblox's own plastic-sounding footstep loop is muted in favour of the crunch.
local function muteDefaultSteps(walker: Walker, root: BasePart, onSnow: boolean)
	local running = walker.running
	if not running then
		local found = root:FindFirstChild("Running")
		if not (found and found:IsA("Sound")) then
			return
		end
		running = found
		walker.running = found
		walker.runningVolume = found.Volume
	end
	if running then
		running.Volume = if onSnow then 0 else (walker.runningVolume or 0.65)
	end
end

local function watch(player: Player)
	player.CharacterRemoving:Connect(function(character: Model)
		walkers[character] = nil
	end)
end
for _, player in Players:GetPlayers() do
	watch(player)
end
Players.PlayerAdded:Connect(watch)

RunService.Heartbeat:Connect(function()
	local eye = camera.CFrame.Position
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if not character then
			continue
		end
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not (root and humanoid) then
			continue
		end
		local walker = walkers[character]
		if not walker then
			walker = { left = false }
			walkers[character] = walker
		end

		local pos = root.Position
		if humanoid.FloorMaterial == Enum.Material.Air or (pos - eye).Magnitude > RANGE then
			walker.last = nil -- mid-jump or far away: start a fresh trail when they land
			continue
		end
		local here = Vector3.new(pos.X, 0, pos.Z)
		local last = walker.last
		if not last then
			walker.last = here
			continue
		end
		local step = here - last
		local distance = step.Magnitude
		if distance < STRIDE then
			continue
		end
		walker.last = here
		if distance > STRIDE * 4 then
			continue -- teleported or respawned
		end

		walker.left = not walker.left
		local forward = step.Unit
		local side = forward:Cross(Vector3.yAxis) * (if walker.left then -FOOT_GAP else FOOT_GAP)
		local hit = workspace:Raycast(pos + side, Vector3.new(0, -8, 0), rayParams)
		local onSnow = hit ~= nil and hit.Material == Enum.Material.Snow
		muteDefaultSteps(walker, root, onSnow)
		if hit and onSnow then
			stamp(hit.Position, hit.Normal, forward)
			if (pos - eye).Magnitude < PUFF_RANGE then
				puffAt.WorldPosition = hit.Position + Vector3.new(0, 0.2, 0)
				puff:Emit(if humanoid.WalkSpeed > 20 then 6 else 4)
			end
			-- One crunch every other print keeps the rhythm close to a real walking pace.
			if walker.left and (pos - eye).Magnitude < HEAR_STEPS then
				local crunch: { Sound } = walker.crunch or crunchSounds(root)
				walker.crunch = crunch
				local s = crunch[math.random(1, #crunch)]
				s.PlaybackSpeed = 0.9 + math.random() * 0.25
				s:Play()
			end
		end
	end
end)

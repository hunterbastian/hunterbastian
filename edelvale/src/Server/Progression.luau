--!strict
-- Progression: XP, levels and ranks. Everyone starts as a Novice; level 10 makes you an Adept.
-- Level, rank and XP live on the Player as attributes so every client can read them.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WorldConfig = require(Shared:WaitForChild("WorldConfig"))
local Levels = require(Shared:WaitForChild("Levels"))
local Profiles = require(script.Parent.Profiles)

local Progression = {}

local progressEvent: RemoteEvent
local levelUpEvent: RemoteEvent
local announceEvent: RemoteEvent

local GOLD = Color3.fromRGB(255, 214, 130)

local function remote(parent: Instance, name: string): RemoteEvent
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = parent
	return r
end

local function stat(player: Player, name: string): ValueBase?
	local stats = player:FindFirstChild("leaderstats")
	local value = stats and stats:FindFirstChild(name)
	return if value and value:IsA("ValueBase") then value else nil
end

local function apply(player: Player, xp: number)
	local level = Levels.fromXp(xp)
	local rank = Levels.rankFor(level)
	player:SetAttribute("XP", xp)
	player:SetAttribute("Level", level)
	player:SetAttribute("Rank", rank.title)
	player:SetAttribute("RankIndex", rank.index)
	player:SetAttribute("RunSpeed", rank.runSpeed)
	local levelValue = stat(player, "Level")
	if levelValue and levelValue:IsA("IntValue") then
		levelValue.Value = level
	end
	local rankValue = stat(player, "Rank")
	if rankValue and rankValue:IsA("StringValue") then
		rankValue.Value = rank.title
	end
end

-- A burst of golden light around the player that everyone nearby can see.
local function celebrate(player: Player, rankedUp: boolean)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return
	end
	local burst = Instance.new("ParticleEmitter")
	burst.Enabled = false
	burst.Lifetime = NumberRange.new(0.8, 1.6)
	burst.Speed = NumberRange.new(6, 14)
	burst.SpreadAngle = Vector2.new(180, 180)
	burst.Acceleration = Vector3.new(0, 4, 0)
	burst.Drag = 2
	burst.LightEmission = 1
	burst.Color = ColorSequence.new(GOLD, Color3.fromRGB(255, 250, 230))
	burst.Size = NumberSequence.new(0.35, 0)
	burst.Parent = root
	burst:Emit(if rankedUp then 120 else 40)

	local glow = Instance.new("PointLight")
	glow.Color = GOLD
	glow.Range = if rankedUp then 26 else 16
	glow.Brightness = 3
	glow.Parent = root

	local pillar: Part? = nil
	if rankedUp then
		local p = Instance.new("Part")
		p.Name = "RankPillar"
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(60, 5, 5)
		p.CFrame = CFrame.new(root.Position + Vector3.new(0, 27, 0)) * CFrame.Angles(0, 0, math.rad(90))
		p.Material = Enum.Material.Neon
		p.Color = GOLD
		p.Transparency = 0.55
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Parent = workspace
		pillar = p
	end

	task.delay(if rankedUp then 2.5 else 1.2, function()
		burst:Destroy()
		glow:Destroy()
		if pillar then
			pillar:Destroy()
		end
	end)
end

-- Adds XP and handles level-ups and rank-ups. `reason` is shown next to the +XP popup.
function Progression.award(player: Player, amount: number, reason: string)
	local profile = Profiles.get(player)
	if not profile or amount <= 0 then
		return
	end
	if RunService:IsStudio() then
		amount *= WorldConfig.StudioXpMultiplier
	end
	amount = math.floor(amount)

	local before = Levels.fromXp(profile.xp)
	local beforeRank = Levels.rankFor(before)
	profile.xp += amount
	Profiles.markDirty(player)
	local after = Levels.fromXp(profile.xp)
	local afterRank = Levels.rankFor(after)

	apply(player, profile.xp)
	progressEvent:FireClient(player, amount, reason)

	if after > before then
		local rankedUp = afterRank.index > beforeRank.index
		levelUpEvent:FireClient(player, after, afterRank.title, rankedUp)
		celebrate(player, rankedUp)
		if rankedUp then
			announceEvent:FireAllClients(string.format("%s is now %s %s.", player.DisplayName, afterRank.article, afterRank.title))
		end
	end
end

function Progression.start(remotes: Folder)
	progressEvent = remote(remotes, "Progress")
	levelUpEvent = remote(remotes, "LevelUp")
	announceEvent = remote(remotes, "Announce")

	local function setup(player: Player)
		local stats = Instance.new("Folder")
		stats.Name = "leaderstats"
		local level = Instance.new("IntValue")
		level.Name = "Level"
		level.Value = 1
		level.Parent = stats
		local rank = Instance.new("StringValue")
		rank.Name = "Rank"
		rank.Value = Levels.Ranks[1].title
		rank.Parent = stats
		stats.Parent = player
		local profile = Profiles.get(player)
		apply(player, if profile then profile.xp else 0)
	end
	Players.PlayerAdded:Connect(setup)
	for _, player in Players:GetPlayers() do
		if not player:FindFirstChild("leaderstats") then
			setup(player)
		end
	end

	Profiles.Loaded:Connect(function(player: Player, profile: Profiles.Profile)
		apply(player, profile.xp)
	end)
end

return Progression

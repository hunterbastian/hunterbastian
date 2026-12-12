--!strict
-- Nameplates: name, level and rank floating over every player, plus a faint golden
-- aura for Adepts, so rank is something other players can see.

local Players = game:GetService("Players")

local Nameplates = {}

local CREAM = Color3.fromRGB(250, 246, 236)
local SAGE = Color3.fromRGB(206, 222, 204)
local GOLD = Color3.fromRGB(255, 214, 130)
local INK = Color3.fromRGB(20, 28, 24)

local function rankColor(rankIndex: number): Color3
	return if rankIndex >= 2 then GOLD else SAGE
end

local function label(parent: Instance, name: string, y: number, height: number, font: Enum.Font, size: number): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Position = UDim2.new(0, 0, 0, y)
	l.Size = UDim2.new(1, 0, 0, height)
	l.Font = font
	l.TextSize = size
	l.TextColor3 = CREAM
	l.TextStrokeColor3 = INK
	l.TextStrokeTransparency = 0.45
	l.Parent = parent
	return l
end

local function setAura(player: Player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return
	end
	local rankIndex = player:GetAttribute("RankIndex")
	local wanted = type(rankIndex) == "number" and rankIndex >= 2
	local aura = root:FindFirstChild("AdeptAura")
	if wanted and not aura then
		local e = Instance.new("ParticleEmitter")
		e.Name = "AdeptAura"
		e.Rate = 5
		e.Lifetime = NumberRange.new(1.2, 2)
		e.Speed = NumberRange.new(0.3, 0.8)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Acceleration = Vector3.new(0, 1.5, 0)
		e.LightEmission = 1
		e.Color = ColorSequence.new(GOLD)
		e.Size = NumberSequence.new(0.18, 0)
		e.Transparency = NumberSequence.new(0.2, 1)
		e.Parent = root
	elseif not wanted and aura then
		aura:Destroy()
	end
end

local function update(player: Player)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	local plate = head and head:FindFirstChild("Nameplate")
	if plate then
		local level = player:GetAttribute("Level")
		local rank = player:GetAttribute("Rank")
		local rankIndex = player:GetAttribute("RankIndex")
		local rankLabel = plate:FindFirstChild("RankLine")
		if rankLabel and rankLabel:IsA("TextLabel") then
			rankLabel.Text = string.format("Lv %d  ·  %s", if type(level) == "number" then level else 1, if type(rank) == "string" then rank else "Novice")
			rankLabel.TextColor3 = rankColor(if type(rankIndex) == "number" then rankIndex else 1)
		end
	end
	setAura(player)
end

local function build(player: Player, character: Model)
	local head = character:WaitForChild("Head", 10)
	if not (head and head:IsA("BasePart")) then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None -- our plate replaces the default name
	end
	local plate = Instance.new("BillboardGui")
	plate.Name = "Nameplate"
	plate.Adornee = head
	plate.Size = UDim2.fromOffset(240, 46)
	plate.StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0)
	plate.MaxDistance = 120
	plate.LightInfluence = 0
	local nameLabel = label(plate, "NameLine", 0, 24, Enum.Font.BuilderSansBold, 20)
	nameLabel.Text = player.DisplayName
	label(plate, "RankLine", 23, 20, Enum.Font.BuilderSansMedium, 15)
	plate.Parent = head
	update(player)
end

function Nameplates.start()
	local function watch(player: Player)
		player.CharacterAdded:Connect(function(character)
			build(player, character)
		end)
		for _, attribute in { "Level", "RankIndex" } do
			player:GetAttributeChangedSignal(attribute):Connect(function()
				update(player)
			end)
		end
		if player.Character then
			task.spawn(build, player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
end

return Nameplates

--!strict
-- Title screen while the server raises the mountain.

local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

ReplicatedFirst:RemoveDefaultLoadingScreen()

local INK = Color3.fromRGB(22, 28, 35)
local BONE = Color3.fromRGB(244, 242, 236)

local gui = Instance.new("ScreenGui")
gui.Name = "Loading"
gui.IgnoreGuiInset = true
gui.DisplayOrder = 100
gui.ResetOnSpawn = false

local back = Instance.new("Frame")
back.Size = UDim2.fromScale(1, 1)
back.BackgroundColor3 = INK
back.BorderSizePixel = 0
back.Parent = gui

local title = Instance.new("TextLabel")
title.AnchorPoint = Vector2.new(0.5, 0.5)
title.Position = UDim2.fromScale(0.5, 0.46)
title.Size = UDim2.fromOffset(500, 110)
title.BackgroundTransparency = 1
title.Font = Enum.Font.BuilderSans
title.TextSize = 104
title.TextColor3 = BONE
title.Text = "FIRN"
title.Parent = back

local rail = Instance.new("Frame")
rail.AnchorPoint = Vector2.new(0.5, 0)
rail.Position = UDim2.new(0.5, 0, 0.46, 74)
rail.Size = UDim2.fromOffset(220, 2)
rail.BackgroundColor3 = BONE
rail.BackgroundTransparency = 0.8
rail.BorderSizePixel = 0
rail.Parent = back

local fill = Instance.new("Frame")
fill.Size = UDim2.fromScale(0, 1)
fill.BackgroundColor3 = BONE
fill.BorderSizePixel = 0
fill.Parent = rail

local player = Players.LocalPlayer
gui.Parent = player:WaitForChild("PlayerGui")

-- The mountain streams in around you. Wait for the snow under your feet.
local function groundArrived(): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return false
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	return Workspace:Raycast(root.Position + Vector3.yAxis * 20, Vector3.yAxis * -200, params) ~= nil
end

local deadline = os.clock() + 90
while os.clock() < deadline do
	local progress = Workspace:GetAttribute("BuildProgress")
	if typeof(progress) == "number" then
		fill.Size = UDim2.fromScale(progress, 1)
	end
	if
		Workspace:GetAttribute("WorldReady")
		and Workspace:GetAttribute("HorizonReady")
		and groundArrived()
	then
		break
	end
	task.wait(0.1)
end
fill.Size = UDim2.fromScale(1, 1)
task.wait(0.4)
Workspace:SetAttribute("CurtainUp", true)

local fade = TweenInfo.new(0.9, Enum.EasingStyle.Sine)
TweenService:Create(back, fade, { BackgroundTransparency = 1 }):Play()
TweenService:Create(title, fade, { TextTransparency = 1 }):Play()
TweenService:Create(rail, fade, { BackgroundTransparency = 1 }):Play()
TweenService:Create(fill, fade, { BackgroundTransparency = 1 }):Play()
task.wait(1)
gui:Destroy()

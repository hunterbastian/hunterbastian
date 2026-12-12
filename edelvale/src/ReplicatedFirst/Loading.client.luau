--!strict
-- Loading screen shown while the server grows the valley.

local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

ReplicatedFirst:RemoveDefaultLoadingScreen()

local player = Players.LocalPlayer
local CREAM = Color3.fromRGB(244, 236, 218)

local gui = Instance.new("ScreenGui")
gui.Name = "EdelvaleLoading"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 50

local backdrop = Instance.new("Frame")
backdrop.Size = UDim2.fromScale(1, 1)
backdrop.BackgroundColor3 = Color3.new(1, 1, 1)
backdrop.BorderSizePixel = 0
backdrop.Parent = gui
local gradient = Instance.new("UIGradient")
gradient.Rotation = 90
gradient.Color = ColorSequence.new(Color3.fromRGB(30, 48, 42), Color3.fromRGB(78, 102, 108))
gradient.Parent = backdrop

local column = Instance.new("Frame")
column.AnchorPoint = Vector2.new(0.5, 0.5)
column.Position = UDim2.fromScale(0.5, 0.5)
column.Size = UDim2.fromOffset(320, 260)
column.BackgroundTransparency = 1
column.Parent = backdrop

-- A little edelweiss drawn with rounded frames.
local flower = Instance.new("Frame")
flower.AnchorPoint = Vector2.new(0.5, 0)
flower.Position = UDim2.fromScale(0.5, 0)
flower.Size = UDim2.fromOffset(44, 44)
flower.BackgroundTransparency = 1
flower.Parent = column
for i = 0, 7 do
	local a = i / 8 * math.pi * 2
	local petal = Instance.new("Frame")
	petal.AnchorPoint = Vector2.new(0.5, 0.5)
	petal.Size = UDim2.fromOffset(9, 20)
	petal.Position = UDim2.new(0.5, math.sin(a) * 11, 0.5, -math.cos(a) * 11)
	petal.Rotation = math.deg(a)
	petal.BackgroundColor3 = CREAM
	petal.BorderSizePixel = 0
	petal.Parent = flower
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = petal
end
local core = Instance.new("Frame")
core.AnchorPoint = Vector2.new(0.5, 0.5)
core.Position = UDim2.fromScale(0.5, 0.5)
core.Size = UDim2.fromOffset(12, 12)
core.BackgroundColor3 = Color3.fromRGB(226, 200, 120)
core.BorderSizePixel = 0
core.Parent = flower
local coreCorner = Instance.new("UICorner")
coreCorner.CornerRadius = UDim.new(1, 0)
coreCorner.Parent = core

local function label(text: string, font: Enum.Font, size: number, y: number, transparency: number): TextLabel
	local l = Instance.new("TextLabel")
	l.AnchorPoint = Vector2.new(0.5, 0)
	l.Position = UDim2.new(0.5, 0, 0, y)
	l.Size = UDim2.new(1, 0, 0, size + 8)
	l.BackgroundTransparency = 1
	l.Font = font
	l.TextSize = size
	l.TextColor3 = CREAM
	l.TextTransparency = transparency
	l.Text = text
	l.Parent = column
	return l
end

local kicker = label("A   F R O Z E N   V A L L E Y", Enum.Font.BuilderSansMedium, 13, 62, 0.35)
local title = label("Edelvale", Enum.Font.Merriweather, 60, 82, 0)
local status = label("Raising the mountains", Enum.Font.BuilderSans, 16, 214, 0.25)

local track = Instance.new("Frame")
track.AnchorPoint = Vector2.new(0.5, 0)
track.Position = UDim2.new(0.5, 0, 0, 190)
track.Size = UDim2.fromOffset(220, 3)
track.BackgroundColor3 = CREAM
track.BackgroundTransparency = 0.8
track.BorderSizePixel = 0
track.Parent = column
local fill = Instance.new("Frame")
fill.Size = UDim2.fromScale(0, 1)
fill.BackgroundColor3 = CREAM
fill.BorderSizePixel = 0
fill.Parent = track
for _, f in { track, fill } do
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(1, 0)
	c.Parent = f
end

gui.Parent = player:WaitForChild("PlayerGui")

local STAGES: { { upTo: number, text: string } } = {
	{ upTo = 0.25, text = "Raising the mountains" },
	{ upTo = 0.5, text = "Carving the valley" },
	{ upTo = 0.75, text = "Freezing the lake" },
	{ upTo = 0.95, text = "Planting the pines" },
	{ upTo = 1.01, text = "Waking the valley" },
}

local function showProgress()
	local p = workspace:GetAttribute("WorldProgress")
	local progress = if type(p) == "number" then p else 0
	TweenService:Create(fill, TweenInfo.new(0.3), { Size = UDim2.fromScale(progress, 1) }):Play()
	for _, stage in STAGES do
		if progress < stage.upTo then
			status.Text = stage.text
			break
		end
	end
end
workspace:GetAttributeChangedSignal("WorldProgress"):Connect(showProgress)
showProgress()

local spin = RunService.RenderStepped:Connect(function(dt: number)
	flower.Rotation = (flower.Rotation + dt * 12) % 360
end)

if not game:IsLoaded() then
	game.Loaded:Wait()
end
while workspace:GetAttribute("WorldReady") ~= true do
	workspace:GetAttributeChangedSignal("WorldReady"):Wait()
end
status.Text = "Waking the valley"
if not player.Character then
	player.CharacterAdded:Wait()
end
task.wait(0.8) -- let the first frames of terrain stream in behind the curtain

local fade = TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
TweenService:Create(backdrop, fade, { BackgroundTransparency = 1 }):Play()
for _, l in { kicker, title, status } do
	TweenService:Create(l, fade, { TextTransparency = 1 }):Play()
end
for _, f in { track, fill, core } do
	TweenService:Create(f, fade, { BackgroundTransparency = 1 }):Play()
end
for _, petal in flower:GetChildren() do
	if petal:IsA("Frame") then
		TweenService:Create(petal, fade, { BackgroundTransparency = 1 }):Play()
	end
end
task.wait(1.3)
spin:Disconnect()
gui:Destroy()

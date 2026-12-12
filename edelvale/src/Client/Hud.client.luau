--!strict
-- HUD: the edelweiss counter, pick toasts, the finale card, and small touches
-- like flickering firelight and hiding flowers you've already picked.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local UI = require(script.Parent:WaitForChild("UI"))
local CREAM, INK, PINE = UI.CREAM, UI.INK, UI.PINE

local WHERE_TEXT: { [string]: string } = {
	Meadow = "Out on the open tundra",
	Forest = "Under the snowy pines",
	Lakeshore = "On the frozen shore",
	Ridge = "High on the ridge",
	Trailside = "Beside the trail",
	Dock = "At the end of the dock",
	Cabin = "In the cabin's window box",
}

while workspace:GetAttribute("WorldReady") ~= true do
	workspace:GetAttributeChangedSignal("WorldReady"):Wait()
end

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local pickedEvent = remotes:WaitForChild("EdelweissPicked") :: RemoteEvent
local getState = remotes:WaitForChild("GetEdelweiss") :: RemoteFunction
local flowers = workspace:WaitForChild("Edelweiss")

local corner, text, flowerIcon = UI.corner, UI.text, UI.flowerIcon
local gui = UI.screen("EdelvaleHUD", 1)

----------------------------------------------------------------------------
-- Counter
----------------------------------------------------------------------------

local pill = Instance.new("Frame")
pill.AnchorPoint = Vector2.new(0.5, 0)
pill.Position = UDim2.new(0.5, 0, 0, 10)
pill.AutomaticSize = Enum.AutomaticSize.X
pill.Size = UDim2.fromOffset(0, 40)
pill.BackgroundColor3 = CREAM
pill.BackgroundTransparency = 0.08
pill.Parent = gui
corner(pill, 20)
local stroke = Instance.new("UIStroke")
stroke.Color = INK
stroke.Transparency = 0.85
stroke.Parent = pill
local padding = Instance.new("UIPadding")
padding.PaddingLeft = UDim.new(0, 12)
padding.PaddingRight = UDim.new(0, 16)
padding.Parent = pill
local row = Instance.new("UIListLayout")
row.FillDirection = Enum.FillDirection.Horizontal
row.VerticalAlignment = Enum.VerticalAlignment.Center
row.Padding = UDim.new(0, 8)
row.Parent = pill

local pillIcon = flowerIcon(pill, 24, Color3.fromRGB(255, 255, 255))
for _, petal in pillIcon:GetChildren() do
	if petal:IsA("Frame") and petal.Name == "Petal" then
		local s = Instance.new("UIStroke")
		s.Color = INK
		s.Transparency = 0.7
		s.Parent = petal
	end
end
local countLabel = text(pill, "0 / 24", Enum.Font.BuilderSansBold, 18, INK)

local count, total = 0, 24

local function showCount(bump: boolean)
	countLabel.Text = string.format("%d / %d", count, total)
	if bump then
		local scale = pill:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
		scale.Parent = pill
		scale.Scale = 1.12
		TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
end

----------------------------------------------------------------------------
-- Toasts
----------------------------------------------------------------------------

local toastQueue: { { title: string, body: string } } = {}
local toastBusy = false

local function runToasts()
	if toastBusy then
		return
	end
	toastBusy = true
	while #toastQueue > 0 do
		local item = table.remove(toastQueue, 1) :: { title: string, body: string }
		local toast = Instance.new("Frame")
		toast.AnchorPoint = Vector2.new(0.5, 1)
		toast.Position = UDim2.new(0.5, 0, 1, -110)
		toast.AutomaticSize = Enum.AutomaticSize.XY
		toast.BackgroundColor3 = PINE
		toast.BackgroundTransparency = 1
		toast.Parent = gui
		corner(toast, 14)
		local pad = Instance.new("UIPadding")
		pad.PaddingTop = UDim.new(0, 10)
		pad.PaddingBottom = UDim.new(0, 10)
		pad.PaddingLeft = UDim.new(0, 14)
		pad.PaddingRight = UDim.new(0, 18)
		pad.Parent = toast
		local layout = Instance.new("UIListLayout")
		layout.FillDirection = Enum.FillDirection.Horizontal
		layout.VerticalAlignment = Enum.VerticalAlignment.Center
		layout.Padding = UDim.new(0, 10)
		layout.Parent = toast
		flowerIcon(toast, 28, CREAM)
		local words = Instance.new("Frame")
		words.BackgroundTransparency = 1
		words.AutomaticSize = Enum.AutomaticSize.XY
		words.Parent = toast
		local stack = Instance.new("UIListLayout")
		stack.Padding = UDim.new(0, 2)
		stack.Parent = words
		local t1 = text(words, item.title, Enum.Font.BuilderSansBold, 18, CREAM)
		local t2 = text(words, item.body, Enum.Font.BuilderSans, 15, CREAM)
		t1.TextTransparency, t2.TextTransparency = 1, 1

		local inInfo = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(toast, inInfo, { BackgroundTransparency = 0.12, Position = UDim2.new(0.5, 0, 1, -122) }):Play()
		TweenService:Create(t1, inInfo, { TextTransparency = 0 }):Play()
		TweenService:Create(t2, inInfo, { TextTransparency = 0.25 }):Play()
		task.wait(2.6)
		local outInfo = TweenInfo.new(0.4)
		TweenService:Create(toast, outInfo, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(t1, outInfo, { TextTransparency = 1 }):Play()
		TweenService:Create(t2, outInfo, { TextTransparency = 1 }):Play()
		for _, d in toast:GetDescendants() do
			if d:IsA("Frame") and d.BackgroundTransparency < 1 then
				TweenService:Create(d, outInfo, { BackgroundTransparency = 1 }):Play()
			end
		end
		task.wait(0.45)
		toast:Destroy()
	end
	toastBusy = false
end

local function toast(title: string, body: string)
	table.insert(toastQueue, { title = title, body = body })
	task.spawn(runToasts)
end

----------------------------------------------------------------------------
-- Finale
----------------------------------------------------------------------------

local function finale()
	local card = Instance.new("Frame")
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.45)
	card.Size = UDim2.fromOffset(320, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.BackgroundColor3 = CREAM
	card.Parent = gui
	corner(card, 18)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 22)
	pad.PaddingBottom = UDim.new(0, 22)
	pad.PaddingLeft = UDim.new(0, 22)
	pad.PaddingRight = UDim.new(0, 22)
	pad.Parent = card
	local stack = Instance.new("UIListLayout")
	stack.HorizontalAlignment = Enum.HorizontalAlignment.Center
	stack.Padding = UDim.new(0, 8)
	stack.Parent = card
	flowerIcon(card, 44, Color3.fromRGB(255, 255, 255))
	local heading = text(card, "Every edelweiss in Edelvale", Enum.Font.Merriweather, 22, INK)
	heading.TextWrapped = true
	local body = text(card, string.format("You found all %d. The valley gave you a crown for it.", total), Enum.Font.BuilderSans, 16, INK)
	body.AutomaticSize = Enum.AutomaticSize.Y
	body.Size = UDim2.new(1, 0, 0, 0)
	body.TextWrapped = true
	body.TextTransparency = 0.2

	local scale = Instance.new("UIScale")
	scale.Scale = 0.85
	scale.Parent = card
	TweenService:Create(scale, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(6, function()
		TweenService:Create(scale, TweenInfo.new(0.3), { Scale = 0 }):Play()
		task.wait(0.3)
		card:Destroy()
	end)
end

----------------------------------------------------------------------------
-- Flowers in the world
----------------------------------------------------------------------------

local function flowerModel(id: number): Model?
	local m = flowers:FindFirstChild(string.format("Edelweiss_%02d", id))
	return if m and m:IsA("Model") then m else nil
end

-- Picked flowers vanish for you only; everyone else still has theirs to find.
local function hideFlower(id: number, animate: boolean)
	local model = flowerModel(id)
	if not model then
		return
	end
	for _, d in model:GetDescendants() do
		if d:IsA("ProximityPrompt") then
			d.Enabled = false
		elseif d:IsA("PointLight") then
			d.Enabled = false
		elseif d:IsA("ParticleEmitter") then
			if animate then
				d:Emit(24)
			end
			d.Enabled = false
		end
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			if animate then
				local info = TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
				TweenService:Create(d, info, { Transparency = 1, CFrame = d.CFrame + Vector3.new(0, 1.6, 0) }):Play()
			else
				d.Transparency = 1
			end
		end
	end
end

local pickSound = SoundService:FindFirstChild("Pick")
local ambience = SoundService:FindFirstChild("Ambience")
if ambience and ambience:IsA("Sound") and ambience.SoundId ~= "" then
	ambience.Looped = true
	ambience:Play()
end

pickedEvent.OnClientEvent:Connect(function(id: number, newCount: number, newTotal: number, where: string?)
	count, total = newCount, newTotal
	hideFlower(id, true)
	showCount(true)
	if pickSound and pickSound:IsA("Sound") and pickSound.SoundId ~= "" then
		SoundService:PlayLocalSound(pickSound)
	end
	local place = where and WHERE_TEXT[where] or "Found one"
	toast("Edelweiss", string.format("%s  ·  %d of %d", place, count, total))
	if count >= total then
		task.delay(1.2, finale)
	end
end)

local ok, state = pcall(function()
	return getState:InvokeServer()
end)
if ok and type(state) == "table" then
	total = state.total or total
	for _, id in state.ids or {} do
		hideFlower(id, false)
		count += 1
	end
end
showCount(false)

----------------------------------------------------------------------------
-- First-visit hint
----------------------------------------------------------------------------

local touchOnly = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local hint = text(gui, if touchOnly
	then "Follow the trail north  ·  tap Run to sprint"
	else "Follow the trail north  ·  hold Shift to run  ·  E to pick", Enum.Font.BuilderSansMedium, 16, CREAM)
hint.AnchorPoint = Vector2.new(0.5, 1)
hint.Position = UDim2.new(0.5, 0, 1, -84)
hint.TextStrokeTransparency = 0.6
hint.TextStrokeColor3 = PINE
task.delay(9, function()
	TweenService:Create(hint, TweenInfo.new(1), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
end)

----------------------------------------------------------------------------
-- Firelight flicker (cosmetic, client-side)
----------------------------------------------------------------------------

local flickers: { [PointLight]: number } = {}
local function track(inst: Instance)
	if inst:IsA("PointLight") then
		flickers[inst] = inst.Brightness
	end
end
for _, inst in CollectionService:GetTagged("Flicker") do
	track(inst)
end
CollectionService:GetInstanceAddedSignal("Flicker"):Connect(track)

local seedOf: { [PointLight]: number } = {}
RunService.RenderStepped:Connect(function()
	local t = os.clock()
	for light, base in flickers do
		local seed = seedOf[light]
		if not seed then
			seed = math.random() * 100
			seedOf[light] = seed
		end
		light.Brightness = base * (0.8 + 0.35 * (math.noise(t * 3.1, seed) + 0.5))
	end
end)

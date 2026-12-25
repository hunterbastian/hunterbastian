--[[
	DebugPanel: the creature lab. Pick a preset body, then drag the sliders
	and watch the walk adapt live. Works with mouse and touch; on narrow
	screens it starts folded into a small "Lab" button.
]]

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Def = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Def"))

local DebugPanel = {}

local C = {
	card = Color3.fromRGB(246, 242, 232),
	ink = Color3.fromRGB(40, 39, 33),
	muted = Color3.fromRGB(118, 113, 99),
	line = Color3.fromRGB(214, 207, 190),
	accent = Color3.fromRGB(96, 122, 70),
	accentInk = Color3.fromRGB(246, 242, 232),
	track = Color3.fromRGB(222, 215, 198),
}
local FONT = Enum.Font.GothamMedium
local FONT_BOLD = Enum.Font.GothamBold

local function corner(parent, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = parent
	return c
end

local function label(parent, text, size, font, color, align)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Font = font or FONT
	t.TextSize = size
	t.TextColor3 = color or C.ink
	t.TextXAlignment = align or Enum.TextXAlignment.Left
	t.Text = text
	t.Size = UDim2.new(1, 0, 0, size + 4)
	t.TextWrapped = true
	t.Parent = parent
	return t
end

local function button(parent, text)
	local b = Instance.new("TextButton")
	b.AutoButtonColor = false
	b.Font = FONT_BOLD
	b.TextSize = 13
	b.Text = text
	b.BackgroundColor3 = C.card
	b.TextColor3 = C.ink
	b.Size = UDim2.new(0, 80, 0, 32)
	corner(b, 16)
	local s = Instance.new("UIStroke")
	s.Color = C.line
	s.Thickness = 1
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = b
	b.Parent = parent
	return b
end

-- A horizontal slider. onChange(value, final) fires while dragging and once
-- more with final = true on release.
local function slider(parent, order, name, min, max, step, format, onChange)
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, 48)
	row.LayoutOrder = order
	row.Parent = parent

	local title = label(row, name, 13, FONT, C.ink)
	title.Size = UDim2.new(0.6, 0, 0, 18)
	local readout = label(row, "", 13, FONT_BOLD, C.accent, Enum.TextXAlignment.Right)
	readout.Size = UDim2.new(0.4, 0, 0, 18)
	readout.Position = UDim2.new(0.6, 0, 0, 0)

	-- the hit area is tall so it is easy to grab with a thumb
	local hit = Instance.new("TextButton")
	hit.Text = ""
	hit.AutoButtonColor = false
	hit.BackgroundTransparency = 1
	hit.Size = UDim2.new(1, 0, 0, 28)
	hit.Position = UDim2.new(0, 0, 0, 20)
	hit.Parent = row

	local bar = Instance.new("Frame")
	bar.BackgroundColor3 = C.track
	bar.BorderSizePixel = 0
	bar.AnchorPoint = Vector2.new(0, 0.5)
	bar.Position = UDim2.new(0, 0, 0.5, 0)
	bar.Size = UDim2.new(1, 0, 0, 6)
	corner(bar, 3)
	bar.Parent = hit

	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = C.accent
	fill.BorderSizePixel = 0
	fill.Size = UDim2.new(0, 0, 1, 0)
	corner(fill, 3)
	fill.Parent = bar

	local knob = Instance.new("Frame")
	knob.BackgroundColor3 = C.card
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Size = UDim2.new(0, 20, 0, 20)
	knob.Position = UDim2.new(0, 0, 0.5, 0)
	corner(knob, 10)
	local ks = Instance.new("UIStroke")
	ks.Color = C.accent
	ks.Thickness = 3
	ks.Parent = knob
	knob.Parent = bar

	local value = min
	local function show(v)
		value = v
		local f = (v - min) / (max - min)
		fill.Size = UDim2.new(f, 0, 1, 0)
		knob.Position = UDim2.new(f, 0, 0.5, 0)
		readout.Text = format(v)
	end

	local dragging = false
	local function fromX(x)
		local f = math.clamp((x - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
		local v = min + f * (max - min)
		if step then
			v = min + math.floor((v - min) / step + 0.5) * step
		end
		if v ~= value then
			show(v)
			onChange(v, false)
		end
	end

	hit.InputBegan:Connect(function(input)
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
			dragging = true
			fromX(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if not dragging then
			return
		end
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseMovement or t == Enum.UserInputType.Touch then
			fromX(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		local t = input.UserInputType
		if dragging and (t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch) then
			dragging = false
			onChange(value, true)
		end
	end)

	return { set = show }
end

function DebugPanel.mount(Creatures)
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "CreatureLab"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local scale = Instance.new("UIScale")
	scale.Parent = gui

	local card = Instance.new("Frame")
	card.Name = "Card"
	card.AnchorPoint = Vector2.new(1, 0)
	card.Position = UDim2.new(1, -12, 0, 12)
	card.Size = UDim2.new(0, 280, 0, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.BackgroundColor3 = C.card
	card.BackgroundTransparency = 0.04
	corner(card, 14)
	local stroke = Instance.new("UIStroke")
	stroke.Color = C.line
	stroke.Parent = card
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 12)
	pad.PaddingBottom = UDim.new(0, 14)
	pad.PaddingLeft = UDim.new(0, 14)
	pad.PaddingRight = UDim.new(0, 14)
	pad.Parent = card
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 8)
	list.Parent = card
	card.Parent = gui

	-- header row
	local header = Instance.new("Frame")
	header.BackgroundTransparency = 1
	header.Size = UDim2.new(1, 0, 0, 30)
	header.LayoutOrder = 1
	header.Parent = card
	local eyebrow = label(header, "VELD · CREATURE LAB", 11, FONT_BOLD, C.muted)
	eyebrow.Size = UDim2.new(1, -40, 0, 14)
	local title = label(header, "", 18, FONT_BOLD, C.ink)
	title.Position = UDim2.new(0, 0, 0, 13)
	title.Size = UDim2.new(1, -40, 0, 20)
	local fold = button(header, "–")
	fold.Size = UDim2.new(0, 32, 0, 32)
	fold.AnchorPoint = Vector2.new(1, 0)
	fold.Position = UDim2.new(1, 0, 0, 0)

	-- presets
	local presetRow = Instance.new("Frame")
	presetRow.BackgroundTransparency = 1
	presetRow.Size = UDim2.new(1, 0, 0, 32)
	presetRow.LayoutOrder = 2
	presetRow.Parent = card
	local rowList = Instance.new("UIListLayout")
	rowList.FillDirection = Enum.FillDirection.Horizontal
	rowList.Padding = UDim.new(0, 6)
	rowList.Parent = presetRow
	local presetButtons = {}
	for _, name in Def.PRESET_ORDER do
		local b = button(presetRow, Def.PRESETS[name].label)
		b.Size = UDim2.new(1 / 3, -4, 0, 32)
		presetButtons[name] = b
	end

	local body = Instance.new("Frame")
	body.BackgroundTransparency = 1
	body.Size = UDim2.new(1, 0, 0, 0)
	body.AutomaticSize = Enum.AutomaticSize.Y
	body.LayoutOrder = 3
	body.Parent = card
	local bodyList = Instance.new("UIListLayout")
	bodyList.SortOrder = Enum.SortOrder.LayoutOrder
	bodyList.Padding = UDim.new(0, 4)
	bodyList.Parent = body

	local params = Creatures.localParams()
	-- the local creature changes at once; the server hears about it at most
	-- five times a second (Creatures throttles), and always gets the last value
	local function push(_final)
		Creatures.setLocal(params)
	end

	local L = Def.LIMITS
	local times = function(v)
		return string.format("× %.2f", v)
	end
	local sliders = {}
	sliders.legPairs = slider(body, 1, "Leg pairs", L.legPairs[1], L.legPairs[2], 1, function(v)
		return string.format("%d  (%d legs)", v, v * 2)
	end, function(v, final)
		params.legPairs = v
		push(final)
	end)
	sliders.legLength = slider(body, 2, "Leg length", L.legLength[1], L.legLength[2], 0.01, times, function(v, final)
		params.legLength = v
		push(final)
	end)
	sliders.spineLength = slider(body, 3, "Spine length", L.spineLength[1], L.spineLength[2], 0.01, times, function(v, final)
		params.spineLength = v
		push(final)
	end)
	sliders.thickness = slider(body, 4, "Body thickness", L.thickness[1], L.thickness[2], 0.01, times, function(v, final)
		params.thickness = v
		push(final)
	end)

	local readout = label(body, "", 13, FONT, C.ink)
	readout.LayoutOrder = 5
	readout.Size = UDim2.new(1, 0, 0, 36)
	local hint = label(body, "", 11, FONT, C.muted)
	hint.LayoutOrder = 6
	hint.Size = UDim2.new(1, 0, 0, 30)
	hint.Text = if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
		then "Stick to walk, button to jump, drag to look."
		else "WASD to walk, Space to jump, right-drag to look. Feel values: ReplicatedStorage › Tuning."

	local function syncAll()
		params = Creatures.localParams()
		for key, s in sliders do
			s.set(params[key])
		end
		for name, b in presetButtons do
			local on = name == params.preset
			b.BackgroundColor3 = if on then C.accent else C.card
			b.TextColor3 = if on then C.accentInk else C.ink
		end
		title.Text = Def.PRESETS[params.preset].label
	end

	local function showStats(rig)
		if not rig then
			return
		end
		local b = rig.body
		readout.Text = string.format(
			"%s · step %.2f s · %.1f studs/s\n%d legs · %d parts",
			Def.gaitName(#b.legs // 2),
			b.stepDur,
			b.walkSpeed,
			#b.legs,
			#b.parts
		)
	end

	for name, b in presetButtons do
		b.Activated:Connect(function()
			params = Def.defaultParams(name)
			push(true)
			syncAll()
		end)
	end

	local folded = false
	local function setFolded(v)
		folded = v
		presetRow.Visible = not v
		body.Visible = not v
		fold.Text = if v then "+" else "–"
	end
	fold.Activated:Connect(function()
		setFolded(not folded)
	end)

	Creatures.changed.Event:Connect(function(rig)
		showStats(rig)
	end)

	local function fit()
		local camera = Workspace.CurrentCamera
		local w = if camera then camera.ViewportSize.X else 1024
		scale.Scale = if w < 700 then 0.82 else 1
	end
	fit()
	if Workspace.CurrentCamera then
		Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end

	syncAll()
	showStats(Creatures.localRig())
	local camera = Workspace.CurrentCamera
	setFolded(camera ~= nil and camera.ViewportSize.X < 700)
	gui.Parent = player:WaitForChild("PlayerGui")
end

return DebugPanel

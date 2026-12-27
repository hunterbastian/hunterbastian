--!strict
-- The gear locker: your own avatar, standing on the mountain, with everything you can
-- wear down the right-hand side. Changes show on you straight away.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local GearCatalog = require(Shared.GearCatalog)
local GearModels = require(script.Parent.GearModels)
local Ui = require(script.Parent.Ui)
local Wardrobe = require(script.Parent.Wardrobe)

local LockerScreen = {}

local PALETTE = Config.Palette
local make = Ui.make
local WIDTH, ROW, CARD_TALL, GAP = 424, 384, 112, 12
local TIER_COLOR: { [string]: Color3 } =
	{ Bronze = PALETTE.bronze, Silver = PALETTE.silver, Gold = PALETTE.gold }

LockerScreen.slot = "skis" :: GearCatalog.Slot
LockerScreen.share = 0 -- how much of the screen the panel covers

type Card = { item: GearCatalog.Item, button: any, outline: any, label: any, view: any, drawn: boolean }

local ui: { [string]: any } = {}
local tabs: { [string]: any } = {}
local cards: { Card } = {}

-- How each slot is held up to be looked at: turn, distance, and how far from its middle
-- towards the front to look (skis are long, and the picture is on the shovel).
local POSE: { [string]: { any } } = {
	skis = { CFrame.Angles(0, 0, math.rad(-58)) * CFrame.Angles(math.rad(90), 0, 0), 5.6, 1.15 },
	poles = { CFrame.Angles(0, 0, math.rad(-58)), 6 },
	goggles = { CFrame.Angles(math.rad(8), math.rad(152), 0), 2.6 },
	helmet = { CFrame.Angles(math.rad(12), math.rad(145), 0), 3 },
	pack = { CFrame.Angles(math.rad(8), math.rad(32), 0), 4.4 },
}

-- A small picture of the item, made from the same model you wear.
local function draw(card: Card)
	local templates = GearModels.get(card.item)
	if not templates or card.drawn then
		return
	end
	card.drawn = true
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, template in templates do
		local half = template.Size / 2
		low = low:Min(template.CFrame.Position - half)
		high = high:Max(template.CFrame.Position + half)
	end
	local turn, distance = POSE[card.item.slot][1], POSE[card.item.slot][2]
	local ahead = Vector3.new(0, 0, POSE[card.item.slot][3] or 0)
	local hold = turn * CFrame.new(ahead - (low + high) / 2)
	for _, template in templates do
		local copy = template:Clone()
		copy.CFrame = hold * template.CFrame
		copy.Parent = card.view
	end
	local camera = Instance.new("Camera")
	camera.FieldOfView = 34
	camera.CFrame = CFrame.lookAt(Vector3.new(0, 0, distance), Vector3.zero)
	camera.Parent = card.view
	card.view.CurrentCamera = camera
end

local function refresh()
	local loadout = Wardrobe.mine()
	local wearing: string? = (loadout :: any)[LockerScreen.slot]
	for _, card in cards do
		local on = card.item.id == wearing
		card.outline.Transparency = if on then 0 else 1
		card.label.Text = if on then card.item.name .. " · on" else card.item.name
	end
	for id, tab in tabs do
		local on = id == LockerScreen.slot
		tab.label.TextColor3 = if on then PALETTE.bone else PALETTE.mist
		tab.line.Visible = on
	end
	ui.flip.Visible = LockerScreen.slot == "goggles" and wearing ~= nil
	ui.flip.Text = if loadout.gogglesDown then "Push them up" else "Pull them down"
	ui.note.Text = if LockerScreen.slot == "skis"
		then "Every item is yours. All skis ride the same."
		elseif wearing then "Pick it again to take it off."
		else "You are not wearing one."
	ui.note.Size = UDim2.new(1, if ui.flip.Visible then -190 else -48, 0, 40)
end

local function fill(slot: GearCatalog.Slot)
	LockerScreen.slot = slot
	for _, child in ui.list:GetChildren() do
		child:Destroy()
	end
	cards = {}
	local y = 0
	for _, tier in GearCatalog.Tiers do
		local heading = make("TextLabel", {
			Name = tier,
			Text = tier,
			Font = Ui.Bold,
			TextSize = 17,
			TextColor3 = TIER_COLOR[tier],
			TextXAlignment = Enum.TextXAlignment.Left,
			Position = UDim2.fromOffset(2, y),
			Size = UDim2.fromOffset(200, 24),
		}, ui.list)
		heading.LayoutOrder = y
		y += 28
		local items = GearCatalog.list(slot, tier)
		local wide = (ROW - GAP * (#items - 1)) / #items
		for column, item in items do
			local button = make("TextButton", {
				Name = item.name,
				Text = "",
				AutoButtonColor = true,
				Position = UDim2.fromOffset(2 + (column - 1) * (wide + GAP), y),
				Size = UDim2.fromOffset(wide, CARD_TALL),
				BackgroundColor3 = PALETTE.mist,
				BackgroundTransparency = 0.82,
			}, ui.list)
			Ui.round(button)
			local view = make("ViewportFrame", {
				Size = UDim2.new(1, 0, 0, 82),
				Ambient = Color3.fromRGB(170, 180, 196),
				LightColor = Color3.fromRGB(255, 244, 226),
				LightDirection = Vector3.new(-0.5, -0.8, -0.7),
			}, button)
			local label = make("TextLabel", {
				Text = item.name,
				Font = Ui.Medium,
				TextSize = 15,
				TextColor3 = PALETTE.bone,
				Position = UDim2.fromOffset(0, 85),
				Size = UDim2.new(1, 0, 0, 20),
			}, button)
			local outline = make("UIStroke", {
				Color = PALETTE.bone,
				Thickness = 2,
				Transparency = 1,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			}, button)
			button.Activated:Connect(function()
				Wardrobe.toggle(item)
				refresh()
			end)
			table.insert(
				cards,
				{ item = item, button = button, outline = outline, label = label, view = view, drawn = false }
			)
		end
		y += CARD_TALL + 14
	end
	ui.list.CanvasSize = UDim2.fromOffset(0, y)
	ui.list.CanvasPosition = Vector2.zero
	refresh()
end

function LockerScreen.create(parent: Instance, onClose: () -> ())
	local screen, stage, fit = Ui.stage(parent, "GearLocker", 6, function(size, compact)
		local margin = if compact then 14 else 40
		local tall = math.min(size.Y - margin * 2, 676)
		if ui.panel then
			ui.panel.Size = UDim2.fromOffset(WIDTH, tall)
			ui.panel.Position = UDim2.new(1, -margin, 0.5, 0)
			LockerScreen.share = (WIDTH + margin) / size.X
		end
	end)
	ui.screen = screen
	screen.Enabled = false

	local panel = Ui.panel(stage, "Panel", { AnchorPoint = Vector2.new(1, 0.5) })
	ui.panel = panel
	make("TextLabel", {
		Text = "Your gear",
		Font = Ui.Light,
		TextSize = 32,
		TextColor3 = PALETTE.bone,
		TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(24, 18),
		Size = UDim2.fromOffset(220, 36),
	}, panel)
	local done = make("TextButton", {
		Name = "Done",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -20, 0, 14),
		Size = UDim2.fromOffset(120, 44),
		BackgroundColor3 = PALETTE.bone,
		Font = Ui.Bold,
		TextSize = 18,
		TextColor3 = PALETTE.ink,
		Text = if UserInputService.KeyboardEnabled then "Done · key B" else "Done",
	}, panel)
	Ui.round(done)
	done.Activated:Connect(onClose)

	local each = (WIDTH - 32) / #GearCatalog.Slots
	for index, slot in GearCatalog.Slots do
		local tab = make("TextButton", {
			Name = slot.id,
			Position = UDim2.fromOffset(16 + (index - 1) * each, 66),
			Size = UDim2.fromOffset(each, 44),
			BackgroundTransparency = 1,
			Font = Ui.Bold,
			TextSize = 17,
			Text = slot.name,
		}, panel)
		local underline = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, 1),
			Size = UDim2.new(1, -16, 0, 2),
			BackgroundTransparency = 0,
			BackgroundColor3 = PALETTE.dusk,
		}, tab)
		tabs[slot.id] = { label = tab, line = underline }
		tab.Activated:Connect(function()
			fill(slot.id)
		end)
	end

	ui.list = make("ScrollingFrame", {
		Name = "List",
		Position = UDim2.fromOffset(22, 124),
		Size = UDim2.new(1, -34, 1, -180),
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = PALETTE.mist,
		ScrollingDirection = Enum.ScrollingDirection.Y,
	}, panel)
	ui.note = make("TextLabel", {
		Name = "Note",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 24, 1, -8),
		Size = UDim2.new(1, -48, 0, 40),
		Font = Ui.Medium,
		TextSize = 15,
		TextColor3 = PALETTE.mist,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, panel)
	ui.flip = make("TextButton", {
		Name = "Flip",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -20, 1, -8),
		Size = UDim2.fromOffset(146, 40),
		BackgroundColor3 = PALETTE.mist,
		BackgroundTransparency = 0.75,
		Font = Ui.Bold,
		TextSize = 16,
		TextColor3 = PALETTE.bone,
	}, panel)
	Ui.round(ui.flip)
	ui.flip.Activated:Connect(function()
		Wardrobe.flipGoggles()
		refresh()
	end)
	fit()
	fill("skis")
end

function LockerScreen.isOpen(): boolean
	return ui.screen ~= nil and ui.screen.Enabled
end

function LockerScreen.open()
	ui.screen.Enabled = true
	refresh()
	if UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled then
		GuiService.SelectedObject = cards[1].button
	end
end

function LockerScreen.close()
	ui.screen.Enabled = false
	if UserInputService.GamepadEnabled then
		GuiService.SelectedObject = nil
	end
end

-- Pictures appear as each model is ready, one a frame.
function LockerScreen.update()
	for _, card in cards do
		if not card.drawn then
			draw(card)
			return
		end
	end
end

return LockerScreen

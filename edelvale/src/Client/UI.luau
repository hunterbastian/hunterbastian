--!strict
-- UI: shared palette and small builders for Edelvale's interface.

local Players = game:GetService("Players")

local UI = {}

UI.CREAM = Color3.fromRGB(250, 246, 236)
UI.INK = Color3.fromRGB(42, 54, 46)
UI.PINE = Color3.fromRGB(30, 42, 36)
UI.GOLD = Color3.fromRGB(255, 214, 130)
UI.SAGE = Color3.fromRGB(206, 222, 204)
UI.CORE = Color3.fromRGB(226, 200, 120)

function UI.corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

function UI.text(parent: Instance, value: string, font: Enum.Font, size: number, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.AutomaticSize = Enum.AutomaticSize.XY
	l.Size = UDim2.new()
	l.Font = font
	l.TextSize = size
	l.TextColor3 = color
	l.Text = value
	l.Parent = parent
	return l
end

-- Wide tracking for small caps-style labels: "DISCOVERED" -> "D I S C O V E R E D".
function UI.spaced(value: string): string
	local out = {}
	for word in string.gmatch(string.upper(value), "%S+") do
		table.insert(out, (string.gsub(word, "(.)", "%1 "):sub(1, -2)))
	end
	return table.concat(out, "   ")
end

-- The little edelweiss drawn with rounded frames, at any size.
function UI.flowerIcon(parent: Instance, size: number, petalColor: Color3): Frame
	local icon = Instance.new("Frame")
	icon.Size = UDim2.fromOffset(size, size)
	icon.BackgroundTransparency = 1
	icon.Parent = parent
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		local petal = Instance.new("Frame")
		petal.Name = "Petal"
		petal.AnchorPoint = Vector2.new(0.5, 0.5)
		petal.Size = UDim2.fromOffset(size * 0.2, size * 0.45)
		petal.Position = UDim2.new(0.5, math.sin(a) * size * 0.25, 0.5, -math.cos(a) * size * 0.25)
		petal.Rotation = math.deg(a)
		petal.BackgroundColor3 = petalColor
		petal.BorderSizePixel = 0
		petal.Parent = icon
		UI.corner(petal, size)
	end
	local core = Instance.new("Frame")
	core.Name = "Center"
	core.AnchorPoint = Vector2.new(0.5, 0.5)
	core.Position = UDim2.fromScale(0.5, 0.5)
	core.Size = UDim2.fromOffset(size * 0.28, size * 0.28)
	core.BackgroundColor3 = UI.CORE
	core.BorderSizePixel = 0
	core.Parent = icon
	UI.corner(core, size)
	return icon
end

function UI.screen(name: string, order: number): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.DisplayOrder = order
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return gui
end

return UI

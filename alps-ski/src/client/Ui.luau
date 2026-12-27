--!strict
-- The few building blocks the HUD and the gear locker share.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local Ui = {}

local PALETTE = Config.Palette
Ui.Light = Enum.Font.BuilderSans
Ui.Medium = Enum.Font.BuilderSansMedium
Ui.Bold = Enum.Font.BuilderSansBold

function Ui.make(className: string, props: { [string]: any }, parent: Instance?): any
	local instance = Instance.new(className :: any) :: any
	if instance:IsA("GuiObject") then
		instance.BorderSizePixel = 0
		if className ~= "TextButton" then
			instance.BackgroundTransparency = 1
		end
	end
	for key, value in props do
		instance[key] = value
	end
	instance.Parent = parent
	return instance
end

function Ui.round(instance: Instance, radius: number?)
	Ui.make("UICorner", { CornerRadius = UDim.new(0, radius or 6) }, instance)
end

function Ui.panel(parent: Instance, name: string, props: { [string]: any }): Frame
	local frame = Ui.make("Frame", {
		Name = name,
		BackgroundColor3 = PALETTE.ink,
		BackgroundTransparency = 0.12,
	}, parent)
	for key, value in props do
		frame[key] = value
	end
	Ui.round(frame)
	return frame
end

-- A full-screen stage that keeps its proportions on any screen. Calls back with the
-- stage's size, now and whenever the window changes.
function Ui.stage(
	parent: Instance,
	name: string,
	order: number,
	onFit: (size: Vector2, compact: boolean) -> ()
)
	local screen = Ui.make("ScreenGui", {
		Name = name,
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = order,
	}, parent)
	local stage = Ui.make("Frame", {
		Name = "Stage",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
	}, screen)
	local scale = Ui.make("UIScale", {}, stage)
	local camera = Workspace.CurrentCamera
	local function fit()
		if camera then
			local view = camera.ViewportSize
			local factor = math.clamp(math.min(view.Y / 860, view.X / 1000), 0.68, 1.5)
			scale.Scale = factor
			-- The stage is scaled about its centre, so grow it to still fill the screen.
			stage.Size = UDim2.fromScale(1 / factor, 1 / factor)
			onFit(view / factor, view.Y < 520)
		end
	end
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end
	return screen, stage, fit
end

return Ui

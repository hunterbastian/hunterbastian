--!strict
-- Helpers for making parts.

local Build = {}

type Props = { [string]: any }

function Build.part(parent: Instance, size: Vector3, cframe: CFrame, color: Color3, props: Props?): Part
	return Build.shape("Part", parent, size, cframe, color, props) :: Part
end

function Build.shape(
	className: string,
	parent: Instance,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	props: Props?
)
	local part = Instance.new(className :: any) :: any
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Material = Enum.Material.SmoothPlastic
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	if props then
		for key, value in props do
			part[key] = value
		end
	end
	part.Parent = parent
	return part
end

-- A square pyramid from four corner wedges; stacked, they make a spruce.
function Build.pyramid(
	parent: Instance,
	width: number,
	height: number,
	base: CFrame,
	color: Color3,
	props: Props?
)
	for quarter = 0, 3 do
		local cframe = base
			* CFrame.Angles(0, quarter * math.pi / 2, 0)
			* CFrame.new(-width / 4, height / 2, width / 4)
		Build.shape(
			"CornerWedgePart",
			parent,
			Vector3.new(width / 2, height, width / 2),
			cframe,
			color,
			props
		)
	end
end

function Build.model(parent: Instance, name: string): Model
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent
	return model
end

function Build.folder(parent: Instance, name: string): Folder
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

-- Text on the front (-Z) face of a part.
function Build.sign(part: BasePart, text: string, color: Color3, face: Enum.NormalId?): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Face = face or Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.6
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.BuilderSansBold
	label.TextColor3 = color
	label.TextScaled = true
	label.Text = text
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0.16, 0)
	padding.PaddingBottom = UDim.new(0.16, 0)
	padding.Parent = label
	label.Parent = gui
	gui.Parent = part
	return label
end

return Build

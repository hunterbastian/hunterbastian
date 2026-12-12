--!strict
-- RetroLook: an old-console screen, after gsimone's PS2 / GameCube breakdown, as far as Roblox
-- allows. Roblox has no custom screen shaders, so the look is built from its own post effects
-- plus an overlay drawn over the world but under the HUD (so text stays crisp):
--
--   distance blur          a DepthOfFieldEffect that softens the far valley
--   bloom and sun shafts   the sky's Bloom and SunRays, pushed wider and softer
--   GameCube softness      a light BlurEffect on the 3D world only (the deflicker's soft look)
--   dither                 a tiled 4x4 ordered-dither pattern, chunky like a low-res frame
--   CRT                    scanlines and a vignette
--
-- Not possible in Roblox: truly rendering at a low resolution, real colour-depth reduction, and
-- composite-cable colour bleed. Those need a full-screen shader.
--
-- V (or the Look button, bottom left) switches between Retro and Modern.

local AssetService = game:GetService("AssetService")
local ContextActionService = game:GetService("ContextActionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")

local UI = require(script.Parent:WaitForChild("UI"))

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local DITHER_STRENGTH = 0.16 -- how far the dither pattern lightens and darkens
local SCANLINE_DARKNESS = 0.14
local VIGNETTE_DARKNESS = 0.38

----------------------------------------------------------------------------
-- Post effects. Made by this LocalScript, so they exist only for this player.
----------------------------------------------------------------------------

local depth = Instance.new("DepthOfFieldEffect")
depth.Name = "RetroDistanceBlur"
depth.FocusDistance = 60
depth.InFocusRadius = 50
depth.FarIntensity = 0.16 -- the peaks soften but stay readable
depth.NearIntensity = 0
depth.Enabled = false
depth.Parent = Lighting

local soften = Instance.new("BlurEffect")
soften.Name = "RetroSoften"
soften.Size = 2
soften.Enabled = false
soften.Parent = Lighting

local grade = Instance.new("ColorCorrectionEffect")
grade.Name = "RetroGrade"
grade.Brightness = 0.03 -- the scanlines and vignette take a little light away
grade.Contrast = -0.05
grade.Saturation = 0.1 -- console games ran a little richer
grade.TintColor = Color3.fromRGB(255, 249, 242)
grade.Enabled = false
grade.Parent = Lighting

-- The sky's own Bloom and SunRays (made by the server) are tuned while Retro is on and put back
-- after. Changing them here only changes them for this player.
local bloom: BloomEffect? = nil
local rays: SunRaysEffect? = nil
local modernBloom = { intensity = 0, size = 0, threshold = 0 }
local modernRays = { intensity = 0, spread = 0 }

----------------------------------------------------------------------------
-- The screen overlay
----------------------------------------------------------------------------

local screen = Instance.new("ScreenGui")
screen.Name = "RetroScreen"
screen.IgnoreGuiInset = true
screen.ResetOnSpawn = false
screen.DisplayOrder = 0 -- under the HUD (1) and the XP bar (2)
screen.Enabled = false
screen.Parent = player:WaitForChild("PlayerGui")

-- Paint a small image in code. Returns nil where EditableImage isn't available.
local function paint(w: number, h: number, pixel: (x: number, y: number) -> (number, number)): Content?
	local ok, result = pcall(function(): Content
		local image = AssetService:CreateEditableImage({ Size = Vector2.new(w, h) })
		local pixels = buffer.create(w * h * 4)
		for y = 0, h - 1 do
			for x = 0, w - 1 do
				local shade, alpha = pixel(x, y)
				local i = (y * w + x) * 4
				buffer.writeu8(pixels, i, shade)
				buffer.writeu8(pixels, i + 1, shade)
				buffer.writeu8(pixels, i + 2, shade)
				buffer.writeu8(pixels, i + 3, math.floor(math.clamp(alpha, 0, 1) * 255 + 0.5))
			end
		end
		image:WritePixelsBuffer(Vector2.zero, Vector2.new(w, h), pixels)
		return Content.fromObject(image)
	end)
	return if ok then result else nil
end

local function layer(name: string, content: Content, tile: Vector2?, pixelated: boolean): boolean
	local ok = pcall(function()
		local l = Instance.new("ImageLabel")
		l.Name = name
		l.BackgroundTransparency = 1
		l.Size = UDim2.fromScale(1, 1)
		l.ImageContent = content
		if tile then
			l.ScaleType = Enum.ScaleType.Tile
			l.TileSize = UDim2.fromOffset(tile.X, tile.Y)
		end
		l.ResampleMode = if pixelated then Enum.ResamplerMode.Pixelated else Enum.ResamplerMode.Default
		l.Parent = screen
	end)
	return ok
end

-- Ordered dither: a 4x4 Bayer pattern that nudges each pixel lighter or darker.
local BAYER = { 0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5 }
local dither = paint(4, 4, function(x: number, y: number): (number, number)
	local v = (BAYER[y * 4 + x + 1] + 0.5) / 16 - 0.5
	return if v > 0 then 255 else 0, math.abs(v) * 2 * DITHER_STRENGTH
end)

-- Scanlines: every third row is darker.
local scan = paint(2, 3, function(_x: number, y: number): (number, number)
	return 0, if y == 2 then SCANLINE_DARKNESS else 0
end)

-- Vignette: the corners of the tube fall off into shadow.
local vignette = paint(64, 64, function(x: number, y: number): (number, number)
	local dx, dy = (x + 0.5) / 32 - 1, (y + 0.5) / 32 - 1
	local r = math.sqrt(dx * dx + dy * dy) / math.sqrt(2)
	local t = math.clamp((r - 0.45) / 0.55, 0, 1)
	return 0, t * t * (3 - 2 * t) * VIGNETTE_DARKNESS
end)

local painted = dither ~= nil
	and scan ~= nil
	and vignette ~= nil
	and layer("Dither", dither, Vector2.new(4, 4), true)
	and layer("Scanlines", scan, Vector2.new(2, 3), true)
	and layer("Vignette", vignette, nil, false)

if not painted then
	-- Without EditableImage: no dither, scanlines drawn as thin frames, a soft gradient vignette.
	screen:ClearAllChildren()
	local lines = Instance.new("Frame")
	lines.Name = "Scanlines"
	lines.BackgroundTransparency = 1
	lines.Size = UDim2.fromScale(1, 1)
	lines.Parent = screen
	local function drawLines()
		lines:ClearAllChildren()
		local height = camera.ViewportSize.Y
		for row = 0, math.min(math.ceil(height / 3), 600) - 1 do
			local line = Instance.new("Frame")
			line.BorderSizePixel = 0
			line.BackgroundColor3 = Color3.new(0, 0, 0)
			line.BackgroundTransparency = 1 - SCANLINE_DARKNESS
			line.Position = UDim2.fromOffset(0, row * 3 + 2)
			line.Size = UDim2.new(1, 0, 0, 1)
			line.Parent = lines
		end
	end
	drawLines()
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(drawLines)

	for _, rotation in { 0, 90 } do
		local edge = Instance.new("Frame")
		edge.Name = "Vignette"
		edge.BorderSizePixel = 0
		edge.BackgroundColor3 = Color3.new(0, 0, 0)
		edge.Size = UDim2.fromScale(1, 1)
		edge.Parent = screen
		local fade = Instance.new("UIGradient")
		fade.Rotation = rotation
		fade.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1 - VIGNETTE_DARKNESS * 0.6),
			NumberSequenceKeypoint.new(0.2, 1),
			NumberSequenceKeypoint.new(0.8, 1),
			NumberSequenceKeypoint.new(1, 1 - VIGNETTE_DARKNESS * 0.6),
		})
		fade.Parent = edge
	end
end

----------------------------------------------------------------------------
-- The Look button and switching
----------------------------------------------------------------------------

local controls = UI.screen("EdelvaleLook", 3)
local button = Instance.new("TextButton")
button.Name = "Look"
button.AnchorPoint = Vector2.new(0, 1)
button.Position = UDim2.new(0, 16, 1, -16)
button.Size = UDim2.fromOffset(0, 30)
button.AutomaticSize = Enum.AutomaticSize.X
button.BackgroundColor3 = UI.CREAM
button.BackgroundTransparency = 0.08
button.AutoButtonColor = true
button.Font = Enum.Font.BuilderSansBold
button.TextSize = 12
button.TextColor3 = UI.INK
button.Parent = controls
UI.corner(button, 15)
local padding = Instance.new("UIPadding")
padding.PaddingLeft = UDim.new(0, 14)
padding.PaddingRight = UDim.new(0, 14)
padding.Parent = button

local retro = true

local function apply()
	depth.Enabled = retro
	soften.Enabled = retro
	grade.Enabled = retro
	screen.Enabled = retro
	local b, r = bloom, rays
	if b then
		b.Intensity = if retro then 0.85 else modernBloom.intensity
		b.Size = if retro then 40 else modernBloom.size
		b.Threshold = if retro then 1.15 else modernBloom.threshold
	end
	if r then
		r.Intensity = if retro then 0.1 else modernRays.intensity
		r.Spread = if retro then 0.75 else modernRays.spread
	end
	button.Text = UI.spaced(if retro then "Look  Retro" else "Look  Modern")
	player:SetAttribute("Look", if retro then "Retro" else "Modern")
end

local function toggle()
	retro = not retro
	apply()
end

button.Activated:Connect(toggle)
-- Other scripts (and Studio testing) can switch the look through the player's "Look" attribute.
player:GetAttributeChangedSignal("Look"):Connect(function()
	local want = player:GetAttribute("Look") ~= "Modern"
	if want ~= retro then
		retro = want
		apply()
	end
end)
ContextActionService:BindAction("Look", function(_, state: Enum.UserInputState)
	if state == Enum.UserInputState.Begin then
		toggle()
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.V)

apply()

-- Once the server has set up the sky, remember its Bloom and SunRays so Modern can put them back.
task.spawn(function()
	while workspace:GetAttribute("WorldReady") ~= true do
		workspace:GetAttributeChangedSignal("WorldReady"):Wait()
	end
	bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	rays = Lighting:FindFirstChildOfClass("SunRaysEffect")
	local b, r = bloom, rays
	if b then
		modernBloom.intensity, modernBloom.size, modernBloom.threshold = b.Intensity, b.Size, b.Threshold
	end
	if r then
		modernRays.intensity, modernRays.spread = r.Intensity, r.Spread
	end
	apply()
end)

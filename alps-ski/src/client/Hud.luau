--!strict
-- Quiet interface: speed at the bottom, clock at the top, the mountain down the side.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)

local Hud = {}

local PALETTE = Config.Palette
local LIGHT = Enum.Font.BuilderSans
local MEDIUM = Enum.Font.BuilderSansMedium
local BOLD = Enum.Font.BuilderSansBold
local TRACK = 250

type Handlers = { pickRun: (string) -> (), restart: () -> (), rideUp: () -> () }

local ui: { [string]: any } = {}
local toastId = 0

local function make(className: string, props: { [string]: any }, parent: Instance?): any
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

local function text(
	parent: Instance,
	name: string,
	font: Enum.Font,
	size: number,
	color: Color3,
	props: { [string]: any }
)
	local label = make("TextLabel", {
		Name = name,
		Font = font,
		TextSize = size,
		TextColor3 = color,
		Text = "",
	}, parent)
	for key, value in props do
		label[key] = value
	end
	if color == PALETTE.ink then
		-- Dark text straight on the snow; the pale outline keeps it readable over rock.
		make("UIStroke", { Color = PALETTE.bone, Transparency = 0.35, Thickness = 1.5 }, label)
	end
	return label
end

local function panel(parent: Instance, name: string, props: { [string]: any }): Frame
	local frame = make("Frame", {
		Name = name,
		BackgroundColor3 = PALETTE.ink,
		BackgroundTransparency = 0.12,
	}, parent)
	for key, value in props do
		frame[key] = value
	end
	make("UICorner", { CornerRadius = UDim.new(0, 6) }, frame)
	return frame
end

local function choice(
	parent: Instance,
	index: number,
	title: string,
	detail: string,
	color: Color3,
	onPick: () -> ()
)
	local button = make("TextButton", {
		Name = title,
		Size = UDim2.fromOffset(176, 58),
		Position = UDim2.fromOffset((index - 1) * 186, 0),
		BackgroundColor3 = PALETTE.ink,
		BackgroundTransparency = 0.12,
		AutoButtonColor = true,
		Text = "",
	}, parent)
	make("UICorner", { CornerRadius = UDim.new(0, 6) }, button)
	local dot = make("Frame", {
		Size = UDim2.fromOffset(14, 14),
		Position = UDim2.fromOffset(16, 22),
		BackgroundTransparency = 0,
		BackgroundColor3 = color,
	}, button)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)
	make("UIStroke", { Color = PALETTE.bone, Thickness = 1.5, Transparency = 0.2 }, dot)
	make("TextLabel", {
		Text = title,
		Font = BOLD,
		TextSize = 19,
		TextColor3 = PALETTE.bone,
		TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(42, 9),
		Size = UDim2.fromOffset(120, 22),
	}, button)
	make("TextLabel", {
		Text = detail,
		Font = MEDIUM,
		TextSize = 14,
		TextColor3 = PALETTE.mist,
		TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(42, 31),
		Size = UDim2.fromOffset(120, 18),
	}, button)
	button.Activated:Connect(onPick)
	return button
end

function Hud.create(parent: Instance, handlers: Handlers)
	local screen = make("ScreenGui", {
		Name = "SkiHud",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 5,
	}, parent)
	local stage = make("Frame", {
		Name = "Stage",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
	}, screen)
	local scale = make("UIScale", {}, stage)
	ui.screen, ui.stage, ui.scale = screen, stage, scale

	-- Speed, altitude, slope.
	local dash = make("Frame", {
		Name = "Dash",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -26),
		Size = UDim2.fromOffset(460, 96),
	}, stage)
	ui.dash = dash
	ui.speed = text(dash, "Speed", LIGHT, 84, PALETTE.ink, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromOffset(180, 74),
	})
	text(dash, "Unit", MEDIUM, 15, PALETTE.ink, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 74),
		Size = UDim2.fromOffset(120, 18),
		Text = "km/h",
	})
	ui.altitude = text(dash, "Altitude", MEDIUM, 24, PALETTE.ink, {
		Position = UDim2.fromOffset(0, 34),
		Size = UDim2.fromOffset(130, 28),
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	text(dash, "AltitudeLabel", MEDIUM, 15, PALETTE.ink, {
		Position = UDim2.fromOffset(0, 62),
		Size = UDim2.fromOffset(130, 18),
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "altitude",
	})
	ui.slope = text(dash, "Slope", MEDIUM, 24, PALETTE.ink, {
		Position = UDim2.fromOffset(330, 34),
		Size = UDim2.fromOffset(130, 28),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	text(dash, "SlopeLabel", MEDIUM, 15, PALETTE.ink, {
		Position = UDim2.fromOffset(330, 62),
		Size = UDim2.fromOffset(130, 18),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "slope",
	})

	-- Clock.
	local clock = panel(stage, "Clock", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 52),
		Size = UDim2.fromOffset(330, 92),
		Visible = false,
	})
	ui.clock = clock
	ui.time = text(clock, "Time", LIGHT, 52, PALETTE.bone, {
		Position = UDim2.fromOffset(0, 8),
		Size = UDim2.new(1, 0, 0, 48),
	})
	ui.runInfo = text(clock, "RunInfo", MEDIUM, 17, PALETTE.mist, {
		Position = UDim2.fromOffset(0, 58),
		Size = UDim2.new(1, 0, 0, 22),
	})

	-- Progress down the mountain.
	local track = make("Frame", {
		Name = "Track",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -34, 0.5, 0),
		Size = UDim2.fromOffset(3, TRACK),
		BackgroundTransparency = 0.35,
		BackgroundColor3 = PALETTE.bone,
	}, stage)
	make("UIStroke", { Color = PALETTE.ink, Transparency = 0.75, Thickness = 1 }, track)
	ui.track = track
	ui.marker = make("Frame", {
		Name = "Marker",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromOffset(13, 13),
		BackgroundTransparency = 0,
		BackgroundColor3 = PALETTE.dusk,
	}, track)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, ui.marker)
	make("UIStroke", { Color = PALETTE.bone, Thickness = 2 }, ui.marker)

	-- Short messages.
	ui.toast = panel(stage, "Toast", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 158),
		Size = UDim2.fromOffset(330, 44),
		Visible = false,
	})
	ui.toastText = text(ui.toast, "Message", BOLD, 21, PALETTE.bone, { Size = UDim2.fromScale(1, 1) })

	-- Touch screens have no R key.
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		local again = make("TextButton", {
			Name = "Restart",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -28, 0, 70),
			Size = UDim2.fromOffset(120, 64),
			BackgroundColor3 = PALETTE.ink,
			BackgroundTransparency = 0.12,
			Font = BOLD,
			TextSize = 19,
			TextColor3 = PALETTE.bone,
			Text = "Restart",
		}, stage)
		make("UICorner", { CornerRadius = UDim.new(0, 6) }, again)
		again.Activated:Connect(handlers.restart)
	end

	-- Controls, shown at the start.
	ui.hints = panel(stage, "Hints", {
		Position = UDim2.new(0, 28, 1, -28),
		AnchorPoint = Vector2.new(0, 1),
		Size = UDim2.fromOffset(262, 176),
	})
	local keys = if UserInputService.KeyboardEnabled
		then {
			{ "A  D", "Turn" },
			{ "W", "Push off, then tuck" },
			{ "S", "Brake" },
			{ "Space", "Jump" },
			{ "R", "Back to the start" },
			{ "F", "Skis on or off" },
		}
		else {
			{ "Stick", "Turn" },
			{ "Forward", "Push off, then tuck" },
			{ "Back", "Brake" },
			{ "Jump", "Jump" },
		}
	ui.hints.Size = UDim2.fromOffset(262, 20 + #keys * 26)
	for index, row in keys do
		for column = 1, 2 do
			make("TextLabel", {
				Text = row[column],
				Font = if column == 1 then BOLD else MEDIUM,
				TextSize = 16,
				TextColor3 = if column == 1 then PALETTE.bone else PALETTE.mist,
				TextXAlignment = Enum.TextXAlignment.Left,
				Position = UDim2.fromOffset(if column == 1 then 16 else 88, 10 + (index - 1) * 26),
				Size = UDim2.fromOffset(if column == 1 then 70 else 166, 26),
			}, ui.hints)
		end
	end

	-- Run picker.
	ui.picker = make("Frame", {
		Name = "Picker",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 70),
		Size = UDim2.fromOffset(548, 58),
		Visible = false,
	}, stage)
	for index, run in Config.Runs do
		local detail = if UserInputService.KeyboardEnabled
			then `{run.grade} run · key {index}`
			else `{run.grade} run`
		choice(ui.picker, index, run.name, detail, run.color, function()
			handlers.pickRun(run.id)
		end)
	end
	local detail = if UserInputService.KeyboardEnabled then "Ride up · key G" else "Ride up"
	ui.ride = choice(ui.picker, #Config.Runs + 1, "Gondola", detail, PALETTE.dusk, handlers.rideUp)

	-- Result card.
	local card = panel(stage, "Result", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.46),
		Size = UDim2.fromOffset(400, 214),
		Visible = false,
	})
	ui.card = card
	local function line(name: string, font: Enum.Font, size: number, color: Color3, y: number, height: number)
		ui[name] = make("TextLabel", {
			Name = name,
			Font = font,
			TextSize = size,
			TextColor3 = color,
			Text = "",
			Position = UDim2.fromOffset(0, y),
			Size = UDim2.new(1, 0, 0, height),
		}, card)
	end
	line("cardRun", MEDIUM, 18, PALETTE.mist, 24, 22)
	line("cardTime", LIGHT, 72, PALETTE.bone, 48, 70)
	line("cardMedal", BOLD, 22, PALETTE.gold, 124, 26)
	line("cardNote", MEDIUM, 17, PALETTE.mist, 156, 22)

	local function fit()
		local camera = Workspace.CurrentCamera
		if camera then
			local view = camera.ViewportSize
			local factor = math.clamp(math.min(view.Y / 860, view.X / 1000), 0.68, 1.5)
			scale.Scale = factor
			-- The stage is scaled about its centre, so grow it to still fill the screen.
			stage.Size = UDim2.fromScale(1 / factor, 1 / factor)
			-- On short screens the hints would sit under the thumbstick.
			ui.compact = view.Y < 520
		end
	end
	fit()
	local camera = Workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end
	if ui.compact then
		ui.hints.Position = UDim2.fromOffset(28, 70)
		ui.hints.AnchorPoint = Vector2.zero
	end
end

function Hud.update(speed: number, altitude: number, slope: number, progress: number)
	ui.speed.Text = tostring(math.floor(speed + 0.5))
	ui.altitude.Text = Format.thousands(altitude) .. " m"
	ui.slope.Text = string.format("%d°", math.floor(slope + 0.5))
	ui.marker.Position = UDim2.fromScale(0.5, math.clamp(progress, 0, 1))
end

function Hud.showDash(visible: boolean)
	ui.dash.Visible = visible
	ui.track.Visible = visible
end

function Hud.showPicker(visible: boolean, withGondola: boolean?)
	ui.picker.Visible = visible
	ui.ride.Visible = withGondola == true
	-- Keep the row centred whether it holds three choices or four.
	ui.picker.Size = UDim2.fromOffset(if withGondola then 734 else 548, 58)
end

function Hud.hideHints()
	if ui.hints.Visible then
		ui.hints.Visible = false
	end
end

function Hud.clock(run: Config.Run?, time: number, gate: number, gates: number, missed: number)
	ui.clock.Visible = run ~= nil
	if run then
		ui.time.Text = Format.time(time)
		local info = `{run.name}  ·  gate {math.min(gate, gates)} of {gates}`
		if missed > 0 then
			info ..= `  ·  +{missed * Config.MissedGatePenalty} s`
		end
		ui.runInfo.Text = info
	end
end

function Hud.toast(message: string, color: Color3?)
	toastId += 1
	local id = toastId
	ui.toastText.Text = message
	ui.toastText.TextColor3 = color or PALETTE.bone
	ui.toastText.TextTransparency = 0
	ui.toast.BackgroundTransparency = 0.12
	ui.toast.Visible = true
	task.delay(1.6, function()
		if toastId == id then
			local fade = TweenInfo.new(0.4)
			TweenService:Create(ui.toastText, fade, { TextTransparency = 1 }):Play()
			TweenService:Create(ui.toast, fade, { BackgroundTransparency = 1 }):Play()
		end
	end)
end

export type Result = {
	runId: string,
	time: number,
	missed: number,
	medal: string?,
	isBest: boolean,
	best: number?,
	previous: number?,
}

function Hud.result(result: Result)
	local run = Config.getRun(result.runId)
	if not run then
		return
	end
	ui.cardRun.Text = `{run.name}  ·  {run.grade} run`
	ui.cardTime.Text = Format.time(result.time)
	if result.medal then
		ui.cardMedal.Text = result.medal
		ui.cardMedal.TextColor3 = (PALETTE :: any)[string.lower(result.medal)]
	else
		ui.cardMedal.Text = `Bronze is {Format.time(run.bronze)}`
		ui.cardMedal.TextColor3 = PALETTE.mist
	end
	local note
	if result.isBest and result.previous then
		note = string.format("Personal best, by %.2f s", result.previous - result.time)
	elseif result.isBest then
		note = "First time on the board"
	elseif result.best then
		note = "Your best is " .. Format.time(result.best)
	else
		note = ""
	end
	if result.missed > 0 then
		local plural = if result.missed == 1 then "gate" else "gates"
		note ..= `  ·  {result.missed} {plural} missed, +{result.missed * Config.MissedGatePenalty} s`
	end
	ui.cardNote.Text = note
	ui.card.Visible = true
end

function Hud.hideResult()
	ui.card.Visible = false
end

return Hud

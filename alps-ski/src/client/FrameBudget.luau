--!strict
-- Keeps the game smooth. Two jobs:
--   breathe() lets long work (building the horizon, painting it) share frames with
--   the game: it hands the frame back once its slice of time is used up.
--   The governor watches real frame times and steps scenery up or down to suit.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local FrameBudget = {}

-- 3 is everything, 1 is the essentials. Phones and tablets start at 2.
local handheld = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
FrameBudget.level = if handheld then 2 else 3
FrameBudget.handheld = handheld
FrameBudget.target = 1 / 60
FrameBudget.frame = 1 / 60 -- smoothed seconds per frame

local LOADING_SLICE, PLAYING_SLICE = 0.03, 0.004
local sliceStart = 0
local listeners: { (number) -> () } = {}

function FrameBudget.breathe()
	local loading = not Workspace:GetAttribute("CurtainUp")
	if os.clock() - sliceStart > (if loading then LOADING_SLICE else PLAYING_SLICE) then
		task.wait()
		sliceStart = os.clock()
	end
end

-- Calls back now, and again whenever the level changes.
function FrameBudget.onLevel(listener: (number) -> ())
	table.insert(listeners, listener)
	listener(FrameBudget.level)
end

local function setLevel(level: number)
	FrameBudget.level = level
	for _, listener in listeners do
		listener(level)
	end
end

local slow, fast = 0, 0
local drops = 0
function FrameBudget.sample(dt: number)
	if dt > 0.25 then
		return -- a hitch or a tabbed-out window, not a slow machine
	end
	FrameBudget.frame += (dt - FrameBudget.frame) * math.min(1, dt * 2)
	slow = if FrameBudget.frame > FrameBudget.target * 1.35 then slow + dt else 0
	fast = if FrameBudget.frame < FrameBudget.target * 1.08 then fast + dt else 0
	if slow > 3 and FrameBudget.level > 1 then
		slow = 0
		drops += 1
		setLevel(FrameBudget.level - 1)
	elseif fast > 20 * (1 + drops * 3) and FrameBudget.level < 3 then
		-- Climb back slowly, and more slowly each time, so it settles.
		fast = 0
		setLevel(FrameBudget.level + 1)
	end
end

-- In Studio, a small readout in the corner: frame time and scenery level.
local function readout()
	local gui = Instance.new("ScreenGui")
	gui.Name = "FrameBudget"
	gui.ResetOnSpawn = false
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(1, 1)
	label.Position = UDim2.new(1, -10, 1, -8)
	label.Size = UDim2.fromOffset(200, 16)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.BuilderSans
	label.TextSize = 14
	label.TextColor3 = Color3.fromRGB(22, 28, 35)
	label.TextXAlignment = Enum.TextXAlignment.Right
	label.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	while gui.Parent do
		label.Text =
			string.format("%.1f ms  ·  scenery %d of 3", FrameBudget.frame * 1000, FrameBudget.level)
		task.wait(0.5)
	end
end

function FrameBudget.start()
	if RunService:IsStudio() then
		task.spawn(readout)
	end
	RunService.Heartbeat:Connect(function(dt)
		if Workspace:GetAttribute("CurtainUp") then
			FrameBudget.sample(dt)
		end
	end)
end

return FrameBudget

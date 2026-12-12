--!strict
-- Movement: hold Shift (or tap Run on mobile) to run, with a gentle field-of-view lift.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local WorldConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("WorldConfig"))

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local BASE_FOV, RUN_FOV = 70, 78
local running = false
local humanoid: Humanoid? = nil

-- Each rank sets its own run speed (Adepts are a little quicker).
local function runSpeed(): number
	local fromRank = player:GetAttribute("RunSpeed")
	return if type(fromRank) == "number" then fromRank else WorldConfig.RunSpeed
end

local function apply()
	if humanoid then
		humanoid.WalkSpeed = if running then runSpeed() else WorldConfig.WalkSpeed
	end
end
player:GetAttributeChangedSignal("RunSpeed"):Connect(apply)

local function onCharacter(character: Model)
	local h = character:WaitForChild("Humanoid")
	if h:IsA("Humanoid") then
		humanoid = h
		running = false
		apply()
	end
end
player.CharacterAdded:Connect(onCharacter)
if player.Character then
	task.spawn(onCharacter, player.Character)
end

ContextActionService:BindAction("Run", function(_, state: Enum.UserInputState, input: InputObject)
	if input.UserInputType == Enum.UserInputType.Touch then
		if state == Enum.UserInputState.Begin then
			running = not running -- on touch, Run is a toggle
		end
	elseif state == Enum.UserInputState.Begin then
		running = true
	elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
		running = false
	end
	apply()
	return Enum.ContextActionResult.Pass
end, true, Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift, Enum.KeyCode.ButtonL3)
ContextActionService:SetTitle("Run", "Run")
ContextActionService:SetPosition("Run", UDim2.new(1, -130, 1, -150))

RunService.RenderStepped:Connect(function(dt: number)
	local moving = humanoid ~= nil and humanoid.MoveDirection.Magnitude > 0.1
	local target = if running and moving then RUN_FOV else BASE_FOV
	camera.FieldOfView += (target - camera.FieldOfView) * math.min(1, dt * 6)
end)

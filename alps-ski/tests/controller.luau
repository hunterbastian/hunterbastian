-- Drives the real SkiController with a stand-in engine: raycasts read the height function.
local Harness = require("./harness")
local E = Harness.environment
local Vector3, Enum = E.Vector3, E.Enum

local Mountain = Harness.load("shared/Mountain")
local LiftPath = Harness.load("shared/LiftPath")
local Config = Harness.load("shared/Config")
local RunTracker = Harness.load("shared/RunTracker")

-- Stand-in for a character: just the members the controller touches.
local changed = {}
local function fakeCharacter()
	local root = setmetatable({
		Size = Vector3.new(2, 2, 1),
		CFrame = E.CFrame.new(0, 1403, 122),
		AssemblyLinearVelocity = Vector3.zero,
		AssemblyAngularVelocity = Vector3.zero,
		Parent = true,
	}, {
		__index = function(part, key)
			return if key == "Position" then part.CFrame.Position else error("root has no " .. key)
		end,
	})
	local humanoid = {
		HipHeight = 2,
		Health = 100,
		PlatformStand = false,
		AutoRotate = true,
		ChangeState = function() end,
	}
	local attributes = { Skiing = true }
	local character = {
		WaitForChild = function(_, name)
			return if name == "Humanoid" then humanoid else root
		end,
		GetAttribute = function(_, name)
			return attributes[name]
		end,
		SetAttribute = function(_, name, value)
			attributes[name] = value
			for _, f in changed do
				f()
			end
		end,
		GetAttributeChangedSignal = function()
			return {
				Connect = function(_, f)
					table.insert(changed, f)
				end,
			}
		end,
	}
	return character, humanoid, root
end

local clock = 1000
local steer = Vector3.zero
local signal = { Connect = function() end }
local MATERIAL = {
	groomed = Enum.Material.Sand,
	powder = Enum.Material.Snow,
	ice = Enum.Material.Glacier,
	rock = Enum.Material.Slate,
}

E.RaycastParams = {
	new = function()
		return {}
	end,
}
Harness.services.UserInputService = { JumpRequest = signal }
Harness.services.Players = {
	LocalPlayer = {
		WaitForChild = function()
			error("no PlayerModule here")
		end,
	},
}
Harness.services.Workspace = {
	Raycast = function(_, from)
		local y = Mountain.height(from.X, from.Z)
		if y > from.Y then
			return nil
		end
		return {
			Position = Vector3.new(from.X, y, from.Z),
			Normal = Mountain.normal(from.X, from.Z),
			Material = MATERIAL[Mountain.surface(from.X, from.Z)],
		}
	end,
	Spherecast = function() end,
	GetServerTimeNow = function()
		return clock
	end,
}

return function(check)
	-- Swap the PlayerModule for a hand on the stick.
	local realRequire = E.require
	E.require = function(target)
		if target == "PlayerModule" then
			return {
				GetControls = function()
					return {
						GetMoveVector = function()
							return steer
						end,
					}
				end,
			}
		end
		return realRequire(target)
	end
	Harness.services.Players.LocalPlayer = {
		WaitForChild = function()
			return {
				WaitForChild = function()
					return "PlayerModule"
				end,
			}
		end,
	}
	local Controller = Harness.load("client/SkiController")

	local character, humanoid, root = fakeCharacter()
	Controller.bind(character)
	check("controller starts in ski mode", Controller.mode == "ski" and humanoid.PlatformStand)

	Controller.goToStart("red")
	local tracker = RunTracker.new()
	local finish, sunk = nil, 0
	for _ = 1, 60 * 120 do
		clock += 1 / 60
		local p = root.Position
		local gate = Mountain.gates("red")[tracker.nextGate]
		local tx = if gate then gate.x else Mountain.center("red", p.Z + 60)
		local tz = if gate then math.max(gate.z, p.Z + 25) else p.Z + 60
		local off = math.atan2(tx - p.X, tz - p.Z) - Controller.state.yaw
		steer = Vector3.new(math.clamp(-off * 3, -1, 1), 0, if finish or math.abs(off) < 0.12 then -1 else 0)
		Controller.step(1 / 60)
		sunk = math.max(sunk, Mountain.height(root.Position.X, root.Position.Z) - (root.Position.Y - 3))
		for _, event in RunTracker.update(tracker, root.Position, clock) do
			if event.kind == "finish" then
				finish = event
				Controller.autoBrake = true
			end
		end
		if finish and Controller.state.velocity.Magnitude < 1 then
			break
		end
	end
	check(
		"a full run through the controller finishes",
		finish ~= nil,
		finish and string.format("%.1f s, missed %d", finish.time, finish.missed) or "no finish"
	)
	check(
		"auto-brake stops you before the village",
		Controller.state.velocity.Magnitude < 1 and root.Position.Z < 4310,
		string.format("z %.0f", root.Position.Z)
	)
	check("the body never sinks into the snow", sunk < 0.9, string.format("%.2f studs", sunk))

	-- Gondola, from the first cabin to come round.
	local best, wait = 1, math.huge
	for cabin = 1, Config.Lift.cabins do
		local left = (2 * LiftPath.length - LiftPath.loopPosition(cabin, clock)) / Config.Lift.speed
		if left < wait then
			best, wait = cabin, left
		end
	end
	clock += wait + 0.15
	Controller.board(best)
	steer = Vector3.zero
	local seconds = 0
	while Controller.mode == "ride" and seconds < 120 do
		seconds += 1 / 60
		clock += 1 / 60
		Controller.step(1 / 60)
	end
	check(
		"the gondola drops you at the summit, on skis",
		Controller.mode == "ski" and root.Position.Z < 150 and root.Position.Y > 1390,
		string.format("%.0f s ride", seconds)
	)

	character:SetAttribute("Skiing", false)
	check("taking skis off hands control back", Controller.mode == "walk" and not humanoid.PlatformStand)
	E.require = realRequire
end

--[[
	Client entry point. Draws every player's creature and mounts the
	creature lab panel. Movement, jumping and the touch stick come from
	Roblox's built-in character controls.
]]

local Creatures = require(script:WaitForChild("Creatures"))
local DebugPanel = require(script:WaitForChild("DebugPanel"))

Creatures.start()
DebugPanel.mount(Creatures)

-- Loads the game's own modules outside Roblox, using Lune's Roblox datatypes.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local Harness = {}

local cache = {}
local function node(path)
	return setmetatable({ __path = path }, {
		__index = function(_, key)
			if key == "Parent" then
				return node((string.gsub(path, "/[^/]+$", "")))
			elseif key == "WaitForChild" or key == "FindFirstChild" then
				return function(_, name)
					return node(path .. "/" .. name)
				end
			end
			return node(path .. "/" .. key)
		end,
	})
end

Harness.services = {
	ReplicatedStorage = {
		WaitForChild = function(_, name)
			return node("src/" .. string.lower(name))
		end,
	},
}

local environment
local function load(target)
	local path = target.__path
	if cache[path] == nil then
		local file = if fs.isDir(path) then path .. "/init" else path
		local source = fs.readFile(file .. ".luau")
		local env = table.clone(environment)
		env.script = node(path)
		cache[path] = luau.load(source, { debugName = path, environment = env, codegenEnabled = true })()
	end
	return cache[path]
end

environment = {
	require = load,
	Vector2 = roblox.Vector2,
	Vector3 = roblox.Vector3,
	CFrame = roblox.CFrame,
	Color3 = roblox.Color3,
	UDim = roblox.UDim,
	UDim2 = roblox.UDim2,
	Region3 = roblox.Region3,
	NumberRange = roblox.NumberRange,
	NumberSequence = roblox.NumberSequence,
	NumberSequenceKeypoint = roblox.NumberSequenceKeypoint,
	ColorSequence = roblox.ColorSequence,
	Enum = roblox.Enum,
	Instance = roblox.Instance,
	typeof = typeof,
	task = {
		wait = function() end,
		spawn = function(f, ...)
			f(...)
		end,
		delay = function() end,
	},
	game = {
		GetService = function(_, name)
			return Harness.services[name] or error("no mock for service " .. name)
		end,
	},
}
Harness.environment = environment

function Harness.load(path)
	return load(node("src/" .. path))
end

-- Lune has no button events. Every handler is handed to `Harness.onButton`.
roblox.implementProperty("GuiButton", "Activated", function(button)
	return {
		Connect = function(_, handler)
			Harness.onButton(button, handler)
		end,
	}
end, function() end)
function Harness.onButton(_button, _handler) end

return Harness

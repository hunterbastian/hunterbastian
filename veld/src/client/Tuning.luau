-- Live copy of ReplicatedStorage.Tuning's attributes. Edit them in the
-- Properties panel while playing and the walk picks them up next frame.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Defaults = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TuningDefaults"))

local Tuning = {
	values = table.clone(Defaults),
	-- fires with the attribute name when a value that needs a rebuild changes
	rebuild = Instance.new("BindableEvent"),
}

local REBUILD = { BeadSpacing = true, WalkSpeedScale = true }

local config = ReplicatedStorage:WaitForChild("Tuning", 15)

local function pull()
	if not config then
		return
	end
	for key, value in Defaults do
		local a = config:GetAttribute(key)
		Tuning.values[key] = if type(a) == "number" then a else value
	end
end

pull()
if config then
	config.AttributeChanged:Connect(function(name)
		pull()
		if REBUILD[name] then
			Tuning.rebuild:Fire(name)
		end
	end)
end

return Tuning

--!strict
-- Discovery: walk into a named place for the first time to discover it for XP.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Zones = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Zones"))
local Profiles = require(script.Parent.Profiles)
local Progression = require(script.Parent.Progression)

local Discovery = {}

local CHECK_SECONDS = 0.5

function Discovery.start(remotes: Folder)
	local discoveredEvent = Instance.new("RemoteEvent")
	discoveredEvent.Name = "Discovered"
	discoveredEvent.Parent = remotes
	local zones = Zones.list()

	task.spawn(function()
		while true do
			task.wait(CHECK_SECONDS)
			for _, player in Players:GetPlayers() do
				local profile = Profiles.get(player)
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart")
				if profile and root and root:IsA("BasePart") then
					local p = root.Position
					for _, zone in zones do
						if not profile.discovered[zone.id] then
							local dx, dz = p.X - zone.x, p.Z - zone.z
							if dx * dx + dz * dz < zone.radius * zone.radius then
								profile.discovered[zone.id] = true
								Profiles.markDirty(player)
								local found = 0
								for _ in profile.discovered do
									found += 1
								end
								discoveredEvent:FireClient(player, zone.name, zone.xp, found, #zones)
								Progression.award(player, zone.xp, zone.name)
							end
						end
					end
				end
			end
		end
	end)
end

return Discovery

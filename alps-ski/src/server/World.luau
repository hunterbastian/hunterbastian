--!strict
-- Builds the whole mountain once. If a "Mountain" folder is already in Workspace
-- (because you baked it in Studio and edited it by hand), that one is kept.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Build = require(Shared.Build)
local Scenery = require(script.Parent.Scenery)
local TerrainBuilder = require(script.Parent.TerrainBuilder)
local Village = require(script.Parent.Village)

local World = {}

function World.build(onProgress: ((number) -> ())?): Folder
	local existing = Workspace:FindFirstChild("Mountain")
	if existing then
		return existing :: Folder
	end
	local world = Build.folder(Workspace, "Mountain")
	TerrainBuilder.build(Workspace.Terrain, onProgress)
	Village.build(world)
	Scenery.build(world)
	return world
end

return World

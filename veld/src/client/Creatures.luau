--[[
	Creatures: keeps one Rig per player and drives them all every frame.

	Other players' creatures come from their "CreatureParams" attribute. The
	local player's creature can change instantly from the debug panel; the
	change is sent to the server, which validates it and refits the capsule.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Def = require(Shared:WaitForChild("Def"))

local Rig = require(script.Parent:WaitForChild("Rig"))
local Ground = require(script.Parent:WaitForChild("Ground"))
local Tuning = require(script.Parent:WaitForChild("Tuning"))

local localPlayer = Players.LocalPlayer
local setCreature = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("SetCreature")

local Creatures = {
	changed = Instance.new("BindableEvent"), -- fires when the local creature is rebuilt
}

local rigs = {} -- [Player] = Rig
local built = {} -- [Player] = params JSON the rig was built from
local localParams = nil
local container = Instance.new("Folder")
container.Name = "CreatureVisuals"
container.Parent = Workspace

local function refreshIgnore()
	local list = { container }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(list, player.Character)
		end
	end
	Ground.setIgnore(list)
end

local function paramsFor(player)
	if player == localPlayer and localParams then
		return localParams
	end
	local raw = player:GetAttribute("CreatureParams")
	if type(raw) == "string" then
		local ok, decoded = pcall(HttpService.JSONDecode, HttpService, raw)
		if ok then
			return Def.sanitize(decoded)
		end
	end
	return Def.defaultParams()
end

-- Mirror what the server does, so the local capsule fits at once.
local function fitLocal(rig)
	local character = localPlayer.Character
	if not character then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if humanoid and root then
		humanoid.HipHeight = math.max(rig.body.centerY - root.Size.Y / 2, 0.4)
		humanoid.WalkSpeed = rig.body.walkSpeed
	end
end

local function rebuild(player, force)
	local params = paramsFor(player)
	local key = HttpService:JSONEncode(params)
	if not force and rigs[player] and built[player] == key then
		return
	end
	if rigs[player] then
		rigs[player]:destroy()
		rigs[player] = nil
	end
	built[player] = nil
	if not player.Character then
		return
	end
	rigs[player] = Rig.new(player.Name, params, container, Tuning.values)
	built[player] = key
	refreshIgnore()
	if player == localPlayer then
		fitLocal(rigs[player])
		Creatures.changed:Fire(rigs[player])
	end
end

local function watch(player)
	player.CharacterAdded:Connect(function()
		task.defer(rebuild, player, true)
	end)
	player.CharacterRemoving:Connect(function()
		if rigs[player] then
			rigs[player]:destroy()
			rigs[player] = nil
			built[player] = nil
		end
		task.defer(refreshIgnore)
	end)
	player:GetAttributeChangedSignal("CreatureParams"):Connect(function()
		rebuild(player, false)
	end)
	if player.Character then
		rebuild(player, true)
	end
end

function Creatures.localRig()
	return rigs[localPlayer]
end

function Creatures.localParams()
	return paramsFor(localPlayer)
end

-- Change the local creature now, and tell the server (throttled).
local pendingSend = nil
local lastSend = 0
function Creatures.setLocal(params)
	localParams = Def.sanitize(params)
	rebuild(localPlayer, false)
	pendingSend = localParams
	if os.clock() - lastSend > 0.2 then
		lastSend = os.clock()
		setCreature:FireServer(pendingSend)
		pendingSend = nil
	end
end

function Creatures.start()
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(player)
		if rigs[player] then
			rigs[player]:destroy()
		end
		rigs[player] = nil
		built[player] = nil
	end)
	Tuning.rebuild.Event:Connect(function()
		for _, player in Players:GetPlayers() do
			rebuild(player, true)
		end
	end)

	-- after the camera moves, so the creature sits exactly on its capsule
	RunService:BindToRenderStep("VELDCreatures", Enum.RenderPriority.Camera.Value + 1, function(dt)
		if pendingSend and os.clock() - lastSend > 0.2 then
			lastSend = os.clock()
			setCreature:FireServer(pendingSend)
			pendingSend = nil
		end
		for player, rig in rigs do
			local character = player.Character
			if character and character.Parent then
				rig:update(dt, character, Ground.at, Tuning.values)
			end
		end
	end)
end

return Creatures

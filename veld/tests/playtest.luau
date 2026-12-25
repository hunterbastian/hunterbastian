--[[
	Headless playtest: runs the real server and client scripts from the built
	place file in Lune, without Roblox.

	    rojo build -o build/VELD.rbxlx
	    lune run tests/playtest build/VELD.rbxlx [frames.json]

	Lune's Roblox DOM checks every property name, value type and enum item
	against Roblox's own API database, so a typo in the game code fails here.
	What it lacks (events, WaitForChild, LoadCharacter, raycasts, the render
	loop, input) is stood in for below, with flat ground at y = 0.

	The script spawns a player, walks, turns, jumps, presses every preset
	button, drags a slider, changes a tuning value and adds a second player,
	checking the results as it goes. With a second argument it also writes
	the creature's parts frame by frame for the preview renderer.
]]

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local process = require("@lune/process")

local R = roblox
local Vector3, CFrame, Enum = R.Vector3, R.CFrame, R.Enum

local failures, checks = 0, 0
local function check(ok, msg)
	checks += 1
	if not ok then
		failures += 1
		print("  FAIL " .. msg)
	else
		print("  ok   " .. msg)
	end
end

------------------------------------------------------------------ signals
local Signal = {}
Signal.__index = Signal
function Signal.new()
	return setmetatable({ fns = {} }, Signal)
end
function Signal:Connect(fn)
	local fns = self.fns
	table.insert(fns, fn)
	return {
		Disconnect = function()
			for i, f in fns do
				if f == fn then
					table.remove(fns, i)
					break
				end
			end
		end,
	}
end
function Signal:Fire(...)
	for _, fn in table.clone(self.fns) do
		fn(...)
	end
end

------------------------------------------------------------------ deferred work
local deferred = {}
local taskLib = {
	spawn = function(fn, ...)
		fn(...)
	end,
	defer = function(fn, ...)
		table.insert(deferred, { fn, table.pack(...) })
	end,
	delay = function(_t, fn, ...)
		table.insert(deferred, { fn, table.pack(...) })
	end,
	wait = function(t)
		return t or 0
	end,
}
local function flush()
	while #deferred > 0 do
		local job = table.remove(deferred, 1)
		job[1](table.unpack(job[2], 1, job[2].n))
	end
end

------------------------------------------------------------------ instance proxies
local proxies = {} -- real instance -> proxy
local reals = setmetatable({}, { __mode = "k" }) -- proxy -> real instance
local signals = {} -- real instance -> { name -> Signal }
local overrides = {} -- real instance -> { key -> value }

local EVENTS = {
	Activated = true, InputBegan = true, InputChanged = true, InputEnded = true, AttributeChanged = true,
	CharacterAdded = true, CharacterRemoving = true, PlayerAdded = true, PlayerRemoving = true, Died = true,
	OnServerEvent = true, OnClientEvent = true, Event = true, ChildAdded = true, ChildRemoved = true, Changed = true,
}

local function sig(inst, name)
	signals[inst] = signals[inst] or {}
	local s = signals[inst][name]
	if not s then
		s = Signal.new()
		signals[inst][name] = s
	end
	return s
end

local ProxyMT = {}
local METHODS = {}

local function wrap(v)
	if typeof(v) ~= "Instance" then
		return v
	end
	local p = proxies[v]
	if not p then
		p = setmetatable({}, ProxyMT)
		proxies[v] = p
		reals[p] = v
	end
	return p
end
local function unwrap(v)
	if type(v) == "table" then
		local r = reals[v]
		if r then
			return r
		end
		if getmetatable(v) == nil then
			local out = {}
			for k, x in v do
				out[k] = unwrap(x)
			end
			return out
		end
	end
	return v
end
local function wrapList(list)
	local out = {}
	for i, v in list do
		out[i] = wrap(v)
	end
	return out
end
local function override(inst, key, value)
	overrides[inst] = overrides[inst] or {}
	overrides[inst][key] = value
end

ProxyMT.__index = function(p, k)
	local inst = reals[p]
	local ov = overrides[inst]
	if ov and ov[k] ~= nil then
		return ov[k]
	end
	if METHODS[k] then
		return METHODS[k]
	end
	if EVENTS[k] then
		return sig(inst, k)
	end
	if (k == "AbsolutePosition" or k == "AbsoluteSize") and inst:IsA("GuiBase2d") then
		return if k == "AbsolutePosition" then R.Vector2.new(1000, 100) else R.Vector2.new(250, 6)
	end
	local v = inst[k]
	if type(v) == "function" then
		return function(_self, ...)
			local args = table.pack(...)
			for i = 1, args.n do
				args[i] = unwrap(args[i])
			end
			local res = table.pack(v(inst, table.unpack(args, 1, args.n)))
			for i = 1, res.n do
				if type(res[i]) == "table" and getmetatable(res[i]) == nil then
					res[i] = wrapList(res[i])
				else
					res[i] = wrap(res[i])
				end
			end
			return table.unpack(res, 1, res.n)
		end
	end
	return wrap(v)
end
ProxyMT.__newindex = function(p, k, v)
	local inst = reals[p]
	if overrides[inst] and overrides[inst][k] ~= nil then
		overrides[inst][k] = v
		return
	end
	inst[k] = unwrap(v)
	if signals[inst] and signals[inst]["Prop:" .. k] then
		signals[inst]["Prop:" .. k]:Fire()
	end
end
ProxyMT.__tostring = function(p)
	return "Proxy(" .. reals[p]:GetFullName() .. ")"
end

function METHODS.WaitForChild(self, name)
	local child = reals[self]:FindFirstChild(name)
	if not child then
		error(reals[self]:GetFullName() .. ":WaitForChild(\"" .. name .. "\") would wait forever", 2)
	end
	return wrap(child)
end
function METHODS.SetAttribute(self, key, value)
	local inst = reals[self]
	inst:SetAttribute(key, unwrap(value))
	sig(inst, "AttributeChanged"):Fire(key)
	sig(inst, "Attr:" .. key):Fire()
end
function METHODS.GetAttributeChangedSignal(self, key)
	return sig(reals[self], "Attr:" .. key)
end
function METHODS.GetPropertyChangedSignal(self, key)
	return sig(reals[self], "Prop:" .. key)
end
function METHODS.Fire(self, ...)
	sig(reals[self], "Event"):Fire(...)
end
function METHODS.PivotTo(self, cf)
	local inst = reals[self]
	local primary = inst.PrimaryPart
	local delta = cf * primary.CFrame:Inverse()
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") then
			d.CFrame = delta * d.CFrame
		end
	end
end

------------------------------------------------------------------ the place
local placePath = process.args[1] or "build/VELD.rbxlx"
local exportPath = process.args[2]
local dataModel = R.deserializePlace(fs.readFile(placePath))
local game = wrap(dataModel)
local function service(name)
	return dataModel:FindFirstChildOfClass(name)
end
local workspaceInst = service("Workspace")
local playersInst = service("Players")
local replicated = service("ReplicatedStorage")
local starterPlayer = service("StarterPlayer")

-- services Lune cannot create are plain stand-ins
local renderSteps = {}
local RunService = {
	BindToRenderStep = function(_self, name, priority, fn)
		renderSteps[name] = { priority = priority, fn = fn }
	end,
	Heartbeat = Signal.new(),
	IsClient = function()
		return true
	end,
}
local UserInputService = {
	TouchEnabled = false,
	KeyboardEnabled = true,
	InputBegan = Signal.new(),
	InputChanged = Signal.new(),
	InputEnded = Signal.new(),
}
local HttpService = {
	JSONEncode = function(_self, v)
		return serde.encode("json", v)
	end,
	JSONDecode = function(_self, s)
		return serde.decode("json", s)
	end,
}
local fakeServices = { RunService = RunService, UserInputService = UserInputService, HttpService = HttpService }

function METHODS.GetService(_self, name)
	if fakeServices[name] then
		return fakeServices[name]
	end
	local s = service(name)
	if not s then
		error("GetService: no " .. name .. " in the place file", 2)
	end
	return wrap(s)
end

-- flat ground, and BulkMoveTo that really sets every CFrame
local raycasts = 0
local moved = 0
function METHODS.Raycast(_self, origin, direction, _params)
	raycasts += 1
	local endY = origin.Y + direction.Y
	if origin.Y >= 0 and endY <= 0 then
		return { Position = Vector3.new(origin.X, 0, origin.Z), Normal = Vector3.new(0, 1, 0) }
	end
	return nil
end
function METHODS.BulkMoveTo(_self, parts, cframes, mode)
	assert(#parts == #cframes, "BulkMoveTo: " .. #parts .. " parts but " .. #cframes .. " CFrames")
	assert(typeof(mode) == "EnumItem", "BulkMoveTo: mode must be an EnumItem")
	for i, p in parts do
		reals[p].CFrame = cframes[i]
	end
	moved += #parts
end

local camera = R.Instance.new("Camera")
camera.Parent = workspaceInst
override(camera, "ViewportSize", R.Vector2.new(1280, 720))
override(workspaceInst, "CurrentCamera", wrap(camera))

-- players
local playerList = {}
local localPlayer = nil
local function addPlayer(name)
	local p = R.Instance.new("Player")
	p.Name = name
	local gui = R.Instance.new("PlayerGui")
	gui.Parent = p
	p.Parent = playersInst
	override(p, "Character", nil)
	table.insert(playerList, wrap(p))
	return wrap(p)
end
function METHODS.GetPlayers(_self)
	return table.clone(playerList)
end
function METHODS.LoadCharacter(self)
	local player = reals[self]
	local template = starterPlayer:FindFirstChild("StarterCharacter")
	assert(template, "LoadCharacter: the server did not build StarterPlayer.StarterCharacter")
	local old = overrides[player].Character
	if old then
		sig(player, "CharacterRemoving"):Fire(old)
		reals[old]:Destroy()
	end
	local character = template:Clone()
	character.Name = player.Name
	character.Parent = workspaceInst
	overrides[player].Character = wrap(character)
	sig(player, "CharacterAdded"):Fire(wrap(character))
end
function METHODS.FireServer(_self, ...)
	local remote = reals[_self]
	sig(remote, "OnServerEvent"):Fire(localPlayer, ...)
end

------------------------------------------------------------------ running scripts
local Random = {
	new = function(seed)
		local s = seed or 1
		local function nxt()
			s = (s * 1103515245 + 12345) % 2147483648
			return s / 2147483648
		end
		return {
			NextNumber = function(_self, a, b)
				return (a or 0) + nxt() * ((b or 1) - (a or 0))
			end,
			NextInteger = function(_self, a, b)
				return math.floor(a + nxt() * (b - a + 1))
			end,
		}
	end,
}
local RaycastParams = {
	new = function()
		return { FilterType = Enum.RaycastFilterType.Exclude, FilterDescendantsInstances = {}, IgnoreWater = false }
	end,
}
local InstanceLib = {
	new = function(className, parent)
		local inst = R.Instance.new(className)
		if parent then
			inst.Parent = unwrap(parent)
		end
		return wrap(inst)
	end,
}

-- scripts see simulated time, so throttles behave as they would in a real session
local simTime = 0
local simOs = setmetatable({
	clock = function()
		return simTime
	end,
}, { __index = os })

local moduleCache = {}
local runScript
local function makeEnv(scriptProxy)
	return setmetatable({
		script = scriptProxy,
		game = game,
		workspace = wrap(workspaceInst),
		Instance = InstanceLib,
		Vector3 = Vector3,
		Vector2 = R.Vector2,
		CFrame = CFrame,
		Color3 = R.Color3,
		UDim = R.UDim,
		UDim2 = R.UDim2,
		Enum = Enum,
		Random = Random,
		RaycastParams = RaycastParams,
		task = taskLib,
		os = simOs,
		typeof = function(v)
			return if reals[v] then "Instance" else typeof(v)
		end,
		require = function(m)
			local inst = reals[m]
			assert(inst and inst:IsA("ModuleScript"), "require: expected a ModuleScript, got " .. tostring(m))
			if moduleCache[inst] == nil then
				moduleCache[inst] = runScript(inst)
			end
			return moduleCache[inst]
		end,
	}, { __index = _G })
end
function runScript(inst)
	local fn = luau.load(inst.Source, { debugName = inst:GetFullName(), environment = makeEnv(wrap(inst)) })
	return fn()
end

local function frame(dt)
	simTime += dt
	local list = {}
	for _, step in renderSteps do
		table.insert(list, step)
	end
	table.sort(list, function(a, b)
		return a.priority < b.priority
	end)
	for _, step in list do
		step.fn(dt)
	end
	flush()
end

------------------------------------------------------------------ the playtest
print("boot")
local tester = addPlayer("Tester")
localPlayer = tester
override(playersInst, "LocalPlayer", tester)

local ok, err = pcall(runScript, service("ServerScriptService"):FindFirstChild("Server"))
check(ok, "server script runs" .. (ok and "" or (": " .. tostring(err))))
flush()
local character = tester.Character
check(character ~= nil, "player spawned as a creature capsule")
local humanoid = character and character:FindFirstChildOfClass("Humanoid")
local hrp = character and character:FindFirstChild("HumanoidRootPart")
check(humanoid ~= nil and hrp ~= nil, "capsule has a Humanoid and HumanoidRootPart")
check(humanoid and humanoid.HipHeight > 0.4 and humanoid.WalkSpeed > 4, string.format("capsule fitted to its creature (hip %.2f, speed %.1f)", humanoid.HipHeight, humanoid.WalkSpeed))
check(workspaceInst:FindFirstChild("TestProps") ~= nil, "test props built")

local clientScript = starterPlayer:FindFirstChild("StarterPlayerScripts"):FindFirstChild("Client")
ok, err = pcall(runScript, clientScript)
check(ok, "client script runs" .. (ok and "" or (": " .. tostring(err))))
flush()
local visuals = workspaceInst:FindFirstChild("CreatureVisuals")
local model = visuals and visuals:FindFirstChild("Tester")
check(model ~= nil and #model:GetChildren() > 20, "creature parts built (" .. (model and #model:GetChildren() or 0) .. ")")
local gui = reals[tester]:FindFirstChild("PlayerGui"):FindFirstChild("CreatureLab")
check(gui ~= nil, "creature lab panel mounted")

-- Walk the capsule the way a Humanoid would: ease toward the input, turn to
-- face the way it moves, keep the root at HipHeight above the ground.
local pos, vel, yaw, vy = Vector3.new(0, 0, 0), Vector3.new(0, 0, 0), 0, 0
local recorded = {}
local recordedParts = nil
local function rootY()
	return humanoid.HipHeight + hrp.Size.Y / 2
end
local function simulate(seconds, want, turnRate, jump, record)
	local dt = 1 / 60
	for _ = 1, math.floor(seconds / dt + 0.5) do
		local dir = want
		if turnRate and turnRate ~= 0 then
			yaw += turnRate * dt
		end
		local target = if dir then Vector3.new(-math.sin(yaw), 0, -math.cos(yaw)) * humanoid.WalkSpeed * dir else Vector3.new(0, 0, 0)
		vel = vel:Lerp(target, 1 - math.exp(-20 * dt))
		if jump and pos.Y <= 0 and vy <= 0 then
			vy = 50
			jump = false
		end
		vy -= 196.2 * dt
		pos += vel * dt + Vector3.new(0, vy * dt, 0)
		if pos.Y < 0 then
			pos = Vector3.new(pos.X, 0, pos.Z)
			vy = 0
		end
		hrp.CFrame = CFrame.new(pos + Vector3.new(0, rootY(), 0)) * CFrame.Angles(0, yaw, 0)
		frame(dt)
		if record and exportPath then
			local m = visuals:FindFirstChild("Tester")
			if not recordedParts then
				recordedParts = {}
				for i, part in m:GetChildren() do
					local shape = if part:FindFirstChildOfClass("SpecialMesh") then "ellipsoid"
						elseif part.Shape == Enum.PartType.Ball then "ball"
						elseif part.Shape == Enum.PartType.Cylinder then "cyl"
						else "box"
					recordedParts[i] = { shape = shape, size = { part.Size.X, part.Size.Y, part.Size.Z }, color = "#" .. part.Color:ToHex() }
				end
			end
			local cfs = {}
			for i, part in m:GetChildren() do
				cfs[i] = { part.CFrame:GetComponents() }
			end
			table.insert(recorded, { t = #recorded / 60, root = { pos.X, 0, pos.Z, yaw }, cf = cfs })
		end
	end
end

print("walk")
local ok2, err2 = pcall(function()
	simulate(0.5, nil)
	simulate(3, 1, 0, false, true)
	simulate(2, 1, 1.2, false, true)
	simulate(1, nil, 0, false, true)
end)
check(ok2, "walk, turn and stop run" .. (ok2 and "" or (": " .. tostring(err2))))
check(raycasts > 100, "feet raycast the ground (" .. raycasts .. " rays)")
check(moved > 1000, "parts moved by BulkMoveTo (" .. moved .. ")")

local function allFinite()
	local m = visuals:FindFirstChild("Tester")
	for _, part in m:GetChildren() do
		local p = part.CFrame.Position
		if p.X ~= p.X or p.Y ~= p.Y or p.Z ~= p.Z then
			return false
		end
	end
	return true
end
check(allFinite(), "every part has a finite position")

local function lowestFoot()
	local m = visuals:FindFirstChild("Tester")
	local y = math.huge
	for _, part in m:GetChildren() do
		if part.Name == "Leg" and part:FindFirstChildOfClass("SpecialMesh") then
			y = math.min(y, part.CFrame.Position.Y - part.Size.Y / 2)
		end
	end
	return y
end
check(math.abs(lowestFoot()) < 0.05, string.format("standing feet touch the ground (lowest foot bottom %.3f)", lowestFoot()))

print("jump")
local inAir = math.huge
ok2, err2 = pcall(function()
	simulate(0.25, 1, 0, true, true)
	inAir = lowestFoot()
	simulate(1.2, nil, 0, false, true)
end)
check(ok2, "jump and land run" .. (ok2 and "" or (": " .. tostring(err2))))
check(inAir > 0.3, string.format("feet leave the ground mid-jump (%.2f studs up)", inAir))
check(math.abs(lowestFoot()) < 0.05, "feet back on the ground after landing")

print("creature lab")
local Creatures
for inst, value in moduleCache do
	if inst.Name == "Creatures" then
		Creatures = value
	end
end
local card = gui:FindFirstChild("Card")
local function findButton(text)
	for _, d in card:GetDescendants() do
		if d:IsA("TextButton") and d.Text == text then
			return d
		end
	end
	return nil
end
for _, name in { "Biped", "Hexapod", "Quadruped" } do
	local b = findButton(name)
	check(b ~= nil, "preset button " .. name .. " exists")
	if b then
		ok2, err2 = pcall(function()
			sig(b, "Activated"):Fire()
			simulate(0.5, 1, 0, false, false)
		end)
		local params = Creatures.localParams()
		check(ok2 and params.preset == string.lower(name), name .. " button rebuilds the creature" .. (ok2 and "" or (": " .. tostring(err2))))
		local raw = reals[tester]:GetAttribute("CreatureParams")
		check(type(raw) == "string" and string.find(raw, string.lower(name)) ~= nil, name .. " reached the server")
	end
end

-- drag the leg pairs slider to the right end
local slider
for _, d in card:GetDescendants() do
	if d:IsA("TextLabel") and d.Text == "Leg pairs" then
		slider = d.Parent:FindFirstChildOfClass("TextButton")
	end
end
check(slider ~= nil, "leg pairs slider exists")
if slider then
	ok2, err2 = pcall(function()
		local press = { UserInputType = Enum.UserInputType.MouseButton1, Position = Vector3.new(1000, 0, 0) }
		sig(slider, "InputBegan"):Fire(press)
		UserInputService.InputChanged:Fire({ UserInputType = Enum.UserInputType.MouseMovement, Position = Vector3.new(1200, 0, 0) })
		UserInputService.InputChanged:Fire({ UserInputType = Enum.UserInputType.MouseMovement, Position = Vector3.new(1260, 0, 0) })
		UserInputService.InputEnded:Fire({ UserInputType = Enum.UserInputType.MouseButton1, Position = Vector3.new(1260, 0, 0) })
		simulate(0.6, 1, 0, false, false)
	end)
	local legs = Creatures.localRig() and #Creatures.localRig().body.legs or 0
	check(ok2 and legs == 8, "dragging leg pairs to the end gives 8 legs (" .. legs .. ")" .. (ok2 and "" or (": " .. tostring(err2))))
	local raw = serde.decode("json", reals[tester]:GetAttribute("CreatureParams"))
	check(raw.legPairs == 4, "the server stored 4 leg pairs")
end

print("tuning")
ok2, err2 = pcall(function()
	local tuning = replicated:FindFirstChild("Tuning")
	local before = #visuals:FindFirstChild("Tester"):GetChildren()
	wrap(tuning):SetAttribute("BeadSpacing", 1.2)
	simulate(0.3, 1, 0, false, false)
	local after = #visuals:FindFirstChild("Tester"):GetChildren()
	check(after < before, "a coarser BeadSpacing rebuilds with fewer parts (" .. before .. " -> " .. after .. ")")
	wrap(tuning):SetAttribute("StepHeight", 0.4)
	simulate(0.3, 1, 0, false, false)
end)
check(ok2, "live tuning changes run" .. (ok2 and "" or (": " .. tostring(err2))))

print("second player")
ok2, err2 = pcall(function()
	local other = addPlayer("Friend")
	sig(playersInst, "PlayerAdded"):Fire(other)
	flush()
	simulate(0.3, 1, 0, false, false)
end)
check(ok2, "a second player joins" .. (ok2 and "" or (": " .. tostring(err2))))
check(visuals:FindFirstChild("Friend") ~= nil, "the second player's creature is drawn")

if exportPath and recordedParts then
	-- frames of the first creature, as drawn by the real client code
	fs.writeFile(exportPath, serde.encode("json", { name = "playtest", parts = recordedParts, frames = recorded, height = 7, length = 9 }))
	print("wrote " .. #recorded .. " frames to " .. exportPath)
end

print(string.format("%d checks, %d failed", checks, failures))
if failures > 0 then
	process.exit(1)
end

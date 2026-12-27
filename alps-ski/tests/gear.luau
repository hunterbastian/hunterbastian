-- Gear: the catalogue, saving, the models, how they fit each body, poses and the locker.
local Harness = require("./harness")
local E = Harness.environment
local Instance, Vector3, CFrame = E.Instance, E.Vector3, E.CFrame

local function at(x, y, z)
	return CFrame.new(x, y, z)
end
-- Joints of the stock bodies: part, size, joint, parent, C0, C1.
local MODERN = {
	{ "LowerTorso", { 2, 0.4, 1 }, "Root", "HumanoidRootPart", at(0, -1, 0), at(0, -0.2, 0) },
	{ "UpperTorso", { 2, 1.6, 1 }, "Waist", "LowerTorso", at(0, 0.2, 0), at(0, -0.8, 0) },
	{ "Head", { 1.2, 1.2, 1.2 }, "Neck", "UpperTorso", at(0, 0.8, 0), at(0, -0.55, 0) },
}
for s, side in { [-1] = "Left", [1] = "Right" } do
	for _, joint in
		{
			{ "UpperLeg", { 1, 1.217, 1 }, "Hip", "LowerTorso", at(0.5 * s, -0.2, 0), at(0, 0.421, 0) },
			{ "LowerLeg", { 1, 1.193, 1 }, "Knee", "UpperLeg", at(0, -0.401, 0), at(0, 0.379, 0) },
			{ "Foot", { 1, 0.3, 1 }, "Ankle", "LowerLeg", at(0, -0.547, 0), at(0, 0.102, 0) },
			{
				"UpperArm",
				{ 1, 1.169, 1 },
				"Shoulder",
				"UpperTorso",
				at(s, 0.563, 0),
				at(-0.5 * s, 0.394, 0),
			},
			{ "LowerArm", { 1, 1.052, 1 }, "Elbow", "UpperArm", at(0, -0.334, 0), at(0, 0.259, 0) },
			{ "Hand", { 1, 0.3, 1 }, "Wrist", "LowerArm", at(0, -0.501, 0), at(0, 0.125, 0) },
		}
	do
		local parent = if string.find(joint[4], "Torso") then joint[4] else side .. joint[4]
		table.insert(MODERN, { side .. joint[1], joint[2], side .. joint[3], parent, joint[5], joint[6] })
	end
end
local CLASSIC = {
	{ "Torso", { 2, 2, 1 }, "RootJoint", "HumanoidRootPart", at(0, 0, 0), at(0, 0, 0) },
	{ "Head", { 2, 1, 1 }, "Neck", "Torso", at(0, 1, 0), at(0, -0.5, 0) },
	{ "Left Arm", { 1, 2, 1 }, "Left Shoulder", "Torso", at(-1, 0.5, 0), at(0.5, 0.5, 0) },
	{ "Right Arm", { 1, 2, 1 }, "Right Shoulder", "Torso", at(1, 0.5, 0), at(-0.5, 0.5, 0) },
	{ "Left Leg", { 1, 2, 1 }, "Left Hip", "Torso", at(-1, -1, 0), at(-0.5, 1, 0) },
	{ "Right Leg", { 1, 2, 1 }, "Right Hip", "Torso", at(1, -1, 0), at(0.5, 1, 0) },
}

-- A character standing with its soles at the origin.
local function body(classic, scale, pose)
	local model = Instance.new("Model")
	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = if classic then E.Enum.HumanoidRigType.R6 else E.Enum.HumanoidRigType.R15
	humanoid.HipHeight = if classic then 0 else 2 * scale
	humanoid.Parent = model
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 2, 1) * scale
	root.CFrame = at(0, 3 * scale, 0)
	root.Parent = model
	local parts = { HumanoidRootPart = root }
	local function scaled(frame)
		return CFrame.new(frame.Position * scale) * frame.Rotation
	end
	for _, joint in if classic then CLASSIC else MODERN do
		local part = Instance.new("Part")
		part.Name = joint[1]
		part.Size = Vector3.new(table.unpack(joint[2])) * scale
		part.CFrame = parts[joint[4]].CFrame
			* scaled(joint[5])
			* (pose and pose[joint[3]] or CFrame.new())
			* scaled(joint[6]):Inverse()
		part.Parent = model
		parts[joint[1]] = part
	end
	return model, parts
end

return function(check)
	local saved = {}
	for _, name in
		{ "AssetService", "DataStoreService", "Players", "Workspace", "UserInputService", "RunService" }
	do
		saved[name] = Harness.services[name]
	end
	local Catalog = Harness.load("shared/GearCatalog")
	local Body = Harness.load("shared/Body")

	-- Catalogue ----------------------------------------------------------------
	local gaps, seen, twice = 0, {}, 0
	for _, slot in Catalog.Slots do
		for _, tier in Catalog.Tiers do
			if #Catalog.list(slot.id, tier) < 2 then
				gaps += 1
			end
		end
	end
	for _, item in Catalog.Items do
		local key = item.slot .. item.id
		twice += if seen[key] then 1 else 0
		seen[key] = true
	end
	check("every slot has Bronze, Silver and Gold gear", gaps == 0 and twice == 0, `{#Catalog.Items} items`)

	local full = Catalog.unpack("firn,dusk,slate,glacier,alpenglow,down")
	check(
		"a loadout survives being packed",
		Catalog.pack(full) == "firn,dusk,slate,glacier,alpenglow,down"
			and full.gogglesDown
			and Catalog.pack(Catalog.unpack("larch,,,,,up")) == "larch,,,,,up"
	)
	local starter = Catalog.pack(Catalog.starter())
	local safe = true
	for _, junk in { 5, {}, true, "", "a,b", string.rep("larch,", 90), "larch,larch,larch,,,up,extra" } do
		safe = safe and Catalog.pack(Catalog.unpack(junk)) == starter
	end
	check("junk gives the starter set", safe and Catalog.pack(Catalog.unpack(nil)) == starter)
	check(
		"an item that no longer exists leaves its slot empty, but never no skis",
		Catalog.pack(Catalog.unpack("gone,gone,firn,,,up")) == "larch,,firn,,,up"
	)

	-- Saving -------------------------------------------------------------------
	local written, writes, onRead, broken = {}, 0, nil, false
	Harness.services.DataStoreService = {
		GetDataStore = function()
			return {
				GetAsync = function(_, key)
					if onRead then
						onRead()
					end
					assert(not broken, "store is down")
					return written[key]
				end,
				SetAsync = function(_, key, value)
					assert(not broken, "store is down")
					writes += 1
					written[key] = value
				end,
			}
		end,
	}
	local Locker = Harness.load("server/Locker")
	local function join(id)
		local attributes = {}
		return {
			UserId = id,
			Parent = true,
			SetAttribute = function(_, name, value)
				attributes[name] = value
			end,
			GetAttribute = function(_, name)
				return attributes[name]
			end,
		}
	end
	local gold = "firn,firn,firn,firn,firn,down"
	local ann = join(1)
	Locker.load(ann)
	local first = ann:GetAttribute("Gear")
	local taken = Locker.set(ann, gold, 10)
	Locker.leave(ann)
	local again = join(1)
	Locker.load(again)
	check(
		"gear is there next visit",
		first == starter and taken and again:GetAttribute("Gear") == gold and writes == 1
	)
	Locker.leave(again)
	check("nothing is saved when nothing changed", writes == 1)
	local refused = true
	for index, junk in { 7, {}, "", "firn", "nope,firn,firn,firn,firn,down", gold .. ",x" } do
		refused = refused and not Locker.set(again, junk, 20 + index)
	end
	check("the server refuses anything that is not real gear", refused and again:GetAttribute("Gear") == gold)
	check(
		"the server ignores a flood",
		Locker.set(again, starter, 100)
			and not Locker.set(again, gold, 100.01)
			and Locker.set(again, gold, 101)
	)
	Locker.leave(again)

	broken = true
	local unlucky = join(1)
	Locker.load(unlucky)
	broken = false
	Locker.leave(unlucky)
	check(
		"a failed load never wipes a save",
		unlucky:GetAttribute("Gear") == starter and written["1"] == gold
	)
	local quick = join(1)
	onRead = function()
		Locker.set(quick, "slate,,,,,up", 200)
	end
	Locker.load(quick)
	onRead = nil
	check("a change made while loading wins", quick:GetAttribute("Gear") == "slate,,,,,up")
	broken = true
	Locker.save(quick)
	broken = false
	Locker.save(quick)
	check("a failed save is tried again", written["1"] == "slate,,,,,up")

	-- Models -------------------------------------------------------------------
	local allowed = true
	local made = {}
	local realEnum = E.Enum
	E.Enum = setmetatable({ CreateContentResult = { Success = 1 } }, {
		__index = function(_, key)
			return realEnum[key]
		end,
	})
	E.Content = {
		fromObject = function(object)
			return object
		end,
	}
	Harness.services.AssetService = {
		CreateDataModelContentAsync = function(_, content)
			return 1, content
		end,
		CreateEditableImage = function()
			assert(allowed, "not permitted")
			return { WritePixelsBuffer = function() end, Destroy = function() end }
		end,
		CreateEditableMesh = function()
			assert(allowed, "not permitted")
			local mesh = { points = {}, normals = {}, faces = {}, Destroy = function() end }
			mesh.AddVertex = function(self, value)
				table.insert(self.points, value)
				return #self.points
			end
			mesh.AddNormal = function(self, value)
				table.insert(self.normals, value)
				return #self.normals
			end
			mesh.AddUV = function()
				return 1
			end
			mesh.AddColor = mesh.AddUV
			mesh.AddTriangle = function(self, a, b, c)
				table.insert(self.faces, { a, b, c })
				return #self.faces
			end
			mesh.SetFaceNormals = function() end
			mesh.SetFaceUVs, mesh.SetFaceColors = mesh.SetFaceNormals, mesh.SetFaceNormals
			return mesh
		end,
		CreateMeshPartAsync = function(_, mesh)
			local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
			for _, point in mesh.points do
				low, high = low:Min(point), high:Max(point)
			end
			local part = { mesh = mesh, Size = high - low, low = low, high = high }
			table.insert(made, part)
			return part
		end,
	}
	-- Harness modules are loaded once, so MeshKit still holds the scenery test's service.
	local MeshKit = Harness.load("client/MeshKit")
	local realPart, realImage = MeshKit.part, MeshKit.image
	MeshKit.image = function(width, height, pixels)
		assert(allowed and buffer.len(pixels) == width * height * 4)
		return { width = width }
	end
	MeshKit.part = function(vertices, corners)
		if not allowed then
			return nil
		end
		local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
		for _, vertex in vertices do
			low, high = low:Min(vertex.position), high:Max(vertex.position)
		end
		local part = {
			vertices = vertices,
			corners = corners,
			Size = high - low,
			CFrame = CFrame.new((low + high) / 2),
		}
		return part
	end
	local Models = Harness.load("client/GearModels")
	local heaviest, inside, bad, biggest = 0, 1, 0, 0
	local perSkier = {}
	for _, item in Catalog.Items do
		local triangles = 0
		for _, part in Models.build[item.slot](item) do
			local good, total = 0, #part.corners / 3
			for corner = 1, #part.corners, 3 do
				local a = part.vertices[part.corners[corner]]
				local b = part.vertices[part.corners[corner + 1]]
				local c = part.vertices[part.corners[corner + 2]]
				local cross = (b.position - a.position):Cross(c.position - a.position)
				if cross:Dot(a.normal + b.normal + c.normal) > 0 then
					good += 1
				end
			end
			for _, vertex in part.vertices do
				local sum = vertex.position + vertex.normal
				if sum.X ~= sum.X or sum.Y ~= sum.Y or sum.Z ~= sum.Z then
					bad += 1
				end
			end
			inside = math.min(inside, good / total)
			triangles += total
			biggest = math.max(biggest, part.Size.X, part.Size.Y, part.Size.Z)
		end
		local copies = if item.slot == "skis" or item.slot == "poles" then 2 else 1
		perSkier[item.slot] = math.max(perSkier[item.slot] or 0, triangles * copies)
	end
	for _, triangles in perSkier do
		heaviest += triangles
	end
	check("gear faces point outwards", inside > 0.97 and bad == 0, string.format("%.3f", inside))
	check(
		"a fully dressed skier is light enough to have twenty",
		heaviest < 10000 and biggest < 7,
		`{heaviest} triangles at most`
	)

	-- Fit, with the mesh switch off --------------------------------------------
	allowed = false
	local Gear = Harness.load("client/SkierGear")
	local everything = "slate,glacier,dusk,firn,alpenglow,down"
	local worstSole, missing, floating = 0, 0, 0
	for _, classic in { false, true } do
		for _, scale in { 0.7, 1, 1.3 } do
			local model, parts = body(classic, scale)
			local before = #model:GetChildren()
			Gear.update(model, everything, true, 0)
			Gear.update(model, everything, true, 1)
			local gear = model:FindFirstChild("Gear")
			missing += if gear
					and #gear:GetChildren() == 27
					and #model:GetChildren() == before + 1
				then 0
				else 1
			worstSole = math.max(worstSole, math.abs(Body.fit(model).sole + 3 * scale))
			for _, piece in gear:GetChildren() do
				local on = piece:FindFirstChildOfClass("Weld").Part0
				if
					not on:IsDescendantOf(model)
					or piece.Anchored
					or piece.CanCollide
					or not piece.Massless
				then
					floating += 1
				end
			end
			local tails = parts.HumanoidRootPart:FindFirstChild("SkiTails")
			missing += if tails then 0 else 1
		end
	end
	check("without mesh permission every item still shows", missing == 0, `{missing} bodies short`)
	check("gear hangs on the body and weighs nothing", floating == 0)
	check("small, large and classic bodies stand on the snow", worstSole < 1e-3)

	local model, parts = body(false, 1)
	local looks = {}
	for name, part in parts do
		looks[name] = `{part.Size} {part.CFrame} {part.Color}`
	end
	Gear.update(model, everything, true, 0)
	Gear.update(model, everything, true, 1)
	local gear = model:FindFirstChild("Gear")
	local helmet = gear:GetChildren()[#gear:GetChildren() - 5]
	local count = #gear:GetChildren()
	Gear.update(model, "slate,glacier,dusk,firn,,down", true, 2)
	local kept = helmet:IsDescendantOf(gear)
	local fewer = #gear:GetChildren()
	Gear.update(model, "slate,glacier,dusk,firn,,down", false, 3)
	local walking = #gear:GetChildren()
	local untouched = true
	for name, part in parts do
		untouched = untouched and looks[name] == `{part.Size} {part.CFrame} {part.Color}`
	end
	check("changing one slot leaves the others alone", kept and fewer == count - 5)
	check(
		"off come skis and poles, and the rest stays",
		walking == fewer - 16 and not parts.HumanoidRootPart:FindFirstChild("SkiTails")
	)
	check("the avatar itself is never changed", untouched)
	Gear.update(model, everything, true, 4)
	parts.LeftHand.Parent = nil
	local hand = parts.LeftHand:Clone()
	hand.Parent = model
	Gear.update(model, everything, true, 5)
	local onHand = 0
	for _, piece in gear:GetChildren() do
		onHand += if piece:FindFirstChildOfClass("Weld").Part0 == hand then 1 else 0
	end
	check("a hand that streams out and back gets its pole again", onHand == 4)

	-- Poses --------------------------------------------------------------------
	Harness.services.Workspace = saved.Workspace
	local Pose = Harness.load("client/SkierPose")
	local none = { plant = 0, wobble = 0, cheer = 0, pump = 0, sway = 0 }
	local slip = 0
	for crouch = 0, 1, 0.25 do
		for _, change in { {}, { cheer = 1 }, { plant = -1 }, { wobble = 0.9 }, { sway = 1 } } do
			local extras = table.clone(none)
			for key, value in change do
				extras[key] = value
			end
			local look = { crouch = crouch, tuck = crouch, lean = 0.4 - crouch, air = 0 }
			local _, modern = body(false, 1, Pose.compute(look, (1.217 + 1.193) * 0.725, extras))
			local _, classic = body(true, 1, Pose.computeClassic(look, 1, extras))
			for foot, x in { LeftFoot = -0.5, RightFoot = 0.5 } do
				slip = math.max(slip, (modern[foot].CFrame.Position - Vector3.new(x, 0.15, 0)).Magnitude)
				slip = math.max(slip, 1 - modern[foot].CFrame.UpVector.Y)
			end
			for leg, x in { ["Left Leg"] = -0.5, ["Right Leg"] = 0.5 } do
				slip = math.max(slip, (classic[leg].CFrame.Position - Vector3.new(x, 1, 0)).Magnitude)
			end
		end
	end
	check("feet stay on the skis in every pose", slip < 0.12, string.format("%.3f studs", slip))

	local function play(moves, look, from, seconds, cheered)
		local plants, most, rock, up = 0, 0, 0, 0
		local last = 0
		for tick = 1, seconds * 60 do
			local now = from + tick / 60
			local extras = Pose.advance(moves, look, now, 1 / 60, if cheered then now - cheered else -1)
			if extras.plant ~= 0 and last == 0 then
				plants += 1
				most = math.sign(extras.plant)
			end
			last = extras.plant
			rock = math.max(rock, math.abs(extras.wobble))
			up = math.max(up, extras.cheer)
		end
		return plants, most, rock, up
	end
	local moves = Pose.moves()
	local function look(lean, air, speed, tuck)
		return { crouch = 0.3, tuck = tuck or 0, lean = lean, air = air, speed = speed }
	end
	local a, sideA = play(moves, look(0.4, 0, 70), 0, 1)
	local b, sideB = play(moves, look(-0.4, 0, 70), 1, 1)
	local c = play(moves, look(-0.4, 0, 70), 2, 2)
	local d = play(moves, look(0.4, 0, 120, 1), 4, 1)
	check(
		"one pole plant starts each turn, on the inside, and none in a tuck",
		a == 1 and sideA == 1 and b == 1 and sideB == -1 and c == 0 and d == 0
	)
	play(moves, look(0, 1, 80), 5, 0.4)
	local _, _, small = play(moves, look(0, 0, 80), 5.4, 1)
	play(moves, look(0, 1, 80), 7, 1.6)
	local _, _, big = play(moves, look(0, 0, 80), 8.6, 1)
	local _, _, after = play(moves, look(0, 0, 80), 9.8, 1)
	check("big landings wobble and little ones do not", small == 0 and big > 0.3 and after == 0)
	local _, _, _, arms = play(moves, look(0, 0, 5), 20, 3, 20.5)
	local _, _, _, done = play(moves, look(0, 0, 5), 24, 1, 20.5)
	check("a medal raises both arms, then lets them down", arms == 1 and done == 0)

	-- The locker screen --------------------------------------------------------
	local pressed = {}
	Harness.onButton = function(button, handler)
		pressed[button.Name] = handler
	end
	local sent, waiting = {}, {}
	local realDelay = E.task.delay
	E.task.delay = function(_, f)
		table.insert(waiting, f)
	end
	Harness.services.GuiService = {}
	-- Modules keep the services they were first given, so change those in place.
	local me = Harness.services.Players.LocalPlayer
	if not me then
		me = {}
		Harness.services.Players.LocalPlayer = me
	end
	me.GetAttribute = function()
		return starter
	end
	local Wardrobe = Harness.load("client/Wardrobe")
	local LockerScreen = Harness.load("client/LockerScreen")
	Wardrobe.start(function(packed)
		table.insert(sent, packed)
	end)
	local holder, closed = Instance.new("Folder"), 0
	LockerScreen.create(holder, function()
		closed += 1
	end)
	local shut = not LockerScreen.isOpen()
	LockerScreen.open()
	pressed.Firn()
	pressed.Summit()
	pressed.Summit() -- skis never come off
	pressed.helmet()
	pressed.Dusk()
	pressed.poles()
	pressed.Larch() -- already on, so off
	pressed.goggles()
	pressed.Flip()
	local wearing = Catalog.pack(Wardrobe.mine())
	check("the locker puts gear on and takes it off", wearing == "summit,,larch,dusk,,down", wearing)
	check("fast clicking sends one message", #waiting == 1 and #sent == 0)
	waiting[1]()
	check("the server hears the final choice", #sent == 1 and sent[1] == wearing)
	for _ = 1, 20 do
		LockerScreen.update()
	end
	local pictures = 0
	for _, view in holder:GetDescendants() do
		if view.ClassName == "ViewportFrame" and view:FindFirstChildOfClass("Camera") then
			pictures += 1
		end
	end
	pressed.Done()
	LockerScreen.close()
	check(
		"every item has a picture, and Done closes it",
		pictures == 6 and closed == 1 and shut and not LockerScreen.isOpen(),
		`{pictures} pictures`
	)

	E.task.delay = realDelay
	E.Enum = realEnum
	MeshKit.part, MeshKit.image = realPart, realImage
	for name, service in saved do
		Harness.services[name] = service
	end
end

--!strict
-- Puts gear on every skier this client can see. The avatar itself is never touched:
-- gear hangs in its own model, joined to the body with welds.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Body = require(Shared.Body)
local GearCatalog = require(Shared.GearCatalog)
local GearModels = require(script.Parent.GearModels)

local SkierGear = {}

local GRIP = CFrame.Angles(math.rad(-58), 0, 0)
local GOGGLES_UP = CFrame.new(0, 0.2, 0) * CFrame.Angles(math.rad(24), 0, 0)
local GOGGLES_DOWN = CFrame.new(0, 0.07, 0)
local CHECK_EVERY = 0.3 -- seconds between looking for a changed or newly loaded body

type Worn = {
	model: Model,
	slots: { [string]: { key: string, parts: { Instance }, on: { BasePart } } },
	nextCheck: number,
	seen: string,
}
local worn: { [Model]: Worn } = setmetatable({}, { __mode = "k" }) :: any

local function attach(
	template: BasePart,
	to: BasePart,
	frame: CFrame,
	scale: Vector3,
	parent: Instance
): BasePart
	local part = template:Clone()
	local offset = template.CFrame
	part.Size = template.Size * scale
	local joint = Instance.new("Weld")
	joint.Part0 = to
	joint.Part1 = part
	joint.C0 = frame * (CFrame.new(offset.Position * scale) * offset.Rotation)
	joint.Parent = part
	part.CFrame = to.CFrame * joint.C0
	part.Massless = true
	part.Anchored = false
	part.Parent = parent
	return part
end

-- Where a slot's gear goes on this body: each place to hang a copy.
type Hanger = { part: BasePart, frame: CFrame, scale: Vector3 }
local function hangers(slot: string, fit: Body.Fit, loadout: GearCatalog.Loadout): { Hanger }
	local list: { Hanger } = {}
	local even = Vector3.one * fit.scale
	if slot == "skis" then
		for side = -1, 1, 2 do
			local frame = CFrame.new(side * fit.stance, fit.sole, 0)
			table.insert(list, { part = fit.root, frame = frame, scale = even })
		end
	elseif slot == "poles" then
		for _, hand in { fit.hands.Left, fit.hands.Right } do
			if hand then
				table.insert(list, { part = hand.part, frame = hand.grip * GRIP, scale = even })
			end
		end
	elseif slot == "pack" then
		if fit.torso then
			local frame = CFrame.new(0, fit.torsoLift, 0)
			table.insert(list, { part = fit.torso, frame = frame, scale = fit.torsoScale })
		end
	elseif fit.head then
		local scale = fit.headScale
		local frame = CFrame.new()
		if slot == "goggles" then
			frame = if loadout.gogglesDown then GOGGLES_DOWN else GOGGLES_UP
			if loadout.helmet then
				-- Over the helmet, so a little bigger and higher.
				scale *= if loadout.gogglesDown then 1.2 else 1.24
				frame = CFrame.new(0, if loadout.gogglesDown then 0 else 0.07, 0) * frame
			end
			frame = CFrame.new(frame.Position * fit.headScale) * frame.Rotation
		end
		table.insert(list, { part = fit.head, frame = frame, scale = scale })
	end
	return list
end

local function clearSlot(record: Worn, slot: string)
	local old = record.slots[slot]
	if old then
		record.slots[slot] = nil
		for _, part in old.parts do
			part:Destroy()
		end
	end
end

function SkierGear.remove(character: Model)
	local record = worn[character]
	if record then
		worn[character] = nil
		record.model:Destroy()
	end
end

-- Limbs can stream out and come back as new parts, which need the gear hung again.
local function onBody(parts: { BasePart }, character: Model): boolean
	for _, part in parts do
		if not part:IsDescendantOf(character) then
			return false
		end
	end
	return true
end

local function size(part: BasePart?): string
	return if part then string.format("%.2f %.2f %.2f", part.Size.X, part.Size.Y, part.Size.Z) else "-"
end

-- Dresses a character to match `packed`. Cheap to call every frame: it only works when
-- the choice, the body or skiing has changed.
function SkierGear.update(character: Model, packed: string, skiing: boolean, now: number)
	local record = worn[character]
	if record and record.model.Parent ~= character then
		SkierGear.remove(character)
		record = nil :: any
	end
	local seen = packed .. (if skiing then "|ski" else "|walk")
	if record and record.seen == seen and now < record.nextCheck then
		return
	end
	local fit = Body.fit(character)
	if not fit then
		return
	end
	if not record then
		local model = Instance.new("Model")
		model.Name = "Gear"
		model.Parent = character
		record = { model = model, slots = {}, nextCheck = 0, seen = "" }
		worn[character] = record
	end
	record.seen = seen
	record.nextCheck = now + CHECK_EVERY

	local loadout = GearCatalog.unpack(packed)
	for _, slot in GearCatalog.Slots do
		local id: string? = (loadout :: any)[slot.id]
		if not skiing and (slot.id == "skis" or slot.id == "poles") then
			id = nil
		end
		local item = GearCatalog.find(slot.id, id)
		if not item then
			clearSlot(record, slot.id)
			continue
		end
		local key = table.concat({
			item.id,
			size(fit.root),
			size(fit.head),
			size(fit.torso),
			size(fit.hands.Left and fit.hands.Left.part),
			size(fit.hands.Right and fit.hands.Right.part),
			if slot.id == "goggles" then `{loadout.gogglesDown} {loadout.helmet ~= nil}` else "",
		}, "/")
		local old = record.slots[slot.id]
		if old and old.key == key and onBody(old.on, character) then
			continue
		end
		local templates = GearModels.get(item)
		if not templates then
			record.nextCheck = 0 -- being made; keep the old one on until it is ready
			continue
		end
		clearSlot(record, slot.id)
		local parts: { Instance } = {}
		local on: { BasePart } = {}
		for _, hanger in hangers(slot.id, fit, loadout) do
			table.insert(on, hanger.part)
			for _, template in templates do
				table.insert(parts, attach(template, hanger.part, hanger.frame, hanger.scale, record.model))
			end
		end
		if slot.id == "skis" then
			-- Snow spray and tracks hang from this.
			local tails = Instance.new("Attachment")
			tails.Name = "SkiTails"
			tails.Position = Vector3.new(0, fit.sole + 0.1, 1.6)
			tails.Parent = fit.root
			table.insert(parts, tails)
		end
		record.slots[slot.id] = { key = key, parts = parts, on = on }
	end
end

return SkierGear
